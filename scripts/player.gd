class_name Player
extends CharacterBody3D
## First-person collector: walks, strips decorations, drags trees on a rope.

signal popup(world_pos: Vector3, text: String, color: Color)
signal toast(text: String)
signal found(kind: String, value: int)
signal delivered(n: int)       # trees fed in one go, sent when the rope is empty

var world: World
var chipper: Chipper
var enabled := false
var chain: Array = []          # TreeActor, front to back
var looking: TreeActor
var stripping: TreeActor
var strip_progress := 0.0
var flying: Array = []         # ornaments flying to the player

var head: Node3D
var cam: Camera3D
var hand: Node3D
var _ropes: Array[MeshInstance3D] = []
var _rope_mesh: CylinderMesh
var _rope_mat: Material
var _yaw := 0.0
var _pitch := 0.0
var _bob := 0.0
var _step_acc := 0.0
var _step_foot := 1
var _feed_cd := 0.0
var _run := 0
var _drag: AudioStreamPlayer
var _shake := 0.0
var _snow: GPUParticles3D

func build() -> void:
	collision_layer = 1
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	head = Node3D.new()
	head.position.y = 1.62
	add_child(head)
	cam = Camera3D.new()
	cam.fov = 75.0
	cam.near = 0.05
	cam.far = 400.0
	head.add_child(cam)
	# gloved hand holding the rope
	hand = Node3D.new()
	hand.position = Vector3(0.32, -0.62, -0.3)
	cam.add_child(hand)
	var glove := MeshLib.std(Color(0.85, 0.45, 0.14), 0.9)
	var palm := MeshLib.sphere(0.5, glove, Vector3.ZERO, 12)
	palm.scale = Vector3(0.085, 0.06, 0.11)
	palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand.add_child(palm)
	var thumb_m := CapsuleMesh.new()
	thumb_m.radius = 0.016
	thumb_m.height = 0.07
	var thumb := MeshLib.mi(thumb_m, glove, Vector3(-0.04, 0.01, -0.02), Vector3(0.4, 0, 0.9), false)
	hand.add_child(thumb)
	var cuff := MeshLib.cyl(0.042, 0.04, 0.07, MeshLib.std(Color(0.16, 0.18, 0.2), 0.9), Vector3(0, -0.005, 0.08), Vector3(PI / 2, 0, 0), 10)
	cuff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand.add_child(cuff)
	hand.rotation = Vector3(0.2, 0.25, -0.35)
	for c in hand.get_children():
		(c as Node3D).visible = false
	hand.visible = false
	_rope_mesh = CylinderMesh.new()
	_rope_mesh.top_radius = 0.012
	_rope_mesh.bottom_radius = 0.012
	_rope_mesh.height = 1.0
	_rope_mesh.radial_segments = 6
	_rope_mesh.rings = 1
	_rope_mat = MeshLib.std(Color(0.55, 0.42, 0.26), 0.9)
	_drag = AudioStreamPlayer.new()
	_drag.stream = Game.sound("drag_loop")
	_drag.volume_db = -60.0
	add_child(_drag)
	_drag.play()
	_snow = _make_snow()
	add_child(_snow)

func _make_snow() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 5000
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	p.local_coords = false
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(28, 1, 28)
	m.direction = Vector3(0, -1, 0)
	m.spread = 12.0
	m.initial_velocity_min = 1.2
	m.initial_velocity_max = 2.0
	m.gravity = Vector3(0.3, -0.6, 0.15)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	m.turbulence_noise_scale = 6.0
	m.scale_min = 0.6
	m.scale_max = 1.4
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.045, 0.045)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.albedo_color = Color(0.95, 0.97, 1.0, 0.85)
	var tex := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	tex.gradient = gr
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	sm.albedo_texture = tex
	q.material = sm
	p.draw_pass_1 = q
	p.position = Vector3(0, 14, 0)
	return p

