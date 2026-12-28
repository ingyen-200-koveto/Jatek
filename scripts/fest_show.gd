class_name FestShow
extends Node3D
## How the night of the festival ends, played like a short film on every machine. "stage": the golden
## snail is on its cushion, the whole village claps, somebody takes a photograph, rockets go up over the
## church, and grandpa has the last word. "sold": Earl shuts his suitcase deal, and in the village one
## light goes out after the other.

signal over

const FLOOR := 0.62                  # the stage's boards
## Where the pickers stand on the stage: next to the podium, facing the benches.
const STAND := [Vector3(0.82, FLOOR, 0.42), Vector3(-0.34, FLOOR, -0.42), Vector3(1.50, FLOOR, 0.10), Vector3(0.52, FLOOR, -0.50), Vector3(-0.86, FLOOR, 0.14)]
## And at Earl's counter (from the van).
const DEALT := [Vector3(-0.42, 0, -2.30), Vector3(0.55, 0, -2.75), Vector3(-1.35, 0, -2.80), Vector3(-0.30, 0, -3.40), Vector3(-1.95, 0, -2.25)]
const PHOTO := "user://fesztival.png"

var world: WorldValley
var crowd: FestCrowd
var buyer: Buyer
var ui: UI
var player: Player
var how := "stage"
var who := 0
var cam: Camera3D
var long := 30.0
var done := false
var _t := 0.0
var _at := Transform3D()             # what the shots are measured from: the stage, or the van
var _shots: Array = []               # [from when, camera a, b, looking at a, b, fov a, b, sharp until (m)]
var _todo: Array = []                # [when, what]
var _attr: CameraAttributesPractical
var _snail: Node3D
var _shine: OmniLight3D
var _papers: MultiMeshInstance3D
var _rockets: Array = []             # [node, material, age, flash, burst already]
var _flash: OmniLight3D
var _claps: AudioStreamPlayer
var _music: AudioStreamPlayer

func start(h: String, by: int) -> void:
	how = h
	who = by
	crowd.film = true
	crowd.hurry()
	for id: String in crowd.people:
		(crowd.people[id] as Villager).speech.hush()
		(crowd.people[id] as Villager).speech.bare_voice = true
		(crowd.people[id] as Villager).minds = false
	cam = Camera3D.new()
	cam.near = 0.03
	cam.far = 900.0
	cam.cull_mask = 0xFFFFF & ~(FpView.LAYER | FpView.HELD_LAYER | PaperMap.LAYER)
	_attr = world.cam_attr.duplicate()
	cam.attributes = _attr
	add_child(cam)
	_claps = AudioStreamPlayer.new()
	_claps.stream = Game.sound("taps_loop")
	_claps.volume_db = -60.0
	add_child(_claps)
	_music = AudioStreamPlayer.new()
	_music.bus = &"Music"
	add_child(_music)
	_place_player()
	if how == "stage":
		_on_stage()
	else:
		_at_dezso()
	_aim()
	cam.make_current()

func _place_player() -> void:
	var ids: Array = Net.players.keys()
	ids.sort()
	ids.erase(who)
	ids.push_front(who)
	var i := maxi(0, ids.find(Net.me())) % STAND.size()
	if how == "stage":
		var p: Vector3 = world.things.stage * (STAND[i] as Vector3)
		player.spawn_at(p, PI)
	else:
		var b := Basis(Vector3.UP, world.stall_yaw)
		var p := world.van_pos + b * (DEALT[i] as Vector3)
		player.spawn_at(Vector3(p.x, world.floor_y(p.x, p.z), p.z), world.stall_yaw + PI)
	player.pitch = 0.0

func _shot(t: float, a: Vector3, b: Vector3, la: Vector3, lb: Vector3, fa: float, fb: float, sharp := 60.0) -> void:
	_shots.append([t, a, b, la, lb, fa, fb, sharp])

func _do(t: float, what: Callable) -> void:
	_todo.append([t, what])

