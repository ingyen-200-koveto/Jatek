class_name Buyer
extends Node3D
## Earl, who buys the snails, and his pitch: a round old van whose side swings up into a shop, with
## the big fibreglass snail of the '87 festival glowing on its roof (tools/blender/felvasarlo.py). The
## snail is how you find him in the dark; its eyes follow whoever is about. Where the van can't go,
## down in the cellar, there is a folding table and a lamp on three legs.

const SCALE := Vector3(-0.60, 0.0, -1.05)          # where you sell, from the van's middle (its front is +x, the counter -z)
const COUNTER := Vector3(-0.44, 0.900, -0.98)      # the middle of the counter's top
const EYES := [Vector3(0.1250, 3.6858, -0.1050), Vector3(0.1400, 3.6408, 0.2200)]
const LIDS := [0.62, 0.24]                         # how far open they hang: one of them never quite
const LID_YAW := [0.18, 0.10]

var npc: CharRig
var radio: AudioStreamPlayer3D
var _news: Speech                    # the words that come out of it
var _van: Node3D                 # everything of his, in the van's own space (or the table's)
var _night := 0.0
var _on := 0.0                   # the lights: 0 off .. 1 on, flickering on the way
var _lit := -1.0
var _lights: Array = []          # [light, energy]
var _glow: Array = []            # what has a `lit` of its own
var _sign: ShaderMaterial              # the painted board, lit up by its bulbs
var _t := 0.0
var _needle: Node3D
var _pan: Node3D
var _pan_y := 0.0
var _load: Node3D                # what is being weighed
var _drawer: Node3D
var _weigh := 9.0                # seconds since something was put on the scale
var _kg := 0.0
var _sacks: Node3D
var _sack_n := 0
var _loan: Node3D
var _price_lbl: Label3D
var heed: Node3D                 # somebody is having a word with him: he looks at them (talk.gd)
var _speech: Speech
var _roofs: Array = []
var _eyes: Array[Node3D] = []
var _lids: Array[Node3D] = []
var _look := Vector2.ZERO        # where the big snail looks: to the side, up
var _look_to := Vector2.ZERO
var _look_t := 0.0
var _blink := [9.0, 9.0]
var _blink_t := 3.0
var _wide := 0.0
var _things: Node3D              # his book and his mug, on the counter
var _case: Node3D                # and, on the night of the festival, half a million
var _case_at := Vector3.ZERO
var _call_t := 0.0
var _calls := 0
var _sold_to := false
var _gizi: Node3D
var _gizi_at := Vector3.ZERO
var _rng := RandomNumberGenerator.new()

func build(world: World) -> void:
	position = Vector3.ZERO
	_rng.seed = 87
	radio = AudioStreamPlayer3D.new()
	radio.unit_size = 2.0
	radio.max_distance = 22.0
	radio.volume_db = -14.0
	radio.bus = "Music"
	if world.buyer_style == "none":
		# the base: nobody buys here, but the radio is still there to be switched off
		add_child(radio)
		return
	_van = Node3D.new()
	add_child(_van)
	if world.buyer_style == "van":
		_park(world)
	else:
		_table(world)
	_van.add_child(radio)
	_person(world)

# --- the van -------------------------------------------------------------------------------------------

func _p(n: String, pos := Vector3.ZERO, far := 0.0, shadows := true) -> MeshInstance3D:
	var m := Gear.part(n, pos, Gear.FELV)
	if far > 0.0:
		Konnyu.end_at(m, far, far * 0.08)
	if not shadows:
		Konnyu.no_shadow(m)
	_van.add_child(m)
	return m

