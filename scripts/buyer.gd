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
var _loan: Node3D
var _sack_n := 0
var _lantern: Node3D
var _lantern_light: OmniLight3D
var _price_lbl: Label3D
var _bubble: Label3D
var _bubble_t := 0.0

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
		# our own old estate, parked behind the van
		var car := TeamCar.new()
		add_child(car)
		car.build()
		var cp := world.car_pos
		car.position = Vector3(cp.x, world.ground_y(cp.x, cp.z) + 0.01, cp.z)
		car.rotation.y = 0.04 + world.stall_yaw
	_table(world)
	_light(world)
	if world.buyer_style == "van":
		_canopy(world)
	_chalkboard(world)
	_loan_buckets(world)
	npc = CharRig.new()
	npc.position = world.stall(0.1, 0.95)
	npc.rotation.y = world.stall_yaw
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
	van.rotation.y = world.stall_yaw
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
	_frame(van, Vector3(2.343, 1.43, 0), Vector3(0, 0, 0.33), Vector2(1.68, 0.62), rubber, true)
	for wz in [-0.4, 0.35]:
		van.add_child(MeshLib.box(Vector3(0.02, 0.02, 0.55), dark, Vector3(2.47, 1.17, wz), Vector3(0.25, 0, 0)))
	for s: float in [-1.0, 1.0]:
		_frame(van, Vector3(1.7, 1.45, 0.959 * s), Vector3.ZERO, Vector2(0.84, 0.54), rubber, false)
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
	for s: float in [-1.0, 1.0]:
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
	_van_extras(van)
	MeshLib.static_box(self, Vector3(4.7, 2.2, 2.0), van.position + Vector3(0.1, 1.1, 0).rotated(Vector3.UP, world.stall_yaw), world.stall_yaw)

