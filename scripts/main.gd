extends Node3D
## Runs the game: the menu scene, the team lobby, each night on the field and the buyer's ticket.
## The host (or the solo player) keeps the score and decides what happens to every snail;
## the others follow its messages.

enum Mode { MENU, LOBBY, PLAY, END }

var mode := Mode.MENU
var world: World
var field: SnailField
var shrooms: ShroomField
var aid: NightAid                # lettuce, the watering can, the bell: what home is good for out here
var buyer: Buyer
var player: Player
var ui: UI
var menu_cam: Camera3D
var lineup: Array = []
var remotes := {}
var _gone_at := {}                 # peer -> where they stood when they left us
var night := {}
var t := 0.0
var length := 300.0
var running := false
var rain := 0.3
var sky := Vector2.ZERO                  # how much of a thunderstorm (x) and of a fog (y) there is
var _sky_told := false
var _on_air: OnAir                 # what W-SLOW reads out tonight
var stats := {}
var buckets := {}               # host only: peer -> [[mm, species], ...]
var cart: Cart                  # the team's handcart, while it is out
var cart_by := 0                # who pulls it (0: it stands somewhere)
var cart_load: Array = []       # host: its five places, null (no bucket there), [] (an empty one) or the snails in it
var hog: Hedgehog
var voice: Voice
var _hog_at := -1.0             # host: when tonight's hedgehog comes out (seconds into the night)
var _hog_send := 0.0
var _hog_ouch := 0.0
var _warned_of := 0             # host: who has been warned of the deer behind them
var deer: Deer
var _deer_at := -1.0            # host: when tonight's deer comes out of the wood
var _deer_send := 0.0
var _lost := {}                 # host: peer -> the snails in the bucket the deer ran off with
var _stray := {}                # host: peer -> what is left in the old bucket of somebody with a spare one
var _place := "szel"            # tonight's place (one world can hold several)
var _far_t := 0.0
var _dropped := {}              # peer -> their bucket, lying where the deer dropped it
var pairs: Pairs                # what two of us do together
var rides: Rides                # the boat on the lake, the handcar on the railway
var bikes: Bikes                # and the bicycles
var birds: Birds                # the woodcocks that come down among the snails
var errands: Errands            # what the people in the houses ask for
var talk: Talk                  # a word with somebody
var _door_t := 0.0
var _fetch_t := 0.0
var _deer_zoo: Array = []
## host: what each picker did tonight (peer -> {"keep", "combo", "kg", "squash", "slip", ...}) for the night's titles
var tally := {}
var _combo := {}                  # host: peer -> [run of quick picks, time of the last one]
var _rush_at := -1.0              # host: when tonight's snail rush starts (-1 none)
var _rush_until := -1.0
var _crowd := 1                   # host: the most pickers there have been tonight (Game.team_k)
const COMBO_GAP := 5.0            # seconds between keeps that still keep a run going
const RUSH_SECS := 45.0
## the night's titles: [id, tally key, least value, the most wins (false: the fewest)]; shown in this order, four at most
const NIGHT_TITLES := [["grabber", "grab", 1.0, true], ["magnet", "keep", 5.0, true], ["deer", "robbed", 1.0, true], ["crunch", "squash", 2.0, true], ["mud", "slip", 1.0, true],
	["storm", "combo", 6.0, true], ["gourmet", "shroom", 2.0, true], ["tourist", "keep", 0.0, false], ["hunter", "fetch", 1.0, true], ["trader", "kg", 1.0, true]]
var last_end := {}
var _send_t := 0.0
var _fix_t := 0.0
var _clock_t := 0.0
var _team_t := 0.0
var _flash_cd := 0.0
var _owl_t := 25.0
var _drip_t := 2.0
var _amb := {}
var _hints_seen := {}
var _hint := ""
var _hint_t := 0.0
var _dark := false                      # it has grown dark: the lamp's tip has been given
var _warned := false
var _score_k := 1.0
var _warned_hint := false
var _goal_shown := false
var _cam_t := 0.0
var _wave_t := 3.0
var _custom_cam := false
var _turned := 0.0                # how far the picker has been turned round on the Karakter screen ...
var _turn_now := 0.0              # ... and how far they have come round by now
var _args := {}
var _photo_from := Vector3.INF          # test pictures: where the camera of --photo stands
var _cam_override: Array = []          # test renders: [from, at] for the menu camera
var _zoo_model: Node3D                  # --zoo=orbit: the turning snail
var _art_lamps: Array = []
var _frames := 0
var _real_t := 0.0
var _loop_mode := -1
var _loop_t := 0.0
var _perf := PackedFloat32Array()          # test switch --perf
var _view := "team"                     # which of the world's menu camera views is shown
var _roam := false                      # lobby: walking about the base instead of the team panel
var _roam_at: Array = []                # [where, facing, pitch] we stood when we opened the panel on foot
var _roamers := {}                      # lobby: peer -> when we last heard where they walk
var _cam_at := Vector3.ZERO
var _switching := ""                    # the place being built right now
var _starting := false                  # host: a night is being set up
var _climbing := false                  # on a ladder just now
var _base_cache: World                  # the base, kept while the team is out
var found: Array = []                   # host: rare snails found tonight [species, mm, seed, finder]
var _rain_boost := Vector2(-1.0, 0.0)   # Esőhívás: night time it began, how long it pours
var _lures := {}                        # Csalogató: peer -> night time it wears off
var _sense_t := 0.0
var tut := Tutorial.new()               # the first night's lesson, for this machine's player
var fest: FestNight                     # the night of the festival, with the golden snail out there
var crowd: FestCrowd                    # the village at the stage that night
var film: FestShow                      # how that night ends, while it is being shown
var admin: Admin                        # the maker's own menu (null: not on this computer)
var night_stop := false                 # the maker has stopped the clock
var beasts_now := false                 # ...and wants to see the deer or the hedgehog, first lesson or not
var _fest_how := ""                     # "stage" or "sold", once it is decided
var _fest_paid := false                 # host: the night has been closed

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	for k in ["auto", "host", "join", "shot", "screen", "autoplay", "trailer", "gear_show", "solo", "home", "loop"]:
		if _args.has(k):
			Game.no_save = true
			Game.reset_game()
	if _args.has("saves"):
		Game.no_save = false             # test runs: goes on from the save in a data folder of the test's own
		Game.load_game()
	if _args.has("nan"):
		NanGuard.tally_on = true
	if _args.has("no_guard"):
		Game.nan_guard_off = true
	if _args.has("photo"):
		get_tree().root.disable_3d = true
	if _args.has("who"):
		# test pictures: --who=bajusz, one of the four from the store pictures
		var four: Script = load("res://tools/store/film.gd")
		Game.settings.look = (four.get_script_constant_map().LOOKS[String(_args.who)] as Dictionary).duplicate()
		Game.settings.name = four.get_script_constant_map().NAMES[String(_args.who)]
	if _args.has("lang"):
		Game.settings.lang = String(_args.lang)
	if _args.has("set"):
		# graphics settings for a test run: --set=res_scale:0.5,shadows:1
		for kv in String(_args.set).split(","):
			var pair := kv.split(":")
			if pair[0] == "quality" and Game.PRESETS.has(pair[1]):
				Game.settings.merge(Game.PRESETS[pair[1]], true)
			if pair.size() == 2 and Game.settings.has(pair[0]):
				Game.settings[pair[0]] = str_to_var(pair[1]) if typeof(Game.settings[pair[0]]) != TYPE_STRING else pair[1]
		Game.apply_graphics()
		Game.load_lang(Game.settings.lang)
	if _args.has("gear"):
		# test runs: --gear=container_tier,tool_tier
		var g := String(_args.gear).split(",")
		Game.lv.bucket = clampi(int(g[0]), 0, Gear.CONTAINERS.size() - 1)
		Game.lv.tool = clampi(int(g[1]) if g.size() > 1 else 0, 0, Gear.TOOLS.size() - 1)
	if _args.has("money"):
		Game.money = int(_args.money)
	# test runs: --vehicle=1 starts with the bus, --story=N on page N of the notebook,
	# --trade_at=secs buys the bus then (the tarp show)
	if _args.has("vehicle"):
		Game.vehicle = clampi(int(_args.vehicle), 0, 1)
	if _args.has("story"):
		Game.story.ch = clampi(int(_args.story), 0, Game.CHAPTERS.size())
	if _args.has("home"):
		# test runs: a base with everything bought and one of each rare snail
		Game.no_save = true
		Game.garden = {"bed": true, "barrel": true, "compost": true, "glass": true, "pumpkins": true, "ranch": true}
		Game.tanks = 3
		Game.aquarium = true
		Game.lettuce = 23
		Game.maps = Maps.LIST.duplicate()
		Game.collection = []
		for sp in [2, 3, 6, 7, 2, 4, 5, 4]:
			var r: Array = Snail.RARE[sp]
			Game.collection.append([sp, (float(r[3]) + float(r[4])) * 0.5, float(sp) * 3.1])
	_test_belongings()
	# the studio card is up already (see start.gd); it moves on while the base is built
	var splash := Splash.card
	var warm: WarmUp
	if splash:
		set_process(false)
		set_process_unhandled_input(false)
		var from := splash.share
		if not Game.plain:
			warm = WarmUp.new()
			add_child(warm)
		Game.build_tick = func(f: float):
			splash.share = lerpf(from, 0.8, f)
			splash.tick()
			if warm:
				warm.look()
	# the menu is at home; test renders of the old menu scene start at the forest edge
	Maps.apart = _args.has("old")
	var first := Maps.world_id("bazis")
	for k in ["auto", "host", "join"]:
		if _args.has(k):
			first = Maps.world_id(String(_args.get("map", "szel")))
	for k in ["gear_show", "zoo", "trailer"]:
		if _args.has(k):
			first = String(_args.get("map", "szel"))
	if _args.has("world"):
		first = String(_args.world)
	if _args.has("map"):
		Game.map = String(_args.map)
		if not Game.maps.has(Game.map):
			Game.maps.append(Game.map)
	for id in String(_args.get("open", "")).split("/", false):
		Game.maps.append(id)                  # test runs: --open=erdo/pince
	Game.trace("card up")
	world = Maps.make(first)
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	Game.trace("world script")
	world.build(2026)
	Game.trace("world built")
	_hook_world()
	Game.place_changed.connect(func():
		if mode == Mode.LOBBY:
			_set_place(Game.map))
	if _args.has("trade_at"):
		get_tree().create_timer(float(_args.trade_at)).timeout.connect(func():
			Game.vehicle = 1
			Game.base_changed.emit())
	if _args.has("buy_at"):
		# test runs: --buy_at=secs --buy=id buys it through the host, as the shop button does
		get_tree().create_timer(float(_args.buy_at)).timeout.connect(func(): Net.to_host("buy", String(_args.get("buy", "bus"))))
	field = SnailField.new()
	field.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(field)
	field.setup(world)
	shrooms = ShroomField.new()
	shrooms.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(shrooms)
	shrooms.setup(world)
	aid = NightAid.new()
	aid.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(aid)
	aid.setup(world, field)
	fest = FestNight.new()
	fest.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(fest)
	fest.setup(world, field, _snail_in_hand)
	fest.said.connect(_on_fest)
	Game.trace("field, shrooms, aid, fest")
	buyer = Buyer.new()
	buyer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(buyer)
	buyer.build(world)
	Game.trace("buyer")
	player = Player.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(player)
	player.setup(world, field)
	player.fest = fest
	player.enabled = false
	player.said.connect(_on_player)
	pairs = Pairs.new()
	pairs.process_mode = Node.PROCESS_MODE_PAUSABLE
	pairs.m = self
	rides = Rides.new()
	rides.process_mode = Node.PROCESS_MODE_PAUSABLE
	rides.m = self
	add_child(rides)
	bikes = Bikes.new()
	bikes.process_mode = Node.PROCESS_MODE_PAUSABLE
	bikes.m = self
	add_child(bikes)
	bikes.least = int(_args.get("bikes", "1"))
	birds = Birds.new()
	birds.process_mode = Node.PROCESS_MODE_PAUSABLE
	birds.m = self
	add_child(birds)
	errands = Errands.new()
	errands.process_mode = Node.PROCESS_MODE_PAUSABLE
	errands.m = self
	add_child(errands)
	add_child(pairs)
	talk = Talk.new()
	talk.process_mode = Node.PROCESS_MODE_PAUSABLE
	talk.m = self
	add_child(talk)
	player.rig.fall.knock.connect(_knocked.bind(player))
	Game.trace("player")
	menu_cam = Camera3D.new()
	menu_cam.fov = 50.0
	menu_cam.far = 900.0
	menu_cam.attributes = world.cam_attr
	add_child(menu_cam)
	for i in Net.MAX_PLAYERS:
		var r := CharRig.new()
		add_child(r)
		r.build()
		lineup.append(r)
	Game.trace("lineup")
	voice = Voice.new()
	add_child(voice)
	ui = UI.new()
	ui.voice = voice
	ui.main_ref = self
	add_child(ui)
	Game.trace("ui")
	ui.solo.connect(func(): Net.start_solo())
	# "Base" on the main menu: straight home, on foot
	ui.go_home.connect(func():
		_home_walk = true
		Net.start_solo())
	ui.host_team.connect(func(): Net.host())
	ui.join_team.connect(func(ip): Net.join_ip(ip))
	ui.start_night.connect(func():
		if Net.is_host():
			_host_start_night())
	ui.invite.connect(func(): Net.invite_friends())
	ui.leave.connect(_leave)
	ui.resume.connect(_resume)
	ui.skip_tutorial.connect(_skip_tutorial)
	ui.quit_game.connect(func(): Game.quit())
	ui.next_night.connect(func():
		if Net.is_host():
			_host_start_night())
	ui.go_base.connect(func():
		if Net.is_host():
			Net.to_all("base", null))
	ui.base_view.connect(func(v):
		_view = v
		if mode == Mode.LOBBY and folk():
			folk().look(v))
	ui.buy.connect(func(id): Net.to_host("buy", id))
	ui.look_changed.connect(_on_look_changed)
	ui.screen_changed.connect(_on_screen)
	Net.message.connect(_on_msg)
	voice.anchor_for = func(id: int) -> Node3D:
		return remotes.get(id) as Node3D if mode == Mode.PLAY else null
	Net.session_started.connect(_on_session)
	Net.session_ended.connect(func(reason):
		_go_menu()
		tell(reason, 9.0))
	Net.join_failed.connect(func(reason):
		if ui.screen == "join":
			ui.join_error(reason)
		else:
			_go_menu()
			tell(reason, 9.0))
	Net.roster_changed.connect(_on_roster)
	Game.gear_changed.connect(_on_gear_changed)
	Game.award.connect(func(id):
		ui.banner(String(Game.award_def(id).get("icon", "trophy")), Game.t("award_t") + "  " + Game.t("aw_" + id), Game.t("aw_" + id + "_d"))
		Game.play("goal", -15.0, 1.1))
	Game.chapter_done.connect(func(i): ui.story_card(i))
	Game.skill_point.connect(func():
		tell("%s %s" % [Game.t("sk_point"), Game.t("sk_point_d")], 7.0)
		Game.play("levelup", -15.0, 1.15))
	Game.level_up.connect(func(l):
		ui.banner("star", Game.t("level_up"), Game.t("level_up_sub") % [l, Game.rank_name(l), int(round((Game.bonus_mult() - 1.0) * 100.0))])
		Game.play("levelup", -14.0))
	Admin.start(self)
	ui.admin_given.connect(func(): Admin.start(self))
	_setup_ambience()
	Game.trace("ambience")
	_go_menu()
	Game.trace("menu")
	var lobby_id := Net.pending_steam_join()
	if lobby_id != 0:
		Net.join_steam.call_deferred(lobby_id)
	if _args.has("auto") or _args.has("solo"):
		Net.start_solo.call_deferred()
	elif _args.has("host"):
		Net.host.call_deferred()
	elif _args.has("join"):
		Net.join_ip.call_deferred(String(_args.join))
	if _args.has("screen"):
		_test_screen.call_deferred(String(_args.screen))
	# the trailer's shots are played from a script that stays at home (tools/ is not shipped)
	if _args.has("trailer") and ResourceLoader.exists("res://tools/store/film.gd"):
		var reel: Node = (load("res://tools/store/film.gd") as GDScript).new()
		reel.setup(self, String(_args.trailer))
		add_child(reel)
	if splash:
		Game.build_tick = Callable()
		if warm:
			await warm.prepare(func(t: float): splash.share = 0.8 + 0.19 * (1.0 - exp(-t / 6.0)))
			await warm.appear(self)
			warm.queue_free()
		else:
			splash.going.connect(func(): get_tree().root.disable_3d = false)
		set_process(true)
		set_process_unhandled_input(true)
		splash.finished.connect(Game.started)
		splash.game_ready()
		if Game.safe_mode:
			splash.finished.connect(func(): tell(Game.t("safe_mode"), 12.0))
	elif Game.safe_mode:
		tell.call_deferred(Game.t("safe_mode"), 12.0)

## What anybody may start the finished game with. All the rest is for trying things out here: money, gear, places;
## out there it works only where the maker's menu does.
const FOR_ALL := ["splash", "hang", "trace_start", "lang", "shot", "splash_shots", "quit_at"]

func _parse_args() -> void:
	Admin.look_up()
	for a in OS.get_cmdline_user_args():
		var s := String(a).trim_prefix("--")
		var kv := s.split("=", true, 1)
		if OS.has_feature("editor") or Admin.ok or FOR_ALL.has(kv[0]):
			_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if _args.has("adm"):
		Admin.ok = true

# --- menu, lobby and the character editor -----------------------------------------------------

func _go_menu() -> void:
	if world.map_id != Maps.world_id("bazis") and _frames > 0 and not _args.has("gear_show") and not _args.has("zoo") and not _args.has("trailer"):
		await _go_world(Maps.world_id("bazis"))
	if Net.mode != Net.Mode.NONE:
		var was_client := Net.mode == Net.Mode.CLIENT
		Net.leave()
		if was_client:
			Game.load_game()
	get_tree().paused = false
	mode = Mode.MENU
	world.night_on = false
	_set_place(Game.map)
	_roam = false
	_roam_at.clear()
	_roamers.clear()
	player.show_hands(true)
	running = false
	voice.stop()
	errands.clear()
	player.park()
	_clear_remotes()
	_radio_off()
	_score_k = 1.0
	Game.score_fade(1.0)
	RenderingServer.global_shader_parameter_set("lamp_pos", Vector4(0, -100, 0, 0))
	field.clear()
	shrooms.clear()
	aid.clear()
	_clear_hog()
	_clear_deer()
	world.clear_marks()
	menu_cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	world.set_rain(0.18)
	world.set_time(0.06)
	world.set_season_night(1)
	buyer.set_night(0.0)
	_menu_lineup()
	ui.show_screen("menu")
	Game.play_music("menu")

func _menu_lineup() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in lineup.size():
		var r: CharRig = lineup[i]
		r.visible = true
		# no names over their heads on the title screen: just the crew standing about
		if i == 0:
			r.set_look(Game.settings.look)
		else:
			var look := CharRig.random_look(rng)
			r.set_look(look)
			CharRig.fitting_name(look, rng)    # still drawn, so the same faces stand there as before
		r.set_name_tag("")
	_menu_gear(true)
	_place_lineup()

## The crew on the title screen is ready to go: we carry what we own, the others show off the rest.
func _menu_gear(on: bool) -> void:
	for i in lineup.size():
		var g := Vector2i(-1, 0)
		if on:
			g = [Vector2i(Gear.container_tier(), Gear.tool_tier()), Vector2i(2, 1), Vector2i(1, 2), Vector2i(4, 3), Vector2i(5, 4)][i]
		(lineup[i] as CharRig).equip(g.x, g.y)

func _team_lineup() -> void:
	_menu_gear(false)
	var ids: Array = Net.players.keys()
	ids.sort()
	for i in lineup.size():
		var r: CharRig = lineup[i]
		r.visible = i < ids.size() and (not _custom_cam or ids[i] == Net.me())
		if i < ids.size():
			var id: int = ids[i]
			r.set_look(Net.players[id].look)
			r.set_name_tag(Net.player_name(id))
	_place_lineup()

func _place_lineup() -> void:
	for i in lineup.size():
		var r: CharRig = lineup[i]
		var p: Vector3 = world.lineup_pos[i] if i < world.lineup_pos.size() else world.spawn + Vector3(i, 0, 0)
		r.position = Vector3(p.x, world.ground_y(p.x, p.z), p.z)
		r.rotation.y = PI + [0.25, 0.08, -0.1, -0.28, -0.42][i]
		r.set_lamp(false)
		r.set_first_person(false)
		r.play("idle")

func _on_look_changed() -> void:
	if mode == Mode.MENU or mode == Mode.LOBBY:
		var r: CharRig = lineup[0]
		if mode == Mode.LOBBY:
			var ids: Array = Net.players.keys()
			ids.sort()
			r = lineup[maxi(0, ids.find(Net.me()))]
		r.set_look(Game.settings.look)
		r.set_name_tag(Net.my_name() if mode == Mode.LOBBY else "")
	player.refresh_look()
	if Net.is_online():
		Net.update_look()

func _on_screen(s: String) -> void:
	voice.end_trial()
	if not s in ["play", "roam"]:
		talk.close()
	var was := _custom_cam
	_custom_cam = s == "custom"
	_turned = 0.0
	_turn_now = 0.0
	if _custom_cam == was or lineup.is_empty():
		return
	# alone before the mirror: the others would only stand behind the panel
	if mode == Mode.MENU:
		_menu_gear(not _custom_cam)      # nothing in hand while the clothes are being picked
		for i in range(1, lineup.size()):
			(lineup[i] as CharRig).visible = not _custom_cam
		_place_lineup()
	elif mode == Mode.LOBBY:
		_team_lineup()

func _go_lobby() -> void:
	if world.map_id != Maps.world_id("bazis"):
		await _go_world(Maps.world_id("bazis"))
	mode = Mode.LOBBY
	world.night_on = false
	_set_place(Game.map)
	_roam = false
	_roam_at.clear()
	ui.set_on_foot(false)
	_roamers.clear()
	player.show_hands(true)
	_clear_remotes()
	field.clear()
	shrooms.clear()
	aid.clear()
	_fest_over()
	_clear_hog()
	_clear_deer()
	world.clear_marks()
	world.set_rain(0.18)
	world.set_time(0.06)
	_score_k = 1.0
	Game.score_fade(1.0)
	_radio_off()
	RenderingServer.global_shader_parameter_set("lamp_pos", Vector4(0, -100, 0, 0))
	_view = "team"
	if _args.has("tab"):
		ui.set_base_tab.call_deferred(String(_args.tab))
	if _args.has("view"):                 # --view=village_ora: what the lobby looks at when the mouse is on that row
		(func(): ui.base_view.emit(String(_args.view))).call_deferred()
	running = false
	player.park()
	menu_cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_team_lineup()
	if folk() and bool(Game.debt.due):
		ui._base_tab = "team"             # that is where Mr. Pruitt is waiting
	ui.show_screen("lobby")
	if folk():
		folk().card = true
		folk().welcome()
	Game.play_music("menu")
	# an old save, or a page finished out of sight: grandpa's notebook catches up at the base
	if Net.is_host():
		var ch := int(Game.story.ch)
		Game.check_story()
		if int(Game.story.ch) != ch and Net.is_online():
			Net.to_all("progress", Game.progress_state())

## Builds another place and throws the old one away (the base is kept for when the team is back).
func _switch_world(id: String) -> void:
	if world.map_id == id:
		return
	field.clear()
	shrooms.clear()
	aid.clear()
	_clear_hog()
	_clear_deer()
	if cart:
		cart.free()
		cart = null
		player.cart = null
	var old := world
	remove_child(old)
	if old.map_id == Maps.world_id("bazis"):
		_base_cache = old
	else:
		old.free()
	if id == Maps.world_id("bazis") and _base_cache:
		world = _base_cache
		_base_cache = null
		add_child(world)
	else:
		world = Maps.make(id)
		world.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(world)
		world.build(2026)
	move_child(world, 0)
	_hook_world()
	field.setup(world)
	shrooms.setup(world)
	aid.setup(world, field)
	fest.stop()
	fest.setup(world, field, _snail_in_hand)
	_new_buyer()
	player.world = world
	player.camera.attributes = world.cam_attr
	menu_cam.attributes = world.cam_attr
	for rp in remotes.values():
		(rp as Node3D).position = world.spawn
	_sync_cart()
	_place_lineup()
	_cam_t = 0.0
	print("[world] ", id)

## The people at home (only where home is).
func folk() -> Folk:
	return (world as WorldBase).folk if world is WorldBase else null

func _new_buyer() -> void:
	buyer.free()
	buyer = Buyer.new()
	buyer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(buyer)
	buyer.build(world)

## The buyer drives over to where the pin is tonight.
func _set_place(id: String) -> void:
	if world.set_place(id):
		_new_buyer()
		buyer.set_night(world.night_factor())
		print("[place] ", world.place_id)

## The same, with the loading card up while the place is built.
func _go_world(id: String) -> void:
	while _switching != "":
		await get_tree().process_frame
	if world.map_id == id:
		return
	_switching = id
	ui.show_loading(Maps.title("bazis" if id == Maps.VALLEY else id))
	var blind := get_tree().root.disable_3d
	get_tree().root.disable_3d = true          # (nothing to be seen behind the card)
	var warm: WarmUp
	if not Game.plain:
		warm = WarmUp.new()
		add_child(warm)
	Game.build_tick = func(f: float):
		ui._loading_progress(lerpf(0.25, 0.85, f))
		if warm:
			warm.look()
	await get_tree().process_frame
	await get_tree().process_frame
	var ahead := Ahead.new(id)
	while not Game.plain and not ahead.here():
		ui._loading_progress(ahead.share() * 0.25)
		await get_tree().process_frame
	if world.map_id != id:
		_switch_world(id)
		ui.cards_held = false      # a bus show cut short by leaving the base
	Game.build_tick = Callable()
	if warm:
		await warm.prepare(func(t: float): ui._loading_progress(0.85 + 0.14 * (1.0 - exp(-t / 5.0))))
		if not blind:
			await warm.appear(self)
		warm.queue_free()
	else:
		get_tree().root.disable_3d = blind
	ui.hide_loading()
	_switching = ""

func _on_session(_is_host: bool) -> void:
	if Net.is_online():
		voice.start()
	if Net.mode == Net.Mode.SOLO and _args.has("auto"):
		_host_start_night()
	else:
		_go_lobby()

func _on_roster() -> void:
	if mode == Mode.LOBBY:
		_team_lineup()
		ui.refresh_lobby()
	if mode == Mode.PLAY or mode == Mode.END:
		_sync_remotes()
	if Net.is_host() and mode == Mode.PLAY and running and Net.players.size() > _crowd:
		_crowd = Net.players.size()
		Net.to_all("price", _crowd_price())
	if _args.has("host") and mode == Mode.LOBBY and Net.players.size() >= int(_args.get("wait", "2")):
		_host_start_night.call_deferred()

func _leave() -> void:
	if Net.is_host() and mode == Mode.PLAY and Net.mode == Net.Mode.SOLO:
		Game.save_game()
	_go_menu()

