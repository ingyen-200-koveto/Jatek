class_name WorldValley
extends WorldBase
## The whole valley of grandpa's map, one place to walk about in from end to end: our yard in its
## middle, the village in front of its gate, the meadow with the sweep well in the west, the old
## wood beyond the brook, the marsh in the east and the vineyard hill above it; behind the yard the
## old railway, the lower village, the lake, the mill and the castle on its hill.
##
## The land was surveyed beforehand by tools/volgy.py, from the same lines the map is drawn with:
## assets/maps/volgy.bin has its shape, what it is made of, where the water stands and every tree and
## bush; volgy.json says what is where in it, and where the roads, houses and places are.

const BIN := "res://assets/maps/volgy.bin"
const INDEX := "res://assets/maps/volgy.json"
const TILE := 32.0                   # the ground is drawn in squares of this size
const DECK := 0.42                   # the boardwalk's planks above the marsh water
const WALK_HW := 0.62                # and half its width

var J := {}
var _raw := PackedByteArray()
var _made := PackedByteArray()       # mud, grass, leaves, road at every ground point
var _wet := PackedByteArray()        # puddle, deep mud, puddle to look at
var lake: ShaderMaterial             # the two waters with a boat on them (see afloat)
var marsh: ShaderMaterial
var _wl := PackedFloat32Array()      # how high water stands there (-99 none)
var _zone := PackedByteArray()       # by metre: how much of wood, marsh, village; how much snails like it
var _zw := 0
var _cell_y := PackedFloat32Array()
var _ht: ImageTexture
var _far_h := PackedFloat32Array()
var _far := Rect2()                  # the far land's corner and (n, step)
var _stream: Cover.Stream
var _slices := {}                    # kind -> its instance lists by chunk
var _here := Vector3.ZERO            # wood, marsh and village round the camera, eased
var _walk := PackedVector2Array()
var _walk_box := Rect2()
var _br_c := Vector2.ZERO            # the stone bridge: middle, direction, half length, end heights
var _br_d := Vector2.ZERO
var _br_l := 0.0
var _br_y := Vector2.ZERO
var _part := PackedByteArray()       # by metre: 0 home, village and meadow, 1 the wood and the hill, 2 the marsh
var _decks: Array = []               # floors above the ground: [middle, along x, along z, half size, height]
var _deck_in := {}                   # 4 m square -> which of them reach into it
var things: ValleyThings
var _hole_mat: ShaderMaterial

func _bytes(what: String) -> PackedByteArray:
	var a: Array = J.arrays[what]
	return _raw.slice(int(a[0]), int(a[0]) + int(a[1]))

func _floats(what: String) -> PackedFloat32Array:
	return _bytes(what).to_float32_array()

## A place by its name in tools/volgy.py.
func place(what: String) -> Vector2:
	var a: Array = J.places[what]
	return Vector2(a[0], a[1])

func build(seed_v := 2026) -> void:
	super(seed_v)
	dig()

func _layout() -> void:
	super()
	J = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	Game.breathe()
	_raw = FileAccess.get_file_as_bytes(BIN).decompress(int(J.size), FileAccess.COMPRESSION_DEFLATE)
	Game.breathe()
	J.vans[FestNight.VAN_AT] = [-10.8, -12.35, 0.05]       # on the night of the festival he comes to the village
	var q: Array = J.play
	play = Rect2(q[0], q[1], q[2], q[3])
	_hw = int(J.nx)
	_hd = int(J.nz)
	inner = Rect2(J.x0, J.z0, (_hw - 1) * STEP, (_hd - 1) * STEP)
	_heights = _floats("h")
	_made = _bytes("mix")
	_wet = _bytes("wet")
	_wl = _floats("wl")
	_zone = _bytes("zones")
	_zw = (_hw - 1) / 2
	_part = _bytes("part")
	_cell_y = _floats("cell_y")
	_far_h = _floats("far_h")
	_far = Rect2(J.far.x0, J.far.z0, J.far.n, J.far.step)
	field_back = 1000.0
	water_y = -100.0
	mud_spots = []
	buyer_style = "van"
	place_id = ""
	snail_reach = 42.0
	has_paper = true
	shroom_n = 80
	hog_ok = true
	deer_ok = true
	gate_at = Vector2(-6.3, -10.0)
	spawn = Vector3(-5.9, 0.0, 0.8)
	cart_at = Vector3(-4.1, 0.0, -1.9)
	cart_yaw = 2.48
	_yard_at = [spawn, cart_at, cart_yaw]
	set_place("szel")
	rare = [[Snail.Species.ALBINO, 0.004]]
	for w: Array in J.walk:
		_walk.push_back(Vector2(w[0], w[1]))
	_walk_box = Rect2(_walk[0], Vector2.ZERO)
	for w in _walk:
		_walk_box = _walk_box.expand(w)
	_walk_box = _walk_box.grow(2.0)
	var a: Array = J.bridge.a
	var b: Array = J.bridge.b
	var pa := Vector2(a[0], a[1])
	var pb := Vector2(b[0], b[1])
	_br_c = (pa + pb) * 0.5
	_br_d = (pb - pa).normalized()
	_br_l = pa.distance_to(pb) * 0.5
	_br_y = Vector2(a[2], b[2])

## The buyer has four places to park: by the meadow, at the bridge, at the marsh gate and in the lower village.
## Or he sets up his table in the cellar, and then the night begins down there.
func set_place(id: String) -> bool:
	if id == "pince":
		dig()
	if not (J.vans as Dictionary).has(id) and not (id == "pince" and cellar):
		id = "szel"
	if place_id == id:
		return false
	place_id = id
	var down := id == "pince"
	buyer_style = "cellar" if down else "van"
	spawn = UNDER + cellar.spawn if down else _yard_at[0]
	cart_at = UNDER + cellar.cart_at if down else _yard_at[1]
	cart_yaw = cellar.cart_yaw if down else float(_yard_at[2])
	if down:
		stall_yaw = 0.0
		van_pos = UNDER + cellar.van_pos
		scale_pos = UNDER + cellar.scale_pos
		car_pos = van_pos
		return true
	var v: Array = J.vans[id]
	stall_yaw = v[2]
	van_pos = Vector3(v[0], 0, v[1])
	scale_pos = van_pos + Buyer.SCALE.rotated(Vector3.UP, stall_yaw)
	car_pos = van_pos                       # we come on foot
	return true

