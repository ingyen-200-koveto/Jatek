extends SceneTree
## Step 3 of 3 of tools/konnyu.sh: puts what tools/konnyu.py worked out into assets/konnyu/x.res.
## godot --headless --path . -s tools/konnyu_be.gd -- --from=DIR [--glb=falu+shed]

var bin: FileAccess

func _ints(at: Array) -> PackedInt32Array:
	bin.seek(int(at[0]))
	return bin.get_buffer(int(at[1])).to_int32_array()

func _pick(a: Variant, keep: PackedInt32Array, n: int) -> Variant:
	if a == null or a.size() == 0:
		return null
	var per: int = a.size() / n
	var out: Variant = a.duplicate()
	out.resize(keep.size() * per)
	if per == 1:
		for i in keep.size():
			out[i] = a[keep[i]]
	else:
		for i in keep.size():
			var from := keep[i] * per
			var to := i * per
			for k in per:
				out[to + k] = a[from + k]
	return out

func _init() -> void:
	var from := ""
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			from = a.trim_prefix("--from=")
		elif a.begins_with("--glb="):
			only = a.trim_prefix("--glb=").split("+")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Konnyu.DIR))
	for f in DirAccess.get_files_at(from):
		if not f.ends_with(".lod.json"):
			continue
		var id := f.trim_suffix(".lod.json")
		if only.size() and not only.has(id):
			continue
		var glb := "res://assets/props/%s.glb" % id
		var root: Node = (load(glb) as PackedScene).instantiate()
		var had := {}
		for n: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			had[String(n.name)] = n.mesh
		bin = FileAccess.open(from + "/" + id + ".lod.bin", FileAccess.READ)
		var k := Konnyu.new()
		k.source = FileAccess.get_md5(glb)
		for p: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(from + "/" + f)):
			var me: ArrayMesh = had[p.n]
			var su: Array = me.get("_surfaces")
			var out := ArrayMesh.new()
			for s in me.get_surface_count():
				var a := me.surface_get_arrays(s)
				var n: int = a[Mesh.ARRAY_VERTEX].size()
				assert(n == int(p.v[s]), "%s %s: not the model the numbers were made from" % [id, p.n])
				var keep := _ints(p.keep[s])
				var b := []
				b.resize(Mesh.ARRAY_MAX)
				for t in Mesh.ARRAY_INDEX:
					b[t] = _pick(a[t], keep, n)
				# points of simpler versions that need a normal of their own
				var own := _ints(p.lit[s][0])
				if own.size():
					bin.seek(int(p.lit[s][1][0]))
					var fresh := bin.get_buffer(int(p.lit[s][1][1])).to_vector3_array()
					var no: PackedVector3Array = b[Mesh.ARRAY_NORMAL]
					for i in own.size():
						no[own[i]] = fresh[i]
					b[Mesh.ARRAY_NORMAL] = no
				b[Mesh.ARRAY_INDEX] = _ints(p.near[s])
				var lods := {}
				for l: Array in p.lods[s]:
					lods[float(l[0])] = _ints([l[1], l[2]])
				var flags: int = int(su[s].format) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], lods, flags)
				var m := me.surface_get_material(s)
				out.surface_set_name(s, String(m.resource_name) if m else "")
			k.meshes[p.n] = out
			# the shade
			if p.shade.l.size():
				bin.seek(int(p.shade.v[0]))
				var v := bin.get_buffer(int(p.shade.v[1])).to_vector3_array()
				var b2 := []
				b2.resize(Mesh.ARRAY_MAX)
				b2[Mesh.ARRAY_VERTEX] = v
				b2[Mesh.ARRAY_INDEX] = _ints([p.shade.l[0][1], p.shade.l[0][2]])
				var lods2 := {}
				for i in range(1, p.shade.l.size()):
					lods2[float(p.shade.l[i][0])] = _ints([p.shade.l[i][1], p.shade.l[i][2]])
				var sh := ArrayMesh.new()
				sh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b2, [], lods2)
				k.shades[p.n] = sh
		for n: String in had:
			if not k.meshes.has(n):
				var me := (had[n] as ArrayMesh).duplicate() as ArrayMesh
				for s in me.get_surface_count():
					var m := me.surface_get_material(s)
					me.surface_set_name(s, String(m.resource_name) if m else "")
					me.surface_set_material(s, null)
				k.meshes[n] = me
				print("[konnyu]   %s: as it is" % n)
		root.free()
		var err := ResourceSaver.save(k, Konnyu.DIR + id + ".res", ResourceSaver.FLAG_COMPRESS)
		print("[konnyu] %s.res %.1f MB%s" % [id, FileAccess.get_file_as_bytes(Konnyu.DIR + id + ".res").size() / 1e6, "" if err == OK else "  ERROR %d" % err])
	quit()
