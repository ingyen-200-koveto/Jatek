class_name HomeModel
extends RefCounted
## What the team can buy for its base, as you see it: the garden (tools/blender/garden.py) and the tanks
## of the rare snails (tools/blender/tanks.py). Every thing has its own space, what it stands on at y = 0.

const LETTUCES := ["salata_a", "salata_b", "salata_c", "salata_a", "salata_b", "salata_b", "salata_a", "salata_b", "salata_c", "salata_a"]
const CROOK := Vector3(-0.30, 1.112, -0.395)      # where the lantern hangs over the bed
const DOOR := Vector3(-0.404, 0, 1.45)          # the greenhouse door's hinge; it swings out
const DOOR_OPEN := -1.9
const BULB := Vector3(0, 1.99, 0.15)
## What you bump into in the greenhouse: size, middle.
const GLASS_WALLS := [
	[Vector3(0.12, 2.2, 3.0), Vector3(-1.15, 1.1, 0)], [Vector3(0.12, 2.2, 3.0), Vector3(1.15, 1.1, 0)],
	[Vector3(2.4, 2.2, 0.12), Vector3(0, 1.1, -1.45)],
	[Vector3(0.76, 2.2, 0.12), Vector3(-0.82, 1.1, 1.45)], [Vector3(0.76, 2.2, 0.12), Vector3(0.82, 1.1, 1.45)],
	[Vector3(0.66, 1.2, 2.8), Vector3(-0.78, 0.6, 0)], [Vector3(0.66, 1.4, 2.8), Vector3(0.80, 0.7, 0)],
	[Vector3(0.9, 1.0, 0.26), Vector3(0, 0.5, -1.28)]]
const AIR := Vector3(-0.31, 0.055, -0.172)      # the air stone in the aquarium
const WATER := 0.385

static func _add(parent: Node3D, n: String, glb: String, at := Vector3.ZERO, yaw := 0.0, shadow := true, reach := 0.0) -> MeshInstance3D:
	var m := Gear.part(n, at, glb)
	m.rotation.y = yaw
	m.visibility_range_end = reach
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

# --- the garden --------------------------------------------------------------------------------

## The raised bed: ten heads of lettuce, and the guests they are grown for.
static func bed(root: Node3D) -> void:
	_add(root, "agyas", Gear.GARDEN)
	for i in LETTUCES.size():
		var m := _add(root, LETTUCES[i], Gear.GARDEN, Vector3(-1.0 + (i % 5) * 0.5, 0.288, -0.3 + (i / 5) * 0.6), i * 1.7)
		m.scale = Vector3.ONE * (1.0 + 0.12 * sin(i * 2.3))
	var lamp := _add(root, "kocsi_lampas", Gear.GLB, CROOK, 0.6)
	lamp.scale = Vector3.ONE * 1.4
	_light(root, CROOK + Vector3(0, -0.14, 0.02), Color(1.0, 0.72, 0.40), 0.8, 3.6, 1.1)
	for q: Array in [[Vector3(0.30, 0.337, 0.645), 1.45, 38.0, 0, 0.31], [Vector3(-0.24, 0.262, 0.03), -0.7, 26.0, 1, 0.62]]:
		var s := Snail.make_model(float(q[2]) * Snail.VIS_K, int(q[3]), float(q[4]))
		s.position = q[0]
		s.rotation.y = q[1]
		root.add_child(s)

static func barrel(root: Node3D) -> void:
	_add(root, "hordo", Gear.GARDEN)
	_add(root, "hordo_cso", Gear.GARDEN)

static func compost(root: Node3D) -> void:
	_add(root, "komposzt", Gear.GARDEN)

## The greenhouse, its door standing open and its bulb on.
static func greenhouse(root: Node3D) -> void:
	_add(root, "uveghaz", Gear.GARDEN)
	_add(root, "uveghaz_uveg", Gear.GARDEN, Vector3.ZERO, 0.0, false)
	_add(root, "uveghaz_belso", Gear.GARDEN, Vector3.ZERO, 0.0, false)
	_add(root, "uveghaz_izzo", Gear.GARDEN, Vector3.ZERO, 0.0, false)
	_add(root, "uveghaz_ajto", Gear.GARDEN, DOOR, DOOR_OPEN)
	_add(root, "uveghaz_ajto_uveg", Gear.GARDEN, DOOR, DOOR_OPEN, false)
	for i in 5:
		_add(root, ["paradicsom_a", "paradicsom_b"][i % 2], Gear.GARDEN, Vector3(-0.80, 0.115, -1.12 + i * 0.56), i * 2.1, false)
	var l := _light(root, BULB, Color(1.0, 0.80, 0.52), 0.9, 4.2, 1.2)
	l.shadow_enabled = true                      # its bars lie across the lawn
	l.shadow_blur = 1.6
	l.light_size = 0.03

## Its place before that: pegs, string and the first bricks.
static func plot(root: Node3D) -> void:
	_add(root, "telek", Gear.GARDEN)

# --- the tanks ---------------------------------------------------------------------------------

## The i-th terrarium: a corner of the woods, of the garden, or a rockery.
static func terrarium(parent: Node3D, at: Vector3, i: int) -> void:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	_add(root, "terr_keret", Gear.TANKS)
	_add(root, "terr_uveg", Gear.TANKS, Vector3.ZERO, 0.0, false)
	_add(root, "terr_feny", Gear.TANKS, Vector3.ZERO, 0.0, false)
	_add(root, "terr_%d" % (i % 3 + 1), Gear.TANKS, Vector3.ZERO, 0.0, false, 16.0)
	_light(root, Vector3(0, 0.40, -0.03), Color(1.0, 0.95, 0.84), 0.32, 0.95, 0.8)

static func aquarium(parent: Node3D, at: Vector3) -> void:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	_add(root, "akv_keret", Gear.TANKS)
	_add(root, "akv_uveg", Gear.TANKS, Vector3.ZERO, 0.0, false)
	_add(root, "akv_feny", Gear.TANKS, Vector3.ZERO, 0.0, false)
	_add(root, "akv_belso", Gear.TANKS, Vector3.ZERO, 0.0, false, 16.0)
	_light(root, Vector3(0, 0.42, -0.03), Color(0.80, 0.98, 0.94), 0.34, 1.0, 0.8)
	# air from the stone behind the root
	var b := CPUParticles3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.0032
	dot.height = 0.0064
	dot.radial_segments = 8
	dot.rings = 4
	b.mesh = dot
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.88, 1.0, 0.98, 0.42)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	m.metallic_specular = 0.9
	dot.material = m
	b.position = AIR
	b.amount = 13
	b.lifetime = 1.5
	b.preprocess = 1.5
	b.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	b.emission_sphere_radius = 0.006
	b.direction = Vector3.UP
	b.spread = 3.0
	b.gravity = Vector3.ZERO
	b.initial_velocity_min = (WATER - AIR.y) / 1.5 * 0.92
	b.initial_velocity_max = (WATER - AIR.y) / 1.5
	b.scale_amount_min = 0.55
	b.scale_amount_max = 1.25
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.visibility_range_end = 9.0
	root.add_child(b)