const PLACE_OF := ["szel", "erdo", "mocsar"]        # the parts of the valley by part_at()
const LOWER := 30.0                                  # south of this it is the lower valley

## The night's place that this spot belongs to.
func place_of(p: Vector3) -> String:
	if is_under(p):
		return "pince"
	var k := part_at(p.x, p.z)
	return "to" if k == 0 and p.z > LOWER else PLACE_OF[k]

func _in_yard(x: float, z: float) -> bool:
	return absf(x) < 14.0 and z > -12.0 and z < 11.0

# --- the land ----------------------------------------------------------------------------------

func height(x: float, z: float) -> float:
	if inner.has_point(Vector2(x, z)):
		return ground_y(x, z)
	if cellar and x > UNDER_X:
		return cellar.ground_y(x - UNDER.x, z)
	var n := int(_far.size.x)
	var u := clampf((x - _far.position.x) / _far.size.y, 0.0, n - 1.001)
	var v := clampf((z - _far.position.y) / _far.size.y, 0.0, n - 1.001)
	var i := int(u)
	var j := int(v)
	return lerpf(lerpf(_far_h[j * n + i], _far_h[j * n + i + 1], u - i), lerpf(_far_h[(j + 1) * n + i], _far_h[(j + 1) * n + i + 1], u - i), v - j)

func _height(x: float, z: float) -> float:
	return height(x, z)

## The ground point nearest to a place, as an index into the baked maps (-1 outside them).
func _at(x: float, z: float) -> int:
	var i := int(round((x - inner.position.x) / STEP))
	var j := int(round((z - inner.position.y) / STEP))
	return j * _hw + i if i >= 0 and j >= 0 and i < _hw and j < _hd else -1

func surface_mix(x: float, z: float) -> Array:
	var k := _at(x, z)
	if k < 0:
		return cellar.surface_mix(x - UNDER.x, z) if cellar and x > UNDER_X else [0.0, 1.0, 0.0, 0.0, 0.0]
	return [_made[k * 4] / 255.0, _made[k * 4 + 1] / 255.0, _made[k * 4 + 2] / 255.0, _made[k * 4 + 3] / 255.0, _wet[k * 4] / 255.0]

## The cart roads are trodden hard: only their puddles and the soft patches are real mud.
func surface(x: float, z: float) -> String:
	if cellar and x > UNDER_X:
		return cellar.surface(x - UNDER.x, z)
	if floor_y(x, z) > ground_y(x, z) + 0.05:
		return "wood" if _on_planks(x, z) else "road"
	var s := super(x, z)
	if s == "mud":
		var k := _at(x, z)
		if k >= 0 and _wet[k * 4] < 128 and _wet[k * 4 + 1] < 26 and water_depth(x, z) <= 0.02:
			return "dirt"
	return s

func live_wire(p: Vector3) -> Vector3:
	return things.shock_at(p) if things else Vector3.ZERO

func deep_mud(x: float, z: float) -> float:
	var k := _at(x, z)
	if k < 0:
		return cellar.deep_mud(x - UNDER.x, z) if cellar and x > UNDER_X else 0.0
	return _wet[k * 4 + 1] / 255.0

func water_depth(x: float, z: float) -> float:
	var k := _at(x, z)
	if k < 0:
		return cellar.water_depth(x - UNDER.x, z) if cellar and x > UNDER_X else 0.0
	if _wl[k] < -50.0:
		return 0.0
	return maxf(0.0, _wl[k] - ground_y(x, z))

## How much of a place is wood, marsh and village (x, y, z), and how much snails like it there.
func zone_at(x: float, z: float) -> Vector4:
	var i := int(x - inner.position.x)
	var j := int(z - inner.position.y)
	if i < 0 or j < 0 or i >= _zw or j >= _zone.size() / (_zw * 4):
		return Vector4.ZERO
	var k := (j * _zw + i) * 4
	return Vector4(_zone[k], _zone[k + 1], _zone[k + 2], _zone[k + 3]) / 255.0

## Which part of the valley this is: 0 ours and the village's, 1 behind the game fence, 2 the marsh.
func part_at(x: float, z: float) -> int:
	var i := int(x - inner.position.x)
	var j := int(z - inner.position.y)
	return _part[j * _zw + i] if i >= 0 and j >= 0 and i < _zw and (j * _zw + i) < _part.size() else 0

## May we go there yet?
func open_at(x: float, z: float) -> bool:
	match part_at(x, z):
		1:
			return Maps.unlocked("erdo")
		2:
			return Maps.unlocked("mocsar")
	return true

func _solid_init() -> void:
	_solid_w = int(inner.size.x / SOLID_CELL)
	_solid = _bytes("solid")
	tread_img = Image.create_from_data(_solid_w, int(inner.size.y / SOLID_CELL), false, Image.FORMAT_RGBA8, _bytes("tread"))

func is_solid(x: float, z: float) -> bool:
	if x > UNDER_X:
		return cellar != null and cellar.is_solid(x - UNDER.x, z)
	var i := int((x - inner.position.x) / SOLID_CELL)
	var k := int((z - inner.position.y) / SOLID_CELL) * _solid_w + i
	return i >= 0 and i < _solid_w and k >= 0 and k < _solid.size() and _solid[k] != 0

func _solid_set(x: float, z: float) -> void:
	var i := int((x - inner.position.x) / SOLID_CELL)
	var j := int((z - inner.position.y) / SOLID_CELL)
	if i < 0 or j < 0 or i >= _solid_w or j >= tread_img.get_height():
		return
	_solid[j * _solid_w + i] = 1
	if tread_tex == null:
		tread_img.set_pixel(i, j, Color(0, 0, 0.502, 0.502))      # nothing grows inside it either

func _bare(middle: Vector3, half: Vector2, yaw: float) -> void:
	if tread_tex != null:
		return
	var turn := Basis(Vector3.UP, -yaw)
	var r := half.length()
	var c := (Vector2(middle.x, middle.z) - inner.position) / SOLID_CELL
	for j in range(maxi(0, int(c.y - r / SOLID_CELL)), mini(tread_img.get_height(), int(c.y + r / SOLID_CELL) + 1)):
		for i in range(maxi(0, int(c.x - r / SOLID_CELL)), mini(_solid_w, int(c.x + r / SOLID_CELL) + 1)):
			var q := turn * Vector3((i + 0.5 - c.x) * SOLID_CELL, 0, (j + 0.5 - c.y) * SOLID_CELL)
			if absf(q.x) <= half.x and absf(q.z) <= half.y:
				tread_img.set_pixel(i, j, Color(0, 0, 0.502, 0.502))

