class_name Chipper
extends Node3D
## The wood chipper: trees slide into the hopper and come out as chips.

signal chipped(value: int, at: Vector3)

var mouth_local := Vector3(2.6, 1.05, 0)
var _queue: Array = []
var _chips: GPUParticles3D
var _hum: AudioStreamPlayer3D
var _beacon: OmniLight3D
var _beacon_mesh: MeshInstance3D
var _shake := 0.0
var _body: Node3D
var _t := 0.0

func build() -> void:
	_body = Node3D.new()
	add_child(_body)
	var green := MeshLib.snowy(Color(0.17, 0.42, 0.3), 0.45, 0.35, 0.85)
	var dark := MeshLib.snowy(Color(0.12, 0.13, 0.15), 0.6, 0.5, 0.6)
	var steel := MeshLib.snowy(Color(0.45, 0.47, 0.5), 0.35, 0.8, 0.5)
	# trailer frame and wheels
	_body.add_child(MeshLib.box(Vector3(3.6, 0.2, 1.3), dark, Vector3(0, 0.55, 0)))
	for z in [-0.82, 0.82]:
		_body.add_child(MeshLib.cyl(0.42, 0.42, 0.3, MeshLib.std(Color(0.05, 0.05, 0.06), 0.9), Vector3(-0.3, 0.42, z), Vector3(PI / 2, 0, 0)))
		_body.add_child(MeshLib.cyl(0.2, 0.2, 0.32, steel, Vector3(-0.3, 0.42, z), Vector3(PI / 2, 0, 0)))
	_body.add_child(MeshLib.box(Vector3(1.6, 0.1, 0.1), dark, Vector3(-2.4, 0.5, 0)))
	# engine housing
	_body.add_child(MeshLib.box(Vector3(2.0, 1.3, 1.4), green, Vector3(-0.6, 1.3, 0)))
	_body.add_child(MeshLib.box(Vector3(2.02, 0.12, 1.42), dark, Vector3(-0.6, 0.72, 0)))
	var stripes := ShaderMaterial.new()
	stripes.shader = load("res://shaders/stripes.gdshader")
	_body.add_child(MeshLib.box(Vector3(2.04, 0.16, 1.44), stripes, Vector3(-0.6, 0.86, 0)))
	for i in 5:
		_body.add_child(MeshLib.box(Vector3(0.06, 0.7, 0.02), dark, Vector3(-1.3 + i * 0.18, 1.35, 0.71)))
	# hopper (feed funnel) pointing +X
	var hopper := Node3D.new()
	hopper.position = Vector3(1.3, 1.05, 0)
	_body.add_child(hopper)
	hopper.add_child(MeshLib.box(Vector3(1.4, 0.08, 1.5), green, Vector3(0.6, -0.42, 0), Vector3(0, 0, 0.15)))
	hopper.add_child(MeshLib.box(Vector3(1.4, 0.08, 1.4), green, Vector3(0.6, 0.48, 0), Vector3(0, 0, -0.18)))
	hopper.add_child(MeshLib.box(Vector3(1.4, 1.0, 0.08), green, Vector3(0.6, 0.02, 0.72), Vector3(0, 0.2, 0)))
	hopper.add_child(MeshLib.box(Vector3(1.4, 1.0, 0.08), green, Vector3(0.6, 0.02, -0.72), Vector3(0, -0.2, 0)))
	hopper.add_child(MeshLib.box(Vector3(0.1, 0.7, 0.9), MeshLib.std(Color(0.02, 0.02, 0.02), 0.9), Vector3(-0.05, 0.02, 0)))
	_body.add_child(MeshLib.box(Vector3(0.08, 0.08, 1.9), MeshLib.std(Color(0.9, 0.1, 0.1), 0.4), Vector3(2.2, 1.6, 0)))
	# discharge chute up and back
	var chute := MeshLib.cyl(0.2, 0.25, 2.2, steel, Vector3(-1.2, 2.6, 0), Vector3(0, 0, 0.75))
	_body.add_child(chute)
	_body.add_child(MeshLib.cyl(0.22, 0.2, 0.5, steel, Vector3(-2.05, 3.45, 0), Vector3(0, 0, 1.4)))
	# chip pile behind
	var pile := MeshLib.snow_mound(Vector3(3.2, 0.9, 2.6))
	pile.material_override = MeshLib.snowy(Color(0.55, 0.4, 0.24), 0.95, 0.0, 0.35)
	pile.position = Vector3(-3.6, 0.1, 0)
	add_child(pile)
	# rotating beacon
	_beacon_mesh = MeshLib.cyl(0.1, 0.12, 0.18, MeshLib.std(Color(1, 0.5, 0.1), 0.2, 0.0, Color(1.0, 0.45, 0.05), 6.0), Vector3(-1.2, 2.05, 0.4))
	_body.add_child(_beacon_mesh)
	_beacon = OmniLight3D.new()
	_beacon.light_color = Color(1.0, 0.5, 0.1)
	_beacon.light_energy = 1.4
	_beacon.omni_range = 7.0
	_beacon.light_volumetric_fog_energy = 2.0
	_beacon.position = Vector3(-1.2, 2.3, 0.4)
	_body.add_child(_beacon)
	# work light on a short mast, aimed at the hopper
	var mast := MeshLib.cyl(0.04, 0.04, 1.6, dark, Vector3(0.6, 2.6, -0.62))
	_body.add_child(mast)
	_body.add_child(MeshLib.box(Vector3(0.3, 0.2, 0.18), dark, Vector3(0.75, 3.4, -0.62)))
	_body.add_child(MeshLib.box(Vector3(0.04, 0.16, 0.14), MeshLib.std(Color(1, 1, 0.95), 0.2, 0.0, Color(1.0, 0.95, 0.85), 8.0), Vector3(0.91, 3.4, -0.62)))
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.93, 0.82)
	spot.light_energy = 6.0
	spot.spot_range = 14.0
	spot.spot_angle = 50.0
	spot.shadow_enabled = true
	spot.light_volumetric_fog_energy = 3.0
	spot.position = Vector3(0.95, 3.4, -0.62)
	_body.add_child(spot)
	spot.look_at(to_global(Vector3(4.0, 0.0, 0.6)), Vector3.UP)
	# sign
	var label := Label3D.new()
	label.text = Game.t("chipper")
	label.font = load("res://assets/fonts/Fredoka.ttf")
	label.font_size = 96
	label.pixel_size = 0.0045
	label.modulate = Color(1, 1, 1)
	label.outline_size = 12
	label.outline_modulate = Color(0.06, 0.15, 0.1)
	label.position = Vector3(-0.6, 1.45, 0.72)
	_body.add_child(label)
	# chips particles from the chute
	_chips = GPUParticles3D.new()
	_chips.amount = 180
	_chips.lifetime = 1.6
	_chips.one_shot = false
	_chips.emitting = false
	_chips.explosiveness = 0.0
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(-1, 0.6, 0)
	pmat.spread = 18.0
	pmat.initial_velocity_min = 4.0
	pmat.initial_velocity_max = 7.0
	pmat.gravity = Vector3(0, -9.8, 0)
	pmat.angular_velocity_min = -400
	pmat.angular_velocity_max = 400
	pmat.scale_min = 0.5
	pmat.scale_max = 1.3
	var grad := Gradient.new()
	grad.set_color(0, Color(0.75, 0.6, 0.38))
	grad.set_color(1, Color(0.3, 0.45, 0.25))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pmat.color_initial_ramp = gt
	_chips.process_material = pmat
	var q := BoxMesh.new()
	q.size = Vector3(0.06, 0.02, 0.05)
	var cm := StandardMaterial3D.new()
	cm.vertex_color_use_as_albedo = true
	cm.roughness = 0.9
	q.material = cm
	_chips.draw_pass_1 = q
	_chips.position = Vector3(-2.25, 3.55, 0)
	_body.add_child(_chips)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Game.sound("chipper_loop")
	_hum.unit_size = 4.0
	_hum.volume_db = -6.0
	_hum.max_distance = 40.0
	_hum.autoplay = true
	add_child(_hum)
	var col := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(4.2, 2.2, 1.8)
	cs.shape = sh
	cs.position = Vector3(0.2, 1.1, 0)
	col.add_child(cs)
	add_child(col)

