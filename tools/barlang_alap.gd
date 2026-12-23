extends SceneTree
## What the cave at the end of the cellar has to fit: how far each place is from its walls, its floor
## and the tunnel, on a grid, for tools/blender/barlang_shape.py:
##   godot --headless --path . -s tools/barlang_alap.gd -- OUT.bin

const X0 := -13.0
const Z0 := -37.0
const STEP := 0.1
const NX := 251
const NZ := 171

func _process(_dt: float) -> bool:
	var w = load("res://scripts/world_cellar.gd").new()
	w.map_id = "pince"
	w._layout()
	w._make_noise()
	var out := PackedFloat32Array([X0, Z0, STEP, NX, NZ])
	for j in NZ:
		for i in NX:
			var x := X0 + i * STEP
			var z := Z0 + j * STEP
			out.append(w._cave_d(Vector2(x, z)))
			out.append(w._height(x, z))
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_buffer(out.to_byte_array())
	f.close()
	print("cave measured")
	w.free()
	quit()
	return true
