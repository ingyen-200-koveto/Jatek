class_name VegLib
extends RefCounted
## Procedural plants: grass tufts, weeds, dandelions, burdock, ferns, nettles, wild garlic,
## bushes and trees. Vertex colour carries the colour, alpha how much a vertex sways.

static var _cache := {}

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

# every mesh here has its normals set by hand; the triangles are turned to agree with them
static func _done(st: SurfaceTool) -> ArrayMesh:
	return MeshLib.agree_winding(st.commit())

static func _v(st: SurfaceTool, p: Vector3, n: Vector3, c: Color) -> void:
	st.set_normal(n)
	st.set_color(c)
	st.add_vertex(p)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	_v(st, a, n, ca)
	_v(st, b, n, cb)
	_v(st, c, n, cc)
	_v(st, a, n, ca)
	_v(st, c, n, cc)
	_v(st, d, n, cd)

## A tapered blade from base along dir, bending outward. Normals lean up for soft shading.
static func _blade(st: SurfaceTool, base: Vector3, out: Vector3, h: float, w: float, bend: float, c0: Color, c1: Color, segs := 3) -> void:
	var side := out.cross(Vector3.UP).normalized()
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for i in segs + 1:
		var k := float(i) / segs
		var p := base + Vector3.UP * h * k + out * bend * k * k
		var ww := w * (1.0 - k * 0.92)
		var l := p - side * ww
		var r := p + side * ww
		if i > 0:
			var kp := float(i - 1) / segs
			var ca := c0.lerp(c1, kp)
			ca.a = kp
			var cb := c0.lerp(c1, k)
			cb.a = k
			var n := (out * 0.35 + Vector3.UP).normalized()
			_quad(st, prev_l, prev_r, r, l, n, ca, ca, cb, cb)
		prev_l = l
		prev_r = r

static func grass_tuft() -> ArrayMesh:
	if _cache.has("tuft"):
		return _cache.tuft
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# a lush clump: many thin blades, longer in the middle, a few dry ones
	for i in 16:
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var base := out * rng.randf_range(0.0, 0.11)
		var h := rng.randf_range(0.14, 0.3) * (1.15 - base.length() * 2.5)
		var tip := Color(0.46, 0.7, 0.16).lerp(Color(0.62, 0.74, 0.22), rng.randf() * 0.5)
		if rng.randf() < 0.08:
			tip = Color(0.7, 0.62, 0.32)
		_blade(st, base, out, h, rng.randf_range(0.007, 0.012), rng.randf_range(0.03, 0.09),
			Color(0.1, 0.2, 0.04), tip)
	var m := _done(st)
	_cache.tuft = m
	return m

## Short, dense grass that fills the ground between the tufts close to the player.
static func grass_carpet() -> ArrayMesh:
	if _cache.has("carpet"):
		return _cache.carpet
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	for i in 14:
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var base := Vector3(rng.randf_range(-0.16, 0.16), 0, rng.randf_range(-0.16, 0.16))
		_blade(st, base, out, rng.randf_range(0.05, 0.12), rng.randf_range(0.006, 0.01), rng.randf_range(0.01, 0.04),
			Color(0.12, 0.22, 0.04), Color(0.36, 0.56, 0.12).lerp(Color(0.5, 0.62, 0.2), rng.randf()), 2)
	var m := _done(st)
	_cache.carpet = m
	return m

static func tall_weed() -> ArrayMesh:
	if _cache.has("weed"):
		return _cache.weed
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 5:
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		_blade(st, out * 0.03, out, rng.randf_range(0.3, 0.55), 0.012, rng.randf_range(0.08, 0.18),
			Color(0.1, 0.17, 0.04), Color(0.55, 0.6, 0.2), 4)
	# seed stalks with soft heads
	for i in 2:
		var a2 := rng.randf() * TAU
		var top := Vector3(cos(a2) * 0.06, rng.randf_range(0.5, 0.7), sin(a2) * 0.06)
		_tube(st, [Vector3.ZERO, top * 0.5 + Vector3(0, 0, 0), top], 0.004, 0.003, Color(0.35, 0.38, 0.15), 4, true)
		_ellipsoid(st, top + Vector3(0, 0.05, 0), Vector3(0.012, 0.055, 0.012), Color(0.62, 0.58, 0.32, 1.0), 6)
	var m := _done(st)
	_cache.weed = m
	return m