func _say(t: float, id: String, key: String) -> void:
	_do(t, func() -> void:
		var v := crowd.one(id)
		if v:
			v.say(Game.t(key))
			ui.film_say(Game.t("who_" + id), v.speech.text, v.speech.lasts()))

# --- the festival ------------------------------------------------------------------------------------

func _on_stage() -> void:
	long = 34.0
	_at = world.things.stage
	crowd.music.stop()
	_music.stream = crowd.music.stream
	_music.volume_db = -7.0
	_music.play()
	_golden(_at * (ValleyThings.PODIUM + Vector3(0, ValleyThings.CUSHION - 0.003, 0)), 0.35, -1.95)
	world.things.stage_lights(true, 1.0)
	_confetti()
	# down the aisle towards the stage
	_shot(0.0, Vector3(0.14, 1.62, 8.6), Vector3(0.04, 1.44, 4.9), Vector3(-0.1, 1.55, 0.4), Vector3(-0.15, 1.42, 0.4), 52, 44)
	# the snail on its cushion
	_shot(6.6, Vector3(0.52, 1.70, 1.32), Vector3(0.30, 1.60, 1.08), Vector3(0.02, 1.47, 0.55), Vector3(0.0, 1.475, 0.55), 30, 26, 1.1)
	# the bailiff in the front row
	_shot(12.2, Vector3(0.16, 1.40, 2.40), Vector3(0.30, 1.36, 2.78), Vector3(0.95, 1.00, 4.35), Vector3(0.90, 1.00, 4.35), 40, 37, 9.0)
	# the photograph
	_shot(17.6, Vector3(0.12, 2.06, 4.35), Vector3(0.10, 2.02, 4.10), Vector3(0.10, 1.22, 0.3), Vector3(0.10, 1.22, 0.3), 43, 41)
	# rockets over the church
	_shot(23.2, Vector3(5.4, 4.3, 13.2), Vector3(6.4, 5.4, 15.2), Vector3(-1.0, 5.6, -4.0), Vector3(-1.6, 7.6, -4.0), 62, 64)
	_do(0.0, func() -> void:
		crowd.applaud(8.0)
		crowd.cheer("nep_eljen", 3)
		_wave())
	_say(1.0, "polgi", "fest_say_1")
	_say(7.0, "polgi", "fest_say_2")
	_do(11.6, func() -> void: crowd.applaud(6.0))
	_say(12.8, "vegh", "fest_say_3")
	_do(17.6, func() -> void: _wave())
	_say(18.0, "boltos", "fest_say_4")
	_do(21.9, func() -> void: _photograph())
	_do(23.2, func() -> void:
		crowd.applaud(12.0)
		crowd.cheer("nep_eljen", 3))
	var skies := [[22.7, Vector3(-6.5, 17.5, -17.0), 0], [23.9, Vector3(4.5, 20.0, -21.0), 1], [24.9, Vector3(-13.0, 21.0, -19.0), 2], [26.0, Vector3(-1.5, 23.5, -24.0), 3],
		[27.1, Vector3(9.5, 18.0, -18.0), 0], [27.7, Vector3(-9.0, 19.0, -16.0), 1], [28.6, Vector3(1.5, 24.5, -22.0), 3], [29.6, Vector3(-15.0, 18.5, -20.0), 2],
		[30.1, Vector3(7.0, 21.0, -23.0), 0], [30.8, Vector3(-4.0, 20.5, -18.0), 1], [31.5, Vector3(-1.0, 25.0, -21.0), 3]]
	for s: Array in skies:
		_do(s[0], func() -> void: _rocket(s[1], int(s[2])))
	_do(26.4, func() -> void: ui.film_words(Game.t("fest_grandad"), Game.t("fest_grandad_by"), 6.0))
	_claps.play()

func _wave() -> void:
	player.rig.play("wave", 0.2)
	var polgi := crowd.one("polgi")
	if polgi:
		polgi.rig.play("wave", 0.2)

