extends Node3D
## Game flow: menu, days, end-of-day shop, pause. Also test hooks for automated runs.

enum Mode { MENU, PLAY, SHOP, PAUSE }

var mode := Mode.MENU
var world: World
var chipper: Chipper
var player: Player
var kid: Kid
var ui: UI
var menu_cam: Camera3D
var wind: AudioStreamPlayer
var time_left := 0.0
var today_n := 0
var money_at_start := 0
var _menu_t := 0.0
var _args := {}
var _frames := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if _args.has("lang"):
		Game.settings.lang = _args.lang
	if _args.has("money"):
		Game.money = int(_args.money)
	if _args.has("kid"):
		Game.lv.kid = 1
		Game.lv.cap = 2
	world = World.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	world.build()
	chipper = Chipper.new()
	chipper.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.add_child(chipper)
	chipper.position = World.CHIPPER_POS
	chipper.build()
	chipper.chipped.connect(_on_chipped)
	player = Player.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.world = world
	player.chipper = chipper
	world.add_child(player)
	player.build()
	player.spawn_at(World.CHIPPER_POS + Vector3(6, 0, 1.5), -PI / 2)
	menu_cam = Camera3D.new()
	menu_cam.fov = 60
	world.add_child(menu_cam)
	ui = UI.new()
	add_child(ui)
	ui.cam = player.cam
	player.popup.connect(ui.popup)
	player.toast.connect(func(t): ui.toast(t))
	ui.new_game.connect(_on_new_game)
	ui.continue_game.connect(_start_day)
	ui.next_day.connect(_start_day)
	ui.resume.connect(_resume)
	ui.main_menu.connect(_to_menu)
	ui.quit_game.connect(func(): get_tree().quit())
	wind = AudioStreamPlayer.new()
	wind.stream = Game.sound("wind_loop")
	wind.volume_db = -12.0
	add_child(wind)
	wind.play()
	_ensure_kid()
	world.spawn_day(Game.day)
	_to_menu()
	if _args.has("auto"):
		_start_day.call_deferred()

func _ensure_kid() -> void:
	if Game.lv.kid > 0 and kid == null:
		kid = Kid.new()
		kid.process_mode = Node.PROCESS_MODE_PAUSABLE
		kid.world = world
		kid.chipper = chipper
		world.add_child(kid)
		kid.build()
		kid.global_position = chipper.mouth() + Vector3(3, 0, 3)
		kid.popup.connect(ui.popup)
	elif Game.lv.kid == 0 and kid:
		kid.release()
		kid.queue_free()
		kid = null

func _on_new_game() -> void:
	Game.reset_game()
	_ensure_kid()
	for t in world.trees_root.get_children():
		t.queue_free()
	await get_tree().process_frame
	world.spawn_day(1)
	_start_day()