## The lived-in bits: a cab you can see into, mud up the sides, a spare wheel on the back door,
## mud flaps, cargo on the roof, an aerial.
func _van_extras(van: Node3D) -> void:
	var dark := MeshLib.tex("paint", Color(0.05, 0.05, 0.05), 2.0, 1.1)
	var rubber := MeshLib.tex("rubber", Color(0.06, 0.06, 0.06), 2.0)
	var chrome := MeshLib.tex("metal", Color(0.78, 0.79, 0.8), 3.0, 0.6, 0.9)
	var seat := MeshLib.tex("fabric", Color(0.3, 0.26, 0.22), 5.0)
	# glass you can see through, a little tinted, with the cab behind it
	var see := StandardMaterial3D.new()
	see.albedo_color = Color(0.12, 0.15, 0.16, 0.45)
	see.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	see.roughness = 0.08
	see.metallic_specular = 0.9
	for c in van.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override is StandardMaterial3D:
			var m := (c as MeshInstance3D).material_override as StandardMaterial3D
			var big := c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh and ((c as MeshInstance3D).mesh as BoxMesh).size.length() > 0.5
			if m.albedo_color.is_equal_approx(Color(0.05, 0.07, 0.08)) and (c as Node3D).position.x > 1.0 and big:
				(c as MeshInstance3D).material_override = see
	var cab := Node3D.new()
	van.add_child(cab)
	cab.add_child(MeshLib.rbox(Vector3(0.36, 0.2, 1.82), 0.04, dark, Vector3(2.2, 1.12, 0)))
	# rubber mats on the floor over the wheel tunnel and down in the footwell
	var mat := MeshLib.tex("rubber", Color(0.1, 0.1, 0.09), 3.0)
	cab.add_child(MeshLib.box(Vector3(0.9, 0.012, 1.8), mat, Vector3(1.57, 0.997, 0)))
	cab.add_child(MeshLib.box(Vector3(0.38, 0.012, 1.8), mat, Vector3(2.24, 0.562, 0)))
	for z in [-0.45, 0.45]:
		cab.add_child(MeshLib.rbox(Vector3(0.5, 0.1, 0.52), 0.04, seat, Vector3(1.68, 1.06, z)))
		cab.add_child(MeshLib.rbox(Vector3(0.12, 0.46, 0.5), 0.05, seat, Vector3(1.39, 1.33, z), Vector3(0, 0, 0.16)))
		cab.add_child(MeshLib.rbox(Vector3(0.09, 0.13, 0.28), 0.035, seat, Vector3(1.34, 1.62, z), Vector3(0, 0, 0.16)))
	# the wheel on the driver's side (the left, towards the field)
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.16
	wheel.outer_radius = 0.19
	cab.add_child(MeshLib.mi(wheel, dark, Vector3(1.98, 1.26, -0.45), Vector3(0, 0, PI / 2 - 0.5)))
	cab.add_child(MeshLib.cyl(0.025, 0.025, 0.3, dark, Vector3(2.08, 1.2, -0.45), Vector3(0, 0, PI / 2 - 0.5), 8))
	# the radio's green display and two dials
	cab.add_child(MeshLib.box(Vector3(0.02, 0.04, 0.16), MeshLib.std(Color(0.3, 0.9, 0.5), 0.3, 0.0, Color(0.3, 1.0, 0.5), 1.2), Vector3(2.02, 1.12, 0.05)))
	for z in [-0.58, -0.32]:
		cab.add_child(MeshLib.cyl(0.05, 0.05, 0.02, MeshLib.std(Color(0.85, 0.82, 0.7), 0.3, 0.0, Color(1.0, 0.8, 0.5), 0.25), Vector3(2.03, 1.2, z), Vector3(0, 0, PI / 2), 12))
	# on the dash: a folded newspaper and a little paprika air freshener under the mirror
	cab.add_child(MeshLib.box(Vector3(0.22, 0.015, 0.3), MeshLib.std(Color(0.85, 0.83, 0.76), 0.9), Vector3(2.2, 1.23, 0.5), Vector3(0, 0.3, 0)))
	cab.add_child(MeshLib.rbox(Vector3(0.03, 0.06, 0.2), 0.015, dark, Vector3(2.3, 1.68, 0.0)))
	cab.add_child(MeshLib.cyl(0.002, 0.002, 0.14, MeshLib.std(Color(0.9, 0.9, 0.85), 0.8), Vector3(2.26, 1.58, 0.0), Vector3.ZERO, 4))
	var pap := MeshLib.sphere(0.03, MeshLib.std(Color(0.8, 0.08, 0.04), 0.35), Vector3(2.26, 1.48, 0.0), 10)
	pap.scale = Vector3(0.8, 1.6, 0.8)
	cab.add_child(pap)
	cab.add_child(MeshLib.cyl(0.006, 0.012, 0.03, MeshLib.std(Color(0.2, 0.45, 0.15), 0.6), Vector3(2.26, 1.535, 0.0), Vector3.ZERO, 6))
	# a thermos on the passenger seat
	cab.add_child(MeshLib.cyl(0.045, 0.045, 0.3, MeshLib.std(Color(0.2, 0.36, 0.6), 0.35, 0.3), Vector3(1.7, 1.15, 0.5), Vector3(0, 0, 1.2), 12))
	# spare wheel on the back door, in a canvas cover with the snail on it
	var spare := Node3D.new()
	spare.position = Vector3(-2.3, 1.25, -0.45)
	van.add_child(spare)
	spare.add_child(MeshLib.mi(MeshLib.prop("tyre"), MeshLib.tex("rubber", Color(0.08, 0.08, 0.08), 3.0, 1.0, 0.0, 1.0, true), Vector3.ZERO, Vector3(0, 0, PI / 2)))
	var cover := MeshLib.cyl(0.25, 0.25, 0.03, MeshLib.tex("fabric", Color(0.75, 0.33, 0.12), 4.0), Vector3(-0.09, 0, 0), Vector3(0, 0, PI / 2), 24)
	spare.add_child(cover)
	var logo := Label3D.new()
	logo.text = "@"
	logo.font = load("res://assets/fonts/Fredoka.ttf")
	logo.font_size = 160
	logo.pixel_size = 0.0022
	logo.modulate = Color(0.95, 0.88, 0.7)
	logo.outline_size = 0
	logo.shaded = true
	logo.double_sided = false
	logo.position = Vector3(-0.11, 0.0, 0)
	logo.rotation.y = -PI / 2
	spare.add_child(logo)
	spare.add_child(MeshLib.box(Vector3(0.08, 0.05, 0.05), dark, Vector3(0.05, 0.0, 0)))
	# mud flaps, and mud thrown up from the tracks
	for s: float in [-1.0, 1.0]:
		for x in [-1.35, 1.55]:
			van.add_child(MeshLib.box(Vector3(0.015, 0.24, 0.2), rubber, Vector3(x - 0.5, 0.3, s * 0.86)))
		van.add_child(TeamCar.mud_decal(Vector3(0.15, 0.5, s * 0.95), Vector3(4.8, 0.7, 0.3), 21 + int(s)))
	van.add_child(TeamCar.mud_decal(Vector3(-2.2, 0.55, 0), Vector3(0.3, 0.7, 2.0), 25, true))
	# on the roof: a rolled tarp and two empty crates under a strap
	var tarp := MeshLib.cyl(0.13, 0.13, 1.3, MeshLib.tex("fabric", Color(0.24, 0.32, 0.22), 4.0), Vector3(-1.2, 2.5, 0), Vector3(PI / 2, 0, 0), 14)
	van.add_child(tarp)
	for k in 2:
		van.add_child(MeshLib.rbox(Vector3(0.5, 0.22, 0.38), 0.02, MeshLib.tex("paint", Color(0.22, 0.5, 0.32) if k == 0 else Color(0.2, 0.42, 0.62), 2.0, 1.3), Vector3(-0.2 + k * 0.56, 2.5, 0.1 - k * 0.15), Vector3(0, k * 0.1 - 0.05, 0)))
	van.add_child(MeshLib.box(Vector3(1.5, 0.008, 0.035), MeshLib.tex("fabric", Color(0.8, 0.3, 0.1), 6.0), Vector3(-0.6, 2.63, 0.0)))
	# the aerial on the wing
	van.add_child(MeshLib.cyl(0.003, 0.004, 0.9, chrome, Vector3(2.0, 1.6, 0.92), Vector3(0, 0, -0.2), 4))