## It stands on the ground with all four wheels: leaning with the slope, as cars do.
func _park(world: World) -> void:
	var c := world.van_pos
	var b := Basis(Vector3.UP, world.stall_yaw)
	var y := func(x: float, z: float) -> float:
		var q := c + b * Vector3(x, 0, z)
		return world.ground_y(q.x, q.z)
	var fr: float = (y.call(1.42, -0.82) + y.call(1.42, 0.82)) * 0.5
	var re: float = (y.call(-1.28, -0.82) + y.call(-1.28, 0.82)) * 0.5
	var ne: float = (y.call(1.42, -0.82) + y.call(-1.28, -0.82)) * 0.5
	var fa: float = (y.call(1.42, 0.82) + y.call(-1.28, 0.82)) * 0.5
	var pitch := clampf(atan2(fr - re, 2.70), -0.07, 0.07)
	var roll := clampf(atan2(ne - fa, 1.64), -0.05, 0.05)
	_van.basis = b * Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, roll)
	_van.position = Vector3(c.x, (fr + re) * 0.5 + 0.006, c.z)
	for n in ["kocsi", "kocsi_alvaz", "kocsi_teto", "kocsi_csapo", "pult"]:
		_p(n)
	_p("kocsi_uveg", Vector3.ZERO, 60.0, false)
	_p("kocsi_kepek", Vector3.ZERO, 70.0, false)
	_p("kocsi_bent", Vector3.ZERO, 55.0, false)
	_p("kocsi_bent_uveg", Vector3.ZERO, 22.0, false)
	_p("kocsi_bent_kepek", Vector3.ZERO, 22.0, false)
	_glow = [_p("kocsi_csiga"), _p("kocsi_izzok", Vector3.ZERO, 0.0, false), _p("kocsi_bent_izzo", Vector3.ZERO, 50.0, false)]
	(_glow[1] as MeshInstance3D).set_instance_shader_parameter("run", 1.0)
	(_glow[2] as MeshInstance3D).set_instance_shader_parameter("run", 0.0)
	# the board lights up with its bulbs
	var bd := _p("kocsi_cegtabla_kepek", Vector3.ZERO, 0.0, false)
	_sign = (bd.mesh.surface_get_material(0) as ShaderMaterial).duplicate()
	_sign.set_shader_parameter("glow", Color(1.0, 0.80, 0.55))
	_sign.set_shader_parameter("glow_k", 0.0)
	bd.material_override = _sign
	for i in 2:
		_eyes.append(_p("csiga_szem", EYES[i], 0.0, false))
		_lids.append(_p("csiga_szemhej", EYES[i], 0.0, false))
	_glow.append_array(_eyes)
	_glow.append_array(_lids)
	_aim_eyes()
	var h := _p("nyitva", Vector3(0.80, 1.60, -0.985), 30.0, false)
	h.add_child(Gear.part("nyitva_kepek", Vector3.ZERO, Gear.FELV))
	_counter(COUNTER, Vector3(-0.58, 0, 0), Vector3(0.56, 0, -0.14), Vector3(0.86, 0, 0.08), Vector3.ZERO)
	_ground_things(world, Vector3(-1.86, 0, -1.34), Vector3(-1.13, 0, -1.44), Vector3(1.66, 0, -1.70), 0.42, Vector3(0.99, 0, -1.26))
	# the lamps: three shades under the flap throw one pool, one hangs inside, and the snail
	_pool(Vector3(-0.44, 1.80, -1.42), 5.5, 3.2, Color(1.0, 0.82, 0.56), 74.0)
	_lamp(Vector3(-0.44, 1.62, -1.45), 3.2, 0.50, Color(1.0, 0.80, 0.54), false)
	_lamp(Vector3(-0.44, 1.74, 0.05), 2.4, 0.62, Color(1.0, 0.80, 0.52), false)
	_lamp(Vector3(-0.55, 3.25, -0.85), 4.5, 0.8, Color(1.0, 0.70, 0.38), false)
	_lamp(Vector3(-0.44, 2.05, -2.45), 3.4, 0.6, Color(1.0, 0.78, 0.50), false)
	# nobody walks through it, and it is dry under the flap
	_wall(world, Vector3(-0.02, 1.05, 0.0), Vector3(4.30, 2.1, 1.90))
	_wall(world, Vector3(-0.44, 0.45, -1.13), Vector3(2.20, 0.90, 0.36))
	# no rain inside, nor under the flap; when he drives on, his roofs go with him
	_roofs.append(world.shelter(_at(Vector3(-0.02, 0.0, 0.0)), Vector3(4.2, 2.1, 1.9), world.stall_yaw))
	_roofs.append(world.shelter(_at(Vector3(-0.44, 0.0, -1.42)), Vector3(2.15, 2.0, 1.05), world.stall_yaw))

