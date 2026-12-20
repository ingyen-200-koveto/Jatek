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
	var paint := MeshLib.tex("paint", Color(0.86, 0.84, 0.76), 0.8, 1.0, 0.1)
	var stripe := MeshLib.tex("paint", Color(0.18, 0.46, 0.44), 1.0, 1.0, 0.1)
	var rust := MeshLib.tex("rust", Color.WHITE, 2.0)
	var glass := _mat(Color(0.05, 0.07, 0.08), 0.08, 0.3)
	var rubber := MeshLib.tex("rubber", Color(0.06, 0.06, 0.06), 2.0)
	var chrome := MeshLib.tex("metal", Color(0.78, 0.79, 0.8), 3.0, 0.6, 0.9)
	var dark := MeshLib.tex("paint", Color(0.05, 0.05, 0.05), 2.0, 1.1)
	# the body from props.glb (bonnet, cab, box, arches, the open sliding door), front towards +x
	van.add_child(MeshLib.mi(MeshLib.prop("van_body"), MeshLib.tex("paint", Color(0.86, 0.84, 0.76), 0.8, 1.0, 0.1, 1.0, true), Vector3.ZERO))
	van.add_child(MeshLib.box(Vector3(0.03, 0.56, 1.6), glass, Vector3(2.35, 1.43, 0), Vector3(0, 0, 0.33)))
	van.add_child(MeshLib.box(Vector3(0.024, 0.62, 1.68), rubber, Vector3(2.343, 1.43, 0), Vector3(0, 0, 0.33)))
	for wz in [-0.4, 0.35]:
		van.add_child(MeshLib.box(Vector3(0.02, 0.02, 0.55), dark, Vector3(2.47, 1.17, wz), Vector3(0.25, 0, 0)))
	for s in [-1.0, 1.0]:
		van.add_child(MeshLib.box(Vector3(0.84, 0.54, 0.02), rubber, Vector3(1.7, 1.45, 0.959 * s)))
		van.add_child(MeshLib.box(Vector3(0.8, 0.5, 0.02), glass, Vector3(1.7, 1.45, 0.963 * s)))
		van.add_child(MeshLib.box(Vector3(4.5, 0.16, 0.012), stripe, Vector3(0.12, 0.85, 0.963 * s)))
		van.add_child(MeshLib.box(Vector3(0.5, 0.14, 0.012), rust, Vector3(-1.85, 0.62, 0.966 * s)))
		# cab door: seams, handle, mirror on its arm
		for sx in [1.08, 2.22]:
			van.add_child(MeshLib.box(Vector3(0.012, 1.1, 0.01), dark, Vector3(sx, 1.12, 0.962 * s)))
		van.add_child(MeshLib.rbox(Vector3(0.14, 0.035, 0.03), 0.012, chrome, Vector3(1.28, 1.16, 0.968 * s)))
		van.add_child(MeshLib.cyl(0.012, 0.012, 0.16, dark, Vector3(2.12, 1.38, 1.0 * s), Vector3(PI / 2, 0, 0), 6))
		van.add_child(MeshLib.rbox(Vector3(0.05, 0.22, 0.14), 0.02, dark, Vector3(2.12, 1.42, 1.1 * s)))
		van.add_child(MeshLib.box(Vector3(0.01, 0.18, 0.11), glass, Vector3(2.09, 1.42, 1.1 * s)))
		if s > 0.0:
			van.add_child(MeshLib.cyl(0.035, 0.035, 0.02, dark, Vector3(-1.6, 1.0, 0.962 * s), Vector3(PI / 2, 0, 0), 10))
		for x in [-1.35, 1.55]:
			# a dark wheel well up in the arch, and the wheel
			van.add_child(MeshLib.cyl(0.44, 0.44, 0.04, dark, Vector3(x, 0.4, 0.69 * s), Vector3(PI / 2, 0, 0), 18))
			MeshLib.wheel(van, Vector3(x, 0.36, 0.84 * s), s, 1.2, 1.15, Color(0.75, 0.76, 0.77))
		van.add_child(MeshLib.box(Vector3(0.02, 0.26, 0.2), dark, Vector3(-1.85, 0.3, 0.88 * s)))
	# the face: grille with slats, round lamps in chrome rims, indicators, bumpers and plates
	van.add_child(MeshLib.rbox(Vector3(0.04, 0.28, 0.92), 0.03, dark, Vector3(2.53, 0.8, 0)))
	for k in 4:
		van.add_child(MeshLib.box(Vector3(0.02, 0.02, 0.86), chrome, Vector3(2.55, 0.7 + k * 0.065, 0)))
	for z in [-0.68, 0.68]:
		van.add_child(MeshLib.cyl(0.115, 0.115, 0.05, MeshLib.std(Color(1, 0.95, 0.8), 0.2, 0.0, Color(1.0, 0.9, 0.7), 2.0), Vector3(2.52, 0.8, z), Vector3(0, 0, PI / 2), 16))
		var rim := TorusMesh.new()
		rim.inner_radius = 0.11
		rim.outer_radius = 0.135
		van.add_child(MeshLib.mi(rim, chrome, Vector3(2.535, 0.8, z), Vector3(0, 0, PI / 2)))
		van.add_child(MeshLib.rbox(Vector3(0.03, 0.06, 0.12), 0.015, MeshLib.std(Color(1.0, 0.55, 0.1), 0.3, 0.0, Color(1.0, 0.45, 0.05), 0.4), Vector3(2.53, 0.6, z * 1.12)))
		van.add_child(MeshLib.box(Vector3(0.05, 0.12, 0.2), MeshLib.std(Color(0.6, 0.05, 0.03), 0.3, 0.0, Color(0.8, 0.05, 0.02), 1.2), Vector3(-2.16, 0.85, z)))
		van.add_child(MeshLib.box(Vector3(0.05, 0.06, 0.2), MeshLib.std(Color(1.0, 0.55, 0.1), 0.3, 0.0, Color(1.0, 0.45, 0.05), 0.3), Vector3(-2.16, 0.72, z)))
	van.add_child(MeshLib.rbox(Vector3(0.14, 0.15, 1.98), 0.05, chrome, Vector3(2.56, 0.45, 0)))
	van.add_child(MeshLib.rbox(Vector3(0.14, 0.15, 1.98), 0.05, rubber, Vector3(-2.2, 0.45, 0)))
	for plate in [[Vector3(2.64, 0.46, 0), PI / 2], [Vector3(-2.28, 0.62, 0), -PI / 2]]:
		var pp: Vector3 = plate[0]
		van.add_child(MeshLib.box(Vector3(0.012, 0.11, 0.52), MeshLib.tex("paint", Color(0.94, 0.94, 0.9), 3.0), pp, Vector3(0, 0, 0)))
		van.add_child(MeshLib.box(Vector3(0.01, 0.11, 0.04), _mat(Color(0.1, 0.25, 0.6), 0.4), pp + Vector3(0.002 * signf(pp.x), 0, -0.235 * signf(pp.x))))
		var pl := Label3D.new()
		pl.text = "CSG-042"
		pl.font = load("res://assets/fonts/Nunito.ttf")
		pl.font_size = 40
		pl.pixel_size = 0.0018
		pl.modulate = Color(0.05, 0.05, 0.05)
		pl.outline_size = 0
		pl.shaded = true
		pl.double_sided = false
		pl.position = pp + Vector3(0.008 * signf(pp.x), 0, 0.02 * signf(pp.x))
		pl.rotation.y = plate[1]
		van.add_child(pl)
	# the back doors: the split, hinges and a handle
	van.add_child(MeshLib.box(Vector3(0.01, 1.56, 0.012), dark, Vector3(-2.155, 1.36, 0)))
	for hz in [-0.9, 0.9]:
		for hy in [0.85, 1.85]:
			van.add_child(MeshLib.box(Vector3(0.03, 0.08, 0.05), dark, Vector3(-2.16, hy, hz)))
	van.add_child(MeshLib.rbox(Vector3(0.03, 0.04, 0.16), 0.012, chrome, Vector3(-2.17, 1.25, 0.12)))
	van.add_child(MeshLib.cyl(0.03, 0.03, 0.3, _mat(Color(0.25, 0.25, 0.25), 0.5, 0.7), Vector3(-2.1, 0.32, 0.55), Vector3(0, 0, PI / 2), 8))
	# the open sliding door faces the field (-z): crates inside, a plywood floor, shelves
	var ply := MeshLib.tex("wood_planks", Color(0.55, 0.44, 0.3), 1.0, 1.0, 0.0, 0.0)
	van.add_child(MeshLib.box(Vector3(3.0, 0.02, 1.8), ply, Vector3(-0.56, 0.6, 0)))
	var blue := MeshLib.tex("paint", Color(0.2, 0.42, 0.62), 2.0, 1.3, 0.0, 0.0)
	for i in 3:
		van.add_child(MeshLib.rbox(Vector3(0.5, 0.28, 0.36), 0.02, blue, Vector3(-0.45 + i * 0.05, 0.75 + i * 0.285, -0.6), Vector3(0, i * 0.05, 0)))
	van.add_child(MeshLib.rbox(Vector3(0.5, 0.28, 0.36), 0.02, blue, Vector3(0.1, 0.75, -0.55), Vector3(0, -0.1, 0)))
	# the slid-back door and its rail
	van.add_child(MeshLib.rbox(Vector3(1.3, 1.45, 0.04), 0.03, paint, Vector3(-1.45, 1.31, -0.99)))
	van.add_child(MeshLib.box(Vector3(2.6, 0.03, 0.03), chrome, Vector3(-0.8, 2.06, -0.98)))
	for k in 3:
		var sy := 0.95 + k * 0.42
		van.add_child(MeshLib.box(Vector3(1.1, 0.025, 0.4), MeshLib.tex("wood_fine", Color(0.5, 0.4, 0.28), 1.0, 1.0, 0.0, 0.0), Vector3(-0.2, sy, 0.65)))
		for c in 2:
			van.add_child(MeshLib.rbox(Vector3(0.42, 0.2, 0.32), 0.02, blue if (k + c) % 2 == 0 else MeshLib.tex("paint", Color(0.22, 0.5, 0.32), 2.0, 1.3, 0.0, 0.0), Vector3(-0.45 + c * 0.5, sy + 0.115, 0.66)))
	# roof rack: rails, crossbars and a ladder; the orange beacon on the cab
	for rz in [-0.7, 0.7]:
		van.add_child(MeshLib.cyl(0.018, 0.018, 2.7, chrome, Vector3(-0.55, 2.3, rz), Vector3(0, 0, PI / 2), 8))
		for rx in [-1.8, 0.7]:
			van.add_child(MeshLib.box(Vector3(0.04, 0.1, 0.04), dark, Vector3(rx, 2.25, rz)))
	for k in 5:
		van.add_child(MeshLib.cyl(0.014, 0.014, 1.4, chrome, Vector3(-1.8 + k * 0.62, 2.3, 0), Vector3(PI / 2, 0, 0), 6))
	for lz in [-0.22, 0.22]:
		van.add_child(MeshLib.box(Vector3(2.3, 0.04, 0.04), MeshLib.tex("metal", Color(0.62, 0.63, 0.64), 3.0, 1.0, 0.7), Vector3(-0.55, 2.36, lz)))
	for k in 8:
		van.add_child(MeshLib.cyl(0.012, 0.012, 0.44, MeshLib.tex("metal", Color(0.62, 0.63, 0.64), 3.0, 1.0, 0.7), Vector3(-1.6 + k * 0.29, 2.36, 0), Vector3(PI / 2, 0, 0), 6))
	beacon_mesh = MeshLib.cyl(0.09, 0.11, 0.14, MeshLib.std(Color(1.0, 0.5, 0.1), 0.3, 0.0, Color(1.0, 0.45, 0.05), 0.5), Vector3(1.6, 1.82, 0), Vector3.ZERO, 12)
	van.add_child(beacon_mesh)
	beacon = OmniLight3D.new()
	beacon.position = Vector3(1.6, 2.0, 0)
	beacon.light_color = Color(1.0, 0.55, 0.15)
	beacon.omni_range = 9.0
	beacon.light_energy = 0.0
	van.add_child(beacon)
	# hand-painted sign on both sides (on the field side it's on the slid-back door, smaller)
	for s in [-1.0, 1.0]:
		var sk := 1.0 if s > 0.0 else 0.5
		var sx := -0.55 if s > 0.0 else -1.45
		var sz := 0.968 if s > 0.0 else 1.013
		var l := Label3D.new()
		l.text = "CSIGA\nFELVÁSÁRLÁS"
		l.font = load("res://assets/fonts/Fredoka.ttf")
		l.font_size = 96
		l.pixel_size = 0.0042 * sk
		l.modulate = Color(0.55, 0.12, 0.08)
		l.outline_size = 0
		l.line_spacing = -18
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(sx, 1.55 if s > 0.0 else 1.62, sz * s)
		l.rotation.y = 0.0 if s > 0 else PI
		van.add_child(l)
		var l2 := Label3D.new()
		l2.text = Game.t("van_phone")
		l2.font = load("res://assets/fonts/Nunito.ttf")
		l2.font_size = 48
		l2.pixel_size = 0.0035 * sk
		l2.modulate = Color(0.12, 0.25, 0.25)
		l2.outline_size = 0
		l2.shaded = true
		l2.position = Vector3(sx, 1.02 if s > 0.0 else 1.2, sz * s)
		l2.rotation.y = 0.0 if s > 0 else PI
		van.add_child(l2)
	MeshLib.static_box(self, Vector3(4.7, 2.2, 2.0), van.position + Vector3(0.1, 1.1, 0))

