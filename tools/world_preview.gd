extends SceneTree
## Renders the meadow from a few viewpoints: godot -s res://tools/world_preview.gd -- out.png k rain x y z yaw pitch

var _f := 0
var _out := "world.png"
var _cam: Camera3D
var _world: World

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_out = a[0]
	var k := float(a[1]) if a.size() > 1 else 0.0
	var rain := float(a[2]) if a.size() > 2 else 0.3
	var pos := Vector3(4, 1.6, 18)
	var yaw := 0.3
	var pitch := -0.08
	if a.size() > 7:
		pos = Vector3(float(a[3]), float(a[4]), float(a[5]))
		yaw = float(a[6])
		pitch = float(a[7])
	_world = World.new()
	root.add_child(_world)
	_world.build(2026)
	_world.set_rain(rain)
	_world.set_time(k)
	_world.set_season_night(16)
	_cam = Camera3D.new()
	_cam.fov = 70
	_cam.far = 900
	_cam.attributes = _world.cam_attr
	root.add_child(_cam)
	pos.y += _world.ground_y(pos.x, pos.z)
	_cam.position = pos
	_cam.rotation = Vector3(pitch, yaw, 0)
	_world.follow.call_deferred(pos)
	if k > 0.3:
		var l := SpotLight3D.new()
		l.spot_range = 20
		l.spot_angle = 30
		l.light_energy = 3.4
		l.light_volumetric_fog_energy = 1.4
		_cam.add_child(l)
		l.position = Vector3(0.1, 0.05, 0)
		l.rotation.x = -0.25
	# a few snails near the camera
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 30:
		var s := Snail.new()
		var p := pos + Vector3(rng.randf_range(-3, 3), 0, -rng.randf_range(1, 6)).rotated(Vector3.UP, yaw)
		p.y = _world.ground_y(p.x, p.z)
		_world.add_child(s)
		s.setup({"id": i, "mm": rng.randf_range(22, 44), "sp": 1 if i % 8 == 0 else 0, "seed": rng.randf(), "speed": 0.01, "born": 0.0, "yaw": rng.randf() * TAU, "pos": p})

func _process(_dt: float) -> bool:
	_f += 1
	if _f == 40:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(_out)
		print("saved ", _out)
		return true
	return false
