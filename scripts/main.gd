extends Node3D
## Runs the game: the menu scene, the team lobby, each night on the field and the buyer's ticket.
## The host (or the solo player) keeps the score and decides what happens to every snail;
## the others follow its messages.

enum Mode { MENU, LOBBY, PLAY, END }

const LINEUP_POS := [Vector3(3.3, 0, 16.6), Vector3(4.5, 0, 16.0), Vector3(5.75, 0, 16.3), Vector3(6.9, 0, 16.9)]

var mode := Mode.MENU
var world: World
var field: SnailField
var buyer: Buyer
var player: Player
var ui: UI
var menu_cam: Camera3D
var lineup: Array = []
var remotes := {}
var night := {}
var t := 0.0
var length := 300.0
var running := false
var rain := 0.3
var stats := {}
var buckets := {}               # host only: peer -> [[mm, species], ...]
var last_end := {}
var _send_t := 0.0
var _fix_t := 0.0
var _clock_t := 0.0
var _team_t := 0.0
var _flash_cd := 0.0
var _owl_t := 25.0
var _amb := {}
var _hints_seen := {}
var _hint := ""
var _hint_t := 0.0
var _warned := false
var _score_k := 1.0
var _warned_hint := false
var _dark := false
var _goal_shown := false
var _cam_t := 0.0
var _wave_t := 3.0
var _custom_cam := false
var _args := {}
var _frames := 0
var _real_t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	for k in ["auto", "host", "join", "shot", "screen", "autoplay"]:
		if _args.has(k):
			Game.no_save = true
			Game.reset_game()
	if _args.has("lang"):
		Game.settings.lang = String(_args.lang)
	world = World.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	world.build(2026)
	field = SnailField.new()
	field.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(field)
	field.setup(world)
	buyer = Buyer.new()
	buyer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(buyer)
	buyer.build(world)
	player = Player.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(player)
	player.setup(world, field)
	player.enabled = false
	player.said.connect(_on_player)
	menu_cam = Camera3D.new()
	menu_cam.fov = 50.0
	menu_cam.far = 900.0
	menu_cam.attributes = world.cam_attr
	add_child(menu_cam)
	for i in 4:
		var r := CharRig.new()
		add_child(r)
		r.build()
		lineup.append(r)
	ui = UI.new()
	ui.main_ref = self
	add_child(ui)
	ui.solo.connect(func(): Net.start_solo())
	ui.host_team.connect(func(): Net.host())
	ui.join_team.connect(func(ip): Net.join_ip(ip))
	ui.start_night.connect(func():
		if Net.is_host():
			_host_start_night())
	ui.invite.connect(func(): Net.invite_friends())
	ui.leave.connect(_leave)
	ui.resume.connect(_resume)
	ui.quit_game.connect(func(): get_tree().quit())
	ui.next_night.connect(func():
		if Net.is_host():
			_host_start_night())
	ui.buy.connect(func(id): Net.to_host("buy", id))
	ui.look_changed.connect(_on_look_changed)
	ui.screen_changed.connect(_on_screen)
	Net.message.connect(_on_msg)
	Net.session_started.connect(_on_session)
	Net.session_ended.connect(func(reason):
		_go_menu()
		ui.notify("danger", reason))
	Net.join_failed.connect(func(reason):
		if ui.screen == "join":
			ui.join_error(reason)
		else:
			_go_menu()
			ui.notify("danger", reason))
	Net.roster_changed.connect(_on_roster)
	Game.level_up.connect(func(l):
		ui.banner("star", Game.t("level_up"), Game.t("level_up_sub") % [l, Game.rank_name(l), int(round((Game.bonus_mult() - 1.0) * 100.0))])
		Game.play("levelup", -2.0))
	_setup_ambience()
	_go_menu()
	var lobby_id := Net.pending_steam_join()
	if lobby_id != 0:
		Net.join_steam.call_deferred(lobby_id)
	if _args.has("auto"):
		Net.start_solo.call_deferred()
	elif _args.has("host"):
		Net.host.call_deferred()
	elif _args.has("join"):
		Net.join_ip.call_deferred(String(_args.join))
	if _args.has("screen"):
		_test_screen.call_deferred(String(_args.screen))

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		var s := String(a).trim_prefix("--")
		var kv := s.split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"

