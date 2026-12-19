class_name RemotePlayer
extends Node3D
## Another picker on the team, drawn from the updates their game sends: their character,
## name, headlamp and bucket.

var peer := 0
var rig: CharRig
var bucket: Node3D
var _fill: Node3D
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
	bucket = MeshLib.bucket(Color(0.86, 0.42, 0.12))
	bucket.scale = Vector3.ONE * 0.75
	bucket.position = Vector3(0, -0.24, 0)
	rig.bucket_slot.add_child(bucket)
	_fill = MeshLib.cyl(0.11, 0.1, 0.02, MeshLib.std(Color(0.2, 0.13, 0.07), 0.4), Vector3(0, 0.05, 0))
	bucket.add_child(_fill)
	for c in bucket.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_look(pname: String, look: Dictionary) -> void:
	rig.set_look(look)
	rig.set_name_tag(pname)

## [position, yaw, pitch, anim, lamp, inspecting, bucket fill, crouching]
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
	_fill.visible = fill > 0.01
	_fill.position.y = 0.04 + 0.2 * fill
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
