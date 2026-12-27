class_name ShroomField
extends Node3D
## Tonight's mushrooms. None of them is a real species: they are made up for the game, and so is
## what they do. They come up in damp spots and grow while it rains. One that has grown big
## enough can be eaten, and for a while it does one thing for whoever ate it (the raincaller does
## it for the whole team). The host decides where they come up and who ate which; every machine
## grows them the same way from the night's weather.
##
##   eye      Csigaszem   snails nearby glow faintly, even down in the grass
##   lure     Csalogató   snails come out round you and crawl your way
##   feather  Pihelépés   you can't squash a snail, and they don't hide from you
##   rain     Esőhívás    it pours for a while, and more snails come out everywhere

const KINDS := ["eye", "lure", "feather", "rain"]
const SHARE := [0.26, 0.28, 0.28, 0.18]
const SECS := {"eye": 45.0, "lure": 35.0, "feather": 60.0, "rain": 40.0}   # eaten at full size
const RIPE := 0.5              # big enough to eat from here on
const SHOW := 1.6              # drawn a bit bigger than life, like the snails, so they read at night

var world: World
var items := {}                # id -> {"k", "pos", "g", "node", "it"}
var rng := RandomNumberGenerator.new()
var _next := 1
var _regrow: Array = []        # host: night times when a new one comes up somewhere
static var _meshes := {}
static var _mats := {}

func setup(w: World) -> void:
	world = w

func clear() -> void:
	for id in items.keys():
		_drop(int(id))
	items.clear()
	_regrow.clear()

# --- host: where they come up ------------------------------------------------------------------

## The night's first mushrooms, as data for everyone. Some have grown already; most are small.
func host_make(seed_v: int) -> Array:
	rng.seed = seed_v * 7 + 1301
	_next = 1
	_regrow.clear()
	var out: Array = []
	for i in world.shroom_n:
		out.append(_make(rng.randf_range(0.05, 0.6), out))
	for i in world.shroom_low:
		out.append(_make(rng.randf_range(0.05, 0.6), out, true))
	return out

## low: down in the cellar.
func _make(g: float, others: Array, low := false) -> Dictionary:
	# no rain under a roof: the raincaller only comes up outdoors
	var n := SHARE.size() if world.has_sky() and not low else SHARE.size() - 1
	var tot := 0.0
	for i in n:
		tot += float(SHARE[i])
	var x := rng.randf() * tot
	var k := 0
	var acc := 0.0
	for i in n:
		acc += float(SHARE[i])
		if x <= acc:
			k = i
			break
	var d := {"id": _next, "k": KINDS[k], "pos": _spot(others, low), "g": snappedf(g, 0.001)}
	_next += 1
	return d

## A damp spot under the trees or by a log, away from the van and from other mushrooms.
func _spot(others: Array, low := false) -> Vector3:
	var p := Vector3.ZERO
	for attempt in 40:
		p = world.low_spot(rng) if low else world.snail_spot(rng)
		if world.water_depth(p.x, p.z) > 0.0 or world.is_solid(p.x, p.z):
			continue
		if Vector2(p.x - world.spawn.x, p.z - world.spawn.z).length() < 8.0:
			continue
		var crowded := false
		for o in others:
			if (o.pos as Vector3).distance_to(p) < 5.0:
				crowded = true
		for it in items.values():
			if (it.pos as Vector3).distance_to(p) < 5.0:
				crowded = true
		if crowded:
			continue
		var m := world.surface_mix(p.x, p.z)
		if float(m[2]) < 0.25 and rng.randf() < 0.6:
			continue      # they like leaf litter best
		return p
	return p

## Host: an eaten one comes back somewhere else a while later.
func schedule_regrow(t: float, low := false) -> void:
	_regrow.append([t + rng.randf_range(45.0, 90.0), low])

## Host: the mushrooms that come up this frame (an empty array most frames).
func host_regrow(t: float) -> Array:
	var out: Array = []
	for i in range(_regrow.size() - 1, -1, -1):
		if t >= float(_regrow[i][0]):
			out.append(_make(0.06, out, _regrow[i][1]))
			_regrow.remove_at(i)
	return out

