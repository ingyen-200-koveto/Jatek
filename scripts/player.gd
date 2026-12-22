class_name Player
extends CharacterBody3D
## The local picker in first person: walking, careful steps, the headlamp, picking snails up into
## the team's container with the team's picking tool, and stepping on snails.

const EYE := 1.12
const EYE_CROUCH := 0.74
const HAND_POS := Vector3(0.03, -0.135, -0.30)    # the palm the held snail sits on
const HIP_POS := Vector3(0.24, -0.44, -0.20)      # where the empty right hand comes from, out of view
const ELBOW_L := Vector3(-0.34, -0.56, 0.02)      # the elbows, from the eyes
const ELBOW_R := Vector3(0.27, -0.52, 0.12)
const HOLD_T := 0.75                   # a picked snail sits in your palm this long, then goes in the bucket
const INSPECT_K := 2.7                 # how much bigger the held snail looks (held close to the face)
const INSPECT_LIGHT := 0.5             # the held snail's own light (see _ready)
const SPILL_LIGHT := 0.26              # what the headlamp spills on our hands and the bucket
const HELD_LAYER := 8

var world: World
var field: SnailField
var enabled := true                    # false while a menu covers the screen
var camera: Camera3D
var lamp: SpotLight3D
var _insp_lamp: SpotLight3D
var _spill: SpotLight3D
var rig: CharRig
var yaw := 0.0
var pitch := -0.1
var crouching := false
var sprinting := false
var lamp_on := false
var surface := "grass"
var moving := 0.0                      # 0..1 how fast we walk compared to full speed
var deep := 0.0                        # 0..1 how deep in mud we stand
var wade := 0.0                        # how deep in open water we stand (m)

# bucket, as the host keeps it: [[mm, species], ...]
var bucket: Array = []
var bucket_kg := 0.0

# looking and holding
var candidate: Snail
var held_id := 0
var held := {}                         # the held snail's data
var prompt := ""
var near_van := false
var use_target := {}                   # something in the world to use with E (a hatch…)
var fx := {}                           # mushroom effects on us: kind -> seconds left
var fx_len := {}                       # kind -> how long it lasts in all (for the HUD bar)
var pending_pick := 0
var bucket_lost := false               # a deer ran off with our container
var lost_at := Vector3.INF             # where it dropped it (INF while the deer still has it)
var _pending_t := 0.0

var _view: Node3D
var _cont: Node3D                      # the container in view (none for the back basket and the cart)
var _cont_shells: Array = []
var _cont_base := Vector3(-0.23, -0.16, -0.5)   # the left fist, from the eyes (turns with us, half follows the pitch)
var _cont_scale := 0.72
var _cont_yaw := 0.12                  # the handle runs across, under the four fingers
var _bar := "wire"                     # how the left hand closes: round a wire, a wooden grip, a sack's neck
var _lhand: FpHand                     # the left hand round the handle, with its sleeve
var _hang := 0.3                       # fist to the container's bottom
var _grip_prev := Vector3.INF
var _grip_vel := Vector3.ZERO
var _swing := Vector2.ZERO
var _swing_v := Vector2.ZERO
var _tool: Node3D
var _tool_hand: FpHand                 # the right hand round the tool
var _tool_t := -1.0                    # clock of a pick thrust or a rake sweep
var _tool_sweep := false
var _gear_key := ""
var _hand: FpHand                      # the right hand that picks up and holds the snail
var _hand_from := Transform3D()        # where it was when the snail came into it
var _away_t := -1.0                    # clock of the hand taking the snail off to the container (or putting it back)
var _away_to := Vector3.ZERO
var _insp: Node3D
var _insp_model: Node3D
var _insp_t := 0.0
var _step_acc := 0.0
var _step_side := 1.0
var _bob := 0.0
var _eye := EYE
var _sens := 0.0022
var _wave_cd := 0.0
var _hint_t := 0.0
var _wall_k := 0.0                     # 0..1: how close a wall is in front (the gear pulls in so it doesn't go through)
var slip_t := -1.0                     # >= 0 while we lie in the mud after slipping (seconds into it)
var _slip_cd := 0.0
var _slip_v := Vector3.ZERO
const SLIP_LEN := 1.9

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
	# The beam is narrow and points ahead: what we carry only catches its spill.
	_spill = SpotLight3D.new()
	_spill.position = lamp.position
	_spill.rotation = Vector3(-0.55, 0.0, 0.0)
	_spill.light_color = lamp.light_color
	_spill.spot_angle = 68.0
	_spill.spot_angle_attenuation = 0.5
	_spill.spot_range = 1.6
	_spill.spot_attenuation = 0.6
	_spill.light_cull_mask = 4
	_spill.light_specular = 0.6
	_spill.light_energy = 0.0
	camera.add_child(_spill)
	_build_view()
	Game.settings_changed.connect(func(): camera.fov = float(Game.settings.fov))
	Game.graphics_changed.connect(_gfx)
	_gfx()

