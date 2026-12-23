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
	# little tongues of flame, the smoke of the fire, the steam off the stew
	_hot.append(_rising(Vector3(0, 0.13, 0), 16, 0.55, 0.11, 0.17, 0.32, Vector2(1.0, 0.25), Color(1.0, 0.47, 0.13, 0.75), true))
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

## Puffs going up from a spot: size grows (or shrinks) over their life from grow.x to grow.y times.
func _rising(at: Vector3, n: int, life: float, r: float, size: float, speed: float, grow: Vector2, col: Color, flame: bool) -> GPUParticles3D:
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
	pm.direction = Vector3(0.05, 1, 0.02) if flame else Vector3(0.22, 1, 0.10)
	pm.spread = 9.0
	pm.initial_velocity_min = speed * 0.75
	pm.initial_velocity_max = speed * 1.2
	pm.gravity = Vector3.ZERO if flame else Vector3(0.05, 0.02, 0.03)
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
	var red := Color(0.85, 0.16, 0.03, 0.0) if flame else Color(col, 0.0)
	gr.colors = PackedColorArray([Color(col, 0.0), col, red])
	fade.gradient = gr
	pm.color_ramp = fade
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	if flame:
		var fm := ValleyThings._puff().duplicate() as StandardMaterial3D
		fm.albedo_color = Color.WHITE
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
