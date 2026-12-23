class_name Keepsakes
## What is left at home of grandad's story: his photograph from the festival of 1987, the jar he showed the
## golden snail in, standing open, the golden snail beside it for as long as it stays, and next to the old
## photograph the one that was taken on the stage this time.

const OLD_W := 0.186                 # the old frame's outer size
const PRINT := Vector2(0.205, 0.155)

## root: the vehicle's own space. jar: where the jar stands; old, new: where the pictures hang (the middle
## of their backs, facing +z). Returns the golden snail if it is at home.
static func put(root: Node3D, jar: Vector3, old: Transform3D, new: Transform3D) -> Node3D:
	root.add_child(Gear.part("befottes", jar, Gear.KIS))
	var glass := Gear.part("befottes_uveg", jar, Gear.KIS)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glass)
	var pic := Gear.part("foto87", Vector3.ZERO, Gear.ROOM)
	root.add_child(pic)
	pic.transform = old
	if int(Game.fest.held) > 0:
		_photo(root, new)
	for e in Game.collection:
		if int(e[0]) == Snail.Species.GOLDEN:
			return _gold(root, jar + Vector3(0.090, 0.0085, 0.030), float(e[1]), float(e[2]))
	return null

## The picture everybody's own game took on the stage, in a plain wooden frame.
static func _photo(root: Node3D, at: Transform3D) -> void:
	var tex: Texture2D = null
	if FileAccess.file_exists(FestShow.PHOTO):
		var im := Image.load_from_file(FestShow.PHOTO)
		if im and not im.is_empty():
			im.generate_mipmaps()
			tex = ImageTexture.create_from_image(im)
	if tex == null:
		tex = load("res://assets/textures/fesztival.jpg")
	var n := Node3D.new()
	root.add_child(n)
	n.transform = at
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.32
	m.metallic_specular = 0.4
	var q := QuadMesh.new()
	q.size = PRINT
	n.add_child(MeshLib.mi(q, m, Vector3(0, 0, 0.0055)))
	var wood := MeshLib.tex_in("wood_fine", Color(0.46, 0.27, 0.13), 5.0)
	var b := 0.017
	var w := PRINT.x * 0.5 + b * 0.5 - 0.002
	var h := PRINT.y * 0.5 + b * 0.5 - 0.002
	for s: float in [-1.0, 1.0]:
		n.add_child(MeshLib.rbox(Vector3(PRINT.x + b * 2.0 - 0.004, b, 0.016), 0.0035, wood, Vector3(0, s * h, 0.007)))
		n.add_child(MeshLib.rbox(Vector3(b, PRINT.y + b * 2.0 - 0.0046, 0.0150), 0.0035, wood, Vector3(s * w, 0, 0.0068)))

## It has the run of the shelf; a little light of its own goes with it.
static func _gold(root: Node3D, at: Vector3, mm: float, seed_v: float) -> Node3D:
	var s := Snail.make_model(mm * 2.1, Snail.Species.GOLDEN, seed_v, true)
	s.position = at
	s.rotation.y = -2.35
	root.add_child(s)
	var body := s.get_node("Body") as GeometryInstance3D
	body.set_instance_shader_parameter("crawl", 0.35)
	var l := OmniLight3D.new()
	l.position = at + Vector3(0.05, 0.16, 0.14)
	l.light_color = Color(1.0, 0.80, 0.45)
	l.light_energy = 0.10
	l.omni_range = 0.7
	root.add_child(l)
	var sp := FestNight.sparks(9, 0.05, 0.17, 2.2, 0.35)
	sp.position = at + Vector3(0, 0.03, 0)
	root.add_child(sp)
	return s