func _resume() -> void:
	get_tree().paused = false
	ui.show_screen("play")
	player.enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause"):
		if ui.page_busy():
			ui.close_page()
		elif mode == Mode.LOBBY and _roam:
			_stop_roam("")
		elif mode == Mode.LOBBY and ui.screen == "lobby":
			_start_roam()
		elif mode == Mode.PLAY and ui.screen == "play" and player.paper.wanted:
			player.paper.open(false)
		elif mode == Mode.PLAY and ui.screen == "play":
			player.enabled = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			if Net.mode == Net.Mode.SOLO:
				get_tree().paused = true
			ui.show_screen("pause")
		elif ui.screen == "film":
			pass
		elif ui.screen == "pause":
			_resume()
		elif ui.screen == "custom":
			ui.close_custom()
		elif ui.screen == "settings" or ui.screen == "join":
			ui.show_screen("pause" if mode == Mode.PLAY else ("lobby" if mode == Mode.LOBBY else "menu"))
	elif e.is_action_pressed("interact") and mode == Mode.LOBBY and ui.screen == "lobby" and not _roam and not _roam_at.is_empty() and not ui.page_busy():
		_start_roam()                      # E opened the book, E puts it away
	elif film and ui.screen == "film" and film.can_skip() and e.is_action_pressed("interact"):
		_film_over()
	elif e is InputEventMouseMotion and _custom_cam and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_turned += e.relative.x * 0.011
	elif e is InputEventMouseButton and e.pressed and mode == Mode.PLAY and ui.screen == "play" and not talk.busy():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# --- nights ----------------------------------------------------------------------------------

func _fresh_stats() -> Dictionary:
	return {"kg": 0.0, "pay": 0, "late_cut": 0, "squashed": 0, "picked": 0, "giants": 0, "slips": 0, "grove": 0, "early": 0.0}

const EARLY := 0.6                # "before eleven": so much of the night

## Host: what a kilogram fetches tonight. The more pickers there are the less, and it does not go up again
## when some of them leave.
func _crowd_price() -> int:
	return int(round(float(night.info.full) * Game.team_k(_crowd) / 10.0)) * 10

func _host_start_night() -> void:
	if _starting:
		return
	_starting = true
	if not Game.maps.has(Game.map):
		Game.map = "szel"
	# the night of the festival is up here in the valley, whatever the pin says
	var feast := Village.fest_ready() and not Maps.apart
	var where := Game.map if not feast or Game.map != "pince" else "szel"
	if world.map_id != Maps.world_id(where):
		Net.to_all("goto", Maps.world_id(where))
		await _go_world(Maps.world_id(where))
	_starting = false
	_set_place(FestNight.VAN_AT if feast else where)
	if Game.season_over():
		Game.season += 1
		Game.night = 1
		Game.season_kg = 0.0
		Village.gold_sets_off()
	# nobody paid the bailiff: he does not leave empty-handed
	var took := Village.before_night()
	if took != "":
		Game.gear_changed.emit()
	Game.save_game()
	var info := Game.night_info()
	info["map"] = where
	_crowd = Net.players.size()
	info["full"] = int(info.price)
	info.price = int(round(float(info.full) * Game.team_k(_crowd) / 10.0)) * 10
	var plan := FestNight.make_plan(world, int(info.seed), String(_args.get("fest", ""))) if feast else {}
	if not plan.is_empty():
		# the sky is clearing: everybody wants to see it
		info.rain = minf(float(info.rain), 0.26)
		info.shower = false
		info.sky = ""
		print("[fest] it is at ", plan.where, " (", plan.x, ", ", plan.z, "), track of ", (plan.way as PackedVector2Array).size())
	if _args.has("rain"):
		info.rain = float(_args.rain)
	if _args.has("sky"):
		info.sky = String(_args.sky)
		info.sky_at = float(_args.get("sky_at", "0.25"))
		info.sky_to = float(info.sky_at) + 0.5
	var goal := Game.goal_for_night(Game.night, Net.players.size())
	if not plan.is_empty():
		goal = {"kind": "fest", "target": 1, "reward": 0}
	buckets.clear()
	for id in Net.players:
		buckets[id] = []
	var d := {"info": info, "goal": goal, "len": Game.round_length(world.snail_reach > 0.0), "progress": Game.progress_state(), "t": 0.0, "took": took}
	if _args.has("k"):
		d.t = float(_args.k) * float(d.len)
	if not plan.is_empty():
		d["fest"] = plan
	# the handcart waits by the house with five empty buckets on it
	cart_by = 0
	cart_load = [[], [], [], [], []] if Game.gear_lv("cart") > 0 else []
	if not cart_load.is_empty():
		d["cart"] = _cart_state("home")
	field.rng.seed = int(info.seed)
	d["shrooms"] = shrooms.host_make(int(info.seed))
	found.clear()
	Net.to_all("night", d)
	field.set_conditions(maxf(float(info.rain), world.damp_min), Net.players.size(), 0.0)
	field.near = [world.spawn]
	field.gear_k = Gear.crowd_k()
	_hog_at = float(d.len) * (randf_range(0.03, 0.06) if Game.garden.has("compost") else randf_range(0.12, 0.28))
	if _args.has("hog"):
		_hog_at = float(_args.hog)
	_deer_at = float(d.len) * randf_range(0.2, 0.36)
	if _args.has("deer"):
		_deer_at = float(_args.deer)
	tally.clear()
	_combo.clear()
	# most nights a downpour drives a crowd of snails out, once, somewhere past the middle
	_rush_at = float(d.len) * randf_range(0.42, 0.72) if randf() < 0.75 and plan.is_empty() else -1.0
	if _args.has("rush"):
		_rush_at = float(_args.rush)
	var add := field.host_spawn(0.0, true)
	if not plan.is_empty():
		add.push_front(FestNight.make_snail(field, plan, world))
	Net.to_all("snail_add", add)

## The cellar has just been bought: what it needs is read in small steps, then it is put together.
func _dig() -> void:
	var w := world as WorldValley
	if w == null or w.cellar or not Maps.unlocked("pince"):
		return
	var ahead := Ahead.new("pince")
	while not ahead.here():
		await get_tree().process_frame
	if world == w:
		world.dig()

func _begin_night(d: Dictionary) -> void:
	if not Net.is_host():
		Game.apply_progress(d.progress)
	var where := String(d.info.get("map", "szel"))
	if world.map_id != Maps.world_id(where):
		# the host's "goto" may still be on its way: build the place right here
		ui.show_loading(Maps.title(where))
		_switch_world(Maps.world_id(where))
		ui.hide_loading()
	world.dig()
	_place = where
	var feast := d.has("fest")
	_set_place(FestNight.VAN_AT if feast else where)
	world.night_on = true
	night = d
	_fest_over()
	world.feast = feast
	fest.start(d.get("fest", {}))
	if feast:
		crowd = FestCrowd.new()
		fest.add_child(crowd)
		crowd.setup(world, fest, (world as WorldValley).things.stage)
	fest.known = bool(d.get("fest_known", false))
	for h in d.get("fest_looked", []):
		fest.looked[String(h)] = true
	buyer.fest(feast)
	buyer.set_price(int(d.info.get("price", 0)))
	world.refresh_folk()
	length = float(d.len)
	t = float(d.get("t", 0.0))
	running = true
	night_stop = bool(d.get("stop", false))
	beasts_now = false
	stats = d.get("stats", _fresh_stats())
	field.clear()
	shrooms.clear()
	aid.clear()
	_clear_hog()
	_clear_deer()
	field.time = t
	shrooms.load_list(d.get("shrooms", []))
	aid.load_list(d.get("baits", []))
	_warned_of = 0
	player.refresh_gear()                # (tonight's cowbells)
	_rain_boost = Vector2(-1.0, 0.0)
	_sky_told = false
	_lures.clear()
	field.lure_pts = []
	field.sense(Vector3.ZERO, 0.0, 0.0)
	player.fx.clear()
	player.fx_len.clear()
	world.clear_marks()
	world.set_season_night(Game.night)
	get_tree().paused = false
	mode = Mode.PLAY
	# the handcart only comes out at night: in the lobby it stands in the shed
	_sync_cart()
	if d.has("cart"):
		_on_cart(d.cart)
	if d.has("rides"):
		rides.load_state(d.rides)
	if typeof(d.get("bikes")) == TYPE_ARRAY:
		bikes.load_state(d.bikes)
	if Net.is_host():
		birds.begin(length)
		if _args.has("birds"):
			birds.at = float(_args.birds)
	elif typeof(d.get("birds")) == TYPE_ARRAY:
		birds.load_state(d.birds)
	if d.has("errands"):
		errands.on_msg("errand", 0, ["", "sync", 0, d.errands, "", 0])
	for h in d.get("doors", []):
		world.use("door:%s:1" % String(h))
	_roam = false
	_roam_at.clear()
	_roamers.clear()
	player.show_hands(true)
	for r in lineup:
		(r as CharRig).visible = false
	var ids: Array = Net.players.keys()
	ids.sort()
	var idx := maxi(0, ids.find(Net.me()))
	var start := world.spawn + Vector3(-1.2 + idx * 1.0, 0, 0.3 * (idx % 2))
	player.spawn_at(start, 0.15 - idx * 0.1)
	player.set_bucket([])
	player.set_lamp(false)
	player.end_inspect()
	player.enabled = true
	player.camera.current = true
	if _args.has("pose"):
		var p := String(_args.pose).split(",")
		player.spawn_at(Vector3(float(p[0]), 0, float(p[1])), float(p[2]))
		if p.size() > 3:
			player.pitch = float(p[3])
	if _args.has("lamp"):
		player.set_lamp(true)
	_sync_remotes()
	ui.set_goal(d.goal)
	ui.show_screen("play")
	ui.show_intro(Game.date_text(), Game.t("season_n") % Game.season + "  ·  " + Game.t("night_of") % [Game.night, Game.nights_in_season()] + "  ·  " + (Game.t("fest_night") if feast else Maps.title(where)))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.play_music("night")
	if not feast:
		buyer.start_radio()              # (that night the band plays)
		if world is WorldValley and Village.has("radio"):
			(world as WorldValley).things.works.play(true)
			_on_air = OnAir.new(d.info, length, Village.has("viztorony") and float(d.info.rain) < Village.WATER_MIN - 0.03)
	if String(d.get("took", "")) != "":
		ui.banner("danger", Game.t("ban_took_t"), Game.t("ban_took") % Village.thing(String(d.took)))
		Game.play("locked", -2.0, 0.8)
	_warned = false
	_warned_hint = false
	_dark = false
	_goal_shown = false
	_hint = ""
	rain = _rain_at(t / length)
	world.set_time(t / length)
	world.set_rain(rain)
	# test runs only get the lesson when they ask for it (--tut)
	var want_tut := _args.has("tut") if Game.no_save else Tutorial.wanted()
	if want_tut and not tut.active and world.outdoors:
		tut.start()
	var hk := "hint_start_" + where
	if not Game.TXT.has(hk):
		hk = "hint_start"
	if feast:
		_show_hint("hint_fest", 16.0, true)
	elif Game.night <= 2 or not _hints_seen.has(hk):
		_show_hint(hk, 9.0)

## W-SLOW reads something out: on Earl's radio, and from the horn on the station's own wall.
func _announce() -> void:
	var said: Array = _on_air.step(t) if _on_air else []
	if said.is_empty():
		return
	print("[air] %.1f s: " % t, said[0])
	(world as WorldValley).things.works.on_air(said[0])
	buyer.on_air(said[0], Game.t("q_radio_%d" % (1 + absi(int(night.info.seed)) / 7 % 2)) if said[1] and t < 30.0 else "")

func _radio_off() -> void:
	buyer.radio.stop()
	_on_air = null
	if world is WorldValley:
		(world as WorldValley).things.works.play(false)

## Weather is worked out the same way on every machine from the night's settings.
func _rain_at(k: float) -> float:
	var info: Dictionary = night.get("info", {})
	var base := float(info.get("rain", 0.4))
	var r := base * (0.85 + 0.15 * sin(k * 9.0 + base * 5.0))
	if bool(info.get("shower", false)):
		var at := float(info.get("shower_at", 0.5))
		if k > at and k < at + 0.2:
			r += 0.6 * sin((k - at) / 0.2 * PI)
	var sky := _sky_at(k)
	r = lerpf(lerpf(r, 1.0, sky.x), minf(r, 0.16), sky.y)
	return clampf(r, 0.0, 1.0)

## How much of a thunderstorm (x) and how much fog (y) there is at this point of the night, 0..1.
func _sky_at(k: float) -> Vector2:
	var info: Dictionary = night.get("info", {})
	var what := String(info.get("sky", ""))
	if what == "" or not world.has_sky():
		return Vector2.ZERO
	var at := float(info.get("sky_at", 0.3))
	var to := float(info.get("sky_to", 0.8))
	var v := smoothstep(at, at + 0.07, k) * (1.0 - smoothstep(to - 0.07, to, k))
	return Vector2(v, 0.0) if what == "storm" else Vector2(0.0, v)

## Lobby: leave the team panel and walk about the base, into the caravan and round the garden.
func _hook_world() -> void:
	if world is WorldBase and not (world as WorldBase).vehicle_show.is_connected(_on_vehicle_show):
		(world as WorldBase).vehicle_show.connect(_on_vehicle_show)
		folk().spoke.connect(func(who: String, words: String, secs: float):
			if who == "":
				ui.say_no_more()
				return
			ui.say_card(Game.t("who_" + who), "„" + words + "”" if Game.settings.lang == "hu" else "\u201c" + words + "\u201d", secs))

## The caravan being traded up for the bus: look at it, keep everyone out of the new walls, cheer.
func _on_vehicle_show(phase: String) -> void:
	match phase:
		"start":
			if mode == Mode.LOBBY and not _roam:
				_view = "caravan"
			ui.cards_held = true
			tell(Game.t("bus_build"))
		"swap":
			if _roam and (world as WorldBase).in_vehicle(player.position):
				player.spawn_at((world as WorldBase).vehicle_exit(), 0.0)
			if mode == Mode.LOBBY:
				ui.refresh_lobby()
		"done":
			ui.cards_held = false
			ui.banner("star", Game.t("bus_built_t"), Game.t("bus_built"))
			Game.play("goal", -14.0, 1.0)

func _start_roam() -> void:
	if mode != Mode.LOBBY or _roam:
		return
	_roam = true
	if folk():
		folk().card = false
		folk().look("team")
	var ids: Array = Net.players.keys()
	ids.sort()
	var r: CharRig = lineup[clampi(ids.find(Net.me()), 0, lineup.size() - 1)]
	player.world = world
	player.set_bucket([])
	player.set_lamp(false)
	player.end_inspect()
	if _roam_at.is_empty():
		player.spawn_at(r.global_position, 0.0)
		player.pitch = -0.08
	else:
		player.spawn_at(_roam_at[0], float(_roam_at[1]))
		player.pitch = float(_roam_at[2])
	player.show_hands(false)
	player.enabled = true
	player.camera.current = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.show_screen("roam")
	Game.play("click", -8.0)

func _use_tab(id: String) -> String:
	for it in world.interactables:
		if String(it.id) == id:
			return String(it.get("tab", ""))
	return ""

## Back to the team panel, on the tab of whatever was used (or the one shown before).
func _stop_roam(tab: String) -> void:
	rides.bail()
	bikes.bail()
	_roam = false
	_shop(0.0)
	_shop_told.clear()
	_roam_at = [player.position, player.yaw, player.pitch]
	player.show_hands(true)
	player.park()
	Net.stream("pl", player.net_state())
	menu_cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_cam_t = 0.0
	if folk():
		folk().card = true
	ui.set_on_foot(true)
	ui.show_screen("lobby")
	if tab != "":
		ui.set_base_tab(tab)
		Game.play("click", -8.0)

## Every frame in the lobby: who stands in the line-up and who walks about, and our own walk.
func _lobby_walk(dt: float) -> void:
	for id in _roamers.keys():
		var gone := not Net.players.has(id) or _real_t - float(_roamers[id]) > 0.8
		if not gone and remotes.has(id):
			gone = (remotes[id] as RemotePlayer)._target.y < -20.0   # they went back to the panel
		if gone:
			_roamers.erase(id)
			if remotes.has(id):
				(remotes[id] as Node).queue_free()
				remotes.erase(id)
	var ids: Array = Net.players.keys()
	ids.sort()
	for i in lineup.size():
		if i < ids.size():
			var id: int = ids[i]
			(lineup[i] as CharRig).visible = not _roamers.has(id) and not (id == Net.me() and _roam)
	if not _roam:
		return
	world.follow(_eyes())
	ui.set_roam_prompt(player.prompt)
	_shop(dt)
	_send_t += dt
	if _send_t > 1.0 / 15.0:
		_send_t = 0.0
		Net.stream("pl", player.net_state())

# --- the shop in the shed, on foot ------------------------------------------------------------------

var _shop_at := -1                      # which of Shed.PLACES we look at
var _shop_t := 0.0                      # and for how long
var _shop_wait := 0.0                   # one press, one purchase
var _shop_told := {}                    # what the master has told us about on this walk

## What we look at on the shed's wall comes forward, its card opens, and the master says what it is good for.
func _shop(dt: float) -> void:
	var w := world as WorldBase
	if w == null or w.shed == null:
		return
	var i := int(player.use_target.get("shed", -1)) if _roam else -1
	if i != _shop_at:
		_shop_at = i
		_shop_t = 0.0
		w.shed.show_place(i)
	ui.home.set_item(_shop_card(i) if i >= 0 else {})
	_shop_wait = maxf(0.0, _shop_wait - dt)
	if i < 0:
		return
	_shop_t += dt
	var p: Dictionary = Shed.PLACES[i]
	if _shop_t > 0.6 and not _shop_told.has(i) and int(p.step) > int(Game.lv[p.lv]) and folk().tell_of(String(p.lv), int(p.step)):
		_shop_told[i] = true

func _shop_card(i: int) -> Dictionary:
	var p: Dictionary = Shed.PLACES[i]
	var id := String(p.lv)
	var step := int(p.step)
	var own := int(Game.lv[id])
	var price := Game.step_cost(id, step)
	var d := {"icon": Game.step_icon(id, step), "name": Game.step_name(id, step), "have": own, "of": Game.steps_of(id),
		"rows": Game.step_rows(id, step), "price": price, "state": "buy", "note": ""}
	if String(Game.debt.seized) == id and step >= own:
		d.state = "held"
		d.note = Game.t("seized_note")
	elif step <= own:
		d.state = "own"
		d.note = Game.t("shop_in_use" if step == own else "shop_ours")
	elif step > own + 1:
		d.state = "later"
		d.note = Game.t("shop_first") % Game.step_name(id, step - 1)
	elif Game.money < price:
		d.state = "poor"
		d.note = Game.t("shop_short") % Game.fmt_money(price - Game.money)
	return d

func _shop_buy(i: int) -> void:
	var st := String(_shop_card(i).state)
	if st == "buy":
		if _shop_wait <= 0.0:
			_shop_wait = 1.0
			Net.to_host("buy", String(Shed.PLACES[i].lv))
	elif st != "own":
		ui.home.refuse()
		Game.play("locked", -9.0, 1.15)
		if st == "poor":
			folk().too_dear()

## Everyone's character moves its mouth while that player talks on voice chat, or answers somebody (talk.gd).
func _mouths() -> void:
	if mode == Mode.PLAY or mode == Mode.LOBBY:
		if player and player.rig:
			player.rig.talk = voice.level_of(Net.me())
		for id in remotes:
			var rp := remotes[id] as RemotePlayer
			rp.rig.talk = maxf(voice.level_of(id), rp.mouth())
	if mode == Mode.LOBBY:
		var ids: Array = Net.players.keys()
		ids.sort()
		for i in lineup.size():
			(lineup[i] as CharRig).talk = voice.level_of(int(ids[i])) if i < ids.size() else 0.0
	if _args.has("face") and mode == Mode.MENU:
		# test renders: one character's face up close (--face=0..3, --face_mouth=vigyor, --face_side=0.4)
		var fr := lineup[int(_args.face)] as CharRig
		if _args.has("face_mouth") and fr.look.mouth != String(_args.face_mouth):
			var lk := fr.look.duplicate()
			lk.mouth = String(_args.face_mouth)
			lk.hat = String(_args.get("face_hat", lk.hat))
			fr.set_look(lk)
		var fwd := fr.global_basis * Vector3(0, 0, -1)
		var side := fr.global_basis * Vector3(1, 0, 0)
		var head := fr.global_position + Vector3(0, 0.97, 0)
		var dist := float(_args.get("face_dist", "0.62"))
		_cam_override = [head + (fwd + side * float(_args.get("face_side", "0.0"))).normalized() * dist + Vector3(0, 0.04, 0), head]
		ui.visible = false
	if _args.has("talk"):
		# test renders: everyone chatters, or holds the mouth open by the given amount
		for r in lineup:
			var v := float(_args.talk)
			if v > 1.0:
				(r as CharRig).talk = 0.7
			else:
				(r as CharRig).mouth_force = v

func _process(dt: float) -> void:
	_frames += 1
	if _home_walk and mode == Mode.LOBBY and not _roam:
		_home_walk = false
		_start_roam()
	_real_t += dt
	_test_hooks()
	voice.spatial = mode == Mode.PLAY
	_mouths()
	if get_tree().paused:
		return
	_ambience(dt)
	if mode == Mode.MENU or mode == Mode.LOBBY:
		if mode == Mode.LOBBY:
			rides.step(dt)
			bikes.step(dt)
			_lobby_walk(dt)
			errands.step(dt)
			_shut_doors(dt)
			ui.set_errands(errands.lines() if _roam else [])
			if _roam:
				_keep_apart()
				world.people = _feet()
				if _args.has("photo"):
					_photo(_real_t)
		if not _roam:
			_menu_camera(dt)
		if hog:
			hog.animate(dt)       # store art: the hedgehog posing on the menu meadow
		if not _deer_zoo.is_empty():
			_deer_zoo_step(dt)
		if not _art_lamps.is_empty():
			var l := _art_lamps[0] as SpotLight3D
			RenderingServer.global_shader_parameter_set("lamp_pos", Vector4(l.global_position.x, l.global_position.y, l.global_position.z, 1.0))
			RenderingServer.global_shader_parameter_set("lamp_dir", -l.global_basis.z.normalized())
		return
	if mode != Mode.PLAY:
		return
	if running and not night_stop:
		t = minf(t + dt, length)
	var k := clampf(t / length, 0.0, 1.0)
	world.set_time(k if film == null else maxf(k, 0.62))     # (rockets want a dark sky)
	var r := clampf(_rain_at(k) + _rain_boost_k(), 0.0, 1.0) if film == null else maxf(0.0, rain - dt * 0.12)
	if absf(r - rain) > 0.004:
		rain = r
		world.set_rain(rain)
	sky = _sky_at(k) if film == null else Vector2.ZERO
	world.set_sky(sky.x, sky.y)
	if _on_air and running:
		_announce()
	if not _sky_told and maxf(sky.x, sky.y) > 0.25 and running and world.outdoors:
		_sky_told = true
		var w := "storm" if sky.x > sky.y else "fog"
		ui.banner(w, Game.t(w + "_t"), Game.t(w + "_d"))
		if w == "storm":
			world.lightning()
			get_tree().create_timer(0.9).timeout.connect(func(): Game.play("thunder", -1.0, 0.8))
	if film:
		film.step(dt)
	world.follow(film.cam.global_position if film else _eyes() if _photo_from == Vector3.INF else _photo_from)
	_keep_apart()
	var pos := _feet()
	world.set_players(pos)
	buyer.set_night(world.night_factor())
	var lp := player.lamp.global_position
	RenderingServer.global_shader_parameter_set("lamp_pos", Vector4(lp.x, lp.y, lp.z, 1.0 if player.lamp_on and player.lamp.visible else 0.0))
	RenderingServer.global_shader_parameter_set("lamp_dir", -player.lamp.global_basis.z.normalized())
	# the score steps back when you walk up to the van and its radio
	var dv := player.global_position.distance_to(world.scale_pos)
	var loud := clampf((dv - 5.0) / 9.0, 0.2, 1.0)
	if crowd:
		loud = 0.0 if film else minf(1.0, maxf(0.0, player.global_position.distance_to(crowd.at.origin) - 12.0) / 30.0)
	_score_k = move_toward(_score_k, loud, dt * 0.7)
	Game.score_fade(_score_k * (1.0 - 0.55 * voice.over))
	field.time = t
	_mushrooms(dt)
	_from_home(dt, k)
	if Net.is_host() and running:
		field.set_conditions(maxf(rain, world.damp_min), Net.players.size(), k)
		field.near = pos
		var fwd: Array = [Vector3(-sin(player.yaw), 0, -cos(player.yaw))]
		for rp in remotes.values():
			var ry: float = (rp as Node3D).rotation.y
			fwd.append(Vector3(-sin(ry), 0, -cos(ry)))
		field.near_fwd = fwd
		field.storm = sky.x
		field.fog = sky.y
		var add := field.host_spawn(dt)
		add.append_array(field.host_sky(dt))
		add.append_array(field.host_walls(dt, Net.players.size()))
		if add.size() > 0:
			Net.to_all("snail_add", add)
		_far_t += dt
		if _far_t > 1.5:
			_far_t = 0.0
			var lone := field.host_left_behind()
			lone.append_array(field.host_sky_over())
			if not lone.is_empty():
				Net.to_all("snail_far", lone)
			_beasts_left_behind(pos)
		var sh := shrooms.host_regrow(t)
		if sh.size() > 0:
			Net.to_all("shroom_add", sh)
		_fix_t += dt
		if _fix_t > 2.0:
			_fix_t = 0.0
			# in pieces of 64 snails (1 KB), each under one network packet
			var fix := field.corrections()
			for at in range(0, fix.size(), 256):
				Net.stream("snail_fix", fix.slice(at, at + 256))
		_clock_t += dt
		if _clock_t > 4.0:
			_clock_t = 0.0
			Net.stream("clock", t)
		if _rush_at >= 0.0 and t >= _rush_at and t < length - 20.0 and world.has_sky():
			_rush_at = -1.0
			Net.to_all("rush", RUSH_SECS)
		field.rush = 1.0 if t < _rush_until else 0.0
		_flash_cd -= dt
		if rain > 0.7 and world.has_sky() and _flash_cd <= 0.0 and randf() < dt * (0.08 + 0.32 * sky.x):
			_flash_cd = lerpf(14.0, 4.5, sky.x)
			Net.to_all("flash", randf_range(1.2, 3.8))
		if t >= length and not fest.holds_midnight(dt):
			_host_end_night()
	_fest_step(dt)
	_hedgehog(dt, pos)
	_deer_step(dt, pos)
	birds.step(dt)
	pairs.step(dt)
	rides.step(dt)
	bikes.step(dt)
	errands.step(dt)
	_shut_doors(dt)
	ui.set_errands(errands.lines())
	if _args.has("photo"):
		_photo(t)
	_cart_step()
	_send_t += dt
	if _send_t > 1.0 / 15.0:
		_send_t = 0.0
		Net.stream("pl", player.net_state())
	_team_t -= dt
	if _team_t <= 0.0:
		_team_t = 0.25
		_update_team()
		ui.set_weather(rain if world.outdoors else -1.0, field.snails.size(), sky)
	_hints(dt)
	_tutorial(dt)
	_scribble()
	var gp := _goal_progress()
	ui.update_goal(gp[0], gp[1], gp[2])
	if gp[1] and not _goal_shown:
		_goal_shown = true
		ui.banner("trophy", Game.t("goal_banner"), Game.goal_text(night.goal))
		Game.play("goal", -15.0)
	ui.cam = player.camera
	player.hands_off = ui.page_busy()
	if world.outdoors:
		ui.set_pockets(Game.lettuce if Game.lettuce + Game.lettuce_per_night() > 0 else -1, aid.cans if Game.garden.has("barrel") else -1)
	else:
		ui.set_pockets(-1, -1)
	ui.update_hud(k, length - t, player, _hint)
	ui.set_mic(voice.talking, voice.level)