func _at(v: Vector3) -> Vector3:
	return _van.transform * v

func _wall(world: World, at: Vector3, size: Vector3, yaw := 0.0) -> void:
	MeshLib.static_box(self, size, _at(at), world.stall_yaw + yaw)

func _lamp(at: Vector3, reach: float, energy: float, col: Color, shadows: bool) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.light_color = col
	l.light_energy = 0.0
	l.shadow_enabled = shadows
	l.light_volumetric_fog_energy = 0.7
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_shadow = 24.0
	l.distance_fade_length = 10.0
	l.visible = false
	_van.add_child(l)
	_lights.append([l, energy])

## What the shades throw down: a wide cone straight to the ground, with shadows.
func _pool(at: Vector3, reach: float, energy: float, col: Color, wide: float) -> void:
	var l := SpotLight3D.new()
	l.position = at
	l.rotation.x = -PI / 2
	l.spot_range = reach
	l.spot_angle = wide
	l.spot_attenuation = 0.9
	l.spot_angle_attenuation = 0.7
	l.light_color = col
	l.light_energy = 0.0
	l.shadow_enabled = true
	l.shadow_bias = 0.04
	l.light_volumetric_fog_energy = 0.8
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_shadow = 24.0
	l.distance_fade_length = 10.0
	l.visible = false
	_van.add_child(l)
	_lights.append([l, energy])

# --- the counter --------------------------------------------------------------------------------------

## The scale, Mabel in her jar, the till, and the rest of what is on it (all measured from `top`).
func _counter(top: Vector3, scale_at: Vector3, gizi_at: Vector3, till_at: Vector3, things_at: Vector3) -> void:
	var s := top + scale_at
	_p("merleg", s, 45.0)
	for n in ["merleg_kepek", "merleg_uveg"]:
		_p(n, s, 25.0, false)
	_needle = _p("merleg_mutato", s + Vector3(0, 0.215, -0.040), 25.0, false)
	_pan_y = s.y + 0.397
	_pan = _p("merleg_tanyer", Vector3(s.x, _pan_y, s.z), 45.0)
	_load = Gear.part("zsak", Vector3(0, 0.002, 0), Gear.FELV)
	_load.scale = Vector3.ONE * 0.82
	_load.visible = false
	_pan.add_child(_load)
	var g := top + gizi_at
	_p("gizi", g, 30.0)
	_p("gizi_kepek", g, 25.0, false)
	_p("gizi_uveg", g, 25.0, false)
	_gizi = Snail.make_model(84.0, 0, 0.87)
	_gizi_at = g + Vector3(0, 0.036, 0)
	_gizi.position = _gizi_at
	_van.add_child(_gizi)
	var till := _p("kassza", top + till_at, 40.0)
	till.rotation.y = 3.55
	_drawer = Gear.part("kassza_fiok", Vector3.ZERO, Gear.FELV)
	_drawer.visibility_range_end = 25.0
	till.add_child(_drawer)
	_things = _p("holmik", top + things_at, 30.0)
	_case_at = top + Vector3((scale_at.x + gizi_at.x) * 0.5, 0.001, -0.08)
	radio.position = top + things_at + Vector3(-1.0, 0.1, 0.0)

