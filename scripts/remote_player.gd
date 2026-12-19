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
	var c := Gear.container()
	match String(c.kind):
		"hand":
			container = Gear.container_model(Gear.container_tier())
			container.scale = Vector3.ONE * (0.68 if String(c.id) == "kosar" else 0.75)
			container.position = Vector3(0, -0.24 if String(c.id) != "kosar" else -0.2, 0)
			rig.bucket_slot.add_child(container)
		"sack":
			container = Gear.container_model(Gear.container_tier())
			container.scale = Vector3.ONE * 0.72
			container.position = Vector3(0, -0.3, 0)
			rig.bucket_slot.add_child(container)
		"back":
			container = Gear.container_model(Gear.container_tier())
			container.scale = Vector3.ONE * 0.95
			container.position = Vector3(0, 0.36, 0.3)
			rig.add_child(container)
	if container:
		_shells = Gear.add_shells(container, 10, 17)
		Gear.set_fill(container, fill_k, _shown(), _shells)
		Gear.no_shadows(container)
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
	if _anim != "" and _anim != rig.current_anim():
		rig.play(_anim, 0.2)
	# the beam follows where they look
	rig.lamp.rotation.x = -PI / 2 + 0.25 + clampf(_pitch, -1.2, 0.8) * 0.9
	if _tool:
		# the tool rides in the right hand but keeps pointing ahead and down, whatever the arm does
		var down := -0.62 if Gear.sweeps() else -0.7
		if _anim == "pick":
			down -= 0.25
		_tool.global_basis = (Basis(Vector3.UP, rotation.y) * Basis(Vector3.RIGHT, down)).scaled(Vector3.ONE * 1.25)
		_tool.visible = not inspecting