## Where the picture is taken from.
func _eyes() -> Vector3:
	return admin.cam.global_position if admin and admin.cam else player.camera.global_position

## The maker's menu has moved the clock or the weather: the same on every machine.
func _on_admin(d: Dictionary) -> void:
	if d.has("t"):
		t = clampf(float(d.t), 0.0, length - 1.0)
		field.time = t
		for s: Snail in field.snails.values():
			s.born = minf(s.born, t - 6.0)       # (they were out before, they are out now)
	if d.has("stop"):
		night_stop = bool(d.stop)
	if typeof(d.get("info")) == TYPE_DICTIONARY and night.has("info"):
		(night.info as Dictionary).merge(d.info, true)
		_sky_told = false

## House doors everybody has walked away from fall shut: the host sees to it, for all.
func _shut_doors(dt: float) -> void:
	_door_t -= dt
	if _door_t > 0.0 or not Net.is_host() or not world is WorldValley:
		return
	_door_t = 2.0
	var hs := (world as WorldValley).things.homes
	if hs.open_doors().is_empty():
		return
	for house: String in hs.forgotten(_feet()):
		Net.to_all("used", ["door:%s:0" % house, 0])

## Where all of us stand.
func _feet() -> Array:
	var out: Array = [player.global_position]
	for rp in remotes.values():
		out.append((rp as Node3D).global_position)
	return out

## Where everybody is, for the map in our hands.
func _scribble() -> void:
	if not player.paper.wanted:
		return
	var out: Array = []
	if buyer.visible:
		var there := world.on_map(world.van_pos)
		out.append([there.x, there.z, 0.0, PaperMap.VAN, Color(0.62, 0.07, 0.04), Game.t("map_buyer")])
	if player.lost_at != Vector3.INF:
		out.append([player.lost_at.x, player.lost_at.z, 0.0, PaperMap.BUCKET, Color(0.10, 0.20, 0.52), Game.t("map_bucket")])
	for id in remotes:
		var rp := remotes[id] as RemotePlayer
		if rp.visible and Net.players.has(id):
			var there := world.on_map(rp.position)
			out.append([there.x, there.z, 0.0, PaperMap.FRIEND, Color.html(String(Net.players[id].look.get("top_color", "f2c230"))), Net.player_name(id)])
	for h: String in fest.open_haunts():
		out.append([FestNight.HAUNTS[h].x, FestNight.HAUNTS[h].y, 0.0, PaperMap.ASK, Color(0.70, 0.06, 0.05), ""])
	if fest.known:
		var st := fest.podium()
		if st != Vector3.INF:
			out.append([st.x, st.z, 0.0, PaperMap.GOAL, Color(0.10, 0.42, 0.16), Game.t("v_szinpad")])
		if fest.by == 0 and fest.at != Vector3.INF:
			out.append([fest.at.x, fest.at.z, 0.0, PaperMap.ASK, Color(0.80, 0.50, 0.02), ""])
	for id: String in Village.PAGES:
		if Game.pages_wanted() and world.page_at(id) != Vector3.INF:
			var p := world.on_map(world.page_at(id))
			out.append([p.x, p.z, 0.0, PaperMap.ASK, Color(0.70, 0.06, 0.05), ""])
	out.append_array(errands.marks(PaperMap.MARKS - 1 - out.size()))
	out.append([player.position.x, player.position.z, -player.yaw, PaperMap.ME, Color(0.42, 0.06, 0.62), ""])
	player.paper.scribble(out)

## Mushrooms grow with the rain; the ones eaten tonight keep doing their thing.
func _mushrooms(dt: float) -> void:
	shrooms.grow(dt, maxf(rain, world.damp_min))
	var pts: Array = []
	for id in _lures.keys():
		if t > float(_lures[id]):
			_lures.erase(id)
		elif id == Net.me():
			pts.append(player.global_position)
		elif remotes.has(id):
			pts.append((remotes[id] as Node3D).global_position)
	pts.append_array(aid.points())
	field.lure_pts = pts
	_sense_t -= dt
	if _sense_t <= 0.0:
		_sense_t = 0.2
		var keen := Game.skill_lv("sharp")
		if player.fx.has("eye"):
			field.sense(player.global_position, 18.0, 1.0)
		else:
			field.sense(player.global_position, Game.SHARP_R[keen], 0.0 if keen == 0 else 0.42)

## What the garden, the shop and the church clock are good for at night (see NightAid).
func _from_home(dt: float, k: float) -> void:
	var up := aid.step(dt, t, Net.is_host() and running)
	if Net.is_host() and running:
		up.append_array(aid.host_find(t, hog))
	if not up.is_empty():
		Net.to_all("snail_add", up)
	if running and aid.bell(k, length - t, (world as WorldValley).things if world is WorldValley else null):
		_show_hint("hint_bell", 10.0)
	aid.clank(dt, deer)

## Q or R: is there a lettuce left, or water in the can?
func _tend(what: String) -> void:
	if not world.outdoors:
		return
	if what == "bait":
		if Game.lettuce > 0:
			player.tend("lay")
		else:
			_show_hint("hint_no_lettuce", 5.0, true)
			Game.play("click", -8.0, 0.7)
	elif not Game.garden.has("barrel"):
		_show_hint("hint_no_barrel", 5.0, true)
		Game.play("click", -8.0, 0.7)
	elif aid.cans > 0:
		aid.cans -= 1
		player.tend("pour")
	else:
		_show_hint("hint_no_water", 5.0, true)
		Game.play("click", -8.0, 0.7)

## Esőhívás: how much harder it rains right now.
func _rain_boost_k() -> float:
	var u := t - _rain_boost.x
	if _rain_boost.x < 0.0 or u < 0.0 or u > _rain_boost.y:
		return 0.0
	return 0.55 * smoothstep(0.0, 4.0, u) * (1.0 - smoothstep(_rain_boost.y - 6.0, _rain_boost.y, u))

func _menu_camera(dt: float) -> void:
	_cam_t += dt
	if not _cam_override.is_empty():
		menu_cam.look_at_from_position(_cam_override[0], _cam_override[1], Vector3.UP)
		world.follow(menu_cam.global_position)
		return
	var view: Array = world.cam_views.get(_view if mode == Mode.LOBBY else "team", world.cam_views.get("team", [Vector3(0, 1.2, 5), Vector3(0, 1, 0)]))
	var from: Vector3 = view[0]
	var at: Vector3 = view[1]
	from.y += world.ground_y(from.x, from.z)
	at.y += world.ground_y(at.x, at.z)
	from.x += sin(_cam_t * 0.07) * 0.25
	if _custom_cam:
		var r: CharRig = lineup[0]
		if mode == Mode.LOBBY:
			var ids: Array = Net.players.keys()
			ids.sort()
			r = lineup[maxi(0, ids.find(Net.me()))]
		var rp := r.global_position
		_turned += Input.get_axis("look_left", "look_right") * dt * 2.6
		_turn_now = lerpf(_turn_now, _turned, minf(1.0, dt * 12.0))
		r.rotation.y = PI + 0.25 + _turn_now
		from = rp + Vector3(0.95, 1.0, 2.1)
		at = rp + Vector3(0.55, 0.78, 0)
	menu_cam.global_position = menu_cam.global_position.lerp(from, minf(1.0, dt * 3.0)) if _cam_t > 0.1 else from
	_cam_at = _cam_at.lerp(at, minf(1.0, dt * 3.0)) if _cam_t > 0.1 else at
	menu_cam.look_at(_cam_at, Vector3.UP)
	world.follow(menu_cam.global_position)
	_wave_t -= dt
	if _wave_t <= 0.0:
		_wave_t = randf_range(5.0, 9.0)
		var r2: CharRig = lineup[randi() % lineup.size()]
		if r2.visible:
			r2.play("wave", 0.2)

func _update_team() -> void:
	var rows: Array = []
	var ids: Array = Net.players.keys()
	ids.sort()
	for id in ids:
		var fill := 0.0
		if id == Net.me():
			fill = player.bucket_kg / player.capacity()
		elif remotes.has(id):
			fill = (remotes[id] as RemotePlayer).fill_k
		rows.append([Net.player_name(id), clampf(fill, 0.0, 1.0), voice.is_speaking(id)])
	ui.set_team(rows)

func _goal_progress() -> Array:
	var g: Dictionary = night.get("goal", {})
	if g.is_empty() or stats.is_empty():
		return [0.0, false, false]
	var tgt := float(g.target)
	match String(g.kind):
		"kg":
			var p := float(stats.kg)
			return [p, p >= tgt, false]
		"careful":
			var p := float(stats.picked)
			var failed: bool = int(stats.squashed) > 0
			return [p, not failed and p >= tgt, failed]
		"big":
			var p := float(stats.giants)
			return [p, p >= tgt, false]
		"grove":
			var p := float(stats.get("grove", 0))
			return [p, p >= tgt, false]
		"early":
			var p := float(stats.get("early", 0.0))
			return [p, p >= tgt - 0.005, p < tgt - 0.005 and t > length * EARLY]
		"steady":
			var p := float(stats.picked)
			var failed: bool = int(stats.get("slips", 0)) > 0
			return [p, not failed and p >= tgt, failed]
		"fest":
			return [1.0 if _fest_how == "stage" else 0.0, _fest_how == "stage", _fest_how == "sold"]
	return [0.0, false, false]

## The buyer's maths for one bucket: every snail goes on the scale and is paid by weight.
func _sale(b: Array, price: int) -> Dictionary:
	var kg := 0.0
	for e in b:
		kg += Snail.weight_g(float(e[0]), int(e[1])) / 1000.0
	return {"kg": kg, "pay": int(round(kg * price * Game.bonus_mult() * (Village.GOLD_K if Village.perk(Snail.Species.GOLDEN) else 1.0)))}

func _host_end_night(how := "") -> void:
	running = false
	pairs.host_over()
	var price := int(night.info.price)
	for id in buckets:
		var b: Array = buckets[id]
		if b.is_empty():
			continue
		var s := _sale(b, price)
		_tal(id, "kg", float(s.kg))
		var cut := int(round(s.pay * 0.3))
		stats.kg += s.kg
		stats.pay += s.pay
		stats.late_cut += cut
		Game.add_money(int(s.pay) - cut)
		buckets[id] = []
	var left := _cart_snails()
	if not left.is_empty():
		var s := _sale(left, price)
		var cut := int(round(s.pay * 0.3))
		stats.kg += s.kg
		stats.pay += s.pay
		stats.late_cut += cut
		Game.add_money(int(s.pay) - cut)
		cart_load = [[], [], [], [], []]
	var gp := _goal_progress()
	var goal_done: bool = gp[1]
	var clean := 0
	if int(stats.squashed) == 0 and float(stats.kg) > 0.0:
		clean = int(round(int(stats.pay) * Game.CLEAN_BONUS))
	var goal_pay: int = int(night.goal.reward) if goal_done else 0
	Game.add_money(clean + goal_pay)
	var total := int(stats.pay) - int(stats.late_cut) + clean + goal_pay
	Game.total_kg += float(stats.kg)
	Game.season_kg += float(stats.kg)
	Game.best_kg = maxf(Game.best_kg, float(stats.kg))
	Game.story_night(float(stats.kg), goal_done)
	Game.add_xp(int(float(stats.kg) * Game.XP_PER_KG * Game.team_k(_crowd)) + (Game.XP_PER_GOAL if goal_done else 0))
	var date := Game.date_text()
	var home := Game.home_night(found, int(night.info.seed) + 17)
	var found_list: Array = []
	for f in found:
		found_list.append([int(f[0]), float(f[1]), Net.player_name(int(f[3]))])
	found.clear()
	Game.night += 1
	var season_end := Game.season_over()
	var d := {
		"date": date, "price": price, "kg": stats.kg, "pay": stats.pay,
		"late_cut": stats.late_cut, "clean": clean, "goal_pay": goal_pay, "total": total,
		"squashed": stats.squashed, "goal": night.goal, "goal_done": goal_done, "season_end": season_end,
		"season_kg": Game.season_kg, "map": _place, "found": found_list, "home": home,
		"titles": _night_titles(),
	}
	if fest.on:
		d["fest"] = how if how != "" else "out"          # brought to the stage, sold, or still out there
	if season_end:
		Game.season += 1
		Game.night = 1
		Game.season_kg = 0.0
		if how != "stage":
			d["gold_left"] = Village.gold_sets_off()
	d["progress"] = Game.progress_state()
	Game.save_game()
	Net.to_all("end", d)

# --- the night of the festival --------------------------------------------------------------------------

## Where the golden snail is that somebody carries (world).
func _snail_in_hand(id: int) -> Vector3:
	if id == Net.me():
		return player.view.carry.where()
	if remotes.has(id):
		return (remotes[id] as RemotePlayer).snail_at()
	return fest.at if fest.at != Vector3.INF else world.spawn

func _fest_step(dt: float) -> void:
	if not fest.on:
		return
	var who := {Net.me(): player.global_position}
	for id in remotes:
		if (remotes[id] as RemotePlayer).visible:
			who[id] = (remotes[id] as Node3D).global_position
	player.deal_need = FestNight.DEAL if Net.players.size() < 2 else FestNight.DEAL_TEAM
	if running:
		fest.step(dt, who, Net.me())
	buyer.tempt(dt, _picker_pos(fest.by) if fest.by != 0 and running else Vector3.INF, fest.dealing != 0)
	ui.set_fest(fest, player)

func _on_fest(what: String, data: Variant) -> void:
	match what:
		"empty":
			tell(Game.t("fest_empty_" + String(data[0])))
		"near":
			_show_hint("hint_fest_near", 9.0, true)
		"waits":
			Net.to_all("fest_waits", null)

## The host: somebody wants to do something with it.
func _host_fest(what: String, from: int, data: Variant) -> void:
	if not fest.on or not running or mode != Mode.PLAY:
		return
	var s := fest.snail()
	if s == null:
		return
	match what:
		"fest_grab":
			if fest.may_grab(from, _picker_pos(from)) and s.state == Snail.State.HELD:
				_tal(from, "grab", 1.0)
				Net.to_all("held", [s.id, from])
				_tal(from, "grab")
			else:
				Net.to_peer(from, "pick_fail", s.id)
		"fest_deal":
			if s.state == Snail.State.HELD and s.holder == from and fest.at_van(_picker_pos(from)):
				Net.to_all("fest_deal", [from, bool(data)])
		"fest_sold":
			if s.state == Snail.State.HELD and s.holder == from and _near_van(_picker_pos(from)):
				Net.to_all("fest_end", ["sold", from])
		"fest_stage":
			var p := _picker_pos(from)
			var q := fest.podium()
			if s.state == Snail.State.HELD and s.holder == from and q != Vector3.INF and Vector2(p.x - q.x, p.z - q.z).length() < FestNight.PODIUM_R + 0.8:
				Net.to_all("fest_end", ["stage", from])

