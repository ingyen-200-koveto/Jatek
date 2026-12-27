extends "res://tools/ikon/alap.gd"
# the icon's snail: the big one off the buyer's roof, alone, nothing behind it (alpha)
# --cam=x,y,z,tx,ty,tz,fov --lit= --look=side,up --lid=a,b --amb= --key= --rim=
var _sv: SubViewport

func _process(dt: float) -> void:
	if frames + 1 == shot_at:
		var im := _sv.get_texture().get_image()
		im.save_png(String(args.get("out", "user://stage.png")).replace(".png", "_a.png"))
		print("[stage] alpha picture ", im.get_size(), " ", im.detect_alpha())
	super(dt)

func stage() -> void:
	shot_at = int(args.get("at", "10"))
	for c in get_children():
		if c is MeshInstance3D or c is DirectionalLight3D:
			c.queue_free()
	lamp.light_energy = 0.0
	get_viewport().transparent_bg = true
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	env.background_mode = Environment.BG_CLEAR_COLOR
	var Gr: Variant = load("res://scripts/gear.gd")
	var root := Node3D.new()
	add_child(root)
	var ps: Array = [Gr.part("kocsi_csiga", Vector3.ZERO, Gr.FELV)]
	var look := String(args.get("look", "-0.25,0.05")).split(",")
	var ey := [Vector3(0.1250, 3.6858, -0.1050), Vector3(0.1400, 3.6408, 0.2200)]
	for i in 2:
		var e: Node3D = Gr.part("csiga_szem", ey[i], Gr.FELV)
		e.rotation = Vector3(0, float(look[0]) + (0.0 if i == 0 else float(args.get("cross", "0.0"))), float(look[1]))
		var l: Node3D = Gr.part("csiga_szemhej", ey[i], Gr.FELV)
		l.rotation = Vector3(0, [0.18, 0.10][i], float(args.get("lid", "0.66,0.60").split(",")[i]))
		ps.append_array([e, l])
	for p in ps:
		root.add_child(p)
		for g in ([p] if p is GeometryInstance3D else []) + p.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).set_instance_shader_parameter("lit", float(args.get("lit", "0.30")))
	# the glass of his headlamp, out of the van's bulbs
	var src: Mesh = (Gr.part("kocsi_izzok", Vector3.ZERO, Gr.FELV) as MeshInstance3D).mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3.ZERO
	var n := 0
	for si in src.get_surface_count():
		var a := src.surface_get_arrays(si)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, I.size(), 3):
			var m := (V[I[t]] + V[I[t + 1]] + V[I[t + 2]]) / 3.0
			if m.x > 0.05 and m.y > 3.25 and absf(m.z) < 0.3:
				for q in 3:
					st.add_vertex(V[I[t + q]])
				mid += m
				n += 1
	print("[stage] lens triangles ", n, " at ", mid / maxf(1.0, n))
	mid /= maxf(1.0, n)
	var glass := MeshInstance3D.new()
	st.generate_normals()
	glass.mesh = st.commit()
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(1.0, 0.95, 0.80) * 3.0
	glass.material_override = gm
	root.add_child(glass)
	env.ambient_light_color = Color(0.36, 0.44, 0.70)
	env.ambient_light_energy = float(args.get("amb", "0.35"))
	env.glow_enabled = false
	env.ssao_enabled = true
	env.ssao_intensity = 2.0
	env.tonemap_exposure = float(args.get("exp", "1.1"))
	var key := float(args.get("key", "5.5"))
	var rim := float(args.get("rim", "9.0"))
	for q in [[Vector3(2.6, 5.4, 2.6), Color(1.0, 0.91, 0.76), key, 9.0, true], [Vector3(-2.4, 4.8, -2.2), Color(0.45, 0.66, 1.0), rim, 8.0, false],
			[Vector3(-1.0, 4.4, 3.4), Color(0.50, 0.70, 1.0), rim * 0.35, 7.0, false], [Vector3(2.8, 2.4, -1.8), Color(1.0, 0.72, 0.42), key * 0.35, 7.0, false]]:
		var o := OmniLight3D.new()
		o.position = q[0]
		o.light_color = q[1]
		o.light_energy = q[2]
		o.omni_range = q[3]
		o.shadow_enabled = q[4]
		add_child(o)
	var c := String(args.get("cam", "3.0,3.62,1.2,0.02,3.43,0.05,16")).split(",")
	cam.fov = float(c[6])
	cam.look_at_from_position(Vector3(float(c[0]), float(c[1]), float(c[2])), Vector3(float(c[3]), float(c[4]), float(c[5])), Vector3.UP)
	var sv := SubViewport.new()
	sv.size = Vector2i(int(args.get("px", "1536")), int(args.get("px", "1536")))
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var c2 := Camera3D.new()
	sv.add_child(c2)
	c2.fov = cam.fov
	c2.near = 0.02
	c2.global_transform = cam.global_transform
	c2.current = true
	_sv = sv
	print("[stage] lens on screen ", cam.unproject_position(mid) / get_viewport().get_visible_rect().size, " looks ")
