class_name Cart
extends Node3D
## The handcart rolling along behind a picker, pulled by its handle. Used for the local player and
## for everyone else on the team alike; it only follows, it never pushes anyone.

var world: World
var puller: Node3D               # Player or RemotePlayer
var model: Node3D
var shells: Array = []
var _handle: Node3D
var _handle_len := 0.95
var _wheels: Array = []
var _have := false

func setup(w: World, who: Node3D) -> void:
	world = w
	puller = who
	model = Gear.container_model(Gear.CONTAINERS.size() - 1)
	add_child(model)
	_handle = model.get_meta("handle")
	_handle_len = model.get_meta("handle_len")
	_wheels = model.get_meta("wheels")
	shells = Gear.add_shells(model, 22, 31)
	Gear.set_fill(model, 0.0, 0, shells)

func set_fill(k: float, shown: int) -> void:
	Gear.set_fill(model, k, shown, shells)

func _hand_point() -> Vector3:
	var y := puller.rotation.y
	var back := Vector3(sin(y), 0, cos(y))
	var side := Vector3(cos(y), 0, -sin(y))
	return puller.global_position + back * 0.22 - side * 0.18 + Vector3(0, 0.42, 0)

func _process(dt: float) -> void:
	if puller == null or not is_instance_valid(puller) or world == null:
		return
	var hand := _hand_point()
	var front_off := 0.37 + 0.0           # axle-to-front of the bed
	var reach := _handle_len * 0.92 + front_off
	if not _have:
		var y0 := puller.rotation.y
		global_position = hand + Vector3(sin(y0), 0, cos(y0)) * reach
		_have = true
	var p := global_position
	var d := Vector2(p.x - hand.x, p.z - hand.z)
	var before := p
	if d.length() > reach:
		d = d.normalized() * reach
	elif d.length() < reach * 0.7:
		d = d.normalized() * reach * 0.7 if d.length() > 0.01 else Vector2(0, reach * 0.7)
	p.x = hand.x + d.x
	p.z = hand.z + d.y
	p.y = world.ground_y(p.x, p.z)
	global_position = p
	# face the puller, tilt with the ground
	var f := Vector2(hand.x - p.x, hand.z - p.z).normalized()
	var want := atan2(-f.x, -f.y)
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, dt * 8.0))
	var front := p + Vector3(-sin(rotation.y), 0, -cos(rotation.y)) * 0.4
	var dy := world.ground_y(front.x, front.z) - p.y
	rotation.x = lerpf(rotation.x, atan2(dy, 0.4) * 0.8, minf(1.0, dt * 6.0))
	# roll the wheels by how far we went
	var moved := Vector2(p.x - before.x, p.z - before.z)
	var sgn := signf(moved.dot(f)) if moved.length() > 0.0001 else 0.0
	for wh in _wheels:
		(wh as Node3D).rotation.x -= sgn * moved.length() / 0.18
	# the handle reaches up to the hand
	if _handle:
		_handle.look_at(hand, Vector3.UP)