## Everyone: this is how it ends. The show, then (the host) the end of the night.
func _fest_end(how: String, who: int) -> void:
	if not fest.on or not running:
		return
	running = false
	_fest_how = how
	print("[fest] ", how, " by ", who)
	player.enabled = false
	if player.carrying():
		player.end_inspect()
	fest.dealing = 0
	ui.set_fest(null, player)
	ui.fade_to(1.0, 0.45)
	await get_tree().create_timer(0.55).timeout
	if mode != Mode.PLAY or not fest.on or film:
		return
	# everybody sees how it ends, wherever they were just now
	get_tree().paused = false
	_clear_hog()
	_clear_deer()
	fest.still()
	if cart:
		cart.visible = false               # not up on the stage
	player.paper.open(false)
	player.set_lamp(false)
	player.show_hands(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	film = FestShow.new()
	film.world = world as WorldValley
	film.crowd = crowd
	film.buyer = buyer
	film.ui = ui
	film.player = player
	add_child(film)
	film.over.connect(_film_over)
	ui.show_screen("film")
	player.rig.set_first_person(false)
	for rp in remotes.values():
		(rp as RemotePlayer).rig.tag.visible = false
	film.start(how, who)
	ui.fade_to(0.0, 0.6)
	if Net.is_host():
		await get_tree().create_timer(4.0).timeout
		if film and not film.done:
			ui.film_skip(Game.t("film_skip"))

## The film is over (or the host has seen enough): the night is closed.
func _film_over() -> void:
	if Net.is_host() and mode == Mode.PLAY and film and not _fest_paid:
		_fest_paid = true
		_host_fest_done(film.how, film.who)

## The host: what comes of it.
func _host_fest_done(how: String, who: int) -> void:
	var s := fest.snail()
	if how == "stage":
		Game.fest.held = int(Game.fest.held) + 1
		Game.fest.last = "stage"
		if not Village.perk(Snail.Species.GOLDEN):
			Game.collection.append([Snail.Species.GOLDEN, snappedf(s.mm if s else 45.0, 0.1), s.seed_v if s else 1.0])
	else:
		Game.fest.sold = int(Game.fest.sold) + 1
		Game.fest.last = "sold"
		Game.add_money(Village.OFFER)
		Game.village = []
	_host_end_night(how)

## Somebody has picked it up, or taken it out of somebody else's hand.
func _gold_taken(who: int, had: int) -> void:
	var mine := who == Net.me()
	if not fest.known:
		ui.banner("gold", Game.t("fest_found_t"), Game.t("fest_found_me") if mine else Game.t("fest_found") % Net.player_name(who))
		Game.play("chime", -2.0, 1.3)
	elif had != 0:
		Game.play("pick", -2.0, 1.2)
		if had == Net.me():
			tell(Game.t("fest_took_me") % Net.player_name(who))
	if mine:
		_show_hint("hint_fest_carry", 12.0, had == 0)
	else:
		_show_hint("hint_fest_guard", 9.0)

## Somebody has begun to sell it (or thought better of it).
func _dealing(who: int, on: bool) -> void:
	fest.dealing = who if on else 0
	if on and who != Net.me():
		ui.banner("danger", Game.t("fest_deal_t") % Net.player_name(who), Game.t("fest_deal"))
		Game.play("horn", -4.0, 1.1)

func _fest_over() -> void:
	if film:
		film.queue_free()
		film = null
		player.rig.set_first_person(true)
		for rp in remotes.values():
			(rp as RemotePlayer).rig.tag.visible = true
		if cart:
			cart.visible = true
	crowd = null
	_fest_how = ""
	_fest_paid = false
	fest.stop()
	buyer.fest(false)
	buyer.bare(false)
	ui.set_fest(null, player)
	if world.feast:
		world.feast = false
		if world is WorldValley:
			(world as WorldValley).things.stage_lights(true)

func _show_end(d: Dictionary) -> void:
	if mode != Mode.END:
		Game.bump("nights")
		if int(d.get("squashed", 1)) == 0 and float(d.get("kg", 0.0)) > 0.0:
			Game.bump("clean")
		match String(d.get("fest", "")):
			"stage":
				Game.bump("fest")
			"sold":
				Game.bump("fest_sold")
		Game.team_awards()
		Game.save_awards()
	last_end = d
	if not Net.is_host():
		Game.apply_progress(d.progress)
	running = false
	mode = Mode.END
	player.enabled = false
	player.end_inspect()
	if film:
		# the square stays in the picture behind the ticket
		film.stop()
		ui.set_fest(null, player)
		ui.fade.color.a = 1.0
		ui.fade_to(0.0, 1.0)
	else:
		_fest_over()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.show_end(d)
	_radio_off()
	_score_k = 1.0
	Game.score_fade(1.0)
	RenderingServer.global_shader_parameter_set("lamp_pos", Vector4(0, -100, 0, 0))
	Game.play_music("shop")
	Game.play("sold", -3.0)
	print("[end] total=", d.total, " kg=", d.kg, " titles=", d.get("titles", []))

# --- players ---------------------------------------------------------------------------------

func _sync_remotes() -> void:
	for id in remotes.keys():
		if not Net.players.has(id) or id == Net.me():
			_gone_at[id] = (remotes[id] as Node3D).global_position
			(remotes[id] as Node).queue_free()
			remotes.erase(id)
	for id in Net.players:
		if id == Net.me():
			continue
		var info: Dictionary = Net.players[id]
		if not remotes.has(id):
			var rp := RemotePlayer.new()
			rp.process_mode = Node.PROCESS_MODE_PAUSABLE
			add_child(rp)
			rp.setup(id, String(info.name), info.look)
			rp.rig.fall.knock.connect(_knocked.bind(rp))
			rp.rig.arms.stoop.ground = world.floor_y
			rp.position = world.spawn
			remotes[id] = rp
		else:
			(remotes[id] as RemotePlayer).set_look(String(info.name), info.look)
	_sync_cart()

func _clear_remotes() -> void:
	for rp in remotes.values():
		(rp as Node).queue_free()
	remotes.clear()
	_gone_at.clear()
	_sync_cart()

func _on_gear_changed() -> void:
	player.refresh_gear()
	for rp in remotes.values():
		(rp as RemotePlayer).refresh_gear()
	_sync_cart()
	field.gear_k = Gear.crowd_k()

# --- the hedgehog ------------------------------------------------------------------------------

func _clear_hog() -> void:
	if hog:
		hog.queue_free()
		hog = null

func _make_hog(p: Vector3) -> void:
	hog = Hedgehog.new()
	hog.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(hog)
	hog.setup(world, field, int(night.get("info", {}).get("seed", 7)) + 3)
	hog.friend = Game.garden.has("compost")
	p.y = world.ground_y(p.x, p.z)
	hog.position = p

func _hedgehog(dt: float, pickers: Array) -> void:
	if Net.is_host() and running and hog == null and _hog_at >= 0.0 and t >= _hog_at and world.hog_ok and (beasts_now or not tut.holds_back_trouble()):
		# out of the hedge somewhere nobody is standing
		var rng := RandomNumberGenerator.new()
		rng.seed = int(t * 1000.0)
		var best := world.beast_spot(rng, pickers, 8.0 if Game.garden.has("compost") else 11.0)
		if best == Vector3.INF:
			_hog_at = t + 5.0
		else:
			_make_hog(best)
			Net.to_all("hog_in", [best.x, best.z])
	if hog == null:
		return
	if Net.is_host():
		if running:
			var said := hog.host_step(dt, pickers)
			if said.has("found"):
				Net.to_all("hog_found", said.found)
		_hog_send += dt
		if _hog_send > 0.1:
			_hog_send = 0.0
			Net.stream("hog", hog.net_state())
	else:
		hog.follow(dt)
	hog.animate(dt)
	# nobody walks through a hedgehog; walking into a curled one hurts a little
	_hog_ouch -= dt
	var d := Vector2(player.position.x - hog.position.x, player.position.z - hog.position.z)
	if d.length() < Hedgehog.BODY_R:
		var n := d.normalized() if d.length() > 0.01 else Vector2(1, 0)
		player.position.x = hog.position.x + n.x * Hedgehog.BODY_R
		player.position.z = hog.position.z + n.y * Hedgehog.BODY_R
		if hog.curl > 0.6 and not player.crouching and _hog_ouch <= 0.0:
			_hog_ouch = 8.0
			Game.bump("hog")

# --- the deer ----------------------------------------------------------------------------------

func _clear_deer() -> void:
	pairs.clear()
	rides.clear()
	bikes.clear()
	birds.clear()
	if deer:
		deer.queue_free()
		deer = null
	for n in _dropped.values():
		(n as Node).queue_free()
	_dropped.clear()
	_lost.clear()
	_stray.clear()
	player.set_lost(false)
	for rp in remotes.values():
		(rp as RemotePlayer).set_lost(false)

func _make_deer(p: Vector3, buck: bool) -> void:
	deer = Deer.new()
	deer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(deer)
	deer.setup(world, field, int(night.get("info", {}).get("seed", 7)) + 11, buck)
	p.y = world.ground_y(p.x, p.z)
	deer.position = p

func _picker_pos(id: int) -> Vector3:
	if id == CART_ID and cart:
		return cart.global_position
	if id == Net.me():
		return player.global_position
	if remotes.has(id):
		return (remotes[id] as Node3D).global_position
	if _gone_at.has(id):
		return _gone_at[id]
	return deer.global_position if deer else world.spawn

func _near_van(p: Vector3) -> bool:
	return Vector2(p.x - world.scale_pos.x, p.z - world.scale_pos.z).length() < 7.0

## Host, in the wide valley: an animal everybody has walked away from turns up near them again later.
func _beasts_left_behind(pickers: Array) -> void:
	if world.snail_reach <= 0.0:
		return
	var alone := func(p: Vector3) -> bool:
		for q in pickers:
			if (q as Vector3).distance_to(p) < 75.0:
				return false
		return true
	if hog and alone.call(hog.position):
		_hog_at = t + randf_range(15.0, 40.0)
		Net.to_all("beast_gone", "hog")
	if deer and deer.carry == 0 and alone.call(deer.position):
		_deer_at = t + randf_range(15.0, 40.0)
		Net.to_all("beast_gone", "deer")

## Host: how much of a picker's bucket the deer notices: a quiet one goes past it more easily.
func _scent(id: int) -> int:
	return int(round((buckets.get(id, []) as Array).size() * (1.0 - Game.QUIET_K * Net.skill(id, "quiet"))))

## Host: what the deer can tell about each picker.
func _deer_view() -> Dictionary:
	var me := Net.me()
	var pk := {}
	if not world.is_under(player.global_position):
		pk[me] = {"pos": player.global_position, "eye": player.camera.global_position, "look": -player.camera.global_basis.z,
			"lamp": player.lamp_on, "sprint": player.sprinting, "n": _scent(me),
			"busy": player.inspecting() or player.slip_t >= 0.0 or pairs.at_wall(me) or bikes.on(me) >= 0, "lost": _lost.has(me), "safe": _near_van(player.global_position) or world.lit_at(player.global_position)}
	for id in remotes:
		var rp := remotes[id] as RemotePlayer
		if not rp.visible or world.is_under(rp.global_position):
			continue
		pk[id] = {"pos": rp.global_position, "eye": rp.global_position + Vector3(0, 1.6, 0), "look": rp.look_dir(),
			"lamp": rp.lamp_on, "sprint": rp.running(), "n": _scent(id),
			"busy": rp.inspecting or pairs.at_wall(id) or bikes.on(id) >= 0, "lost": _lost.has(id), "safe": _near_van(rp.global_position) or world.lit_at(rp.global_position)}
	# snails left alone on the handcart smell just as good
	if cart and cart_by == 0 and not world.is_under(cart.global_position):
		var n := 0
		for p in cart_load:
			n = maxi(n, (p as Array).size() if p != null else 0)
		var at := cart.global_position
		for id in pk:
			if at.distance_to(pk[id].pos) < 6.0:
				n = 0
		if n > 0:
			pk[CART_ID] = {"pos": at, "eye": at, "look": -cart.global_basis.z, "lamp": false, "sprint": false, "n": n,
				"busy": false, "lost": false, "safe": _near_van(at) or world.lit_at(at)}
	return pk

func _deer_step(dt: float, pickers: Array) -> void:
	# walking up to your own dropped bucket picks it up again
	_fetch_t -= dt
	var mine: Node3D = _dropped.get(Net.me())
	player.lost_at = mine.global_position if mine else Vector3.INF
	if mine and _fetch_t <= 0.0 and player.slip_t < 0.0:
		if Vector2(player.position.x - mine.position.x, player.position.z - mine.position.z).length() < 1.5:
			_fetch_t = 1.0 if player.bucket_lost else 5.0
			Net.to_host("deer_fetch")
	if Net.is_host() and running and deer == null and _deer_at >= 0.0 and t >= _deer_at and world.deer_ok and (beasts_now or not tut.holds_back_trouble()):
		# out of the wood somewhere well away from everyone
		var rng := RandomNumberGenerator.new()
		rng.seed = int(t * 1000.0) + 77
		var best := world.beast_spot(rng, pickers, 22.0)
		var buck := rng.randf() < 0.45
		if best == Vector3.INF:
			_deer_at = t + 5.0
		else:
			_make_deer(best, buck)
			Net.to_all("deer_in", [best.x, best.z, buck])
	if deer == null:
		return
	if Net.is_host():
		if running:
			deer.baits = aid.baits
			deer.jumpy = Game.kit.has("kolomp")
			var ev := deer.host_step(dt, _deer_view())
			if not ev.is_empty():
				_host_deer_event(ev)
			# the ramshorn at home has taught its kind out here to blow when somebody is being followed
			if deer.state != Deer.S.STALK:
				_warned_of = 0
			elif _warned_of != deer.victim and Village.perk(Snail.Species.RAMSHORN) and _picker_pos(deer.victim).distance_to(deer.position) < 13.0:
				_warned_of = deer.victim
				if deer.victim == CART_ID:
					Net.to_all("cart_near")
				else:
					Net.to_peer(deer.victim, "deer_near")
		_deer_send += dt
		if _deer_send > 0.1:
			_deer_send = 0.0
			Net.stream("deer", deer.net_state())
	else:
		deer.follow(dt)
	if _args.has("deer_dbg") and _frames % 90 == 0:
		print("[deer_dbg] t=%.0f state=%d victim=%d at=(%.1f,%.1f) me=(%.1f,%.1f) n=%d lost=%s" % [t, deer.state, deer.victim, deer.position.x, deer.position.z,
			player.position.x, player.position.z, player.bucket.size(), str(player.bucket_lost)])
	deer.animate(dt)
	deer.eyeshine(player.camera.global_position, -player.camera.global_basis.z, player.lamp_on and player.lamp.visible)
	# nobody walks through a deer
	var d := Vector2(player.position.x - deer.position.x, player.position.z - deer.position.z)
	if d.length() < Deer.BODY_R:
		var n := d.normalized() if d.length() > 0.01 else Vector2(1, 0)
		player.position.x = deer.position.x + n.x * Deer.BODY_R
		player.position.z = deer.position.z + n.y * Deer.BODY_R

## Host: the deer did something everyone has to hear about.
func _host_deer_event(ev: Dictionary) -> void:
	print("[deer] t=%.0f %s" % [t, str(ev)])
	if ev.has("grab"):
		var from := int(ev.grab)
		var b: Array = buckets.get(from, [])
		var where := _picker_pos(from)
		if from == CART_ID:
			_deer_at_cart()
			return
		# a few tumble out as it snatches the bucket; the rest go with it
		var n2 := mini(b.size(), randi_range(1, 3))
		var spill := []
		for i in n2:
			spill.append(b.pop_back())
		b.append_array(_stray.get(from, []))      # what still lay in the one before
		_stray.erase(from)
		_lost[from] = b
		buckets[from] = []
		if not spill.is_empty():
			Net.to_all("snail_add", field.spill(spill, where))
		Net.to_peer(from, "bucket", [])
		_tal(from, "robbed")
		Net.to_all("deer_grab", [from, n2])
	elif ev.has("drop"):
		var a: Array = ev.drop
		var p: Vector3 = a[1]
		Net.to_all("deer_drop", [int(a[0]), p.x, p.z])
	elif ev.has("spot"):
		Net.to_all("deer_spot", int(ev.spot))
	elif ev.has("ate"):
		Net.to_all("ate", int(ev.ate))

func _deer_grabbed(who: int, n: int) -> void:
	if deer:
		Game.play_at("clink", deer.global_position + Vector3(0, 0.8, 0), self, 2.0, 0.8)
	if who == Net.me():
		player.set_lost(true)
		Game.bump("deer_robbed")
		tell(Game.t("n_grab_me") if n == 0 else Game.tn("n_grab_me_n", n), 9.0)
	elif remotes.has(who):
		(remotes[who] as RemotePlayer).set_lost(true)

## The deer let go: the bucket lies on its side out in the field, where its owner can pick it up.
## (Or `by`, one of us who had taken it, has put it down: then it stands there.)
func _deer_dropped(who: int, p: Vector3, by := 0) -> void:
	if not Net.players.has(who):
		return                                   # they have gone home without it
	p.y = world.ground_y(p.x, p.z)
	if _dropped.has(who):
		(_dropped[who] as Node).queue_free()
	var holder := Node3D.new()
	holder.position = p
	holder.rotation.y = randf() * TAU
	add_child(holder)
	var b := Gear.tied_model(Gear.container_tier())
	Gear.set_fill(b, 0.35, 6)
	Gear.lay_handle(b)
	Gear.bell_on(b)
	var r := 0.13
	for c in b.find_children("*", "MeshInstance3D", true, false):
		var ab := (c as MeshInstance3D).get_aabb()
		r = maxf(r, maxf(ab.size.x, ab.size.z) * 0.5 * absf((c as Node3D).scale.x))
	b.rotation.z = 1.42
	b.position.y = minf(r, 0.35) * 0.92
	if by != 0:
		b.rotation.z = 0.0
		b.position.y = 0.0
		b.scale *= 0.67
	holder.add_child(b)
	_dropped[who] = holder
	if by != 0 and by != Net.me() and remotes.has(by):
		(remotes[by] as RemotePlayer).rig.bend_to(p + Vector3(0, 0.24, 0), world.floor_y)
	Game.play_at("clink", p + Vector3(0, 0.2, 0), self, 0.0, 0.75)
	if by != 0:
		if who == Net.me():
			tell(Game.t("n_put_me") % Net.player_name(by))
		return
	if who == Net.me():
		var dist := int(player.global_position.distance_to(p))
		tell(Game.t("n_drop_me") % Game.fmt_far(dist), 7.0)

## Host: the buyer lends somebody robbed of their bucket another one. What was in the old one is still
## out there with it, and can be poured over when they find it.
func _host_spare(from: int) -> void:
	if mode != Mode.PLAY or not _lost.has(from):
		return
	_another(from)
	_tal(from, "spare")
	Net.to_all("spare", from)

## Host: an empty bucket for somebody robbed of theirs.
func _another(from: int) -> void:
	_stray[from] = _lost[from]
	_lost.erase(from)
	buckets[from] = []
	Net.to_peer(from, "bucket", [])

func _spare_given(who: int) -> void:
	buyer.lend()
	buyer.say(Game.t("q_spare_%d" % randi_range(1, 3)))
	if who == Net.me():
		player.set_lost(false)
		Game.play("clink", -3.0, 1.1)
		tell(Game.t("n_spare_me"), 7.0)
	elif remotes.has(who):
		(remotes[who] as RemotePlayer).set_lost(false)

## Host: somebody with a spare bucket found the old one: over with the snails, as many as fit.
func _host_pour(from: int) -> void:
	var b: Array = buckets.get(from, [])
	var rest: Array = _stray[from]
	var kg := 0.0
	for e in b:
		kg += Snail.weight_g(float(e[0]), int(e[1])) / 1000.0
	var n := 0
	while not rest.is_empty():
		var w := Snail.weight_g(float(rest[-1][0]), int(rest[-1][1])) / 1000.0
		if kg + w > Net.capacity(from) + 0.001:
			break
		kg += w
		b.append(rest.pop_back())
		n += 1
	buckets[from] = b
	Net.to_peer(from, "bucket", b)
	if rest.is_empty():
		_stray.erase(from)
		_tal(from, "fetch")
		Net.to_all("deer_back", from)
	else:
		Net.to_peer(from, "poured", n)

func _deer_back(who: int) -> void:
	if _dropped.has(who):
		(_dropped[who] as Node).queue_free()
		_dropped.erase(who)
	if who == Net.me():
		player.set_lost(false)
		Game.play("pick", -2.0)
		Game.bump("deer_back")
	elif remotes.has(who):
		(remotes[who] as RemotePlayer).set_lost(false)

## --deer_zoo: four deer posing on the menu meadow, to check the model.
func _deer_zoo_make(view: String) -> void:
	for r in lineup:
		(r as CharRig).visible = false
	ui.visible = false
	world.set_time(float(_args.get("zoo_k", "0.62")))
	world.set_rain(0.2)
	night = {"info": {"seed": 3}}
	var base := Vector3(1.0, 0, 14.0)
	if _args.has("zoo_at"):
		var za := String(_args.zoo_at).split(",")
		base = Vector3(float(za[0]), 0, float(za[1]))
	var poses := [["stand", false, Vector3(-3.4, 0, 0)], ["walk", true, Vector3(-1.9, 0, 0.3)], ["graze", false, Vector3(-0.4, 0, 0)], ["run", true, Vector3(1.1, 0, 0.4)]]
	for p in poses:
		var at: Vector3 = base + (p[2] as Vector3)
		_make_deer(at, bool(p[1]))
		deer.rotation.y = -PI / 2 if p[0] != "stand" else -1.1
		deer.set_meta("pose", p[0])
		_deer_zoo.append(deer)
	deer = null
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.light_energy = float(_args.get("zoo_e", "2.5"))
	lamp.spot_angle = 40.0
	lamp.spot_range = 14.0
	lamp.shadow_enabled = true
	lamp.position = Vector3(0.04, 0.04, 0.02)
	menu_cam.add_child(lamp)
	_art_lamps.clear()
	_art_lamps.append(lamp)
	menu_cam.fov = 40.0
	var gy := world.ground_y(base.x, base.z)
	match view:
		"face":
			# in front of the standing doe (she faces +x, -z), level with her head
			var dp := base + Vector3(-3.4, gy, 0)
			_cam_override = [dp + Vector3(1.55, 1.0, -0.1), dp + Vector3(0.45, 0.85, -0.25)]
		"run":
			_cam_override = [base + Vector3(0.4, gy + 1.0, 4.2), base + Vector3(1.0, gy + 0.6, 0.4)]
		_:
			_cam_override = [base + Vector3(-1.1, gy + 1.1, 5.4), base + Vector3(-1.1, gy + 0.55, 0.0)]

func _deer_zoo_step(dt: float) -> void:
	for x in _deer_zoo:
		var d := x as Deer
		match String(d.get_meta("pose")):
			"stand":
				d.state = Deer.S.FREEZE
				d._look = menu_cam.global_position
			"walk":
				d.state = Deer.S.ROAM
				d._speed = 0.9
			"graze":
				d.state = Deer.S.ROAM
				d._graze = 5.0
			"run":
				d.state = Deer.S.FLEE
				d.carry = 1
				d._speed = 5.0
		d._prev_state = d.state
		d.animate(dt)
		d.eyeshine(menu_cam.global_position, -menu_cam.global_basis.z, true)
		if _args.has("deer_nose") and _frames % 30 == 0:
			print("[nose] %s y=%.3f above ground %.3f" % [d.get_meta("pose"), d.nose_pos().y, d.nose_pos().y - world.ground_y(d.nose_pos().x, d.nose_pos().z)])

# --- the handcart --------------------------------------------------------------------------------

const CART_ID := -5             # the cart, among the pickers the deer has its eye on
const CART_VAN := 8.0           # so near the scale the load is handed over with the bucket

## The team has one handcart, out on the nights when it is ours (the bailiff may have it).
func _sync_cart() -> void:
	var want := Game.gear_lv("cart") > 0 and mode != Mode.MENU and mode != Mode.LOBBY
	if want and cart == null:
		cart = Cart.new()
		cart.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(cart)
		cart.setup(world)
	elif not want and cart:
		cart.queue_free()
		cart = null
	elif cart:
		cart.refit()
	player.cart = cart

## Everything about it in one message: who pulls it, where it stands and what is on it; and what has
## just been done to it, by whom.
func _cart_state(did := "", who := 0) -> Dictionary:
	var l: Array = []
	for p in cart_load:
		if p == null:
			l.append(null)
		else:
			l.append([(p as Array).size(), snappedf(_kg(p), 0.001)])
	var home := did == "home" or cart == null
	var at := world.cart_at if home else cart.global_position
	return {"by": cart_by, "x": at.x, "z": at.z, "yaw": world.cart_yaw if home else cart.yaw(), "load": l, "did": did, "who": who}

func _cart_puller() -> Node3D:
	return player if cart_by == Net.me() else remotes.get(cart_by)

func _on_cart(d: Dictionary) -> void:
	if cart == null:
		return
	var was := cart.full()
	cart_by = int(d.by)
	var who := _cart_puller() if cart_by != 0 else null
	if who == null or cart.puller == null and not cart.placed():
		cart.stand(Vector3(float(d.x), 0, float(d.z)), float(d.yaw))
	if who:
		cart.take(who)
	cart.set_load(d.load)
	if _args.has("ap_cart"):
		print("[cart] %s by %d, pulled by %d, at (%.1f, %.1f), load %s" % [d.did, int(d.who), cart_by, float(d.x), float(d.z), d.load])
	var by := int(d.who)
	var at := cart.global_position + Vector3(0, 0.4, 0)
	match String(d.did):
		"take":
			Game.play_at("clink", at, self, -10.0, 0.6)
		"let":
			Game.play_at("clink", at, self, -8.0, 0.5)
		"put":
			Game.play_at("clink", at, self, -2.0, 0.9)
			var n := cart.full()
			if n >= Gear.PLACES.size() and was < n:
				tell(Game.t("n_cart_all"))
				Game.play("chime", -8.0, 1.1)
		"get":
			Game.play_at("clink", at, self, -3.0, 1.1)
			if by == Net.me():
				player.set_lost(false)
			elif remotes.has(by):
				(remotes[by] as RemotePlayer).set_lost(false)

## Every frame: what hangs from its hook, what the display says about it.
func _cart_step() -> void:
	if cart == null:
		player.load_here = 0.0
		ui.hud.set_cart(-1, 5, false)
		ui.hud.set_cart_mark(Vector3.INF, Vector3.ZERO)
		return
	if cart_by != 0 and cart.puller == null and _cart_puller():
		cart.take(_cart_puller())          # a friend who had only just come in
	var mine := cart_by == Net.me()
	if mine:
		cart.set_hung(-1.0 if player.bucket_lost else player.bucket_kg / player.capacity(), player.bucket.size())
	elif remotes.has(cart_by):
		var rp := remotes[cart_by] as RemotePlayer
		cart.set_hung(-1.0 if rp.lost else rp.fill_k, 0 if rp.fill_k < 0.01 else maxi(1, int(rp.fill_k * 60.0)))
	else:
		cart.set_hung(-1.0, 0)
	player.load_here = cart.kg() if _cart_at_van() else 0.0
	ui.hud.set_cart(cart.full(), Gear.PLACES.size(), mine)
	ui.hud.set_cart_mark(Vector3.INF if mine else cart.global_position, player.global_position)
	if cart_by == 0 and t > 5.0 and Game.night <= 12:
		_show_hint("hint_cart", 10.0)

func _cart_at_van() -> bool:
	return cart != null and Vector2(cart.global_position.x - world.scale_pos.x, cart.global_position.z - world.scale_pos.z).length() < CART_VAN

## Host: all the snails on it, in one heap.
func _cart_snails() -> Array:
	var all: Array = []
	for p in cart_load:
		if p != null:
			all.append_array(p)
	return all

## Host: a bucket goes on, an empty one comes off for whoever brought it.
func _cart_swap(from: int, b: Array) -> bool:
	if cart == null or b.is_empty():
		return false
	for i in cart_load.size():
		if cart_load[i] != null and (cart_load[i] as Array).is_empty():
			cart_load[i] = b
			Net.to_all("cart", _cart_state("put", from))
			return true
	return false

## Host: somebody wants to do something with it.
func _host_cart(what: String, from: int, data: Variant) -> void:
	if cart == null or mode != Mode.PLAY or not running:
		return
	var near := cart.gap(_picker_pos(from)) < Cart.USE_R + 1.5
	match what:
		"cart_take":
			if cart_by != 0 or not near:
				return
			cart_by = from
			Net.to_all("cart", _cart_state("take", from))
		"cart_let":
			if cart_by != from:
				return
			cart_by = 0
			var d := _cart_state("let", from)
			# where they saw it when they let go of it
			if typeof(data) == TYPE_ARRAY and data.size() == 3 and Vector2(float(data[0]) - float(d.x), float(data[1]) - float(d.z)).length() < 4.0:
				d.x = float(data[0])
				d.z = float(data[1])
				d.yaw = float(data[2])
			Net.to_all("cart", d)
		"cart_put":
			if near and not _lost.has(from) and _cart_swap(from, buckets.get(from, [])):
				buckets[from] = []
				Net.to_peer(from, "bucket", [])
		"cart_get":
			if not near or not _lost.has(from):
				return
			for i in cart_load.size():
				if cart_load[i] != null and (cart_load[i] as Array).is_empty():
					cart_load[i] = null
					_another(from)
					Net.to_all("cart", _cart_state("get", from))
					return

## Host: the deer has found it standing alone. It cannot run off with a handcart: it shoves its nose in
## and knocks a few snails out of the fullest bucket.
func _deer_at_cart() -> void:
	var most: Array = []
	for p in cart_load:
		if p != null and (p as Array).size() > most.size():
			most = p
	var out: Array = []
	for i in mini(most.size(), randi_range(2, 4)):
		out.append(most.pop_back())
	deer.let_go()
	if out.is_empty():
		return
	Net.to_all("snail_add", field.spill(out, cart.global_position + Vector3(sin(deer.rotation.y), 0, cos(deer.rotation.y)) * 0.9))
	Net.to_all("cart", _cart_state("knock"))
	Net.to_all("deer_knock", out.size())

## Someone used a thing in the world. Only the host checks it is there and still unused.
func _host_use(id: String, from: int) -> void:
	# (the people in the houses are only made where somebody has come near: not always on this machine)
	if errands.use(id, from):
		return
	var there := false
	for it in world.interactables:
		if String(it.id) == id:
			there = true
	if not there:
		return
	if id.begins_with("page:"):
		var p := id.get_slice(":", 1)
		if not Village.PAGES.has(p) or Game.pages.has(p):
			return
		Game.pages.append(p)
		Net.to_all("used", [id, from])
		Game.check_story()
		Game.save_game()
		Game.base_changed.emit()
		Net.to_all("progress", Game.progress_state())
	elif id.begins_with("door:"):
		# the same door for everybody: open if it was shut, shut if it was open
		var house := id.get_slice(":", 1)
		Net.to_all("used", ["door:%s:%d" % [house, 0 if (world as WorldValley).things.homes.is_open(house) else 1], from])
	elif id.begins_with("sh:") and mode == Mode.PLAY and shrooms.can_eat(id):
		shrooms.schedule_regrow(t, shrooms.is_low(id))
		_tal(from, "shroom")
		Net.to_all("used", [id, from])

## What one can also find on a walk between two nights.
static func _by_day(id: String) -> bool:
	return id.begins_with("pince:") or id.begins_with("page:") or id.begins_with("door:") or id.begins_with("res:") or id.begins_with("thing:")

func _used(id: String, from: int) -> void:
	if id.begins_with("sh:"):
		_ate(id, from)
		return
	if id.begins_with("page:"):
		_page_found(id.get_slice(":", 1), from)
		return
	world.use(id)

## A torn page of the notebook: whoever found it reads it there and then, the others hear of it.
func _page_found(p: String, from: int) -> void:
	if not Game.pages.has(p):
		Game.pages.append(p)
	Game.team_awards()
	world.refresh_pages()
	Game.play("chime", -4.0, 1.15)
	if from == Net.me():
		player.paper.open(false)
		ui.open_page(p, true)
	else:
		tell("%s %s" % [Game.t("page_found_t"), Game.t("page_found") % [Net.player_name(from), Game.pages.size()]])
	print("[page] ", p, " by ", from, " ", Game.pages)

## Up the ladder of the lookout or the high seat ("": down again), in the dark between two breaths.
func _climb(id: String) -> void:
	if _climbing:
		return
	_climbing = true
	player.enabled = false
	ui.fade_to(1.0, 0.22)
	for i in 4:
		Game.play("step_wood%d" % (randi() % 6 + 1), 0.0, randf_range(0.92, 1.08))
		await get_tree().create_timer(0.17).timeout
	player.climb(id)
	await get_tree().create_timer(0.12).timeout
	ui.fade_to(0.0, 0.35)
	_climbing = false
	player.enabled = (mode == Mode.PLAY and running and ui.screen == "play") or _roam

## Down into the cellar under the ruin ("le") or up out of it ("fel"), each of us for himself, in the dark between
## two breaths. "zar": it is not ours yet.
func _hatch(what: String) -> void:
	if what == "zar":
		Game.play("locked", -3.0, 0.92)
		tell(Game.t("hint_hatch") % Game.fmt_money(Maps.COST.pince) if Maps.on_offer("pince") else Game.t("hint_hatch_far"), 7.0)
		return
	if _climbing:
		return
	_climbing = true
	if player.pulling():
		_on_player("cart_let", null)       # (it does not go down steps)
	player.paper.open(false)
	player.enabled = false
	ui.fade_to(1.0, 0.24)
	for i in 5:
		Game.play("step_road%d" % (randi() % 6 + 1), -1.0, randf_range(0.88, 1.02))
		await get_tree().create_timer(0.16).timeout
	if world is WorldValley and (what == "fel" or (world as WorldValley).cellar):
		var end: Array = (world as WorldValley).way_end(what == "le")
		player.spawn_at(end[0], end[1])
		player.pitch = -0.45 if what == "le" else 0.0
		world.follow(_eyes())
	await get_tree().create_timer(0.14).timeout
	ui.fade_to(0.0, 0.4)
	_climbing = false
	player.enabled = (mode == Mode.PLAY and running and ui.screen == "play") or _roam

## Somebody ate a mushroom (every machine runs this when the host says so).
func _ate(id: String, from: int) -> void:
	var e := shrooms.eat(id)
	if e.is_empty():
		return
	var k := String(e.k)
	var secs := ShroomField.effect_secs(k, float(e.g))
	Game.play_at("hog_munch", e.pos, world, -2.0, 1.4)
	if k == "rain":
		# the whole team gets the downpour
		_rain_boost = Vector2(t, secs)
		player.add_fx("rain", secs)
		ui.banner("rain", Game.t("sh_rain"), Game.t("shd_rain") % [Net.player_name(from), int(secs)])
		Game.play("thunder", -6.0, 0.9)
	elif from == Net.me():
		player.add_fx(k, secs)
		tell("%s: %s" % [Game.t("sh_" + k), Game.t("shd_" + k) % int(secs)], 4.0)
	if from == Net.me():
		Game.bump("shrooms")
	if k == "lure":
		_lures[from] = maxf(float(_lures.get(from, 0.0)), t) + secs
	if from == Net.me():
		_show_hint("hint_shroom", 9.0)

## Things the local player did.
func _on_player(kind: String, data: Variant) -> void:
	if bikes.said(kind, data) or rides.said(kind, data):
		return
	if pairs.said(kind, data):
		return
	match kind:
		"pick":
			Net.to_host("pick", data)
		"rake":
			Net.to_host("rake", data)
		"in":
			for e in data:
				ui.got(int(e[1]), float(e[0]), Snail.rare_value(int(e[1]), float(e[0])) if Snail.is_rare(int(e[1])) else int(_sale([e], int(night.info.price)).pay))
			for i in mini((data as Array).size(), 4):
				get_tree().create_timer(0.07 * i).timeout.connect(func(): Game.play("plop", -4.0 - 0.5 * i, randf_range(0.92, 1.12)))
		"drop":
			Net.to_host("drop", data)
		"squash":
			Net.to_host("squash", data)
			_show_hint("hint_crouch", 7.0)
		"sell":
			Net.to_host("sell")
		"climb":
			_climb(String(data))
		"use":
			if String(data).begins_with("shed:"):
				_shop_buy(int(String(data).get_slice(":", 1)))
			elif rides.use(String(data)) or bikes.use(String(data)):
				pass
			elif pairs.use(String(data)):
				pass
			elif String(data).begins_with("pince:"):
				_hatch(String(data).get_slice(":", 1))
			elif Talk.takes(String(data)):
				talk.open(String(data))
			elif mode == Mode.LOBBY and _roam and not _by_day(String(data)):
				_stop_roam(_use_tab(String(data)))
			else:
				Net.to_host("use", data)
		"tend":
			_tend(String(data))
		"bait", "water":
			Net.to_host(kind, data)
		"note_full":
			_show_hint("hint_full_cart" if cart and cart.spare() else "hint_full", 5.0, true)
		"wave":
			Game.bump("waves")
		"empty_van":
			talk.open("buyer", "q_empty_%d" % randi_range(1, 3))
		"slip":
			Net.to_host("slip", data)
			Game.bump("slips")
		"zap":
			Net.to_host("zap", data)
		"spare":
			Net.to_host("want_spare")
		"cart_take", "cart_put", "cart_get":
			Net.to_host(kind)
		"cart_let":
			var at := cart.global_position
			var way := cart.yaw()
			cart.stand(at, way)
			Net.to_host(kind, [at.x, at.z, way])
		"no_bucket":
			_show_hint("hint_deer", 6.0, true)
			Game.play("click", -8.0, 0.7)
		"fest_grab", "fest_deal", "fest_sold", "fest_stage":
			Net.to_host(kind, data)
		"step":
			pass

# --- messages --------------------------------------------------------------------------------

func _on_msg(kind: String, from: int, data: Variant) -> void:
	if rides.on_msg(kind, from, data) or bikes.on_msg(kind, from, data) or birds.on_msg(kind, from, data) or errands.on_msg(kind, from, data) or talk.on_msg(kind, from, data):
		return
	if pairs.on_msg(kind, from, data):
		return
	var host := Net.is_host()
	match kind:
		"night":
			_begin_night(data)
		"goto":
			if not host and typeof(data) == TYPE_STRING:
				_go_world(String(data))
		"base":
			_go_lobby()
		"rare":
			if typeof(data) == TYPE_ARRAY:
				if int(data[0]) == Net.me():
					Game.bump("rare")
					if int(data[1]) == Snail.Species.LEFTY:
						Game.bump("king")
				else:
					# (one's own is in the list already, see _on_player)
					ui.got(int(data[1]), float(data[2]), Snail.rare_value(int(data[1]), float(data[2])), Net.player_name(int(data[0])))
				Game.play("chime", -9.0, 1.2)
		"snail_add":
			for d in data:
				if typeof(d) == TYPE_DICTIONARY:
					field.add(d)
		"shroom_add":
			if typeof(data) == TYPE_ARRAY:
				for d in data:
					if typeof(d) == TYPE_DICTIONARY:
						shrooms.add(d)
		"snail_far":
			if typeof(data) == TYPE_ARRAY:
				for id in data:
					field.remove(int(id))
		"snail_fix":
			if not host and typeof(data) == TYPE_PACKED_FLOAT32_ARRAY:
				field.apply_corrections(data)
		"clock":
			if not host and absf(float(data) - t) > 0.4:
				t = float(data)
		"pl":
			if mode == Mode.LOBBY and typeof(data) == TYPE_ARRAY and Net.players.has(from) and from != Net.me():
				_roamers[from] = _real_t
				if not remotes.has(from):
					var info: Dictionary = Net.players[from]
					var rp := RemotePlayer.new()
					rp.process_mode = Node.PROCESS_MODE_PAUSABLE
					rp.home = true
					add_child(rp)
					rp.setup(from, String(info.name), info.look)
					rp.rig.arms.stoop.ground = world.floor_y
					remotes[from] = rp
			if remotes.has(from) and typeof(data) == TYPE_ARRAY:
				(remotes[from] as RemotePlayer).apply_state(data)
		"stats":
			if not host and typeof(data) == TYPE_DICTIONARY:
				stats = data
		"adm":
			if from == 1 and typeof(data) == TYPE_DICTIONARY and mode == Mode.PLAY:
				_on_admin(data)
		"price":
			# another picker has come: Earl pays everybody a little less
			if from == 1 and night.has("info") and (data is int or data is float):
				night.info.price = int(data)
				buyer.set_price(int(data))
		"sync":
			_begin_night(data.night)
			field.load_snapshot(data.snails)
		"joined":
			tell(Game.t("joined_n") % String(data), 4.0)
			if host and mode == Mode.PLAY:
				buckets[from] = []
				var n := night.duplicate()
				n["took"] = ""
				n["t"] = t
				n["stats"] = stats
				n["stop"] = night_stop
				n["progress"] = Game.progress_state()
				n["shrooms"] = shrooms.snapshot()
				n["baits"] = aid.snapshot()
				if cart:
					n["cart"] = _cart_state()
				n["rides"] = rides.snapshot()
				n["bikes"] = bikes.snapshot()
				n["birds"] = birds.snapshot()
				n["errands"] = errands.has
				if world is WorldValley:
					n["doors"] = (world as WorldValley).things.homes.open_doors()
				n["fest_known"] = fest.known
				n["fest_looked"] = fest.looked.keys()
				Net.to_peer(from, "sync", {"night": n, "snails": field.snapshot()})
			elif host and mode == Mode.END:
				Net.to_peer(from, "end", last_end)
			elif host:
				# at home they see what the team has: its money, its gear, its village
				var d := Game.progress_state()
				d["hush"] = true
				Net.to_peer(from, "progress", d)
		"other_version":
			if host and typeof(data) == TYPE_STRING:
				var theirs := (data as String).left(16)
				tell(Game.t("n_ver") % [theirs if theirs != "" else Game.t("n_ver_old"), Net.version()], 14.0)
		"left":
			tell(Game.t("left_n") % String(data), 4.0)
			var left_at := _picker_pos(from)
			pairs.left(from)
			rides.left(from)
			bikes.left(from)
			errands.left(from)
			talk.left(from)
			if remotes.has(from):
				(remotes[from] as Node).queue_free()
				remotes.erase(from)
			if _dropped.has(from):
				# nobody is coming for this one any more
				(_dropped[from] as Node).queue_free()
				_dropped.erase(from)
			if host:
				buckets.erase(from)
				_lost.erase(from)
				_stray.erase(from)
				if cart_by == from and cart:
					cart_by = 0
					Net.to_all("cart", _cart_state("let", from))
				for s in field.snails.values():
					var sn := s as Snail
					if sn.state == Snail.State.HELD and sn.holder == from:
						Net.to_all("back", [sn.id, fest.put(left_at) if fest.on and sn.species == Snail.Species.GOLDEN else sn.position, sn.yaw])
		# host decides
		"pick":
			if host:
				_host_pick(int(data), from)
		"rake":
			if host:
				_host_rake(int(data), from)
		"drop":
			if host and typeof(data) == TYPE_DICTIONARY:
				var s := field.get_snail(int(data.id))
				if s and s.state == Snail.State.HELD and s.holder == from:
					var p: Vector3 = data.pos
					if not world.is_under(p):
						p.x = clampf(p.x, world.play.position.x + 1, world.play.end.x - 1)
						p.z = clampf(p.z, world.play.position.y + 1, minf(world.play.end.y - 1, world.field_back + 2.0))
					if fest.on and s.species == Snail.Species.GOLDEN:
						p = fest.put(p)
					elif not world.snail_ok(p.x, p.z):
						p = s.position
					p.y = world.ground_y(p.x, p.z)
					Net.to_all("back", [s.id, p, float(data.yaw)])
		"squash":
			if host:
				var s := field.get_snail(int(data))
				if s and s.state == Snail.State.CRAWL:
					stats.squashed += 1
					_tal(from, "squash")
					Net.to_all("gone", [s.id, "squash", from])
					_send_stats()
				elif s == null and from != Net.me():
					pass
		"slip":
			if host and mode == Mode.PLAY and typeof(data) == TYPE_VECTOR3:
				_host_slip(from, data)
		"slipped":
			if typeof(data) == TYPE_ARRAY:
				_slipped(int(data[0]), data[1], int(data[2]))
		"zap":
			if host and typeof(data) == TYPE_VECTOR3:
				Net.to_all("zapped", [from, data])
		"zapped":
			if typeof(data) == TYPE_ARRAY:
				_zapped(int(data[0]), data[1])
		"sell":
			if host:
				_host_sell(from)
		"cart":
			if typeof(data) == TYPE_DICTIONARY:
				_on_cart(data)
		"cart_take", "cart_let", "cart_put", "cart_get":
			if host:
				_host_cart(kind, from, data)
		"cart_near":
			if mode == Mode.PLAY:
				Game.play("kurt", -6.0)
				tell(Game.t("n_cart_near"))
		"bait":
			if host and mode == Mode.PLAY and typeof(data) == TYPE_VECTOR3:
				var bd := aid.host_bait(data, _picker_pos(from), t)
				if bd.is_empty():
					Net.to_peer(from, "tend_no", "lettuce")
				else:
					Net.to_all("baited", bd)
					_tal(from, "bait")
		"baited":
			if typeof(data) == TYPE_DICTIONARY and data.has("id") and mode == Mode.PLAY:
				Game.lettuce = maxi(0, int(data.get("left", Game.lettuce)))
				aid.lay(data)
				_show_hint("hint_bait", 9.0)
		"ate":
			aid.eaten(int(data))
		"water":
			if host and mode == Mode.PLAY and typeof(data) == TYPE_VECTOR3:
				if aid.host_water(from, data, _picker_pos(from), t):
					Net.to_all("watered", [from, data])
				else:
					Net.to_peer(from, "tend_no", "water")
		"watered":
			if typeof(data) == TYPE_ARRAY and mode == Mode.PLAY:
				aid.wet(data[1])
				if int(data[0]) == Net.me():
					_show_hint("hint_water", 9.0)
				elif remotes.has(int(data[0])):
					(remotes[int(data[0])] as RemotePlayer).pour()
					Game.play_at("watering", data[1], self, -2.0)
		"tend_no":
			_show_hint("hint_no_" + String(data), 5.0, true)
		"hog_found":
			if typeof(data) == TYPE_ARRAY and data.size() >= 3 and mode == Mode.PLAY:
				_show_hint("hint_friend", 9.0)
		"fest_grab", "fest_deal", "fest_sold", "fest_stage":
			if kind == "fest_deal" and typeof(data) == TYPE_ARRAY:
				_dealing(int(data[0]), bool(data[1]))
			elif host:
				_host_fest(kind, from, data)
		"fest_end":
			if typeof(data) == TYPE_ARRAY:
				_fest_end(String(data[0]), int(data[1]))
		"fest_waits":
			tell(Game.t("fest_waits"), 7.0)
			Game.play("bell", -8.0)
		"deer_near":
			if mode == Mode.PLAY:
				Game.play("kurt", -3.0)
				tell(Game.t("n_near"))
		"use":
			if host and typeof(data) == TYPE_STRING and (mode == Mode.PLAY or (mode == Mode.LOBBY and _by_day(data))):
				_host_use(String(data), from)
		"used":
			if typeof(data) == TYPE_ARRAY:
				_used(String(data[0]), int(data[1]))
		"buy":
			var had := String(Game.debt.seized)
			if host and (mode == Mode.END or mode == Mode.LOBBY) and Game.apply_buy(String(data), from == Net.me()):
				print("[buy] ", data, ", left ", Game.money)
				Net.to_all("progress", Game.progress_state())
				Net.to_all("did", [String(data), from, had])
		# everyone follows
		"held":
			var s := field.get_snail(int(data[0]))
			if s:
				var had := s.holder if s.state == Snail.State.HELD else 0
				s.state = Snail.State.HELD
				s.holder = int(data[1])
				s.visible = false
				if s.species == Snail.Species.GOLDEN:
					_gold_taken(s.holder, had)
					if had == 0 and s.holder != Net.me():
						_seen_picking(s.holder, s.data())
				if s.holder == Net.me():
					var sd := s.data()
					if had != 0:
						sd["pos"] = fest.at        # out of a friend's hand
					player.begin_inspect(sd)
				elif player.held_id == s.id:
					player.end_inspect()
				elif player.candidate == s:
					player.candidate = null
		"beast_gone":
			if String(data) == "hog" and hog:
				hog.queue_free()
				hog = null
			elif String(data) == "deer" and deer:
				deer.queue_free()
				deer = null
		"hog_in":
			if not host and hog == null and typeof(data) == TYPE_ARRAY:
				_make_hog(Vector3(float(data[0]), 0, float(data[1])))
			_show_hint("n_hog_friend" if Game.garden.has("compost") else "n_hog", 7.0)
		"deer_in":
			if not host and deer == null and typeof(data) == TYPE_ARRAY:
				_make_deer(Vector3(float(data[0]), 0, float(data[1])), bool(data[2]))
			_show_hint("n_deer", 8.0)
		"deer":
			if not host and typeof(data) == TYPE_ARRAY and data.size() >= 8 and mode == Mode.PLAY:
				if deer == null:
					_make_deer(Vector3(float(data[0]), 0, float(data[1])), bool(data[5]))
				deer.apply_state(data)
		"deer_grab":
			if typeof(data) == TYPE_ARRAY:
				_deer_grabbed(int(data[0]), int(data[1]))
		"deer_knock":
			tell(Game.tn("n_knock", int(data)))
			if cart:
				Game.play_at("clink", cart.global_position + Vector3(0, 0.5, 0), self, 0.0, 0.7)
		"deer_drop":
			if typeof(data) == TYPE_ARRAY:
				_deer_dropped(int(data[0]), Vector3(float(data[1]), 0, float(data[2])))
		"bucket_down":
			if typeof(data) == TYPE_ARRAY:
				_deer_dropped(int(data[0]), Vector3(float(data[1]), 0, float(data[2])), int(data[3]))
		"spare":
			_spare_given(int(data))
		"want_spare":
			if host:
				_host_spare(from)
		"poured":
			tell(Game.tn("n_poured", int(data)), 7.0)
		"deer_fetch":
			if host and _stray.has(from) and _dropped.has(from) and mode == Mode.PLAY:
				_host_pour(from)
			elif host and _lost.has(from) and _dropped.has(from) and mode == Mode.PLAY:
				var lb: Array = _lost[from]
				_lost.erase(from)
				lb.append_array(buckets.get(from, []))
				buckets[from] = lb
				Net.to_peer(from, "bucket", lb)
				_tal(from, "fetch")
				Net.to_all("deer_back", from)
		"deer_back":
			_deer_back(int(data))
		"deer_spot":
			if int(data) == Net.me():
				Game.bump("deer_spot")
		"hog":
			if not host and typeof(data) == TYPE_ARRAY and mode == Mode.PLAY:
				if hog == null:
					_make_hog(Vector3(float(data[0]), 0, float(data[1])))
				hog.apply_state(data)
		"pick_fail":
			player.pick_failed(int(data) if data is int or data is float else 0)
		"got":
			if typeof(data) == TYPE_ARRAY:
				player.got(data)
		"back":
			var s := field.get_snail(int(data[0]))
			if s:
				s.state = Snail.State.CRAWL
				s.holder = 0
				s.position = data[1]
				s.yaw = float(data[2])
				s.visible = true
				s.scare(1.0)
		"gone":
			var by := int(data[2])
			var d := field.remove(int(data[0]))
			if by == Net.me():
				if String(data[1]) == "keep":
					Game.bump("picked")
				elif String(data[1]) == "squash":
					Game.bump("squashed")
			if String(data[1]) == "keep" and not d.is_empty():
				_seen_picking(by, d)
				if host:
					errands.picked(int(d.sp))
			if String(data[1]) == "squash" and not d.is_empty() and by != Net.me():
				world.splat(d.pos, randf() * TAU)
				Game.play_at("crunch", d.pos, self, -2.0)
		"bucket":
			var was_full := player.is_full()
			player.set_bucket(data)
			if player.is_full() and not was_full:
				Game.bump("brim")
				_show_hint("hint_full_cart" if cart and cart.spare() else "hint_full", 6.0, true)
		"giant":
			if int(data[0]) == Net.me():
				Game.bump("giants")
			Game.play("chime", -4.0)
		"sold":
			if not host:
				Game.apply_progress(data.progress)
			buyer.on_sold(float(data.kg))
			Game.play_at("scale", world.scale_pos + Vector3(0, 1.0, 0), self, 0.0)
			Game.play("coin", -6.0)
			pairs.emptied(int(data.by))
			if int(data.by) == Net.me():
				tell("%s  ›  +%s" % [Game.fmt_kg(float(data.kg)), Game.fmt_money(int(data.net))])
				Game.bump("kg", float(data.kg))
			buyer.say(_quip(float(data.kg), int(stats.get("squashed", 0)) if Net.is_host() else 0))
		"combo":
			if typeof(data) == TYPE_INT or typeof(data) == TYPE_FLOAT:
				Game.bump_max("combo", int(data))
		"rush":
			if mode == Mode.PLAY:
				_rush(float(data))
		"flash":
			world.lightning()
			get_tree().create_timer(float(data)).timeout.connect(func(): Game.play("thunder", -3.0 if world.outdoors else -17.0, randf_range(0.85, 1.1) if world.outdoors else 0.6))
		"end":
			_show_end(data)
		"progress":
			if not host:
				Game.apply_progress(data)
			_dig()
			ui.fill_home()
			ui.refresh_lobby()
			if not data.has("hush"):
				Game.play("coin", -4.0)
		"did":
			if typeof(data) == TYPE_ARRAY and data.size() > 2:
				_did(String(data[0]), String(data[2]))

## Something was paid for at home (every machine hears of it). `had` is what the bailiff was holding.
func _did(id: String, had: String) -> void:
	if folk() and mode == Mode.LOBBY:
		folk().paid(id)
	var parts := id.split(":")
	match parts[0]:
		"pay":
			if had != "":
				ui.banner("check", Game.t("ban_free_t"), Game.t("ban_free") % Village.thing(had))
			elif Village.debt_settled():
				ui.banner("star", Game.t("ban_done_t"), Game.t("ban_done"))
				Game.play("goal", -14.0)
			else:
				ui.banner("check", Game.t("ban_paid_t"), Game.t("ban_paid") % [int(Game.debt.paid), Village.DEBT.size()])
		"village":
			ui.banner(String(Village.repair(parts[1]).icon), Game.t("ban_mended_t"), Game.t("v_" + parts[1]))
			Game.play("goal", -14.0)

## Pickers don't walk through each other: we step aside from anyone closer than a shoulder width.
## (Each computer moves only its own picker, so two of them part evenly.)
func _keep_apart() -> void:
	for rp in remotes.values():
		var n := rp as Node3D
		if n == null or not n.visible:
			continue
		var d := Vector2(player.position.x - n.position.x, player.position.z - n.position.z)
		var l := d.length()
		if l < 0.52:
			var dir := d / l if l > 0.01 else Vector2(1, 0).rotated(float(Net.me() % 7))
			# step out by collision, so it never shoves us into a wall
			var push := dir * (0.52 - l)
			player.move_and_collide(Vector3(push.x, 0, push.y))

## What the buyer says as the scale settles.
func _quip(kg: float, squashed: int) -> String:
	if squashed > 4 and randf() < 0.5:
		return Game.t("q_crunch")
	var tier := "small" if kg < 0.6 else ("big" if kg >= maxf(3.0, Gear.capacity() * 0.8) else "mid")
	return Game.t("q_%s_%d" % [tier, randi_range(1, 3)])

## Someone went down in the mud: up to three of their snails tumble out around them.
func _host_slip(from: int, pos: Vector3) -> void:
	var b: Array = buckets.get(from, [])
	var n := mini(b.size(), randi_range(1, 3))
	var out := []
	for i in n:
		out.append(b.pop_back())
	buckets[from] = b
	stats.slips = int(stats.get("slips", 0)) + 1
	_tal(from, "slip")
	if not out.is_empty():
		Net.to_all("snail_add", field.spill(out, pos, 0.2))
		Net.to_peer(from, "bucket", b)
	Net.to_all("slipped", [from, pos, n])

## Somebody going down in the mud has just hit it with something (Fall.knock): heard, seen, and the grass
## stays flat where they lay.
func _knocked(kind: String, who: Node3D) -> void:
	var f: Fall = who.get("rig").fall
	if _args.has("slip"):
		print("[fall] %s %s at %.2f" % ["we" if who == player else "they", kind, f.t])
	var at: Vector3 = who.global_transform * f.touch(kind)
	at.y = world.ground_y(at.x, at.z) + 0.02
	var way := -who.global_basis.z
	var near := who == player
	var hard: float = {"slip": 0.25, "seat": 0.75, "back": 1.0, "boot": 0.3, "up": 0.15}[kind]
	var snd := String({"slip": "fall_slip", "seat": "fall_seat", "back": "fall_back", "up": "fall_up"}.get(kind, "step_mud%d" % (randi() % 5 + 1)))
	var vol: float = {"slip": -2.0, "seat": 0.0, "back": 0.0, "boot": 3.0, "up": -7.0}[kind]
	if near:
		Game.play(snd, vol - 2.0, randf_range(0.95, 1.06))
	else:
		Game.play_at(snd, at + Vector3(0, 0.2, 0), self, vol + 4.0, randf_range(0.93, 1.08))
	MudSplash.burst(self, at, hard, way * (0.9 if kind in ["slip", "seat", "back"] else 0.2), 0.10 if kind in ["boot", "slip"] else 0.2)
	if kind == "back" and world.tread_tex:
		for i in 5:
			var p := who.global_transform * Vector3(0, 0, f.hips.origin.z + (i - 0.4) * 0.24)
			world.tread(Vector2(p.x, p.z), Vector2(way.x, way.z), 0.85, 0.42)

## Somebody has walked into the electric fence.
func _zapped(who: int, pos: Vector3) -> void:
	Game.play_at("zap", pos, self, 4.0)
	_sparks(pos)
	if _args.has("goto"):
		print("[zap] %d at %.2f %.2f" % [who, pos.x, pos.z])
	if who == Net.me():
		return
	var rp = remotes.get(who)
	if rp:
		rp.jolt()

## Blue sparks and a flash or two, gone in half a second.
func _sparks(pos: Vector3) -> void:
	var g := Node3D.new()
	add_child(g)
	g.global_position = pos
	var l := OmniLight3D.new()
	l.light_color = Color(0.62, 0.80, 1.0)
	l.omni_range = 5.0
	l.light_energy = 0.0
	g.add_child(l)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(2.2, 2.8, 4.0)
	var b := BoxMesh.new()
	b.size = Vector3(0.006, 0.045, 0.006)
	b.material = m
	var p := CPUParticles3D.new()
	p.mesh = b
	p.amount = 26
	p.lifetime = 0.42
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime_randomness = 0.6
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.8
	p.gravity = Vector3(0, -7.0, 0)
	p.particle_flag_align_y = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(0.25, 0.4, 1.0, 0.0))
	p.color_ramp = fade
	g.add_child(p)
	p.emitting = true
	var tw := g.create_tween()
	for e: float in [5.0, 0.6, 3.6, 0.2, 1.8, 0.0]:
		tw.tween_property(l, "light_energy", e, 0.045)
	tw.tween_interval(0.5)
	tw.tween_callback(g.queue_free)

