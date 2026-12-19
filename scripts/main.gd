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
# today's job and the counters it can depend on
var goal := {}
var goal_done := false
var goal_failed := false
var today_orn := 0
var fast_n := 0
var best_run := 0
var _warned_time := false
var _last_free := -1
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
	player.spawn_at(World.CHIPPER_POS + Vector3(7, 0, 0), -PI / 2)
	menu_cam = Camera3D.new()
	menu_cam.fov = 60
	world.add_child(menu_cam)
	ui = UI.new()
	ui.main_ref = self
	add_child(ui)
	ui.cam = player.cam
	player.popup.connect(ui.popup)
	player.toast.connect(func(t): ui.notify("cat", Game.t("n_cat_t"), t))
	player.found.connect(_on_found)
	player.delivered.connect(_on_delivered)
	Game.earned.connect(_on_earned)
	Game.level_up.connect(_on_level_up)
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
	today_orn = 0
	fast_n = 0
	best_run = 0
	goal_done = false
	goal_failed = false
	_warned_time = false
	_last_free = -1
	money_at_start = Game.money
	goal = Game.goal_for_day(Game.day, world.free_trees().size())
	ui.set_goal(goal)
	Game.play_music("play")
	Game.music_hurry(false)
	Game.music_duck(false)
	player.spawn_at(World.CHIPPER_POS + Vector3(7, 0, 0), -PI / 2)
	player.cam.current = true
	player.enabled = true
	if kid:
		kid.enabled = true
	mode = Mode.PLAY
	ui.show_screen("play")
	ui.show_intro(Game.day_name(Game.day), "%s  ·  16:00\n%s: %s" % [Game.t("place"), Game.t("goal_word"), Game.goal_text(goal)])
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
	Game.play_music("shop")
	Game.music_hurry(false)
	var goal_line: String = Game.t("goal_shop_ok") % Game.fmt_money(goal.reward) if goal_done else Game.t("goal_shop_no")
	ui.open_shop(finished, today_n, Game.money - money_at_start, goal_line)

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
	Game.play_music("menu")
	Game.music_hurry(false)
	Game.music_duck(false)

func _pause() -> void:
	mode = Mode.PAUSE
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.show_screen("pause")
	Game.music_duck(true)

func _resume() -> void:
	mode = Mode.PLAY
	get_tree().paused = false
	ui.show_screen("play")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.music_duck(false)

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
	var v := Game.earn(value, "chip")
	Game.add_xp(Game.XP_PER_TREE)
	Game.total += 1
	today_n += 1
	if mode == Mode.PLAY and time_left > Game.day_length() * 0.5:
		fast_n += 1
	ui.popup(at, "+%d" % v, Color(1.0, 0.82, 0.4))

func _on_earned(v: int, kind: String) -> void:
	if kind == "orn" and mode == Mode.PLAY:
		today_orn += v

func _on_found(kind: String, value: int) -> void:
	match kind:
		"gift":
			ui.notify("gift", Game.t("n_gift_t"), "+" + Game.fmt_money(value))
		"full":
			if Game.CAP[Game.lv.cap] >= 3:
				ui.notify("warn", Game.t("n_full_t"), Game.t("n_full"))

func _on_delivered(n: int) -> void:
	best_run = maxi(best_run, n)
	if n >= 3:
		ui.notify("ok", Game.t("n_run_t"), Game.t("n_run") % n)

func _on_level_up(l: int) -> void:
	Game.play("levelup", -3.0)
	ui.banner("star", Game.t("level_up"), Game.t("level_up_sub") % [l, Game.rank_name(l), int(round((Game.bonus_mult() - 1.0) * 100.0))])

func _goal_progress() -> float:
	match goal.get("kind", ""):
		"chip": return today_n
		"orn": return today_orn
		"fast": return fast_n
		"run": return best_run
	return 0.0

func _check_goal() -> void:
	if goal.is_empty():
		return
	var p := _goal_progress()
	if not goal_done and not goal_failed:
		if p >= float(goal.target):
			goal_done = true
			Game.add_money(goal.reward)
			Game.add_xp(Game.XP_PER_GOAL)
			Game.play("goal", -3.0)
			ui.banner("trophy", Game.t("goal_banner"), "%s  ·  +%s" % [Game.goal_text(goal), Game.fmt_money(goal.reward)])
		elif goal.kind == "fast" and time_left <= Game.day_length() * 0.5:
			goal_failed = true
	ui.update_goal(p, goal_done, goal_failed)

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
				if time_left < 30.0 and not _warned_time and Game.day_length() > 45.0:
					_warned_time = true
					ui.notify("warn", Game.t("n_time_t"), Game.t("n_time"))
					Game.music_hurry(true)
				_check_goal()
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
	if free == 0 and _last_free > 0 and n + today_n > 0:
		ui.notify("ok", Game.t("n_clear_t"), Game.t("n_clear"))
	_last_free = free
	ui.update_hud(time_left, Game.day_length(), n, cap, hint, prompt, player.strip_progress if player.stripping else 0.0, free)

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
	if _args.has("demo_ui") and mode == Mode.PLAY:
		var at := int(_args.get("frames", "120"))
		if _frames == at - 9:
			ui.notify("gift", Game.t("n_gift_t"), "+500 Ft")
		if _frames == at - 7:
			ui.notify("warn", Game.t("n_full_t"), Game.t("n_full"))
		if _frames == at - 5:
			ui.notify("ok", Game.t("n_run_t"), Game.t("n_run") % 5)
		if _frames == at - 6:
			Game.add_xp(Game.xp_need(Game.level()) - Game.level_info()[1])
	if _args.has("xp") and _frames == 2:
		Game.xp = int(_args.xp)
		Game.xp_changed.emit()
	if _args.has("quit_at") and _frames == int(_args.quit_at):
		print("STATE day=", Game.day, " money=", Game.money, " total=", Game.total, " xp=", Game.xp, " level=", Game.level(), " goal=", goal, " done=", goal_done, " chain=", player.chain.size(), " free=", world.free_trees().size(), " mode=", mode)
		get_tree().quit()
	if _args.has("shot"):
		var at := int(_args.get("frames", "120"))
		if _frames == at:
			var img := get_viewport().get_texture().get_image()
			img.save_png(_args.shot)
			print("SHOT saved ", _args.shot, " mode=", mode, " money=", Game.money, " chain=", player.chain.size())
			get_tree().quit()