static func dandelion(clock := false) -> ArrayMesh:
	var key := "dand%s" % clock
	if _cache.has(key):
		return _cache[key]
	var st := _st()
	var h := 0.17 if clock else 0.12
	_tube(st, [Vector3.ZERO, Vector3(0.01, h * 0.5, 0), Vector3(0.0, h, 0.0)], 0.003, 0.0025, Color(0.25, 0.4, 0.1), 4, true)
	if clock:
		_ellipsoid(st, Vector3(0, h + 0.022, 0), Vector3(0.024, 0.024, 0.024), Color(1.3, 1.3, 1.25, 1.0), 8)
	else:
		_ellipsoid(st, Vector3(0, h + 0.008, 0), Vector3(0.022, 0.011, 0.022), Color(1.4, 0.95, 0.08, 1.0), 10)
		_ellipsoid(st, Vector3(0, h - 0.004, 0), Vector3(0.012, 0.01, 0.012), Color(0.3, 0.45, 0.1, 1.0), 6)
	# rosette of toothed leaves
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		_leaf(st, Vector3(0, 0.005, 0), Vector3(cos(a), 0.15, sin(a)).normalized(), 0.11, 0.022, 0.02,
			Color(0.1, 0.24, 0.05), Color(0.2, 0.4, 0.08), 5, 0.0, 0.4)
	var m := _done(st)
	_cache[key] = m
	return m

## A leaf: grid along dir, width profile, droop and cupping. Edge teeth if teeth > 0.
static func _leaf(st: SurfaceTool, base: Vector3, dir: Vector3, length: float, width: float, droop: float,
		c0: Color, c1: Color, steps := 6, heart := 0.0, teeth := 0.0, sway := true) -> void:
	dir = dir.normalized()
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := side.cross(dir).normalized()
	var across := 2
	var grid: Array = []
	for i in steps + 1:
		var k := float(i) / steps
		var w := width * pow(sin(PI * clampf(k * 0.96 + 0.04, 0, 1)), 0.75) * (1.0 + heart * (1.0 - k) * 2.0)
		if teeth > 0.0 and i % 2 == 1:
			w *= 1.0 + teeth * 0.35
		var centre := base + dir * length * k - up * droop * k * k + up * 0.25 * length * sin(PI * k * 0.6) * 0.3
		var row: Array = []
		for j in range(-across, across + 1):
			var s := float(j) / across
			var p := centre + side * w * s + up * (-absf(s) * s * 0.0 + (1.0 - s * s) * width * 0.22)
			var col := c0.lerp(c1, 0.35 + 0.65 * absf(s) * 0.6 + k * 0.3)
			if j == 0:
				col = col.darkened(0.15)
			col.a = clampf(k * (1.0 if sway else 0.0) + absf(s) * 0.1, 0.0, 1.0)
			row.append([p, col])
		grid.append(row)
	for i in steps:
		for j in across * 2:
			var a: Array = grid[i][j]
			var b: Array = grid[i][j + 1]
			var c: Array = grid[i + 1][j + 1]
			var d: Array = grid[i + 1][j]
			var n := ((b[0] as Vector3) - (a[0] as Vector3)).cross((d[0] as Vector3) - (a[0] as Vector3)).normalized()
			if n.dot(Vector3.UP) < 0:
				n = -n
			n = (n + Vector3.UP * 0.6).normalized()
			_quad(st, a[0], b[0], c[0], d[0], n, a[1], b[1], c[1], d[1])