## What stands round it on the ground: crates and sacks, the chalkboard, the buckets he lends.
func _ground_things(world: World, crates: Vector3, sacks: Vector3, board: Vector3, board_yaw: float, loan: Vector3) -> void:
	var foot := func(v: Vector3) -> Vector3:
		var q := _at(v)
		return _van.transform.affine_inverse() * Vector3(q.x, world.ground_y(q.x, q.z), q.z)
	_p("ladak_felv", foot.call(crates), 60.0).rotation.y = 0.08
	_wall(world, crates + Vector3(-0.25, 0.4, 0.0), Vector3(1.15, 0.8, 0.46))
	_sacks = Node3D.new()
	_van.add_child(_sacks)
	for v: Vector3 in [Vector3.ZERO, Vector3(-0.42, 0, -0.24), Vector3(-1.52, 0, -0.02), Vector3(-1.10, 0, -0.36), Vector3(-1.75, 0, -0.40)]:
		var m := Gear.part("zsak", foot.call(sacks + v), Gear.FELV)
		m.rotation.y = v.x * 7.0
		m.scale = Vector3.ONE * _rng.randf_range(0.9, 1.06)
		m.visibility_range_end = 40.0
		m.visible = _sacks.get_child_count() == 0
		_sacks.add_child(m)
	_chalkboard(world, foot.call(board), board_yaw)
	_loan_buckets(world, foot.call(loan))

func _chalkboard(world: World, at: Vector3, yaw: float) -> void:
	var root := _p("kreta", at, 60.0)
	root.rotation.y = yaw
	_wall(world, at + Vector3(0, 0.5, 0), Vector3(0.62, 1.0, 0.42), yaw)
	# the writing on the side facing the pickers
	var face := Node3D.new()
	face.position = Vector3(0, 0.0, -0.166)
	face.rotation.x = 0.17
	root.add_child(face)
	var chalk := Color(0.90, 0.90, 0.85)
	var put := func(text: String, wide: float, high: float, y: float, col: Color, tilt := 0.0) -> Label3D:
		var l := ValleyThings.words(text, wide, high, col, "Fredoka")
		l.position = Vector3(0, y, -0.0065)
		l.rotation = Vector3(0, PI, tilt)
		l.visibility_range_end = 22.0
		face.add_child(l)
		return l
	put.call(Game.t("board_title"), 0.44, 0.085, 0.845, chalk, 0.02)
	put.call(Game.t("board_price"), 0.40, 0.055, 0.655, Color(0.95, 0.80, 0.38))
	_price_lbl = put.call("$00.00 / kg", 0.44, 0.085, 0.545, chalk, -0.015)
	put.call("@", 0.2, 0.17, 0.33, Color(0.93, 0.66, 0.48), 0.12)

## Old buckets, one in the other, for whoever has just been robbed by the deer.
func _loan_buckets(world: World, at: Vector3) -> void:
	_loan = Node3D.new()
	_loan.position = at
	_van.add_child(_loan)
	for i in 3:
		var b := Gear.container_model([1, 0, 1][i])
		Gear.lay_handle(b, 1.0 if i % 2 == 0 else -1.0)
		b.position = Vector3(0.006 * i, 0.075 * i, 0.004 * i)
		b.rotation = Vector3(0.012 * i, i * 1.9, 0.016 * i)
		_loan.add_child(b)
	# a card on a stick beside them
	var wood := MeshLib.tex("wood_fine", Color(0.62, 0.46, 0.3), 2.0)
	_loan.add_child(MeshLib.box(Vector3(0.022, 0.72, 0.014), wood, Vector3(0.24, 0.34, 0.06), Vector3(0.05, 0, 0.03)))
	var card := Node3D.new()
	card.position = Vector3(0.23, 0.62, 0.045)
	card.rotation = Vector3(0.05, 0.06, 0.03)
	_loan.add_child(card)
	card.add_child(MeshLib.box(Vector3(0.36, 0.17, 0.004), MeshLib.std(Color(0.80, 0.70, 0.52), 0.95), Vector3.ZERO))
	var l := ValleyThings.words(Game.en("sign_spare"), 0.31, 0.095, Color(0.14, 0.09, 0.06), "Fredoka")
	l.position = Vector3(0, 0, -0.0035)
	l.rotation.y = PI
	card.add_child(l)
	_wall(world, at + Vector3(0, 0.25, 0), Vector3(0.34, 0.5, 0.34))

# --- without the van: a table and a lamp on three legs ------------------------------------------------

