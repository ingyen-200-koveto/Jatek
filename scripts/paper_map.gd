class_name PaperMap
extends Node3D
## Grandpa's map in our own two hands (M): it unfolds like an accordion, the headlamp shines on it,
## and it is scribbled over with where everybody is (shaders/terkep_kez.gdshader). Hangs on the camera.
## It has two sheets, the valley round our yard and the one below it: out comes the one we stand on, and
## M once more puts it away.

const LAYER := 16                      # lit by a lamp of its own: the headlamp would bleach it this close
const W := 0.56
const H := W * 950.0 / 1700.0
const COLS := 4                        # it folds into this many panels
const IN_PANEL := 6
const ROWS := 8
const MM := Vector2(1700.0, 950.0)     # the drawing
const HOME_MM: Array[Vector2] = [Vector2(890.0, 815.0), Vector2(890.0, -40.0)]  # where the yard is on each sheet,
const MM_M := 0.2                      # and how many metres a millimetre is
const PAINTED: Array[String] = ["terkep", "terkep2"]
const PART: Array[float] = [0.7771739, 1.0]    # how much of the texture is the sheet (scraps of paper are below the first)
const SPLIT := 17.5                    # the second one begins so far south of the yard
const AT := Vector3(0.0, -0.095, -0.385)
const DOWN := Vector3(0.02, -0.52, -0.30)
const TILT := -0.42
const HAND_K := 0.98
const GRIP := Vector3(-0.0297, -0.0471, -0.1164)  # where the thumb presses the sheet on the fingers (hand space,
const ALONG := Vector3(0.0, -0.7071, -0.7071)    # the "sheet" pose), the way the sheet runs on from there,
const FRONT := Vector3(0.0, -0.7071, 0.7071)     # and the side of it the thumb is on
const ELBOW := Vector3(0.33, -0.56, 0.02)
const GRIP_V := 0.74                   # how far down the edges the hands are
## The names in the ribbons: middle and width, millimetres on the drawing, and which sheet.
const NAMES := {"szel": [Vector2(334, 806), 245.0, 0], "erdo": [Vector2(416, 420), 245.0, 0], "mocsar": [Vector2(1372, 706), 245.0, 0], "bazis": [Vector2(880, 872), 215.0, 0],
	"to": [Vector2(400, 706), 245.0, 1]}
const MARKS := 16                      # so many the shader can draw
enum { ME = 1, FRIEND, VAN, BUCKET, GOAL, ASK }

var player: Player
var used := false                 # has been taken out at all (nobody needs telling about it then)
var wanted := false                    # we want to read it
var k := 0.0                           # 0 put away .. 1 held up
var sheet := 0                         # the one in our hands
var _sheet: MeshInstance3D
var _mat: ShaderMaterial
var _back: StandardMaterial3D
var _hands: Array = []                 # right, left
var _lamp: SpotLight3D
var _names := Node3D.new()
var _built := -1.0
var _tags: Array = []

static func on_map(x: float, z: float, on := 0) -> Vector2:
	return Vector2(x, z) / MM_M + HOME_MM[on]

## The sheet we stand on.
func here() -> int:
	return 1 if player.position.z > SPLIT else 0

func setup(p: Player) -> void:
	player = p
	visible = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_names) and _names.get_parent() == null:
		_names.free()                    # nobody has ever taken it out

## The sheet and the hands are made the first time somebody takes the map out.
func _make() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/terkep_kez.gdshader")
	_mat.set_shader_parameter("sketch", load("res://assets/textures/terkep_vazlat.png"))
	_mat.set_shader_parameter("places", load("res://assets/textures/terkep_maszk.png"))
	_mat.set_shader_parameter("cols", float(COLS))
	_mat.set_shader_parameter("sheet", Vector2(W, H))
	_back = MeshLib.std(Color(0.66, 0.60, 0.48), 0.95)
	_sheet = MeshInstance3D.new()
	_sheet.extra_cull_margin = 0.3
	add_child(_sheet)
	_sheet.add_child(_names)
	for id: String in NAMES:
		var q: Array = NAMES[id]
		var l := ValleyThings.words("", float(q[1]) / MM.x * W, 26.0 / MM.x * W, MapBoard.INK, "Fredoka")
		l.name = id
		l.visibility_range_end = 0.0
		_names.add_child(l)
	_lamp = SpotLight3D.new()
	_lamp.position = Vector3(0.05, 0.10, 0.02)
	_lamp.light_color = Color(1.0, 0.94, 0.84)
	_lamp.spot_angle = 58.0
	_lamp.spot_range = 1.4
	_lamp.spot_attenuation = 0.5
	_lamp.light_cull_mask = LAYER
	_lamp.light_specular = 0.3
	add_child(_lamp)
	_lamp.basis = Basis.looking_at(AT - _lamp.position)

