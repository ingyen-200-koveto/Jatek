class_name MudSplash
extends Node3D
## Mud thrown up by somebody coming down in it: drops that fly out low and fall again, a few bigger
## clods, gone in a second.

static var _mats := {}
static var _drop: Mesh
static var _clod: Mesh

## At `at` on the ground, k 0..1: how hard, `way`: which way most of it goes (the way they were sliding).
static func burst(parent: Node, at: Vector3, k: float, way := Vector3.ZERO, wide := 0.16) -> void:
	if _drop == null:
		_drop = _blob(0.013, 1.9, "drop", Color(0.25, 0.18, 0.12), 0.12)
		_clod = _blob(0.029, 1.25, "clod", Color(0.19, 0.135, 0.09), 0.30)
	var n := MudSplash.new()
	parent.add_child(n)
	n.global_position = at
	n._throw(_drop, int(lerpf(14.0, 84.0, k)), way, wide, lerpf(1.2, 3.5, k), 64.0)
	n._throw(_clod, int(lerpf(4.0, 20.0, k)), way, wide, lerpf(0.9, 2.6, k), 50.0)
	n.get_tree().create_timer(1.6).timeout.connect(n.queue_free)

static func _blob(r: float, long: float, n: String, c: Color, rough: float) -> Mesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0 * long
	m.radial_segments = 7
	m.rings = 4
	var s := StandardMaterial3D.new()
	s.albedo_color = c
	s.roughness = rough
	_mats[n] = s
	m.material = s
	return m

func _throw(mesh: Mesh, count: int, way: Vector3, wide: float, speed: float, spread: float) -> void:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = maxi(1, count)
	p.lifetime = 0.85
	p.one_shot = true
	p.explosiveness = 0.96
	p.lifetime_randomness = 0.35
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = wide
	p.emission_ring_inner_radius = wide * 0.35
	p.emission_ring_height = 0.02
	p.direction = (Vector3.UP * 1.1 + way.limit_length(1.0) * 0.8).normalized()
	p.spread = spread
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.8, 0)
	p.radial_accel_min = 0.5
	p.radial_accel_max = 2.0
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.15
	p.particle_flag_align_y = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.emitting = true