func _slipped(who: int, _pos: Vector3, _n: int) -> void:
	if who == Net.me():
		return
	var rp = remotes.get(who)
	if rp:
		rp.fall()

## Host: count something a picker did tonight.
func _tal(from: int, key: String, n := 1.0) -> void:
	var d: Dictionary = tally.get(from, {})
	d[key] = float(d.get(key, 0.0)) + n
	tally[from] = d

## Host: snails kept in quick succession make a run, for the prizes of the night.
func _combo_hit(from: int, n: int) -> void:
	var c: Array = _combo.get(from, [0, -99.0])
	var k: int = int(c[0]) + n if t - float(c[1]) < COMBO_GAP else n
	_combo[from] = [k, t]
	var d: Dictionary = tally.get(from, {})
	d["combo"] = maxf(float(d.get("combo", 0.0)), float(k))
	tally[from] = d
	if k >= 3:
		Net.to_peer(from, "combo", k)

## Everyone: the snail rush. The rain comes down hard, thunder rolls, and snails pour out of the grass.
func _rush(secs: float) -> void:
	_rain_boost = Vector2(t, secs)
	_rush_until = t + secs
	ui.banner("rain", Game.t("rush_t"), Game.t("rush_d"))
	world.lightning()
	get_tree().create_timer(1.4).timeout.connect(func(): Game.play("thunder", -1.0, 0.85))
	Game.bump("rush")
	print("[rush] %.0fs at t=%.0f" % [secs, t])

## Host: the funny prizes of the night, from the tallies: [[title id, name, value], ...].
func _night_titles() -> Array:
	var out: Array = []
	var ids: Array = Net.players.keys()
	var top_keep := 0.0
	for id in ids:
		top_keep = maxf(top_keep, float((tally.get(id, {}) as Dictionary).get("keep", 0.0)))
	for spec in NIGHT_TITLES:
		var key := String(spec[1])
		var most: bool = spec[3]
		var who := -1
		var best := 0.0
		for id in ids:
			var v := float((tally.get(id, {}) as Dictionary).get(key, 0.0))
			if most and v >= float(spec[2]) and (who < 0 or v > best):
				who = int(id)
				best = v
			elif not most and (who < 0 or v < best):
				who = int(id)
				best = v
		if who < 0:
			continue
		if String(spec[0]) == "tourist" and (ids.size() < 2 or top_keep < 12.0 or best > top_keep * 0.35):
			continue
		out.append([String(spec[0]), Net.player_name(who), best])
		if out.size() >= maxi(4, ids.size()):
			break
	return out

static func _kg(b: Array) -> float:
	var kg := 0.0
	for e in b:
		kg += Snail.weight_g(float(e[0]), int(e[1])) / 1000.0
	return kg

## Whoever sees them sees them bend down for just this one (Stoop); we ourselves see our own hand (FpView).
func _seen_picking(by: int, d: Dictionary) -> void:
	var r: CharRig = null
	if by == Net.me():
		r = player.rig if not player.rig._first else null
	elif remotes.has(by) and not (remotes[by] as RemotePlayer).fixed:
		r = (remotes[by] as RemotePlayer).rig
	if r:
		r.arms.stoop.ground = world.floor_y
		r.arms.stoop.take(d)

func _host_pick(id: int, from: int) -> void:
	var s := field.get_snail(id)
	if s and s.species == Snail.Species.GOLDEN and s.state == Snail.State.CRAWL and mode == Mode.PLAY:
		Net.to_all("held", [s.id, from])
	elif s == null or s.state != Snail.State.CRAWL or mode != Mode.PLAY or _lost.has(from) or not _take_in([s], from):
		Net.to_peer(from, "pick_fail", id)

## The scoop and the rake: the aimed snail and every crawling snail within the tool's sweep, nearest first.
func _host_rake(id: int, from: int) -> void:
	var s := field.get_snail(id)
	if s == null or s.state != Snail.State.CRAWL or mode != Mode.PLAY or _lost.has(from):
		Net.to_peer(from, "pick_fail", id)
		return
	var near: Array = []
	for x in field.snails.values():
		var sn := x as Snail
		if sn.state != Snail.State.CRAWL or sn.perch >= 0 or sn.species == Snail.Species.GOLDEN:
			continue
		var d := Vector2(sn.position.x - s.position.x, sn.position.z - s.position.z).length()
		if d <= Gear.sweep_r():
			near.append([d, sn])
	near.sort_custom(func(a, c): return float(a[0]) < float(c[0]))
	if not _take_in(near.map(func(n): return n[1]), from):
		Net.to_peer(from, "pick_fail", id)

## Host: these go to that picker: the rare ones into a box of their own, the others into the bucket as long
## as they fit. False if not one of them did.
func _take_in(list: Array, from: int) -> bool:
	var b: Array = buckets.get(from, [])
	var kg := _kg(b)
	var in_it: Array = []
	var kept := 0
	for x in list:
		var sn := x as Snail
		var e := [snappedf(sn.mm, 0.1), sn.species]
		if Snail.is_rare(sn.species):
			_host_found(sn, from)
			in_it.append(e)
			continue
		var w := sn.weight() / 1000.0
		if kg + w > Net.capacity(from) + 0.001:
			if from != cart_by or not _cart_swap(from, b):
				break
			b = []
			kg = 0.0
		kg += w
		b.append(e)
		in_it.append(e)
		kept += 1
		stats.picked += 1
		Net.to_all("gone", [sn.id, "keep", from])
		if sn.species == Snail.Species.GROVE:
			stats.grove = int(stats.get("grove", 0)) + 1
		if sn.species == Snail.Species.ROMAN and sn.mm >= Game.GIANT_MM:
			stats.giants += 1
			Net.to_all("giant", [from, int(sn.mm)])
	if from == cart_by and kg >= Net.capacity(from) - 0.02 and _cart_swap(from, b):
		b = []
	buckets[from] = b
	Net.to_peer(from, "bucket", b)
	if in_it.is_empty():
		return false
	if kept > 0:
		_tal(from, "keep", kept)
		_combo_hit(from, kept)
	Net.to_peer(from, "got", in_it)
	_send_stats()
	return true

## A rare snail goes into a box of its own, not into the bucket: it goes home to the base.
func _host_found(s: Snail, from: int) -> void:
	found.append([s.species, snappedf(s.mm, 0.1), s.seed_v, from])
	Net.to_all("gone", [s.id, "keep", from])
	Net.to_all("rare", [from, s.species, s.mm])
	Net.to_peer(from, "bucket", buckets.get(from, []))
	stats.picked += 1
	_send_stats()

func _host_sell(from: int) -> void:
	var b: Array = (buckets.get(from, []) as Array).duplicate()
	var with_cart := _cart_at_van()
	if with_cart:
		b.append_array(_cart_snails())
	b.append_array(pairs.sold(from))
	if b.is_empty() or mode != Mode.PLAY:
		return
	var s := _sale(b, int(night.info.price))
	stats.kg += s.kg
	stats.pay += s.pay
	if t <= length * EARLY:
		stats.early = float(stats.get("early", 0.0)) + float(s.kg)
	_tal(from, "kg", float(s.kg))
	var net := int(s.pay)
	Game.add_money(net)
	buckets[from] = []
	Net.to_peer(from, "bucket", [])
	if with_cart:
		# five empty ones go back on it, and Earl makes up for one that is missing
		cart_load = [[], [], [], [], []]
		Net.to_all("cart", _cart_state("sold", from))
	Net.to_all("sold", {"by": from, "kg": s.kg, "net": net, "progress": Game.progress_state()})
	_send_stats()
	print("[sell] by=", from, " kg=", s.kg, " net=", net)

## The first night's lesson: tick off what the player has done, show the next step, and the ring
## round the nearest snail while they look for their first.
func _tutorial(dt: float) -> void:
	if not tut.active:
		ui.set_tutorial({})
		ui.tut_mark_at = Vector3.INF
		return
	if tut.update(dt, player):
		Game.play("chime", -6.0, 1.15)
		print("[tut] %s done at %.1f s" % [tut.id(), t])
	ui.set_tutorial(tut.card())
	ui.tut_mark_at = tut.mark(player, field)
	if not tut.active:
		ui.set_tutorial({})
		ui.tut_mark_at = Vector3.INF

func _skip_tutorial() -> void:
	tut.finish()
	ui.set_tutorial({})
	ui.tut_mark_at = Vector3.INF

func _send_stats() -> void:
	if Net.is_online():
		Net.to_all("stats", stats)

# --- hints and ambience ------------------------------------------------------------------------

const TUT_SAYS := ["hint_start", "hint_lamp", "hint_crouch", "hint_some", "hint_full"]

