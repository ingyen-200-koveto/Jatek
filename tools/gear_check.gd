extends SceneTree
## The six containers and four tools on pickers, for a look at how they read from behind and aside.
var _f := 0
var _out := "gear.png"
var _view := "side"

class FlatWorld extends World:
	func ground_y(_x: float, _z: float) -> float:
		return 0.0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_out = a[0]
	if a.size() > 1:
		_view = a[1]
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.72, 0.75)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, -0.5, 0)
	sun.light_energy = 2.0
	sun.light_color = Color(1, 0.9, 0.75)
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	ground.mesh = pm
	ground.material_override = MeshLib.std(Color(0.3, 0.42, 0.22), 0.9)
	root.add_child(ground)
	var fw := FlatWorld.new()
	root.add_child(fw)
	var looks := [
		{"skin": "f2d0b4", "top_color": "c0392b"},
		{"skin": "6b4128", "top_color": "2e86c1", "hat": "sapka"},
		{"skin": "b97a52", "top_color": "f1c40f"},
		{"skin": "4a2c1b", "top_color": "27ae60", "hat": "sapka"},
		{"skin": "f2d0b4", "top_color": "8e44ad"},
		{"skin": "b97a52", "top_color": "e67e22"},
	]
	for i in 6:
		Game.lv.bucket = i
		Game.lv.tool = [0, 1, 2, 3, 3, 3][i]
		var rp := RemotePlayer.new()
		root.add_child(rp)
		var l := CharRig.default_look()
		for k in looks[i]:
			l[k] = looks[i][k]
		rp.setup(i + 2, Gear.CONTAINERS[i].id, l)
		var pos := Vector3(-3.0 + i * 1.2, 0, 0)
		var yaw := 0.9 if _view == "side" else PI + 0.6
		rp.apply_state([pos, yaw, 0.0, "idle", false, false, 0.75, false])
		if Gear.CONTAINERS[i].kind == "cart":
			var c := Cart.new()
			root.add_child(c)
			c.setup(fw, rp)
			c.set_fill(0.75, 16)
	var cam := Camera3D.new()
	cam.fov = 34
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0.6, 2.4, 6.4), Vector3(0.2, 0.5, 0))

func _process(_dt: float) -> bool:
	_f += 1
	if _f == 30:
		root.get_viewport().get_texture().get_image().save_png(_out)
		return true
	return false