func spawn_at(p: Vector3, facing: float) -> void:
	position = Vector3(p.x, world.floor_y(p.x, p.z), p.z)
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

## The deer took our container (or we got it back): empty-handed until then.
func set_lost(on: bool) -> void:
	bucket_lost = on
	if not on:
		lost_at = Vector3.INF
	_apply_lost()

func _apply_lost() -> void:
	if _cont:
		_cont.visible = not bucket_lost
	if _lhand:
		_lhand.visible = not bucket_lost

func set_lamp(on: bool) -> void:
	lamp_on = on
	var l: Array = Game.LAMP[Game.lv.lamp]
	lamp.light_energy = l[0] if on else 0.0
	_insp_lamp.light_energy = INSPECT_LIGHT if on else 0.0
	_spill.light_energy = SPILL_LIGHT if on else 0.0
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
		pitch = clampf(pitch - e.relative.y * s * (-1.0 if Game.settings.invert_y else 1.0), -1.4, 1.3)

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
		pitch = clampf(pitch - look.y * dt * 2.0 * float(Game.settings.sens) * (-1.0 if Game.settings.invert_y else 1.0), -1.4, 1.3)
		_actions()
	rotation.y = yaw
	# eye height: crouching, a soft bob while walking
	_eye = move_toward(_eye, (EYE_CROUCH if crouching else EYE) - 0.05 * deep, dt * 2.2)
	_bob += dt * moving * (11.0 if sprinting else 8.0) * (0.7 if crouching else 1.0)
	var bk := 1.0 if Game.settings.bob else 0.0
	camera.position = Vector3(sin(_bob * 0.5) * 0.012 * moving * bk, _eye + absf(sin(_bob)) * 0.028 * moving * bk, 0)
	camera.rotation = Vector3(pitch, 0, sin(_bob * 0.5) * 0.004 * moving * bk)
	if slip_t >= 0.0:
		# feet out front, down on our back looking at the rain, then up again
		slip_t += dt
		var down := clampf(slip_t / 0.28, 0.0, 1.0)
		down = down * down
		var up := clampf((slip_t - (SLIP_LEN - 0.55)) / 0.55, 0.0, 1.0)
		var k := down * (1.0 - up * up * (3.0 - 2.0 * up))
		camera.position.y = lerpf(_eye, 0.32, k)
		camera.position.z = lerpf(0.0, 0.45, k)
		camera.rotation.x = lerpf(pitch, 1.15, k)
		camera.rotation.z = 0.28 * k * sin(slip_t * 2.0 + 0.5)
		if slip_t >= SLIP_LEN:
			slip_t = -1.0
	_update_look()
	_update_view(dt)
	_update_rig()
	for k in fx.keys():
		fx[k] = float(fx[k]) - dt
		if float(fx[k]) <= 0.0:
			fx.erase(k)
			fx_len.erase(k)
			Game.play("plop", -12.0, 0.7)

## Down in the mud: a few snails fly out of the container (main sends them to the host).
func slip() -> void:
	slip_t = 0.0
	_slip_cd = 6.0
	_slip_v = Vector3(velocity.x, 0, velocity.z) * 1.1
	sprinting = false
	Game.play("plop", -1.0, 0.45)
	Game.play("step_mud%d" % (randi() % 3 + 1), 0.0, 0.8)
	said.emit("slip", position)

## A mushroom took effect (eating another of the same kind adds to the time left).
func add_fx(k: String, secs: float) -> void:
	var left := minf(float(fx.get(k, 0.0)) + secs, secs * 2.0)
	fx[k] = left
	fx_len[k] = maxf(left, float(fx_len.get(k, 0.0)))