static func _tube(st: SurfaceTool, pts: Array, r0: float, r1: float, col: Color, seg := 6, sway := false) -> void:
	var n := pts.size()
	var rings: Array = []
	for i in n:
		var p: Vector3 = pts[i]
		var tng: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var ref := Vector3.UP if absf(tng.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var side := tng.cross(ref).normalized()
		var up := side.cross(tng).normalized()
		var k := float(i) / float(n - 1)
		var r := lerpf(r0, r1, k)
		var ring: Array = []
		for s in seg + 1:
			var a := TAU * float(s) / seg
			var nrm := side * cos(a) + up * sin(a)
			ring.append([p + nrm * r, nrm])
		rings.append([ring, k])
	for i in n - 1:
		var ra: Array = rings[i][0]
		var rb: Array = rings[i + 1][0]
		var ca := col
		var cb := col
		ca.a = rings[i][1] if sway else 0.0
		cb.a = rings[i + 1][1] if sway else 0.0
		for s in seg:
			_v(st, ra[s][0], ra[s][1], ca)
			_v(st, rb[s][0], rb[s][1], cb)
			_v(st, rb[s + 1][0], rb[s + 1][1], cb)
			_v(st, ra[s][0], ra[s][1], ca)
			_v(st, rb[s + 1][0], rb[s + 1][1], cb)
			_v(st, ra[s + 1][0], ra[s + 1][1], ca)

static func _ellipsoid(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, seg := 8) -> void:
	var rings := seg / 2 + 1
	var grid: Array = []
	for j in rings:
		var phi := PI * float(j) / float(rings - 1)
		var row: Array = []
		for i in seg + 1:
			var th := TAU * float(i) / seg
			var d := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			row.append([c + d * r, (d / r).normalized()])
		grid.append(row)
	for j in rings - 1:
		for i in seg:
			for q in [grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i], grid[j + 1][i + 1], grid[j][i + 1]]:
				_v(st, q[0], q[1], col)

static func burdock() -> ArrayMesh:
	if _cache.has("burdock"):
		return _cache.burdock
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var n := 8
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var stem_end := out * rng.randf_range(0.12, 0.2) + Vector3(0, rng.randf_range(0.18, 0.34), 0)
		_tube(st, [Vector3.ZERO, stem_end * 0.5 + Vector3(0, 0.04, 0), stem_end], 0.012, 0.008, Color(0.32, 0.3, 0.14), 5, true)
		var l := rng.randf_range(0.38, 0.55)
		_leaf(st, stem_end, (out + Vector3(0, rng.randf_range(0.15, 0.5), 0)).normalized(), l, l * 0.42, l * 0.55,
			Color(0.08, 0.2, 0.04), Color(0.2, 0.38, 0.08), 7, 0.25)
	var m := _done(st)
	_cache.burdock = m
	return m

static func fern() -> ArrayMesh:
	if _cache.has("fern"):
		return _cache.fern
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for f in 9:
		var a := TAU * f / 9.0 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var length := rng.randf_range(0.5, 0.8)
		var lift := rng.randf_range(0.5, 0.9)
		var pts: Array = []
		for i in 9:
			var k := float(i) / 8.0
			pts.append(out * length * k + Vector3(0, lift * length * sin(PI * k * 0.75) - 0.25 * length * k * k, 0))
		_tube(st, pts, 0.006, 0.002, Color(0.15, 0.3, 0.07), 4, true)
		var side := out.cross(Vector3.UP).normalized()
		for i in range(1, 15):
			var k2 := float(i) / 15.0
			var idx := k2 * 8.0
			var i0 := int(floor(idx))
			var p: Vector3 = (pts[i0] as Vector3).lerp(pts[mini(i0 + 1, 8)], idx - i0)
			var pl := 0.13 * (1.0 - k2 * 0.85) * length
			for sgn in [-1.0, 1.0]:
				var d: Vector3 = (side * sgn + out * 0.35 + Vector3(0, -0.15, 0)).normalized()
				_leaf(st, p, d, pl, pl * 0.18, pl * 0.15, Color(0.1, 0.27, 0.05), Color(0.27, 0.5, 0.12), 3, 0.0, 0.0)
	var m := _done(st)
	_cache.fern = m
	return m

