extends SceneTree
## Renders a close-up of a snail and the gauge ring for checking the models.
## godot --path . -s res://tools/preview.gd -- out.png

var _frames := 0
var _out := "preview.png"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	var root3 := Node3D.new()
	get_root().add_child(root3)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.03, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.1, 0.12, 0.16)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	root3.add_child(we)
	var ground := MeshLib.box(Vector3(2, 0.02, 2), MeshLib.std(Color(0.22, 0.18, 0.12), 0.35), Vector3(0, -0.01, 0))
	root3.add_child(ground)
	var sizes := [0.034, 0.026]
	for i in 2:
		var s := Node3D.new()
		s.position = Vector3(-0.05 + i * 0.1, 0, 0.02 * i)
		s.rotation.y = 0.5 - i * 0.9
		s.scale = Vector3.ONE * sizes[i]
		var body := MeshLib.mi(MeshLib.body_mesh(), MeshLib.body_material())
		var shell := MeshLib.mi(MeshLib.shell_mesh(), MeshLib.shell_material(), MeshLib.SHELL_POS)
		Snail.init_params(body, shell, float(i) * 3.7)
		s.add_child(body)
		s.add_child(shell)
		root3.add_child(s)
	var ring := MeshLib.gauge_ring()
	ring.position = Vector3(0.0, 0.05, 0.12)
	ring.rotation = Vector3(0.0, 0.0, 0.2)
	root3.add_child(ring)
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(0.05, 0.5, 0.45)
	lamp.look_at_from_position(lamp.position, Vector3(0, 0.02, 0))
	lamp.spot_angle = 30
	lamp.light_energy = 0.5
	lamp.spot_range = 3
	lamp.shadow_enabled = true
	root3.add_child(lamp)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 0.17, 0.28)
	if args.size() > 1 and args[1] == "side":
		cam.position = Vector3(0.24, 0.05, 0.12)
	root3.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, 0.02, 0.02))
	cam.fov = 45
	cam.current = true

func _process(_dt: float) -> bool:
	_frames += 1
	if _frames == 12:
		get_root().get_texture().get_image().save_png(_out)
		print("saved ", _out)
		return true
	return false
