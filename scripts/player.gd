class_name Player
extends CharacterBody3D
## The local picker in first person: walking, careful steps, the headlamp, picking snails up,
## checking them with the 30 mm ring, the team's container and picking tool, and stepping on snails.

const EYE := 1.12
const EYE_CROUCH := 0.74
const HAND_POS := Vector3(0.035, -0.13, -0.285)   # the palm the held snail sits on
const INSPECT_K := 3.2                 # how much bigger the held snail looks (held close to the face)
const INSPECT_LIGHT := 0.5             # the held snail's own light (see _ready)
const HELD_LAYER := 8

var world: World
var field: SnailField
var enabled := true                    # false while a menu covers the screen
var camera: Camera3D
var lamp: SpotLight3D
var _insp_lamp: SpotLight3D
var rig: CharRig
var yaw := 0.0
var pitch := -0.1
var crouching := false
var sprinting := false
var lamp_on := false
var surface := "grass"
var moving := 0.0                      # 0..1 how fast we walk compared to full speed

# bucket, as the host keeps it: [[mm, species], ...]
var bucket: Array = []
var bucket_kg := 0.0

# looking and holding
var candidate: Snail
var held_id := 0
var held := {}                         # the held snail's data
var ring_result := ""                  # "", "small" or "ok" after a ring test
var prompt := ""
var near_van := false
var pending_pick := 0
var _pending_t := 0.0

var _view: Node3D
var _cont: Node3D                      # the container in view (none for the back basket and the cart)
var _cont_shells: Array = []
var _cont_base := Vector3(-0.3, -0.46, -0.55)
var _straps: Node3D
var _tool: Node3D
var _tool_t := -1.0                    # clock of a pick thrust or a rake sweep
var _tool_sweep := false
var _gear_key := ""
var _hand: Node3D
var _insp: Node3D
var _insp_model: Node3D
var _ring: Node3D
var _ring_t := -1.0
var _insp_t := 0.0
var _step_acc := 0.0
var _step_side := 1.0
var _bob := 0.0
var _eye := EYE
var _sens := 0.0022
var _wave_cd := 0.0
var _hint_t := 0.0

signal said(kind: String, data: Variant)   # things the main script turns into messages and HUD notes

func setup(w: World, f: SnailField) -> void:
	world = w
	field = f
	collision_layer = 2
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.2
	cs.shape = cap
	cs.position = Vector3(0, 0.78, 0)       # floats a little: the feet follow the drawn ground instead
	add_child(cs)
	floor_snap_length = 0.0
	rig = CharRig.new()
	add_child(rig)
	rig.build()
	rig.set_look(Game.settings.look)
	rig.set_first_person(true)
	# our own body and the things in our hands never throw shadows from our own headlamp
	for m in rig.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).layers = 2
	camera = Camera3D.new()
	camera.fov = float(Game.settings.fov)
	camera.near = 0.02
	camera.far = 900.0
	camera.position = Vector3(0, EYE, 0)
	camera.attributes = world.cam_attr
	add_child(camera)
	camera.current = true
	lamp = SpotLight3D.new()
	lamp.position = Vector3(0.06, 0.08, 0.02)
	lamp.rotation.x = -0.12
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.spot_attenuation = 0.85
	lamp.light_volumetric_fog_energy = 1.5
	lamp.shadow_enabled = true
	lamp.shadow_blur = 1.4
	lamp.shadow_caster_mask = 0xFFFFF & ~(2 | 4)
	lamp.light_energy = 0.0
	camera.add_child(lamp)
	# The snail held up to your face gets a softer light of its own: the headlamp a hand's breadth
	# away would bleach the shell white and wash out its bands.
	lamp.light_cull_mask = 0xFFFFF & ~HELD_LAYER
	_insp_lamp = SpotLight3D.new()
	_insp_lamp.position = lamp.position
	_insp_lamp.rotation.x = -0.52
	_insp_lamp.light_color = lamp.light_color
	_insp_lamp.spot_angle = 45.0
	_insp_lamp.spot_range = 1.5
	_insp_lamp.spot_attenuation = 0.85
	_insp_lamp.light_cull_mask = HELD_LAYER
	_insp_lamp.light_energy = 0.0
	camera.add_child(_insp_lamp)
	_build_view()
	Game.settings_changed.connect(func(): camera.fov = float(Game.settings.fov))