## Things keep the long grass off themselves (what grows has done so already in the survey).
func _block(p: Vector2, r: float) -> void:
	if tread_tex != null or r > 6.0:
		return
	var c := (p - inner.position) / SOLID_CELL
	var rr := r / SOLID_CELL
	for y in range(maxi(0, int(c.y - rr)), mini(tread_img.get_height(), int(c.y + rr) + 1)):
		for x in range(maxi(0, int(c.x - rr)), mini(_solid_w, int(c.x + rr) + 1)):
			if Vector2(x + 0.5, y + 0.5).distance_to(c) < rr:
				var px := tread_img.get_pixel(x, y)
				px.r = minf(px.r, 0.45)
				tread_img.set_pixel(x, y, px)

func _image_tex(what: String, format: Image.Format, mips := false) -> ImageTexture:
	var im := Image.create_from_data(_hw, _hd, false, format, _bytes(what))
	if mips:
		im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _terrain() -> void:
	_ht = _image_tex("h", Image.FORMAT_RF)
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/ground_valley.gdshader")
	for t in ["grass", "mud", "litter", "road"]:
		gm.set_shader_parameter(t + "_col", load("res://assets/textures/%s_col.png" % t))
		gm.set_shader_parameter(t + "_nrm", load("res://assets/textures/%s_nrm.png" % t))
	gm.set_shader_parameter("grass_tint", grass_tint)
	gm.set_shader_parameter("litter_tint", litter_tint)
	gm.set_shader_parameter("gauge", track_gauge)
	gm.set_shader_parameter("org", inner.position)
	gm.set_shader_parameter("heights", _ht)
	gm.set_shader_parameter("made", _image_tex("mix", Image.FORMAT_RGBA8, true))
	gm.set_shader_parameter("wetness", _image_tex("wet", Image.FORMAT_RGBA8, true))
	gm.set_shader_parameter("tracks", _image_tex("trk", Image.FORMAT_RGBAH))
	_ground_mat = gm
	var ruin := place("rom")
	_hole_mat = gm.duplicate()
	_hole_mat.shader = load("res://shaders/ground_valley_hole.gdshader")
	_hole_mat.set_shader_parameter("hole", Vector4(ruin.x + ValleyThings.HATCH.x, ruin.y + ValleyThings.HATCH.y, 0.49, 0.42))
	var ruin_tile := Vector2i(((ruin - inner.position) / TILE).floor())
	# one flat grid for all the squares, in three finenesses; the shader lifts it
	var grids := [_grid(64, 0.5), _grid(32, 1.0), _grid(16, 2.0)]
	var from := [0.0, 58.0, 125.0]
	var cw := int(TILE / 4.0)
	for cz in int(inner.size.y / TILE):
		for cx in int(inner.size.x / TILE):
			var lo := INF
			var hi := -INF
			for j in cw:
				for i in cw:
					var k := ((cz * cw + j) * (_zw / 4) + cx * cw + i) * 2
					lo = minf(lo, _cell_y[k])
					hi = maxf(hi, _cell_y[k + 1])
			for l in 3:
				var g := MeshLib.mi(grids[l], _hole_mat if l == 0 and Vector2i(cx, cz) == ruin_tile else gm, Vector3(inner.position.x + cx * TILE, 0, inner.position.y + cz * TILE), Vector3.ZERO, false)
				g.custom_aabb = AABB(Vector3(0, lo - 1.0, 0), Vector3(TILE, hi - lo + 1.1, TILE))
				g.visibility_range_begin = from[l]
				if l < 2:
					g.visibility_range_end = from[l + 1]
				add_child(g)
	var shape := HeightMapShape3D.new()
	shape.map_width = (_hw + 1) / 2
	shape.map_depth = (_hd + 1) / 2
	shape.map_data = _floats("h1")
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	body.add_to_group("ground")
	cs.shape = shape
	body.add_child(cs)
	body.position = Vector3(inner.get_center().x, 0, inner.get_center().y)
	add_child(body)

## A flat square of n by n cells with a skirt hanging from its edges (see the shader).
func _grid(n: int, step: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var nr := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in n + 1:
		for i in n + 1:
			v.push_back(Vector3(i * step, 0, j * step))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			idx.append_array(PackedInt32Array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]))
	var rim: Array = []
	for i in n:
		rim.append(i)
	for j in n:
		rim.append(j * (n + 1) + n)
	for i in n:
		rim.append(n * (n + 1) + n - i)
	for j in n:
		rim.append((n - j) * (n + 1))
	var low := v.size()
	for r: int in rim:
		v.push_back(v[r] - Vector3(0, 0.9, 0))
	for k in rim.size():
		var k2 := (k + 1) % rim.size()
		idx.append_array(PackedInt32Array([rim[k], low + k, rim[k2], rim[k2], low + k, low + k2]))
	uv.resize(v.size())
	uv.fill(Vector2(step * 2.0, 0))
	nr.resize(v.size())
	nr.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## The land round about, up to where the mist takes it. Its lines run along our borders.