# --- menu, lobby and the character editor -----------------------------------------------------

func _go_menu() -> void:
	if Net.mode != Net.Mode.NONE:
		var was_client := Net.mode == Net.Mode.CLIENT
		Net.leave()
		if was_client:
			Game.load_game()
	get_tree().paused = false
	mode = Mode.MENU
	running = false
	player.enabled = false
	player.end_inspect()
	player.position = Vector3(0, -50, 0)
	_clear_remotes()
	buyer.radio.stop()
	_score_k = 1.0
	Game.score_fade(1.0)
	RenderingServer.global_shader_parameter_set("lamp_pos", Vector4(0, -100, 0, 0))
	field.clear()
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
	for i in 4:
		var r: CharRig = lineup[i]
		r.visible = true
		if i == 0:
			r.set_look(Game.settings.look)
			r.set_name_tag(Net.my_name())
		else:
			var look := CharRig.random_look(rng)
			r.set_look(look)
			r.set_name_tag(CharRig.fitting_name(look, rng))
	_place_lineup()

func _team_lineup() -> void:
	var ids: Array = Net.players.keys()
	ids.sort()
	for i in 4:
		var r: CharRig = lineup[i]
		r.visible = i < ids.size()
		if i < ids.size():
			var id: int = ids[i]
			r.set_look(Net.players[id].look)
			r.set_name_tag(Net.player_name(id))
	_place_lineup()

func _place_lineup() -> void:
	for i in 4:
		var r: CharRig = lineup[i]
		var p: Vector3 = LINEUP_POS[i]
		r.position = Vector3(p.x, world.ground_y(p.x, p.z), p.z)
		r.rotation.y = PI + [0.25, 0.08, -0.1, -0.28][i]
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
		r.set_name_tag(Net.my_name())
	player.refresh_look()
	if Net.is_online():
		Net.update_look()

func _on_screen(s: String) -> void:
	_custom_cam = s == "custom"

func _go_lobby() -> void:
	mode = Mode.LOBBY
	running = false
	player.enabled = false
	player.position = Vector3(0, -50, 0)
	menu_cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_team_lineup()
	ui.show_screen("lobby")
	Game.play_music("menu")

func _on_session(_is_host: bool) -> void:
	if Net.mode == Net.Mode.SOLO:
		_host_start_night()
	else:
		_go_lobby()

func _on_roster() -> void:
	if mode == Mode.LOBBY:
		_team_lineup()
		ui.refresh_lobby()
	if mode == Mode.PLAY or mode == Mode.END:
		_sync_remotes()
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
		if mode == Mode.PLAY and ui.screen == "play":
			player.enabled = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			if Net.mode == Net.Mode.SOLO:
				get_tree().paused = true
			ui.show_screen("pause")
		elif ui.screen == "pause":
			_resume()
		elif ui.screen == "settings" or ui.screen == "custom" or ui.screen == "join":
			ui.show_screen("pause" if mode == Mode.PLAY else ("lobby" if mode == Mode.LOBBY else "menu"))
	elif e is InputEventMouseButton and e.pressed and mode == Mode.PLAY and ui.screen == "play":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# --- nights ----------------------------------------------------------------------------------

func _fresh_stats() -> Dictionary:
	return {"legal_kg": 0.0, "pay": 0, "small": 0, "wrong": 0, "fines": 0, "late_cut": 0, "squashed": 0, "picked": 0, "giants": 0}