func _show_hint(key: String, secs: float, again := false) -> void:
	if _hints_seen.has(key) and not again:
		return
	# the lesson's slip already says these
	if tut.holds_back_trouble() and (key in TUT_SAYS or key.begins_with("hint_start")):
		return
	_hints_seen[key] = true
	_hint = Game.t(key)
	_hint_t = secs

## A word to the player, in the line at the bottom: nothing pops up in a corner of the picture.
func tell(text: String, secs := 5.0) -> void:
	if mode == Mode.PLAY:
		_hint = text
		_hint_t = secs
	else:
		ui.tell(text, secs)

func _hints(dt: float) -> void:
	_hint_t -= dt
	if _hint_t <= 0.0:
		_hint = ""
	if world.night_factor() > 0.55 and not _dark:
		_dark = true
		if not world.outdoors:
			return
		if not player.lamp_on:
			_show_hint("hint_lamp", 6.0)
	# the first nights: nobody has to know by heart where things are
	if world.has_paper and Game.night <= 3 and t > 14.0 and _hint == "" and not player.paper.used and not tut.holds_back_trouble():
		_show_hint("hint_map", 9.0)
	if length - t < 60.0 and not _warned_hint:
		_warned_hint = true
		_show_hint("hint_time", 7.0)
	if length - t < 30.0 and not _warned:
		_warned = true
		tell(Game.t("n_time"), 6.0)
	if player.bucket.size() > 0 and not player.is_full() and not _hints_seen.has("hint_some") and player.bucket.size() >= 6 and not tut.holds_back_trouble():
		_hints_seen["hint_some"] = true
		_hint = Game.t("hint_some") % Game.fmt_kg(player.bucket_kg)
		_hint_t = 6.0

func _setup_ambience() -> void:
	for n in ["rain_loop", "frogs_loop", "crickets_loop"]:
		var p := AudioStreamPlayer.new()
		p.stream = Game.sound(n)
		p.volume_db = -60.0
		add_child(p)
		if p.stream:
			p.play()
		_amb[n] = p

func _ambience(dt: float) -> void:
	var nf := world.night_factor()
	var r := rain if mode == Mode.PLAY else 0.18
	var hush := 7.0 * voice.over              # somebody near is speaking: it all steps back a little
	var targets := {
		"rain_loop": linear_to_db(clampf((0.15 + r * 0.85) * float(world.amb.rain), 0.001, 1.0)) - 6.0 - hush,
		"frogs_loop": linear_to_db(clampf((nf * 0.7 + 0.05) * float(world.amb.frogs), 0.001, 1.0)) - 10.0 - hush,
		"crickets_loop": linear_to_db(clampf(((1.0 - nf) * 0.6 + 0.1) * float(world.amb.crickets), 0.001, 1.0)) - 14.0 - hush,
	}
	for n in _amb:
		var p: AudioStreamPlayer = _amb[n]
		p.volume_db = move_toward(p.volume_db, targets[n], dt * 20.0)
	_owl_t -= dt
	if _owl_t <= 0.0:
		_owl_t = randf_range(25.0, 60.0)
		if nf > 0.6 and mode == Mode.PLAY and world.outdoors:
			Game.play_at("owl", player.global_position + Vector3(randf_range(-30, 30), 8, -35), self, -6.0)
	# underground: water dripping somewhere in the dark, and the vault giving it back
	_drip_t -= dt
	if _drip_t <= 0.0:
		_drip_t = randf_range(1.2, 4.5)
		if mode == Mode.PLAY and not world.outdoors:
			var a := randf() * TAU
			var at := player.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(2.5, 9.0)
			at.y += randf_range(1.0, 2.0)
			Game.play_at("drip%d" % randi_range(1, 3), at, self, randf_range(-14.0, -6.0), randf_range(0.9, 1.15))

# --- test switches (used for screenshots and the two-window network test) ---------------------------

func _test_screen(s: String) -> void:
	match s:
		"custom":
			ui.open_custom("menu")
			if _args.has("take"):              # test: --take=N presses one of the ready-made pickers
				(ui.ready_ones.get_child(int(_args.take)) as Button).pressed.emit()
		"join":
			ui.show_screen("join")
		"settings":
			ui.show_screen("settings")
		"loading":
			ui.show_loading(Maps.title("erdo"))
			ui._loading_progress(0.55)
		"settings_graphics", "settings_controls", "settings_audio":
			ui.show_screen("settings")
			ui._show_set_tab(s.trim_prefix("settings_"))

## Test runs: what the team has when it starts. --garden=bed,barrel,compost,glass (or all), --lettuce=N,
## --paprika=N, --kit=tea,kolomp,talp,paprikas (or all), --village=lampak,ora,bolt,szinpad (or all),
## --keep=2,3,6 (kinds of rare snails), --lv=bucket,tool,lamp,boots,coat, --due (the bailiff is here),
## --seized=lamp (and he has taken it), --paid=N (instalments).
func _test_belongings() -> void:
	var list := func(key: String, everything: Array) -> Array:
		var v := String(_args.get(key, ""))
		return everything if v == "all" else Array(v.split(",", false))
	if _args.has("garden"):
		Game.garden = {}
		for id in list.call("garden", Game.GARDEN.map(func(g: Dictionary) -> String: return g.id)):
			Game.garden[id] = true
	if _args.has("lettuce"):
		Game.lettuce = int(_args.lettuce)
	if _args.has("paprika"):
		Game.paprika = int(_args.paprika)
	if _args.has("kit"):
		Game.kit = list.call("kit", Village.KIT.keys())
	if _args.has("village"):
		Game.village = list.call("village", Village.REPAIRS.map(func(r: Dictionary) -> String: return r.id))
	if _args.has("keep"):
		for sp in list.call("keep", ["2", "3", "4", "5", "6", "7"]):
			var r: Array = Snail.RARE[int(sp)]
			Game.collection.append([int(sp), (float(r[3]) + float(r[4])) * 0.5, float(int(sp)) * 3.1])
	if _args.has("picked"):
		Game.tally["picked"] = float(_args.picked)
	if _args.has("sk"):
		Game.skill = Game.skill_list(Array(String(_args.sk).split(",")).map(func(q): return int(q)))
	if _args.has("lv"):
		var l := String(_args.lv).split(",")
		for i in mini(l.size(), Game.UPGRADES.size()):
			Game.lv[Game.UPGRADES[i].id] = int(l[i])
	if _args.has("pages"):
		Game.pages = list.call("pages", Village.PAGES)
	if _args.has("paid"):
		Game.debt.paid = int(_args.paid)
	if _args.has("fest"):
		# everything is ready for the festival (--fest=kut|rom|les|kilato: and that is where the snail is)
		Game.story.ch = Game.CHAPTERS.size() - 1
		Game.village = Village.REPAIRS.map(func(r: Dictionary) -> String: return r.id)
		Game.pages = Village.PAGES.duplicate()
		Game.maps = Maps.LIST.duplicate()
		Game.debt.paid = Village.DEBT.size()
	if _args.has("due") or _args.has("seized"):
		Game.debt.due = true
	if _args.has("seized"):
		Game.debt.seized = String(_args.seized)
		Game.debt.extra = Village.FEE

## Test runs: --fest_do=go,e,stage,... one after the other, --fest_every seconds apart from --fest_at on:
## go (up to the snail), friend (up to whoever has it), van, stage, e (tap the key), hold (keep it down until
## the next one), slip, wait. Says how things stand after each.
func _test_fest() -> void:
	if not _args.has("fest_do") or mode != Mode.PLAY or not fest.on:
		return
	var acts := String(_args.fest_do).split(",")
	var gap := float(_args.get("fest_every", "3"))
	if not _args.has("_fest0"):
		_args["_fest0"] = t
	var from := float(_args._fest0) + float(_args.get("fest_at", "4"))
	var i := int((t - from) / gap)
	if t < from or i == int(_args.get("_fested", -1)) or i > acts.size():
		return
	_args["_fested"] = i
	Input.action_release("interact")
	var s := fest.snail()
	print("[fest] t=%.1f after %s: by=%d me=%d holding=%d known=%s at=%s me at %s deal=%.1f \"%s\"%s" % [t, acts[i - 1] if i > 0 else "-", fest.by, Net.me(), player.held_id, fest.known,
		str(fest.at.snapped(Vector3.ONE * 0.1)), str(player.position.snapped(Vector3.ONE * 0.1)), player.deal, player.prompt, "" if s == null else " snail %d state %d" % [s.id, s.state]])
	if i >= acts.size():
		return
	var up_to := func(p: Vector3, far: float) -> void:
		var q := p
		for k in 24:
			q = p + Vector3(sin(k * 0.8), 0, cos(k * 0.8)) * far
			if world.open_at(q.x, q.z):
				break
		player.spawn_at(Vector3(q.x, world.floor_y(q.x, q.z), q.z), atan2(q.x - p.x, q.z - p.z))
		player.pitch = -atan2(world.floor_y(q.x, q.z) + 1.12 - p.y, far)
	match String(acts[i]):
		"go":
			up_to.call(fest.at + Vector3(0, 0.05, 0), 0.85)
		"friend":
			up_to.call(_picker_pos(fest.by) + Vector3(0, 0.9, 0), 1.2)
		"van":
			var v := world.scale_pos + (Basis(Vector3.UP, world.stall_yaw) * Vector3(0, 0, -1.6))
			player.spawn_at(Vector3(v.x, world.floor_y(v.x, v.z), v.z), world.stall_yaw + PI)
		"stage":
			var st := fest.podium() + Vector3(0, 0, 0.75)
			player.spawn_at(st, 0.0)
		"e":
			Input.action_press("interact")
			await get_tree().create_timer(0.15).timeout
			Input.action_release("interact")
		"hold":
			Input.action_press("interact")
		"slip":
			player.slip()

## Test runs: --hop=X,Z,TX,TZ,GO[;...] puts us at X,Z looking at TX,TZ, every 3 seconds the next one; GO: 0 a jump on
## the spot, 1 walking, 2 running, and how long after setting off (s) the key comes. Says where it takes us.
func _test_hop() -> void:
	var hops := String(_args.hop).split(";")
	var i := int((t - 1.5) / 3.0)
	if t < 1.5 or i > hops.size():
		return
	var u := fmod(t - 1.5, 3.0)
	var was := u - get_process_delta_time()
	if was < 0.0:
		for a in ["move_forward", "sprint"]:
			Input.action_release(a)
		if i == hops.size():
			print("[hop] done")
			return
		var h := hops[i].split_floats(",")
		if _args.has("hop_cart") and cart and player.pulling():
			player.yaw = atan2(player.position.x - h[2], player.position.z - h[3])      # (from where we are, the cart behind us)
		else:
			player.spawn_at(Vector3(h[0], 0, h[1]), atan2(h[0] - h[2], h[1] - h[3]))
			if _args.has("hop_cart") and cart:
				player.spawn_at(cart.grip.global_position + Vector3(0.5, 0, 0.2), 0.0)
				player.said.emit("cart_take", null)
		_args["_top"] = -99.0
		print("[hop] %d from %.2f %.2f floor %.2f" % [i, h[0], h[1], player.position.y])
	if i >= hops.size():
		return
	var q := hops[i].split_floats(",")
	if u > 0.3 and was <= 0.3 and q[4] > 0.0:
		Input.action_press("move_forward")
		if q[4] > 1.0:
			Input.action_press("sprint")
	var press := 0.3 + (q[5] if q.size() > 5 else 0.5)
	if u > press and was <= press:
		Input.action_press("jump")
		Input.action_release.call_deferred("jump")
	if u > 2.4 and was <= 2.4:
		Input.action_release("move_forward")
	_args["_top"] = maxf(float(_args.get("_top", -99.0)), player.position.y - world.floor_y(player.position.x, player.position.z))
	if u > 0.25 and _frames % int(_args.get("hop_every", "6")) == 0:
		print("[hop] %.2f at %.2f %.2f, %.2f over the ground, code %.2f, perch %s, eyes %.3f, most %.2f" % [u, player.position.x, player.position.z, player.position.y - world.floor_y(player.position.x, player.position.z), player.jump.code, player._perch, player.camera.position.y, _args._top])

## Test runs: --see_hop: what we see of the others' jumps.
func _test_see_hop() -> void:
	for id in remotes:
		var r: RemotePlayer = remotes[id]
		if r.jump.code >= 0.0 and _frames % 4 == 0:
			print("[see_hop] %.2f: %d is %.2f over the ground, code %.2f, knees %.2f" % [t, id, r.position.y - world.floor_y(r.position.x, r.position.z), r.jump.code, r.jump.tuck()])

## Test runs: --use=up:kilato,page:kilato,down:kilato,hatch,... goes up to each of these things in the world,
## looks at it and taps the key, --use_every seconds apart; says what the prompt was and what came of it.
func _test_use() -> void:
	if not _args.has("use") or player == null or not (mode == Mode.PLAY or (mode == Mode.LOBBY and _roam)):
		return
	# (a key counts as just pressed only in the frame it goes down in: from here, not from after a timer)
	var tap := int(_args.get("_tap", 0))
	if tap > 0:
		_args["_tap"] = tap - 1
		if tap == 3:
			Input.action_press("interact")
		elif tap == 1:
			Input.action_release("interact")
	var ids := String(_args.use).split(",")
	var now := Time.get_ticks_msec() * 0.001 if not _args.has("use_t") else t
	if not _args.has("_use0"):
		_args["_use0"] = now + float(_args.get("use_at", "3"))
	var i := int((now - float(_args._use0)) / float(_args.get("use_every", "4")))
	if now < float(_args._use0) or i == int(_args.get("_used", -1)) or i > ids.size():
		return
	_args["_used"] = i
	if i > 0:
		print("[use] after %s: me at %s, loft \"%s\", pages %s, screen %s, reading %s, chapter %d, snails near %d of %d%s" % [ids[i - 1], str(player.position.snapped(Vector3.ONE * 0.1)), player.loft,
			str(Game.pages), ui.screen, str(ui.page_busy()), int(Game.story.ch), field.count_near(player.position, 12.0), field.snails.size(),
			"".join(remotes.values().map(func(r: RemotePlayer): return ", %d at %s" % [r.peer, str(r.position.snapped(Vector3.ONE * 0.1))]))])
		ui.close_page()
	if i >= ids.size():
		return
	var it := {}
	for e: Dictionary in world.interactables:
		if String(e.id) == ids[i]:
			it = e
	if it.is_empty():
		print("[use] no ", ids[i])
		return
	var p: Vector3 = it.pos
	if player.loft == "":
		var q := p
		for k in 48:
			q = p + Vector3(sin(k * 0.8), 0, cos(k * 0.8)) * (0.75 + 0.01 * k)
			if (not world.has_method("open_at") or world.open_at(q.x, q.z)) and not world.is_solid(q.x, q.z) and absf(world.floor_y(q.x, q.z) - p.y) < 2.0:
				break
		player.spawn_at(Vector3(q.x, world.floor_y(q.x, q.z), q.z), atan2(q.x - p.x, q.z - p.z))
	await get_tree().create_timer(0.4).timeout
	var eye: Vector3 = player.camera.global_position
	player.yaw = atan2(eye.x - p.x, eye.z - p.z)
	player.pitch = atan2(p.y - eye.y, Vector2(eye.x - p.x, eye.z - p.z).length())
	await get_tree().create_timer(0.4).timeout
	print("[use] %s: at %s (%.2f m off), prompt \"%s\"" % [ids[i], str(player.position.snapped(Vector3.ONE * 0.1)), eye.distance_to(p), player.prompt])
	_args["_tap"] = 3

## Test runs with two: --pairs=12:take,16:give,20:wall ... at these seconds of the night we go to our friend (or to the
## wall) and do that; --wall=x,z,yaw stands one there. take, give, back, down: buckets; wall: our hands are the step;
## up, pick, jump: on somebody's; off: enough.
func _test_pairs() -> void:
	if not _args.has("pairs") and not _args.has("wall") or mode != Mode.PLAY:
		return
	if _args.has("wall") and not _args.has("_wall"):
		_args["_wall"] = 1
		var q := String(_args.wall).split(",")
		var at := Vector3(float(q[0]), 0, float(q[1]))
		at.y = world.floor_y(at.x, at.z)
		world.add_wall(Transform3D(Basis(Vector3.UP, float(q[2])), at))
	if not _args.has("pairs"):
		return
	for e in String(_args.pairs).split(","):
		var at := float(e.get_slice(":", 0))
		if t < at or t > at + 1.0 or _args.has("_p" + e):
			continue
		_args["_p" + e] = 1
		var what := e.get_slice(":", 1)
		var it := 0
		for id: int in remotes:
			it = id
		if _args.has("pal"):
			it = int(_args.pal)
		if what in ["take", "give", "back", "up"] and it != 0:
			var rp := remotes[it] as RemotePlayer
			var p := rp.global_position + Vector3(0.75, 0, 0.55)
			player.spawn_at(Vector3(p.x, world.floor_y(p.x, p.z), p.z), atan2(p.x - rp.position.x, p.z - rp.position.z))
			await get_tree().create_timer(float(_args.get("pal_wait", "0.35"))).timeout
			print("[pairs] t=%.1f %s: looks at %d, %s, prompt \"%s\"" % [t, what, player.mate, player.mate_use, player.prompt])
			player.said.emit("mate_" + what, it)
		elif what == "down":
			player.said.emit("second_down", null)
		elif what == "bell":
			_args["_tap"] = 3
			print("[pairs] t=%.1f bell: prompt \"%s\", within reach \"%s\"" % [t, player.prompt, player.perch_thing])
			player.said.emit("bak_grab", -1)
			player.said.emit("use", player.perch_thing)
		elif what == "walls":
			for i in world.walls.size():
				print("[pairs] wall %d: %s" % [i, pairs.wall_report(i)])
		elif what.begins_with("room"):
			# room/18/2/12: where a wall would have room, so far round there
			pairs.wall_room(float(what.get_slice("/", 1)), float(what.get_slice("/", 2)), float(what.get_slice("/", 3)))
		elif what.begins_with("wall"):
			# wall: the first one, wall/3: that one, wall/bell: the one with the little bell on it, wall/snail: one with a snail
			var i := (world as WorldValley).things.places.bell_wall if what.ends_with("bell") else int(what.get_slice("/", 1)) if "/" in what else 0
			if what.ends_with("snail"):
				for s: Snail in field.snails.values():
					i = maxi(i, s.perch)
			var w: Transform3D = world.walls[i].x
			player.spawn_at(w * Vector3(0.1, 0, 0.8), w.basis.get_euler().y)
			await get_tree().create_timer(0.35).timeout
			print("[pairs] t=%.1f wall: prompt \"%s\"" % [t, player.prompt])
			player.said.emit("use", "bak:%d" % i)
		elif what == "pick":
			var got := 0
			for s: Snail in field.snails.values():
				if s.perch == field.perch_at and s.state == Snail.State.CRAWL:
					got = s.id
					var d := s.global_position + Vector3(0, 0.02, 0) - player.camera.global_position
					player.yaw = atan2(-d.x, -d.z)
					player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
			await get_tree().create_timer(0.2).timeout
			print("[pairs] t=%.1f pick: %d on the wall, aimed at %s, prompt \"%s\", eyes %.2f above the ground" % [t, got, str(player.candidate), player.prompt, player.camera.global_position.y - world.ground_y(player.position.x, player.position.z)])
			_args["_tap"] = 3
			if player.candidate:
				player.pending_pick = player.candidate.id
				player.view.pick(player.candidate)
				player.said.emit("bak_grab", player.candidate.id)
				player.said.emit("pick", player.candidate.id)
		elif what in ["jump", "over"]:
			var ww: Transform3D = world.walls[field.perch_at].x if field.perch_at >= 0 else Transform3D()
			player.yaw = ww.basis.get_euler().y + (PI if what == "jump" else 0.0)
			await get_tree().create_timer(0.8).timeout
			print("[pairs] t=%.1f %s: prompt \"%s\"" % [t, what, player.prompt])
			player.said.emit("bak_down", player.pair_near)
		elif what == "off":
			player.said.emit("bak_off", null)
		elif what == "cart" and cart:
			player.spawn_at(cart.global_position + cart.global_basis.z * -1.2, cart.yaw())
			await get_tree().create_timer(0.35).timeout
			player.said.emit("cart_take", null)
		elif what == "quit":
			Game.quit()
		await get_tree().create_timer(2.2).timeout
		if cart:
			print("[pairs] t=%.1f handcart pulled by %d, at %s" % [t, cart_by, str(cart.global_position.snapped(Vector3.ONE * 0.1))])
		print("[pairs] t=%.1f after %s: my bucket %d (lost %s), second %d of %.2f kg, lock \"%s\", held %s, bak %s, at %s; friends %s" % [t, what, player.bucket.size(), str(player.bucket_lost), player.second, player.second_kg, player.pair_lock, str(pairs.held),
			str(pairs.bak.keys()) + " up " + str(pairs.ups.keys()), str(player.position.snapped(Vector3.ONE * 0.01)), str(remotes.values().map(func(r): return [r.global_position.snapped(Vector3.ONE * 0.01), r.lost]))])

## Test runs: --chat=SEC/WHO/ANSWERS[/x,z];…: at SEC we stand before somebody (res:haz1, mester, vegh, polgi, boltos,
## buyer; x,z: there, in their own space), have a word with them and give these answers one after the other (1-2-1; 0:
## goodbye; nothing: we leave it at the question; e, w, s, x and k1-k3: with that very key, x is Esc).
func _test_chat() -> void:
	if not _args.has("chat") or mode != Mode.PLAY and not (mode == Mode.LOBBY and _roam):
		return
	for e in String(_args.chat).split(";"):
		var q := e.split("/")
		var now := t if mode == Mode.PLAY else _real_t
		if now < float(q[0]) or _args.has("_c" + e) or talk.busy():
			continue
		_args["_c" + e] = 1
		var id := q[1]
		if id.begins_with("res:"):
			var hs := (world as WorldValley).things.homes
			hs.set_door(id.get_slice(":", 1), true, false)
			hs._furnish(id.get_slice(":", 1))
			hs.homes[id.get_slice(":", 1)].res["off"] = false
		var n := talk._figure(String(Talk.PEOPLE.get(id, "")), id.get_slice(":", 1) if id.begins_with("res:") else "")
		if n == null:
			print("[chat] nobody there: ", id)
			continue
		if id == "buyer":
			player.spawn_at(world.scale_pos + (world.scale_pos - n.npc.global_position).normalized() * 0.7, 0.0)
		else:
			var o := (q[3] if q.size() > 3 else "0.15,-1.15").split(",")
			var p := n.global_transform * Vector3(float(o[0]), 0, float(o[1]))
			player.spawn_at(Vector3(p.x, n.global_position.y, p.z), atan2(p.x - n.global_position.x, p.z - n.global_position.z))
		await get_tree().create_timer(0.5).timeout
		print("[chat] t=%.1f %s: prompt \"%s\", target %s, near van %s" % [now, id, player.prompt, str(player.use_target.get("id", "")), str(player.near_van)])
		if id == "buyer":
			player.said.emit("empty_van", null)
		else:
			player.said.emit("use", id)
		if q.size() < 3 or q[2] == "":
			continue
		for a in q[2].split("-"):
			await get_tree().create_timer(0.8).timeout
			print("[chat]   \"%s\"%s | %s" % [talk.box._words.text, " (" + talk.box._note.text + ")" if talk.box._note.visible else "", str(talk._answers.map(func(x): return x[0]))])
			if talk.who == "":
				print("[chat]   (over already)")
				break
			if not a.is_valid_int():
				var key: Key = {"e": KEY_E, "w": KEY_W, "s": KEY_S, "x": KEY_ESCAPE}.get(a, KEY_0 + int(a))
				for down in [true, false]:
					var ev := InputEventKey.new()
					ev.keycode = key
					ev.physical_keycode = key
					ev.pressed = down
					Input.parse_input_event(ev)
					await get_tree().process_frame
					await get_tree().process_frame
				print("[chat]     %s: row %d, screen %s, roam %s, paused %s, our look free %s" % [a, talk.box._sel, ui.screen, str(_roam), str(get_tree().paused), str(player.talk_to == null)])
			elif int(a) == 0:
				talk.leave()
			else:
				talk.box._answer(int(a) - 1)
		await get_tree().create_timer(0.8).timeout
		print("[chat]   \"%s\"%s | %s; talking %s, above their head \"%s\", errands %s, on backs %s" % [talk.box._words.text, " (" + talk.box._note.text + ")" if talk.box._note.visible else "", str(talk._answers.map(func(x): return x[0])), talk.who, talk._speech(n).text, str(Game.errands), str(errands.has)])

## Test runs: --errand=SECONDS:res:haz1,... stands before whoever lives there (door open) and talks, thing:haz1
## goes to what lies about for that house and takes it, give:N puts N Roman snails into our bucket.
func _test_errands() -> void:
	if not _args.has("errand") or mode != Mode.PLAY and not (mode == Mode.LOBBY and _roam):
		return
	for e in String(_args.errand).split(","):
		var at := float(e.get_slice(":", 0))
		var now := t if mode == Mode.PLAY else _real_t
		if now < at or now > at + 1.0 or _args.has("_e" + e):
			continue
		_args["_e" + e] = 1
		var id := e.substr(e.find(":") + 1)
		var what := id.get_slice(":", 0)
		if what == "give":
			for n in int(id.get_slice(":", 1)):
				(buckets.get_or_add(Net.me(), []) as Array).append([34.0, int(id.get_slice(":", 2)) if id.count(":") > 1 else 0])
			player.set_bucket(buckets[Net.me()])
		elif what == "res":
			var hs := (world as WorldValley).things.homes
			hs.set_door(id.get_slice(":", 1), true, false)
			hs._furnish(id.get_slice(":", 1))
			var h: Dictionary = hs.homes[id.get_slice(":", 1)]
			var v: Villager = h.who
			var p := v.global_transform * Vector3(0.15, 0, -1.15)
			player.spawn_at(Vector3(p.x, v.global_position.y, p.z), v.global_rotation.y + PI)
		elif what == "door":
			var h: Dictionary = (world as WorldValley).things.homes.homes[id.get_slice(":", 1)]
			var o: Vector3 = (h.inv as Transform3D).affine_inverse().basis.z.normalized()
			var p: Vector3 = h.door + o * 1.1
			player.spawn_at(Vector3(p.x, world.floor_y(p.x, p.z), p.z), atan2(o.x, o.z))
		elif what == "far":
			player.spawn_at(world.spawn, 0.0)
		elif what == "thing" and errands._things.has(id.get_slice(":", 1)):
			var q: Vector3 = errands._things[id.get_slice(":", 1)][1].pos
			player.spawn_at(Vector3(q.x + 0.8, world.floor_y(q.x + 0.8, q.z), q.z), PI / 2)
			player.pitch = atan2(q.y - player.position.y - 1.12, 0.8)
		await get_tree().create_timer(0.7).timeout
		print("[res] t=%.1f at %s: prompt \"%s\", target %s" % [now, id, player.prompt, str(player.use_target.get("id", ""))])
		if what == "sell":
			player.said.emit("sell", null)
		elif what != "give" and what != "far":
			player.said.emit("use", id)
		if what == "res" and talk.who != "" and Errands.wants(talk.house):
			talk.choose(0)                       # (yes, we are on it)
		await get_tree().create_timer(0.6).timeout
		var said := ""
		if what == "res":
			said = (world as WorldValley).things.homes.villager(id.get_slice(":", 1)).speech.text
			talk.close()
		print("[res]    -> %s; doors %s; on backs %s, ours \"%s\", money %d, lettuce %d; errands %s; lines %s" % [said, str((world as WorldValley).things.homes.open_doors()), str(errands.has), player.rig.tied, Game.money, Game.lettuce, str(Game.errands), str(errands.lines())])