func spawn_at(pos: Vector3, yaw: float) -> void:
	global_position = pos
	_yaw = yaw
	_pitch = -0.12
	rotation.y = _yaw
	head.rotation.x = _pitch
	velocity = Vector3.ZERO

func _unhandled_input(e: InputEvent) -> void:
	if not enabled:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s: float = 0.0022 * float(Game.settings.sens)
		_yaw -= e.relative.x * s
		_pitch = clampf(_pitch - e.relative.y * s, -1.35, 1.35)
		rotation.y = _yaw
		head.rotation.x = _pitch
	elif e.is_action_pressed("drop"):
		drop_all()

func _physics_process(dt: float) -> void:
	_snow.global_position = global_position + Vector3(0, 14, 0)
	if not enabled:
		velocity = Vector3.ZERO
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0, input.y))
	dir.y = 0
	var speed: float = Game.SPEED[Game.lv.boot]
	if Input.is_action_pressed("sprint"):
		speed *= 1.35
	speed *= maxf(0.62, 1.0 - 0.03 * chain.size())
	var target := dir.normalized() * speed * minf(1.0, dir.length())
	velocity.x = move_toward(velocity.x, target.x, 30.0 * dt)
	velocity.z = move_toward(velocity.z, target.z, 30.0 * dt)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * dt
	move_and_slide()
	var hs := Vector2(velocity.x, velocity.z).length()
	# head bob and footsteps
	if hs > 0.3:
		_bob += dt * hs * 1.9
		_step_acc += hs * dt
		var stride := 0.75 if not Input.is_action_pressed("sprint") else 0.9
		if _step_acc > stride:
			_step_acc = 0.0
			_step_foot = -_step_foot
			Game.play("step%d" % (randi() % 4 + 1), -10.0, randf_range(0.9, 1.1))
			var side := transform.basis.x * 0.16 * _step_foot
			world.mark(global_position + side, Vector2(0.16, 0.3), _yaw, 0.8)
	_shake = maxf(_shake - dt, 0.0)
	var cs := chipper.shake_amount() * clampf(1.0 - global_position.distance_to(chipper.mouth()) / 12.0, 0.0, 1.0)
	head.position = Vector3(0, 1.62 + sin(_bob * 2.0) * 0.035, 0) + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * cs * 0.03
	head.rotation.z = sin(_bob) * 0.006
	_update_chain(dt)
	_update_drag_sound(hs, dt)

func _process(dt: float) -> void:
	_update_flying(dt)
	_update_ropes()
	if not enabled:
		return
	_update_look()
	_update_strip(dt)
	_update_feed(dt)

# --- looking at and stripping trees ---------------------------------------------------

func _update_look() -> void:
	var reach: float = Game.REACH[Game.lv.glove]
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * (reach + 1.2)
	var q := PhysicsRayQueryParameters3D.create(from, to, 2)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var t: TreeActor = null
	if hit and hit.collider and hit.collider.has_meta("tree"):
		t = hit.collider.get_meta("tree")
		if t.state != TreeActor.State.FREE or from.distance_to(hit.position) > reach + 0.6:
			t = null
	if t == null:
		# forgiving pick: nearest free tree right in front of the player
		var best := 9999.0
		var fwd := -cam.global_transform.basis.z
		for c in world.free_trees():
			var tc: TreeActor = c
			var mid := tc.global_transform * Vector3(tc.length * 0.5, tc.info.axis_y, 0)
			var d := global_position.distance_to(Vector3(mid.x, global_position.y, mid.z))
			if d < reach * 0.75 and d < best:
				var to_t := (mid - from).normalized()
				if fwd.dot(to_t) > 0.55:
					best = d
					t = tc
	if t != looking:
		if looking and is_instance_valid(looking):
			looking.set_highlight(false)
		looking = t
		if looking and stripping == null:
			looking.set_highlight(true)

func can_pick() -> bool:
	return chain.size() < Game.CAP[Game.lv.cap]

