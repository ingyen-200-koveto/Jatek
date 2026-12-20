class_name RemotePlayer
extends Node3D
## Another picker on the team, drawn from the updates their game sends: their character,
## name, headlamp, the team's container and picking tool.

var peer := 0
var rig: CharRig
var container: Node3D             # null when the team pulls a handcart (main keeps that one)
var fill_k := 0.0
var _shells: Array = []
var _tool: Node3D
var _gear_key := ""
var _hang := 0.0                 # a hand-carried container: from the grip down to its origin
var _swing := Vector2.ZERO       # its pendulum tilt: x = bottom forward, y = bottom to the right
var _swing_v := Vector2.ZERO
var _grip_prev := Vector3.INF
var _grip_vel := Vector3.ZERO
var _target := Vector3.ZERO
var _yaw := 0.0
var _target_yaw := 0.0
var _pitch := 0.0
var _anim := "idle"
var _have := false
var _last := 0.0
var lamp_on := false
var inspecting := false
var crouching := false
var lost := false
var _fall_t := -1.0              # >= 0 while they lie in the mud after slipping

func setup(id: int, pname: String, look: Dictionary) -> void:
	peer = id
	rig = CharRig.new()
	add_child(rig)
	rig.build()
	rig.set_look(look)
	rig.set_name_tag(pname)
	refresh_gear()

func set_look(pname: String, look: Dictionary) -> void:
	rig.set_look(look)
	rig.set_name_tag(pname)

## Hangs the team's current container and tool on this picker.
func refresh_gear() -> void:
	var key := "%d/%d" % [Gear.container_tier(), Gear.tool_tier()]
	if key == _gear_key:
		return
	_gear_key = key
	if container:
		container.queue_free()
		container = null
	if _tool:
		_tool.queue_free()
		_tool = null
	_shells = []
	_hang = 0.0
	_swing = Vector2.ZERO
	_swing_v = Vector2.ZERO
	_grip_prev = Vector3.INF
	var c := Gear.container()
	match String(c.kind):
		"hand", "sack":
			# hangs from the left hand by its handle (or the sack by its neck), always plumb, and
			# swings a little; placed every frame in _carry()
			container = Gear.container_model(Gear.container_tier())
			var sc := 0.72 if String(c.kind) == "sack" else (0.68 if String(c.id) == "kosar" else 0.75)
			_hang = float(container.get_meta("grip", 0.4)) * sc
			container.set_meta("scale", sc)
			container.top_level = true
			add_child(container)
		"back":
			# on the spine, its near side upright against the back, held by two straps
			container = Gear.container_model(Gear.container_tier())
			container.scale = Vector3.ONE * 0.95
			container.position = Vector3(0, -0.14, 0.324)
			container.rotation.x = 0.159
			rig.back_slot.add_child(container)
	rig.set_carry_back(String(c.kind) == "back")
	if container:
		_shells = Gear.add_shells(container, 10, 17)
		Gear.set_fill(container, fill_k, _shown(), _shells)
		Gear.no_shadows(container)
		container.visible = not lost
	if Gear.tool_tier() > 0:
		_tool = Gear.tool_model(Gear.tool_tier())
		rig.hand_r_slot.add_child(_tool)
		Gear.no_shadows(_tool)

func _shown() -> int:
	return 0 if fill_k < 0.01 else clampi(int(ceil(fill_k * _shells.size())), 1, _shells.size())

## [position, yaw, pitch, anim, lamp, inspecting, container fill, crouching]
func apply_state(s: Array) -> void:
	if s.size() < 8:
		return
	_target = s[0]
	_target_yaw = float(s[1])
	_pitch = float(s[2])
	_anim = String(s[3])
	var lamp_was := lamp_on
	lamp_on = bool(s[4])
	inspecting = bool(s[5])
	crouching = bool(s[7])
	var fill := clampf(float(s[6]), 0.0, 1.0)
	if absf(fill - fill_k) > 0.001:
		fill_k = fill
		if container:
			Gear.set_fill(container, fill_k, _shown(), _shells)
	if lamp_on != lamp_was or not _have:
		var l: Array = Game.LAMP[Game.lv.lamp]
		rig.set_lamp(lamp_on, l[0] * 0.8, l[1], l[2] * 0.85, false)
	if not _have:
		position = _target
		_yaw = _target_yaw
		_have = true
	_last = Time.get_ticks_msec() / 1000.0