func refresh_look() -> void:
	for h: FpHand in _hands:
		h.queue_free()
	_hands.clear()

func _make_hands() -> void:
	for left: bool in [false, true]:
		var h := FpHand.make(left, player.view._look())
		h.size = HAND_K
		h.top_level = true
		add_child(h)
		h.pose("sheet", true)
		_hands.append(h)
	Gear.no_shadows(self, LAYER)

## The key for it: out it comes, and away with it.
func key() -> void:
	open(not wanted)

func _put(i: int) -> void:
	sheet = i
	_mat.set_shader_parameter("painted", load("res://assets/textures/%s.png" % PAINTED[i]))
	_mat.set_shader_parameter("map_rows", PART[i])
	# (what has not been opened yet is all on the first sheet)
	_mat.set_shader_parameter("opened", Vector2.ONE if i == 1 else Vector2(1.0 if Maps.unlocked("erdo") else 0.0, 1.0 if Maps.unlocked("mocsar") else 0.0))
	_built = -1.0
	for l: Node3D in _names.get_children():
		if NAMES.has(String(l.name)):
			l.visible = int(NAMES[String(l.name)][2]) == i

func open(on: bool) -> void:
	if on == wanted:
		return
	wanted = on
	used = true
	if on:
		if _sheet == null:
			_make()
		if _hands.is_empty():
			_make_hands()
		_put(here())
		for id: String in NAMES:
			var l: Label3D = _names.get_node(id)
			var here := id == "bazis" or Maps.unlocked(id)
			var q: Array = NAMES[id]
			var f := l.font
			l.text = Maps.title(id).get_slice(",", 0)
			l.modulate = MapBoard.INK if here else MapBoard.PENCIL
			var s := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size)
			l.pixel_size = minf(28.0 / (l.font_size * 0.72), float(q[1]) / maxf(s.x, 1.0)) / MM.x * W
		visible = true
	Game.play("paper_open" if on else "paper_shut", -7.0, randf_range(0.94, 1.06))

## What is scribbled on it: [x, z, turn, what, colour, name] each, in the world. Whoever is on the other sheet
## stands at the edge of this one, and so does what we have to do there; what is only to be found there is not on it.
func scribble(list: Array) -> void:
	if _mat == null or not visible:
		return
	var at := PackedVector4Array()
	var col := PackedVector4Array()
	var tags := 0
	var taken: Array[Rect2] = []
	for m: Array in list:
		if at.size() >= MARKS:
			break
		var p := on_map(m[0], m[1], sheet)
		if not Rect2(Vector2(44, 44), MM - Vector2(88, 88)).has_point(p):
			if int(m[3]) in [ASK, GOAL] and String(m[5]) == "":
				continue
			p = p.clamp(Vector2(74, 74), MM - Vector2(74, 74))
			for id: String in NAMES:          # (beside a place's name there, not across it)
				var q: Array = NAMES[id]
				var wide := float(q[1]) * 0.5 + 78.0
				if int(q[2]) == sheet and absf(p.y - q[0].y) < 64.0 and absf(p.x - q[0].x) < wide:
					p.x = q[0].x + (wide if p.x > q[0].x else -wide)
		at.append(Vector4(p.x, p.y, m[2], m[3]))
		var c: Color = m[4]
		c = c.srgb_to_linear()
		col.append(Vector4(c.r, c.g, c.b, 1.0))
		if String(m[5]) != "":
			if tags >= _tags.size():
				var l := ValleyThings.words("", 0.2, 29.0 / MM.x * W, Color(0.13, 0.08, 0.05), "Nunito", 18)
				var bold := FontVariation.new()     # (written over the drawing: thick, with the paper left clear round it)
				bold.base_font = l.font
				bold.variation_embolden = 0.9
				l.font = bold
				l.outline_modulate = Color(0.80, 0.72, 0.54)
				l.alpha_cut = Label3D.ALPHA_CUT_DISABLED        # (letters over their own edges, not into them)
				l.render_priority = 2
				l.outline_render_priority = 1
				l.visibility_range_end = 0.0
				l.layers = LAYER
				_names.add_child(l)
				_tags.append(l)
			var tag: Label3D = _tags[tags]
			tag.text = String(m[5]).left(14)
			var wide := tag.font.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag.font_size).x * tag.pixel_size / W * MM.x
			tag.set_meta("mm", _clear(p, 62.0 if int(m[3]) in [VAN, ASK] else 34.0, Vector2(wide + 6.0, 29.0), taken))
			_lay(tag, tag.get_meta("mm"))
			tag.visible = true
			tags += 1
	for i in range(tags, _tags.size()):
		(_tags[i] as Label3D).visible = false
	_mat.set_shader_parameter("marks", at.size())
	at.resize(MARKS)
	col.resize(MARKS)
	_mat.set_shader_parameter("mark", at)
	_mat.set_shader_parameter("mark_col", col)