func _far_terrain() -> void:
	var n := int(_far.size.x)
	var step := _far.size.y
	var mix := _bytes("far_mix")
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var tan := PackedFloat32Array()
	var idx := PackedInt32Array()
	for j in n:
		for i in n:
			var k := j * n + i
			v.push_back(Vector3(_far.position.x + i * step, _far_h[k], _far.position.y + j * step))
			nr.push_back(Vector3(_far_h[j * n + maxi(i - 1, 0)] - _far_h[j * n + mini(i + 1, n - 1)], 2.0 * step, _far_h[maxi(j - 1, 0) * n + i] - _far_h[mini(j + 1, n - 1) * n + i]).normalized())
			col.push_back(Color8(mix[k * 4], mix[k * 4 + 1], mix[k * 4 + 2], mix[k * 4 + 3]))
			uv.push_back(Vector2(99, 0))
			tan.append_array(PackedFloat32Array([1, 0, 0, 1]))
	for j in n - 1:
		for i in n - 1:
			if inner.has_point(Vector2(_far.position.x + (i + 0.5) * step, _far.position.y + (j + 0.5) * step)):
				continue
			var a := j * n + i
			idx.append_array(PackedInt32Array([a, a + 1, a + n, a + 1, a + n + 1, a + n]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TANGENT] = tan
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/ground.gdshader")
	for t in ["grass", "mud", "litter", "road"]:
		fm.set_shader_parameter(t + "_col", load("res://assets/textures/%s_col.png" % t))
		fm.set_shader_parameter(t + "_nrm", load("res://assets/textures/%s_nrm.png" % t))
	add_child(MeshLib.mi(m, fm, Vector3.ZERO, Vector3.ZERO, false))

func _bounds() -> void:
	var c := play.get_center()
	for s: float in [-1.0, 1.0]:
		MeshLib.static_box(self, Vector3(play.size.x + 2, 70, 1), Vector3(c.x, 20, c.y + s * (play.size.y * 0.5 + 0.5)))
		MeshLib.static_box(self, Vector3(1, 70, play.size.y + 2), Vector3(c.x + s * (play.size.x * 0.5 + 0.5), 20, c.y))

## The mayor on the square, and the shopkeeper on the step before her door.
func village_spots() -> Dictionary:
	var h: Array = J.houses.bolt
	var shop := Vector3(h[0], 0, h[2]) + Basis(Vector3.UP, h[3]) * Vector3(-0.85, 0, 3.95)
	return {"polgi": [Vector3(-11.2, 0, -21.2), PI + 0.35], "boltos": [shop, h[3] + PI - 0.25]}

# --- floors above the ground ----------------------------------------------------------------------

func floor_y(x: float, z: float) -> float:
	if _in_yard(x, z):
		return super(x, z)
	if cellar and x > UNDER_X:
		return cellar.floor_y(x - UNDER.x, z)
	var gy := ground_y(x, z)
	var key := Vector2i(floori(x / 4.0), floori(z / 4.0))
	if _deck_in.has(key):
		var up := gy
		for i: int in _deck_in[key]:
			var d: Array = _decks[i]
			var p := Vector2(x, z) - (d[0] as Vector2)
			var out := maxf(absf(p.dot(d[1])) - (d[3] as Vector2).x, absf(p.dot(d[2])) - (d[3] as Vector2).y)
			if out < STAIR:
				up = maxf(up, lerpf(d[4], gy, clampf(out / STAIR, 0.0, 1.0)))
		if up > gy:
			return up
	var b := bridge_y(x, z)
	if b > gy:
		return b
	var w := walk_q(x, z)
	if w.x < WALK_HW:
		return maxf(gy, float(J.water) + DECK * smoothstep(0.0, 1.0, minf(w.y, w.z) / 1.2))
	return gy

const STAIR := 0.14                  # how far from its edge you begin to step up on a floor

## A floor in a building's frame: its middle, half its size, and how high it is there. Returns its number.
func deck(xf: Transform3D, middle: Vector2, half: Vector2, y: float, boards := false) -> int:
	var c := xf * Vector3(middle.x, y, middle.y)
	var p := Vector2(c.x, c.z)
	var r := half.length() + STAIR
	for j in range(floori((p.y - r) / 4.0), floori((p.y + r) / 4.0) + 1):
		for i in range(floori((p.x - r) / 4.0), floori((p.x + r) / 4.0) + 1):
			var key := Vector2i(i, j)
			if not _deck_in.has(key):
				_deck_in[key] = []
			_deck_in[key].append(_decks.size())
	_bare(c, half + Vector2(0.03, 0.03), atan2(-xf.basis.x.z, xf.basis.x.x))      # no grass comes up through a floor
	_decks.append([p, Vector2(xf.basis.x.x, xf.basis.x.z).normalized(), Vector2(xf.basis.z.x, xf.basis.z.z).normalized(), half, c.y, boards, c.y])
	return _decks.size() - 1

## Some floors are only there once somebody has mended them.
func deck_shown(i: int, on: bool) -> void:
	_decks[i][4] = _decks[i][6] if on else -1000.0

## Is the floor here planks (the shed, the caravan, the boardwalk, the hide), not stone or brick?
func _on_planks(x: float, z: float) -> bool:
	if _in_yard(x, z) or walk_q(x, z).x < WALK_HW:
		return true
	for i: int in _deck_in.get(Vector2i(floori(x / 4.0), floori(z / 4.0)), []):
		var d: Array = _decks[i]
		var p := Vector2(x, z) - (d[0] as Vector2)
		if d[5] and maxf(absf(p.dot(d[1])) - (d[3] as Vector2).x, absf(p.dot(d[2])) - (d[3] as Vector2).y) < STAIR:
			return true
	return false

## The top of the stone bridge here (-INF beside it): it rises in the middle.
func bridge_y(x: float, z: float) -> float:
	var q := Vector2(x, z) - _br_c
	var al := q.dot(_br_d)
	if absf(al) > _br_l or absf(q.dot(Vector2(-_br_d.y, _br_d.x))) > 1.7:
		return -INF
	return lerpf(_br_y.x, _br_y.y, 0.5 + 0.5 * al / _br_l) + bridge_rise(al / _br_l)

static func bridge_rise(k: float) -> float:
	return 0.72 * pow(maxf(0.0, cos(k * PI * 0.5)), 1.5) - 0.02

## The boardwalk near a point: (metres from its middle, metres from its start, metres to its end).
func walk_q(x: float, z: float) -> Vector3:
	var p := Vector2(x, z)
	if not _walk_box.has_point(p):
		return Vector3(99, 0, 0)
	var best := 99.0
	var at := 0
	for i in _walk.size():
		var d := p.distance_squared_to(_walk[i])
		if d < best * best:
			best = sqrt(d)
			at = i
	var step := _walk[0].distance_to(_walk[1])
	var o := Vector3(best, at * step, (_walk.size() - 1 - at) * step)
	for s in [-1, 1]:
		var j: int = at + s
		if j >= 0 and j < _walk.size():
			o.x = minf(o.x, p.distance_to(Geometry2D.get_closest_point_to_segment(p, _walk[at], _walk[j])))
	return o

# --- what stands in it ----------------------------------------------------------------------------

func _props() -> void:
	super()
	_waters()
	things = ValleyThings.new(self)
	add_child(things)
	things.build()
	# what the lobby looks at on the village's page: the street, then each thing to be mended
	for v: Array in [["village", Vector3(-9.8, 1.55, -17.4), Vector3(-11.2, 1.45, -21.2)],
			["village_lampak", Vector3(-9.5, 1.6, -17.4), Vector3(-14.2, 2.5, -21.8)],
			["village_ora", Vector3(-16.5, 1.6, -16.5), Vector3(-7.9, 4.8, -26.6)],
			["village_bolt", Vector3(-10.4, 1.6, -21.8), Vector3(-17.6, 1.55, -27.2)],
			["village_malom", Vector3(-22.6, 1.7, 136.0), Vector3(-18.0, 1.1, 131.8)],
			["village_viztorony", Vector3(-15.9, 2.9, -43.6), Vector3(-24.5, 4.8, -55.5)],
			["village_radio", Vector3(-43.2, 1.7, -16.6), Vector3(-45.4, 2.4, -28.5)],
			["village_szinpad", Vector3(-2.3, 1.65, -13.0), Vector3(2.4, 2.0, -21.4)]]:
		cam_views[v[0]] = Shed.aim(v[1], v[2])

func _mirrors_sky(m: ShaderMaterial) -> void:
	m.set_meta("sky", true)
	m.set_shader_parameter("shape_tex", sky_mat.get_shader_parameter("shape_tex"))
	m.set_shader_parameter("detail_tex", sky_mat.get_shader_parameter("detail_tex"))
	water_mats.append(m)

func _waters() -> void:
	for pts: Array in [J.brook, J.stream]:
		_run(pts, _water(0.35, Vector3(0.02, 0.032, 0.026), 0.85, 0.34))
	marsh = _water(0.0, Vector3(0.024, 0.036, 0.026), 1.0, 0.12, "water_hull")
	marsh.set_shader_parameter("duck", 1.0)
	_still(float(J.water), marsh)
	lake = _water(0.0, Vector3(0.018, 0.034, 0.034), 1.0, 0.09, "water_hull")
	_still(float(J.lake.y), lake)
	_shore()

## A boat's water line: from here to there along it, and how wide from the middle, in twelve steps
## (measured on the hulls of videk.py's csonak and mezo.py's ladik).
const HULLS := {
	"csonak": [-1.44, 1.556, [0.038, 0.170, 0.274, 0.337, 0.394, 0.411, 0.429, 0.414, 0.398, 0.348, 0.283, 0.196]],
	"ladik": [-1.125, 1.10, [0.277, 0.317, 0.345, 0.353, 0.360, 0.368, 0.369, 0.361, 0.354, 0.346, 0.319, 0.271]],
}

## A boat lies on this water: none of it inside the planks. (Again whenever it moves, kind "": the same boat.)
static func afloat(m: ShaderMaterial, xf: Transform3D, wy: float, kind := "") -> void:
	if m == null:
		return
	if kind != "":
		var h: Array = HULLS[kind]
		m.set_shader_parameter("hull_z", Vector2(h[0], h[1]))
		m.set_shader_parameter("hull_x", PackedFloat32Array(h[2]))
	m.set_shader_parameter("hull", Vector4(xf.origin.x, xf.origin.z, atan2(xf.basis.z.x, xf.basis.z.z), xf.origin.y - wy))
	m.set_shader_parameter("hull_lean", Vector2(xf.basis.x.y, xf.basis.z.y))

func _water(flow: float, murk: Vector3, open: float, banks: float, shader := "water") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.set_shader_parameter("flow", flow)
	m.set_shader_parameter("murk", murk)
	m.set_shader_parameter("open", open)
	m.set_shader_parameter("banks", banks)
	_mirrors_sky(m)
	return m

## Running water: a ribbon along its middle, a little wider than the water so it runs into the banks.
func _run(pts: Array, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	var row := 0
	for i in pts.size():
		var q: Array = pts[i]
		var a: Array = pts[maxi(i - 1, 0)]
		var b: Array = pts[mini(i + 1, pts.size() - 1)]
		var d := Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1])).normalized()
		if i > 0:
			along += Vector2(float(q[0]) - float(a[0]), float(q[1]) - float(a[1])).length()
		var hw := float(q[3]) + 0.4
		for s: float in [-1.0, 0.0, 1.0]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(s * hw, along))
			st.add_vertex(Vector3(float(q[0]) - d.y * hw * s, float(q[2]), float(q[1]) + d.x * hw * s))
		if i > 0:
			for s in 2:
				var k := row - 3 + s
				for n in [k, k + 3, k + 1, k + 1, k + 3, k + 4]:
					st.add_index(n)
		row += 3
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), mat, Vector3.ZERO, Vector3.ZERO, false))

