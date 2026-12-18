class_name TreeActor
extends Node3D
## A discarded Christmas tree lying in the snow, with leftover decorations.

enum State { FREE, STRIP, CHAIN, FEED, KID, GONE }

var state := State.FREE
var length := 2.0
var radius := 0.6
var info := {}
var ornaments: Array = []   # [{node, kind, value}]
var gift: Node3D
var has_cat := false
var strip_t := 0.0
var feed_t := 0.0
var feed_from := Vector3.ZERO
var feed_basis := Basis()
var heading := 0.0
var roll := 0.0
var area: Area3D
var body: MeshInstance3D
var _trail_acc := 0.0
var _last_tip := Vector3.ZERO

static var _orn_meshes := {}

func setup(rng: RandomNumberGenerator, variant: int) -> void:
	info = MeshLib.tree_variant(variant)
	length = info.length
	radius = info.radius
	body = MeshInstance3D.new()
	body.mesh = info.mesh
	add_child(body)
	body.set_instance_shader_parameter("dry", rng.randf_range(0.0, 0.3))
	roll = rng.randf_range(-0.25, 0.25)
	heading = rng.randf() * TAU
	rotation = Vector3(0, heading, 0)
	# decorations
	var n := 0 if rng.randf() < 0.2 else rng.randi_range(1, 5)
	for i in n:
		var pick := _pick(rng)
		var kind: String = pick[0]
		var node := _ornament_node(kind, pick[1], rng)
		node.position = MeshLib.tree_surface_point(info, rng)
		add_child(node)
		ornaments.append({"node": node, "kind": kind, "value": pick[2]})
	if rng.randf() < 0.07:
		gift = Node3D.new()
		var red := MeshLib.snowy(Color(0.75, 0.1, 0.14), 0.5, 0.0, 0.6)
		var gold := MeshLib.std(Color(0.95, 0.75, 0.25), 0.3, 0.7)
		gift.add_child(MeshLib.box(Vector3(0.32, 0.26, 0.32), red, Vector3(0, 0.13, 0)))
		gift.add_child(MeshLib.box(Vector3(0.34, 0.27, 0.05), gold, Vector3(0, 0.13, 0)))
		gift.add_child(MeshLib.box(Vector3(0.05, 0.27, 0.34), gold, Vector3(0, 0.13, 0)))
		gift.position = Vector3(length * 0.35, 0, radius * 0.9)
		add_child(gift)
	has_cat = rng.randf() < 0.035
	# pick-up volume
	area = Area3D.new()
	area.collision_layer = 2
	area.collision_mask = 0
	area.monitoring = false
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(length, radius * 1.5, radius * 2.0)
	cs.shape = sh
	cs.position = Vector3(length * 0.5, info.axis_y, 0)
	area.add_child(cs)
	add_child(area)
	area.set_meta("tree", self)

func _pick(rng: RandomNumberGenerator) -> Array:
	var r := rng.randf() * 100.0
	for o in Game.ORNAMENTS:
		r -= o[3]
		if r < 0.0:
			return o
	return Game.ORNAMENTS[0]

func _ornament_node(kind: String, col: Color, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	match kind:
		"candy", "wrapper":
			var m := MeshLib.std(col, 0.25, 0.6 if kind == "wrapper" else 0.1, col, 0.25)
			var c := CapsuleMesh.new()
			c.radius = 0.035
			c.height = 0.14
			var b := MeshLib.mi(c, m, Vector3.ZERO, Vector3(0, 0, PI / 2), false)
			n.add_child(b)
			for s in [-1, 1]:
				var cone := MeshLib.cyl(0.0, 0.04, 0.05, m, Vector3(0.09 * s, 0, 0), Vector3(0, 0, -PI / 2 * s), 6)
				cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.add_child(cone)
			if kind == "candy":
				n.add_child(MeshLib.box(Vector3(0.03, 0.072, 0.072), MeshLib.std(Color(0.85, 0.1, 0.15), 0.3), Vector3.ZERO))
			n.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)
		"lights":
			for i in 6:
				var bulb := MeshLib.sphere(0.025, MeshLib.std(col, 0.2, 0.0, [Color(1, 0.8, 0.4), Color(1, 0.3, 0.3), Color(0.4, 0.7, 1)][i % 3], 4.0), Vector3(i * 0.09 - 0.22, sin(i * 1.3) * 0.04, 0), 8)
				bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.add_child(bulb)
			n.rotation.y = rng.randf() * TAU
		"tinsel":
			var m := MeshLib.std(col, 0.15, 1.0, col, 0.4)
			for i in 5:
				var st := MeshLib.box(Vector3(0.012, 0.012, 0.22), m, Vector3(i * 0.05 - 0.1, sin(i * 2.0) * 0.03, 0), Vector3(0, rng.randf_range(-0.4, 0.4), 0))
				st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.add_child(st)
		_:
			var s := MeshLib.sphere(0.085, MeshLib.std(col, 0.22, 0.7, col, 0.45), Vector3.ZERO, 14)
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(s)
			n.add_child(MeshLib.cyl(0.018, 0.018, 0.03, MeshLib.std(Color(0.8, 0.7, 0.4), 0.3, 1.0), Vector3(0, 0.075, 0), Vector3.ZERO, 6))
	return n

## Trunk end in world space (where the rope is tied).
func trunk_point() -> Vector3:
	return global_transform * Vector3(0, info.axis_y, 0)

func tip_point() -> Vector3:
	return global_transform * Vector3(length, info.axis_y, 0)

func set_highlight(on: bool) -> void:
	body.set_instance_shader_parameter("highlight", 1.0 if on else 0.0)

## Place the tree so its trunk sits at `front` and it points along `dir` (flat).
func lay(front: Vector3, dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	dir = dir.normalized()
	heading = atan2(-dir.z, dir.x)
	var b := Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, roll)
	global_transform = Transform3D(b, Vector3(front.x, 0.0, front.z))

func set_collidable(on: bool) -> void:
	area.collision_layer = 2 if on else 0