func spawn_at(p: Vector3, facing: float) -> void:
	position = Vector3(p.x, world.ground_y(p.x, p.z), p.z)
	yaw = facing
	pitch = -0.1
	rotation.y = yaw
	velocity = Vector3.ZERO

func capacity() -> float:
	return Gear.capacity()

func is_full() -> bool:
	return bucket_kg >= capacity() - 0.02

func set_bucket(arr: Array) -> void:
	bucket = arr
	bucket_kg = 0.0
	for b in arr:
		bucket_kg += Snail.weight_g(float(b[0]), int(b[1])) / 1000.0
	_update_fill()

func set_lamp(on: bool) -> void:
	lamp_on = on
	var l: Array = Game.LAMP[Game.lv.lamp]
	lamp.light_energy = l[0] if on else 0.0
	_insp_lamp.light_energy = INSPECT_LIGHT if on else 0.0
	lamp.spot_angle = l[1]
	lamp.spot_range = l[2]

func inspecting() -> bool:
	return held_id != 0

# --- input -----------------------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if not enabled:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := _sens * float(Game.settings.sens)
		yaw -= e.relative.x * s
		pitch = clampf(pitch - e.relative.y * s, -1.4, 1.3)

func _process(dt: float) -> void:
	if world == null:
		return
	_pending_t -= dt
	if _pending_t <= 0.0:
		pending_pick = 0
	_wave_cd -= dt
	if enabled:
		var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		yaw -= look.x * dt * 2.6 * float(Game.settings.sens)
		pitch = clampf(pitch - look.y * dt * 2.0 * float(Game.settings.sens), -1.4, 1.3)
		_actions()
	rotation.y = yaw
	# eye height: crouching, a soft bob while walking
	_eye = move_toward(_eye, EYE_CROUCH if crouching else EYE, dt * 2.2)
	_bob += dt * moving * (11.0 if sprinting else 8.0) * (0.7 if crouching else 1.0)
	camera.position = Vector3(sin(_bob * 0.5) * 0.012 * moving, _eye + absf(sin(_bob)) * 0.028 * moving, 0)
	camera.rotation = Vector3(pitch, 0, sin(_bob * 0.5) * 0.004 * moving)
	_update_look()
	_update_view(dt)
	_update_rig()

func _actions() -> void:
	if Input.is_action_just_pressed("lamp"):
		set_lamp(not lamp_on)
		Game.play("switch", -6.0)
	if Input.is_action_just_pressed("wave") and _wave_cd <= 0.0 and not inspecting():
		_wave_cd = 1.6
		rig.play("wave", 0.15)
		said.emit("wave", null)
	if inspecting():
		if Input.is_action_just_pressed("interact"):
			_keep()
		elif Input.is_action_just_pressed("put_back"):
			_put_back()
		elif Input.is_action_just_pressed("ring") and _ring_t < 0.0:
			_ring_test()
		return
	if Input.is_action_just_pressed("interact"):
		if near_van:
			if bucket.size() > 0:
				said.emit("sell", null)
			return
		if candidate and pending_pick == 0:
			if is_full():
				said.emit("note_full", null)
				return
			pending_pick = candidate.id
			_pending_t = 1.5
			rig.play("pick", 0.1)
			_tool_t = 0.0
			_tool_sweep = Gear.rakes()
			if Gear.rakes():
				Game.play("slide", -7.0, 0.7)
				said.emit("rake", candidate.id)
			else:
				said.emit("pick", candidate.id)