func _host_start_night() -> void:
	if Game.season_over():
		Game.season += 1
		Game.night = 1
		Game.season_kg = 0.0
	var info := Game.night_info()
	if _args.has("rain"):
		info.rain = float(_args.rain)
	var goal := Game.goal_for_night(Game.night, Net.players.size())
	buckets.clear()
	for id in Net.players:
		buckets[id] = []
	var d := {"info": info, "goal": goal, "len": Game.round_length(), "progress": Game.progress_state(), "t": 0.0}
	if _args.has("k"):
		d.t = float(_args.k) * float(d.len)
	field.rng.seed = int(info.seed)
	Net.to_all("night", d)
	field.set_conditions(float(info.rain), Net.players.size(), 0.0)
	field.near = [World.SPAWN]
	var add := field.host_spawn(0.0, true)
	Net.to_all("snail_add", add)

func _begin_night(d: Dictionary) -> void:
	night = d
	if not Net.is_host():
		Game.apply_progress(d.progress)
	length = float(d.len)
	t = float(d.get("t", 0.0))
	running = true
	stats = d.get("stats", _fresh_stats())
	field.clear()
	field.time = t
	world.clear_marks()
	world.set_season_night(Game.night)
	get_tree().paused = false
	mode = Mode.PLAY
	for r in lineup:
		(r as CharRig).visible = false
	var ids: Array = Net.players.keys()
	ids.sort()
	var idx := maxi(0, ids.find(Net.me()))
	var start := World.SPAWN + Vector3(-1.2 + idx * 1.0, 0, 0.3 * (idx % 2))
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
	ui.show_intro(Game.date_text(), Game.t("season_n") % Game.season + "  ·  " + Game.t("night_of") % [Game.night, Game.nights_in_season()] + "  ·  " + Game.t("place"))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.play_music("night")
	buyer.start_radio()
	_warned = false
	_warned_hint = false
	_dark = false
	_goal_shown = false
	_hint = ""
	rain = _rain_at(t / length)
	world.set_time(t / length)
	world.set_rain(rain)
	if Game.night <= 2 or not _hints_seen.has("hint_start"):
		_show_hint("hint_start", 9.0)

## Weather is worked out the same way on every machine from the night's settings.
func _rain_at(k: float) -> float:
	var info: Dictionary = night.get("info", {})
	var base := float(info.get("rain", 0.4))
	var r := base * (0.85 + 0.15 * sin(k * 9.0 + base * 5.0))
	if bool(info.get("shower", false)):
		var at := float(info.get("shower_at", 0.5))
		if k > at and k < at + 0.2:
			r += 0.6 * sin((k - at) / 0.2 * PI)
	return clampf(r, 0.0, 1.0)

func _process(dt: float) -> void:
	_frames += 1
	_real_t += dt
	_test_hooks()
	if get_tree().paused:
		return
	_ambience(dt)
	if mode == Mode.MENU or mode == Mode.LOBBY:
		_menu_camera(dt)
		return
	if mode != Mode.PLAY:
		return
	if running:
		t = minf(t + dt, length)
	var k := clampf(t / length, 0.0, 1.0)
	world.set_time(k)
	var r := _rain_at(k)
	if absf(r - rain) > 0.004:
		rain = r
		world.set_rain(rain)
	world.follow(player.camera.global_position)
	var pos: Array = [player.global_position]
	for rp in remotes.values():
		pos.append((rp as Node3D).global_position)
	world.set_players(pos)
	buyer.set_night(world.night_factor())
	var lp := player.lamp.global_position
	RenderingServer.global_shader_parameter_set("lamp_pos", Vector4(lp.x, lp.y, lp.z, 1.0 if player.lamp_on and player.lamp.visible else 0.0))
	RenderingServer.global_shader_parameter_set("lamp_dir", -player.lamp.global_basis.z.normalized())
	# the score steps back when you walk up to the van and its radio
	var dv := player.global_position.distance_to(World.SCALE_POS)
	_score_k = move_toward(_score_k, clampf((dv - 5.0) / 9.0, 0.2, 1.0), dt * 0.7)
	Game.score_fade(_score_k)
	field.time = t
	if Net.is_host() and running:
		field.set_conditions(rain, Net.players.size(), k)
		field.near = pos
		var fwd: Array = [Vector3(-sin(player.yaw), 0, -cos(player.yaw))]
		for rp in remotes.values():
			var ry: float = (rp as Node3D).rotation.y
			fwd.append(Vector3(-sin(ry), 0, -cos(ry)))
		field.near_fwd = fwd
		var add := field.host_spawn(dt)
		if add.size() > 0:
			Net.to_all("snail_add", add)
		_fix_t += dt
		if _fix_t > 2.0:
			_fix_t = 0.0
			Net.stream("snail_fix", field.corrections())
		_clock_t += dt
		if _clock_t > 4.0:
			_clock_t = 0.0
			Net.stream("clock", t)
		_flash_cd -= dt
		if rain > 0.7 and _flash_cd <= 0.0 and randf() < dt * 0.08:
			_flash_cd = 14.0
			Net.to_all("flash", randf_range(1.2, 3.8))
		if t >= length:
			_host_end_night()
	_send_t += dt
	if _send_t > 1.0 / 15.0:
		_send_t = 0.0
		Net.stream("pl", player.net_state())
	_team_t -= dt
	if _team_t <= 0.0:
		_team_t = 0.5
		_update_team()
		ui.set_weather(rain, field.snails.size())
	_hints(dt)
	var gp := _goal_progress()
	ui.update_goal(gp[0], gp[1], gp[2])
	if gp[1] and not _goal_shown:
		_goal_shown = true
		ui.banner("trophy", Game.t("goal_banner"), Game.goal_text(night.goal))
		Game.play("goal", -2.0)
	ui.cam = player.camera
	ui.update_hud(k, length - t, player, _hint)