func _process(dt: float) -> void:
	if not _have:
		return
	position = position.lerp(_target, minf(1.0, dt * 12.0))
	_yaw = lerp_angle(_yaw, _target_yaw, minf(1.0, dt * 12.0))
	rotation.y = _yaw
	if _fall_t >= 0.0:
		# feet out front, flat on the back, then up again
		_fall_t += dt
		var down := clampf(_fall_t / 0.3, 0.0, 1.0)
		var up := clampf((_fall_t - 1.35) / 0.55, 0.0, 1.0)
		var k := down * down * (1.0 - up * up * (3.0 - 2.0 * up))
		rig.rotation.x = 1.38 * k
		rig.position.y = 0.12 * k
		if _fall_t >= 1.9:
			_fall_t = -1.0
			rig.rotation.x = 0.0
			rig.position.y = 0.0
	if _anim != "" and _anim != rig.current_anim():
		rig.play(_anim, 0.2)
	# the beam follows where they look
	rig.lamp.rotation.x = -PI / 2 + 0.25 + clampf(_pitch, -1.2, 0.8) * 0.9
	if container and _hang > 0.0:
		_carry(dt)
	if _tool:
		# the tool rides in the right hand but keeps pointing ahead and down, whatever the arm does
		var down := -0.62 if Gear.sweeps() else -0.7
		if _anim == "pick":
			down -= 0.25
		_tool.global_basis = (Basis(Vector3.UP, rotation.y) * Basis(Vector3.RIGHT, down)).scaled(Vector3.ONE * 1.25)
		_tool.visible = not inspecting

## The deer took their container (or they got it back).
func set_lost(on: bool) -> void:
	lost = on
	if container:
		container.visible = not on

## Where they look (for the deer: is it in their lamp?).
func look_dir() -> Vector3:
	return Vector3(-sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch))

func running() -> bool:
	return _anim == "run"

func fall() -> void:
	_fall_t = 0.0

## A bucket, basket or sack carried in the left hand: it hangs plumb from the palm with the handle
## running fore and aft, swings like a pendulum when the hand speeds up or slows down, and rests
## on the ground instead of sinking into it when the picker crouches.
func _carry(dt: float) -> void:
	var yaw_b := Basis(Vector3.UP, rotation.y)
	# the palm: a little way down the hand bone from the wrist, and a touch out from the hip
	var grip: Vector3 = rig.bucket_slot.global_transform * Vector3(0, 0.07, 0) + yaw_b * Vector3(-0.03, 0, 0)
	if _grip_prev == Vector3.INF or dt <= 0.0:
		_grip_prev = grip
		_grip_vel = Vector3.ZERO
	var vel := (grip - _grip_prev) / maxf(dt, 0.001)
	_grip_prev = grip
	var acc := ((vel - _grip_vel) / maxf(dt, 0.001)).limit_length(14.0)
	_grip_vel = vel
	var la := yaw_b.inverse() * acc
	var w2 := 9.8 / maxf(_hang, 0.12)
	# hand pushed forward: the load lags behind; pushed right: it lags to the left
	var push := Vector2(la.z, -la.x) / maxf(_hang, 0.12)
	_swing_v += (push - _swing * w2 - _swing_v * 5.0) * dt
	_swing = (_swing + _swing_v * dt).clamp(Vector2(-0.45, -0.3), Vector2(0.45, 0.3))
	var tilt := yaw_b * Basis(Vector3.RIGHT, _swing.x) * Basis(Vector3.BACK, _swing.y)
	var sc: float = container.get_meta("scale", 0.75)
	var o := grip + tilt * Vector3(0, -_hang, 0)
	o.y = maxf(o.y, global_position.y + 0.004)
	container.global_transform = Transform3D((tilt * Basis(Vector3.UP, PI / 2)).scaled(Vector3.ONE * sc), o)