func _table(world: World) -> void:
	var c := world.scale_pos
	_van.position = Vector3(c.x, world.ground_y(c.x, c.z), c.z)
	_van.rotation.y = world.stall_yaw
	_p("asztal_felv")
	_counter(Vector3(0, 0.86, 0), Vector3(-0.42, 0, 0.0), Vector3(0.40, 0, -0.17), Vector3(0.62, 0, 0.12), Vector3(0.22, 0, 0.0))
	_ground_things(world, Vector3(1.55, 0, 0.35), Vector3(-1.12, 0, 0.20), Vector3(-1.45, 0, -0.85), 0.35, Vector3(1.35, 0, -0.50))
	for i in _sacks.get_child_count():
		(_sacks.get_child(i) as Node3D).position = Vector3(-1.10 - 0.34 * (i % 3), 0, 0.22 + 0.36 * (i / 3) + 0.08 * (i % 2))
	_p("allvany", Vector3(-1.05, 0, 0.75)).rotation.y = -0.65
	var b := _p("allvany_izzo", Vector3(-1.05, 0, 0.75), 0.0, false)
	b.rotation.y = -0.65
	b.set_instance_shader_parameter("run", 0.0)
	_glow = [b]
	_lamp(Vector3(-0.95, 1.74, 0.58), 7.0, 2.2, Color(1.0, 0.86, 0.64), true)
	_lamp(Vector3(-0.7, 1.7, -1.9), 3.6, 0.7, Color(1.0, 0.84, 0.60), false)      # what the walls throw back on the board
	_wall(world, Vector3(0, 0.43, 0), Vector3(1.76, 0.86, 0.62))

# --- the man -------------------------------------------------------------------------------------------

func _person(world: World) -> void:
	npc = CharRig.new()
	npc.rests = true
	_van.add_child(npc)
	npc.build()
	npc.set_look(_his_look())
	npc.play("idle")
	if world.buyer_style == "van":
		# he stands low behind the counter, his hands on it; what he stands on nobody sees
		npc.position = Vector3(-0.36, 0.30, -0.475)
		npc.arms.counter = [Vector3(-0.215, 0.622, -0.235), Vector3(0.205, 0.622, -0.225)]
	else:
		npc.position = Vector3(0.10, 0, 0.62)
		npc.arms.counter = [Vector3(-0.20, 0.880, -0.27), Vector3(0.20, 0.880, -0.27)]

func _his_look() -> Dictionary:
	var l := CharRig.default_look()
	for q in [["hat", "sapka"], ["hat_color", "2f3f2a"], ["top", "ing"], ["top_color", "c53a2f"], ["bottom", "kertesz"], ["bottom_color", "3d6fb6"], ["fh", "bajusz"], ["hair", "kopasz"],
			["hair_color", "8c8c88"], ["brows", "vastag"], ["nose", "krumpli"], ["eyes", "almos"], ["skin", "d49a73"], ["feet", "gumicsizma"], ["feet_color", "2b2b30"]]:
		l[q[0]] = q[1]
	return l

func start_radio() -> void:
	if radio.playing:
		return
	var path := "res://assets/music/radio.ogg"
	if ResourceLoader.exists(path):
		var s = load(path)
		if s is AudioStreamOggVorbis:
			s.loop = true
		radio.stream = s
		Game.swell(radio)

## What W-SLOW reads out: the music steps back, the station's own few notes, then the words, over the radio on the
## counter. `answer`: what he has to say to that.
func on_air(words: String, answer := "") -> void:
	if _van == null:
		return
	if _news == null:
		_news = ValleyWorks._voice(_van, radio.position + Vector3(0, 0.30, 0))
	Game.play_at("radio_szignal", radio.global_position, self, -7.0)
	var secs := maxf(5.0, 2.4 + words.length() * 0.045)
	var tw := create_tween()
	tw.tween_property(radio, "volume_db", -36.0, 0.5)
	tw.tween_interval(1.5)
	tw.tween_callback(func(): _news.say(words))
	tw.tween_interval(secs)
	tw.tween_property(radio, "volume_db", -14.0, 1.5)
	if answer != "":
		tw.parallel().tween_callback(func():
			if said_nothing():
				say(answer))