func _menu_camera(dt: float) -> void:
	_cam_t += dt
	var gy := world.ground_y(4.5, 18.0)
	var from := Vector3(3.2 + sin(_cam_t * 0.07) * 0.25, gy + 1.15, 20.6)
	var at := Vector3(3.65, gy + 0.85, 16.2)   # aimed a little left so the lineup clears the menu text
	if _custom_cam:
		var r: CharRig = lineup[0]
		if mode == Mode.LOBBY:
			var ids: Array = Net.players.keys()
			ids.sort()
			r = lineup[maxi(0, ids.find(Net.me()))]
		var rp := r.global_position
		from = rp + Vector3(0.95, 1.0, 2.1)
		at = rp + Vector3(0.55, 0.78, 0)
	menu_cam.global_position = menu_cam.global_position.lerp(from, minf(1.0, dt * 3.0)) if _cam_t > 0.1 else from
	menu_cam.look_at(at, Vector3.UP)
	world.follow(menu_cam.global_position)
	_wave_t -= dt
	if _wave_t <= 0.0:
		_wave_t = randf_range(5.0, 9.0)
		var r2: CharRig = lineup[randi() % 4]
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
			fill = (remotes[id] as RemotePlayer)._fill.position.y / 0.24
		rows.append([Net.player_name(id), clampf(fill, 0.0, 1.0)])
	ui.set_team(rows)

func _goal_progress() -> Array:
	var g: Dictionary = night.get("goal", {})
	if g.is_empty() or stats.is_empty():
		return [0.0, false, false]
	var tgt := float(g.target)
	match String(g.kind):
		"kg":
			var p := float(stats.legal_kg)
			return [p, p >= tgt, false]
		"clean":
			var p := float(stats.legal_kg)
			var failed: bool = int(stats.small) > 0 or int(stats.wrong) > 0
			return [p, not failed and p >= tgt, failed]
		"careful":
			var p := float(stats.picked)
			var failed: bool = int(stats.squashed) > 0
			return [p, not failed and p >= tgt, failed]
		"big":
			var p := float(stats.giants)
			return [p, p >= tgt, false]
	return [0.0, false, false]