func snapshot() -> Array:
	var out: Array = []
	for id in items:
		var it: Dictionary = items[id]
		out.append({"id": id, "k": it.k, "pos": it.pos, "g": snappedf(float(it.g), 0.001)})
	return out

func load_list(arr: Array) -> void:
	clear()
	for d in arr:
		if typeof(d) == TYPE_DICTIONARY:
			add(d)

# --- every machine ----------------------------------------------------------------------------

func add(d: Dictionary) -> void:
	var id := int(d.id)
	if items.has(id):
		return
	_next = maxi(_next, id + 1)
	var k := String(d.k)
	var p: Vector3 = d.pos
	var n := Node3D.new()
	var m := MeshLib.mi(_mesh(k), _mat(k))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 40.0
	n.add_child(m)
	if k == "rain":
		# rainwater stands in the funnels
		for w in [[Vector3(0, 0.0905, 0), 0.026], [Vector3(0.05, 0.0905 * 0.62, 0.02), 0.026 * 0.62]]:
			var disc := CylinderMesh.new()
			disc.top_radius = float(w[1])
			disc.bottom_radius = float(w[1])
			disc.height = 0.002
			disc.radial_segments = 14
			var wm := MeshLib.mi(disc, MeshLib.std(Color(0.05, 0.07, 0.09), 0.02, 0.4), w[0])
			wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.add_child(wm)
	n.rotation.y = fmod(float(id) * 2.399, TAU)
	add_child(n)
	n.position = Vector3(p.x, world.ground_y(p.x, p.z) - 0.004, p.z)
	var it := {"id": "sh:%d" % id, "pos": n.position + Vector3(0, 0.06, 0), "r": 0.6, "prompt": "", "arg": "sh_" + k, "off": true}
	world.interactables.append(it)
	items[id] = {"k": k, "pos": p, "g": float(d.g), "node": n, "it": it}
	_show(items[id])

func _show(it: Dictionary) -> void:
	var g := float(it.g)
	(it.node as Node3D).scale = Vector3.ONE * (0.28 + 0.72 * g) * SHOW
	var ripe := g >= RIPE
	var info: Dictionary = it.it
	info.prompt = "eat_shroom" if ripe else "shroom_small"
	info.off = not ripe

## They grow while it rains (slowly when it doesn't).
func grow(dt: float, rain: float) -> void:
	var rate := 0.0015 + 0.0075 * clampf(rain, 0.0, 1.0)
	for it in items.values():
		var g := float(it.g)
		if g >= 1.0:
			continue
		it.g = minf(1.0, g + rate * dt)
		_show(it)

## Is this one down in the cellar?
func is_low(sid: String) -> bool:
	var id := int(sid.trim_prefix("sh:"))
	return items.has(id) and world.has_sky() and world.is_under(items[id].pos)

func can_eat(sid: String) -> bool:
	var id := int(sid.trim_prefix("sh:"))
	return items.has(id) and float(items[id].g) >= RIPE - 0.03

## Somebody ate it: gone from every machine. Returns what it was.
func eat(sid: String) -> Dictionary:
	var id := int(sid.trim_prefix("sh:"))
	if not items.has(id):
		return {}
	var it: Dictionary = items[id]
	var out := {"k": it.k, "g": it.g, "pos": (it.node as Node3D).position}
	_drop(id)
	items.erase(id)
	return out

func _drop(id: int) -> void:
	if not items.has(id):
		return
	var it: Dictionary = items[id]
	world.interactables.erase(it.it)
	(it.node as Node).queue_free()

## How long one does its thing: a bigger one lasts longer.
static func effect_secs(k: String, g: float) -> float:
	return float(SECS[k]) * lerpf(0.6, 1.0, clampf((g - RIPE) / (1.0 - RIPE), 0.0, 1.0))

# --- looks ------------------------------------------------------------------------------------

static func _mat(k: String) -> ShaderMaterial:
	if _mats.has(k):
		return _mats[k]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/shroom.gdshader")
	m.set_shader_parameter("glow", 0.9 if k == "eye" else 0.0)
	m.set_shader_parameter("slick", {"lure": 0.55, "rain": 0.2}.get(k, 0.0))
	_mats[k] = m
	return m

