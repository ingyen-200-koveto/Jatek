extends Node
## Co-op sessions: solo, hosting or joining (Steam lobby when the GodotSteam extension is present,
## otherwise direct IP), the team roster, and the one channel all game messages travel on.
##
## Steam notes: the game runs with or without Steam. With the GodotSteam GDExtension in
## addons/godotsteam it initialises Steam, hosts friends-only lobbies, opens the invite overlay
## and accepts "Join game" from the friends list. Nothing here needs Steam to compile.

signal roster_changed
signal session_started(is_host: bool)
signal session_ended(reason: String)
signal join_failed(reason: String)
signal message(kind: String, from: int, data: Variant)
signal voice(from: int, data: PackedByteArray)
signal public_address(addr: String)      # the router opened the port (UPnP): friends anywhere can join here

const PORT := 24567
const SILENT_MIN := 25000            # a friend who says nothing for so long (ms) is gone: the net between us is good,
const SILENT_MAX := 45000            # or bad
const MAX_PLAYERS := 4
const STEAM_APP_ID := 0          # 0 = read steam_appid.txt / the Steam launch; set to your App ID

enum Mode { NONE, SOLO, HOST, CLIENT }

var mode := Mode.NONE
var players := {}                # peer id -> {"name": String, "look": Dictionary}
var steam: Object = null         # the Steam singleton when available
var steam_lobby := 0
var steam_name := ""
var _pending_lobby := 0
var public_ip := ""              # host: the address the internet sees, once the router opened the port
var upnp_state := ""             # host: "" / "trying" / "open" / "closed"
var _upnp: UPNP = null
var _upnp_thread: Thread = null
var _join_t := -1.0              # client: seconds spent waiting for the host to answer
const JOIN_TIMEOUT := 12.0
const CARD_TIMEOUT := 6.0
var _met := {}                   # host: those at the door who have told us which game they have
var _knock_t := 0                # client: when we got to the door
var _let_in := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _fail(Game.t("conn_failed")))
	multiplayer.server_disconnected.connect(func(): _end(Game.t("host_left")))
	if _arg("no_card") == "":
		var api := multiplayer as SceneMultiplayer
		api.auth_callback = _on_card
		api.auth_timeout = CARD_TIMEOUT
		api.peer_authenticating.connect(_on_knock)
		api.peer_authentication_failed.connect(_on_turned_away)
	_init_steam()

func _process(dt: float) -> void:
	if steam:
		steam.call("run_callbacks")
	if mode == Mode.CLIENT and _join_t >= 0.0:
		_join_t += dt
		if _join_t > JOIN_TIMEOUT:
			_join_t = -1.0
			print("[net] join timed out")
			_fail(Game.t("conn_timeout"))

func _exit_tree() -> void:
	# give the router its port back when the game closes
	if _upnp_thread:
		_upnp_thread.wait_to_finish()
		_upnp_thread = null
	_close_port()

# --- Steam ---------------------------------------------------------------------------------

func _init_steam() -> void:
	if not Engine.has_singleton("Steam"):
		return
	var s: Object = Engine.get_singleton("Steam")
	var r = s.call("steamInitEx", false, STEAM_APP_ID)
	var ok := typeof(r) == TYPE_DICTIONARY and int(r.get("status", 1)) == 0
	if not ok:
		push_warning("Steam not running: %s" % str(r))
		return
	steam = s
	steam_name = String(steam.call("getPersonaName"))
	steam.connect("lobby_created", _on_lobby_created)
	steam.connect("lobby_joined", _on_lobby_joined)
	steam.connect("join_requested", _on_join_requested)
	# launched through "Join game" while not running: the lobby id is on the command line
	var args := OS.get_cmdline_args()
	for i in args.size() - 1:
		if args[i] == "+connect_lobby":
			_pending_lobby = int(args[i + 1])

func has_steam() -> bool:
	return steam != null and ClassDB.class_exists("SteamMultiplayerPeer")

func pending_steam_join() -> int:
	var l := _pending_lobby
	_pending_lobby = 0
	return l

func invite_friends() -> void:
	if steam and steam_lobby != 0:
		steam.call("activateGameOverlayInviteDialog", steam_lobby)