## The buyer's maths for one bucket.
func _sale(b: Array, price: int) -> Dictionary:
	var legal := 0.0
	var small := 0
	var wrong := 0
	for e in b:
		var mm := float(e[0])
		var sp := int(e[1])
		if sp == Snail.Species.GROVE:
			wrong += 1
		elif mm < Game.LEGAL_MM:
			small += 1
		else:
			legal += Snail.weight_g(mm, sp) / 1000.0
	var pay := int(round(legal * price * Game.bonus_mult()))
	return {"legal_kg": legal, "small": small, "wrong": wrong, "pay": pay, "fines": small * Game.FINE_SMALL + wrong * Game.FINE_WRONG}

func _host_end_night() -> void:
	running = false
	var price := int(night.info.price)
	for id in buckets:
		var b: Array = buckets[id]
		if b.is_empty():
			continue
		var s := _sale(b, price)
		var cut := int(round(s.pay * 0.3))
		stats.legal_kg += s.legal_kg
		stats.pay += s.pay
		stats.late_cut += cut
		stats.small += s.small
		stats.wrong += s.wrong
		stats.fines += s.fines
		Game.add_money(int(s.pay) - cut - int(s.fines))
		buckets[id] = []
	var gp := _goal_progress()
	var goal_done: bool = gp[1]
	var clean := 0
	if int(stats.small) == 0 and int(stats.wrong) == 0 and float(stats.legal_kg) > 0.0:
		clean = int(round(int(stats.pay) * Game.CLEAN_BONUS))
	var goal_pay: int = int(night.goal.reward) if goal_done else 0
	Game.add_money(clean + goal_pay)
	var total := int(stats.pay) - int(stats.late_cut) - int(stats.fines) + clean + goal_pay
	Game.total_kg += float(stats.legal_kg)
	Game.season_kg += float(stats.legal_kg)
	Game.best_kg = maxf(Game.best_kg, float(stats.legal_kg))
	Game.add_xp(int(float(stats.legal_kg) * Game.XP_PER_KG) + (Game.XP_PER_GOAL if goal_done else 0))
	var date := Game.date_text()
	Game.night += 1
	var season_end := Game.season_over()
	var d := {
		"date": date, "price": price, "legal_kg": stats.legal_kg, "pay": stats.pay, "small": stats.small,
		"wrong": stats.wrong, "late_cut": stats.late_cut, "clean": clean, "goal_pay": goal_pay, "total": total,
		"squashed": stats.squashed, "goal": night.goal, "goal_done": goal_done, "season_end": season_end,
		"season_kg": Game.season_kg,
	}
	if season_end:
		Game.season += 1
		Game.night = 1
		Game.season_kg = 0.0
	d["progress"] = Game.progress_state()
	Game.save_game()
	Net.to_all("end", d)

func _show_end(d: Dictionary) -> void:
	last_end = d
	if not Net.is_host():
		Game.apply_progress(d.progress)
	running = false
	mode = Mode.END
	player.enabled = false
	player.end_inspect()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.show_end(d)
	buyer.radio.stop()
	_score_k = 1.0
	Game.score_fade(1.0)
	RenderingServer.global_shader_parameter_set("lamp_pos", Vector4(0, -100, 0, 0))
	Game.play_music("shop")
	Game.play("sold", -3.0)
	print("[end] total=", d.total, " kg=", d.legal_kg)

# --- players ---------------------------------------------------------------------------------

func _sync_remotes() -> void:
	for id in remotes.keys():
		if not Net.players.has(id) or id == Net.me():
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
			rp.position = World.SPAWN
			remotes[id] = rp
		else:
			(remotes[id] as RemotePlayer).set_look(String(info.name), info.look)

func _clear_remotes() -> void:
	for rp in remotes.values():
		(rp as Node).queue_free()
	remotes.clear()

## Things the local player did.
func _on_player(kind: String, data: Variant) -> void:
	match kind:
		"pick":
			Net.to_host("pick", data)
		"keep":
			Net.to_host("keep", data)
		"drop":
			Net.to_host("drop", data)
		"squash":
			Net.to_host("squash", data)
			_show_hint("hint_crouch", 7.0)
		"sell":
			Net.to_host("sell")
		"note_full":
			_show_hint("hint_full", 5.0, true)
		"ring":
			pass
		"step":
			pass