## The golden snail itself, out in the open for everybody to see.
## `yaw`: which way it crawls; the coil of its shell is on its right side.
func _golden(at: Vector3, glow: float, yaw: float) -> void:
	_snail = Snail.make_model(45.0, Snail.Species.GOLDEN, 5.2, true)
	add_child(_snail)
	_snail.global_transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 0.045 * Snail.VIS_K), at)
	var body := _snail.get_node("Body") as GeometryInstance3D
	body.set_instance_shader_parameter("retract", 0.0)
	body.set_instance_shader_parameter("crawl", 0.7)
	_shine = OmniLight3D.new()
	_shine.light_color = Color(1.0, 0.74, 0.36)
	_shine.light_energy = glow
	_shine.omni_range = 1.6
	_shine.light_volumetric_fog_energy = 0.4
	add_child(_shine)
	_shine.global_position = at + Vector3(0.12, 0.42, 0.34)
	var s := FestNight.sparks(26, 0.09, 0.42, 3.0, 0.45)
	add_child(s)
	s.global_position = at + Vector3(0, 0.05, 0)

func _confetti() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 87
	var q := QuadMesh.new()
	q.size = Vector2(0.034, 0.022)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = 620
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU), Vector3(r.randf_range(-3.6, 3.6), 0.1, r.randf_range(-0.6, 6.4))))
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	_papers = MultiMeshInstance3D.new()
	_papers.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/konfetti.gdshader")
	_papers.material_override = m
	_papers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_papers.custom_aabb = AABB(Vector3(-5, -1, -2), Vector3(10, 9, 11))
	add_child(_papers)
	_papers.global_transform = _at

const TINTS := [[Color(1.0, 0.16, 0.08), Color(1.0, 0.85, 0.55)], [Color(0.12, 0.85, 0.25), Color(0.95, 1.0, 0.75)], [Color(0.25, 0.42, 1.0), Color(1.0, 0.55, 0.85)], [Color(1.0, 0.62, 0.20), Color(1.0, 0.85, 0.50)]]

func _rocket(at: Vector3, kind: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(at.x * 31.0) + kind
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = 190 if kind != 3 else 150
	for i in mm.instance_count:
		var d := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(d.x * 0.5 + 0.5, d.y * 0.5 + 0.5, d.z * 0.5 + 0.5, r.randf()))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/tuzijatek.gdshader")
	var c: Array = TINTS[kind]
	m.set_shader_parameter("tint", Vector3(c[0].r, c[0].g, c[0].b))
	m.set_shader_parameter("tint2", Vector3(c[1].r, c[1].g, c[1].b))
	m.set_shader_parameter("willow", 1.0 if kind == 3 else 0.0)
	m.set_shader_parameter("wide", 7.5 if kind == 3 else r.randf_range(5.5, 7.0))
	m.set_shader_parameter("from", Vector3(r.randf_range(-2.0, 2.0), -at.y, r.randf_range(-1.0, 1.0)))
	m.set_shader_parameter("power", 2.3)
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-20, -40, -20), Vector3(40, 60, 40))
	add_child(n)
	n.global_position = _at * at
	_rockets.append([n, m, 0.0, c[0], false])
	_sound("petarda_fel", n, -7.0, r.randf_range(0.9, 1.15))

func _sound(id: String, at: Node3D, db: float, pitch := 1.0) -> void:
	var s := Game.sound(id)
	if s == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.unit_size = 26.0
	p.max_distance = 300.0
	p.volume_db = db
	p.pitch_scale = pitch
	p.attenuation_filter_cutoff_hz = 9000.0
	at.add_child(p)
	p.play()

## A flash, and the picture is really taken: it hangs in the caravan from then on.
func _photograph() -> void:
	_print()
	Game.play("fenykep", -2.0)
	ui.film_flash()