func _start_day() -> void:
	get_tree().paused = false
	_ensure_kid()
	if mode == Mode.SHOP or mode == Mode.MENU:
		world.spawn_day(Game.day)
	time_left = Game.day_length()
	today_n = 0
	money_at_start = Game.money
	player.spawn_at(World.CHIPPER_POS + Vector3(6, 0, 1.5), -PI / 2)
	player.cam.current = true
	player.enabled = true
	if kid:
		kid.enabled = true
	mode = Mode.PLAY
	ui.show_screen("play")
	ui.show_intro(Game.day_name(Game.day), Game.t("day_intro"))
	Game.play("chime", -10.0)
	if not _args.has("auto"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _end_day() -> void:
	player.enabled = false
	player.end_day()
	if kid:
		kid.enabled = false
		kid.release()
	var finished := Game.day
	Game.day += 1
	Game.save_game()
	mode = Mode.SHOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.play("chime", -6.0)
	ui.open_shop(finished, today_n, Game.money - money_at_start)

func _to_menu() -> void:
	get_tree().paused = false
	if mode == Mode.PLAY or mode == Mode.PAUSE:
		player.end_day()
		if kid:
			kid.release()
		Game.save_game()
	player.enabled = false
	if kid:
		kid.enabled = false
	mode = Mode.MENU
	menu_cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.show_screen("menu")

func _pause() -> void:
	mode = Mode.PAUSE
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.show_screen("pause")

func _resume() -> void:
	mode = Mode.PLAY
	get_tree().paused = false
	ui.show_screen("play")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause"):
		match mode:
			Mode.PLAY:
				_pause()
			Mode.PAUSE:
				if ui.screen == "settings":
					ui.show_screen("pause")
				else:
					_resume()
	elif mode == Mode.PLAY and e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _args.has("auto"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == Mode.PLAY and not _args.has("auto"):
		_pause()

func _on_chipped(value: int, at: Vector3) -> void:
	Game.add_money(value)
	Game.total += 1
	today_n += 1
	ui.popup(at, "+%d" % value, Color(1.0, 0.82, 0.4))

func _process(dt: float) -> void:
	_frames += 1
	match mode:
		Mode.MENU:
			_menu_t += dt
			var a := _menu_t * 0.04 + 0.6
			var c := Vector3(-4, 0, -2)
			menu_cam.global_position = c + Vector3(cos(a) * 26.0, 7.5, sin(a) * 26.0)
			menu_cam.look_at(c + Vector3(-6, 5.0, -8), Vector3.UP)
		Mode.PLAY:
			time_left -= dt
			if time_left <= 0.0:
				_end_day()
			else:
				_update_hud()
	_test_hooks()

func _update_hud() -> void:
	var cap: int = Game.CAP[Game.lv.cap]
	var n := player.chain.size()
	var free := world.free_trees().size()
	var hint := ""
	if n >= cap:
		hint = Game.t("hint_full")
	elif n > 0 and player.near_chipper():
		hint = Game.t("hint_feed")
	elif free == 0:
		hint = Game.t("hint_none_carry") if n > 0 else Game.t("hint_none")
	elif n == 0:
		hint = Game.t("hint_go")
	else:
		hint = Game.t("hint_some") % [n, cap]
	var prompt := ""
	if player.looking and player.stripping == null:
		prompt = Game.t("prompt_pick") if player.can_pick() else Game.t("prompt_full")
	elif n > 0 and player.stripping == null:
		prompt = ""
	ui.update_hud(time_left, Game.day_length(), n, cap, hint, prompt, player.strip_progress if player.stripping else 0.0)

# --- automated test hooks (only active with command-line user args) -------------------

func _test_hooks() -> void:
	if _args.is_empty():
		return
	if _args.has("pose") and mode == Mode.PLAY and _frames == 5:
		var p: PackedStringArray = _args.pose.split(",")
		player.spawn_at(Vector3(float(p[0]), 0, float(p[1])), float(p[2]))
		player._pitch = float(p[3])
		player.head.rotation.x = player._pitch
	if _args.has("grab") and mode == Mode.PLAY and _frames > 30 and _frames % 20 == 0 and player.can_pick():
		var tr = world.free_trees()
		if tr.size() > 0:
			var t: TreeActor = tr[0]
			var front := t.global_transform * Vector3(t.length * 0.5, 0, 0)
			player.spawn_at(front + Vector3(0, 0, 2.2), 0.0)
			t.state = TreeActor.State.CHAIN
			t.set_collidable(false)
			player.chain.append(t)
	if _args.has("look_tree") and mode == Mode.PLAY and _frames == 6:
		var tr2 = world.free_trees()
		tr2.sort_custom(func(a, b): return a.global_position.distance_to(Vector3(-20, 0, -24)) < b.global_position.distance_to(Vector3(-20, 0, -24)))
		var t2: TreeActor = tr2[int(_args.look_tree) % tr2.size()]
		var mid := t2.global_transform * Vector3(t2.length * 0.5, 0, 0)
		var side := t2.global_transform.basis.z.normalized()
		var eye := mid + side * 2.6
		player.spawn_at(eye, atan2(side.x, side.z))
		player._pitch = -0.5
		player.head.rotation.x = player._pitch
	if _args.has("tochip") and mode == Mode.PLAY and _frames == int(_args.tochip):
		var mth := chipper.mouth()
		player.spawn_at(Vector3(mth.x + 3.2, 0, mth.z + 3.0), atan2(3.2, 3.0) + 0.0)
		player._pitch = -0.15
		player.head.rotation.x = player._pitch
	if _args.has("walk") and mode == Mode.PLAY:
		Input.action_press("move_forward")
	if _args.has("timeleft") and mode == Mode.PLAY and _frames == 10:
		time_left = float(_args.timeleft)
	if _args.has("press") and mode == Mode.PLAY:
		Input.action_press("interact")
		if _frames % 90 == 0:
			var trs = world.free_trees()
			if trs.size() > 0 and player.can_pick():
				var t3: TreeActor = trs[randi() % trs.size()]
				t3.has_cat = true
				var mid3 := t3.global_transform * Vector3(t3.length * 0.5, 0, 0)
				var side3 := t3.global_transform.basis.z.normalized()
				player.spawn_at(mid3 + side3 * 2.0, atan2(side3.x, side3.z))
				player._pitch = -0.6
				player.head.rotation.x = player._pitch
			elif not player.can_pick():
				var mth2 := chipper.mouth()
				player.spawn_at(Vector3(mth2.x + 3.0, 0, mth2.z + 2.0), 0.0)
	if _args.has("press") and mode == Mode.SHOP and _frames % 30 == 0:
		for u in Game.UPGRADES:
			if Game.buy(u.id):
				print("bought ", u.id, " day ", Game.day)
		_start_day()
	if _args.has("quit_at") and _frames == int(_args.quit_at):
		print("STATE day=", Game.day, " money=", Game.money, " total=", Game.total, " chain=", player.chain.size(), " free=", world.free_trees().size(), " mode=", mode)
		get_tree().quit()
	if _args.has("shot"):
		var at := int(_args.get("frames", "120"))
		if _frames == at:
			var img := get_viewport().get_texture().get_image()
			img.save_png(_args.shot)
			print("SHOT saved ", _args.shot, " mode=", mode, " money=", Game.money, " chain=", player.chain.size())
			get_tree().quit()
