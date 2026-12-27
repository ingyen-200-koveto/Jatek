extends SceneTree
## What the caves under the cellar have to fit: how far each place is from the walls of the first and of the
## second one, how high the ground is and the level it lies about, on a grid, for tools/blender/barlang_shape.py:
##   godot --headless --path . -s tools/barlang_alap.gd -- OUT.bin

const X0 := -16.0
const Z0 := -42.0
const STEP := 0.1
const NX := 491
const NZ := 291

func _process(_dt: float) -> bool:
	var w = load("res://scripts/world_cellar.gd").new()
	w.map_id = "pince"
	w._make_noise()
	w._layout()
	var out := PackedFloat32Array([X0, Z0, STEP, NX, NZ])
	for j in NZ:
		for i in NX:
			var x := X0 + i * STEP
			var z := Z0 + j * STEP
			out.append(w.plan.cave_d(Vector2(x, z)))
			out.append(w.plan.cave2_d(Vector2(x, z)))
			out.append(w._height(x, z))
			out.append(w.plan.level(x, z))
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_buffer(out.to_byte_array())
	f.close()
	print("caves measured")
	w.free()
	quit()
	return true
