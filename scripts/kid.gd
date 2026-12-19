class_name Kid
extends Node3D
## The neighbour's kid: picks up the nearest tree and drags it to the chipper.

signal popup(world_pos: Vector3, text: String, color: Color)

var world: World
var chipper: Chipper
var enabled := false
var target: TreeActor
var carry: TreeActor
var _walk := 0.0
var _rope: MeshInstance3D
var _legs: Array[Node3D] = []
const SPEED := 2.6

func build() -> void:
	var coat := MeshLib.snowy(Color(0.2, 0.42, 0.78), 0.8, 0.0, 0.3)
	var hat := MeshLib.snowy(Color(0.18, 0.5, 0.3), 0.9, 0.0, 0.5)
	var skin := MeshLib.std(Color(0.93, 0.75, 0.6), 0.7)
	var pants := MeshLib.std(Color(0.15, 0.16, 0.2), 0.9)
	var torso := MeshLib.cyl(0.17, 0.2, 0.55, coat, Vector3(0, 0.85, 0))
	add_child(torso)
	add_child(MeshLib.sphere(0.13, skin, Vector3(0, 1.28, 0), 12))
	add_child(MeshLib.sphere(0.135, hat, Vector3(0, 1.33, 0), 12))
	add_child(MeshLib.sphere(0.05, MeshLib.snowy(Color(0.95, 0.95, 0.95), 0.9), Vector3(0, 1.48, 0), 8))
	add_child(MeshLib.cyl(0.15, 0.15, 0.06, MeshLib.std(Color(0.85, 0.2, 0.2), 0.9), Vector3(0, 1.12, 0)))
	for x in [-0.08, 0.08]:
		var leg := Node3D.new()
		leg.position = Vector3(0, 0.58, x)
		leg.add_child(MeshLib.cyl(0.06, 0.06, 0.55, pants, Vector3(0, -0.28, 0), Vector3.ZERO, 8))
		add_child(leg)
		_legs.append(leg)
	var m := CylinderMesh.new()
	m.top_radius = 0.01
	m.bottom_radius = 0.01
	m.height = 1.0
	m.radial_segments = 5
	_rope = MeshLib.mi(m, MeshLib.std(Color(0.55, 0.42, 0.26), 0.9), Vector3.ZERO, Vector3.ZERO, false)
	_rope.top_level = true
	add_child(_rope)

func _process(dt: float) -> void:
	_rope.visible = carry != null
	if not enabled:
		return
	if carry == null:
		if target == null or not is_instance_valid(target) or target.state != TreeActor.State.FREE:
			target = _nearest()
		if target:
			var mid := target.global_transform * Vector3(target.length * 0.3, 0, 0)
			if _walk_to(mid, dt) < 0.8:
				_take(target)
		else:
			_walk_to(chipper.mouth() + chipper.global_transform.basis.z * 4.0, dt)
	else:
		var m := chipper.mouth() + chipper.global_transform.basis.x * 2.2
		_drag(dt)
		if _walk_to(m, dt) < 0.6:
			chipper.feed(carry)
			carry = null
	_update_rope()

func _nearest() -> TreeActor:
	var best: TreeActor = null
	var bd := 1e9
	for t in world.free_trees():
		var d := global_position.distance_to(t.global_position)
		if d < bd:
			bd = d
			best = t
	return best

func _walk_to(p: Vector3, dt: float) -> float:
	var d := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
	var l := d.length()
	if l > 0.05:
		var step := minf(l, SPEED * dt)
		global_position += d / l * step
		rotation.y = lerp_angle(rotation.y, atan2(-d.z, d.x), dt * 8.0)
		_walk += dt * 9.0
		for i in _legs.size():
			_legs[i].rotation.z = sin(_walk + i * PI) * 0.5
	return l

func _take(t: TreeActor) -> void:
	var v := 0
	for o in t.ornaments:
		if o.has("gone") or not is_instance_valid(o.node):
			continue
		v += int(o.value)
		(o.node as Node3D).queue_free()
	t.ornaments.clear()
	if t.gift:
		v += 500
		t.gift.queue_free()
		t.gift = null
	t.has_cat = false
	if v > 0:
		v = Game.earn(v, "orn")
		popup.emit(t.global_position + Vector3(0, 1.2, 0), "+%d" % v, Color(1, 1, 1))
	t.state = TreeActor.State.KID
	t.set_collidable(false)
	t.set_highlight(false)
	carry = t
	target = null

func _drag(dt: float) -> void:
	var front := carry.trunk_point()
	front.y = 0
	var lead := Vector3(global_position.x, 0, global_position.z)
	if front.distance_to(lead) > 1.0:
		front = lead + (front - lead).normalized() * 1.0
	var tip := carry.tip_point()
	tip.y = 0
	carry.lay(front, tip - front)

func _update_rope() -> void:
	if carry == null:
		return
	var a := global_position + Vector3(0, 0.8, 0)
	var b := carry.trunk_point()
	var len := a.distance_to(b)
	if len < 0.01:
		return
	var up := (b - a) / len
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	_rope.global_transform = Transform3D(Basis(side, up * len, up.cross(side)), (a + b) * 0.5)

func release() -> void:
	if carry:
		carry.state = TreeActor.State.FREE
		carry.set_collidable(true)
		carry = null
	target = null