## Where a name goes by its mark: over it, or under it near the upper edge; and when several stand close together,
## their names one over the other instead of all in the same place.
func _clear(p: Vector2, over: float, size: Vector2, taken: Array[Rect2]) -> Vector2:
	for way: float in ([-1.0, 1.0] if p.y > 130.0 else [1.0]):
		var q := p + Vector2(0, -over if way < 0.0 else 54.0)
		while q.y > 40.0 and q.y < MM.y - 40.0:
			var r := Rect2(q - size * 0.5, size)
			if not taken.any(func(o: Rect2) -> bool: return o.intersects(r)):
				taken.append(r)
				return q
			q.y += way * size.y
	return p + Vector2(0, -over)

var _fold := 1.0

## A point of the sheet (u to the right, v down, 0..1) as it is folded now, in the sheet's own space.
func point(u: float, v: float) -> Vector3:
	var c := clampf(u, 0.0, 1.0) * COLS
	var i := mini(int(c), COLS - 1)
	return _in_panel(i, c - i, v)

## Point f (0..1) across panel i.
func _in_panel(i: int, f: float, v: float) -> Vector3:
	var a := lerpf(0.09, 1.50, _fold)
	var w := W / COLS
	var c := i + f
	var u := c / COLS
	var x := (c - COLS * 0.5) * w * cos(a)
	var z := (f if i % 2 == 0 else 1.0 - f) * w * sin(a)
	var o := 1.0 - _fold
	z += o * (0.05 * pow(absf(u * 2.0 - 1.0), 2.0) - 0.007 * (1.0 - absf(v * 2.0 - 1.0)) - 0.03 * pow(maxf(0.0, 0.42 - v) / 0.42, 2.0))
	return Vector3(x, (0.5 - v) * H, z)

## Lays a word flat on the sheet, its middle at a point of the drawing.
func _lay(l: Node3D, mm: Vector2) -> void:
	var u := mm.x / MM.x
	var v := mm.y / MM.y
	var x := (point(u + 0.05, v) - point(u - 0.05, v)).normalized()
	var y := (point(u, v - 0.03) - point(u, v + 0.03)).normalized()
	var z := x.cross(y).normalized()
	# clear of the sheet at its ends too, where that bends towards us
	var up := 0.0
	var at := point(u, v)
	for e: float in [-0.066, -0.03, 0.03, 0.066]:
		up = maxf(up, (point(u + e, v) - at).dot(z))
	l.transform = Transform3D(Basis(x, z.cross(x), z), at + z * (up + 0.0018))

func _build() -> void:
	var mesh := ArrayMesh.new()
	for back in 2:
		var ps := PackedVector3Array()
		var ns := PackedVector3Array()
		var uv := PackedVector2Array()
		var ix := PackedInt32Array()
		for c in COLS:
			var first := ps.size()
			for j in ROWS + 1:
				for i in IN_PANEL + 1:
					# each side of a crease keeps its own slope
					var f := float(i) / IN_PANEL
					var u := (c + f) / COLS
					var v := float(j) / ROWS
					var p := _in_panel(c, f, v)
					var e := 0.002
					var du := _in_panel(c, f + (e if i < IN_PANEL else -e), v) - p
					var dv := _in_panel(c, f, v + (e if j * 2 < ROWS else -e)) - p
					var n := du.cross(dv).normalized() * (1.0 if (i < IN_PANEL) != (j * 2 < ROWS) else -1.0)
					ps.append(p - (n * 0.0006 if back else Vector3.ZERO))
					ns.append(-n if back else n)
					uv.append(Vector2(u, v * PART[sheet]))
			for j in ROWS:
				for i in IN_PANEL:
					var q := first + j * (IN_PANEL + 1) + i
					var r := q + IN_PANEL + 1
					if back:
						ix.append_array([q, r, q + 1, q + 1, r, r + 1])
					else:
						ix.append_array([q, q + 1, r, q + 1, r + 1, r])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = ps
		a[Mesh.ARRAY_NORMAL] = ns
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = ix
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(back, _back if back else _mat)
	_sheet.mesh = mesh
	for l in _names.get_children():
		var mm: Vector2 = NAMES[String(l.name)][0] if NAMES.has(String(l.name)) else l.get_meta("mm", Vector2.ZERO)
		_lay(l, mm)
	_names.visible = _fold < 0.4