static func nettle() -> ArrayMesh:
	if _cache.has("nettle"):
		return _cache.nettle
	var st := _st()
	var h := 0.8
	_tube(st, [Vector3.ZERO, Vector3(0.02, h * 0.5, 0), Vector3(0.0, h, 0.01)], 0.007, 0.004, Color(0.2, 0.25, 0.1), 5, true)
	for i in 6:
		var y := h * (0.25 + 0.13 * i)
		var a := (PI / 2.0) * i
		var size := 0.14 - 0.015 * i
		for sgn in [-1.0, 1.0]:
			var d := Vector3(cos(a) * sgn, 0.2, sin(a) * sgn).normalized()
			_leaf(st, Vector3(0, y, 0), d, size, size * 0.38, size * 0.6, Color(0.06, 0.15, 0.03), Color(0.15, 0.3, 0.07), 6, 0.2, 0.6)
	# drooping flower tassels near the top
	for sgn in [-1.0, 1.0]:
		_tube(st, [Vector3(0, h * 0.85, 0), Vector3(sgn * 0.05, h * 0.8, 0.02), Vector3(sgn * 0.08, h * 0.68, 0.03)], 0.004, 0.003, Color(0.35, 0.4, 0.2), 4, true)
	var m := _done(st)
	_cache.nettle = m
	return m

static func wild_garlic() -> ArrayMesh:
	if _cache.has("garlic"):
		return _cache.garlic
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 44
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), rng.randf_range(0.9, 1.6), sin(a)).normalized()
		_leaf(st, Vector3.ZERO, d, rng.randf_range(0.2, 0.28), 0.045, 0.12, Color(0.08, 0.24, 0.04), Color(0.2, 0.45, 0.08), 6)
	for k in 2:
		var top := Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(0.24, 0.3), rng.randf_range(-0.05, 0.05))
		_tube(st, [Vector3.ZERO, top * 0.6, top], 0.003, 0.0025, Color(0.25, 0.4, 0.12), 4, true)
		for f in 9:
			var fa := TAU * f / 9.0
			var fp := top + Vector3(cos(fa) * 0.025, 0.012 + rng.randf() * 0.01, sin(fa) * 0.025)
			_ellipsoid(st, fp, Vector3(0.008, 0.005, 0.008), Color(1.3, 1.3, 1.25, 1.0), 6)
	var m := _done(st)
	_cache.garlic = m
	return m

## Leaf cards packed into blobs; normals point out of each blob so the crown shades softly.
static func _canopy(st: SurfaceTool, rng: RandomNumberGenerator, centres: Array, radii: Array, cards: int, card: Vector2,
		c0: Color, c1: Color, blossom := 0.0, bloom_col := Color(1.2, 1.2, 1.15)) -> void:
	for b in centres.size():
		var c: Vector3 = centres[b]
		var r: Vector3 = radii[b]
		var core := c0 * 0.8
		core.a = 0.0
		_ellipsoid(st, c, r * 0.62, core, 14)
		for i in cards:
			var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			if d.length() > 1.0 or d.length() < 0.05:
				continue
			var dn := d.normalized()
			var depth := pow(rng.randf(), 0.35)
			var p := c + dn * r * depth
			var nrm := (dn * Vector3(1.0 / r.x, 1.0 / r.y, 1.0 / r.z)).normalized()
			nrm = (nrm + Vector3.UP * 0.25).normalized()
			depth = 0.55 + 0.45 * depth
			var t1 := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
			var t2 := t1.cross(dn).normalized()
			if t2.length() < 0.1:
				t2 = Vector3.RIGHT
			t1 = dn.cross(t2).normalized()
			var sz := card * rng.randf_range(0.75, 1.25)
			var shade := clampf(0.55 + 0.45 * (nrm.y * 0.5 + 0.5) * depth, 0.0, 1.2)
			var col := c0.lerp(c1, rng.randf() * 0.6 + 0.2) * shade
			var is_bloom := blossom > 0.0 and depth > 0.75 and rng.randf() < blossom
			if is_bloom:
				# a spray of small flowers, not one big white card
				for k in rng.randi_range(4, 7):
					var fp := p + t1 * rng.randf_range(-0.05, 0.05) + t2 * rng.randf_range(-0.05, 0.05) + dn * rng.randf_range(0.0, 0.02)
					var fs := rng.randf_range(0.022, 0.034)
					var fc := bloom_col * Color(0.82, 0.8, 0.78) * rng.randf_range(0.85, 1.0)
					fc.a = 0.6 + 0.4 * depth
					var u1 := t1 * fs
					var u2 := t2 * fs
					_v(st, fp - u1, nrm, fc)
					_v(st, fp - u2, nrm, fc)
					_v(st, fp + u1, nrm, fc)
					_v(st, fp - u1, nrm, fc)
					_v(st, fp + u1, nrm, fc)
					_v(st, fp + u2, nrm, fc)
				continue
			col.a = 0.6 + 0.4 * depth
			var a := p - t1 * sz.x * 0.5 - t2 * sz.y * 0.5
			var bb := p + t1 * sz.x * 0.5 - t2 * sz.y * 0.5
			var cc := p + t1 * sz.x * 0.5 + t2 * sz.y * 0.5
			var dd := p - t1 * sz.x * 0.5 + t2 * sz.y * 0.5
			var mid := p + t2 * sz.y * 0.1
			# diamond-ish leaf: two triangles meeting at the tips
			_v(st, a.lerp(dd, 0.5), nrm, col)
			_v(st, mid - t2 * sz.y * 0.5, nrm, col)
			_v(st, bb.lerp(cc, 0.5), nrm, col)
			_v(st, a.lerp(dd, 0.5), nrm, col)
			_v(st, bb.lerp(cc, 0.5), nrm, col)
			_v(st, mid + t2 * sz.y * 0.5, nrm, col)

