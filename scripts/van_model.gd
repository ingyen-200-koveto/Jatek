class_name VanModel
extends RefCounted
## The team's old caravan "Csigaház" as you see it: its model files (tools/blender/caravan.py, outside.py
## and rooms.py), its lamps, the fire in the stove, what grows in the pots, the weathervane in the wind.
## Its own space: x along it (the front at -x), z towards the yard, the ground at y = 0.

const OUTSIDE := ["haz", "haz_ablak", "csapo", "csipke", "izzok", "alvaz", "parkany", "teto", "teto_ablak", "kakas_allo", "lepcso", "labtorlo", "felirat", "falilampa", "falilampa_izzo"]
const INSIDE := ["belso", "butor", "kalyha", "parazs", "korte"]
const SMALL := ["textil", "apro", "belso_uveg"]            # nobody sees these from across the yard
const THIN := ["haz_ablak", "teto_ablak", "izzok", "felirat", "falilampa_izzo", "parazs", "korte", "labtorlo", "textil", "apro", "belso_uveg"]      # these throw no shadow worth drawing
const HINGE := Vector3(2.242, 0, 1.081)            # the pins of the door's hinges (tools/blender/outside.py)
const VANE := Vector3(1.55, 3.071, 0)
const BULBS := [Vector3(-1.379, 2.119, -0.60), Vector3(0.722, 2.217, 0.02)]
const FRONT_BULB := Vector3(-2.815, 1.988, 0)      # in the lamp over the front window
const JAR := Vector3(-0.735, 2.137, -0.905)          # grandad's preserving jar, on the shelf (see Keepsakes)
const PHOTO := Vector3(0.375, 2.06, -0.996)          # his picture of 1987, to the right of the stovepipe
const PHOTO_NEW := Vector3(-0.02, 2.06, -0.996)      # and ours, to the left of it

static func build(root: Node3D, door: float) -> void:
	for n: String in OUTSIDE:
		_add(root, n, Gear.VAN)
	for n: String in INSIDE + SMALL:
		_add(root, n, Gear.ROOM)
	var leaf := Node3D.new()
	leaf.position = HINGE
	leaf.rotation.y = door
	root.add_child(leaf)
	_add(leaf, "ajto", Gear.VAN)
	Konnyu.no_shadow(_add(leaf, "ajto_ablak", Gear.VAN))
	for s: float in [-1.0, 1.0]:
		MeshLib.wheel(root, Vector3(0.2, 0.285, s * 0.95), s, 0.95)
	# the vane swings to and fro in the wind
	var vane := Gear.part("kakas", VANE, Gear.VAN)
	Konnyu.no_shadow(vane)              # (its swinging would have the lamps under it draw theirs anew all the time)
	vane.rotation.y = 0.7
	vane.tree_entered.connect(func() -> void:
		var t := vane.create_tween().set_loops()
		for q: Array in [[0.98, 2.3], [0.62, 1.7], [0.81, 1.4], [0.36, 2.9], [0.70, 2.2]]:
			t.tween_property(vane, "rotation:y", float(q[0]), float(q[1])).set_trans(Tween.TRANS_SINE), CONNECT_ONE_SHOT)
	root.add_child(vane)
	# a fern and a geranium in the pots on the shelf
	var fern := MeshLib.mi(VegLib.fern(), VegLib.veined_mat("fern"), Vector3(0.655, 2.205, -0.905), Vector3.ZERO, false)
	fern.scale = Vector3.ONE * 0.26
	root.add_child(fern)
	var flower := MeshLib.mi(Gear.mesh_of("muskatli_a", Gear.YARD), Gear.mat("level", true), Vector3(0.985, 2.210, -0.905), Vector3(0, 1.0, 0), false)
	flower.scale = Vector3.ONE * 0.5
	root.add_child(flower)
	for q in [fern, flower]:
		q.visibility_range_end = 16.0
	# light: the two lamps, one of them with shadows; the fire; the lamp over the door; the bulbs under the flap
	var main_ := _light(root, BULBS[1] - Vector3(0, 0.14, 0), Color(1.0, 0.80, 0.54), 1.25, 5.5, 1.2)
	main_.shadow_enabled = true
	main_.shadow_blur = 1.4
	main_.light_size = 0.04
	_light(root, BULBS[0] - Vector3(0, 0.16, 0), Color(1.0, 0.78, 0.50), 0.55, 2.8, 1.2)
	var fire := _light(root, Vector3(0.20, 0.98, -0.40), Color(1.0, 0.45, 0.16), 0.40, 1.8, 1.0)
	fire.tree_entered.connect(func() -> void:
		var t := fire.create_tween().set_loops()
		for e: float in [0.46, 0.36, 0.42, 0.30, 0.44, 0.38, 0.48, 0.33]:
			t.tween_property(fire, "light_energy", e, 0.16 + e * 0.3), CONNECT_ONE_SHOT)
	_light(root, Vector3(1.95, 1.80, -0.72), Color(1.0, 0.82, 0.6), 0.28, 1.6, 1.0)
	_light(root, Vector3(1.82, 2.31, 1.36), Color(1.0, 0.78, 0.5), 1.0, 4.0, 1.4)
	for x: float in [-1.75, 0.55]:
		_light(root, Vector3(x, 1.98, 1.95), Color(1.0, 0.74, 0.42), 0.75, 3.8, 1.2)
	# the lamp in front lights the name, the gas bottle and the grass round the drawbar
	_light(root, FRONT_BULB - Vector3(0, 0.05, 0), Color(1.0, 0.76, 0.45), 0.35, 0.5, 1.0)
	var front := SpotLight3D.new()
	front.position = FRONT_BULB
	front.rotation = Vector3(-PI / 2, 0, 0)
	front.light_color = Color(1.0, 0.76, 0.45)
	front.light_energy = 2.2
	front.spot_range = 4.2
	front.spot_angle = 66.0
	front.spot_angle_attenuation = 0.7
	front.spot_attenuation = 1.1
	front.shadow_enabled = true
	front.shadow_blur = 1.5
	front.distance_fade_enabled = true
	front.distance_fade_begin = 45.0
	front.distance_fade_shadow = 14.0
	front.distance_fade_length = 10.0
	root.add_child(front)

static func _add(parent: Node3D, n: String, glb: String) -> MeshInstance3D:
	var m := Gear.part(n, Vector3.ZERO, glb)
	if n in THIN:
		Konnyu.no_shadow(m)
	if n in SMALL:
		Konnyu.end_at(m, 16.0)
	parent.add_child(m)
	return m

static func _light(parent: Node3D, at: Vector3, c: Color, energy: float, reach: float, fall: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = c
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = fall
	parent.add_child(l)
	return l