## Standing water at one height: a still sheet, only where it shows.
func _still(wy: float, mat: Material) -> void:
	add_child(MeshLib.mi(_still_mesh(wy), mat, Vector3.ZERO, Vector3.ZERO, false))

func _still_mesh(wy: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := 4
	for j in range(0, _hd - 1, c * 2):
		Game.breathe()
		for i in range(0, _hw - 1, c * 2):
			var some := false
			for b in range(0, c * 2 + 1, 2):
				for a in range(0, c * 2 + 1, 2):
					var k := (j + b) * _hw + i + a
					some = some or (absf(_wl[k] - wy) < 0.001 and _heights[k] < wy + 0.05)
			if not some:
				continue
			var x := inner.position.x + i * STEP
			var z := inner.position.y + j * STEP
			for q: Vector2 in [Vector2(0, 0), Vector2(c, 0), Vector2(c, c), Vector2(0, 0), Vector2(c, c), Vector2(0, c)]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(x + q.x, z + q.y))
				st.add_vertex(Vector3(x + q.x, wy, z + q.y))
	return MeshLib.agree_winding(st.commit())

## Where the lake gets deep nobody wades on, from the shore or from the island.
func _shore() -> void:
	var y := float(J.lake.y) + 0.6
	for ring: Array in [J.lake.shore, J.lake.isle]:
		for i in ring.size():
			var a := Vector2(ring[i][0], ring[i][1])
			var b := Vector2(ring[(i + 1) % ring.size()][0], ring[(i + 1) % ring.size()][1])
			# in short lengths, and none where the landing stage goes out
			var n := maxi(1, int(ceil(a.distance_to(b) / 1.2)))
			var open := false
			for k in n:
				open = open or ValleyPlaces.through(a.lerp(b, (k + 0.5) / n))
			if not open:
				n = 1
			for k in n:
				var c := a.lerp(b, (k + 0.5) / n)
				if open and ValleyPlaces.through(c):
					continue
				MeshLib.static_box(self, Vector3(a.distance_to(b) / n + 0.3, 5.0, 0.3), Vector3(c.x, y, c.y), atan2(-(b.y - a.y), b.x - a.x))