static func bush(kind := 0) -> Array:
	var key := "bush%d" % kind
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 60 + kind
	var leaves := _st()
	var wood := _st()
	var centres: Array = []
	var radii: Array = []
	var n := 5 + kind
	for i in n:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.1, 0.7)
		var c := Vector3(cos(a) * d, rng.randf_range(0.5, 1.2) + (0.3 if kind == 2 else 0.0), sin(a) * d)
		centres.append(c)
		radii.append(Vector3.ONE * rng.randf_range(0.45, 0.7) * Vector3(1.0, 0.85, 1.0))
		_tube(wood, [Vector3(cos(a) * 0.05, 0, sin(a) * 0.05), c * 0.55, c], 0.035, 0.012, Color(0.3, 0.25, 0.2), 5)
	var bloom: float = [0.0, 0.18, 0.1][kind % 3]
	var bloom_col := Color(1.25, 1.22, 1.15) if kind != 2 else Color(1.2, 1.15, 0.95)
	_canopy(leaves, rng, centres, radii, 170, Vector2(0.2, 0.14), Color(0.1, 0.25, 0.04), Color(0.25, 0.45, 0.1), bloom, bloom_col)
	var out := [_done(leaves), _done(wood)]
	_cache[key] = out
	return out

## Trees: [leaves, wood, collision radius]. kind 0 oak, 1 hornbeam, 2 beech, 3 young, 4 poplar, 5 willow.
static func tree(kind: int) -> Array:
	var key := "tree%d" % kind
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + kind * 7
	var leaves := _st()
	var wood := _st()
	var bark: Color = [Color(0.3, 0.24, 0.18), Color(0.42, 0.42, 0.4), Color(0.5, 0.48, 0.45), Color(0.38, 0.33, 0.26), Color(0.4, 0.38, 0.32), Color(0.36, 0.33, 0.27)][kind]
	var green0: Color = [Color(0.06, 0.16, 0.03), Color(0.08, 0.2, 0.04), Color(0.1, 0.24, 0.04), Color(0.12, 0.28, 0.05), Color(0.07, 0.17, 0.04), Color(0.2, 0.28, 0.14)][kind]
	var green1: Color = [Color(0.2, 0.36, 0.07), Color(0.24, 0.42, 0.08), Color(0.32, 0.5, 0.1), Color(0.34, 0.55, 0.12), Color(0.2, 0.36, 0.08), Color(0.42, 0.52, 0.3)][kind]
	var h: float = [9.0, 11.0, 14.0, 6.0, 20.0, 2.4][kind]
	var trunk_r: float = [0.45, 0.3, 0.34, 0.14, 0.26, 0.42][kind]
	var lean := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
	# trunk with a root flare
	var pts: Array = []
	for i in 7:
		var k := float(i) / 6.0
		pts.append(lean * k * k + Vector3(0, h * 0.62 * k, 0))
	_tube(wood, pts, trunk_r, trunk_r * 0.55, bark, 10)
	for i in 5:
		var a := TAU * i / 5.0 + rng.randf()
		var d := Vector3(cos(a), 0, sin(a))
		_tube(wood, [d * trunk_r * 0.4 + Vector3(0, 0.5, 0), d * trunk_r * 1.5 + Vector3(0, 0.02, 0), d * trunk_r * 2.4 + Vector3(0, -0.15, 0)], trunk_r * 0.38, trunk_r * 0.08, bark, 6)
	var centres: Array = []
	var radii: Array = []
	var top: Vector3 = pts[6]
	match kind:
		4:  # poplar: a tall narrow column
			for i in 6:
				var y: float = h * (0.3 + 0.13 * i)
				centres.append(Vector3(rng.randf_range(-0.3, 0.3), y, rng.randf_range(-0.3, 0.3)) + lean)
				radii.append(Vector3(1.3, 2.4, 1.3) * (1.0 - 0.1 * i))
		5:  # pollarded willow: rods from a knobbly head
			_ellipsoid(wood, top + Vector3(0, 0.15, 0), Vector3(0.55, 0.4, 0.55), bark, 10)
			for i in 26:
				var a2 := rng.randf() * TAU
				var tip := top + Vector3(cos(a2) * rng.randf_range(0.8, 1.8), rng.randf_range(2.0, 3.6), sin(a2) * rng.randf_range(0.8, 1.8))
				_tube(wood, [top + Vector3(cos(a2) * 0.3, 0.3, sin(a2) * 0.3), (top + tip) * 0.5 + Vector3(0, 0.3, 0), tip], 0.05, 0.015, Color(0.45, 0.38, 0.22), 4)
				centres.append(tip - Vector3(0, 0.6, 0))
				radii.append(Vector3(0.55, 0.9, 0.55))
		_:
			var nb: int = [5, 4, 5, 3][kind]
			for i in nb:
				var a3: float = TAU * i / nb + rng.randf_range(-0.4, 0.4)
				var spread: float = [3.2, 2.4, 2.6, 1.4][kind]
				var y0: float = h * rng.randf_range(0.42, 0.6)
				var end := lean + Vector3(cos(a3) * spread, h * rng.randf_range(0.7, 0.9), sin(a3) * spread)
				var start := lean * 0.5 + Vector3(0, y0, 0)
				_tube(wood, [start, start.lerp(end, 0.5) + Vector3(0, 0.4, 0), end], trunk_r * 0.45, trunk_r * 0.12, bark, 6)
				centres.append(end + Vector3(0, 0.4, 0))
				var rr: float = [2.4, 1.9, 2.2, 1.3][kind]
				radii.append(Vector3(rr, rr * 0.8, rr) * rng.randf_range(0.85, 1.15))
			centres.append(top + Vector3(0, h * 0.32, 0))
			var rtop: float = [2.6, 2.1, 2.6, 1.4][kind]
			radii.append(Vector3(rtop, rtop * 0.85, rtop))
	var cards: int = [260, 240, 260, 190, 220, 60][kind]
	var card: Vector2 = [Vector2(0.85, 0.6), Vector2(0.75, 0.52), Vector2(0.8, 0.55), Vector2(0.55, 0.4), Vector2(0.6, 0.42), Vector2(0.5, 0.09)][kind]
	_canopy(leaves, rng, centres, radii, cards, card, green0, green1)
	var out := [_done(leaves), _done(wood), trunk_r]
	_cache[key] = out
	return out