## A rubber window surround: four strips round an opening of `sz` (width, height). `across` = the
## window faces x (the windscreen), else z (a door window).
func _frame(parent: Node3D, pos: Vector3, rot: Vector3, sz: Vector2, mat: Material, across: bool) -> void:
	var f := Node3D.new()
	f.position = pos
	f.rotation = rot
	parent.add_child(f)
	var t := 0.04
	if across:
		for y in [-1.0, 1.0]:
			f.add_child(MeshLib.box(Vector3(0.024, t, sz.x), mat, Vector3(0, y * (sz.y - t) * 0.5, 0)))
		for z in [-1.0, 1.0]:
			f.add_child(MeshLib.box(Vector3(0.024, sz.y, t), mat, Vector3(0, 0, z * (sz.x - t) * 0.5)))
	else:
		for y in [-1.0, 1.0]:
			f.add_child(MeshLib.box(Vector3(sz.x, t, 0.02), mat, Vector3(0, y * (sz.y - t) * 0.5, 0)))
		for x in [-1.0, 1.0]:
			f.add_child(MeshLib.box(Vector3(t, sz.y, 0.02), mat, Vector3(x * (sz.x - t) * 0.5, 0, 0)))

func _table(world: World) -> void:
	var t := Node3D.new()
	t.position = world.stall(0, 0)
	t.rotation.y = world.stall_yaw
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
	MeshLib.static_box(self, Vector3(1.5, 0.8, 0.7), t.position + Vector3(0, 0.4, 0), world.stall_yaw)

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
	var stand := Node3D.new()
	stand.position = world.stall(-1.4, 0.6)
	stand.rotation.y = world.stall_yaw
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
	radio.position = world.stall(0.55, 0.15)
	radio.position.y = world.stall(0, 0).y + 0.85
	radio.unit_size = 2.0
	radio.max_distance = 22.0
	radio.volume_db = -14.0
	radio.bus = "Music"
	add_child(radio)
	add_child(MeshLib.box(Vector3(0.22, 0.13, 0.08), _mat(Color(0.45, 0.28, 0.16), 0.6), radio.position - Vector3(0, 0.06, 0), Vector3(0, world.stall_yaw, 0)))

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
	if _lantern_light:
		_lantern_light.light_energy = lerpf(0.15, 1.1, clampf(n * 1.5, 0.0, 1.0))

## A line from the buyer, floating over his head for a few seconds.
func say(text: String) -> void:
	if npc == null:
		return
	if _bubble == null:
		_bubble = Label3D.new()
		_bubble.font = load("res://assets/fonts/Nunito.ttf")
		_bubble.font_size = 40
		_bubble.pixel_size = 0.0028
		_bubble.outline_size = 14
		_bubble.outline_modulate = Color(0.08, 0.06, 0.05, 0.9)
		_bubble.modulate = Color(1.0, 0.96, 0.88)
		_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bubble.no_depth_test = true
		_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_bubble.width = 720
		_bubble.fixed_size = false
		_bubble.position = Vector3(0, 2.25, 0)
		npc.add_child(_bubble)
	_bubble.text = "„" + text + "”" if Game.settings.lang == "hu" else "\u201c" + text + "\u201d"
	_bubble_t = 4.5
	_bubble.visible = true

