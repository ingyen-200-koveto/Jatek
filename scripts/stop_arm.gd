class_name StopArm
extends Node3D
## The STOP arm of the old school bus and its red warning lamps: when somebody goes in or out at the door the
## arm swings out and the lamps flash by turns, a little later it folds back. It stands in the bus's own space,
## at the arm's hinge on the driver's side; its lamps on the body are the bus's part "busz_villogo".

const HINGE := Vector3(3.42, 1.085, -1.225)
const OUT := -1.50                    # how far it turns away from the side (rad)
const STAY := 5.0                     # seconds it stays out once the doorway is clear

var world: World
var lamps: MeshInstance3D
var _door := Vector3.ZERO             # the doorway's middle, in the world
var _left := 0.0
var _k := 0.0                         # 0 folded back .. 1 out
var _on := -1.0

func setup(w: World, door: Vector3, body_lamps: MeshInstance3D) -> void:
	world = w
	_door = door
	lamps = body_lamps
	position = HINGE
	var arm := Gear.part("busz_stop", Vector3.ZERO, Gear.BUSZ)
	arm.name = "Arm"
	add_child(arm)

## Out with it for a while (the bus has just arrived).
func greet(secs := 7.0) -> void:
	_left = maxf(_left, secs)

func _process(dt: float) -> void:
	for p: Vector3 in world.people:
		if absf(p.y - _door.y) < 1.6 and Vector2(p.x - _door.x, p.z - _door.z).length() < 0.95:
			_left = maxf(_left, STAY)
	_left = maxf(0.0, _left - dt)
	var want := 1.0 if _left > 0.0 else 0.0
	if _k == want and _on == want:
		return
	_k = move_toward(_k, want, dt / 0.9)
	var e := _k * _k * (3.0 - 2.0 * _k)
	# it comes to the end with a small knock
	var knock := sin(clampf((_k - 0.86) / 0.14, 0.0, 1.0) * PI) * 0.06
	rotation.y = OUT * (e + (knock if want > 0.0 else 0.0))
	if _on != want:
		_on = want
		if is_instance_valid(lamps):
			lamps.set_instance_shader_parameter("on", want)
		(get_child(0) as MeshInstance3D).set_instance_shader_parameter("on", want)