# --- marsh plants ------------------------------------------------------------------------------

## A clump of common reed in spring: last year's tall straw-coloured canes with grey-buff plumes,
## and fresh green shoots coming up between them.
static func reed_clump(variant := 0) -> ArrayMesh:
	var key := "reed%d" % variant
	if _cache.has(key):
		return _cache[key]
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 + variant
	var straw0 := Color(0.5, 0.42, 0.28)
	var straw1 := Color(0.72, 0.62, 0.43)
	for i in 11:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * 0.32
		var base := Vector3(cos(a) * d, -0.05, sin(a) * d)
		var h := rng.randf_range(1.9, 2.75)
		var lean := Vector3(rng.randf_range(-0.18, 0.18), 0, rng.randf_range(-0.18, 0.18)) + Vector3(cos(a), 0, sin(a)) * 0.12
		var pts: Array = []
		for k in 5:
			var u := float(k) / 4.0
			pts.append(base + Vector3(0, h * u, 0) + lean * u * u)
		_tube(st, pts, 0.009, 0.005, straw0.lerp(straw1, rng.randf()), 3, true)
		var top: Vector3 = pts[4]
		# the plume: a few drooping feathery sprays
		var pa := rng.randf() * TAU
		for f in 2:
			var fd := Vector3(cos(pa + f * 2.4), rng.randf_range(0.2, 0.7), sin(pa + f * 2.4)).normalized()
			_leaf(st, top - Vector3(0, 0.04, 0), fd, rng.randf_range(0.2, 0.3), 0.035, 0.16, Color(0.46, 0.4, 0.36), Color(0.66, 0.6, 0.52), 2, 0.0, 0.0)
		# one dry leaf flagging off the cane
		var la := rng.randf() * TAU
		var ly := h * rng.randf_range(0.35, 0.7)
		_leaf(st, (pts[0] as Vector3).lerp(top, ly / h), Vector3(cos(la), 0.35, sin(la)), rng.randf_range(0.3, 0.42), 0.02, 0.2, straw0, straw1, 3, 0.0, 0.0)
	# new green shoots
	for i in 6:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * 0.3
		var base := Vector3(cos(a) * d, -0.05, sin(a) * d)
		var h := rng.randf_range(0.5, 1.15)
		_tube(st, [base, base + Vector3(0, h * 0.5, 0), base + Vector3(0.03, h, 0.02)], 0.007, 0.004, Color(0.22, 0.36, 0.12), 3, true)
		for l in 2:
			var la2 := a + l * PI + rng.randf_range(-0.5, 0.5)
			_leaf(st, base + Vector3(0, h * (0.35 + 0.3 * l), 0), Vector3(cos(la2), 0.6, sin(la2)), rng.randf_range(0.3, 0.45), 0.022, 0.18,
				Color(0.12, 0.26, 0.06), Color(0.3, 0.48, 0.15), 3, 0.0, 0.0)
	var m := _done(st)
	_cache[key] = m
	return m