func update(dt: float) -> void:
	# (somebody who walks over the edge of the drawing goes on reading on the other side of it)
	if wanted and sheet != here() and absf(player.position.z - SPLIT) > 3.0:
		_put(here())
	var to := 1.0 if wanted else 0.0
	k = move_toward(k, to, dt / (0.62 if to > k else 0.42))
	if k <= 0.0:
		visible = false
	if not visible:
		return
	var up := smoothstep(0.0, 0.62, k)
	_fold = 1.0 - smoothstep(0.30, 1.0, k)
	if absf(_fold - _built) > 0.0005:
		_built = _fold
		_build()
	# it is held up in front of us, moving a little with the steps and with the breath
	var s := player._bob
	var m := player.moving
	var t := Time.get_ticks_msec() * 0.001
	var p := DOWN.lerp(AT, up) + Vector3(cos(s * 0.5) * 0.004, -absf(sin(s)) * 0.007, 0) * m + Vector3(0, sin(t * 1.4) * 0.0014, 0)
	_sheet.transform = Transform3D(Basis(Vector3.RIGHT, TILT + sin(t * 1.4) * 0.006 - (1.0 - up) * 0.5) * Basis(Vector3.BACK, sin(s * 0.5) * 0.012 * m), p)
	_lamp.light_energy = lerpf(_lamp.light_energy, (0.62 if player.lamp_on else 0.075) * up, minf(1.0, dt * 10.0))
	if _hands.is_empty():                    # (new gloves or a new coat came while it was open)
		_make_hands()
	for i in 2:
		_hold(_hands[i], i == 1)

## Thumb on the drawing, four fingers behind it.
func _hold(h: FpHand, left: bool) -> void:
	var edge := point(0.0 if left else 1.0, GRIP_V)
	var near := point(0.1 if left else 0.9, GRIP_V)
	h.global_transform = grip_at(_sheet.global_transform, edge, (near - edge).normalized(), left, HAND_K)
	h.aim(player.camera.global_transform * (ELBOW * Vector3(-1.0 if left else 1.0, 1.0, 1.0)))

## Where a hand goes that holds a sheet at a point of its edge (both in the sheet's own space).
static func grip_at(g: Transform3D, edge: Vector3, inward: Vector3, left: bool, size: float) -> Transform3D:
	var side := -1.0 if left else 1.0
	var gb := g.basis.orthonormalized()
	var n := (gb * Vector3(-inward.z, 0.0, inward.x)).normalized() * -side
	var rise := 0.24
	var f1 := (gb * (inward * cos(rise) + Vector3.UP * sin(rise))).normalized()
	var b := (Basis(f1, n, f1.cross(n)) * Basis(ALONG, FRONT, ALONG.cross(FRONT)).transposed()).orthonormalized()
	# the heel of the hand stays off the sheet: its little finger's side leans back a little
	b = Basis((b * Vector3(side, 0.0, 0.0)).cross(-n).normalized(), 0.24) * b
	return Transform3D(b.scaled(Vector3.ONE * size), g * edge + gb * inward * 0.027 - b * (GRIP * Vector3(side, 1.0, 1.0)) * size)

const PROP_W := 0.36
static var _prop: ArrayMesh

## The sheet as the others see it in somebody's hands.
static func prop() -> MeshInstance3D:
	if _prop == null:
		var front: Material = null
		var lap := Gear.part("terkep_lap", Vector3.ZERO, Gear.YARD)
		front = lap.mesh.surface_get_material(0)
		lap.free()
		_prop = ArrayMesh.new()
		var h := PROP_W * MM.y / MM.x
		for back in 2:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for j in 5:
				for i in 13:
					var u := i / 12.0
					var v := j / 4.0
					var q := u * 2.0 - 1.0
					st.set_uv(Vector2(u, v * 0.7771739))
					var n := Vector3(-0.16 * q, 0.0, 1.0).normalized()
					st.set_normal(-n if back else n)
					st.add_vertex(Vector3((u - 0.5) * PROP_W, (0.5 - v) * h, prop_z(u) + 0.004 * absf(fmod(u * 4.0, 2.0) - 1.0)) - (n * 0.0008 if back else Vector3.ZERO))
			for j in 4:
				for i in 12:
					var a := j * 13 + i
					for k: int in ([a, a + 13, a + 1, a + 1, a + 13, a + 14] if back else [a, a + 1, a + 13, a + 1, a + 14, a + 13]):
						st.add_index(k)
			if not back:
				st.generate_tangents()
			_prop = st.commit(_prop)
			_prop.surface_set_material(back, MeshLib.std(Color(0.80, 0.72, 0.56), 0.95) if back else front)
	var m := MeshInstance3D.new()
	m.mesh = _prop
	m.set_instance_shader_parameter("opened", Vector2(1.0 if Maps.unlocked("erdo") else 0.0, 1.0 if Maps.unlocked("mocsar") else 0.0))
	return m

static func prop_z(u: float) -> float:
	return 0.034 * pow(absf(u * 2.0 - 1.0), 2.0)
