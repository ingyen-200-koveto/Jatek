class_name Campfire
extends Node3D
## Grandad's kettle on its three poles in the yard. Most days there are only cold ashes under it. When
## the greenhouse has given paprika, a stew is cooked in it before setting out: everybody can carry
## more that night, and the embers are still glowing when we come home.

var _hot: Array = []                 # what is there only while something is cooking
var _light: OmniLight3D
var _sound: AudioStreamPlayer3D
var _t := 0.0

func _init() -> void:
	for p in ["bogracs", "bogracs_tuz", "bogracs_leves", "bogracs_parazs"]:
		var m := Gear.part(p, Vector3.ZERO, Gear.KIS)
		add_child(m)
		if p in ["bogracs_leves", "bogracs_parazs"]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_hot.append(m)
	_light = OmniLight3D.new()
	_light.position = Vector3(0.05, 0.20, 0.08)
	_light.light_color = Color(1.0, 0.50, 0.17)
	_light.omni_range = 4.6
	_light.omni_attenuation = 1.3
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 45.0
	_light.distance_fade_length = 12.0
	add_child(_light)
	_hot.append(_light)
	# tongues of flame between the logs, sparks, the smoke of the fire, the steam off the stew
	for f: Array in [[Vector3(0.01, 0.07, 0.02), 0.26, 0.40, 0.0], [Vector3(-0.09, 0.06, 0.05), 0.20, 0.29, 0.37],
			[Vector3(0.10, 0.06, -0.03), 0.20, 0.31, 0.71], [Vector3(0.03, 0.05, 0.12), 0.17, 0.22, 0.19]]:
		_hot.append(_tongue(f[0], f[1], f[2], f[3]))
	_hot.append(_rising(Vector3(0, 0.22, 0), 9, 1.5, 0.10, 0.013, 0.50, Vector2(1.0, 0.3), Color(1.0, 0.45, 0.12, 1.0), true))
	_hot.append(_rising(Vector3(0, 0.42, 0), 16, 6.0, 0.16, 0.26, 0.55, Vector2(0.5, 3.4), Color(0.75, 0.75, 0.78, 0.16), false))
	_hot.append(_rising(Vector3(0, 0.62, 0), 12, 2.2, 0.13, 0.20, 0.22, Vector2(0.6, 1.9), Color(1, 1, 1, 0.20), false))
	_sound = AudioStreamPlayer3D.new()
	_sound.unit_size = 2.2
	_sound.max_distance = 16.0
	_sound.volume_db = -3.0
	_sound.position = Vector3(0, 0.55, 0)
	add_child(_sound)
	set_cooking(false)

func set_cooking(on: bool) -> void:
	for n: Node3D in _hot:
		n.visible = on
		if n is GPUParticles3D:
			(n as GPUParticles3D).emitting = on
	set_process(on)
	if on and not _sound.playing and is_inside_tree():
		_sound.stream = Game.sound("stew_loop")
		_sound.play(randf() * 2.0)
	elif not on:
		_sound.stop()

func _process(dt: float) -> void:
	_t += dt
	_light.light_energy = 1.25 + 0.22 * sin(_t * 9.1) * sin(_t * 5.3 + 1.0) + 0.16 * sin(_t * 2.3 + 0.7)

static var _flame: ShaderMaterial

func _tongue(at: Vector3, wide: float, high: float, phase: float) -> MeshInstance3D:
	if _flame == null:
		var n := FastNoiseLite.new()
		n.seed = 11
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.022
		n.fractal_octaves = 3
		var im := n.get_seamless_image(128, 128)
		im.generate_mipmaps()
		_flame = ShaderMaterial.new()
		_flame.shader = load("res://shaders/lang.gdshader")
		_flame.set_shader_parameter("noise_tex", ImageTexture.create_from_image(im))
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.center_offset = Vector3(0, 0.5, 0)
	q.material = _flame
	var m := MeshInstance3D.new()
	m.mesh = q
	m.position = at
	m.scale = Vector3(wide, high, wide)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.set_instance_shader_parameter("phase", phase)
	m.visibility_range_end = 60.0
	add_child(m)
	return m

## Puffs going up from a spot: size grows (or shrinks) over their life from grow.x to grow.y times.
## Sparks are the same, only tiny and glowing.
func _rising(at: Vector3, n: int, life: float, r: float, size: float, speed: float, grow: Vector2, col: Color, spark: bool) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = n
	g.lifetime = life
	g.preprocess = life
	g.position = at
	g.visibility_aabb = AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5, 6, 5))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = r
	pm.emission_ring_inner_radius = 0.0
	pm.emission_ring_height = 0.02
	pm.direction = Vector3(0.10, 1, 0.05) if spark else Vector3(0.22, 1, 0.10)
	pm.spread = 22.0 if spark else 9.0
	pm.initial_velocity_min = speed * 0.75
	pm.initial_velocity_max = speed * 1.2
	pm.gravity = Vector3(0.08, 0.05, 0.02) if spark else Vector3(0.05, 0.02, 0.03)
	if spark:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.6
		pm.turbulence_noise_scale = 1.4
	pm.scale_min = 0.7
	pm.scale_max = 1.2
	var sc := CurveTexture.new()
	var c := Curve.new()
	c.max_value = 4.0
	c.add_point(Vector2(0, grow.x))
	c.add_point(Vector2(1, grow.y))
	sc.curve = c
	pm.scale_curve = sc
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	var fade := GradientTexture1D.new()
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	var red := Color(0.85, 0.16, 0.03, 0.0) if spark else Color(col, 0.0)
	gr.colors = PackedColorArray([Color(col, 0.0), col, red])
	fade.gradient = gr
	pm.color_ramp = fade
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	if spark:
		var fm := ValleyThings._puff().duplicate() as StandardMaterial3D
		fm.albedo_color = Color(1.6, 1.6, 1.6)
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		q.material = fm
	else:
		q.material = ValleyThings._puff()
	g.draw_pass_1 = q
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_range_end = 60.0
	add_child(g)
	return g