func _on_lobby_created(result: int, lobby_id: int) -> void:
	if result != 1:
		_fail("Steam lobby: %d" % result)
		return
	steam_lobby = lobby_id
	steam.call("setLobbyJoinable", lobby_id, true)
	steam.call("setLobbyData", lobby_id, "game", "snailpickers")
	steam.call("setLobbyData", lobby_id, "name", my_name())
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: int = peer.call("create_host", 0)
	if err != OK:
		_fail("Steam host: %d" % err)
		return
	multiplayer.multiplayer_peer = peer
	_begin_host()

func _on_join_requested(lobby_id: int, _friend_id: int) -> void:
	join_steam(lobby_id)

func join_steam(lobby_id: int) -> void:
	if steam == null:
		return
	leave()
	steam.call("joinLobby", lobby_id)

func _on_lobby_joined(lobby_id: int, _perm: int, _locked: bool, response: int) -> void:
	if response != 1:
		_fail(Game.t("conn_failed"))
		return
	steam_lobby = lobby_id
	var owner_id: int = steam.call("getLobbyOwner", lobby_id)
	if owner_id == int(steam.call("getSteamID")):
		return          # our own lobby
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: int = peer.call("create_client", owner_id, 0)
	if err != OK:
		_fail(Game.t("conn_failed"))
		return
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT

# --- starting and leaving ------------------------------------------------------------------

func my_name() -> String:
	var n := String(Game.settings.name).strip_edges()
	if n == "" and steam_name != "":
		n = steam_name
	return n.left(16) if n != "" else "Picker"

func start_solo() -> void:
	leave()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.SOLO
	players = {1: {"name": my_name(), "look": CharRig.sanitize(Game.settings.look), "skill": Game.skill.duplicate()}}
	roster_changed.emit()
	session_started.emit(true)

func host() -> void:
	leave()
	if has_steam():
		steam.call("createLobby", 1, MAX_PLAYERS)       # 1 = friends only
		return
	var peer := ENetMultiplayerPeer.new()
	# (with room for one more at the door: they are told that the team is full)
	var err := peer.create_server(PORT, MAX_PLAYERS + 1)
	if err != OK:
		_fail("Port %d: %s" % [PORT, error_string(err)])
		return
	multiplayer.multiplayer_peer = peer
	_begin_host()
	_open_port()

## Ask the router to forward our port (UPnP), on a thread: it can take a few seconds. If it works,
## friends outside the house can join on the public address; if not, the lobby says what to do.
func _open_port() -> void:
	if _upnp_thread != null:
		return
	upnp_state = "trying"
	public_ip = ""
	# made here, on the main thread; only the slow asking happens on the other one
	var u := UPNP.new()
	_upnp_thread = Thread.new()
	_upnp_thread.start(_upnp_work.bind(u))

## The router has not answered yet (the game waits for that before it ends).
func asking_router() -> bool:
	return _upnp_thread != null