func _actions() -> void:
	if slip_t >= 0.0:
		return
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
		return
	if Input.is_action_just_pressed("interact"):
		if near_van:
			if bucket.size() > 0:
				said.emit("sell", null)
			elif _wave_cd <= 0.0:
				_wave_cd = 2.5
				said.emit("empty_van", null)
			return
		if not candidate and not use_target.is_empty():
			if not bool(use_target.get("off", false)):
				said.emit("use", use_target.id)
			return
		if candidate and bucket_lost:
			said.emit("no_bucket", null)
			return
		if candidate and pending_pick == 0:
			if is_full() and not Snail.is_rare(candidate.species):
				said.emit("note_full", null)
				return
			pending_pick = candidate.id
			_pending_t = 1.5
			rig.play("pick", 0.1)
			_tool_t = 0.0
			_tool_sweep = Gear.sweeps()
			if Gear.sweeps():
				Game.play("slide", -7.0, 0.7)
				said.emit("rake", candidate.id)
			else:
				said.emit("pick", candidate.id)

# --- moving ----------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if world == null:
		return
	var input := Vector2.ZERO
	# a snail in the palm does not stop you: walk on while it goes into the bucket
	if enabled and slip_t < 0.0:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	crouching = enabled and Input.is_action_pressed("crouch")
	deep = world.deep_mud(position.x, position.z)
	# nobody runs through deep mud: every step sucks at the boots
	sprinting = enabled and Input.is_action_pressed("sprint") and not crouching and input.y < -0.3 and deep < 0.4
	var speed: float = Game.SPEED[Game.lv.boots] * float(Gear.container().speed)
	if sprinting:
		speed *= 1.55
	if crouching:
		speed *= 0.42
	surface = world.surface(position.x, position.z)
	if deep > 0.02:
		var hold: float = Game.DEEP_MUD[Game.lv.boots]
		# the pull comes and goes with each step
		hold *= 0.85 + 0.3 * absf(sin(_bob * 0.5))
		speed *= lerpf(Game.MUD_SLOW[Game.lv.boots], hold, deep)
	elif surface == "mud":
		speed *= Game.MUD_SLOW[Game.lv.boots]
	wade = world.water_depth(position.x, position.z) if world.floor_y(position.x, position.z) <= world.ground_y(position.x, position.z) + 0.01 else 0.0
	if wade > 0.03:
		speed *= lerpf(0.85, 0.5, clampf(wade / 0.4, 0.0, 1.0))
	var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
	var want := dir * speed
	var acc := 14.0 if input.length() > 0.05 else 10.0
	velocity.x = move_toward(velocity.x, want.x, acc * dt)
	velocity.z = move_toward(velocity.z, want.z, acc * dt)
	_slip_cd -= dt
	if slip_t >= 0.0:
		# still sliding on along the mud for a moment
		_slip_v = _slip_v.move_toward(Vector3.ZERO, dt * 3.5)
		velocity.x = _slip_v.x
		velocity.z = _slip_v.z
	elif sprinting and moving > 0.8 and (surface == "mud" or deep > 0.08) and _slip_cd <= 0.0 and not fx.has("feather"):
		# running on mud: now and then the boots go out from under you (better boots grip better)
		var rate: float = [0.55, 0.3, 0.14][clampi(Game.lv.boots, 0, 2)]
		if randf() < rate * dt:
			slip()
	velocity.y = 0.0
	var before := position
	move_and_slide()
	var gy := world.floor_y(position.x, position.z)
	position.y = gy - 0.07 * deep          # boots sink in
	var moved := Vector2(position.x - before.x, position.z - before.z).length()
	moving = clampf(moved / dt / 3.5, 0.0, 1.4)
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
	if surface == "mud" or deep > 0.2 or wade > 0.03:
		snd = "step_mud%d" % (randi() % 3 + 1)
	elif world.floor_y(position.x, position.z) > world.ground_y(position.x, position.z) + 0.05:
		snd = "step_grass%d" % (randi() % 4 + 1)    # planks
	var pitch := randf_range(0.9, 1.1) * (0.85 if surface == "road" else 1.0)
	if wade > 0.03:
		vol += 2.0
		pitch *= 1.15
	if deep > 0.2:
		# a deep, slow squelch
		vol += 3.0 * deep
		pitch *= 1.0 - 0.25 * deep
	if fx.has("feather"):
		vol -= 9.0      # light as a feather
	Game.play(snd, vol, pitch)
	said.emit("step", [foot, surface, crouching])
	if crouching or fx.has("feather"):
		return
	field.scare_near(position, 1.8 if sprinting else 0.7, 1.0)
	for s in field.under_foot(foot, 0.2 if sprinting else 0.13):
		var sn := s as Snail
		sn.state = Snail.State.GONE
		sn.visible = false
		Game.play("crunch", -2.0, randf_range(0.9, 1.1))
		world.splat(sn.position, randf() * TAU)
		said.emit("squash", sn.id)