func use(id: String) -> void:
	if id.begins_with("door:"):
		things.homes.set_door(id.get_slice(":", 1), id.get_slice(":", 2) == "1")

# --- trees and plants -------------------------------------------------------------------------------

## Everything of one kind the survey found a place for, as MultiMeshes by chunk (see World._scatter).
func _grow(kind: String, mesh: Mesh, mat: Material, vis_end: float, shadows := false, lod: Mesh = null, lod_from := 35.0) -> void:
	if not J.kinds.has(kind) or mesh == null:
		return
	Game.breathe()
	if not _slices.has(kind):
		var buf := _floats("i_" + kind)
		var starts: Array = J.kinds[kind].chunks
		var out: Array = []
		for c in starts.size() - 1:
			var part := buf.slice(int(starts[c]) * 16, int(starts[c + 1]) * 16)
			# the box round the roots and the biggest scale, so that a chunk's reach needs no counting later
			var box := AABB(Vector3(part[3], part[7], part[11]), Vector3.ZERO)
			var big := 0.0
			for i in range(0, part.size(), 16):
				box = box.expand(Vector3(part[i + 3], part[i + 7], part[i + 11]))
				big = maxf(big, Vector3(part[i + 1], part[i + 5], part[i + 9]).length_squared())
			out.append([part, box, sqrt(big)])
		_slices[kind] = out
	var vk := Game.view_k()
	vis_end *= vk
	lod_from = minf(lod_from * lerpf(0.75, 1.0, (vk - 0.5) * 2.0), vis_end * 0.6)
	var on := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var off := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var only := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var versions := [[mesh, 0.0, vis_end, on if shadows else off]]
	if lod != null:
		versions = [[mesh, 0.0, lod_from, off], [lod, lod_from, vis_end, on if shadows else off]]
		if shadows:
			versions.append([lod, 0.0, lod_from, only])
	for slice: Array in _slices[kind]:
		Game.breathe()
		var buf: PackedFloat32Array = slice[0]
		var made := {}
		for v: Array in versions:
			if not made.has(v[0]):
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_custom_data = true
				mm.mesh = v[0]
				mm.instance_count = buf.size() / 16
				mm.custom_aabb = MeshLib.reach(slice[1], v[0], slice[2])
				mm.buffer = buf
				made[v[0]] = mm
			var inst := MultiMeshInstance3D.new()
			inst.multimesh = made[v[0]]
			inst.set_meta("kind", kind)
			inst.material_override = mat
			inst.cast_shadow = v[3]
			if float(v[1]) > 0.0:
				inst.visibility_range_begin = v[1]
				inst.visibility_range_begin_margin = 3.0
			inst.visibility_range_end = v[2]
			if v[2] == vis_end:
				inst.visibility_range_end_margin = vis_end * 0.12
				inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			else:
				inst.visibility_range_end_margin = 3.0
			add_child(inst)

func _trees() -> void:
	_grown()
	for kind in 6:
		var parts := VegLib.tree(kind)
		var n := "tree%d" % kind
		_grow(n, parts[1], VegLib.bark_mat(n), 210.0, true, parts[4])
		_grow(n, parts[0], VegLib.leaf_mat(n), 210.0, true, parts[3])
	var dead := VegLib.snag()
	_grow("snag", dead[0], VegLib.bark_mat("snag"), 120.0, true, dead[1], 30.0)
	# trunks to bump into, and the sedge tussocks (knee high)
	var t := _floats("trunks")
	for i in range(0, t.size(), 3):
		Game.breathe()
		var low := t[i + 2] < 0.0
		MeshLib.static_cyl(self, absf(t[i + 2]), 1.0 if low else 4.0, Vector3(t[i], ground_y(t[i], t[i + 1]) + (0.4 if low else 2.0), t[i + 1]))

## Every plant's shape is worked out beforehand, one by one (they are kept).
func _grown() -> void:
	VegLib.snag()
	for far in [false, true]:
		for make: Callable in [VegLib.burdock, VegLib.fern, VegLib.nettle, VegLib.wild_garlic, MarshVeg.cattail, MarshVeg.tussock, Crops.corn, Crops.sunflower, Crops.cabbage, Crops.vine]:
			var t := Time.get_ticks_msec()
			make.call(far)
			if Time.get_ticks_msec() - t > 60:
				Game.trace_slow("%s %s" % [make.get_method(), far], Time.get_ticks_msec() - t)
			Game.breathe()
		for v in 2:
			MarshVeg.reed(v, far)
			Game.breathe()
			MarshVeg.lily(v, far)
			Game.breathe()
	Cover._layers()
	Game.breathe()

