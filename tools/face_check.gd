extends SceneTree
## Close-ups of a few faces with facial hair on different skin tones.
var _f := 0
var _out := "faces.png"

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_out = a[0]
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.35, 0.42, 0.3)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.68, 0.62)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.5, -0.6, 0)
	sun.light_energy = 2.2
	sun.light_color = Color(1, 0.85, 0.65)
	root.add_child(sun)
	var looks := [
		{"skin": "4a2c1b", "hair_color": "b9442a", "fh": "szakall", "hair": "gondor", "hat": "nincs", "mouth": "vigyor"},
		{"skin": "6b4128", "hair_color": "1d1612", "fh": "szakall", "hair": "tuske", "hat": "nincs", "mouth": "mosoly"},
		{"skin": "f2d0b4", "hair_color": "b9442a", "fh": "szakall", "hair": "oldalt", "hat": "nincs", "mouth": "o"},
		{"skin": "b97a52", "hair_color": "8c8c88", "fh": "szakall", "hair": "kopasz", "hat": "sapka", "mouth": "mosoly", "acc": "sal"},
	]
	for i in looks.size():
		var r := CharRig.new()
		root.add_child(r)
		r.build()
		var l := CharRig.default_look()
		for k in looks[i]:
			l[k] = looks[i][k]
		r.set_look(l)
		r.position = Vector3(-1.05 + i * 0.7, 0, 0)
		r.rotation.y = PI
		r.play("idle")
	var cam := Camera3D.new()
	cam.fov = 32
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.0, 2.6), Vector3(0, 0.95, 0))

func _process(_dt: float) -> bool:
	_f += 1
	if _f == 20:
		root.get_viewport().get_texture().get_image().save_png(_out)
		return true
	return false
