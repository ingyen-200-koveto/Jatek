extends SceneTree
## Step 1 of 3 of tools/konnyu.sh: writes the meshes of the model files out for tools/konnyu.py.
## godot --headless --path . -s tools/konnyu_ki.gd -- --to=DIR [--glb=falu+shed]
## DIR/falu.json lists parts and surfaces, DIR/falu.bin holds their numbers: positions, normals and
## colours as floats, indices as 32-bit whole numbers, one surface after the other.

func _init() -> void:
	var to := ""
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--to="):
			to = a.trim_prefix("--to=")
		elif a.begins_with("--glb="):
			only = a.trim_prefix("--glb=").split("+")
	for f in DirAccess.get_files_at("res://assets/props/"):
		var id := f.get_basename()
		if not f.ends_with(".glb") or (only.size() and not only.has(id)):
			continue
		var root: Node = (load("res://assets/props/" + f) as PackedScene).instantiate()
		var bin := FileAccess.open(to + "/" + id + ".bin", FileAccess.WRITE)
		var parts := []
		for n: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var me := n.mesh as ArrayMesh
			if me == null or n.skin != null or me.get_blend_shape_count() > 0:
				continue
			var su := []
			for s in me.get_surface_count():
				var a := me.surface_get_arrays(s)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				var nv := v.size()
				var norm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var col: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
				var m := me.surface_get_material(s)
				su.append({"v": nv, "i": ix.size(), "col": col.size() == nv, "mat": String(m.resource_name) if m else ""})
				bin.store_buffer(v.to_byte_array())
				bin.store_buffer(norm.to_byte_array())
				if col.size() == nv:
					bin.store_buffer(col.to_byte_array())
				bin.store_buffer(ix.to_byte_array())
			parts.append({"n": String(n.name), "s": su})
		root.free()
		bin.close()
		var js := FileAccess.open(to + "/" + id + ".json", FileAccess.WRITE)
		js.store_string(JSON.stringify(parts))
		js.close()
		print("[konnyu] ", id, " ", parts.size(), " parts")
	quit()