func _plants() -> void:
	for kind in 3:
		var parts := VegLib.bush(kind)
		var n := "bush%d" % kind
		_grow(n, parts[0], VegLib.leaf_mat(n), 110.0, true, parts[2], 28.0)
		_grow(n, parts[1], VegLib.bark_mat(n), 60.0, false, parts[3], 28.0)
	_grow("burdock", VegLib.burdock(), VegLib.veined_mat("burdock"), 55.0, true, VegLib.burdock(true), 14.0)
	_grow("fern", VegLib.fern(), VegLib.veined_mat("fern"), 48.0, false, VegLib.fern(true), 12.0)
	_grow("nettle", VegLib.nettle(), VegLib.veined_mat("nettle"), 48.0, false, VegLib.nettle(true), 9.5)
	_grow("garlic", VegLib.wild_garlic(), _leaf_mat(0.03), 40.0, false, VegLib.wild_garlic(true), 10.0)
	var reed := _leaf_mat(0.07, Color(0.3, 0.27, 0.16))
	for v in 2:
		_grow("reed%d" % v, MarshVeg.reed(v), reed, 80.0, false, MarshVeg.reed(v, true), 17.0)
		_grow("lily%d" % v, MarshVeg.lily(v), _leaf_mat(0.0, Color(0.12, 0.2, 0.05)), 50.0, false, MarshVeg.lily(v, true), 15.0)
	_grow("cattail", MarshVeg.cattail(), _leaf_mat(0.05, Color(0.2, 0.26, 0.12)), 60.0, false, MarshVeg.cattail(true), 16.0)
	_grow("tussock", MarshVeg.tussock(), _leaf_mat(0.02, Color(0.3, 0.27, 0.16)), 55.0, false, MarshVeg.tussock(true), 14.0)
	# what the village has sown
	var corn := _leaf_mat(0.055, Color(0.30, 0.34, 0.07))
	corn.set_shader_parameter("mottle", 0.5)
	_grow("kukorica", Crops.corn(), corn, 120.0, true, Crops.corn(true), 9.0)
	_grow("napraforgo", Crops.sunflower(), VegLib.veined_mat("sunflower"), 100.0, true, Crops.sunflower(true), 12.0)
	_grow("kaposzta", Crops.cabbage(), VegLib.veined_mat("cabbage"), 60.0, false, Crops.cabbage(true), 10.0)
	_grow("szolo", Crops.vine(), VegLib.veined_mat("vine"), 90.0, true, Crops.vine(true), 12.0)
	_slices.clear()

func _grass() -> void:
	field_tex = _image_tex("field", Image.FORMAT_RGBA8)
	tread_tex = ImageTexture.create_from_image(tread_img)
	_ground_mat.set_shader_parameter("tread", tread_tex)
	_hole_mat.set_shader_parameter("tread", tread_tex)
	_stream = Cover.Stream.new()
	add_child(_stream)
	_stream.setup(self, _ht, _cell_y, _bytes("cell_bits"))
	_raw = PackedByteArray()

# --- the cellar under the ruin -----------------------------------------------------------------------

const UNDER := Vector3(1500.0, 0.0, 0.0)      # it is this far off to one side: further than any eye of ours sees
const UNDER_X := 750.0
var cellar: WorldCellar              # there once we have opened it up (see dig)
var below := false                   # our own eyes are down there: its air, its sounds and no sky
var _yard_at: Array = []             # where a night begins up here: we, and the handcart (its place and its turn)

func dig() -> void:
	if cellar or Maps.apart or not Maps.unlocked("pince"):
		return
	var tick := Game.build_tick
	var far_on := Game.built()
	if tick.is_valid():
		Game.build_tick = func(_f: float): tick.call(far_on)
	cellar = WorldCellar.new()
	cellar.map_id = "pince"
	cellar.own_air = false
	cellar.home_at = UNDER
	cellar.position = UNDER
	add_child(cellar)
	cellar.set_process(false)
	cellar.build(2026)
	Game.build_tick = tick
	for it: Dictionary in cellar.interactables:
		it.pos = (it.pos as Vector3) + UNDER
		interactables.append(it)
	shroom_low = cellar.shroom_n
	if things:
		things.show_hatch()

func is_under(p: Vector3) -> bool:
	return p.x > UNDER_X

func has_sky() -> bool:
	return true

## The two ends of the way down: [where we stand, which way we look], in the ruin and on the steps.
func way_end(down: bool) -> Array:
	return [UNDER + cellar.WAY_IN, 0.0] if down else things.hatch_side()

func way(from: Vector3, to: Vector3) -> Vector3:
	if is_under(from) == is_under(to) or cellar == null:
		return to
	return UNDER + cellar.HATCH_AT if is_under(from) else things.hatch_at() + Vector3(0, 0.8, 0)

func far(from: Vector3, to: Vector3) -> float:
	if is_under(from) == is_under(to) or cellar == null:
		return from.distance_to(to)
	return from.distance_to(way(from, to)) + way(to, from).distance_to(to)

func on_map(p: Vector3) -> Vector3:
	return things.hatch_at() if is_under(p) else p

func low_spot(r: RandomNumberGenerator) -> Vector3:
	return cellar.snail_spot(r) + UNDER

func page_at(id: String) -> Vector3:
	var p := super(id)
	return cellar.page_at(id) if p == Vector3.INF and cellar else p

func refresh_pages() -> void:
	super()
	if cellar:
		cellar.refresh_pages()

## Our eyes have gone down, or come up again: the other air, and none of the sky's light down there.
func _change_air(down: bool) -> void:
	below = down
	outdoors = not down
	has_paper = not down
	wind_k = 0.0 if down else 1.0
	_we.environment = cellar.env if down else env
	for n: Node3D in [rain_fx, fireflies]:
		n.visible = not down
	moon.visible = not down
	if down:
		amb = cellar.amb
	set_rain(_rain)
	air_changed.emit()

func set_time(k: float) -> void:
	super(k)
	if cellar:
		cellar.set_time(k)
	if below:
		sun.visible = false
		cam_attr.dof_blur_far_distance = cellar.cam_attr.dof_blur_far_distance

func set_rain(r: float) -> void:
	super(r)
	if below:
		rain_fx.emitting = false
		RenderingServer.global_shader_parameter_set("rain_amount", WorldCellar.DAMP)

func night_factor() -> float:
	return 1.0 if below else super()

func trail(pos: Vector3, yaw: float, size: float) -> void:
	if cellar and is_under(pos):
		cellar.trail(pos - UNDER, yaw, size)
	else:
		super(pos, yaw, size)

func splat(pos: Vector3, yaw: float) -> void:
	if cellar and is_under(pos):
		cellar.splat(pos - UNDER, yaw)
	else:
		super(pos, yaw)

func clear_marks() -> void:
	super()
	if cellar:
		cellar.clear_marks()

# --- as you walk about --------------------------------------------------------------------------------