# --- messages --------------------------------------------------------------------------------

func _on_msg(kind: String, from: int, data: Variant) -> void:
	var host := Net.is_host()
	match kind:
		"night":
			_begin_night(data)
		"snail_add":
			for d in data:
				if typeof(d) == TYPE_DICTIONARY:
					field.add(d)
		"snail_fix":
			if not host and typeof(data) == TYPE_PACKED_FLOAT32_ARRAY:
				field.apply_corrections(data)
		"clock":
			if not host and absf(float(data) - t) > 0.4:
				t = float(data)
		"pl":
			if remotes.has(from) and typeof(data) == TYPE_ARRAY:
				(remotes[from] as RemotePlayer).apply_state(data)
		"stats":
			if not host and typeof(data) == TYPE_DICTIONARY:
				stats = data
		"sync":
			_begin_night(data.night)
			field.load_snapshot(data.snails)
		"joined":
			ui.notify("people", Game.t("joined_n") % String(data))
			if host and mode == Mode.PLAY:
				buckets[from] = []
				var n := night.duplicate()
				n["t"] = t
				n["stats"] = stats
				n["progress"] = Game.progress_state()
				Net.to_peer(from, "sync", {"night": n, "snails": field.snapshot()})
			elif host and mode == Mode.END:
				Net.to_peer(from, "end", last_end)
		"left":
			ui.notify("people", Game.t("left_n") % String(data))
			if remotes.has(from):
				(remotes[from] as Node).queue_free()
				remotes.erase(from)
			if host:
				buckets.erase(from)
				for s in field.snails.values():
					var sn := s as Snail
					if sn.state == Snail.State.HELD and sn.holder == from:
						Net.to_all("back", [sn.id, sn.position, sn.yaw])
		# host decides
		"pick":
			if host:
				var s := field.get_snail(int(data))
				if s and s.state == Snail.State.CRAWL and mode == Mode.PLAY:
					Net.to_all("held", [s.id, from])
				else:
					Net.to_peer(from, "pick_fail", data)
		"keep":
			if host:
				_host_keep(int(data), from)
		"drop":
			if host and typeof(data) == TYPE_DICTIONARY:
				var s := field.get_snail(int(data.id))
				if s and s.state == Snail.State.HELD and s.holder == from:
					var p: Vector3 = data.pos
					p.x = clampf(p.x, World.PLAY.position.x + 1, World.PLAY.end.x - 1)
					p.z = clampf(p.z, World.PLAY.position.y + 1, World.DITCH_Z + 2.0)
					p.y = world.ground_y(p.x, p.z)
					Net.to_all("back", [s.id, p, float(data.yaw)])
		"squash":
			if host:
				var s := field.get_snail(int(data))
				if s and s.state == Snail.State.CRAWL:
					stats.squashed += 1
					Net.to_all("gone", [s.id, "squash", from])
					_send_stats()
				elif s == null and from != Net.me():
					pass
		"sell":
			if host:
				_host_sell(from)
		"buy":
			if host and mode == Mode.END and Game.apply_buy(String(data)):
				Net.to_all("progress", Game.progress_state())
		# everyone follows
		"held":
			var s := field.get_snail(int(data[0]))
			if s:
				s.state = Snail.State.HELD
				s.holder = int(data[1])
				s.visible = false
				if s.holder == Net.me():
					player.begin_inspect(s.data())
					if int(s.species) == Snail.Species.GROVE:
						_show_hint("hint_species", 7.0)
					elif Game.lv.caliper == 0:
						_show_hint("hint_ring", 7.0)
				elif player.candidate == s:
					player.candidate = null
		"pick_fail":
			player.pending_pick = 0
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
			if String(data[1]) == "squash" and not d.is_empty():
				if by == Net.me():
					ui.notify("danger", Game.t("n_squash_t"), Game.t("n_squash_me"))
				else:
					world.splat(d.pos, randf() * TAU)
					Game.play_at("crunch", d.pos, self, -2.0)
					ui.notify("danger", Game.t("n_squash_t"), Game.t("n_squash") % Net.player_name(by))
		"bucket":
			var was_full := player.is_full()
			player.set_bucket(data)
			if player.is_full() and not was_full:
				ui.notify("bucket", Game.t("n_full_t"), Game.t("n_full"))
				_show_hint("hint_full", 6.0, true)
		"giant":
			ui.notify("star", Game.t("n_giant_t"), Game.t("n_giant") % [Net.player_name(int(data[0])), int(data[1])])
			Game.play("chime", -4.0)
		"sold":
			if not host:
				Game.apply_progress(data.progress)
			buyer.on_sold()
			Game.play_at("scale", World.SCALE_POS + Vector3(0, 1.0, 0), self, 0.0)
			Game.play("coin", -6.0)
			var who := Net.player_name(int(data.by))
			ui.notify("coin", Game.t("n_sold_t"), Game.t("n_sold") % [who, Game.fmt_kg(float(data.kg)), Game.fmt_money(int(data.net))])
			if int(data.small) > 0:
				ui.notify("warn", Game.t("t_small") + "  ×%d" % int(data.small), "−" + Game.fmt_money(int(data.small) * Game.FINE_SMALL))
			if int(data.wrong) > 0:
				ui.notify("warn", Game.t("t_wrong") + "  ×%d" % int(data.wrong), "−" + Game.fmt_money(int(data.wrong) * Game.FINE_WRONG))
		"flash":
			world.lightning()
			get_tree().create_timer(float(data)).timeout.connect(func(): Game.play("thunder", -3.0, randf_range(0.85, 1.1)))
		"end":
			_show_end(data)
		"progress":
			if not host:
				Game.apply_progress(data)
			ui.fill_shop()
			Game.play("coin", -4.0)

