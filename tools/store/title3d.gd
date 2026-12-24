extends Node3D
## The title of cim_mesh.py with its shell painted on, as a node: letters 1.1 units tall, the
## baseline at y 0, facing +z. Loaded from files outside the project's resources.

static func pic(path: String) -> ImageTexture:
	var im := Image.load_from_file(path)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

static func make(base: String) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(base + ".glb", st) != OK:
		push_error("no title at " + base)
		return null
	var t := Node3D.new()
	var root := doc.generate_scene(st)
	t.add_child(root)
	var col := pic(base + "_col.png")
	var nrm := pic(base + "_nrm.png")
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var name := String(mi.mesh.surface_get_material(s).resource_name)
			var m := StandardMaterial3D.new()
			match name:
				"betu", "haz":
					m.albedo_texture = col
					m.normal_enabled = true
					m.normal_texture = nrm
					m.normal_scale = 0.7
					m.roughness = 0.36
					m.metallic_specular = 0.45
					m.clearcoat_enabled = true
					m.clearcoat = 0.55
					m.clearcoat_roughness = 0.12
				"szar":
					m.albedo_color = Color(0.86, 0.68, 0.47)
					m.roughness = 0.45
				"szem":
					m.albedo_color = Color(0.97, 0.96, 0.92)
					m.roughness = 0.12
					m.clearcoat_enabled = true
				"pupilla":
					m.albedo_color = Color(0.03, 0.018, 0.01)
					m.roughness = 0.08
					m.clearcoat_enabled = true
				"hatlap":
					m.albedo_color = Color(0.105, 0.055, 0.028)
					m.roughness = 0.62
			m.anisotropy_enabled = false
			mi.set_surface_override_material(s, m)
	return t
