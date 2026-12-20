class_name Buyer
extends Node3D
## The snail buyer's pitch on the gravel by the road: an old van with a hand-painted sign,
## a folding table with the scale, net sacks, a work light, a radio and the buyer himself.

var npc: CharRig
var beacon: OmniLight3D
var beacon_mesh: MeshInstance3D
var work_light: SpotLight3D
var radio: AudioStreamPlayer3D
var scale_dial: Node3D
var _t := 0.0
var _weigh := 0.0
var _sacks: Node3D
var _sack_n := 0

func build(world: World) -> void:
	position = Vector3(0, 0, 0)
	if world.buyer_style == "none":
		# the base: nobody buys here, but the radio is still there to be switched off
		radio = AudioStreamPlayer3D.new()
		add_child(radio)
		return
	var gy := world.ground_y(world.van_pos.x, world.van_pos.z)
	if world.buyer_style == "van":
		_van(world)
	_table(world)
	_light(world)
	npc = CharRig.new()
	var p := world.scale_pos + Vector3(0.1, 0, 0.95)
	npc.position = Vector3(p.x, world.ground_y(p.x, p.z), p.z)
	npc.rotation.y = 0.0
	add_child(npc)
	npc.build()
	var look := CharRig.default_look()
	look.hat = "sapka"
	look.hat_color = "2f3f2a"
	look.top = "melleny"
	look.top_color = "e2672b"
	look.bottom = "kertesz"
	look.bottom_color = "3d6fb6"
	look.fh = "bajusz"
	look.hair = "kopasz"
	look.hair_color = "8c8c88"
	look.brows = "vastag"
	look.nose = "krumpli"
	look.eyes = "almos"
	look.skin = "d49a73"
	look.feet = "gumicsizma"
	look.feet_color = "2b2b30"
	npc.set_look(look)
	npc.set_name_tag(Game.t("van"))
	npc.play("idle")
	_t = gy