func _print() -> void:
	if DisplayServer.get_name() == "headless" or Game.no_save:
		return
	# (the frame before the flash: what is on the screen now)
	var im := get_viewport().get_texture().get_image()
	if im == null or im.is_empty():
		return
	# what is between the two black bars, as a print
	var h := int(im.get_height() * 0.735)
	var w := mini(int(h * 1.32), im.get_width())
	im = im.get_region(Rect2i((im.get_width() - w) / 2, int(im.get_height() * 0.109), w, h))
	im.convert(Image.FORMAT_RGB8)
	im.resize(660, 500, Image.INTERPOLATE_LANCZOS)
	im.save_png(PHOTO)

# --- sold --------------------------------------------------------------------------------------------

func _at_dezso() -> void:
	long = 31.0
	_at = Transform3D(Basis(Vector3.UP, world.stall_yaw), world.van_pos + Vector3(0, world.floor_y(world.van_pos.x, world.van_pos.z), 0))
	var st := _at.affine_inverse() * world.things.stage
	for id: String in crowd.people:
		if id != "polgi":
			(crowd.people[id] as Villager).visible = false
	crowd.music.stop()
	var c := _at * (Buyer.COUNTER + Vector3(0.28, 0.0, -0.10))
	_golden(c, 0.18, 1.95)
	_shot(0.0, Vector3(0.62, 1.42, -2.75), Vector3(0.40, 1.36, -2.35), Vector3(-0.30, 1.12, -0.7), Vector3(-0.28, 1.10, -0.7), 46, 40, 5.0)
	# the village from above the road
	_shot(6.6, _from_world(Vector3(-8.0, 5.0, -11.4)), _from_world(Vector3(-8.0, 6.0, -10.2)), _from_world(Vector3(-5.4, 3.2, -26.0)), _from_world(Vector3(-5.4, 3.6, -26.0)), 68, 66, 300.0)
	# the mayor, alone
	_shot(16.6, st * Vector3(-0.42, 1.62, 3.1), st * Vector3(-0.60, 1.60, 2.7), st * Vector3(-0.98, 1.52, 0.7), st * Vector3(-0.98, 1.54, 0.7), 40, 38)
	_do(0.9, func() -> void:
		buyer.bare(true)
		buyer.say(Game.t("fest_sold_1"))
		ui.film_say("Earl", buyer.said(), 5.4))
	_do(2.0, func() -> void:
		if _snail:
			var b := _snail.get_node("Body") as GeometryInstance3D
			create_tween().tween_method(func(k: float) -> void: b.set_instance_shader_parameter("retract", k), 0.0, 1.0, 1.8)
			create_tween().tween_property(_shine, "light_energy", 0.0, 3.0))
	_do(6.4, func() -> void:
		_music.stream = Game.sound("arany_vege")
		_music.volume_db = -4.0
		_music.play())
	_do(7.9, func() -> void: _out("lampak"))
	_do(9.5, func() -> void: _out("bolt"))
	_do(11.2, func() -> void: _out("ora"))
	_do(13.2, func() -> void:
		world.things.stage_lights(false)
		Game.play("switch", -2.0, 0.7))
	_do(14.6, func() -> void: Game.play("dog1", -13.0, 0.95))
	_do(16.5, func() -> void:
		# just enough of the moon on her to see her face
		var l := OmniLight3D.new()
		l.light_color = Color(0.55, 0.68, 1.0)
		l.light_energy = 0.42
		l.omni_range = 3.4
		add_child(l)
		l.global_position = world.things.stage * Vector3(-1.75, 2.35, 2.35))
	_say(17.4, "polgi", "fest_sold_2")
	_do(21.4, func() -> void: ui.film_dark(1.4))
	_do(22.6, func() -> void:
		_out("szinpad")
		ui.film_words(Game.t("fest_sold_3"), "", 4.0))
	_do(24.0, func() -> void: Game.play("dog2", -11.0, 0.9))
	_do(26.8, func() -> void: ui.film_words(Game.t("fest_sold_4"), "", 4.2))

func _from_world(p: Vector3) -> Vector3:
	return _at.affine_inverse() * p