static func _mesh(k: String) -> ArrayMesh:
	if _meshes.has(k):
		return _meshes[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match k:
		"eye":
			_eye_stalks(st)
		"lure":
			_lure(st, Transform3D())
			_lure(st, Transform3D(Basis(Vector3(0, 0, 1), 0.18).scaled(Vector3.ONE * 0.58), Vector3(0.055, -0.004, 0.03)))
		"feather":
			var r := RandomNumberGenerator.new()
			r.seed = 77
			var spots := [[Vector3.ZERO, 1.0], [Vector3(0.034, 0, 0.012), 0.78], [Vector3(-0.026, 0, 0.026), 0.7],
				[Vector3(0.006, 0, -0.034), 0.62], [Vector3(-0.03, 0, -0.016), 0.5], [Vector3(0.03, 0, -0.03), 0.42]]
			for s in spots:
				var b := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3(1, 0, 0), r.randf_range(-0.12, 0.12))
				_puffball(st, Transform3D(b.scaled(Vector3.ONE * float(s[1])), s[0]), r.randf() * 10.0)
		"rain":
			_funnel(st, Transform3D())
			_funnel(st, Transform3D(Basis(Vector3(1, 0, 0), -0.12).scaled(Vector3.ONE * 0.62), Vector3(0.05, -0.002, 0.02)))
	st.index()
	var m := MeshLib.agree_winding(st.commit())
	_meshes[k] = m
	return m

## Turns a profile round the y axis. Each profile point is [radius, height, colour, wobble]; the
## profile runs from the foot of the stem up its side, under the cap, round the rim and over the
## top to the middle, so (dy, -dr) points out of the surface everywhere.
static func _lathe(st: SurfaceTool, prof: Array, seg: int, xf: Transform3D, lobes := 3.0, seed_v := 0.0) -> void:
	var n := prof.size()
	var rings: Array = []
	for i in n:
		var p: Array = prof[i]
		var a: Array = prof[maxi(i - 1, 0)]
		var b: Array = prof[mini(i + 1, n - 1)]
		var n2 := Vector2(float(b[1]) - float(a[1]), -(float(b[0]) - float(a[0]))).normalized()
		var ring: Array = []
		for s in seg + 1:
			var th := TAU * float(s) / float(seg)
			var wob := float(p[3]) if p.size() > 3 else 0.0
			var r := float(p[0]) * (1.0 + wob * (sin(th * lobes + seed_v) * 0.7 + sin(th * (lobes * 2.0 + 1.0) + seed_v * 1.7) * 0.3))
			var pos := Vector3(cos(th) * r, float(p[1]), sin(th) * r)
			var nrm := Vector3(cos(th) * n2.x, n2.y, sin(th) * n2.x)
			ring.append([xf * pos, (xf.basis * nrm).normalized(), p[2]])
		rings.append(ring)
	for i in n - 1:
		for s in seg:
			for q in [rings[i][s], rings[i + 1][s], rings[i + 1][s + 1], rings[i][s], rings[i + 1][s + 1], rings[i][s + 1]]:
				st.set_color(q[2])
				st.set_normal(q[1])
				st.add_vertex(q[0])

## Csigaszem: two slim stalks with dark round knobs, like a snail's eyes, and a younger third.
## The knobs glow a little in the dark.
static func _eye_stalks(st: SurfaceTool) -> void:
	var stalks := [[Vector3(0.0, 0, 0.0), -0.3, 0.15, 1.0], [Vector3(0.012, 0, 0.004), 0.32, 0.15, 0.94], [Vector3(-0.02, 0, 0.022), 0.1, 0.07, 0.55]]
	for s in stalks:
		var base: Vector3 = s[0]
		var lean: float = s[1]
		var h: float = s[2]
		var k: float = s[3]
		var pts: Array = []
		for i in 9:
			var u := float(i) / 8.0
			# leans out, then curves back up a little at the top
			var off := sin(lean) * h * (u * u * 0.9 + u * 0.25) * k
			pts.append(base + Vector3(off, h * u * k - 0.01, -absf(off) * 0.25))
		MeshLib.tube_into(st, pts, 0.0085 * k, 0.0058 * k, Color(0.79, 0.76, 0.69, 0.0), 8, false, false)
		var tip: Vector3 = pts[8]
		var dir: Vector3 = ((pts[8] as Vector3) - (pts[7] as Vector3)).normalized()
		MeshLib.ellipsoid_into(st, tip + dir * 0.014 * k, Vector3(0.017, 0.021, 0.017) * k, Color(0.17, 0.21, 0.29, 0.6), 12)
		# a darker collar where the knob meets the stalk
		MeshLib.ellipsoid_into(st, tip + dir * 0.001, Vector3(0.0085, 0.004, 0.0085) * k, Color(0.4, 0.38, 0.36, 0.0), 8)