func _mat(c: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	return MeshLib.std(c, rough, metal)

func _van(world: World) -> void:
	var van := Node3D.new()
	var p := world.van_pos
	van.position = Vector3(p.x, world.ground_y(p.x, p.z) + 0.02, p.z)
	add_child(van)
	var paint := _mat(Color(0.86, 0.84, 0.76), 0.45, 0.1)
	var stripe := _mat(Color(0.18, 0.46, 0.44), 0.5, 0.1)
	var rust := _mat(Color(0.42, 0.22, 0.12), 0.9)
	var glass := _mat(Color(0.05, 0.07, 0.08), 0.08, 0.3)
	var rubber := _mat(Color(0.06, 0.06, 0.06), 0.85)
	var chrome := _mat(Color(0.75, 0.76, 0.78), 0.25, 0.9)
	# cargo box and cab, front towards +x
	van.add_child(MeshLib.box(Vector3(3.2, 1.7, 1.9), paint, Vector3(-0.55, 1.35, 0)))
	van.add_child(MeshLib.box(Vector3(1.35, 1.25, 1.86), paint, Vector3(1.7, 1.12, 0)))
	van.add_child(MeshLib.box(Vector3(0.9, 0.5, 1.8), paint, Vector3(1.95, 0.72, 0), Vector3(0, 0, 0.0)))
	van.add_child(MeshLib.box(Vector3(0.05, 0.55, 1.6), glass, Vector3(2.38, 1.45, 0), Vector3(0, 0, 0.35)))
	for s in [-1.0, 1.0]:
		van.add_child(MeshLib.box(Vector3(0.8, 0.5, 0.02), glass, Vector3(1.75, 1.45, 0.935 * s)))
		van.add_child(MeshLib.box(Vector3(4.55, 0.16, 0.02), stripe, Vector3(0.12, 0.85, 0.955 * s)))
		van.add_child(MeshLib.box(Vector3(0.5, 0.14, 0.02), rust, Vector3(-1.9, 0.62, 0.952 * s)))
		for x in [-1.35, 1.55]:
			var w := MeshLib.cyl(0.36, 0.36, 0.24, rubber, Vector3(x, 0.36, 0.86 * s), Vector3(PI / 2, 0, 0), 18)
			van.add_child(w)
			van.add_child(MeshLib.cyl(0.18, 0.18, 0.25, chrome, Vector3(x, 0.36, 0.865 * s), Vector3(PI / 2, 0, 0), 12))
	# headlights, bumpers
	for z in [-0.65, 0.65]:
		van.add_child(MeshLib.cyl(0.12, 0.12, 0.05, MeshLib.std(Color(1, 0.95, 0.8), 0.2, 0.0, Color(1.0, 0.9, 0.7), 2.0), Vector3(2.42, 0.78, z), Vector3(0, 0, PI / 2), 14))
		van.add_child(MeshLib.box(Vector3(0.05, 0.12, 0.2), MeshLib.std(Color(0.6, 0.05, 0.03), 0.3, 0.0, Color(0.8, 0.05, 0.02), 1.2), Vector3(-2.16, 0.85, z)))
	van.add_child(MeshLib.box(Vector3(0.12, 0.14, 1.95), chrome, Vector3(2.45, 0.45, 0)))
	van.add_child(MeshLib.box(Vector3(0.12, 0.14, 1.95), rubber, Vector3(-2.2, 0.45, 0)))
	# the open sliding door faces the field (-z) and shows crates inside
	van.add_child(MeshLib.box(Vector3(1.2, 1.5, 0.02), _mat(Color(0.12, 0.1, 0.08), 0.9), Vector3(-0.2, 1.25, -0.952)))
	for i in 3:
		van.add_child(MeshLib.box(Vector3(0.5, 0.28, 0.36), _mat(Color(0.2, 0.42, 0.62), 0.6), Vector3(-0.45 + i * 0.05, 0.75 + i * 0.29, -0.6)))
	# roof rack with a ladder and the orange beacon
	van.add_child(MeshLib.box(Vector3(2.6, 0.05, 1.5), chrome, Vector3(-0.5, 2.26, 0)))
	beacon_mesh = MeshLib.cyl(0.09, 0.11, 0.14, MeshLib.std(Color(1.0, 0.5, 0.1), 0.3, 0.0, Color(1.0, 0.45, 0.05), 0.5), Vector3(1.6, 1.82, 0), Vector3.ZERO, 12)
	van.add_child(beacon_mesh)
	beacon = OmniLight3D.new()
	beacon.position = Vector3(1.6, 2.0, 0)
	beacon.light_color = Color(1.0, 0.55, 0.15)
	beacon.omni_range = 9.0
	beacon.light_energy = 0.0
	van.add_child(beacon)
	# hand-painted sign on both sides
	for s in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = "CSIGA\nFELVÁSÁRLÁS"
		l.font = load("res://assets/fonts/Fredoka.ttf")
		l.font_size = 96
		l.pixel_size = 0.0042
		l.modulate = Color(0.55, 0.12, 0.08)
		l.outline_size = 0
		l.line_spacing = -18
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(-0.55, 1.55, 0.962 * s)
		l.rotation.y = 0.0 if s > 0 else PI
		van.add_child(l)
		var l2 := Label3D.new()
		l2.text = Game.t("van_phone")
		l2.font = load("res://assets/fonts/Nunito.ttf")
		l2.font_size = 48
		l2.pixel_size = 0.0035
		l2.modulate = Color(0.12, 0.25, 0.25)
		l2.outline_size = 0
		l2.shaded = true
		l2.position = Vector3(-0.55, 1.02, 0.962 * s)
		l2.rotation.y = 0.0 if s > 0 else PI
		van.add_child(l2)
	MeshLib.static_box(self, Vector3(4.7, 2.2, 2.0), van.position + Vector3(0.1, 1.1, 0))

func _table(world: World) -> void:
	var p := world.scale_pos
	var t := Node3D.new()
	t.position = Vector3(p.x, world.ground_y(p.x, p.z), p.z)
	add_child(t)
	var top := _mat(Color(0.88, 0.86, 0.8), 0.5)
	var leg := _mat(Color(0.55, 0.56, 0.58), 0.4, 0.8)
	t.add_child(MeshLib.box(Vector3(1.5, 0.04, 0.7), top, Vector3(0, 0.76, 0)))
	for x in [-0.68, 0.68]:
		for z in [-0.3, 0.3]:
			t.add_child(MeshLib.cyl(0.015, 0.015, 0.76, leg, Vector3(x, 0.38, z)))
	# platform scale with a round dial
	var sc := Node3D.new()
	sc.position = Vector3(-0.25, 0.78, 0)
	t.add_child(sc)
	sc.add_child(MeshLib.box(Vector3(0.42, 0.06, 0.36), _mat(Color(0.2, 0.36, 0.55), 0.4, 0.2), Vector3(0, 0.03, 0)))
	sc.add_child(MeshLib.box(Vector3(0.4, 0.015, 0.34), _mat(Color(0.75, 0.76, 0.78), 0.25, 0.9), Vector3(0, 0.07, 0)))
	sc.add_child(MeshLib.cyl(0.03, 0.04, 0.22, _mat(Color(0.2, 0.36, 0.55), 0.4, 0.2), Vector3(0, 0.15, 0.17)))
	var dial := MeshLib.cyl(0.11, 0.11, 0.05, _mat(Color(0.95, 0.94, 0.9), 0.3), Vector3(0, 0.33, 0.17), Vector3(PI / 2, 0, 0), 24)
	sc.add_child(dial)
	scale_dial = Node3D.new()
	scale_dial.position = Vector3(0, 0.33, 0.14)
	sc.add_child(scale_dial)
	scale_dial.add_child(MeshLib.box(Vector3(0.006, 0.09, 0.004), _mat(Color(0.8, 0.1, 0.05), 0.4), Vector3(0, 0.04, 0)))
	# a crate on the scale, net sacks of snails and a thermos
	sc.add_child(MeshLib.box(Vector3(0.34, 0.14, 0.28), _mat(Color(0.25, 0.48, 0.32), 0.6), Vector3(0, 0.15, -0.02)))
	t.add_child(MeshLib.cyl(0.045, 0.045, 0.28, _mat(Color(0.7, 0.12, 0.1), 0.35, 0.4), Vector3(0.5, 0.92, -0.15)))
	_sacks = Node3D.new()
	_sacks.position = Vector3(1.25, 0, 0.55)
	t.add_child(_sacks)
	for i in 3:
		_add_sack()
	MeshLib.static_box(self, Vector3(1.5, 0.8, 0.7), t.position + Vector3(0, 0.4, 0))

## A red net sack full of snails, stacked by the table.
func _add_sack() -> void:
	var i := _sack_n
	_sack_n += 1
	if i > 14:
		return
	var s := MeshLib.sphere(0.2, _mat(Color(0.62, 0.16, 0.1), 0.8), Vector3.ZERO, 12)
	s.scale = Vector3(1.0, 0.75, 0.85)
	s.position = Vector3((i % 5) * 0.34 - 0.2, 0.15 + (i / 5) * 0.27, (i % 2) * 0.12)
	s.rotation.y = i * 1.3
	_sacks.add_child(s)
	var inner := MeshLib.sphere(0.185, _mat(Color(0.33, 0.22, 0.13), 0.35), Vector3.ZERO, 10)
	s.add_child(inner)

func _light(world: World) -> void:
	var p := world.scale_pos + Vector3(-1.4, 0, 0.6)
	var stand := Node3D.new()
	stand.position = Vector3(p.x, world.ground_y(p.x, p.z), p.z)
	add_child(stand)
	var metal := _mat(Color(0.2, 0.2, 0.22), 0.5, 0.6)
	for a in 3:
		var ang := TAU * a / 3.0
		stand.add_child(MeshLib.cyl(0.012, 0.012, 1.1, metal, Vector3(cos(ang) * 0.22, 0.5, sin(ang) * 0.22), Vector3(sin(ang) * 0.2, 0, -cos(ang) * 0.2)))
	stand.add_child(MeshLib.cyl(0.015, 0.015, 0.9, metal, Vector3(0, 1.4, 0)))
	var head := MeshLib.box(Vector3(0.28, 0.22, 0.1), _mat(Color(0.95, 0.75, 0.1), 0.4), Vector3(0, 1.9, 0), Vector3(-0.45, 0.6, 0))
	stand.add_child(head)
	stand.add_child(MeshLib.box(Vector3(0.24, 0.18, 0.02), MeshLib.std(Color(1, 1, 0.95), 0.2, 0.0, Color(1.0, 0.92, 0.75), 6.0), Vector3(0.03, 1.88, -0.055), Vector3(-0.45, 0.6, 0)))
	work_light = SpotLight3D.new()
	work_light.position = Vector3(0, 1.9, -0.06)
	work_light.look_at_from_position(work_light.position, Vector3(1.4, 0.4, -1.6), Vector3.UP)
	work_light.spot_angle = 55.0
	work_light.spot_range = 11.0
	work_light.spot_attenuation = 1.1
	work_light.light_color = Color(1.0, 0.88, 0.68)
	work_light.light_energy = 0.0
	work_light.shadow_enabled = true
	work_light.light_volumetric_fog_energy = 1.0
	stand.add_child(work_light)
	# a small radio on the table playing quietly
	radio = AudioStreamPlayer3D.new()
	radio.position = world.scale_pos + Vector3(0.55, 0.85, 0.15)
	radio.position.y += world.ground_y(world.scale_pos.x, world.scale_pos.z)
	radio.unit_size = 2.0
	radio.max_distance = 22.0
	radio.volume_db = -14.0
	radio.bus = "Music"
	add_child(radio)
	add_child(MeshLib.box(Vector3(0.22, 0.13, 0.08), _mat(Color(0.45, 0.28, 0.16), 0.6), radio.position - Vector3(0, 0.06, 0)))

func start_radio() -> void:
	if radio.playing:
		return
	var path := "res://assets/music/radio.ogg"
	if ResourceLoader.exists(path):
		var s = load(path)
		if s is AudioStreamOggVorbis:
			s.loop = true
		radio.stream = s
		radio.play()

## How dark it is decides whether the lights are on.
func set_night(n: float) -> void:
	if work_light:
		work_light.light_energy = lerpf(0.0, 4.5, clampf(n * 1.5, 0.0, 1.0))

func on_sold() -> void:
	_weigh = 1.0
	if npc:
		npc.play("wave", 0.15)
		_add_sack()

func _process(dt: float) -> void:
	_t += dt
	if beacon:
		var on := fmod(_t, 1.1) < 0.18
		beacon.light_energy = 2.5 if on else 0.0
		(beacon_mesh.material_override as StandardMaterial3D).emission_energy_multiplier = 4.0 if on else 0.3
	_weigh = maxf(0.0, _weigh - dt * 0.5)
	if scale_dial:
		scale_dial.rotation.z = -sin(_weigh * PI) * 2.2 - _weigh * 0.6