func said_nothing() -> bool:
	return _speech == null or _speech.lasts() <= 0.0

## How dark it is decides whether the lights are on.
func set_night(n: float) -> void:
	_night = n

## A line from the buyer, floating over his head for a few seconds; he says it, too.
func say(text: String) -> void:
	if npc == null:
		return
	if _speech == null:
		_speech = Speech.on(npc)
	_speech.say(text)

func said() -> String:
	return _speech.text if _speech else ""

func speech() -> Speech:
	if npc and _speech == null:
		_speech = Speech.on(npc)
	return _speech

## Only his voice, without the words over his head (they are written somewhere else).
func bare(on: bool) -> void:
	if speech():
		_speech.bare_voice = on

## Tonight's price, chalked on the board.
func set_price(price: int) -> void:
	if _price_lbl:
		_price_lbl.text = Game.fmt_price(price)

## The night of the festival: the suitcase stands open on the counter, for everybody to see.
func fest(on: bool) -> void:
	if _things == null:
		return
	_things.visible = not on
	if on and _case == null:
		_case = Gear.part("borond", _case_at, Gear.KIS)
		_case.rotation.y = PI + 0.05
		_van.add_child(_case)
		_calls = _rng.randi() % 5
	if _case:
		_case.visible = on

## Somebody has the golden snail in their hand, at `at` (INF: nobody has). He has something to say to them.
func tempt(dt: float, at: Vector3, selling: bool) -> void:
	_call_t -= dt
	if npc == null or at == Vector3.INF:
		_sold_to = false
		return
	if selling != _sold_to:
		_sold_to = selling
		if selling:
			say(Game.t("q_deal"))
			_call_t = 7.0
	elif not selling and _call_t <= 0.0 and at.distance_to(npc.global_position) < 15.0:
		_calls += 1
		say(Game.t("q_fest_%d" % (_calls % 5 + 1)))
		npc.play("wave", 0.2)
		_call_t = 9.0

## One of them goes with somebody. (There is always another one in the van.)
func lend() -> void:
	_wide = 1.0
	if npc:
		npc.play("wave", 0.15)
	if _loan and _loan.get_child_count() > 3:
		for i in range(2, 0, -1):
			var b := _loan.get_child(i) as Node3D
			if b.has_meta("id") and b.visible:
				b.visible = false
				return

## Somebody sold their snails: onto the scale with them, the drawer flies open, the big snail winks.
func on_sold(kg := 3.0) -> void:
	_kg = clampf(kg, 0.25, 8.3)
	_weigh = 0.0
	_blink[1] = -0.5
	if npc:
		npc.play("wave", 0.15)
	_sack_n += 1
	if _sacks and _sack_n % 2 == 0 and _sack_n / 2 < _sacks.get_child_count():
		(_sacks.get_child(_sack_n / 2) as Node3D).visible = true

# --- what moves ----------------------------------------------------------------------------------------

func _exit_tree() -> void:
	for r in _roofs:
		if is_instance_valid(r):
			(r as Node).queue_free()
	_roofs.clear()

func _process(dt: float) -> void:
	_t += dt
	if _van == null:
		return
	_bulbs(dt)
	_scale(dt)
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(_van.global_position) > 3600.0:
		return
	if _gizi:
		# once round the jar in a minute and a half; she is in no hurry
		var a := _t * TAU / 90.0
		_gizi.position = _gizi_at + Vector3(cos(a), 0, sin(a)) * 0.055
		_gizi.rotation.y = -a + PI
	_snail_looks(dt, cam)
	if npc:
		var to := npc.global_transform.affine_inverse() * heed.global_position if is_instance_valid(heed) else Vector3(0, 0, -1)
		npc.turn = lerpf(npc.turn, clampf(atan2(-to.x, -to.z), -CharRig.TURN, CharRig.TURN), minf(1.0, dt * 5.0))