## Csalogató: a broad honey-coloured cap, slick even when dry, with a pale ring round the stem.
static func _lure(st: SurfaceTool, xf: Transform3D) -> void:
	var base := Color(0.55, 0.45, 0.34, 0)
	var stem := Color(0.87, 0.81, 0.67, 0)
	var ring := Color(0.93, 0.9, 0.82, 0)
	var gill := Color(0.8, 0.66, 0.44, 0)
	var rim := Color(0.92, 0.66, 0.28, 0)
	var cap := Color(0.78, 0.43, 0.12, 0)
	var mid := Color(0.42, 0.2, 0.07, 0)
	var prof := [
		[0.017, -0.012, base], [0.016, 0.004, base.lerp(stem, 0.5)], [0.0135, 0.025, stem], [0.0125, 0.042, stem],
		[0.0195, 0.044, ring, 0.05], [0.0175, 0.047, ring, 0.05], [0.012, 0.049, stem],
		[0.0112, 0.062, stem], [0.03, 0.065, gill, 0.04], [0.05, 0.069, gill.darkened(0.15), 0.07],
		[0.058, 0.072, rim, 0.08], [0.0605, 0.078, rim, 0.08], [0.056, 0.087, cap.lerp(rim, 0.4), 0.07],
		[0.044, 0.096, cap, 0.05], [0.026, 0.102, cap.lerp(mid, 0.45), 0.03], [0.011, 0.1045, mid], [0.0, 0.105, mid],
	]
	_lathe(st, prof, 22, xf, 3.0, 0.7)

## Pihelépés: a little white puffball on a short stem, lumpy and soft-looking.
static func _puffball(st: SurfaceTool, xf: Transform3D, seed_v: float) -> void:
	var white := Color(0.94, 0.92, 0.87, 0)
	var top := Color(0.86, 0.81, 0.71, 0)
	var foot := Color(0.62, 0.56, 0.46, 0)
	var prof: Array = [[0.0065, -0.012, foot], [0.0072, 0.004, white.lerp(foot, 0.4)], [0.0095, 0.009, white]]
	var c := 0.027
	var rad := 0.02
	for i in 10:
		var a := lerpf(-1.25, PI / 2, float(i) / 9.0)
		var col := white.lerp(top, smoothstep(0.4, 1.4, a))
		prof.append([rad * cos(a) if i < 9 else 0.0, c + rad * sin(a) * 0.92, col, 0.07])
	_lathe(st, prof, 14, xf, 5.0, seed_v)

## Esőhívás: a slate-violet trumpet with ribbed sides that holds a little rainwater.
static func _funnel(st: SurfaceTool, xf: Transform3D) -> void:
	var foot := Color(0.4, 0.34, 0.3, 0)
	var side := Color(0.4, 0.35, 0.48, 0)
	var rib := Color(0.55, 0.5, 0.6, 0)
	var lip := Color(0.62, 0.58, 0.66, 0)
	var inner := Color(0.2, 0.17, 0.25, 0)
	var prof := [
		[0.0095, -0.012, foot], [0.009, 0.018, side.lerp(foot, 0.4)], [0.0105, 0.048, side, 0.02],
		[0.016, 0.074, rib, 0.06], [0.028, 0.094, rib, 0.06], [0.045, 0.107, side, 0.05],
		[0.0525, 0.1135, lip, 0.05], [0.0495, 0.118, lip, 0.05], [0.042, 0.1115, inner, 0.04],
		[0.028, 0.1, inner, 0.02], [0.015, 0.091, inner.darkened(0.3)], [0.0, 0.088, inner.darkened(0.4)],
	]
	_lathe(st, prof, 20, xf, 6.0, 0.3)
