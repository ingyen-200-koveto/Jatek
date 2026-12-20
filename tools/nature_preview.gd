extends SceneTree
## Lines up the Blender-grown trees and bushes on textured ground under an evening sun.
## godot --path . -s res://tools/nature_preview.gd -- out.png [what] [cam]
##   what: "trees" (default), "bushes", "close" (one oak trunk up close), "ground"

var _frames := 0
var _out := "nature.png"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	var what := String(args[1]) if args.size() > 1 else "trees"
	RenderingServer.global_shader_parameter_set("wind_strength", 0.3)
	RenderingServer.global_shader_parameter_set("rain_amount", 0.0)
	var root3 := Node3D.new()
	get_root().add_child(root3)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.35, 0.48, 0.7)
	sm.sky_horizon_color = Color(0.75, 0.7, 0.62)
	sm.ground_horizon_color = Color(0.4, 0.36, 0.3)
	sm.ground_bottom_color = Color(0.12, 0.1, 0.08)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root3.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_energy = 1.4
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	root3.add_child(sun)
	# ground: forest litter, textured like the game's floor
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	var gm := StandardMaterial3D.new()
	var gt := "litter"
	if what == "ground":
		gt = String(args[2]) if args.size() > 2 else "mud"
	gm.albedo_texture = load("res://assets/textures/%s_col.png" % gt)
	gm.normal_enabled = true
	gm.normal_texture = load("res://assets/textures/%s_nrm.png" % gt)
	gm.uv1_scale = Vector3(50, 50, 1)
	gm.roughness = 0.85
	gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var g := MeshInstance3D.new()
	g.mesh = plane
	g.material_override = gm
	root3.add_child(g)
	var cam := Camera3D.new()
	cam.fov = 55
	root3.add_child(cam)
	match what:
		"trees":
			var kinds := [0, 1, 2, 3, 4, 5]
			var xs := [-15.0, -7.0, 0.5, 6.0, 11.0, 16.0]
			for i in kinds.size():
				_put(root3, "tree%d" % kinds[i], Vector3(xs[i], 0, -2.0 * (i % 2)))
			cam.look_at_from_position(Vector3(0, 4.5, 26), Vector3(0, 6.0, 0))
		"bushes":
			for i in 3:
				_put(root3, "bush%d" % i, Vector3(-3.2 + i * 3.2, 0, 0))
			_put(root3, "snag", Vector3(7.5, 0, -4))
			cam.look_at_from_position(Vector3(0, 1.8, 7.5), Vector3(0.5, 1.4, 0))
		"close":
			_put(root3, "tree0", Vector3(0, 0, 0))
			cam.look_at_from_position(Vector3(1.0, 1.6, 2.6), Vector3(0, 1.2, 0))
		"crown":
			_put(root3, "tree2", Vector3(0, 0, 0))
			cam.look_at_from_position(Vector3(3.5, 1.7, 5.0), Vector3(0, 7.5, 0))
		"ground":
			cam.look_at_from_position(Vector3(0, 1.6, 2), Vector3(0, 0, -1.5))

func _put(root3: Node3D, what: String, at: Vector3) -> void:
	var wood: Mesh = VegLib.nature_mesh(what + "_wood")
	var leaves: Mesh = VegLib.nature_mesh(what + "_leaves")
	var w := MeshInstance3D.new()
	w.mesh = wood
	w.material_override = VegLib.bark_mat(what)
	w.position = at
	root3.add_child(w)
	if leaves:
		var l := MeshInstance3D.new()
		l.mesh = leaves
		l.material_override = VegLib.leaf_mat(what)
		l.position = at
		root3.add_child(l)

func _process(_dt: float) -> bool:
	_frames += 1
	if _frames == 12:
		var img := get_root().get_texture().get_image()
		img.save_png(_out)
		print("[shot] ", _out)
		return true
	return false