func _bulbs(dt: float) -> void:
	var want := 1.0 if _night > 0.18 else 0.0
	if _on == want and _lit == _on:
		return
	_on = move_toward(_on, want, dt * 0.8)
	# old wiring: it comes on in fits
	_lit = _on
	if _on > 0.0 and _on < 1.0:
		_lit = 0.0 if fposmod(sin(floorf(_t * 14.0) * 91.7) * 437.5, 1.0) > _on * 1.15 else _on
	for l in _lights:
		(l[0] as Light3D).visible = _lit > 0.01
		(l[0] as Light3D).light_energy = float(l[1]) * _lit
	for g in _glow:
		(g as GeometryInstance3D).set_instance_shader_parameter("lit", _lit)
	if _sign:
		_sign.set_shader_parameter("glow_k", 0.42 * _lit)

func _scale(dt: float) -> void:
	if _needle == null:
		return
	_weigh += dt
	var k := 0.0
	if _weigh < 4.2:
		# it swings past the weight and settles; then the sack is lifted off again
		k = 1.0 - exp(-5.0 * _weigh) * cos(_weigh * 13.0) if _weigh < 3.2 else exp(-7.0 * (_weigh - 3.2)) * cos((_weigh - 3.2) * 15.0)
	_needle.rotation.z = deg_to_rad(330.0) * _kg / 8.0 * k
	_pan.position.y = _pan_y - 0.014 * clampf(_kg / 6.0, 0.2, 1.0) * k
	_load.visible = _weigh < 3.2
	_load.scale = Vector3.ONE * lerpf(0.55, 0.92, clampf(_kg / 5.0, 0.0, 1.0))
	_drawer.position.z = 0.115 * smoothstep(1.1, 1.25, _weigh) * (1.0 - smoothstep(3.4, 3.9, _weigh))

func _snail_looks(dt: float, cam: Camera3D) -> void:
	if _eyes.is_empty():
		return
	_look_t -= dt
	var mid: Vector3 = _van.global_transform * ((EYES[0] + EYES[1]) * 0.5)
	if _look_t <= 0.0:
		_look_t = _rng.randf_range(0.6, 2.8)
		# mostly at whoever is nearest, now and then somewhere else, as if it had only been looking round
		if mid.distance_to(cam.global_position) < 26.0 and _rng.randf() < 0.75:
			_look_t = 0.0
			var d := (_van.global_basis.inverse() * (cam.global_position - mid)).normalized()
			_look_to = Vector2(atan2(-d.z, d.x), atan2(d.y, Vector2(d.x, d.z).length()))
			if absf(_look_to.x) > 1.9:
				_look_to.x = 0.0
			if _rng.randf() < dt * 0.12:
				_look_t = 1.4
				_look_to = Vector2(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.2, 0.3))
		else:
			_look_to = Vector2(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.45, 0.30))
	_look_to = Vector2(clampf(_look_to.x, -0.82, 0.82), clampf(_look_to.y, -0.52, 0.34))
	_look = _look.lerp(_look_to, 1.0 - exp(-5.0 * dt))
	_wide = maxf(0.0, _wide - dt * 0.3)
	_blink_t -= dt
	if _blink_t <= 0.0:
		_blink_t = _rng.randf_range(2.5, 7.0)
		_blink[0] = 0.0
		if _rng.randf() < 0.8:
			_blink[1] = 0.0
	for i in 2:
		_blink[i] += dt
	_aim_eyes()

func _aim_eyes() -> void:
	for i in _eyes.size():
		_eyes[i].rotation = Vector3(0, _look.x * (1.0 if i == 0 else 0.94), _look.y)
		var b: float = _blink[i]
		var shut := smoothstep(0.0, 0.09, b) * (1.0 - smoothstep(0.15, 0.34, b)) if b < 1.0 else 0.0
		if b < 0.0:
			shut = 1.0                         # a wink is held
		var open := lerpf(float(LIDS[i]) + _look.y * 0.55, 0.95, _wide)
		_lids[i].rotation = Vector3(0, LID_YAW[i], lerpf(open, -0.63, shut))