# --- looking at things -----------------------------------------------------------------------

func _update_look() -> void:
	near_van = Vector2(position.x - world.scale_pos.x, position.z - world.scale_pos.z).length() < 2.6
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
	use_target = world.interactable(from, dir) if enabled and not inspecting() else {}
	if inspecting():
		prompt = Game.t("inspect_keys")
	elif near_van:
		prompt = Game.t("prompt_sell") % Game.fmt_kg(bucket_kg) if bucket.size() > 0 else Game.t("prompt_sell_empty")
	elif bucket_lost and (candidate or lost_at == Vector3.INF):
		prompt = Game.t("prompt_lost")
	elif candidate:
		prompt = Game.t("prompt_full") if is_full() else Game.t(String(Gear.tool().get("prompt", "prompt_pick")))
	elif not use_target.is_empty():
		prompt = Game.t(String(use_target.prompt))
		if use_target.has("arg"):
			prompt = prompt % Game.t(String(use_target.arg))
	else:
		prompt = ""

# --- first-person view: bucket, hand, held snail -----------------------------------------------

## Hands and container in view, or empty-handed (walking about the base).
func show_hands(on: bool) -> void:
	if _view:
		_view.visible = on

func _build_view() -> void:
	_view = Node3D.new()
	camera.add_child(_view)
	_make_hand()
	_insp = Node3D.new()
	_insp.scale = Vector3.ONE * INSPECT_K
	_view.add_child(_insp)
	refresh_gear()

## Builds the container and tool we hold, from what the team has bought.
func refresh_gear() -> void:
	var key := "%d/%d" % [Gear.container_tier(), Gear.tool_tier()]
	if key == _gear_key or _view == null:
		return
	_gear_key = key
	for n in [_cont, _lhand, _tool, _tool_hand]:
		if n:
			(n as Node).queue_free()
	_cont = null
	_lhand = null
	_tool = null
	_tool_hand = null
	_cont_shells = []
	var c := Gear.container()
	match String(c.kind):
		"hand":
			# a bucket or basket hanging from the left fist by its handle
			_cont = Gear.container_model(Gear.container_tier())
			var wide := String(c.id) == "kosar"
			_cont_scale = 0.62 if wide else 0.72
			_cont_base = Vector3(-0.25, -0.15, -0.55) if wide else Vector3(-0.23, -0.16, -0.5)
			_cont_yaw = 0.12
			_bar = "wood" if String(c.id) == "zomanc" else "wire"
		"sack":
			# the sack held by its tied neck
			_cont = Gear.container_model(Gear.container_tier())
			_cont_scale = 0.7
			_cont_base = Vector3(-0.24, -0.19, -0.5)
			_cont_yaw = 0.5
			_bar = "neck"
		# the back basket and the hand cart stay out of sight behind us
	if _cont:
		_cont.top_level = true
		_hang = float(_cont.get_meta("grip", 0.4)) * _cont_scale
		_cont_shells = Gear.add_shells(_cont, 16, 9)
		_view.add_child(_cont)
		_lhand = FpHand.make(true, _look())
		_lhand.size = HAND_K
		_lhand.pose(_bar, true)
		_lhand.top_level = true
		_view.add_child(_lhand)
		_grip_prev = Vector3.INF
		_swing = Vector2.ZERO
		_swing_v = Vector2.ZERO
	if Gear.tool_tier() > 0:
		_tool = Node3D.new()
		var m := Gear.tool_model(Gear.tool_tier())
		_tool.add_child(m)
		_tool.position = _tool_base()
		_tool.rotation = Vector3(TOOL_PITCH, 0.26, 0.0)
		_view.add_child(_tool)
		_tool_hand = FpHand.make(false, _look())
		_tool_hand.size = HAND_K
		_tool_hand.pose(_tool_bar(), true)
		_tool_hand.top_level = true
		_view.add_child(_tool_hand)
	Gear.no_shadows(_view, 4)
	_update_fill()
	_apply_lost()