## Test runs: --indoors[=haz1,haz2] walks into each house on foot, to whoever lives there, into the other room and
## out again, and says where it could not get through.
func _test_indoors() -> void:
	if not _args.has("indoors") or mode != Mode.PLAY or t < 1.0 or _args.has("_in"):
		return
	_args["_in"] = 1
	var hs := (world as WorldValley).things.homes
	var some := String(_args.indoors).split(",", false)
	for id: String in ValleyHomes.HOMES:
		if String(_args.indoors) != "1" and not id in some:
			continue
		var h: Dictionary = hs.homes[id]
		var p := ValleyHomes.porch(h.kind)
		var xf: Transform3D = h.xf
		hs._furnish(id)
		hs.set_door(id, true, false)
		var v: Villager = h.who
		var to: Vector3 = xf.affine_inverse() * (v.global_transform * Vector3(0.0, 0, -0.95))
		var dx := -1.75 if p else -0.55
		var px := -2.62 if p else -2.52
		var way := -0.58 if p else -0.02
		var legs := [Vector2(-1.22, 4.4), Vector2(-1.35, 2.1), Vector2(dx, 1.75), Vector2(dx, 0.55)] if p else [Vector2(dx, 4.8), Vector2(dx, 3.2), Vector2(dx, 1.9)]
		var back := legs.duplicate()
		back.reverse()
		var there := [Vector2(px + 0.7, way), Vector2(px - 0.7, way)] if to.x < px else [Vector2(to.x, to.z), Vector2(px + 0.7, way), Vector2(px - 0.7, way), Vector2(px + 0.7, way)]
		if to.x < px:
			there += [Vector2(to.x, to.z), Vector2(px - 0.7, way), Vector2(px + 0.7, way)]
		var a0: Vector3 = xf * Vector3(legs[0].x, 0, legs[0].y)
		player.spawn_at(Vector3(a0.x, world.floor_y(a0.x, a0.z), a0.z), 0.0)
		var log_ := []
		for q: Vector2 in legs.slice(1) + there + back:
			var goal := xf * Vector3(q.x, 0, q.y)
			var t0 := t
			var ok := false
			Input.action_press("move_forward")
			while t - t0 < 5.0:
				var d := Vector2(goal.x - player.position.x, goal.z - player.position.z)
				if d.length() < 0.28:
					ok = true
					break
				player.yaw = atan2(-d.x, -d.y)
				await get_tree().process_frame
			var l: Vector3 = h.inv * player.position
			log_.append("%s(%.1f,%.1f) %.1fs y%.2f" % ["" if ok else "STUCK at (%.2f,%.2f) for " % [l.x, l.z], q.x, q.y, t - t0, l.y])
			if not ok:
				player.spawn_at(Vector3(goal.x, player.position.y, goal.z), 0.0)
		Input.action_release("move_forward")
		print("[in] %s (%s): %s" % [id, h.kind, "; ".join(log_)])
	print("[in] done")

## Test runs: --ride=SECONDS:what,... boat or car gets in, row/X/Y rows (stick to the right, astern), pump pumps
## when it can, stop, brake, out; bike[/N[/x/z]] walks up to a bicycle and gets on it (from there, in its own space), go/X/Y[/1]
## steers and pedals (astern: the brake), set/X/Z/YAW puts it somewhere, look/A/B turns the eyes by A and to the height B; says every two seconds where everything is.
## Test: --pals=x,z,yaw[,look];... friends who are not there; --pal_picks=SEC,EVERY[,FAR[,HOW MANY]]: from then on each
## of them picks what lies so far ahead of them.
func _test_pals() -> void:
	if not _args.has("pals") or mode != Mode.PLAY:
		return
	var list := String(_args.pals).split(";")
	var every := String(_args.get("pal_picks", "1e9,2")).split(",")
	for i in list.size():
		var id := 201 + i
		var c := list[i].split(",")
		if not Net.players.has(id):
			var rng := RandomNumberGenerator.new()
			rng.seed = 5 + i * 3
			Net.players[id] = {"name": "", "look": CharRig.ready_look(int(c[3])) if c.size() > 3 else CharRig.random_look(rng)}
			_sync_remotes()
		var at := Vector3(float(c[0]), 0, float(c[1]))
		at.y = world.floor_y(at.x, at.z)
		var yaw := float(c[2])
		(remotes[id] as RemotePlayer).apply_state([at, yaw, -0.5, "idle", _args.has("lamp"), 0, 0.5, false, false])
		var k := int(floor((t - float(every[0]) - 0.45 * i) / float(every[1])))
		if k >= 0 and k >= int(_args.get("_pal%d" % i, 0)):
			_args["_pal%d" % i] = k + 1
			var far := float(every[2]) if every.size() > 2 else 0.95
			var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
			var first := -1
			for j in (int(every[3]) if every.size() > 3 else 1):
				var d := field.make_snail(at + fwd * (far + 0.13 * j) + Vector3(fwd.z, 0, -fwd.x) * (0.05 + 0.16 * (j % 3)))
				field.add(d)
				if j == 0:
					first = int(d.id)
			buckets[id] = []
			if Gear.sweeps():
				_host_rake(first, id)
			else:
				_host_pick(first, id)

func _test_rides() -> void:
	if not _args.has("ride") or mode != Mode.PLAY and not (mode == Mode.LOBBY and _roam):
		return
	var now := t if mode == Mode.PLAY else _real_t
	if now > float(_args.get("_rt", 0.0)):
		_args["_rt"] = now + float(_args.get("ride_dbg", "2"))
		print("[ride] t=%.1f boat %s yaw %.2f v %.2f %s; car s %.1f v %.2f way %d push %d %s; me %s lock \"%s\" prompt \"%s\"; friends %s" % [now, str(rides.at.snapped(Vector2.ONE * 0.1)), rides.yaw, rides.v, str(rides.who.boat), rides.s, rides.fast, rides.way,
			int(roundf(rides.phase_to / PI)), str(rides.who.car), str(player.position.snapped(Vector3.ONE * 0.1)), player.pair_lock, player.prompt, str(remotes.values().map(func(r): return r.global_position.snapped(Vector3.ONE * 0.1)))])
		for i in bikes.list.size():
			var o := bikes.list[i]
			if o.who != 0 or i == 0:
				print("[bike] t=%.1f %d who %d at %s yaw %.2f v %.2f steer %.2f lean %.2f foot %.2f t %.2f on %s; prompt \"%s\"" % [now, i, o.who, str(o.at.snapped(Vector3.ONE * 0.01)), o.yaw, o.v, o.steer, o.lean, o.foot, o.t,
					world.surface(o.at.x, o.at.z), player.ride_prompt if o.who == Net.me() else player.prompt])
	for e in String(_args.ride).split(","):
		var at := float(e.get_slice(":", 0))
		if now < at or now > at + 1.0 or _args.has("_r" + e):
			continue
		_args["_r" + e] = 1
		var what := e.get_slice(":", 1)
		var p := rides.places()
		if what == "boat" or what == "car":
			var n := p.boat if what == "boat" else p.car
			var to := n.global_transform * Vector3(1.4 if what == "boat" else -1.5, 0, 0.5 if Net.is_host() else -0.7)
			if what == "boat":
				to = p.stage_end - Vector3(ValleyPlaces.STAGE_TO.x, 0, ValleyPlaces.STAGE_TO.y) * (1.4 if Net.is_host() else 2.6)
			var d := n.global_position - to
			player.spawn_at(Vector3(to.x, world.floor_y(to.x, to.z), to.z), atan2(-d.x, -d.z))
			player.pitch = -0.4
			await get_tree().create_timer(0.4).timeout
			print("[ride] t=%.1f at the %s: prompt \"%s\" target %s" % [now, what, player.prompt, str(player.use_target.get("id", ""))])
			player.said.emit("use", "ride:" + what)
		elif what.begins_with("bike"):
			var o := bikes.list[clampi(int(what.get_slice("/", 1)), 0, bikes.list.size() - 1)]
			var q := Vector3(float(what.get_slice("/", 2)), 0, float(what.get_slice("/", 3))) if what.get_slice_count("/") > 3 else Vector3(-0.9, 0, -0.5)
			var to := o.at + Basis(Vector3.UP, o.yaw) * q
			player.spawn_at(Vector3(to.x, world.floor_y(to.x, to.z), to.z), atan2(to.x - o.at.x, to.z - o.at.z))
			player.pitch = -0.4
			if not _args.has("photo"):
				await get_tree().create_timer(0.4).timeout
			print("[ride] t=%.1f at the bicycle: prompt \"%s\" target %s" % [now, player.prompt, str(player.use_target.get("id", ""))])
			player.said.emit("use", "bike:%d" % bikes.list.find(o))
			await get_tree().process_frame
			print("[ride] on foot %.2f s from side %d: %s" % [o.walk, o.side, str(o.way)])
		elif what.begins_with("go/"):
			bikes._ai = Vector3(float(what.get_slice("/", 1)), float(what.get_slice("/", 2)), float(what.get_slice("/", 3)) if what.get_slice_count("/") > 3 else 0.0)
		elif what.begins_with("look/"):
			player.yaw += float(what.get_slice("/", 1))
			player.pitch = float(what.get_slice("/", 2))
		elif what.begins_with("set/"):
			var o := bikes.list[maxi(0, bikes.on(Net.me()))]
			bikes._put(o, Vector2(float(what.get_slice("/", 1)), float(what.get_slice("/", 2))), float(what.get_slice("/", 3)))
			bikes._was_yaw = o.yaw
			player.yaw = o.yaw
		elif what.begins_with("row"):
			rides._ai = Vector2(float(what.get_slice("/", 1)), float(what.get_slice("/", 2)))
		elif what.begins_with("in/"):
			player.said.emit("use", "ride:" + what.get_slice("/", 1))
		elif what.begins_with("at/"):
			var q := Vector2(float(what.get_slice("/", 1)), float(what.get_slice("/", 2)))
			player.spawn_at(Vector3(q.x, world.floor_y(q.x, q.y), q.y), float(what.get_slice("/", 3)))
		elif what == "stop":
			rides._ai = Vector2.INF
			rides._ai_pump = false
			bikes._ai = Vector3.INF
		elif what == "pump":
			rides._ai_pump = true
		elif what == "brake":
			Net.to_host("brake", true)
			await get_tree().create_timer(1.6).timeout
			Net.to_host("brake", false)
		elif what == "out":
			player.said.emit("ride_off", null)

## Test runs: --tend=bait,water,... does these one after the other, --tend_every seconds apart from
## --tend_at on; --aid_dbg says what came of it.
func _test_tend() -> void:
	if mode != Mode.PLAY:
		return
	if _args.has("tend"):
		var acts := String(_args.tend).split(",")
		var gap := float(_args.get("tend_every", "6"))
		var i := int((t - float(_args.get("tend_at", "4"))) / gap)
		if t >= float(_args.get("tend_at", "4")) and i < acts.size() and i != int(_args.get("_tended", -1)):
			_args["_tended"] = i
			print("[tend] t=%.1f %s: lettuce %d, cans %d, busy %s" % [t, acts[i], Game.lettuce, aid.cans, player.view.busy()])
			_tend(acts[i])
	if _args.has("aid_dbg") and _frames % 120 == 0:
		var near := field.count_near(player.position, 3.0)
		var b: Array = []
		for x in aid.baits:
			b.append([x.id, (x.p as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), field.count_near(x.p, 1.5)])
		print("[aid] t=%.1f me=%s near=%d baits=%s%s%s" % [t, player.position.snapped(Vector3(0.1, 0.1, 0.1)), near, str(b),
			"" if deer == null else " deer=%d %.1f m" % [deer.state, deer.position.distance_to(player.position)],
			"" if hog == null else " hog=%d %.1f m" % [hog.state, hog.position.distance_to(player.position)]])

