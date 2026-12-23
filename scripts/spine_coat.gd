class_name SpineCoat
extends Resource
## The hedgehog's spines, worked out beforehand (tools/blender/sun_shape.py, tools/sun_tuskek.gd): for each
## one 20 numbers, ready to go into a MultiMesh: its place, and in the colour and custom data where it is
## and which way it points in the rolled-up ball (see shaders/tuske.gdshader).

@export var back := PackedFloat32Array()        # turns with the body
@export var fore := PackedFloat32Array()        # turns with the head
@export var fringe := PackedFloat32Array()      # the long hair along the edge

const WIDE := {"back": 0.037, "fore": 0.044, "fringe": 0.021}
static var _made := {}

func grown(which: String) -> MultiMesh:
	if _made.has(which):
		return _made[which]
	var rows: PackedFloat32Array = get(which)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _spine(float(WIDE[which]))
	mm.instance_count = rows.size() / 20
	mm.buffer = rows
	mm.custom_aabb = AABB(Vector3(-0.13, -0.03, -0.19), Vector3(0.26, 0.25, 0.37))
	_made[which] = mm
	return mm

## One unit long, three-sided, thickest a third of the way up.
static func _spine(r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[0.0, r * 0.72], [0.34, r], [0.80, r * 0.62]]
	var at := func(j: int, k: int) -> Array:
		var a := TAU * (k % 3) / 3.0
		var u := Vector3(cos(a), sin(a), 0.0)
		return [u * float(rings[j][1]) + Vector3(0, 0, float(rings[j][0])), u]
	for j in 2:
		for k in 3:
			for q: Array in [at.call(j, k), at.call(j + 1, k), at.call(j + 1, k + 1), at.call(j, k), at.call(j + 1, k + 1), at.call(j, k + 1)]:
				st.set_normal(q[1])
				st.add_vertex(q[0])
	for k in 3:
		var a: Array = at.call(2, k)
		var b: Array = at.call(2, k + 1)
		for q: Array in [a, [Vector3(0, 0, 1), ((a[1] as Vector3) + (b[1] as Vector3)).normalized()], b]:
			st.set_normal(q[1])
			st.add_vertex(q[0])
	return st.commit()