# --- moving ----------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if world == null:
		return
	var input := Vector2.ZERO
	if enabled and not inspecting():
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	crouching = enabled and Input.is_action_pressed("crouch")
	sprinting = enabled and Input.is_action_pressed("sprint") and not crouching and input.y < -0.3 and not inspecting()
	var speed: float = Game.SPEED[Game.lv.boots] * float(Gear.container().speed)
	if sprinting:
		speed *= 1.55
	if crouching:
		speed *= 0.42
	surface = world.surface(position.x, position.z)
	if surface == "mud":
		speed *= Game.MUD_SLOW[Game.lv.boots]
	var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
	var want := dir * speed
	var acc := 14.0 if input.length() > 0.05 else 10.0
	velocity.x = move_toward(velocity.x, want.x, acc * dt)
	velocity.z = move_toward(velocity.z, want.z, acc * dt)
	velocity.y = 0.0
	var before := position
	move_and_slide()
	var gy := world.ground_y(position.x, position.z)
	position.y = gy
	var moved := Vector2(position.x - before.x, position.z - before.z).length()
	moving = clampf(moved / dt / maxf(0.1, Game.SPEED[0]), 0.0, 1.4)
	_steps(moved)

func _steps(moved: float) -> void:
	_step_acc += moved
	var stride := 0.78 if sprinting else (0.42 if crouching else 0.62)
	if _step_acc < stride:
		return
	_step_acc = 0.0
	_step_side = -_step_side
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	var foot := position + fwd * 0.12 + side * 0.11 * _step_side
	var vol := -12.0 if crouching else (-4.0 if sprinting else -8.0)
	var snd := "step_grass%d" % (randi() % 4 + 1)
	if surface == "mud":
		snd = "step_mud%d" % (randi() % 3 + 1)
	Game.play(snd, vol, randf_range(0.9, 1.1) * (0.85 if surface == "road" else 1.0))
	said.emit("step", [foot, surface, crouching])
	if crouching:
		return
	field.scare_near(position, 2.2 if sprinting else 1.3, 1.0)
	for s in field.under_foot(foot, 0.2 if sprinting else 0.13):
		var sn := s as Snail
		sn.state = Snail.State.GONE
		sn.visible = false
		Game.play("crunch", -2.0, randf_range(0.9, 1.1))
		world.splat(sn.position, randf() * TAU)
		said.emit("squash", sn.id)

# --- looking at things -----------------------------------------------------------------------

func _update_look() -> void:
	near_van = Vector2(position.x - World.SCALE_POS.x, position.z - World.SCALE_POS.z).length() < 2.6
	var from := camera.global_position
	var dir := -camera.global_basis.z
	var c: Snail = null
	if not inspecting() and enabled:
		c = field.pick_candidate(from, dir, Gear.reach())
	if c != candidate:
		if candidate and is_instance_valid(candidate):
			candidate.set_highlight(0.0)
		candidate = c
	if candidate:
		candidate.set_highlight(0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008))
	if inspecting():
		prompt = Game.t("inspect_keys")
	elif near_van:
		prompt = Game.t("prompt_sell") % Game.fmt_kg(bucket_kg) if bucket.size() > 0 else Game.t("prompt_sell_empty")
	elif candidate:
		prompt = Game.t("prompt_full") if is_full() else Game.t("prompt_rake" if Gear.rakes() else "prompt_pick")
	else:
		prompt = ""

# --- first-person view: bucket, hand, held snail -----------------------------------------------

func _build_view() -> void:
	_view = Node3D.new()
	camera.add_child(_view)
	_hand = _make_hand()
	_hand.position = HAND_POS
	_hand.visible = false
	_view.add_child(_hand)
	_insp = Node3D.new()
	_insp.position = Vector3(0.02, -0.085, -0.27)
	_insp.scale = Vector3.ONE * INSPECT_K
	_view.add_child(_insp)
	refresh_gear()