func _upnp_work(u: UPNP) -> void:
	var ip := ""
	if u.discover(2500, 2) == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway():
		if u.add_port_mapping(PORT, PORT, "Snail Pickers", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS:
			ip = u.query_external_address()
	_upnp_done.call_deferred(u, ip)

func _upnp_done(u: UPNP, ip: String) -> void:
	if _upnp_thread:
		_upnp_thread.wait_to_finish()
		_upnp_thread = null
	if mode != Mode.HOST:
		# we left before the router answered
		if ip != "":
			u.delete_port_mapping(PORT, "UDP")
		upnp_state = ""
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fake_upnp="):
			ip = a.substr(12)
	_upnp = u if ip != "" else null
	if ip != "" and (is_private(ip) or not ip.is_valid_ip_address()):
		# the router opened the port, but the internet provider puts another router of its own
		# in front (shared address, CGNAT) or there is a second box at home: nobody outside
		# gets through to that address
		upnp_state = "shared"
		ip = ""
	else:
		upnp_state = "open" if ip != "" else "closed"
	public_ip = ip
	print("[net] router port ", upnp_state, " ", ip, "  reach ", reach_addresses())
	public_address.emit(ip)
	roster_changed.emit()

func _close_port() -> void:
	if _upnp:
		_upnp.delete_port_mapping(PORT, "UDP")
		_upnp = null
	public_ip = ""
	upnp_state = ""

func _begin_host() -> void:
	mode = Mode.HOST
	players = {1: {"name": my_name(), "look": CharRig.sanitize(Game.settings.look), "skill": Game.skill.duplicate()}}
	roster_changed.emit()
	session_started.emit(true)

func join_ip(address: String) -> void:
	leave()
	var a := parse_address(address)
	if String(a[0]) == "":
		_fail(Game.t("conn_bad_addr"))
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(String(a[0]), int(a[1]))
	if err != OK:
		_fail(Game.t("conn_failed"))
		return
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	_join_t = 0.0

## What people paste into the address box: "192.168.1.5", "192.168.1.5 : 24567", "84.2.3.4:24567",
## with stray spaces or a trailing dot. Returns [host, port].
static func parse_address(text: String) -> Array:
	var t := text.strip_edges().replace(" ", "").replace("\t", "").trim_suffix(".")
	var port := PORT
	# an IPv4 address or a name with :port on the end (IPv6 has several colons: leave those alone)
	if t.count(":") == 1:
		var parts := t.split(":")
		t = parts[0]
		if parts[1].is_valid_int() and int(parts[1]) > 0 and int(parts[1]) < 65536:
			port = int(parts[1])
	elif t.begins_with("[") and t.contains("]:"):
		var p2 := t.rsplit("]:", true, 1)
		t = p2[0].trim_prefix("[")
		if p2[1].is_valid_int():
			port = int(p2[1])
	return [t, port]

func leave() -> void:
	_join_t = -1.0
	_let_in = false
	_met.clear()
	_close_port()
	if steam and steam_lobby != 0:
		steam.call("leaveLobby", steam_lobby)
		steam_lobby = 0
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.NONE
	players.clear()

func _fail(reason: String) -> void:
	print("[net] did not work: ", reason)
	leave()
	join_failed.emit(reason)

func _end(reason: String) -> void:
	print("[net] over: ", reason)
	leave()
	session_ended.emit(reason)

func is_host() -> bool:
	return mode == Mode.HOST or mode == Mode.SOLO

func is_online() -> bool:
	return mode == Mode.HOST or mode == Mode.CLIENT

func me() -> int:
	return multiplayer.get_unique_id()

## This machine's addresses on the home network, the likeliest first: 192.168.x (home routers),
## then 10.x, then 172.16-31 (often a virtual adapter: WSL, Hyper-V, Docker). VPN-ish 26.x / 25.x
## (Radmin, Hamachi) come last so they can still be copied.
func lan_addresses() -> Array:
	var scored: Array = []
	for a in IP.get_local_addresses():
		if not a.is_valid_ip_address() or a.contains(":"):
			continue
		var sc := -1
		if a.begins_with("192.168."):
			sc = 0
		elif a.begins_with("10."):
			sc = 1
		elif a.begins_with("172."):
			var b := int(a.split(".")[1])
			if b >= 16 and b <= 31:
				sc = 3
		elif a.begins_with("26.") or a.begins_with("25."):
			sc = 4
		if sc >= 0:
			scored.append([sc, a])
	scored.sort_custom(func(x, y): return int(x[0]) < int(y[0]) or (int(x[0]) == int(y[0]) and String(x[1]) < String(y[1])))
	var out: Array = []
	for e in scored:
		out.append(e[1])
	return out

## Every address a friend could reach this machine on, best first, as [kind, ip, name]:
## "lan" the home network (friends on the same wifi), "vpn" a shared VPN like Radmin, ZeroTier,
## Hamachi or Tailscale (friends anywhere who joined the same VPN network). Virtual adapters
## (WSL, Hyper-V, Docker, VirtualBox) are left out: nobody can join through those.
func reach_addresses() -> Array:
	var lan := ""
	var vpn: Array = []
	for f in _interfaces():
		var nm := (String(f.get("friendly", "")) + " " + String(f.get("name", ""))).to_lower()
		for a in f.get("addresses", []):
			var ip := String(a)
			if not ip.is_valid_ip_address() or ip.contains(":") or ip.begins_with("127.") or ip.begins_with("169.254."):
				continue
			var v := _vpn_name(nm, ip)
			if v != "":
				vpn.append(["vpn", ip, v])
			elif _virtual(nm):
				continue
			elif lan == "" and (ip.begins_with("192.168.") or ip.begins_with("10.")):
				lan = ip
	if lan == "":
		var all := lan_addresses()
		for ip in all:
			if not String(ip).begins_with("26.") and not String(ip).begins_with("25."):
				lan = String(ip)
				break
	var out: Array = [["lan", lan if lan != "" else "127.0.0.1", ""]]
	out.append_array(vpn)
	return out

func _interfaces() -> Array:
	# test: --fake_ifaces=Name|1.2.3.4,Other|5.6.7.8
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fake_ifaces="):
			var out: Array = []
			for e in a.substr(14).split(","):
				var p := e.split("|")
				out.append({"name": p[0], "friendly": p[0], "addresses": [p[1]]})
			return out
	return IP.get_local_interfaces()

static func _vpn_name(nm: String, ip: String) -> String:
	if nm.contains("radmin"):
		return "Radmin VPN"
	if nm.contains("zerotier") or nm.begins_with("zt"):
		return "ZeroTier"
	if nm.contains("hamachi") or nm.contains("ham0"):
		return "Hamachi"
	if nm.contains("tailscale"):
		return "Tailscale"
	if ip.begins_with("26."):
		return "Radmin VPN"
	if ip.begins_with("25."):
		return "Hamachi"
	if _cgnat(ip):
		return "Tailscale"
	return ""

static func _virtual(nm: String) -> bool:
	for w in ["wsl", "hyper-v", "vethernet", "docker", "virtualbox", "vbox", "vmware", "virbr", "veth", "br-", "loopback"]:
		if nm.contains(w):
			return true
	return false

## 100.64.0.0/10: the shared range internet providers use behind their own big router.
static func _cgnat(ip: String) -> bool:
	if not ip.begins_with("100."):
		return false
	var b := int(ip.split(".")[1])
	return b >= 64 and b <= 127

## An address the open internet can't reach: a home network, or the provider's shared one.
static func is_private(ip: String) -> bool:
	if ip.begins_with("10.") or ip.begins_with("192.168.") or _cgnat(ip):
		return true
	if ip.begins_with("172."):
		var b := int(ip.split(".")[1])
		return b >= 16 and b <= 31
	return false

func player_name(id: int) -> String:
	return String(players.get(id, {}).get("name", "?"))

# --- at the door ---------------------------------------------------------------------------
# Before anything else both sides say which game they have: with two different ones nothing would work,
# and nobody would know why.

static func version() -> String:
	var fake := _arg("fake_version")
	return fake if fake != "" else String(ProjectSettings.get_setting("application/config/version", "?"))

## A test switch of the command line ("" if it is not there, "1" if it has no value).
static func _arg(k: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--" + k:
			return "1"
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return ""

func _on_knock(id: int) -> void:
	_knock_t = Time.get_ticks_msec()
	var card := {"v": version(), "full": is_host() and players.size() >= MAX_PLAYERS}
	(multiplayer as SceneMultiplayer).send_auth(id, JSON.stringify(card).to_utf8_buffer())

func _on_card(id: int, data: PackedByteArray) -> void:
	var card = JSON.parse_string(data.get_string_from_utf8())
	if typeof(card) != TYPE_DICTIONARY:
		return
	var api := multiplayer as SceneMultiplayer
	var theirs := String(card.get("v", "?")).left(16)
	if mode == Mode.CLIENT and id == 1:
		if theirs != version():
			print("[net] version %s, the team's is %s" % [version(), theirs])
			_fail.call_deferred(Game.t("conn_version") % [version(), theirs])
		elif bool(card.get("full", false)):
			print("[net] the team is full")
			_fail.call_deferred(Game.t("full_lobby"))
		else:
			api.complete_auth(1)
	elif mode == Mode.HOST:
		_met[id] = true
		if theirs != version():
			print("[net] turned away %d with version %s" % [id, theirs])
			message.emit("other_version", id, theirs)
		elif players.size() < MAX_PLAYERS:
			api.complete_auth(id)

## Nobody got in. Whoever says nothing at the door has a game from before this was asked (0.10 and older).
func _on_turned_away(id: int) -> void:
	if mode == Mode.CLIENT and not _let_in:
		var silent := Time.get_ticks_msec() - _knock_t > (CARD_TIMEOUT - 1.0) * 1000.0
		print("[net] not let in", ": an older game over there" if silent else "")
		_fail.call_deferred(Game.t("conn_old_host") % version() if silent else Game.t("conn_failed"))
	elif mode == Mode.HOST:
		if not _met.has(id):
			print("[net] turned away %d with an older version" % id)
			message.emit("other_version", id, "")
		_met.erase(id)

# --- roster --------------------------------------------------------------------------------

func _on_peer_connected(id: int) -> void:
	if is_host() or id == 1:
		_be_patient(id)
	if not is_host():
		return
	if players.size() >= MAX_PLAYERS:
		multiplayer.multiplayer_peer.disconnect_peer(id)

## A machine that is busy loading says nothing for a while. Left alone, ENet would throw it out of the team after
## five seconds of silence; somebody who leaves says so, that is still seen at once.
func _be_patient(id: int) -> void:
	var e := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var p := e.get_peer(id) if e else null
	if p:
		var ms := 900000 if _arg("patient") != "" else 0
		p.set_timeout(32, maxi(ms, SILENT_MIN), maxi(ms, SILENT_MAX))

func _on_peer_disconnected(id: int) -> void:
	if players.has(id):
		var n := player_name(id)
		players.erase(id)
		print("[net] %d left, %d in the team" % [id, players.size()])
		if is_host():
			_roster.rpc(players)
		roster_changed.emit()
		message.emit("left", id, n)

func _on_connected() -> void:
	_join_t = -1.0
	_let_in = true
	print("[net] let in after %.1f s" % ((Time.get_ticks_msec() - _knock_t) / 1000.0))
	_hello.rpc_id(1, my_name(), Game.settings.look, Game.skill)
	session_started.emit(false)

@rpc("any_peer", "call_remote", "reliable")
func _hello(pname: String, look: Dictionary, skill: Array) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	var n := pname.strip_edges().left(16)
	if n == "":
		n = "Picker"
	if not players.has(id):
		print("[net] %d came in, %d in the team" % [id, players.size() + 1])
	players[id] = {"name": n, "look": CharRig.sanitize(look), "skill": Game.skill_list(skill)}
	_roster.rpc(players)
	roster_changed.emit()
	message.emit("joined", id, n)

@rpc("authority", "call_remote", "reliable")
func _roster(p: Dictionary) -> void:
	var fixed := {}
	for k in p:
		fixed[int(k)] = {"name": String(p[k].get("name", "?")).left(16), "look": CharRig.sanitize(p[k].get("look", {})), "skill": Game.skill_list(p[k].get("skill"))}
	players = fixed
	roster_changed.emit()

## How good that picker is at something (Game.SKILLS): 0..3.
func skill(id: int, what: String) -> int:
	if id == me():
		return Game.skill_lv(what)
	return int((players.get(id, {}).get("skill", [0, 0, 0, 0]) as Array)[Game.SKILLS.find(what)])

## What fits into that picker's bucket (kg).
func capacity(id: int) -> float:
	return Gear.capacity() * (1.0 + Game.STRONG_K * skill(id, "strong"))

## The local player changed their look in the lobby, or got better at something.
func update_look() -> void:
	var look := CharRig.sanitize(Game.settings.look)
	if is_host():
		if players.has(1):
			players[1].look = look
			players[1].name = my_name()
			players[1].skill = Game.skill.duplicate()
		if is_online():
			_roster.rpc(players)
		roster_changed.emit()
	elif mode == Mode.CLIENT:
		_hello.rpc_id(1, my_name(), look, Game.skill)

# --- messages ------------------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func _r(kind: String, data: Variant) -> void:
	var from := multiplayer.get_remote_sender_id()
	if from == 0:
		from = me()
	message.emit(kind, from, data)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _u(kind: String, data: Variant) -> void:
	message.emit(kind, multiplayer.get_remote_sender_id(), data)

## To the host (handled locally when we are the host).
func to_host(kind: String, data: Variant = null) -> void:
	if is_host():
		message.emit(kind, me(), data)
	else:
		_r.rpc_id(1, kind, data)

## Host to everyone, itself included.
func to_all(kind: String, data: Variant = null) -> void:
	if is_online():
		_r.rpc(kind, data)
	else:
		message.emit(kind, me(), data)

func to_peer(id: int, kind: String, data: Variant = null) -> void:
	if id == me():
		message.emit(kind, me(), data)
	elif is_online():
		_r.rpc_id(id, kind, data)

## Voice packets travel on their own channel, so a burst of talk never holds up positions.
@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _v(data: PackedByteArray) -> void:
	voice.emit(multiplayer.get_remote_sender_id(), data)

func send_voice(data: PackedByteArray) -> void:
	if _connected():
		_v.rpc(data)

func _connected() -> bool:
	var p := multiplayer.multiplayer_peer
	return is_online() and p != null and p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

## Frequent, droppable updates to everyone else (positions).
func stream(kind: String, data: Variant) -> void:
	if is_online():
		_u.rpc(kind, data)