func mouth() -> Vector3:
	return to_global(mouth_local)

func busy() -> bool:
	return _queue.size() > 0

func feed(tree: TreeActor) -> void:
	tree.state = TreeActor.State.FEED
	tree.set_collidable(false)
	tree.set_highlight(false)
	tree.feed_t = 0.0
	tree.feed_from = tree.global_position
	tree.feed_basis = tree.global_transform.basis
	_queue.append(tree)

func _process(dt: float) -> void:
	_t += dt
	_beacon.light_energy = 0.6 + 1.2 * maxf(0.0, sin(_t * 7.0))
	_beacon_mesh.rotation.y = _t * 7.0
	_shake = maxf(0.0, _shake - dt)
	_body.position = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.02 * (1.0 + _shake * 6.0)
	_hum.pitch_scale = lerpf(_hum.pitch_scale, 1.25 if _queue.size() > 0 or _shake > 0.0 else 1.0, dt * 4.0)
	var dir := global_transform.basis.x.normalized()
	var m := mouth()
	for tree in _queue.duplicate():
		var t: TreeActor = tree
		t.feed_t += dt
		var f := clampf(t.feed_t / 0.9, 0.0, 1.0)
		# first swing to face the hopper (trunk first), then slide in
		var face := Basis(Vector3.UP, atan2(-dir.z, dir.x))
		var start := m + dir * 0.4
		if f < 0.35:
			var k := f / 0.35
			t.global_transform = Transform3D(t.feed_basis.slerp(face, k), t.feed_from.lerp(Vector3(start.x, 0.0, start.z), k))
		else:
			var k2 := (f - 0.35) / 0.65
			var p := start.lerp(m - dir * 1.6, k2)
			p.y = lerpf(0.4, 0.95, minf(1.0, k2 * 2.0))
			t.global_transform = Transform3D(face.scaled(Vector3.ONE * (1.0 - k2 * 0.55)), Vector3(p.x, p.y - t.info.axis_y * 0.5, p.z))
			t.visible = k2 < 0.92
		if f >= 1.0:
			_queue.erase(t)
			t.state = TreeActor.State.GONE
			var v := int(round(Game.BASE_VALUE * Game.MULT[Game.lv.chip]))
			chipped.emit(v, m + Vector3(0, 1.2, 0))
			_shake = 0.5
			_chips.emitting = true
			get_tree().create_timer(0.9).timeout.connect(func(): if _queue.is_empty(): _chips.emitting = false)
			var a := AudioStreamPlayer3D.new()
			a.stream = Game.sound("chomp")
			a.unit_size = 6.0
			a.pitch_scale = randf_range(0.9, 1.1)
			add_child(a)
			a.global_position = m
			a.play()
			a.finished.connect(a.queue_free)
			t.queue_free()

func shake_amount() -> float:
	return _shake