func _test_hooks() -> void:
	if _args.is_empty():
		return
	_test_tend()
	_test_fest()
	_test_use()
	_test_pairs()
	_test_pals()
	_test_rides()
	_test_errands()
	_test_chat()
	_test_indoors()
	if _args.has("still") and mode == Mode.PLAY:
		t = minf(t, float(_args.still))          # test: the night stands still from there on
	if _args.has("press"):
		# test: --press=FRAME:text_key,... presses the first button that says so
		for e in String(_args.press).split(","):
			if _frames == int(e.get_slice(":", 0)):
				var says := Game.t(e.get_slice(":", 1))
				for b: Button in ui.find_children("*", "Button", true, false):
					if b.is_visible_in_tree() and not b.disabled and b.text == says:
						b.pressed.emit()
						print("[press] %s: skills %s, %d points left, holds %.2f kg" % [says, str(Game.skill), Game.skill_free(), Net.capacity(Net.me())])
						break
	if _args.has("adm") and admin:
		# test: --adm=FRAME:page[:words on a button];... opens the maker's menu at that page and presses that button
		for e in String(_args.adm).split(";"):
			if _frames == int(e.get_slice(":", 0)):
				admin.test(e.get_slice(":", 1), e.get_slice(":", 2) if e.get_slice_count(":") > 2 else "")
	if _args.has("put") and admin and mode == Mode.PLAY and t >= float(String(_args.put).get_slice(":", 0)):
		# test (with --adm=1:shut): --put=SEC:kind,n;kind,n puts so many snails of a kind down in front of us
		for q in String(_args.put).get_slice(":", 1).split(";"):
			admin._snails(int(q.get_slice(",", 0)), int(q.get_slice(",", 1)))
		_args.erase("put")
	if _args.has("notes") and mode == Mode.PLAY and _frames == int(_args.notes):
		# test: --notes=FRAME: a few snails picked, a rare one, a friend's rare one, the night's job done
		_on_player("in", [[31.0, Snail.Species.ROMAN], [30.0, Snail.Species.ROMAN], [22.0, Snail.Species.GROVE], [28.0, Snail.Species.ALBINO]])
		ui.got(Snail.Species.LEFTY, 33.0, Snail.rare_value(Snail.Species.LEFTY, 33.0), "Rusty")
		ui.banner("trophy", Game.t("goal_banner"), Game.goal_text(night.goal))
	if _args.has("hop") and mode == Mode.PLAY:
		_test_hop()
	if _args.has("see_hop") and mode == Mode.PLAY:
		_test_see_hop()
	if _args.has("slip") and mode == Mode.PLAY:
		# test: --slip=N seconds into the night: a few snails in the bucket (the host's), then down in the mud
		var was := t - get_process_delta_time()
		if was < float(_args.slip) and t >= float(_args.slip):
			if Net.is_host():
				buckets[Net.me()] = [[30.0, 0], [31.5, 0], [22.0, 1]]
				player.set_bucket(buckets[Net.me()])
			player.slip()
		if was < float(_args.slip) + 3.5 and t >= float(_args.slip) + 3.5:
			var close := 0
			for sn: Snail in field.snails.values():
				if sn.visible and sn.position.distance_to(player.position) < 2.5:
					close += 1
			print("[slip] bucket %d, snails %d, by our feet %d, down %s, awards %s" % [player.bucket.size(), field.snails.size(), close, player.is_down(), str(Game.tally)])
	# test: --card=N shows notebook page N's card (--tab=story opens the tab, in _go_lobby)
	if _args.has("card") and mode == Mode.LOBBY and _frames == int(_args.get("card_at", "40")):
		ui.story_card(int(_args.card))
	if _args.has("roam") and mode == Mode.LOBBY and not _roam and _frames > 20:
		# test: walk about the base from x,z facing yaw (and pitch)
		_start_roam()
		var rp := String(_args.roam).split(",")
		if rp.size() >= 3:
			player.spawn_at(Vector3(float(rp[0]), 0, float(rp[1])), float(rp[2]))
		if rp.size() >= 4:
			player.pitch = float(rp[3])
	if _args.has("shop") and mode == Mode.LOBBY and _roam and world is WorldBase:
		# test: --shop=1,6,1: stands before these of Shed.PLACES one after the other, looks at them, presses E
		var sh := (world as WorldBase).shed
		var list := String(_args.shop).split(",")
		var sf := int(_args.get("_sf", 0))
		_args["_sf"] = sf + 1
		var every := int(_args.get("shop_every", "120"))
		var si := sf / every
		if si < list.size():
			var k := int(list[si])
			match sf % every:
				0:
					var c := sh.to_global(sh._room(Shed.PLACES[k]).get_center())
					var out := Shed._away(Shed.PLACES[k])
					var at := c + out * (1.55 if String(Shed.PLACES[k].wall) == "floor" else 1.15)
					player.spawn_at(Vector3(at.x, 0, at.z), atan2(out.x, out.z))
					var eye := player.camera.global_position
					player.pitch = atan2(c.y - eye.y, Vector2(c.x - eye.x, c.z - eye.z).length())
				12:
					# (something may have been in the way: aim from where we really stand)
					var c2 := sh.to_global(sh._room(Shed.PLACES[k]).get_center()) - player.camera.global_position
					player.yaw = atan2(-c2.x, -c2.z)
					player.rotation.y = player.yaw
					player.pitch = atan2(c2.y, Vector2(c2.x, c2.z).length())
				50:
					print("[shop] %d looks at %d: %s  \"%s\" | money %d" % [k, _shop_at, str(_shop_card(k)), player.prompt, Game.money])
					Input.action_press("interact")
				52:
					Input.action_release("interact")
				110:
					print("[shop]    then %s, money %d, levels %s, says %s" % [_shop_card(k).state, Game.money, str(Game.lv), str(folk().mester.speech.talking())])
	if _args.has("press_home"):
		# test: press the main menu's Home button, then say where we ended up
		if mode == Mode.MENU and _frames == int(_args.press_home):
			ui.go_home.emit()
		if _frames == int(_args.press_home) + 150:
			print("[home] mode=%d roam=%s screen=%s map=%s" % [mode, _roam, ui.screen, world.map_id])
	if _args.has("walk_hold") and mode == Mode.PLAY and t >= float(_args.get("walk_from", "0")):
		# test: keep walking forward and say what happens while a snail sits in the palm
		Input.action_press("move_forward")
		if player.view.busy() and _frames % 5 == 0:
			print("[hold] pos=%s anim=%s moving=%.2f" % [player.position.snapped(Vector3(0.01, 0.01, 0.01)), player.rig.current_anim(), player.moving])
	if _args.has("dbg_roam") and mode == Mode.LOBBY and _frames % 60 == 0:
		var seen: Array = []
		for id in remotes:
			seen.append([id, (remotes[id] as Node3D).position.snapped(Vector3(0.1, 0.1, 0.1)), (remotes[id] as Node3D).visible])
		var shown: Array = []
		for r in lineup:
			shown.append((r as CharRig).visible)
		print("[roam] me=%s roamers=%s remotes=%s lineup=%s" % [_roam, str(_roamers.keys()), str(seen), str(shown)])
	if _args.has("voice_test"):
		voice.test_tone = true
		if _frames % 120 == 0 and Net.is_online():
			var jaws: Array = []
			for r in lineup:
				jaws.append(snappedf((r as CharRig).talk, 0.01))
			var vb := AudioServer.get_bus_index("Voice")
			var far: Array = []
			for id in remotes:
				jaws.append(snappedf((remotes[id] as RemotePlayer).rig.talk, 0.01))
				far.append(snappedf((remotes[id] as Node3D).position.distance_to(player.position), 0.1))
			print("[voice] talking=%s rx=%d rms=%.3f heard=%s talk=%s far=%s over=%.2f out=%.1f dB" % [voice.talking, voice.rx_packets, voice.rx_rms, str(voice.heard.keys()), str(jaws), str(far), voice.over,
				AudioServer.get_bus_peak_volume_left_db(vb, 0) if vb >= 0 else -99.0])
	if _args.has("dbg_hog") and mode == Mode.PLAY and _frames % 60 == 0 and hog:
		print("[hog] t=%.1f state=%d pos=(%.2f, %.2f) curl=%.2f snails=%d" % [t, hog.state, hog.position.x, hog.position.z, hog.curl, field.snails.size()])
	if _args.has("hog_near") and mode == Mode.PLAY and hog and _frames == int(_args.hog_near):
		# test: walk the player up to the hedgehog
		player.position = hog.position + Vector3(1.2, 0, 0)
	if _args.has("hog_front") and mode == Mode.PLAY and hog and _frames >= int(_args.hog_front) and _frames < int(_args.hog_front) + 3:
		# test: set the hedgehog down in front of the camera, side on
		var f := Vector3(-sin(player.yaw), 0, -cos(player.yaw))
		var p := player.position + f * float(_args.get("hog_d", "2.3"))
		p.y = world.ground_y(p.x, p.z)
		hog.position = p
		hog.rotation.y = player.yaw + PI / 2 + 0.5
		hog._target = p + Vector3(-cos(player.yaw), 0, sin(player.yaw)) * 3.0
	if _args.has("probe") and mode == Mode.PLAY and _frames == 80:
		# test: which meshes lie under a screen pixel (--probe=x,y on a 1600x900 screen)
		var xy := String(_args.probe).split(",")
		var px := Vector2(float(xy[0]), float(xy[1])) * (get_viewport().get_visible_rect().size / Vector2(1600, 900))
		var o := player.camera.project_ray_origin(px)
		var dir := player.camera.project_ray_normal(px)
		var hits: Array = []
		for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
			var gi := g as GeometryInstance3D
			if not gi.is_visible_in_tree():
				continue
			var bb := gi.global_transform * gi.get_aabb()
			var hit = bb.intersects_ray(o, dir)
			if hit != null:
				hits.append([o.distance_to(hit), str(gi.get_path()), bb.size])
		hits.sort_custom(func(a, b): return a[0] < b[0])
		for h in hits.slice(0, 8):
			print("[probe] %.1f m  %s  %s" % [h[0], h[1], h[2]])
	if _args.has("shroom_row") and mode == Mode.PLAY and _frames == int(_args.shroom_row) and Net.is_host():
		# test: one of each mushroom, full grown, in a row in front of the camera
		shrooms.clear()
		var f := Vector3(-sin(player.yaw), 0, -cos(player.yaw))
		var rt := Vector3(cos(player.yaw), 0, -sin(player.yaw))
		var arr: Array = []
		for i in 4:
			var p := player.position + f * float(_args.get("shroom_d", "1.25")) + rt * (float(i) - 1.5) * 0.42
			arr.append({"id": 100 + i, "k": ShroomField.KINDS[i], "pos": p, "g": 1.0})
		Net.to_all("shroom_add", arr)
	if _args.has("fx") and mode == Mode.PLAY and _frames == 30:
		player.add_fx(String(_args.fx), 40.0)
	if _args.has("eat_test") and mode == Mode.PLAY and _frames == int(_args.eat_test):
		var best := -1
		for id in shrooms.items:
			if float(shrooms.items[id].g) >= ShroomField.RIPE and (best < 0 or (shrooms.items[id].pos as Vector3).distance_to(player.position) < (shrooms.items[best].pos as Vector3).distance_to(player.position)):
				best = int(id)
		print("[shroom] %d out, eating %d" % [shrooms.items.size(), best])
		if best >= 0:
			Net.to_host("use", "sh:%d" % best)
	if _args.has("eat_test") and mode == Mode.PLAY and _frames == int(_args.eat_test) + 30:
		print("[shroom] %d out, fx %s, rain %.2f, lures %s" % [shrooms.items.size(), str(player.fx), rain, str(_lures)])
	if _args.has("gear_show") and mode == Mode.MENU and _frames == 3:
		_gear_show(String(_args.gear_show))
	if _args.has("zoo") and mode == Mode.MENU and _frames == 3:
		_zoo(String(_args.zoo))
	if _args.has("deer_zoo") and mode == Mode.MENU and _frames == 3:
		_deer_zoo_make(String(_args.deer_zoo))
	if _zoo_model:
		_zoo_model.rotation.y = float(_frames - 4) * PI / 4.0 + float(_args.get("orbit0", "0"))
	if _args.has("face_snail") and mode == Mode.PLAY and _frames == int(_args.get("face_at", "40")):
		var best: Snail = null
		for s in field.snails.values():
			var sn := s as Snail
			if best == null or sn.position.distance_to(player.position) < best.position.distance_to(player.position):
				best = sn
		if best:
			var a := randf() * TAU
			var back := Vector3(cos(a), 0, sin(a)) * float(_args.face_snail)
			var y := atan2(back.x, back.z)
			player.spawn_at(best.position + back, y)
			player.pitch = -atan2(1.05, float(_args.face_snail))
	if _args.has("walk_in") and mode == Mode.LOBBY and _roam:
		# test: walk straight ahead about the base (through the caravan door)
		Input.action_press("move_forward")
		if _frames % 30 == 0:
			print("[walk_in] ", player.position.snapped(Vector3(0.01, 0.01, 0.01)), " prompt=", player.prompt)
	if _args.has("autoplay") and mode == Mode.PLAY:
		_autoplay()
	if _args.has("tut_play") and mode == Mode.PLAY:
		_tut_play()
	if _args.has("pause_at") and _frames == int(_args.pause_at):
		# test: Esc, as a person would press it
		var ev := InputEventAction.new()
		ev.action = "pause"
		ev.pressed = true
		Input.parse_input_event(ev)
	if _args.has("skip_at") and _frames == int(_args.skip_at):
		print("[tut] skip button shown=", ui._tut_skip_btn.visible, " active=", tut.active)
		ui._tut_skip_btn.pressed.emit()
		print("[tut] after skip: active=", tut.active, " card=", ui.tut_shown(), " done=", Game.settings.tutorial_done)
	if _args.has("walk") and mode == Mode.PLAY:
		# test runs: walk ahead, weaving a little, to see what the hands and the container do
		Input.action_press("move_forward")
		if _args.walk == "sprint":
			Input.action_press("sprint")
		player.yaw += sin(_real_t * 1.3) * get_process_delta_time() * 0.9
	if _args.has("goto") and (mode == Mode.PLAY or (mode == Mode.LOBBY and _roam)):
		_goto_step()
	if _args.has("dbg_snails") and mode == Mode.PLAY and _frames % 120 == 0:
		var p := player.global_position
		var lamp := 0
		var fwd := -player.camera.global_basis.z
		for s in field.snails.values():
			var sn := s as Snail
			var to := sn.global_position - player.camera.global_position
			if to.length() < 6.0 and to.normalized().dot(fwd) > 0.85:
				lamp += 1
		print("[snails] total=", field.snails.size(), " r8=", field.count_near(p, 8.0), " r4=", field.count_near(p, 4.0), " in_lamp=", lamp, " want=", field.local_want())
		var odd := field.snails.values().filter(func(x): return (x as Snail).species in Snail.LIGHT)
		print("[sky] storm %.2f fog %.2f, out %s, holds %.2f kg, others %s" % [sky.x, sky.y, str(odd.map(func(x): return [(x as Snail).species, (x as Snail).position.distance_to(p) as int])),
			player.capacity(), str(Net.players.keys().map(func(k): return [k, Net.players[k].skill, Net.capacity(k)]))])
	if _args.has("read") and mode == Mode.PLAY and not player.paper.used and t > float(_args.read):
		player.paper.open(true)          # test runs: --read=SECS takes the map out, that far into the night
		print("[map] opened at %.1f s" % t)
	if _args.has("read") and mode == Mode.PLAY and _frames % 120 == 0:
		for r: RemotePlayer in remotes.values():
			print("[map] friend reading=", r.reading, " sheet=", r.rig.arms.sheet != null and r.rig.arms.sheet.visible, " mine=", player.paper.k)
	# --loop=erdo,mocsar,pince: a short night on each place in turn, the end screen, home, the next one
	if _args.has("loop") and Net.is_host():
		if mode != _loop_mode:
			_loop_mode = mode
			_loop_t = 0.0
			print("[loop] ", Mode.keys()[mode], " at ", world.map_id, " snails ", field.snails.size(), " money ", Game.money)
		_loop_t += get_process_delta_time()
		if mode == Mode.PLAY and running and _loop_t > 6.0:
			t = length
		elif mode == Mode.END and _loop_t > 3.0:
			_loop_t = -1000.0
			Net.to_all("base", null)
		elif mode == Mode.LOBBY and _loop_t > 2.0:
			_loop_t = -1000.0
			var rest := String(_args.loop).split(",", false)
			if rest.is_empty():
				print("[loop] done")
				Game.quit()
				return
			var nxt := rest[0]
			rest.remove_at(0)
			_args.loop = ",".join(rest)
			if not Game.maps.has(nxt):
				Game.maps.append(nxt)
			Game.map = nxt
			_host_start_night()
	if _args.has("end_at") and mode == Mode.PLAY and _real_t > float(_args.end_at) and Net.is_host() and running:
		if _args.has("haul"):
			# store screenshot of the end-of-night ticket: end on a good night's bucket (--haul=snails)
			var b: Array = buckets.get(Net.me(), [])
			for i in int(_args.haul):
				b.append([snappedf(randf_range(30.4, 41.5), 0.1), Snail.Species.ROMAN])
			buckets[Net.me()] = b
		t = length
	if _args.has("shot_end") and mode == Mode.END:
		_end_frames += 1
	var shoot := _frames == int(_args.get("shot_at", "90")) if not _args.has("shot_end") else _end_frames == 20
	if _args.has("blind"):
		# test: no 3D is drawn until that frame, so a picture of a later moment comes quickly
		get_tree().root.disable_3d = _frames < int(_args.blind)
	if _args.has("nan") and not _args.has("tour") and _frames % 100 == 99:
		print("[nan] frame %d: %d pixels repaired since the last line" % [_frames, _nan_new()])
	if _args.has("perf"):
		_perf.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	if _args.has("perf") and _perf.size() == 120:
		_perf.sort()
		print("[perf] script and scene per frame: half of them %.2f ms, 9 of 10 %.2f, worst %.2f, %.2f | nodes %d" % [_perf[60], _perf[108], _perf[118], _perf[119],
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
		_perf.clear()
	if _args.has("perf") and _frames % 10 == 0 and _frames > 0 and DisplayServer.get_name() != "headless":
		# test: what the renderer draws in a frame, and how long frames take
		print("[perf] frame %d  %.1f ms  primitives %d  draw calls %d  objects %d" % [_frames, get_process_delta_time() * 1000.0,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
	if _args.has("tour"):
		_tour_step()
	if _args.has("count"):
		if _args.has("see_through"):
			get_viewport().use_occlusion_culling = false       # test: as if nothing hid anything
		_count_step()
	if _args.has("shot") and shoot and not _args.has("tour"):
		var img := get_viewport().get_texture().get_image()
		img.save_png(String(_args.shot))
		print("[shot] ", _args.shot)
		if not _args.has("keep"):
			Game.quit()
	if _args.has("quit_at") and _real_t > float(_args.quit_at):
		if _args.has("walk") and player:
			print("[walk] at ", player.position.snapped(Vector3(0.01, 0.01, 0.01)), " deep ", snappedf(player.deep, 0.01))
		Game.quit()

## Test: --goto=x,z;x,z;... walks there on foot, through gates and round corners, and says how it went.
## (--run to hurry; --goto_every=N frames between reports)
var _goto_at := -1
var _goto_stuck := 0
var _goto_from := Vector3.ZERO
func _goto_step() -> void:
	var pts := String(_args.goto).split(";", false)
	if _goto_at < 0:
		_goto_at = 0
		_goto_from = player.position
		print("[goto] from ", player.position.snapped(Vector3(0.01, 0.01, 0.01)))
	if _goto_at >= pts.size():
		return
	var q := pts[_goto_at].split(",")
	if q[0] == "tower":
		# (so many metres before the doorway of the castle's tower, less than nothing: inside it)
		var at: Vector3 = (world as WorldValley).things.places.tower_at * Vector3(0, 0, float(q[1]))
		q = PackedStringArray([str(at.x), str(at.z)])
	var to := Vector2(float(q[0]) - player.position.x, float(q[1]) - player.position.z)
	if to.length() < 0.35:
		print("[goto] at %s after %.1f s  y %.2f  ground %.2f" % [pts[_goto_at], t if mode == Mode.PLAY else _real_t, player.position.y, world.ground_y(player.position.x, player.position.z)])
		_goto_at += 1
		if _goto_at >= pts.size():
			Input.action_release("move_forward")
			print("[goto] done")
			Game.quit()
		return
	player.yaw = lerp_angle(player.yaw, atan2(-to.x, -to.y), 0.15)
	Input.action_press("move_forward")
	if _args.has("run"):
		Input.action_press("sprint")
	if _frames % int(_args.get("goto_every", "120")) == 0:
		var moved := player.position.distance_to(_goto_from)
		_goto_from = player.position
		print("[goto] %s y %.2f %s moved %.2f  snails %d r8 %d want %d  %s%s" % [player.position.snapped(Vector3(0.01, 0.01, 0.01)), player.position.y - world.ground_y(player.position.x, player.position.z), player.surface,
			moved, field.snails.size(), field.count_near(player.position, 8.0), field.target_count() if mode == Mode.PLAY else 0, player.prompt, "  STUCK" if moved < 0.4 else ""])
		_goto_stuck = _goto_stuck + 1 if moved < 0.4 else 0
		if _goto_stuck >= 4:
			Game.quit()

## Test: visit several poses (--tour=x,z,yaw,pitch;x,z,yaw,pitch;...) and save a shot of each.
## With --nan, the pixels NanGuard had to repair are counted: how many at each pose, all its frames together.
var _nan_probed := false
var _nan_was := 0
func _nan_new() -> int:
	var now := NanGuard.live.tally() if NanGuard.live else PackedInt32Array()
	if now.is_empty():
		return -1                                # nothing was counted
	var all := now[0] + now[1] + now[3]
	var fresh := all - _nan_was
	_nan_was = all
	return fresh

## Test pictures: --photo=x,z,height,tx,tz,theight[,fov] looks from there to there (or car/..., boat/..., pal/...: x, y, z
## in that thing's own space) at --photo_t seconds of the night; nothing 3D is drawn until then, then --photo_n frames.
## --photo_ui=1 leaves the display on; --photo_every=N draws only each N-th frame; --photo=me is what the player sees. At home (--home --roam=...) the seconds
## count from the start of the game.
func _photo(now: float) -> void:
	var from := float(_args.get("photo_t", "10"))
	if _args.has("photo_up") and not _args.has("_photo_n"):
		# not before somebody going up a wall is that far; with --fixed-fps this one keeps the others' pace until then
		if not pairs.ups.values().any(func(u): return float(u.t) >= float(_args.photo_up)):
			from = INF
			OS.delay_msec(maxi(0, int(get_process_delta_time() * 1000.0) - 4))
	get_tree().root.disable_3d = now < from
	if now < from:
		return
	var n := int(_args.get("_photo_n", 0)) + 1
	_args["_photo_n"] = n
	var each := int(_args.get("photo_every", "1"))
	get_tree().root.disable_3d = n % each != 0
	var what := String(_args.photo)
	if what != "me":
		var c := what.get_slice("/", what.get_slice_count("/") - 1).split(",")
		var a := Vector3(float(c[0]), float(c[1]), float(c[2]))
		var b := Vector3(float(c[3]), float(c[4]), float(c[5]))
		var on: Node3D = null
		if what.begins_with("car/"):
			on = rides.places().car
		elif what.begins_with("boat/"):
			on = rides.places().boat
		elif what.begins_with("pal/"):
			for id: int in remotes:
				if id == int(_args.get("pal", id)):
					on = remotes[id]
		var x := on.global_transform if on else Transform3D()
		if what.begins_with("wall/"):
			x = world.walls[(world as WorldValley).things.places.bell_wall].x
		elif what.begins_with("home:"):
			x = (world as WorldValley).things.home(what.get_slice("/", 0).substr(5))
		elif what.begins_with("bird/"):
			var bn := int(what.get_slice("/", 1))
			if bn < birds.list.size() and birds.list[bn]:
				_args["_bird"] = (birds.list[bn] as Bird).global_position
			x = Transform3D(Basis(Vector3.UP, 0.0001), _args.get("_bird", player.position))
		elif what.begins_with("snail/"):
			# the nearest one of the rarest kind that is out
			var best := -1.0
			for sn: Snail in field.snails.values():
				var v := sn.species * 1000.0 - sn.global_position.distance_to(player.position)
				if v > best:
					best = v
					x = Transform3D(Basis(Vector3.UP, sn.global_rotation.y), sn.global_position)
		if x != Transform3D():
			a = x * a
			b = x * b
		else:
			a = Vector3(a.x, world.floor_y(a.x, a.y) + a.z, a.y)
			b = Vector3(b.x, world.floor_y(b.x, b.y) + b.z, b.y)
		menu_cam.fov = float(c[6]) if c.size() > 6 else 50.0
		menu_cam.look_at_from_position(a, b, Vector3.UP)
		menu_cam.current = true
		_photo_from = a
		player.view.visible = false
	ui.visible = _args.has("photo_ui")
	# (only the last few in full: the ones before them are there to let time pass)
	get_tree().root.scaling_3d_scale = float(Game.settings.res_scale) * (1.0 if n > int(_args.get("photo_n", "8")) - int(_args.get("photo_sharp", "99")) else 0.3)
	if _args.has("photo_all") and n > int(_args.photo_all) and n % each == 1 % each and n > each:
		get_viewport().get_texture().get_image().save_png(String(_args.photo_to).replace(".png", "_%02d.png" % n))
	if n > int(_args.get("photo_n", "8")):
		var img := get_viewport().get_texture().get_image()
		img.save_png(String(_args.photo_to))
		print("[photo] %s t=%.1f of %.0f" % [_args.photo_to, now, length])
		Game.quit()

## Test: --count=x,z[,k];... stands at each place, looks round and up and down, and says what is drawn
## (seen, and once more into the shadows) and how long the scripts take.
var _count_sum := {}
func _count_step() -> void:
	if player == null or not player.camera.current:
		return
	const VIEWS := 10
	const EACH := 4
	const FIRST := 14
	var poses := String(_args.count).split(";", false)
	var f := _frames - int(_args.get("shot_at", "60"))
	if f < 0:
		return
	var i := f / (FIRST + VIEWS * EACH)
	var g := f % (FIRST + VIEWS * EACH)
	if i >= poses.size():
		Game.quit()
		return
	if g == 0:
		var p := poses[i].split(",")
		player.spawn_at(Vector3(float(p[0]), 0, float(p[1])), 0.0)
		if p.size() > 2 and mode == Mode.PLAY:
			t = float(p[2]) * length
		_count_sum = {}
	if g < FIRST:
		return
	var v := (g - FIRST) / EACH
	if (g - FIRST) % EACH == 0:
		player.yaw = TAU * v / 8.0 if v < 8 else 0.4
		player.pitch = -0.08 if v < 8 else (1.4 if v == 8 else -1.3)
	if (g - FIRST) % EACH < EACH - 1:
		return
	var vp := get_viewport().get_viewport_rid()
	var n := []
	for type in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		for what in [RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME]:
			n.append(RenderingServer.viewport_get_render_info(vp, type, what))
	n.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	var key: String = "round" if v < 8 else ("sky" if v == 8 else "ground")
	if not _count_sum.has(key):
		_count_sum[key] = []
	_count_sum[key].append(n)
	if v == VIEWS - 1:
		for k: String in _count_sum:
			var m := []
			for q in 7:
				var a := 0.0
				var top := 0.0
				for r: Array in _count_sum[k]:
					a += float(r[q])
					top = maxf(top, float(r[q]))
				m.append([a / _count_sum[k].size(), top])
			print("[count] %-12s %-6s seen: %5d things %8d triangles %5d draws (most %d) | shadows: %5d %8d %5d (most %d) | scripts %.1f ms" % [poses[i], k,
				m[0][0], m[1][0], m[2][0], m[1][1], m[3][0], m[4][0], m[5][0], m[4][1], m[6][0]])

func _tour_step() -> void:
	if player == null or not player.camera.current:
		return
	var poses := String(_args.tour).split(";")
	var every := int(_args.get("tour_every", "40"))
	var start := int(_args.get("shot_at", "60"))
	var f := _frames - start
	if f < 0:
		return
	if _args.has("nan_probe") and not _nan_probed:
		# positive control: a little box whose colour is 0/0, high on the right of the view
		_nan_probed = true
		var probe := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * (0.05 if String(_args.nan_probe) == "1" else float(_args.nan_probe))
		var pm := ShaderMaterial.new()
		var ps := Shader.new()
		ps.code = "shader_type spatial;\nuniform float z = 0.0;\nvoid fragment() { ALBEDO = vec3(z / z); }"
		pm.shader = ps
		bm.material = pm
		probe.mesh = bm
		player.camera.add_child(probe)
		probe.position = Vector3(0.18, 0.1, -0.6)
	var i := f / every
	if i >= poses.size():
		Game.quit()
		return
	if f % every == 0:
		var p := poses[i].split(",")
		player.spawn_at(Vector3(float(p[0]), 0, float(p[1])), float(p[2]))
		if p.size() > 3:
			player.pitch = float(p[3])
		if p.size() > 4 and mode == Mode.PLAY:
			# how far into the night (0 dusk .. 1 deep night)
			t = float(p[4]) * length
	if f % every == every - 1:
		var img := get_viewport().get_texture().get_image()
		var base := String(_args.get("shot", "user://tour.png")).get_basename()
		var path := "%s_%d.png" % [base, i]
		img.save_png(path)
		print("[tour] %d %s  bad %d  at %s" % [i, path, _nan_new(), poses[i]])

## Test render: six pickers on the meadow, one with each container (and the tools), seen from aside or behind.
func _gear_show(view: String) -> void:
	for r in lineup:
		(r as CharRig).visible = false
	var keep := Game.lv.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var base := Vector3(1.0, 0, 15.0)
	ui.visible = false
	var yaw := float(_args.get("gear_yaw", PI / 2 + 0.35 if view == "side" else -PI / 2 - 0.45))
	for i in 6:
		Game.lv.bucket = mini(i, Gear.CONTAINERS.size() - 1) if i < 5 else 2
		Game.lv.tool = [0, 1, 2, 3, 3, 3][i]
		var rp := RemotePlayer.new()
		add_child(rp)
		var look := CharRig.random_look(rng)
		rp.setup(100 + i, Game.t("up_cart") if i == 5 else Game.t("ct_" + String(Gear.CONTAINERS[i].id)), look)
		var p := base + Vector3(i * 1.35, 0, 0.0)
		p.y = world.ground_y(p.x, p.z)
		rp.apply_state([p, yaw, 0.0, String(_args.get("gear_anim", "idle")), false, false, 0.75, false])
		if i == 5:
			var c := Cart.new()
			add_child(c)
			c.setup(world)
			c.take(rp)
			c.set_load([[60, 2.4], [50, 2.0], [60, 2.4], [0, 0.0], [0, 0.0]])
			c.set_hung(0.5, 30)
	Game.lv = keep
	var mid := base + Vector3(3.4, 0, 0.0)
	mid.y = world.ground_y(mid.x, mid.z)
	_cam_override = [mid + Vector3(0.6, 1.6, 6.0), mid + Vector3(0.6, 0.5, 0.6)]
	if view.begins_with("close"):
		# --gear_show=closeN: one picker up close
		var i := int(view.substr(5))
		var p := base + Vector3(i * 1.35, 0, 0.0)
		p.y = world.ground_y(p.x, p.z)
		_cam_override = [p + Vector3(0.2, 1.0, 2.2), p + Vector3(0.0, 0.45, 0)]

## Test: a snail and the hedgehog up close under a headlamp (--zoo=snail|hog|curl|side|top).
func _zoo(view: String) -> void:
	for r in lineup:
		(r as CharRig).visible = false
	ui.visible = false
	world.set_time(float(_args.get("zoo_k", "0.6")))
	world.set_rain(0.3)
	night = {"info": {"seed": 3}}
	var base := Vector3(3.0, 0, 22.2) if _args.has("zoo_pad") else Vector3(1.0, 0, 14.0)
	base.y = world.ground_y(base.x, base.z)
	_make_hog(base)
	hog.rotation.y = float(_args.get("zoo_yaw", "0.5"))
	if view == "curl":
		hog.state = Hedgehog.S.CURL
		hog.curl = 1.0
	field.rng.seed = 5
	var spots := [Vector3(0.42, 0, 0.12), Vector3(0.55, 0, -0.08), Vector3(0.3, 0, 0.3)]
	var first: Snail = null
	for i in spots.size():
		var d: Dictionary = field.make_snail()
		d["mm"] = [38.0, 33.0, 24.0][i]
		d["sp"] = Snail.Species.ROMAN if i < 2 else Snail.Species.GROVE
		d["pos"] = base + spots[i]
		var sn := field.add(d)
		if first == null:
			first = sn
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.light_energy = float(_args.get("zoo_e", "1.6"))
	lamp.spot_angle = 70.0
	lamp.spot_range = 8.0
	lamp.shadow_enabled = true
	lamp.position = Vector3(0.04, 0.04, 0.02)
	menu_cam.add_child(lamp)
	_art_lamps.clear()
	_art_lamps.append(lamp)
	menu_cam.fov = 35.0
	var sp := first.global_position
	match view:
		"snail":
			_cam_override = [sp + Vector3(0.16, 0.1, 0.2), sp + Vector3(0, 0.025, 0)]
		"side":
			_cam_override = [sp + Vector3(-0.26, 0.05, 0.02), sp + Vector3(0, 0.03, 0)]
		"top":
			_cam_override = [sp + Vector3(0.05, 0.3, 0.12), sp + Vector3(0, 0.0, 0)]
		"orbit":
			# one still snail model turning in front of the camera, a new angle every frame
			for x in field.snails.values():
				(x as Snail).visible = false
			hog.visible = false
			_zoo_model = Snail.make_model(38.0, Snail.Species.ROMAN, 3.7, true)
			_zoo_model.position = sp
			add_child(_zoo_model)
			_cam_override = [sp + Vector3(0.0, 0.05, 0.17), sp + Vector3(0, 0.014, 0)]
		"rare":
			# the six rare snails side by side, to check their models
			for x in field.snails.values():
				(x as Snail).visible = false
			hog.visible = false
			var kinds := [Snail.Species.ALBINO, Snail.Species.LEFTY, Snail.Species.GOLDEN, Snail.Species.GLASS, Snail.Species.POND, Snail.Species.RAMSHORN]
			for i in kinds.size():
				var info: Array = Snail.RARE[kinds[i]]
				var m := Snail.make_model((float(info[3]) + float(info[4])) * 0.5, kinds[i], 3.7 + i, true)
				var at := sp + Vector3(float(i % 3 - 1) * 0.1, 0.0, float(i / 3) * 0.11 - 0.05)
				at.y = world.ground_y(at.x, at.z)
				m.position = at
				m.rotation.y = 0.9 + float(i) * 0.35
				add_child(m)
			_cam_override = [sp + Vector3(0.0, 0.24, 0.36), sp + Vector3(0, 0.0, 0.01)]
			if _args.has("zoo_cam"):
				var c := String(_args.zoo_cam).split(",")
				_cam_override = [sp + Vector3(float(c[0]), float(c[1]), float(c[2])), sp + Vector3(0, 0.02, 0.0)]
		"player":
			# what a picker sees standing a step away, looking down into the headlamp beam
			_cam_override = [sp + Vector3(0.25, 1.1, 0.75), sp + Vector3(0, 0.0, 0)]
			menu_cam.fov = 70.0
		_:
			var f := Vector3(-sin(hog.rotation.y), 0, -cos(hog.rotation.y))
			var r := f.cross(Vector3.UP)
			_cam_override = [base + f * 0.62 + r * 0.32 + Vector3(0, 0.24, 0), base + Vector3(0, 0.08, 0) + f * 0.04]

## A crude picker for the network test: grabs the nearest snail, keeps it, sells when full.
var _ap_t := 0.0
var _end_frames := 0
var _ap_moved := false
var _home_walk := false          # the main menu's Base button: walk about as soon as the base is up

## Test: play the first night's lesson the way a person would, with the keys: walk, lamp, look at
## the nearest snail, pick it, keep it, five times, then hand the bucket in at the van.
var _tp := {"ph": "walk", "t": 0.0, "id": 0, "rel": ""}
func _tut_play() -> void:
	var dt := get_process_delta_time()
	_tp.t += dt
	if _tp.rel != "":
		Input.action_release(String(_tp.rel))
		_tp.rel = ""
	var tap := func(a: String):
		Input.action_press(a)
		_tp.rel = a
	match String(_tp.ph):
		"walk":
			Input.action_press("move_forward")
			if _tp.t > 2.5:
				Input.action_release("move_forward")
				_tp.ph = "lamp"
				_tp.t = 0.0
		"lamp":
			if _tp.t > 0.8:
				tap.call("lamp")
				_tp.ph = "map"
				_tp.t = 0.0
		"map":
			if _tp.t > 1.4 and not player.paper.wanted and not _tp.has("read"):
				tap.call("map")
				_tp.read = true
			elif _tp.t > 3.2:
				tap.call("map")
				_tp.ph = "seek"
				_tp.t = 0.0
		"seek":
			if _tp.t < 0.8:
				return
			if player.bucket.size() >= 5:
				var v := world.scale_pos
				var at := world.stall(0.3, -1.2) if world.buyer_style == "van" else v + (player.global_position - v).normalized() * 1.8
				player.spawn_at(at, atan2(-(v.x - at.x), -(v.z - at.z)))
				_tp.ph = "sell"
				_tp.t = 0.0
				return
			var best: Snail = null
			for sn in field.snails.values():
				var c := sn as Snail
				if c.state == Snail.State.CRAWL and (best == null or c.position.distance_to(player.position) < best.position.distance_to(player.position)):
					best = c
			if best:
				var from := player.global_position
				var dir := Vector3(from.x - best.position.x, 0, from.z - best.position.z).normalized()
				var at := best.position + dir * (float(_args.get("tut_dist", "3.2")) if _args.get("tut_hold", "") == "aim" else 0.9)
				player.spawn_at(at, atan2(dir.x, dir.z))
				_tp.id = best.id
				_tp.ph = "aim"
				_tp.t = 0.0
		"aim":
			var sn: Snail = field.snails.get(int(_tp.id))
			if sn == null or sn.state != Snail.State.CRAWL:
				_tp.ph = "seek"
				_tp.t = 0.0
				return
			var d := sn.global_position - player.camera.global_position
			player.yaw = atan2(-d.x, -d.z)
			player.rotation.y = player.yaw
			player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
			if _args.get("tut_hold", "") == "aim":
				return
			if player.candidate != null and _tp.t > 0.5:
				tap.call("interact")
				_tp.ph = "hold"
				_tp.t = 0.0
			elif _tp.t > 3.0:
				_tp.ph = "seek"
				_tp.t = 0.0
		"hold":
			if _tp.t > 1.0:
				_tp.ph = "seek"
				_tp.t = 0.0
		"sell":
			if _tp.t > 0.8 and player.near_van:
				tap.call("interact")
				_tp.ph = "wait"
				_tp.t = 0.0
			elif _tp.t > 3.0:
				print("[tut_play] not at the van: ", player.global_position, " van ", world.scale_pos)
				_tp.ph = "wait"
		"wait":
			pass

## --ap_cart=N: takes the cart, picks until N buckets on it are full, pulls it to the van, sells and lets go
## of it. --ap_cart=put: leaves it to a friend, but puts its own bucket on it. True: nothing else this time.
func _ap_cart() -> bool:
	var how := String(_args.ap_cart)
	if how == "put":
		if player.bucket.size() >= 5 and cart.spare():
			player.spawn_at(cart.global_position + Vector3(1.0, 0, 0.6), 0.0)
			player.said.emit("cart_put", null)
			return true
		return false
	if player.pulling():
		if cart.full() >= int(how) and _args.has("ap_leave"):
			# --ap_leave=x,z: leaves the loaded cart there and goes 25 m away, so the deer can have a look at it
			var to := String(_args.ap_leave).split_floats(",")
			var there := Vector3(to[0], 0, to[1])
			if Vector2(player.position.x - there.x, player.position.z - there.z).length() > 2.0:
				player.spawn_at(there, 0.0)
				return true
			player.said.emit("cart_let", null)
			player.spawn_at(there + Vector3(0, 0, 25), 0.0)
			_args.erase("ap_cart")
			_args.erase("autoplay")
			return true
		if cart.full() >= int(how):
			if not _cart_at_van():
				player.spawn_at(world.stall(0.4, -1.1), world.stall_yaw + PI)
				print("[cart] at the van")
				return true
			if player.load_here > 0.0:
				print("[cart] on it %d buckets, %.2f kg; %s" % [cart.full(), cart.kg(), player.prompt])
				player.said.emit("sell", null)
				return true
		elif player.load_here <= 0.0 and _cart_at_van() and cart.kg() <= 0.0 and Game.money > 0 and _args.has("ap_let"):
			player.said.emit("cart_let", null)
			_args.erase("ap_cart")
		return false
	if cart_by == 0:
		player.spawn_at(cart.grip.global_position + Vector3(0.5, 0, 0.2), 0.0)
		player.said.emit("cart_take", null)
		print("[cart] taken at ", cart.global_position)
	return true

func _autoplay() -> void:
	_ap_t -= get_process_delta_time()
	if _ap_t > 0.0:
		return
	_ap_t = 0.6
	if _args.has("ap_at") and not _ap_moved:
		# test: pick out in the field (x,z) instead of beside the van, so the deer has someone to go for
		_ap_moved = true
		var ap := String(_args.ap_at).split(",")
		player.spawn_at(Vector3(float(ap[0]), 0, float(ap[1])), 0.0)
	if _args.has("ap_spare") and player.lost_at != Vector3.INF:
		# test: another bucket from the buyer first, some snails into it, then over to the old one
		if player.bucket_lost:
			player.spawn_at(world.stall(0.4, -1.1), world.stall_yaw + PI)
			player.near_van = true
			print("[spare] at the van: ", player.prompt)
			var e := InputEventAction.new()
			e.action = "interact"
			e.pressed = true
			Input.parse_input_event(e)
			get_tree().create_timer(0.2).timeout.connect(func(): Input.action_release("interact"))
			return
		elif player.bucket.size() >= 2:
			print("[spare] %d in the spare one, over to the old one with %d" % [player.bucket.size(), (_stray.get(Net.me(), []) as Array).size()])
			player.spawn_at(player.lost_at + Vector3(0.6, 0, 0), 0.0)
			return
	if player.bucket_lost:
		# test: walk (well, hop) over to the dropped bucket once the deer has let go of it
		if player.lost_at != Vector3.INF:
			player.spawn_at(player.lost_at + Vector3(0.6, 0, 0), 0.0)
		return
	if cart and _args.has("ap_cart") and _ap_cart():
		return
	if player.bucket.size() >= (40 if _args.has("ap_hold") else 5) and not (cart and _args.has("ap_cart")):
		player.said.emit("sell", null)
		return
	var best: Snail = null
	for s in field.snails.values():
		var sn := s as Snail
		if sn.state == Snail.State.CRAWL and (best == null or sn.position.distance_to(player.position) < best.position.distance_to(player.position)):
			best = sn
	if best:
		player.said.emit("rake" if Gear.sweeps() else "pick", best.id)