## Tonight's price, chalked on the board.
func set_price(price: int) -> void:
	if _price_lbl:
		_price_lbl.text = Game.fmt_money(price) + " / kg"

# --- the stall: a striped canopy over the table, a lantern, a chalk board -------------------------

static var _stripes: ImageTexture

static func _stripe_tex() -> ImageTexture:
	if _stripes:
		return _stripes
	var img := Image.create(64, 4, false, Image.FORMAT_RGB8)
	for x in 64:
		var on := (x / 8) % 2 == 0
		var c := Color(0.2, 0.42, 0.3) if on else Color(0.93, 0.89, 0.78)
		for y in 4:
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	_stripes = ImageTexture.create_from_image(img)
	return _stripes

func _canopy(world: World) -> void:
	var root := Node3D.new()
	root.position = world.stall(0, 0)
	root.rotation.y = world.stall_yaw
	add_child(root)
	var x0 := -1.1
	var x1 := 1.1
	var z0 := -0.7          # the front, towards the pickers
	var z1 := 1.15          # the back, by the van
	var h0 := 2.12
	var h1 := 2.32
	# no rain under the canvas
	var dry := GPUParticlesCollisionBox3D.new()
	dry.size = Vector3(x1 - x0 + 0.2, h0 - 0.05, z1 - z0 + 0.2)
	dry.position = Vector3(0, dry.size.y * 0.5, (z0 + z1) * 0.5)
	root.add_child(dry)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_texture = _stripe_tex()
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.roughness = 0.85
	cloth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# the roof: a canvas that sags a little between the poles
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 14
	var nv := 8
	var at := func(u: float, v: float) -> Vector3:
		var y := lerpf(h0, h1, v) - 0.07 * sin(PI * u) * sin(PI * v)
		return Vector3(lerpf(x0, x1, u), y, lerpf(z0, z1, v))
	for i in nu:
		for j in nv:
			var u0 := i / float(nu)
			var u1 := (i + 1) / float(nu)
			var v0 := j / float(nv)
			var v1 := (j + 1) / float(nv)
			var q: Array = [[u0, v0], [u1, v0], [u1, v1], [u0, v1]]
			for k in [0, 1, 2, 0, 2, 3]:
				var uv: Array = q[k]
				st.set_uv(Vector2(uv[0] * 2.0, uv[1]))
				st.add_vertex(at.call(uv[0], uv[1]))
	st.generate_normals()
	root.add_child(MeshLib.mi(st.commit(), cloth))
	# scalloped valances on the front and the two sides
	var edges := [[Vector3(x0, h0, z0), Vector3(x1, h0, z0), 2.0], [Vector3(x0, h0, z0), Vector3(x0, h1, z1), 1.0], [Vector3(x1, h0, z0), Vector3(x1, h1, z1), 1.0]]
	for e in edges:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var reps: float = e[2]
		var vs := SurfaceTool.new()
		vs.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 48
		for i in n:
			var t0 := i / float(n)
			var t1 := (i + 1) / float(n)
			var pa := a.lerp(b, t0)
			var pb := a.lerp(b, t1)
			var da := 0.13 + 0.06 * absf(sin(t0 * PI * 8.0 * reps))
			var db := 0.13 + 0.06 * absf(sin(t1 * PI * 8.0 * reps))
			var quad := [[pa, Vector2(t0 * reps * 2.0, 0)], [pb, Vector2(t1 * reps * 2.0, 0)], [pb - Vector3(0, db, 0), Vector2(t1 * reps * 2.0, 1)], [pa - Vector3(0, da, 0), Vector2(t0 * reps * 2.0, 1)]]
			for k in [0, 1, 2, 0, 2, 3]:
				vs.set_uv(quad[k][1])
				vs.add_vertex(quad[k][0])
		vs.generate_normals()
		root.add_child(MeshLib.mi(vs.commit(), cloth))
	# the poles, with a rope out to a peg at each side
	var tube := MeshLib.tex("metal", Color(0.4, 0.41, 0.42), 4.0, 0.9, 0.8)
	var rope := MeshLib.std(Color(0.78, 0.7, 0.52), 0.9)
	for c in [[x0, z0, h0], [x1, z0, h0], [x0, z1, h1], [x1, z1, h1]]:
		var h: float = c[2]
		root.add_child(MeshLib.cyl(0.022, 0.022, h, tube, Vector3(c[0], h * 0.5, c[1]), Vector3.ZERO, 8))
		root.add_child(MeshLib.sphere(0.03, tube, Vector3(c[0], h + 0.01, c[1]), 8))
		var out := Vector3(signf(c[0]) * 0.75, 0, 0)
		var top := Vector3(c[0], h - 0.05, c[1])
		var peg := Vector3(c[0], 0.02, c[1]) + out
		var r := MeshLib.cyl(0.005, 0.005, top.distance_to(peg), rope, (top + peg) * 0.5, Vector3.ZERO, 4)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(r)
		r.look_at_from_position(root.to_global((top + peg) * 0.5), root.to_global(peg), Vector3.FORWARD)
		r.rotate_object_local(Vector3.RIGHT, PI / 2)
		root.add_child(MeshLib.cyl(0.012, 0.008, 0.12, MeshLib.tex("wood_fine", Color(0.6, 0.45, 0.3), 4.0), peg + Vector3(0, 0.03, 0), Vector3(0, 0, 0.3), 6))
		MeshLib.static_cyl(self, 0.05, h, root.position + Vector3(c[0], h * 0.5, c[1]))
	# a hurricane lantern hanging off the front bar
	_lantern = Node3D.new()
	_lantern.position = Vector3(0.85, h0 - 0.06, z0 + 0.04)
	root.add_child(_lantern)
	var tin := MeshLib.tex("paint", Color(0.18, 0.3, 0.24), 4.0, 0.8, 0.5)
	var hook := TorusMesh.new()
	hook.inner_radius = 0.045
	hook.outer_radius = 0.052
	_lantern.add_child(MeshLib.mi(hook, tin, Vector3(0, -0.05, 0), Vector3(0, 0, PI / 2)))
	_lantern.add_child(MeshLib.cyl(0.05, 0.075, 0.05, tin, Vector3(0, -0.12, 0), Vector3.ZERO, 14))
	var globe := MeshLib.std(Color(1.0, 0.92, 0.75, 1.0), 0.1, 0.0, Color(1.0, 0.72, 0.35), 2.2)
	var g := MeshLib.sphere(0.07, globe, Vector3(0, -0.22, 0), 14)
	g.scale = Vector3(1, 1.25, 1)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lantern.add_child(g)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		_lantern.add_child(MeshLib.cyl(0.004, 0.004, 0.2, tin, Vector3(cos(a) * 0.072, -0.22, sin(a) * 0.072), Vector3.ZERO, 4))
	_lantern.add_child(MeshLib.cyl(0.08, 0.085, 0.06, tin, Vector3(0, -0.34, 0), Vector3.ZERO, 14))
	_lantern_light = OmniLight3D.new()
	_lantern_light.position = Vector3(0, -0.22, 0)
	_lantern_light.light_color = Color(1.0, 0.72, 0.42)
	_lantern_light.light_energy = 0.15
	_lantern_light.omni_range = 4.5
	_lantern_light.omni_attenuation = 1.4
	_lantern_light.shadow_enabled = false
	_lantern.add_child(_lantern_light)