## Builds the container and tool we hold, from what the team has bought.
func refresh_gear() -> void:
	var key := "%d/%d" % [Gear.container_tier(), Gear.tool_tier()]
	if key == _gear_key or _view == null:
		return
	_gear_key = key
	for n in [_cont, _straps, _tool]:
		if n:
			(n as Node).queue_free()
	_cont = null
	_straps = null
	_tool = null
	_cont_shells = []
	var c := Gear.container()
	match String(c.kind):
		"hand":
			_cont = Gear.container_model(Gear.container_tier())
			var wide := String(c.id) == "kosar"
			_cont.scale = Vector3.ONE * (0.74 if wide else 0.85)
			_cont_base = Vector3(-0.34, -0.47, -0.6) if wide else Vector3(-0.3, -0.46, -0.55)
			_cont.rotation = Vector3(0.28, 0.5, 0.06)
		"sack":
			_cont = Gear.container_model(Gear.container_tier())
			_cont.scale = Vector3.ONE * 0.85
			_cont_base = Vector3(-0.35, -0.55, -0.56)
			_cont.rotation = Vector3(0.18, 0.4, 0.1)
		"back":
			# the back basket is behind us: only its straps show when we look down
			_straps = Node3D.new()
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for sx in [-1.0, 1.0]:
				MeshLib.tube_into(st, [Vector3(sx * 0.17, -0.25, 0.03), Vector3(sx * 0.16, -0.36, -0.08),
					Vector3(sx * 0.13, -0.62, -0.12), Vector3(sx * 0.12, -0.86, -0.06)], 0.022, 0.02, Color(0.32, 0.18, 0.09), 6)
			_straps.add_child(MeshLib.mi(st.commit(), MeshLib.vc(0.7)))
			_view.add_child(_straps)
	if _cont:
		_cont.position = _cont_base
		_cont_shells = Gear.add_shells(_cont, 16, 9)
		_view.add_child(_cont)
	if Gear.tool_tier() > 0:
		_tool = Node3D.new()
		var m := Gear.tool_model(Gear.tool_tier())
		_tool.add_child(m)
		_tool.add_child(_make_fist())
		_tool.position = _tool_base()
		_tool.rotation = Vector3(-0.38, 0.22, 0.0)
		_view.add_child(_tool)
	Gear.no_shadows(_view, 4)
	_update_fill()

func _tool_base() -> Vector3:
	return Vector3(0.25, -0.36, -0.32)

## A gloved fist round a tool's grip, with the sleeve behind it.
func _make_fist() -> Node3D:
	var look := CharRig.sanitize(Game.settings.look)
	var bare: bool = look.top == "triko"
	var glove := MeshLib.std(Color(0.36, 0.62, 0.3), 0.35)
	var n := Node3D.new()
	var fist := MeshLib.sphere(0.042, glove, Vector3(0, 0, 0.0), 14)
	fist.scale = Vector3(1.1, 1.05, 1.5)
	n.add_child(fist)
	n.add_child(MeshLib.cyl(0.046, 0.04, 0.05, glove, Vector3(0.01, -0.01, 0.07), Vector3(1.4, 0, 0), 14))
	var sleeve := MeshLib.std(Color.html(look.skin), 0.6) if bare else MeshLib.std(Color.html(look.top_color), 0.8)
	n.add_child(MeshLib.cyl(0.04, 0.046, 0.32, sleeve, Vector3(0.03, -0.05, 0.24), Vector3(1.35, 0, 0.1), 12))
	return n

## A mitten hand and sleeve in the player's own colours.
func _make_hand() -> Node3D:
	# a green rubber work glove, palm up, with the sleeve (or bare arm) behind it
	var look := CharRig.sanitize(Game.settings.look)
	var skin := MeshLib.std(Color.html(look.skin), 0.6)
	var sleeve_col := Color.html(look.top_color)
	var bare: bool = look.top == "triko"
	var glove := MeshLib.std(Color(0.36, 0.62, 0.3), 0.35)
	var n := Node3D.new()
	var palm := MeshLib.sphere(0.05, glove, Vector3.ZERO, 16)
	palm.scale = Vector3(1.15, 0.5, 1.2)
	n.add_child(palm)
	for i in 4:
		var f := CapsuleMesh.new()
		f.radius = 0.0125
		f.height = 0.062 - absf(i - 1.5) * 0.008
		f.radial_segments = 10
		f.rings = 4
		var fx := -0.034 + i * 0.0225
		n.add_child(MeshLib.mi(f, glove, Vector3(fx, 0.006, -0.074), Vector3(-PI / 2 + 0.42, 0.0, 0.0)))
	var th := CapsuleMesh.new()
	th.radius = 0.014
	th.height = 0.055
	th.radial_segments = 10
	th.rings = 4
	n.add_child(MeshLib.mi(th, glove, Vector3(-0.058, 0.014, -0.022), Vector3(-PI / 2 + 0.6, 0.7, 0.0)))
	n.add_child(MeshLib.cyl(0.05, 0.044, 0.05, glove, Vector3(0.03, -0.034, 0.07), Vector3(1.25, 0, 0.25), 14))
	var arm := MeshLib.cyl(0.04, 0.045, 0.3, skin if bare else MeshLib.std(sleeve_col, 0.8), Vector3(0.06, -0.06, 0.16), Vector3(1.25, 0, 0.25), 12)
	n.add_child(arm)
	for c in n.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(c as GeometryInstance3D).layers = 4
	return n