func follow(cam_pos: Vector3) -> void:
	var down := cellar != null and is_under(cam_pos)
	if down != below:
		_change_air(down)
	if down:
		return
	super(cam_pos)
	if _stream:
		_stream.follow(cam_pos)
	# under the trees it is darker and the air is thicker, over the marsh the mist stands
	var z := zone_at(cam_pos.x, cam_pos.z)
	var to := Vector3(z.x, z.y, z.z)
	_here = to if _here.distance_to(to) > 2.0 or _here == Vector3.ZERO else _here.move_toward(to, get_process_delta_time() * 0.35)
	light_k = lerpf(1.0, 0.6, _here.x)
	fog_k = 1.0 + 0.5 * _here.x + 0.65 * _here.y
	amb = {"rain": 1.0, "frogs": 0.35 + 1.0 * _here.y, "crickets": 1.0 - 0.45 * _here.x - 0.3 * _here.y}

# --- snails -----------------------------------------------------------------------------------------------

func snail_ok(x: float, z: float) -> bool:
	if x > UNDER_X:
		return cellar != null and cellar.snail_ok(x - UNDER.x, z)
	return play.grow(-1.0).has_point(Vector2(x, z)) and not is_solid(x, z) and open_at(x, z)

## They are out where the pin is tonight; elsewhere there are fewer, and in the village hardly any.
func snail_k_at(p: Vector3) -> float:
	if is_under(p):
		# as damp down there as ever, whatever the weather does up here
		return WorldCellar.OUT_K * (130.0 + 260.0 * maxf(_rain, WorldCellar.DAMP)) / (130.0 + 260.0 * _rain)
	var z := zone_at(p.x, p.z)
	# (once the street lamps burn, they come to the gardens there after all)
	var k := (1.0 + 0.10 * z.x + 0.18 * z.y) * lerpf(1.0, 0.62 if Village.has("lampak") else 0.16, z.z)
	if place_id == FestNight.VAN_AT:
		return k * 0.9                 # the night of the festival: it is good everywhere
	return k * (1.0 if place_of(p) == place_id else 0.6)

func lit_at(p: Vector3) -> bool:
	return Village.has("lampak") and zone_at(p.x, p.z).z > 0.3

const RARE_WOOD := [[Snail.Species.ALBINO, 0.0025], [Snail.Species.LEFTY, 0.0018]]
const RARE_MARSH := [[Snail.Species.POND, 0.006], [Snail.Species.RAMSHORN, 0.004], [Snail.Species.ALBINO, 0.0015]]

## Two that live in one place each: the candy-striped one under the apple trees, the star-spangled one up at the fort.
const RARE_ORCHARD := [[Snail.Species.CANDY, 0.014], [Snail.Species.ALBINO, 0.003]]
const RARE_FORT := [[Snail.Species.STAR, 0.011], [Snail.Species.ALBINO, 0.003]]

func rare_at(p: Vector3) -> Array:
	if is_under(p) and cellar:
		return cellar.rare
	var from := func(id: String) -> float: return Vector2(p.x - float(J.places[id][0]), p.z - float(J.places[id][1])).length()
	if from.call("gyumolcsos") < 17.0:
		return RARE_ORCHARD
	if from.call("var") < 27.0:
		return RARE_FORT
	var z := zone_at(p.x, p.z)
	if z.y > 0.45:
		return RARE_MARSH
	return RARE_WOOD if z.x > 0.45 else rare

func water_spot(r: RandomNumberGenerator, near: Vector3) -> Vector3:
	if is_under(near):
		return Vector3.INF
	for attempt in 60:
		var a := r.randf() * TAU
		var d := r.randf_range(0.5, 14.0)
		var x := near.x + cos(a) * d
		var z := near.z + sin(a) * d
		var deep := water_depth(x, z)
		if deep > 0.004 and deep < 0.04 and play.has_point(Vector2(x, z)) and not is_solid(x, z):
			return Vector3(x, ground_y(x, z), z)
	return Vector3.INF

## Out of the bushes near somebody who is off in the fields, never in the village.
func beast_spot(r: RandomNumberGenerator, pickers: Array, away: float) -> Vector3:
	pickers = pickers.filter(func(p: Vector3): return not is_under(p))
	if pickers.is_empty():
		return Vector3.INF
	var c: Vector3 = pickers[r.randi() % pickers.size()]
	if zone_at(c.x, c.z).z > 0.3:
		return Vector3.INF
	for i in 40:
		var p := snail_spot_near(r, c, away, away + 16.0)
		if zone_at(p.x, p.z).z > 0.25 or water_depth(p.x, p.z) > 0.05:
			continue
		var near := false
		for q in pickers:
			near = near or (q as Vector3).distance_to(p) < away * 0.9
		if not near:
			return p
	return Vector3.INF

## Somewhere they like, anywhere in the valley.
func snail_spot(r: RandomNumberGenerator) -> Vector3:
	for attempt in 80:
		var x := r.randf_range(play.position.x + 1.0, play.end.x - 1.0)
		var z := r.randf_range(play.position.y + 1.0, play.end.y - 1.0)
		if r.randf() < zone_at(x, z).w * 1.4 and snail_ok(x, z):
			return Vector3(x, ground_y(x, z), z)
	return Vector3(spawn.x, ground_y(spawn.x, spawn.z - 3.0), spawn.z - 3.0)

func snail_spot_beside(r: RandomNumberGenerator, c: Vector3, rmin: float, rmax: float) -> Vector3:
	return cellar.snail_spot_beside(r, c - UNDER, rmin, rmax) + UNDER if cellar and is_under(c) else super(r, c, rmin, rmax)

func snail_spot_near(r: RandomNumberGenerator, c: Vector3, rmin: float, rmax: float, avoid := Vector3.ZERO, avoid_cos := 2.0) -> Vector3:
	if cellar and is_under(c):
		return cellar.snail_spot_near(r, c - UNDER, rmin, rmax, avoid, avoid_cos) + UNDER
	var fair := Vector3.INF
	for attempt in 34:
		var a := r.randf() * TAU
		if avoid != Vector3.ZERO and Vector3(cos(a), 0, sin(a)).dot(avoid) > avoid_cos:
			continue
		var d := r.randf_range(rmin, rmax)
		var x := c.x + cos(a) * d
		var z := c.z + sin(a) * d
		if not snail_ok(x, z):
			continue
		var like := zone_at(x, z).w
		if like <= 0.01:
			continue
		fair = Vector3(x, ground_y(x, z), z)
		if r.randf() < 0.25 + like:
			return fair
	return fair if fair != Vector3.INF else snail_spot(r)