const TOOL_PITCH := -0.16

func _tool_base() -> Vector3:
	# the right fist low on the right, the tool reaching in towards the middle of the view
	return Vector3(0.2, -0.2, -0.38)

const HAND_K := 0.9                    # the hands on the gear, a little smaller like the gear itself
const SNAIL_AT := Vector3(0.012, -0.016, -0.088)   # where in the palm the snail sits (hand space)
const PALM_K := 1.2                    # the palm held up to the face with the snail in it

func _tool_bar() -> String:
	return "tongs" if String(Gear.tool().id) == "csipesz" else "tool"

func _look() -> Dictionary:
	return CharRig.sanitize(Game.settings.look)

func _make_hand() -> void:
	_hand = FpHand.make(false, _look())
	_hand.size = PALM_K
	_hand.visible = false
	_view.add_child(_hand)

## The right hand in the camera's space with the middle of its palm (or its closed fingertips) at p.
static func _palm_up(p: Vector3) -> Transform3D:
	var b := Basis(Vector3.UP, 0.46) * Basis(Vector3.RIGHT, 0.44) * Basis(Vector3.BACK, PI - 0.12)
	return Transform3D(b.scaled(Vector3.ONE * PALM_K), p - b * Vector3(-0.002, -0.014, -0.072) * PALM_K)

static func _palm_down(p: Vector3) -> Transform3D:
	var b := Basis(Vector3.UP, 0.34) * Basis(Vector3.RIGHT, -0.2) * Basis(Vector3.BACK, 0.3)
	return Transform3D(b.scaled(Vector3.ONE * PALM_K), p - b * Vector3(-0.02, -0.05, -0.135) * PALM_K)