func refresh_look() -> void:
	rig.set_look(Game.settings.look)
	for m in rig.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).layers = 2
	if _hand:
		var vis := _hand.visible
		_hand.queue_free()
		_hand = _make_hand()
		_hand.position = HAND_POS
		_hand.visible = vis
		_view.add_child(_hand)
	_gear_key = ""
	refresh_gear()

func _update_fill() -> void:
	if _cont == null:
		return
	var k := clampf(bucket_kg / capacity(), 0.0, 1.0)
	Gear.set_fill(_cont, k, mini(bucket.size(), _cont_shells.size()), _cont_shells)

func _update_view(dt: float) -> void:
	# the container swings a little as we walk and dips when crouching
	var sway := Vector3(sin(_bob * 0.5) * 0.015, -absf(sin(_bob)) * 0.02, 0) * moving
	var low := 0.06 if crouching else 0.0
	if _cont:
		_cont.position = _cont.position.lerp(_cont_base + Vector3(0, -low, 0) + sway, minf(1.0, dt * 10.0))
	if _tool:
		_tool.visible = not inspecting()
		var off := Vector3(-sway.x, sway.y * 0.6 - low, 0)
		var rx := 0.0
		if _tool_t >= 0.0:
			_tool_t += dt
			if _tool_sweep:
				# push the rake out, then draw it back in
				var k := clampf(_tool_t / 0.75, 0.0, 1.0)
				var out := sin(minf(1.0, k * 2.5) * PI * 0.5)
				var back := smoothstep(0.35, 1.0, k)
				off += Vector3(0, -0.05 * out * (1.0 - back), -0.22 * out * (1.0 - back) + 0.06 * back * (1.0 - k))
				rx = -0.28 * out * (1.0 - back)
				if k >= 1.0:
					_tool_t = -1.0
			else:
				var k := clampf(_tool_t / 0.42, 0.0, 1.0)
				var th := sin(k * PI)
				off += Vector3(-0.03 * th, -0.04 * th, -0.16 * th)
				rx = -0.22 * th
				if k >= 1.0:
					_tool_t = -1.0
		_tool.position = _tool.position.lerp(_tool_base() + off, minf(1.0, dt * 18.0))
		_tool.rotation.x = lerpf(_tool.rotation.x, -0.38 + rx, minf(1.0, dt * 18.0))
	if not inspecting():
		return
	_insp_t += dt
	if _insp_model:
		# head to the left, the spiral turned up towards your eyes, turning it slowly in the fingers
		var sc: float = float(held.get("mm", 30.0)) / 1000.0
		var turn := PI * 0.5 + sin(_insp_t * 0.6) * 0.45
		var tilt := 0.85 + sin(_insp_t * 0.45) * 0.1
		_insp_model.basis = (Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, turn)).scaled(Vector3.ONE * sc)
		# picked-up snails pull in, then peek out after a while
		var body := _insp_model.get_node("Body") as GeometryInstance3D
		var r := 1.0 if _insp_t < 2.2 else clampf(1.0 - (_insp_t - 2.2) * 0.35, 0.55, 1.0)
		body.set_instance_shader_parameter("retract", r)
		body.set_instance_shader_parameter("crawl", (1.0 - r) * 0.6)
	if _ring_t >= 0.0:
		_ring_step(dt)

func _shell_centre() -> Vector3:
	# in the held model's frame (metres at real size)
	var mm: float = held.get("mm", 30.0)
	return _insp_model.transform * (MeshLib.SHELL_POS) if _insp_model else Vector3(0, mm * 0.0005, 0)