## Reedmace: flat blue-green leaves standing straight up, and last year's brown spikes.
static func cattail() -> ArrayMesh:
	if _cache.has("cattail"):
		return _cache.cattail
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 410
	for i in 10:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a) * 0.25, 1.0, sin(a) * 0.25).normalized()
		_leaf(st, Vector3(cos(a) * 0.04, -0.05, sin(a) * 0.04), d, rng.randf_range(1.1, 1.65), 0.028, rng.randf_range(0.1, 0.35),
			Color(0.14, 0.25, 0.12), Color(0.3, 0.42, 0.22), 5, 0.0, 0.0)
	for i in 3:
		var a := rng.randf() * TAU
		var base := Vector3(cos(a) * 0.08, -0.05, sin(a) * 0.08)
		var h := rng.randf_range(1.3, 1.7)
		var top := base + Vector3(rng.randf_range(-0.05, 0.05), h, rng.randf_range(-0.05, 0.05))
		_tube(st, [base, base.lerp(top, 0.5), top], 0.006, 0.004, Color(0.4, 0.42, 0.25), 4, true)
		var spike := Color(0.32, 0.2, 0.11, 1.0)
		_tube(st, [top, top + Vector3(0, 0.17, 0)], 0.017, 0.015, spike, 6, true)
		_tube(st, [top + Vector3(0, 0.17, 0), top + Vector3(0, 0.27, 0)], 0.003, 0.0015, Color(0.38, 0.33, 0.22, 1.0), 3, true)
	var m := _done(st)
	_cache.cattail = m
	return m