## The bare right hand: reaches out and closes on the snail, turns over with it in the palm, and
## takes it off to the container.
func _right_hand(dt: float) -> void:
	var elbow := camera.global_transform * ELBOW_R
	if inspecting():
		var k := clampf(_insp_t / 0.3, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		_hand.visible = true
		var to := _palm_up(HAND_POS + Vector3(0, sin(_insp_t * 1.3) * 0.0025, 0))
		_hand.transform = _hand_from.interpolate_with(to, k)
		_hand.pose("palm", false, "pinch", 1.0 - k)
		# the snail rides along and comes up to the eyes as the palm turns over
		var at := _hand.transform * SNAIL_AT
		_insp.position = at.lerp(at + Vector3(0, 0.012, 0), k)
		_insp.scale = Vector3.ONE * lerpf(1.7, INSPECT_K, k)
	elif _away_t >= 0.0:
		_away_t += dt
		var k := clampf(_away_t / 0.26, 0.0, 1.0)
		var b := _palm_up(_away_to)
		b.basis = Basis(Vector3.BACK, 1.1) * b.basis
		_hand.transform = _hand_from.interpolate_with(b, k * k)
		_hand.pose("rest")
		_insp.position = _hand.transform * (SNAIL_AT + Vector3(0, -0.05 * k, 0))
		if k >= 1.0:
			_away_t = -1.0
			_hand.visible = false
			for c in _insp.get_children():
				c.queue_free()
	elif _tool == null and _tool_t >= 0.0:
		_tool_t += dt
		var k := clampf(_tool_t / 0.42, 0.0, 1.0)
		var th := sin(k * PI)
		_hand.visible = true
		_hand.pose("pinch" if k > 0.4 else "reach")
		_hand.transform = _palm_down(HIP_POS).interpolate_with(_palm_down(Vector3(0.04, -0.25, -0.55)), th)
		elbow = camera.global_transform * ELBOW_R.lerp(Vector3(0.32, -0.36, 0.14), th)
		if k >= 1.0:
			_tool_t = -1.0
			_hand.visible = false
	else:
		_hand.visible = false
	if _hand.visible:
		_hand.aim(elbow)

func refresh_look() -> void:
	rig.set_look(Game.settings.look)
	for m in rig.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).layers = 2
	if _hand:
		_hand.queue_free()
		_make_hand()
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
	# up against a wall, the bucket and the tool come in close and drop a little instead of going through it
	var want_k := 0.0
	if is_inside_tree():
		var eye := camera.global_position
		var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
		var q := PhysicsRayQueryParameters3D.create(eye + Vector3(0, -0.15, 0), eye + Vector3(0, -0.15, 0) + fwd * 0.95, 1)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var d := (hit.position as Vector3).distance_to(eye + Vector3(0, -0.15, 0))
			want_k = clampf((0.9 - d) / 0.55, 0.0, 1.0)
	_wall_k = move_toward(_wall_k, want_k, dt * 4.0)
	var pull := Vector3(0, -0.2, 0.3) * (_wall_k * _wall_k * (3.0 - 2.0 * _wall_k))
	if _cont:
		_carry(dt, sway + Vector3(0, -low, 0) + pull)
	if _tool:
		_tool.visible = not inspecting()
		var off := Vector3(-sway.x, sway.y * 0.6 - low, 0) + pull
		var rx := 0.0
		if _tool_t >= 0.0:
			_tool_t += dt
			if _tool_sweep and String(Gear.tool().id) == "gereblye":
				# the rake: reach right out, bite into the grass, then two short pulls back towards
				# your feet with the tines scraping from side to side
				var k := clampf(_tool_t / 0.9, 0.0, 1.0)
				var out := sin(minf(1.0, k * 3.0) * PI * 0.5)
				var back := smoothstep(0.3, 1.0, k)
				var pulls := sin(clampf((k - 0.3) / 0.7, 0.0, 1.0) * PI * 2.0)
				off += Vector3(0.05 * pulls * (1.0 - k), -0.09 * out * (1.0 - back), -0.3 * out * (1.0 - back) + 0.08 * back * (1.0 - k))
				rx = -0.42 * out * (1.0 - back) + 0.1 * back * (1.0 - k)
				_tool.rotation.z = lerpf(_tool.rotation.z, 0.18 * pulls * (1.0 - k), minf(1.0, dt * 14.0))
				if k >= 1.0:
					_tool_t = -1.0
			elif _tool_sweep:
				# the scoop: dip the lip under the snails, tip it up and lift
				var k := clampf(_tool_t / 0.6, 0.0, 1.0)
				var dip := sin(minf(1.0, k * 2.2) * PI * 0.5)
				var lift := smoothstep(0.45, 1.0, k)
				off += Vector3(0, -0.07 * dip * (1.0 - lift) + 0.05 * lift * (1.0 - k), -0.2 * dip * (1.0 - lift))
				rx = -0.32 * dip * (1.0 - lift) + 0.3 * lift * (1.0 - k)
				if k >= 1.0:
					_tool_t = -1.0
			else:
				var k := clampf(_tool_t / 0.42, 0.0, 1.0)
				var th := sin(k * PI)
				off += Vector3(-0.03 * th, -0.04 * th, -0.16 * th)
				rx = -0.22 * th
				if k >= 1.0:
					_tool_t = -1.0
		if _tool_t < 0.0:
			_tool.rotation.z = lerpf(_tool.rotation.z, 0.0, minf(1.0, dt * 10.0))
		_tool.position = _tool.position.lerp(_tool_base() + off, minf(1.0, dt * 18.0))
		_tool.rotation.x = lerpf(_tool.rotation.x, TOOL_PITCH + rx, minf(1.0, dt * 18.0))
		_tool_hand.visible = _tool.visible
		if _tool.visible:
			_tool_hand.hold(_tool.global_position, -_tool.global_basis.z, camera.global_transform * ELBOW_R, _tool_bar())
	_right_hand(dt)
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
	if _insp_t >= Gear.hold_t():
		_keep()