func _update_strip(dt: float) -> void:
	if stripping == null:
		if looking and Input.is_action_pressed("interact") and can_pick():
			stripping = looking
			stripping.state = TreeActor.State.STRIP
			strip_progress = 0.0
			Game.play("grab", -6.0, randf_range(0.9, 1.1))
		return
	if not Input.is_action_pressed("interact") or global_position.distance_to(stripping.global_position) > Game.REACH[Game.lv.glove] + stripping.length + 1.0:
		stripping.ornaments = stripping.ornaments.filter(func(o): return not o.has("gone"))
		stripping.body.rotation.x = 0.0
		stripping.state = TreeActor.State.FREE
		stripping = null
		strip_progress = 0.0
		return
	var dur: float = Game.STRIP[Game.lv.glove]
	strip_progress += dt / dur
	stripping.body.rotation.x = sin(strip_progress * 40.0) * 0.03
	var orn: Array = stripping.ornaments
	var want := int(ceil(strip_progress * orn.size()))
	var popped := 0
	for o in orn:
		if o.has("gone"):
			popped += 1
	while popped < mini(want, orn.size()):
		var o: Dictionary = orn[popped]
		o["gone"] = true
		_launch(o.node, o.kind, o.value)
		popped += 1
	if strip_progress >= 1.0:
		var t := stripping
		stripping = null
		strip_progress = 0.0
		t.body.rotation.x = 0.0
		for o in orn:
			if not o.has("gone"):
				_launch(o.node, o.kind, o.value)
		t.ornaments.clear()
		if t.gift:
			_launch(t.gift, "gift", 500)
			t.gift = null
		if t.has_cat:
			t.has_cat = false
			var cat := Cat.new()
			get_parent().add_child(cat)
			cat.start(t.global_transform * Vector3(t.length * 0.4, 0.2, 0), randf() * TAU)
			toast.emit(Game.t("cat"))
		t.set_highlight(false)
		t.set_collidable(false)
		t.state = TreeActor.State.CHAIN
		chain.append(t)
		_run = 0
		if not can_pick():
			found.emit("full", chain.size())
		looking = null
		Game.play("grab", -3.0, 0.8)

func _launch(node: Node3D, kind: String, value: int) -> void:
	var gt := node.global_transform
	node.get_parent().remove_child(node)
	get_parent().add_child(node)
	node.global_transform = gt
	flying.append({"node": node, "from": gt.origin, "t": 0.0, "d": randf_range(0.35, 0.5), "kind": kind, "value": value})

func _update_flying(dt: float) -> void:
	for f in flying.duplicate():
		f.t += dt
		var k: float = clampf(f.t / f.d, 0.0, 1.0)
		var target := cam.global_position - cam.global_transform.basis.z * 0.5 + Vector3(0, -0.25, 0)
		var p: Vector3 = (f.from as Vector3).lerp(target, k * k)
		p.y += sin(k * PI) * 0.6
		var n: Node3D = f.node
		n.global_position = p
		n.scale = Vector3.ONE * (1.0 - k * 0.6)
		if k >= 1.0:
			flying.erase(f)
			n.queue_free()
			var v: int = Game.earn(f.value, "orn")
			var txt := "+%d" % v
			var col := Color(1, 1, 1)
			match f.kind:
				"wrapper":
					txt = Game.t("wrapper")
					col = Color(0.8, 0.84, 0.9)
				"gift":
					txt = Game.t("gift") % v
					col = Color(1.0, 0.82, 0.4)
					found.emit("gift", v)
				"lights":
					txt = Game.t("lights") % v
					col = Color(1.0, 0.82, 0.4)
			popup.emit(target + Vector3(0, 0.5, 0), txt, col)
			Game.play("pop", -4.0, randf_range(0.9, 1.25) if f.kind != "wrapper" else 0.6)
			if v >= 50:
				Game.play("coin", -6.0)

# --- the rope and the trees behind -----------------------------------------------------

