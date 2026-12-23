class_name AnimalRig
extends RefCounted
## A skinned animal (deer.glb, sun.glb) turned by its joints. Plain nodes sit on the bones' joints in the
## same tree as the bones: the code that makes it walk turns those, in the model's own directions, and
## pose() hands their turns on to the skeleton.

var skel: Skeleton3D
var parts := {}                # the meshes by name
var _turns: Array = []         # [node, bone, the bone's basis at rest in the model, its own turn at rest]
var _rest := {}                # node -> where its joint is in the model at rest
var _to_model := Transform3D.IDENTITY

func _init(body: Node3D, scene: PackedScene) -> void:
	_rest[body] = Vector3.ZERO
	var inst := scene.instantiate() as Node3D
	body.add_child(inst)
	skel = inst.find_children("*", "Skeleton3D", true, false)[0]
	# where the skeleton sits in the model (the import wraps it in a node or two)
	var n: Node = skel
	while n != body:
		_to_model = (n as Node3D).transform * _to_model
		n = n.get_parent()
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		parts[String(m.name)] = m

## A node on a bone's joint, under the node of the bone's parent.
func pivot(bone: String, parent: Node3D) -> Node3D:
	var i := skel.find_bone(bone)
	var g := _to_model * skel.get_bone_global_rest(i)
	var p := Node3D.new()
	parent.add_child(p)
	p.position = g.origin - (_rest[parent] as Vector3)
	_rest[p] = g.origin
	_turns.append([p, i, g.basis.orthonormalized(), skel.get_bone_rest(i).basis.get_rotation_quaternion()])
	return p

func joint(p: Node3D) -> Vector3:
	return _rest[p]

func pose() -> void:
	for r: Array in _turns:
		var g: Basis = r[2]
		var x := (g.inverse() * (r[0] as Node3D).basis * g).get_rotation_quaternion()
		skel.set_bone_pose_rotation(r[1], (r[3] as Quaternion) * x)
