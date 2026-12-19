extends SceneTree
## Renders a line-up of characters for checking the Blender export.
## godot --path . -s res://tools/char_preview.gd -- out.png [face|anim=walk|night]

var _frames := 0
var _out := "chars.png"
var _rigs: Array = []
var _mode := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_mode = args[1]
	var root3 := Node3D.new()
	get_root().add_child(root3)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.55) if _mode != "night" else Color(0.02, 0.03, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7) if _mode != "night" else Color(0.08, 0.1, 0.16)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root3.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.82, 0.6)
	sun.light_energy = 2.2 if _mode != "night" else 0.05
	sun.rotation = Vector3(deg_to_rad(-28), deg_to_rad(-40), 0)
	sun.shadow_enabled = true
	root3.add_child(sun)
	var ground := MeshLib.box(Vector3(20, 0.02, 20), MeshLib.std(Color(0.25, 0.38, 0.14), 0.8), Vector3(0, -0.01, 0))
	root3.add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var n := 5
	for i in n:
		var r := CharRig.new()
		root3.add_child(r)
		r.build()
		var l := CharRig.default_look() if i == 0 else CharRig.random_look(rng)
		r.set_look(l)
		r.position = Vector3(-1.4 + i * 0.7, 0, 0)
		r.rotation.y = PI + (i - 2) * 0.12      # face the camera (+Z)
		r.set_name_tag(["Pista", "Marika", "Laci bá", "Zsófi", "Gergő"][i])
		if _mode.begins_with("anim="):
			r.play(_mode.substr(5))
		if _mode == "night":
			r.set_lamp(true)
		_rigs.append(r)
	var cam := Camera3D.new()
	root3.add_child(cam)
	if _mode == "face":
		cam.look_at_from_position(Vector3(-1.4, 1.05, 1.0), Vector3(-1.4, 0.95, 0), Vector3.UP)
		cam.fov = 35
	else:
		cam.look_at_from_position(Vector3(0, 1.0, 4.2), Vector3(0, 0.7, 0), Vector3.UP)
		cam.fov = 40
	cam.current = true

func _process(_dt: float) -> bool:
	_frames += 1
	if _frames == 25:
		get_root().get_texture().get_image().save_png(_out)
		print("saved ", _out)
		return true
	return false