func _chalkboard(world: World) -> void:
	var root := Node3D.new()
	root.position = world.stall(-1.55, -0.95)
	root.rotation.y = 0.35 + world.stall_yaw
	add_child(root)
	var wood := MeshLib.tex("wood_fine", Color(0.62, 0.46, 0.3), 2.0)
	var slate := MeshLib.std(Color(0.09, 0.11, 0.1), 0.95)
	var tilt := 0.17
	for side in [-1.0, 1.0]:
		var leaf := Node3D.new()
		leaf.position = Vector3(0, 0.98, 0)
		leaf.rotation.x = side * tilt
		root.add_child(leaf)
		leaf.add_child(MeshLib.box(Vector3(0.62, 0.9, 0.02), slate, Vector3(0, -0.47, side * 0.012)))
		for fx in [-0.32, 0.32]:
			leaf.add_child(MeshLib.box(Vector3(0.04, 0.98, 0.035), wood, Vector3(fx, -0.49, side * 0.012)))
		for fy in [-0.02, -0.93]:
			leaf.add_child(MeshLib.box(Vector3(0.68, 0.04, 0.035), wood, Vector3(0, fy, side * 0.012)))
	# the writing on the side facing the pickers
	var front := Node3D.new()
	front.position = Vector3(0, 0.98, 0)
	front.rotation.x = tilt
	root.add_child(front)
	var chalk := Color(0.93, 0.93, 0.88)
	var font: Font = load("res://assets/fonts/Fredoka.ttf")
	var mk := func(text: String, size: int, y: float, col: Color) -> Label3D:
		var l := Label3D.new()
		l.text = text
		l.font = font
		l.font_size = size
		l.pixel_size = 0.0022
		l.modulate = col
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(0, y, -0.012)
		l.rotation.y = PI
		front.add_child(l)
		return l
	mk.call(Game.t("board_title"), 44, -0.2, chalk)
	front.add_child(MeshLib.box(Vector3(0.4, 0.008, 0.003), MeshLib.std(chalk, 0.9), Vector3(0, -0.36, -0.006)))
	mk.call(Game.t("board_price"), 34, -0.47, Color(0.95, 0.85, 0.45))
	_price_lbl = mk.call("", 50, -0.6, chalk)
	# a chalk snail in the corner
	mk.call("@", 60, -0.8, Color(0.95, 0.75, 0.6)).position.x = 0.2
	MeshLib.static_box(self, Vector3(0.7, 1.0, 0.45), root.position + Vector3(0, 0.5, 0), root.rotation.y)

