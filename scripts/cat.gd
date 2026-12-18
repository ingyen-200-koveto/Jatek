class_name Cat
extends Node3D
## A startled cat that bolts out of a tree and runs off.

var _dir := Vector3.ZERO
var _t := 0.0
var _legs: Array[Node3D] = []

func start(pos: Vector3, yaw: float) -> void:
	global_position = Vector3(pos.x, 0.0, pos.z)
	rotation.y = yaw
	_dir = Vector3(cos(yaw), 0, -sin(yaw))
	var fur := MeshLib.snowy(Color(0.32, 0.3, 0.3), 0.9, 0.0, 0.2)
	var body := MeshLib.sphere(0.5, fur, Vector3(0, 0.25, 0), 12)
	body.scale = Vector3(0.5, 0.28, 0.24)
	add_child(body)
	var head := MeshLib.sphere(0.1, fur, Vector3(0.28, 0.33, 0), 10)
	add_child(head)
	for z in [-0.05, 0.05]:
		add_child(MeshLib.cyl(0.0, 0.035, 0.07, fur, Vector3(0.3, 0.44, z), Vector3.ZERO, 4))
		var eye := MeshLib.sphere(0.014, MeshLib.std(Color(0.9, 0.8, 0.2), 0.2, 0.0, Color(0.9, 0.8, 0.2), 3.0), Vector3(0.37, 0.35, z * 0.9), 6)
		add_child(eye)
	var tail := MeshLib.cyl(0.015, 0.025, 0.35, fur, Vector3(-0.32, 0.4, 0), Vector3(0, 0, 0.7), 6)
	add_child(tail)
	for x in [-0.14, 0.14]:
		for z in [-0.06, 0.06]:
			var leg := Node3D.new()
			leg.position = Vector3(x, 0.2, z)
			leg.add_child(MeshLib.cyl(0.02, 0.02, 0.2, fur, Vector3(0, -0.1, 0), Vector3.ZERO, 5))
			add_child(leg)
			_legs.append(leg)
	var a := AudioStreamPlayer3D.new()
	a.stream = Game.sound("grab")
	a.pitch_scale = 1.8
	add_child(a)
	a.play()

func _process(dt: float) -> void:
	_t += dt
	global_position += _dir * 6.5 * dt
	for i in _legs.size():
		_legs[i].rotation.z = sin(_t * 28.0 + i * PI * 0.5) * 0.8
	if _t > 2.5:
		queue_free()
