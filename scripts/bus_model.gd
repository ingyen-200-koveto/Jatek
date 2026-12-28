class_name BusModel
extends RefCounted
## The Snail Bus, an old school bus, as you see it: its model file (tools/blender/busz.py: the body, what is in
## it, what stands round it) and its lamps. Its own space: x along it (the front at +x), z towards the yard, the ground at
## y = 0. What you bump into and use is in scripts/world_base.gd.

const OUTSIDE := ["busz", "busz_alvaz", "busz_uveg", "busz_kepek", "busz_cel", "busz_villogo", "busz_ajto", "busz_ajto_uveg", "busz_csapo", "busz_csipke", "busz_izzok", "busz_udvar"]
const INSIDE := ["busz_belso", "busz_butor", "busz_korte", "busz_lampa"]
const SMALL := ["busz_textil", "busz_apro", "busz_bent_uveg", "busz_bent_kepek", "busz_fuzer"]      # nobody sees these from across the yard
const THIN := ["busz_uveg", "busz_kepek", "busz_cel", "busz_villogo", "busz_ajto_uveg", "busz_izzok", "busz_korte", "busz_lampa", "busz_textil", "busz_apro", "busz_bent_uveg", "busz_bent_kepek", "busz_fuzer"]      # these throw no shadow worth drawing
const HALF_W := 1.22                               # half as wide as it is, at the belt
const DOOR := Vector2(2.84, 3.66)                  # the doorway, along x
const HATCH := Vector2(-2.72, 1.62)                # the long hatch over the counter
const TABLE_LAMP := Vector3(-0.630, 2.560, -0.700)
const NOTEBOOK := Vector3(-0.710, 1.490, -0.720)   # over grandpa's notebook on the table
const JAR := Vector3(1.268, 1.360, -0.898)         # his preserving jar, on the bookcase (see Keepsakes)
const PHOTO := Vector3(0.905, 1.480, -1.062)       # his picture of 1987, leaning against the wall there
const PHOTO_NEW := Vector3(1.128, 1.456, -1.062)   # and ours

static func build(root: Node3D) -> void:
	for n: String in OUTSIDE + INSIDE + SMALL:
		var m := Gear.part(n, Vector3.ZERO, Gear.BUSZ)
		if n in THIN:
			Konnyu.no_shadow(m)
		if n in SMALL:
			Konnyu.end_at(m, 18.0)
		root.add_child(m)
	# light: one lamp in the middle with shadows, small ones at both ends and over the table; the caged lamp
	# over the door, the bulbs along the flap
	var y := 2.66
	var main_ := _light(root, Vector3(0.15, y, 0.035), Color(1.0, 0.81, 0.56), 1.35, 6.5, 1.15)
	main_.shadow_enabled = true
	main_.shadow_blur = 1.4
	main_.light_size = 0.04
	_light(root, Vector3(-2.35, y - 0.10, 0.035), Color(1.0, 0.80, 0.54), 0.55, 2.7, 1.2)
	_light(root, Vector3(2.75, y - 0.10, 0.035), Color(1.0, 0.80, 0.54), 0.55, 2.7, 1.2)
	_light(root, TABLE_LAMP - Vector3(0, 0.16, 0), Color(1.0, 0.72, 0.42), 0.50, 1.8, 1.1)
	_light(root, Vector3((DOOR.x + DOOR.y) * 0.5, 2.62, HALF_W + 0.36), Color(1.0, 0.78, 0.5), 1.0, 4.0, 1.4)
	for x: float in [-1.75, 0.65]:
		_light(root, Vector3(x, 2.26, HALF_W + 0.92), Color(1.0, 0.74, 0.42), 0.8, 4.2, 1.2)

static func _light(parent: Node3D, at: Vector3, c: Color, energy: float, reach: float, fall: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = c
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = fall
	parent.add_child(l)
	return l