## The container hangs plumb from the left fist and swings like a pendulum when the fist speeds up,
## slows down or turns. The fist turns with us and follows half of the look up or down, so the
## container stays in view while we look at the ground in front of our feet.
func _carry(dt: float, off: Vector3) -> void:
	var yaw_b := Basis(Vector3.UP, yaw)
	var eye := camera.global_position
	var grip := eye + yaw_b * (Basis(Vector3.RIGHT, pitch * 0.55) * _cont_base + off)
	if _grip_prev == Vector3.INF or dt <= 0.0:
		_grip_prev = grip
		_grip_vel = Vector3.ZERO
	var vel := (grip - _grip_prev) / maxf(dt, 0.001)
	_grip_prev = grip
	var acc := ((vel - _grip_vel) / maxf(dt, 0.001)).limit_length(14.0)
	_grip_vel = vel
	var la := yaw_b.inverse() * acc
	var w2 := 9.8 / maxf(_hang, 0.12)
	var push := Vector2(la.z, -la.x) / maxf(_hang, 0.12)
	_swing_v += (push * 0.7 - _swing * w2 - _swing_v * 6.0) * dt
	_swing = (_swing + _swing_v * dt).clamp(Vector2(-0.3, -0.22), Vector2(0.3, 0.22))
	var tilt := yaw_b * Basis(Vector3.RIGHT, _swing.x) * Basis(Vector3.BACK, _swing.y)
	_cont.global_transform = Transform3D((tilt * Basis(Vector3.UP, _cont_yaw)).scaled(Vector3.ONE * _cont_scale),
		grip + tilt * Vector3(0, -_hang, 0))
	# four fingers under the handle, the thumb over it, the little finger outwards; round a sack's
	# neck the fist stands upright
	var bar := Vector3.DOWN if _bar == "neck" else yaw_b * Basis(Vector3.UP, _cont_yaw) * Vector3.LEFT
	_lhand.hold(grip, bar, eye + yaw_b * (Basis(Vector3.RIGHT, pitch * 0.35) * ELBOW_L + off * 0.5), _bar)

func _shell_centre() -> Vector3:
	# in the held model's frame (metres at real size)
	var mm: float = held.get("mm", 30.0)
	return _insp_model.transform * MeshLib.shell_pos(Snail.shape_of(int(held.get("sp", 0)))) if _insp_model else Vector3(0, mm * 0.0005, 0)

## The host gave us the snail: hold it up close.
func begin_inspect(d: Dictionary) -> void:
	held_id = int(d.id)
	held = d
	_insp_t = 0.0
	pending_pick = 0
	candidate = null
	for c in _insp.get_children():
		c.queue_free()
	_insp_model = Snail.make_model(float(d.mm), int(d.sp), float(d.seed), true)
	_insp.add_child(_insp_model)
	for c in _insp.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(c as GeometryInstance3D).layers = HELD_LAYER
	# it comes up from where the bare hand closed on it, or into the palm from below
	_away_t = -1.0
	_hand_from = _hand.transform if _hand.visible else _palm_up(HIP_POS)
	if _tool == null:
		_tool_t = -1.0
	Game.play("pick", -3.0, randf_range(0.95, 1.08))
	rig.play("inspect", 0.2)

func end_inspect(to_cont := false) -> void:
	held_id = 0
	held = {}
	_insp_model = null
	# off to the bucket on the left (or down out of view: back on the ground, into the back basket)
	_away_t = 0.0
	_away_to = Vector3(-0.17, -0.3, -0.44) if to_cont and _cont and not bucket_lost else HIP_POS
	_hand_from = _hand.transform
	rig.play("idle", 0.25)

func _keep() -> void:
	if not inspecting():
		return
	var w := Snail.weight_g(float(held.mm), int(held.sp)) / 1000.0
	if not Snail.is_rare(int(held.sp)) and bucket_kg + w > capacity() + 0.001:
		# it does not fit any more: back on the ground it goes
		said.emit("note_full", null)
		_put_back()
		return
	said.emit("keep", held_id)
	Game.play("plop", -4.0, randf_range(0.9, 1.1))
	end_inspect(true)

func _put_back() -> void:
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var p := position + fwd * 0.55
	p.y = world.ground_y(p.x, p.z)
	said.emit("drop", {"id": held_id, "pos": p, "yaw": randf() * TAU})
	Game.play("slide", -8.0, 1.2)
	end_inspect()

func _update_rig() -> void:
	if inspecting():
		if moving > 0.1:
			rig.play("inspect_walk", 0.2, clampf(moving, 0.6, 1.3))
		else:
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

## Graphics settings for the player's own light: no headlamp shadows when shadows are off, and
## the far end of the view a little nearer when the view distance is turned down.
func _gfx() -> void:
	lamp.shadow_enabled = int(Game.settings.shadows) >= 1
	camera.far = lerpf(350.0, 900.0, clampf((float(Game.settings.view) - 0.6) / 0.4, 0.0, 1.0))