func _table(world: World) -> void:
	var p := world.scale_pos
	var t := Node3D.new()
	t.position = Vector3(p.x, world.ground_y(p.x, p.z), p.z)
	add_child(t)
	var top := MeshLib.tex("paint", Color(0.88, 0.86, 0.8), 2.0)
	var leg := MeshLib.tex("metal", Color(0.55, 0.56, 0.58), 4.0, 1.0, 0.8)
	t.add_child(MeshLib.box(Vector3(1.5, 0.04, 0.7), top, Vector3(0, 0.76, 0)))
	# a red and white checked oilcloth hanging over the edges
	var cloth := StandardMaterial3D.new()
	cloth.albedo_texture = _check_tex()
	cloth.uv1_scale = Vector3(5, 2.5, 1)
	cloth.roughness = 0.35
	var cover := PlaneMesh.new()
	cover.size = Vector2(1.56, 0.76)
	t.add_child(MeshLib.mi(cover, cloth, Vector3(0, 0.782, 0)))
	for sz in [-1.0, 1.0]:
		t.add_child(MeshLib.box(Vector3(1.56, 0.12, 0.006), cloth, Vector3(0, 0.73, sz * 0.381)))
	for sx in [-1.0, 1.0]:
		t.add_child(MeshLib.box(Vector3(0.006, 0.12, 0.76), cloth, Vector3(sx * 0.781, 0.73, 0)))
	# the ledger, open, with a pencil; a tin cash box; a mug
	var page := _mat(Color(0.93, 0.9, 0.8), 0.9)
	for sd in [-1.0, 1.0]:
		t.add_child(MeshLib.box(Vector3(0.16, 0.012, 0.22), page, Vector3(0.18 + sd * 0.082, 0.797, 0.12), Vector3(0, -0.15, sd * 0.05)))
	t.add_child(MeshLib.box(Vector3(0.34, 0.008, 0.23), _mat(Color(0.18, 0.22, 0.35), 0.7), Vector3(0.18, 0.791, 0.12), Vector3(0, -0.15, 0)))
	for li in 6:
		t.add_child(MeshLib.box(Vector3(0.11, 0.002, 0.005), _mat(Color(0.3, 0.32, 0.45), 0.9), Vector3(0.26, 0.806, 0.05 + li * 0.028), Vector3(0, -0.15, 0)))
	t.add_child(MeshLib.cyl(0.005, 0.005, 0.16, _mat(Color(0.9, 0.75, 0.2), 0.5), Vector3(0.35, 0.8, 0.25), Vector3(PI / 2, 0.5, 0), 6))
	var tin := MeshLib.tex("paint", Color(0.3, 0.42, 0.36), 4.0, 0.8, 0.5)
	t.add_child(MeshLib.rbox(Vector3(0.26, 0.09, 0.18), 0.015, tin, Vector3(0.52, 0.835, 0.15)))
	t.add_child(MeshLib.box(Vector3(0.08, 0.015, 0.02), MeshLib.tex("metal", Color(0.7, 0.7, 0.7), 6.0, 0.8, 0.9), Vector3(0.52, 0.887, 0.15)))
	t.add_child(MeshLib.cyl(0.04, 0.036, 0.09, _mat(Color(0.95, 0.94, 0.9), 0.3), Vector3(0.62, 0.835, -0.2), Vector3.ZERO, 12))
	t.add_child(MeshLib.cyl(0.033, 0.033, 0.004, _mat(Color(0.25, 0.14, 0.06), 0.15), Vector3(0.62, 0.877, -0.2), Vector3.ZERO, 12))
	# a folding chair behind the table
	var chair := Node3D.new()
	chair.position = Vector3(0.3, 0, 0.75)
	chair.rotation.y = 0.25
	t.add_child(chair)
	var tube := MeshLib.tex("metal", Color(0.3, 0.31, 0.33), 4.0, 1.0, 0.8)
	var canvas := MeshLib.tex("fabric", Color(0.2, 0.36, 0.3), 4.0)
	chair.add_child(MeshLib.rbox(Vector3(0.42, 0.04, 0.38), 0.015, canvas, Vector3(0, 0.45, 0)))
	chair.add_child(MeshLib.rbox(Vector3(0.42, 0.3, 0.03), 0.015, canvas, Vector3(0, 0.75, 0.2), Vector3(-0.12, 0, 0)))
	for cx in [-0.2, 0.2]:
		chair.add_child(MeshLib.cyl(0.012, 0.012, 0.95, tube, Vector3(cx, 0.47, 0.06), Vector3(0.45, 0, 0), 6))
		chair.add_child(MeshLib.cyl(0.012, 0.012, 0.62, tube, Vector3(cx, 0.3, -0.02), Vector3(-0.5, 0, 0), 6))
	# empty snail crates stacked by the table
	var crate := MeshLib.tex("paint", Color(0.22, 0.5, 0.32), 2.0, 1.3)
	for k in 3:
		var cp := Vector3(-0.95, 0.1 + k * 0.205, -0.05 + (k % 2) * 0.03)
		t.add_child(MeshLib.rbox(Vector3(0.5, 0.2, 0.36), 0.02, crate, cp, Vector3(0, k * 0.06, 0)))
		for h in 4:
			t.add_child(MeshLib.box(Vector3(0.07, 0.05, 0.37), dark_slot(), cp + Vector3(-0.15 + h * 0.1, 0.03, 0), Vector3(0, k * 0.06, 0)))
	for x in [-0.68, 0.68]:
		for z in [-0.3, 0.3]:
			t.add_child(MeshLib.cyl(0.015, 0.015, 0.76, leg, Vector3(x, 0.38, z)))
	# platform scale with a round dial
	var sc := Node3D.new()
	sc.position = Vector3(-0.25, 0.78, 0)
	t.add_child(sc)
	sc.add_child(MeshLib.box(Vector3(0.42, 0.06, 0.36), MeshLib.tex("paint", Color(0.2, 0.36, 0.55), 3.0, 0.9, 0.2), Vector3(0, 0.03, 0)))
	sc.add_child(MeshLib.box(Vector3(0.4, 0.015, 0.34), MeshLib.tex("metal", Color(0.75, 0.76, 0.78), 4.0, 0.7, 0.9), Vector3(0, 0.07, 0)))
	sc.add_child(MeshLib.cyl(0.03, 0.04, 0.22, MeshLib.tex("paint", Color(0.2, 0.36, 0.55), 3.0, 0.9, 0.2), Vector3(0, 0.15, 0.17)))
	var dial := MeshLib.cyl(0.11, 0.11, 0.05, _mat(Color(0.95, 0.94, 0.9), 0.3), Vector3(0, 0.33, 0.17), Vector3(PI / 2, 0, 0), 24)
	sc.add_child(dial)
	for k in 12:
		var a := TAU * k / 12.0
		sc.add_child(MeshLib.box(Vector3(0.004, 0.016 if k % 3 == 0 else 0.009, 0.003), _mat(Color(0.1, 0.1, 0.1), 0.5), Vector3(sin(a) * 0.088, 0.33 + cos(a) * 0.088, 0.143), Vector3(0, 0, -a)))
	var bez := TorusMesh.new()
	bez.inner_radius = 0.105
	bez.outer_radius = 0.122
	sc.add_child(MeshLib.mi(bez, MeshLib.tex("metal", Color(0.75, 0.76, 0.78), 4.0, 0.7, 0.9), Vector3(0, 0.33, 0.165), Vector3(PI / 2, 0, 0)))
	scale_dial = Node3D.new()
	scale_dial.position = Vector3(0, 0.33, 0.14)
	sc.add_child(scale_dial)
	scale_dial.add_child(MeshLib.box(Vector3(0.006, 0.09, 0.004), _mat(Color(0.8, 0.1, 0.05), 0.4), Vector3(0, 0.04, 0)))
	# a crate on the scale, net sacks of snails and a thermos
	sc.add_child(MeshLib.box(Vector3(0.34, 0.14, 0.28), MeshLib.tex("paint", Color(0.25, 0.48, 0.32), 2.0, 1.3), Vector3(0, 0.15, -0.02)))
	t.add_child(MeshLib.cyl(0.045, 0.045, 0.28, MeshLib.tex("paint", Color(0.7, 0.12, 0.1), 4.0, 0.8, 0.4), Vector3(0.5, 0.92, -0.15)))
	_sacks = Node3D.new()
	_sacks.position = Vector3(1.25, 0, 0.55)
	t.add_child(_sacks)
	for i in 3:
		_add_sack()
	MeshLib.static_box(self, Vector3(1.5, 0.8, 0.7), t.position + Vector3(0, 0.4, 0))

func dark_slot() -> StandardMaterial3D:
	return _mat(Color(0.05, 0.12, 0.07), 0.7)

static var _check: ImageTexture

## The oilcloth pattern: red and white checks with a softer red where the threads cross.
static func _check_tex() -> ImageTexture:
	if _check:
		return _check
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	var red := Color(0.72, 0.12, 0.1)
	var white := Color(0.95, 0.93, 0.88)
	for y in 32:
		for x in 32:
			var a := (x / 16) % 2
			var b := (y / 16) % 2
			var c := white
			if a == 1 and b == 1:
				c = red
			elif a == 1 or b == 1:
				c = red.lerp(white, 0.55)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	_check = ImageTexture.create_from_image(img)
	return _check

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