## The host gave us the snail: hold it up close.
func begin_inspect(d: Dictionary) -> void:
	held_id = int(d.id)
	held = d
	ring_result = ""
	_insp_t = 0.0
	pending_pick = 0
	candidate = null
	for c in _insp.get_children():
		c.queue_free()
	_insp_model = Snail.make_model(float(d.mm), int(d.sp), float(d.seed), true)
	_insp.add_child(_insp_model)
	_ring = MeshLib.gauge_ring()
	_ring.rotation = Vector3(-PI / 2 + 0.55, 0.0, 0.0)
	_ring.visible = false
	_insp.add_child(_ring)
	_ring_t = -1.0
	for c in _insp.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(c as GeometryInstance3D).layers = HELD_LAYER
	_hand.visible = true
	Game.play("pick", -3.0, randf_range(0.95, 1.08))
	rig.play("inspect", 0.2)
	if Gear.auto_ring():
		# the scoop's own 30 mm ring tells the size straight away
		_ring_test()

func end_inspect() -> void:
	held_id = 0
	held = {}
	_ring_t = -1.0
	for c in _insp.get_children():
		c.queue_free()
	_insp_model = null
	_ring = null
	_hand.visible = false
	rig.play("idle", 0.25)

func _keep() -> void:
	var w := Snail.weight_g(float(held.mm), int(held.sp)) / 1000.0
	if bucket_kg + w > capacity() + 0.001:
		said.emit("note_full", null)
		return
	said.emit("keep", held_id)
	Game.play("plop", -4.0, randf_range(0.9, 1.1))
	end_inspect()

func _put_back() -> void:
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var p := position + fwd * 0.55
	p.y = world.ground_y(p.x, p.z)
	said.emit("drop", {"id": held_id, "pos": p, "yaw": randf() * TAU})
	Game.play("slide", -8.0, 1.2)
	end_inspect()

func _ring_test() -> void:
	_ring_t = 0.0
	_ring.visible = true
	ring_result = ""
	Game.play("click", -10.0, 1.3)

## The ring drops over the shell: it stops on a big enough shell and slips past a small one.
func _ring_step(dt: float) -> void:
	_ring_t += dt
	var mm: float = held.mm
	var c := _shell_centre()
	var shell_r := mm * 0.0005
	var top := c + Vector3(0, 0.035, 0)
	var catch_y := c.y + sqrt(maxf(0.0, shell_r * shell_r - 0.015 * 0.015)) * 0.9
	var legal := mm >= Game.LEGAL_MM
	var y: float
	var k := minf(1.0, _ring_t / 0.55)
	k = k * k
	if legal:
		y = lerpf(top.y, catch_y, k)
		if _ring_t >= 0.55 and ring_result == "":
			ring_result = "ok"
			Game.play("clink", -4.0, 1.0)
			said.emit("ring", "ok")
		if _ring_t > 0.55:
			y += sin((_ring_t - 0.55) * 30.0) * 0.0015 * exp(-(_ring_t - 0.55) * 8.0)
	else:
		y = lerpf(top.y, c.y - shell_r - 0.012, k)
		if _ring_t >= 0.55 and ring_result == "":
			ring_result = "small"
			Game.play("slide", -6.0, 1.4)
			said.emit("ring", "small")
	_ring.position = Vector3(c.x, y, c.z)
	if _ring_t > 2.4:
		_ring.visible = false
		_ring_t = -1.0

func _update_rig() -> void:
	if inspecting():
		rig.play("inspect", 0.2)
		return
	var a := "idle"
	if crouching:
		a = "crouch_walk" if moving > 0.1 else "crouch"
	elif moving > 0.1:
		a = "run" if sprinting else "walk"
	rig.play(a, 0.2, clampf(moving, 0.6, 1.3) if a != "idle" and a != "crouch" else 1.0)

## What other players need to draw us.
func net_state() -> Array:
	return [position, yaw, pitch, rig.current_anim(), lamp_on, inspecting(), clampf(bucket_kg / capacity(), 0.0, 1.0), crouching]