## A sedge tussock: a knee-high mound of old pale leaves hanging down like a skirt, with fresh
## green blades sticking up out of the top.
static func tussock() -> ArrayMesh:
	if _cache.has("tussock"):
		return _cache.tussock
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 520
	_ellipsoid(st, Vector3(0, 0.16, 0), Vector3(0.24, 0.3, 0.24), Color(0.26, 0.21, 0.14), 9)
	var top := Vector3(0, 0.42, 0)
	for i in 46:
		var a := TAU * float(i) / 46.0 + rng.randf_range(-0.08, 0.08)
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP).normalized()
		var r0 := rng.randf_range(0.02, 0.12)
		var reach := rng.randf_range(0.3, 0.46)
		var col := Color(0.62, 0.54, 0.36).lerp(Color(0.48, 0.4, 0.26), rng.randf())
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		for k in 5:
			var u := float(k) / 4.0
			var p := top + out * (r0 + reach * u) + Vector3(0, 0.12 * u - 0.6 * u * u, 0)
			var w := 0.022 * (1.0 - u * 0.8)
			var l := p - side * w
			var r := p + side * w
			if k > 0:
				var c0 := col
				c0.a = 0.0
				_quad(st, prev_l, prev_r, r, l, (out * 0.6 + Vector3.UP).normalized(), c0, c0, c0, c0)
			prev_l = l
			prev_r = r
	for i in 26:
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		_blade(st, top + out * rng.randf_range(0.0, 0.1) - Vector3(0, 0.03, 0), out, rng.randf_range(0.3, 0.55), 0.012, rng.randf_range(0.08, 0.22),
			Color(0.16, 0.3, 0.08), Color(0.38, 0.52, 0.18), 3)
	var m := _done(st)
	_cache.tussock = m
	return m

## Water-lily pads floating in a loose group, with one white flower.
static func lily_pads(flower := true) -> ArrayMesh:
	var key := "lily%d" % int(flower)
	if _cache.has(key):
		return _cache[key]
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 610 + int(flower)
	for i in 7:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.0, 0.45)
		var c := Vector3(cos(a) * d, 0.004 + i * 0.0006, sin(a) * d)
		var r := rng.randf_range(0.09, 0.17)
		var notch := rng.randf() * TAU
		var col := Color(0.1, 0.22, 0.06).lerp(Color(0.22, 0.32, 0.1), rng.randf())
		var seg := 14
		for s in seg:
			var t0 := notch + 0.32 + (TAU - 0.64) * float(s) / seg
			var t1 := notch + 0.32 + (TAU - 0.64) * float(s + 1) / seg
			var p0 := c + Vector3(cos(t0) * r, 0.006, sin(t0) * r)
			var p1 := c + Vector3(cos(t1) * r, 0.006, sin(t1) * r)
			_v(st, c + Vector3(0, 0.012, 0), Vector3.UP, col.lightened(0.1))
			_v(st, p0, Vector3.UP, col)
			_v(st, p1, Vector3.UP, col)
	if flower:
		var fc := Vector3(0.12, 0.02, -0.08)
		for ring in 2:
			for f in 8:
				var a := TAU * f / 8.0 + ring * 0.4
				var d := Vector3(cos(a), 0.5 + ring * 0.7, sin(a)).normalized()
				_leaf(st, fc, d, 0.07 - ring * 0.015, 0.022, -0.01, Color(1.15, 1.15, 1.1), Color(1.25, 1.22, 1.15), 2, 0.0, 0.0, false)
		_ellipsoid(st, fc + Vector3(0, 0.015, 0), Vector3(0.016, 0.01, 0.016), Color(1.2, 0.9, 0.2), 6)
	var m := _done(st)
	_cache[key] = m
	return m

## Hops hanging off a branch: a few strands with leaves.
static func vines() -> ArrayMesh:
	if _cache.has("vines"):
		return _cache.vines
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for s in 6:
		var x := rng.randf_range(-1.2, 1.2)
		var z := rng.randf_range(-0.5, 0.5)
		var length := rng.randf_range(2.0, 4.5)
		var pts: Array = []
		for i in 8:
			var k := float(i) / 7.0
			pts.append(Vector3(x + sin(k * 5.0 + s) * 0.08, -length * k, z))
		var col := Color(0.18, 0.28, 0.08)
		_tube(st, pts, 0.012, 0.006, col, 4, true)
		for i in range(1, 8):
			var p: Vector3 = pts[i]
			var a := rng.randf() * TAU
			_leaf(st, p, Vector3(cos(a), -0.4, sin(a)), 0.12, 0.06, 0.05, Color(0.1, 0.25, 0.05), Color(0.25, 0.45, 0.1), 3, 0.3)
	var m := _done(st)
	_cache.vines = m
	return m