func _host_keep(id: int, from: int) -> void:
	var s := field.get_snail(id)
	if s == null or s.state != Snail.State.HELD or s.holder != from:
		return
	var b: Array = buckets.get(from, [])
	var kg := 0.0
	for e in b:
		kg += Snail.weight_g(float(e[0]), int(e[1])) / 1000.0
	if kg + s.weight() / 1000.0 > Game.CAP[Game.lv.bucket] + 0.001:
		Net.to_all("back", [s.id, s.position, s.yaw])
		Net.to_peer(from, "bucket", b)
		return
	b.append([snappedf(s.mm, 0.1), s.species])
	buckets[from] = b
	var giant := s.species == Snail.Species.ROMAN and s.mm >= Game.GIANT_MM
	var mm := int(s.mm)
	Net.to_all("gone", [id, "keep", from])
	Net.to_peer(from, "bucket", b)
	stats.picked += 1
	if giant:
		stats.giants += 1
		Net.to_all("giant", [from, mm])
	_send_stats()

func _host_sell(from: int) -> void:
	var b: Array = buckets.get(from, [])
	if b.is_empty() or mode != Mode.PLAY:
		return
	var s := _sale(b, int(night.info.price))
	stats.legal_kg += s.legal_kg
	stats.pay += s.pay
	stats.small += s.small
	stats.wrong += s.wrong
	stats.fines += s.fines
	var net := int(s.pay) - int(s.fines)
	Game.add_money(net)
	buckets[from] = []
	Net.to_peer(from, "bucket", [])
	Net.to_all("sold", {"by": from, "kg": s.legal_kg, "small": s.small, "wrong": s.wrong, "net": net, "progress": Game.progress_state()})
	_send_stats()
	print("[sell] by=", from, " kg=", s.legal_kg, " net=", net)

func _send_stats() -> void:
	if Net.is_online():
		Net.to_all("stats", stats)

# --- hints and ambience ------------------------------------------------------------------------

func _show_hint(key: String, secs: float, again := false) -> void:
	if _hints_seen.has(key) and not again:
		return
	_hints_seen[key] = true
	_hint = Game.t(key)
	_hint_t = secs

