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

const PORT := 24567
const MAX_PLAYERS := 4
const STEAM_APP_ID := 0          # 0 = read steam_appid.txt / the Steam launch; set to your App ID

enum Mode { NONE, SOLO, HOST, CLIENT }

var mode := Mode.NONE
var players := {}                # peer id -> {"name": String, "look": Dictionary}
var steam: Object = null         # the Steam singleton when available
var steam_lobby := 0
var steam_name := ""
var _pending_lobby := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _fail(Game.t("conn_failed")))
	multiplayer.server_disconnected.connect(func(): _end(Game.t("host_left")))
	_init_steam()

func _process(_dt: float) -> void:
	if steam:
		steam.call("run_callbacks")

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
	steam.call("setLobbyData", lobby_id, "game", "csigaszedo")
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
	return n.left(16) if n != "" else "Csigász"

func start_solo() -> void:
	leave()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.SOLO
	players = {1: {"name": my_name(), "look": CharRig.sanitize(Game.settings.look)}}
	roster_changed.emit()
	session_started.emit(true)

func host() -> void:
	leave()
	if has_steam():
		steam.call("createLobby", 1, MAX_PLAYERS)       # 1 = friends only
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_PLAYERS - 1)
	if err != OK:
		_fail("Port %d: %s" % [PORT, error_string(err)])
		return
	multiplayer.multiplayer_peer = peer
	_begin_host()

func _begin_host() -> void:
	mode = Mode.HOST
	players = {1: {"name": my_name(), "look": CharRig.sanitize(Game.settings.look)}}
	roster_changed.emit()
	session_started.emit(true)

func join_ip(address: String) -> void:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address.strip_edges(), PORT)
	if err != OK:
		_fail(Game.t("conn_failed"))
		return
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT

func leave() -> void:
	if steam and steam_lobby != 0:
		steam.call("leaveLobby", steam_lobby)
		steam_lobby = 0
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.NONE
	players.clear()

func _fail(reason: String) -> void:
	leave()
	join_failed.emit(reason)

func _end(reason: String) -> void:
	leave()
	session_ended.emit(reason)

func is_host() -> bool:
	return mode == Mode.HOST or mode == Mode.SOLO

func is_online() -> bool:
	return mode == Mode.HOST or mode == Mode.CLIENT

func me() -> int:
	return multiplayer.get_unique_id()

func host_address() -> String:
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."):
			return a
	return "127.0.0.1"

func player_name(id: int) -> String:
	return String(players.get(id, {}).get("name", "?"))

# --- roster --------------------------------------------------------------------------------

func _on_peer_connected(id: int) -> void:
	if not is_host():
		return
	if players.size() >= MAX_PLAYERS:
		multiplayer.multiplayer_peer.disconnect_peer(id)

func _on_peer_disconnected(id: int) -> void:
	if players.has(id):
		var n := player_name(id)
		players.erase(id)
		if is_host():
			_roster.rpc(players)
		roster_changed.emit()
		message.emit("left", id, n)

func _on_connected() -> void:
	_hello.rpc_id(1, my_name(), Game.settings.look)
	session_started.emit(false)

@rpc("any_peer", "call_remote", "reliable")
func _hello(pname: String, look: Dictionary) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	var n := pname.strip_edges().left(16)
	if n == "":
		n = "Csigász"
	players[id] = {"name": n, "look": CharRig.sanitize(look)}
	_roster.rpc(players)
	roster_changed.emit()
	message.emit("joined", id, n)

@rpc("authority", "call_remote", "reliable")
func _roster(p: Dictionary) -> void:
	var fixed := {}
	for k in p:
		fixed[int(k)] = {"name": String(p[k].get("name", "?")).left(16), "look": CharRig.sanitize(p[k].get("look", {}))}
	players = fixed
	roster_changed.emit()

## The local player changed their look in the lobby.
func update_look() -> void:
	var look := CharRig.sanitize(Game.settings.look)
	if is_host():
		if players.has(1):
			players[1].look = look
			players[1].name = my_name()
		if is_online():
			_roster.rpc(players)
		roster_changed.emit()
	elif mode == Mode.CLIENT:
		_hello.rpc_id(1, my_name(), look)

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
