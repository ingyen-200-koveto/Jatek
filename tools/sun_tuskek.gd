extends SceneTree
## Puts the hedgehog's spines, worked out by tools/blender/sun_shape.py, into the game:
##   godot --headless --path . -s tools/sun_tuskek.gd -- SHAPE.bin
## writes assets/animals/sun_tuskek.res (see scripts/spine_coat.gd).

const NECK_Z := -0.0960               # in front of this they turn with the head

func _init() -> void:
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ)
	var n := f.get_32()
	var m := f.get_32()
	var w := f.get_32()
	var a := f.get_buffer((n + m) * w * 4).to_float32_array()
	var back := PackedFloat32Array()
	var fore := PackedFloat32Array()
	var fringe := PackedFloat32Array()
	for i in n + m:
		var r := a.slice(i * w, (i + 1) * w)
		if i >= n:
			fringe.append_array(_row(r))
		elif r[2] < NECK_Z:
			fore.append_array(_row(r))
		else:
			back.append_array(_row(r))
	var out := {"back": back, "fore": fore, "fringe": fringe}
	var c: Resource = load("res://scripts/spine_coat.gd").new()
	for k: String in out:
		c.set(k, out[k])
		print(k, " ", (out[k] as PackedFloat32Array).size() / 20)
	print(error_string(ResourceSaver.save(c, "res://assets/animals/sun_tuskek.res", ResourceSaver.FLAG_COMPRESS)))
	quit()

## The transform by rows, then colour and custom data: both ways it can be, measured from itself.
func _row(q: PackedFloat32Array) -> PackedFloat32Array:
	var p := Vector3(q[0], q[1], q[2])
	var d := Vector3(q[3], q[4], q[5])
	var ln := q[6]
	var nn := Vector3(q[15], q[16], q[17])
	var up := nn - d * nn.dot(d)
	up = up.normalized() if up.length() > 0.02 else d.cross(Vector3.RIGHT).normalized()
	var side := up.cross(d)
	var x := side * ln
	var y := up * ln
	var z := d * ln
	var bd := Vector3(q[10], q[11], q[12])
	var off := (Vector3(q[7], q[8], q[9]) - p) / ln
	return PackedFloat32Array([x.x, y.x, z.x, p.x, x.y, y.y, z.y, p.y, x.z, y.z, z.z, p.z,
		bd.dot(side), bd.dot(up), bd.dot(d), q[13], off.dot(side), off.dot(up), off.dot(d), q[14]])
