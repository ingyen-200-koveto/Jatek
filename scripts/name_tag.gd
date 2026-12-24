class_name NameTag
extends OverHead
## A friend's name over their head: quite clear near by, fainter from afar, gone when there is a wall between.

const FULL := 14.0                   # metres: until here it is quite clear

var _clear := 1.0
var _hidden := false
var _wait := 0.0

func _process(dt: float) -> void:
	var d := away()
	if d < 0.0:
		write(0.0)
		_wait = 0.0
		return
	var first := _layer == null or (not _layer.visible and _clear > 0.0)
	_wait -= dt
	if _wait <= 0.0:
		_wait = 0.15
		_hidden = _behind_wall(get_viewport().get_camera_3d().global_position, global_position)
	_clear = move_toward(_clear, 0.0 if _hidden else 1.0, 1.0 if first else dt * 5.0)
	write(_clear * lerpf(1.0, 0.55, smoothstep(FULL, gone, d)) * smoothstep(gone, gone * 0.8, d))

func _behind_wall(from: Vector3, to: Vector3) -> bool:
	var w := get_world_3d()
	if w == null:
		return false
	return not w.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()