## Old buckets, one in the other, for whoever has just been robbed by the deer.
func _loan_buckets(world: World) -> void:
	_loan = Node3D.new()
	_loan.position = world.stall(1.62, -0.42)
	_loan.rotation.y = world.stall_yaw
	add_child(_loan)
	for i in 3:
		var b := Gear.container_model([1, 0, 1][i])
		Gear.lay_handle(b, 1.0 if i % 2 == 0 else -1.0)
		b.position = Vector3(0.006 * i, 0.075 * i, 0.004 * i)
		b.rotation = Vector3(0.012 * i, i * 1.9, 0.016 * i)
		_loan.add_child(b)
	# a card on a stick beside them
	var wood := MeshLib.tex("wood_fine", Color(0.62, 0.46, 0.3), 2.0)
	_loan.add_child(MeshLib.box(Vector3(0.022, 0.72, 0.014), wood, Vector3(0.29, 0.34, 0.06), Vector3(0.05, 0, 0.03)))
	var card := Node3D.new()
	card.position = Vector3(0.28, 0.62, 0.045)
	card.rotation = Vector3(0.05, 0.06, 0.03)
	_loan.add_child(card)
	card.add_child(MeshLib.box(Vector3(0.36, 0.17, 0.004), MeshLib.std(Color(0.80, 0.70, 0.52), 0.95), Vector3.ZERO))
	var l := ValleyThings.words(Game.t("sign_spare"), 0.31, 0.095, Color(0.14, 0.09, 0.06), "Fredoka")
	l.position = Vector3(0, 0, -0.0035)
	l.rotation.y = PI
	card.add_child(l)
	MeshLib.static_box(self, Vector3(0.34, 0.5, 0.34), _loan.position + Vector3(0, 0.25, 0), world.stall_yaw)

## One of them goes with somebody. (There is always another one in the van.)
func lend() -> void:
	if npc:
		npc.play("wave", 0.15)
	if _loan and _loan.get_child_count() > 3:
		for i in range(2, 0, -1):
			var b := _loan.get_child(i) as Node3D
			if b.has_meta("id") and b.visible:
				b.visible = false
				return

func on_sold() -> void:
	_weigh = 1.0
	if npc:
		npc.play("wave", 0.15)
		_add_sack()

func _process(dt: float) -> void:
	_t += dt
	if _bubble and _bubble_t > 0.0:
		_bubble_t -= dt
		_bubble.modulate.a = clampf(_bubble_t / 0.6, 0.0, 1.0)
		_bubble.outline_modulate.a = _bubble.modulate.a * 0.9
		if _bubble_t <= 0.0:
			_bubble.visible = false
	if _lantern:
		_lantern.rotation = Vector3(0.05 * sin(_t * 1.3), 0.0, 0.07 * sin(_t * 0.9 + 1.0))
	if beacon:
		var on := fmod(_t, 1.1) < 0.18
		beacon.light_energy = 2.5 if on else 0.0
		(beacon_mesh.material_override as StandardMaterial3D).emission_energy_multiplier = 4.0 if on else 0.3
	_weigh = maxf(0.0, _weigh - dt * 0.5)
	if scale_dial:
		scale_dial.rotation.z = -sin(_weigh * PI) * 2.2 - _weigh * 0.6