func _update_chain(dt: float) -> void:
	var back := -transform.basis.z
	var leader := global_position + back * -0.0
	leader = global_position
	for i in chain.size():
		var t: TreeActor = chain[i]
		var front := t.trunk_point()
		front.y = 0.0
		var lead_pt: Vector3
		var rope_len: float
		if i == 0:
			lead_pt = Vector3(leader.x, 0, leader.z)
			rope_len = 1.3
		else:
			var prev: TreeActor = chain[i - 1]
			lead_pt = prev.global_transform * Vector3(prev.length * 0.42, 0, 0.0)
			lead_pt.y = 0.0
			rope_len = 0.35
		var d := front.distance_to(lead_pt)
		var moved := 0.0
		if d > rope_len:
			var nf := lead_pt + (front - lead_pt).normalized() * rope_len
			moved = nf.distance_to(front)
			front = nf
		var tip := t.tip_point()
		tip.y = 0.0
		var dir := (tip - front)
		if dir.length() < 0.1:
			dir = back
		t.lay(front, dir)
		t._trail_acc += moved
		if t._trail_acc > 0.25:
			t._trail_acc = 0.0
			var yaw := atan2(-dir.x, -dir.z)
			world.mark(front + dir.normalized() * t.length * 0.55, Vector2(t.radius * 1.3, 0.5), yaw, 0.7)

func _update_ropes() -> void:
	hand.visible = chain.size() > 0
	var need := chain.size()
	while _ropes.size() < need:
		var r := MeshInstance3D.new()
		r.mesh = _rope_mesh
		r.material_override = _rope_mat
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(r)
		_ropes.append(r)
	for i in _ropes.size():
		var r := _ropes[i]
		r.visible = i < need
		if not r.visible:
			continue
		var a: Vector3
		if i == 0:
			a = hand.global_position
		else:
			var prev: TreeActor = chain[i - 1]
			a = prev.global_transform * Vector3(prev.length * 0.42, prev.info.axis_y * 0.6, 0)
		var b: Vector3 = (chain[i] as TreeActor).trunk_point()
		var mid := (a + b) * 0.5
		var len := a.distance_to(b)
		if len < 0.01:
			r.visible = false
			continue
		var up := (b - a) / len
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
		var fwd := up.cross(side)
		r.global_transform = Transform3D(Basis(side, up * len, fwd), mid)

func _update_drag_sound(hs: float, dt: float) -> void:
	var target := -60.0
	if chain.size() > 0 and hs > 0.5:
		target = -14.0 + minf(chain.size(), 6) * 1.2
	_drag.volume_db = lerpf(_drag.volume_db, target, dt * 6.0)

func _update_feed(dt: float) -> void:
	_feed_cd -= dt
	if chain.is_empty():
		return
	var m := chipper.mouth()
	var flat := Vector3(m.x, global_position.y, m.z)
	if global_position.distance_to(flat) < 5.0 and _feed_cd <= 0.0:
		var t: TreeActor = chain.pop_front()
		chipper.feed(t)
		_feed_cd = 0.45
		_run += 1
		if chain.is_empty():
			delivered.emit(_run)
			_run = 0

func near_chipper() -> bool:
	var m := chipper.mouth()
	return global_position.distance_to(Vector3(m.x, global_position.y, m.z)) < 5.0

func drop_all() -> void:
	for t in chain:
		(t as TreeActor).state = TreeActor.State.FREE
		(t as TreeActor).set_collidable(true)
	chain.clear()

func end_day() -> void:
	if stripping:
		stripping.ornaments = stripping.ornaments.filter(func(o): return not o.has("gone"))
		stripping.state = TreeActor.State.FREE
		stripping.body.rotation.x = 0.0
		stripping = null
	strip_progress = 0.0
	drop_all()
	if looking and is_instance_valid(looking):
		looking.set_highlight(false)
	looking = null
	for f in flying:
		Game.earn(f.value, "orn")
		(f.node as Node3D).queue_free()
	flying.clear()