## Nobody looks after it any more. (Only here, for the eyes: the host puts it in the books at the end.)
func _out(id: String) -> void:
	Game.village = Game.village.filter(func(v: Variant) -> bool: return String(v) != id)
	Game.play("switch", -2.0, 0.75)
	Game.base_changed.emit()
	if id != "szinpad":
		world.things.stage_lights(id != "ora", 0.0)

# --- running it ----------------------------------------------------------------------------------------

func step(dt: float) -> void:
	_t += dt
	while not _todo.is_empty():
		var next := 0
		for i in _todo.size():
			if float(_todo[i][0]) < float(_todo[next][0]):
				next = i
		if float(_todo[next][0]) > _t:
			break
		var e: Array = _todo.pop_at(next)
		(e[1] as Callable).call()
	_aim()
	if _papers:
		(_papers.material_override as ShaderMaterial).set_shader_parameter("age", _t)
	if how == "stage":
		var loud := 1.0 if _t < 6.0 or _t > 23.0 else 0.35
		_claps.volume_db = move_toward(_claps.volume_db, linear_to_db(0.42 * loud), dt * 40.0)
	for r: Array in _rockets.duplicate():
		r[2] = float(r[2]) + dt
		(r[1] as ShaderMaterial).set_shader_parameter("age", r[2])
		if not bool(r[4]) and float(r[2]) >= 1.15:
			r[4] = true
			_sound("petarda%d" % (1 + randi() % 3), r[0], 1.0, randf_range(0.85, 1.15))
			_light_up((r[0] as Node3D).global_position, r[3])
		if float(r[2]) > 5.5:
			(r[0] as Node).queue_free()
			_rockets.erase(r)
	if _flash:
		_flash.light_energy = move_toward(_flash.light_energy, 0.0, dt * 9.0)
	if _t >= long and not done:
		done = true
		over.emit()

## Everything below lights up for a moment in the rocket's colour.
func _light_up(at: Vector3, col: Color) -> void:
	if _flash == null:
		_flash = OmniLight3D.new()
		_flash.omni_range = 60.0
		_flash.omni_attenuation = 0.7
		_flash.light_volumetric_fog_energy = 0.6
		add_child(_flash)
	_flash.global_position = at
	_flash.light_color = col.lerp(Color.WHITE, 0.45)
	_flash.light_energy = 5.0

func _aim() -> void:
	var s: Array = _shots[0]
	var until := long
	for i in _shots.size():
		if float(_shots[i][0]) <= _t:
			s = _shots[i]
			until = float(_shots[i + 1][0]) if i + 1 < _shots.size() else long
	var k := smoothstep(0.0, 1.0, clampf((_t - float(s[0])) / maxf(0.1, until - float(s[0])), 0.0, 1.0))
	k = lerpf(clampf((_t - float(s[0])) / maxf(0.1, until - float(s[0])), 0.0, 1.0), k, 0.6)
	var p: Vector3 = _at * (s[1] as Vector3).lerp(s[2], k)
	var to: Vector3 = _at * (s[3] as Vector3).lerp(s[4], k)
	# held by somebody, not by a machine
	to += Vector3(sin(_t * 0.7), sin(_t * 0.93 + 1.0), 0) * 0.006 * p.distance_to(to)
	cam.global_transform = Transform3D(Basis(), p).looking_at(to)
	cam.fov = lerpf(s[5], s[6], k)
	_attr.dof_blur_far_enabled = true
	_attr.dof_blur_far_distance = float(s[7])
	_attr.dof_blur_far_transition = maxf(0.6, float(s[7]) * 0.8)

## The last picture stays, the sounds go.
func stop() -> void:
	done = true
	_todo.clear()
	var tw := create_tween()
	for p: AudioStreamPlayer in [_music, _claps]:
		tw.parallel().tween_property(p, "volume_db", -60.0, 1.6)

## The host has it in hand when it goes on.
func can_skip() -> bool:
	return Net.is_host() and not done and _t > 3.0