func _hints(dt: float) -> void:
	_hint_t -= dt
	if _hint_t <= 0.0:
		_hint = ""
	if world.night_factor() > 0.55 and not _dark:
		_dark = true
		if not player.lamp_on:
			ui.notify("moon", Game.t("n_dark_t"), Game.t("n_dark"))
			_show_hint("hint_lamp", 6.0)
	if length - t < 60.0 and not _warned_hint:
		_warned_hint = true
		_show_hint("hint_time", 7.0)
	if length - t < 30.0 and not _warned:
		_warned = true
		ui.notify("warn", Game.t("n_time_t"), Game.t("n_time"))
	if player.bucket.size() > 0 and not player.is_full() and not _hints_seen.has("hint_some") and player.bucket.size() >= 6:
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
	var targets := {
		"rain_loop": linear_to_db(clampf(0.15 + r * 0.85, 0.001, 1.0)) - 6.0,
		"frogs_loop": linear_to_db(clampf(nf * 0.7 + 0.05, 0.001, 1.0)) - 10.0,
		"crickets_loop": linear_to_db(clampf((1.0 - nf) * 0.6 + 0.1, 0.001, 1.0)) - 14.0,
	}
	for n in _amb:
		var p: AudioStreamPlayer = _amb[n]
		p.volume_db = move_toward(p.volume_db, targets[n], dt * 12.0)
	_owl_t -= dt
	if _owl_t <= 0.0:
		_owl_t = randf_range(25.0, 60.0)
		if nf > 0.6 and mode == Mode.PLAY:
			Game.play_at("owl", player.global_position + Vector3(randf_range(-30, 30), 8, -35), self, -6.0)

# --- test switches (used for screenshots and the two-window network test) ---------------------------

func _test_screen(s: String) -> void:
	match s:
		"custom":
			ui.open_custom("menu")
		"join":
			ui.show_screen("join")
		"settings":
			ui.show_screen("settings")

func _test_hooks() -> void:
	if _args.is_empty():
		return
	if _args.has("inspect") and mode == Mode.PLAY and _frames == int(_args.get("inspect_at", "40")) and Net.is_host():
		var best: Snail = null
		for s in field.snails.values():
			var sn := s as Snail
			if best == null or sn.position.distance_to(player.position) < best.position.distance_to(player.position):
				if sn.species == (Snail.Species.GROVE if _args.has("grove") else Snail.Species.ROMAN):
					best = sn
		if best:
			Net.to_all("held", [best.id, Net.me()])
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
	if _args.has("ring_at") and _frames == int(_args.ring_at) and player.inspecting():
		player._ring_test()
	if _args.has("autoplay") and mode == Mode.PLAY:
		_autoplay()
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
	if _args.has("end_at") and mode == Mode.PLAY and _real_t > float(_args.end_at) and Net.is_host() and running:
		t = length
	if _args.has("shot_end") and mode == Mode.END:
		_end_frames += 1
	var shoot := _frames == int(_args.get("shot_at", "90")) if not _args.has("shot_end") else _end_frames == 20
	if _args.has("shot") and shoot:
		var img := get_viewport().get_texture().get_image()
		img.save_png(String(_args.shot))
		print("[shot] ", _args.shot)
		if not _args.has("keep"):
			get_tree().quit()
	if _args.has("quit_at") and _real_t > float(_args.quit_at):
		get_tree().quit()

## A crude picker for the network test: grabs the nearest snail, keeps it, sells when full.
var _ap_t := 0.0
var _end_frames := 0
func _autoplay() -> void:
	_ap_t -= get_process_delta_time()
	if _ap_t > 0.0:
		return
	_ap_t = 0.6
	if player.inspecting():
		player._keep()
		return
	if player.bucket.size() >= 5:
		player.said.emit("sell", null)
		return
	var best: Snail = null
	for s in field.snails.values():
		var sn := s as Snail
		if sn.state == Snail.State.CRAWL and (best == null or sn.position.distance_to(player.position) < best.position.distance_to(player.position)):
			best = sn
	if best:
		player.said.emit("pick", best.id)
