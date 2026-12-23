class_name LostPages
extends Node3D
## The pages grandad tore out of the notebook (Village.PAGES), each put up where that part of the story
## happened. Whoever finds one takes it along for the whole team; it can be read again at home. The drawings
## are on one sheet, made by tools/lapok.py; the words are the game's own (lap_<id>).

const SHEET := "res://assets/textures/lapok.png"
const BIG := Vector2(512, 704)              # a page as it is read, four in a row on the sheet
const RULE := Vector2(117.0 / 206.0, 9.0 / 206.0)      # the first line to write on and how far apart, of its height
const W := 0.200                            # the paper itself, in metres
const H := 0.275
const GOLD := Color(1.0, 0.78, 0.36)

var w: World
var _all := {}                              # id -> [its nodes, its entry among the things to use]

func _init(world: World) -> void:
	w = world
	name = "LostPages"

func _ready() -> void:
	Game.base_changed.connect(refresh)

## Where a page is on the sheet, to be read, or (small) scribbled full as it hangs out there.
static func part(id: String, small := false) -> Rect2:
	var i := Village.PAGES.find(id)
	if small:
		return Rect2(520 + i * 272, 712, 256, 352)
	return Rect2(Vector2(i % 4, i / 4) * BIG, BIG)

static func picture(id: String) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = load(SHEET)
	a.region = part(id)
	return a

## Puts one up: `at` is its middle with its face towards +z, or for one nailed round a post the post's own
## middle there and `post` its radius. dry: under a roof, where no wind gets.
func add(id: String, at: Transform3D, post := 0.0, dry := false) -> void:
	var n := Node3D.new()
	n.transform = at
	add_child(n)
	var m := MeshInstance3D.new()
	m.mesh = _paper(post, id.hash() % 1000)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/lap.gdshader")
	mat.set_shader_parameter("sheet", load(SHEET))
	var r := part(id, true)
	mat.set_shader_parameter("part", Vector4(r.position.x / 2048.0, r.position.y / 1408.0, r.size.x / 2048.0, r.size.y / 1408.0))
	mat.set_shader_parameter("seed", float(id.hash() % 100) * 0.1)
	mat.set_shader_parameter("shelter", 1.0 if dry else 0.0)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 45.0
	n.add_child(m)
	var nail := MeshLib.sphere(0.0075, Gear.mat("iron", true), Vector3(0, H * 0.5 - 0.020, post + 0.012), 8)
	nail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nail.scale.z = 0.55
	nail.visibility_range_end = 12.0
	n.add_child(nail)
	_enter(id, [n], at * Vector3(0, 0, post))

## One that lies somewhere flat, face up, under a pebble.
func lay(id: String, at: Transform3D) -> void:
	add(id, at * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO), 0.0, true)

## The old track of the golden snail beside it.
func track(id: String, pts: PackedVector2Array, on := NAN) -> void:
	var g := GoldTrail.new()
	add_child(g)
	g.lay(w, pts, 0.0, id.hash() % 1000, on)
	_all[id][0].append(g)

func _enter(id: String, nodes: Array, p: Vector3) -> void:
	var it := {"id": "page:" + id, "pos": p, "r": 0.4, "prompt": "use_page"}
	w.interactables.append(it)
	_all[id] = [nodes, it]
	_show(id)

## Those the team has are gone from here.
func refresh() -> void:
	for id: String in _all:
		_show(id)

func _show(id: String) -> void:
	var here := not Game.pages.has(id)
	(_all[id][0][0] as Node3D).visible = here
	_all[id][1]["off"] = not here

## Where one is still waiting to be found (INF: not here, or found already).
func waiting(id: String) -> Vector3:
	return _all[id][1].pos if _all.has(id) and not Game.pages.has(id) else Vector3.INF

## The sheet of paper: a little crumpled, its lower corners lifting, bent round what it is nailed to.
static func _paper(post: float, seed_: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var lift := Vector2(r.randf_range(0.010, 0.030), r.randf_range(0.014, 0.036))       # left and right corner
	var nx := 12
	var ny := 16
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ny + 1:
		var v := float(j) / ny
		for i in nx + 1:
			var u := float(i) / nx
			var x := (u - 0.5) * W
			var low := maxf(0.0, (v - 0.45) / 0.55)
			var up := 0.004 + low * low * lerpf(lift.x, lift.y, u) * (0.35 + 0.65 * absf(u - 0.5) * 2.0)
			up += 0.010 * pow(absf(u - 0.5) * 2.0, 2.0) * (1.0 - v)
			up += 0.0022 * sin(x * 60.0 + v * 9.0 + seed_) * sin(v * 17.0 + seed_ * 0.3)
			var p := Vector3(x, (0.5 - v) * H, up)
			if post > 0.0:
				var a := x / post
				p = Vector3(sin(a) * (post + up), p.y, cos(a) * (post + up))
			st.set_uv(Vector2(u, v))
			st.add_vertex(p)
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			for q: int in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()
