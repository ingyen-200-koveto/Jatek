class_name VegLib
extends RefCounted
## Plants that stand one by one: weeds, burdock, ferns, nettles, wild garlic and the marsh plants are
## built here (vertex colour = colour, alpha = sway); trees and bushes come from the Blender GLB. What
## covers the ground (grass, meadow flowers, fallen leaves) is in cover.gd.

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

## A broad leaf with a heart-shaped base, for bigleaf.gdshader: UV along (0 stalk, 1 tip) and across
## (-1..1), UV2.x = a number per leaf. It hangs from `at`, first along `dir`, then more and more down.
## wide: half its width (share of the length), lobe: how far it reaches back beside the stalk.
static func _big_leaf(st: SurfaceTool, r: RandomNumberGenerator, at: Vector3, dir: Vector3, length: float, col: Color, id: float,
		along := 10, side := 5, wide := 0.46, lobe := 0.2, droops := Vector2(0.7, 1.35), sway := Vector2(0.35, 1.0)) -> void:
	var flat := dir.cross(Vector3.UP).normalized()
	var droop := r.randf_range(droops.x, droops.y)
	var cup := r.randf_range(0.12, 0.34)
	var wave := r.randf_range(0.02, 0.045)
	var ph := r.randf() * TAU
	var twist := r.randf_range(-0.25, 0.25)
	var pts: Array = []
	var p := at
	var d := dir.normalized()
	for i in along + 1:
		var u := float(i) / along
		if i > 0:
			d = d.rotated(flat, -droop / along)
			p += d * length / along
		var up := flat.cross(d).normalized()
		if up.y < 0.0:
			up = -up
		# ovate: widest near the base
		var w := length * wide * pow(1.0 - pow(u, 1.7), 0.72) * (0.8 + 0.2 * minf(1.0, u * 5.0))
		var row: Array = []
		for j in range(-side, side + 1):
			var v := float(j) / side
			var a := absf(v)
			# the lobes on either side of the stalk reach back
			var q := p - d * length * lobe * a * a * pow(1.0 - u, 3.0) + flat * w * v
			q += up * (cup * w * a * a + wave * length * a * a * sin(u * 11.0 + ph + signf(v) * 1.1) + twist * w * v * u)
			row.append(q)
		pts.append(row)
	var normals: Array = []
	for i in along + 1:
		var row: Array = []
		for j in side * 2 + 1:
			var a: Vector3 = pts[maxi(i - 1, 0)][j]
			var b: Vector3 = pts[mini(i + 1, along)][j]
			var l: Vector3 = pts[i][maxi(j - 1, 0)]
			var rr: Vector3 = pts[i][mini(j + 1, side * 2)]
			var n := (rr - l).cross(b - a)
			n = n.normalized() if n.length() > 1e-9 else Vector3.UP
			row.append(n if n.y >= 0.0 else -n)
		normals.append(row)
	for i in along:
		for j in side * 2:
			for c in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				var ii: int = i + c[0]
				var jj: int = j + c[1]
				var u := float(ii) / along
				var v := float(jj - side) / side
				st.set_normal(normals[ii][jj])
				st.set_uv(Vector2(u, v))
				st.set_uv2(Vector2(id, 0))
				st.set_tangent(Plane(((pts[mini(ii + 1, along)][jj] as Vector3) - (pts[maxi(ii - 1, 0)][jj] as Vector3)).normalized(), 1.0))
				st.set_color(Color(col.r, col.g, col.b, lerpf(sway.x, sway.y, u)))
				st.add_vertex(pts[ii][jj])

## A stalk with a groove, for the same shader (UV.y -9 = no veins). sway: how much the wind moves its
## two ends; whatever grows on it has to move with it.
static func _stalk(st: SurfaceTool, pts: Array, r0: float, r1: float, c0: Color, c1: Color, id: float, seg := 7, sway := Vector2(0.0, 0.35)) -> void:
	var rings: Array = []
	for i in pts.size():
		var k := float(i) / (pts.size() - 1)
		var d := ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var u := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var w := u.cross(d)
		if w.y < 0.0:
			w = -w
		var ring: Array = []
		for s in seg:
			var a := TAU * s / seg
			var o := u * cos(a) + w * sin(a)
			# grooved on top
			var rad := lerpf(r0, r1, k) * (1.0 - 0.35 * maxf(0.0, sin(a)) ** 4.0)
			var c := c0.lerp(c1, k)
			c.a = lerpf(sway.x, sway.y, k)
			ring.append([(pts[i] as Vector3) + o * rad, o, c, d])
		rings.append(ring)
	for i in pts.size() - 1:
		for s in seg:
			for q in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				var e: Array = rings[i + q[0]][(s + q[1]) % seg]
				st.set_normal(e[1])
				st.set_uv(Vector2(0, -9))
				st.set_uv2(Vector2(id, 0))
				st.set_tangent(Plane(e[3], 1.0))
				st.set_color(e[2])
				st.add_vertex(e[0])

static var _veined := {}

## The material of a plant whose leaves have UVs along and across: "burdock", "nettle" or "fern".
static func veined_mat(plant: String) -> ShaderMaterial:
	if _veined.has(plant):
		return _veined[plant]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/bigleaf.gdshader")
	var set_to := {
		"burdock": {},
		"nettle": {"sway": 0.045, "teeth": 0.24, "teeth_n": 11.0, "veins": 5.5, "eaten": 0.35},
		"fern": {"sway": 0.05, "teeth": 0.7, "teeth_n": 8.0, "round_k": 1.0, "veins": 8.0, "eaten": 0.0, "drops": 0.0},
	}[plant] as Dictionary
	for k in set_to:
		m.set_shader_parameter(k, set_to[k])
	_veined[plant] = m
	return m

static func burdock(far := false) -> ArrayMesh:
	var key := "burdock%s" % far
	if _cache.has(key):
		return _cache[key]
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var n := 9
	for i in n:
		# the oldest leaves lie outside and low, the young ones stand in the middle
		var young := float(i) / (n - 1)
		var a := i * 2.4 + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(a), 0, sin(a))
		var l := lerpf(0.42, 0.2, young) * rng.randf_range(0.9, 1.1)
		var reach := lerpf(0.24, 0.05, young)
		var rise := lerpf(0.13, 0.3, young) * rng.randf_range(0.9, 1.15)
		var top := out * reach + Vector3(0, rise, 0)
		var stem := [out * 0.02 + Vector3(0, -0.02, 0), out * reach * 0.35 + Vector3(0, rise * 0.55, 0), out * reach * 0.72 + Vector3(0, rise * 0.88, 0), top]
		if far:
			stem = [stem[0], stem[2], top]
		_stalk(st, stem, 0.0125 * (1.0 - 0.45 * young), 0.006, Color(0.24, 0.12, 0.09), Color(0.2, 0.28, 0.1), i * 0.137, 3 if far else 7)
		var c := Color(0.085, 0.2, 0.05).lerp(Color(0.14, 0.29, 0.07), young) * rng.randf_range(0.9, 1.1)
		_big_leaf(st, rng, top, (out + Vector3(0, lerpf(0.12, 0.75, young), 0)).normalized(), l, c, i * 0.137 + 0.05, 4 if far else 10, 2 if far else 5)
	var m := _done(st)
	_cache[key] = m
	return m

## A fern: arching fronds with their leaflets in one plane, and the young ones still rolled up in
## the middle. Far off each frond is a single feather-shaped strip.
static func fern(far := false) -> ArrayMesh:
	var key := "fern%s" % far
	if _cache.has(key):
		return _cache[key]
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for f in 9:
		var a := TAU * f / 9.0 + rng.randf_range(-0.22, 0.22)
		var length := rng.randf_range(0.55, 0.85)
		var rise := rng.randf_range(0.95, 1.25)          # how steeply it starts
		var bend := rng.randf_range(1.15, 1.75)
		var twist := rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(a), 0, sin(a))
		var id := f * 0.113
		var segs := 6 if far else 13
		# along the midrib: where it is, which way it goes
		var pts: Array = [out * 0.03 + Vector3(0, -0.02, 0)]
		var dirs: Array = [(out * cos(rise) + Vector3.UP * sin(rise)).normalized()]
		for i in segs:
			var k := (i + 1.0) / segs
			var e := rise - bend * k * k * 1.1
			var h := out.rotated(Vector3.UP, twist * k)
			var d := (h * cos(e) + Vector3.UP * sin(e)).normalized()
			pts.append((pts[i] as Vector3) + d * length / segs)
			dirs.append(d)
		var green := Color(0.06, 0.185, 0.03).lerp(Color(0.12, 0.26, 0.04), rng.randf())
		_stalk(st, pts, 0.0042, 0.0009, Color(0.19, 0.11, 0.045), Color(0.16, 0.27, 0.07), id, 3 if far else 5, Vector2(0, 1))
		var half := length * rng.randf_range(0.17, 0.21)
		if far:
			_frond_strip(st, pts, dirs, half, green, id)
			continue
		var pairs := 23
		for i in pairs:
			var k := 0.15 + 0.84 * (i + 0.5) / pairs
			var q := k * segs
			var i0 := mini(int(q), segs - 1)
			var p: Vector3 = (pts[i0] as Vector3).lerp(pts[i0 + 1], q - i0)
			var d: Vector3 = (dirs[i0] as Vector3).lerp(dirs[i0 + 1], q - i0).normalized()
			var side := d.cross(Vector3.UP).normalized()
			var up := side.cross(d).normalized()
			var pl := half * _frond_w(k)
			var c := green.lerp(green * 1.35, k) * rng.randf_range(0.9, 1.1)
			for sgn in [-1.0, 1.0]:
				# they stand square to the midrib low down and lean forward towards the tip
				var fwd := lerpf(0.12, 0.8, k * k) + rng.randf_range(-0.06, 0.06)
				var pd: Vector3 = (side * sgn + d * fwd + up * rng.randf_range(0.02, 0.16)).normalized()
				_pinna(st, p, pd, up, pl, maxf(0.004, pl * 0.125), c, id + i * 0.017, k)
	if not far:
		# fiddleheads
		for i in 3:
			var a := 1.1 + i * 2.2
			var h := 0.11 + 0.07 * i
			var out := Vector3(cos(a), 0, sin(a))
			var p := out * 0.035 + Vector3(0, -0.02, 0)
			var pts: Array = [p, p + Vector3(0, h * 0.55, 0) + out * 0.006, p + Vector3(0, h, 0) + out * 0.004]
			var c := (pts[2] as Vector3) + out * 0.02
			for q in range(1, 15):
				var u := q / 14.0
				var ang := PI + u * TAU * -1.35
				pts.append(c + (out * cos(ang) + Vector3.UP * -sin(ang) * -1.0) * 0.02 * (1.0 - u * 0.75))
			_stalk(st, pts, 0.0055, 0.0032, Color(0.2, 0.12, 0.05), Color(0.2, 0.3, 0.08), 0.9 + i * 0.03, 6)
	var m := _done(st)
	_cache[key] = m
	return m

# half width of a frond along it (1 = the widest place)
static func _frond_w(k: float) -> float:
	return pow(sin(PI * (0.05 + 0.915 * pow(clampf((k - 0.1) / 0.9, 0.0, 1.0), 0.72))), 0.85)

# one leaflet of a fern; its lobes are cut in the shader
static func _pinna(st: SurfaceTool, at: Vector3, dir: Vector3, up: Vector3, length: float, half: float, col: Color, id: float, sway: float) -> void:
	var flat := dir.cross(up).normalized()
	var rows: Array = []
	for i in 4:
		var u := i / 3.0
		var c := at + dir * length * u - up * length * 0.16 * u * u
		var w: float = half * [0.8, 1.0, 0.82, 0.1][i]
		rows.append([c - flat * w, c + up * w * 0.12, c + flat * w])
	var n := up
	for i in 3:
		for j in 2:
			for e in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				var ii: int = i + e[0]
				var jj: int = j + e[1]
				st.set_normal((n + flat * (jj - 1) * 0.3 + dir * ii * 0.08).normalized())
				st.set_uv(Vector2(ii / 3.0, jj - 1.0))
				st.set_uv2(Vector2(id, 0))
				st.set_tangent(Plane(dir, 1.0))
				st.set_color(Color(col.r, col.g, col.b, sway))
				st.add_vertex(rows[ii][jj])

# a whole frond as one strip, for far off
static func _frond_strip(st: SurfaceTool, pts: Array, dirs: Array, half: float, col: Color, id: float) -> void:
	for i in range(1, pts.size() - 1):
		for j in [-1.0, 1.0]:
			for e in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				var ii: int = i + e[0]
				var k := float(ii) / (pts.size() - 1)
				var d: Vector3 = dirs[ii]
				var side := d.cross(Vector3.UP).normalized()
				var w := half * _frond_w(k) * 0.8 * float(e[1]) * float(j)
				st.set_normal((side.cross(d).normalized() + side * float(e[1]) * float(j) * 0.2).normalized())
				# (the shader narrows it again to the average width of its cut edge)
				st.set_uv(Vector2(k, float(e[1]) * float(j) * 0.7))
				st.set_uv2(Vector2(id, 0))
				st.set_tangent(Plane(d, 1.0))
				st.set_color(Color(col.r, col.g, col.b, k))
				st.add_vertex((pts[ii] as Vector3) + side * w - Vector3(0, absf(w) * 0.2, 0))

## A clump of stinging nettles: leaves in crossed pairs, tassels of tiny flowers in their axils.
static func nettle(far := false) -> ArrayMesh:
	var key := "nettle%s" % far
	if _cache.has(key):
		return _cache[key]
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var tall := [0.82, 0.68, 0.74, 0.5]
	for s in tall.size():
		var yaw := rng.randf() * TAU
		var at := Vector3(cos(s * 2.4), 0, sin(s * 2.4)) * (0.03 + 0.05 * s)
		var h: float = tall[s]
		var lean := Vector3(cos(yaw), 0, sin(yaw)) * rng.randf_range(0.03, 0.11)
		var id := s * 0.21
		var stem := [at + Vector3(0, -0.02, 0), at + lean * 0.3 + Vector3(0, h * 0.5, 0), at + lean + Vector3(0, h, 0)]
		_stalk(st, stem, 0.0042, 0.002, Color(0.19, 0.13, 0.08), Color(0.17, 0.26, 0.08), id, 3 if far else 4, Vector2(0, 0.8))
		var pairs := 4 if far else 8
		for i in pairs:
			var k := 0.16 + 0.84 * (i + 0.35) / pairs
			var p: Vector3 = (stem[0] as Vector3).lerp(stem[1], k * 2.0) if k < 0.5 else (stem[1] as Vector3).lerp(stem[2], k * 2.0 - 1.0)
			var sw := Vector2(k * 0.8, k * 0.8)
			var size := 0.125 * (0.35 + 0.65 * sin(PI * clampf(0.2 + 0.75 * k, 0.0, 1.0))) * rng.randf_range(0.9, 1.1)
			if far:
				size *= 1.25
			var c := Color(0.06, 0.155, 0.035).lerp(Color(0.12, 0.26, 0.06), k * k) * rng.randf_range(0.9, 1.1)
			for q in 2:
				var a := yaw + i * PI / 2.0 + q * PI + rng.randf_range(-0.15, 0.15)
				var out := Vector3(cos(a), 0, sin(a))
				var d := (out + Vector3(0, lerpf(0.15, 0.9, k * k), 0)).normalized()
				var b := p + d * size * 0.28
				if not far:
					_stalk(st, [p, b], 0.0016, 0.0011, Color(0.16, 0.2, 0.07), Color(0.16, 0.24, 0.07), id, 3, sw)
				_big_leaf(st, rng, b, d, size, c, id + i * 0.031 + q * 0.4, 2 if far else 4, 1 if far else 2, 0.31, 0.08, Vector2(0.5, 1.3), sw + Vector2(0, 0.25))
				if not far and k > 0.45 and k < 0.95:
					for e in 2:
						var o2 := out.rotated(Vector3.UP, (e - 0.5) * 1.3)
						var l := rng.randf_range(0.03, 0.055)
						_stalk(st, [p, p + o2 * l * 0.5 + Vector3(0, -l * 0.25, 0), p + o2 * l * 0.75 + Vector3(0, -l, 0)], 0.0017, 0.0024,
							Color(0.24, 0.28, 0.13), Color(0.3, 0.32, 0.17), id, 3, sw + Vector2(0, 0.1))
	var m := _done(st)
	_cache[key] = m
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

# --- trees and bushes: grown in Blender (tools/blender/nature.py), textured by hand-made maps ----

const NATURE := "res://assets/nature/nature.glb"
static var _nature := {}
static var _mats := {}

## The mesh of one part of a Blender-grown plant, e.g. "tree2_wood" or "bush1_leaves".
static func nature_mesh(part: String) -> Mesh:
	if _nature.is_empty():
		var scene: PackedScene = load(NATURE)
		var root := scene.instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			_nature[String(n.name)] = (n as MeshInstance3D).mesh
		root.free()
	return _nature.get(part)

## Trees: [leaves, wood, collision radius, far leaves, far wood]. kind 0 oak, 1 hornbeam, 2 beech,
## 3 young beech, 4 Lombardy poplar, 5 pollarded willow.
static func tree(kind: int) -> Array:
	return [nature_mesh("tree%d_leaves" % kind), nature_mesh("tree%d_wood" % kind), [0.45, 0.3, 0.34, 0.14, 0.26, 0.42][kind],
		nature_mesh("tree%d_leaves_lod" % kind), nature_mesh("tree%d_wood_lod" % kind)]

## A dead standing oak: bare grey limbs. [near, far]
static func snag() -> Array:
	return [nature_mesh("snag_wood"), nature_mesh("snag_wood_lod")]

## Bushes: [leaves, wood, far leaves, far wood]. kind 0 hazel, 1 hawthorn in blossom, 2 elder in flower.
## How far a bush is let into the ground. Its stems start 0.1 m down already, and the flat ones would
## come up half a metre from the middle if it stood any deeper.
const BUSH_SINK := -0.04

static func bush(kind := 0) -> Array:
	return [nature_mesh("bush%d_leaves" % kind), nature_mesh("bush%d_wood" % kind),
		nature_mesh("bush%d_leaves_lod" % kind), nature_mesh("bush%d_wood_lod" % kind)]

## Bark for one plant ("tree0".."tree5", "snag", "bush0".."bush2").
static func bark_mat(what: String) -> ShaderMaterial:
	if _mats.has("b" + what):
		return _mats["b" + what]
	# texture, tint, texture tiles per metre, moss
	var spec: Array = {
		"tree0": ["furrowed", Color(1.0, 1.0, 1.0), 1.0, 1.0],
		"tree1": ["smooth", Color(0.85, 0.85, 0.82), 1.0, 0.8],
		"tree2": ["smooth", Color(1.0, 1.0, 1.0), 0.8, 0.9],
		"tree3": ["smooth", Color(0.95, 0.85, 0.72), 1.6, 0.5],
		"tree4": ["fissured", Color(1.0, 1.0, 1.0), 1.0, 0.6],
		"tree5": ["furrowed", Color(1.1, 1.05, 0.95), 0.8, 1.2],
		"snag": ["furrowed", Color(1.6, 1.55, 1.5), 1.0, 0.25],
		"bush0": ["smooth", Color(0.95, 0.8, 0.65), 3.0, 0.4],
		"bush1": ["furrowed", Color(1.1, 1.0, 0.9), 3.5, 0.3],
		"bush2": ["furrowed", Color(1.3, 1.25, 1.15), 2.5, 0.3],
	}[what]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/bark.gdshader")
	m.set_shader_parameter("bark_col", load("res://assets/textures/bark_%s_col.png" % spec[0]))
	m.set_shader_parameter("bark_nrm", load("res://assets/textures/bark_%s_nrm.png" % spec[0]))
	m.set_shader_parameter("moss_col", load("res://assets/textures/moss_col.png"))
	m.set_shader_parameter("moss_nrm", load("res://assets/textures/moss_nrm.png"))
	m.set_shader_parameter("tint", spec[1])
	m.set_shader_parameter("uv_scale", spec[2])
	m.set_shader_parameter("moss_amount", spec[3])
	_mats["b" + what] = m
	return m

## Leaf cards for one plant.
static func leaf_mat(what: String) -> ShaderMaterial:
	if _mats.has("l" + what):
		return _mats["l" + what]
	# sway, translucent colour, tint
	var spec: Array = {
		"tree0": [0.07, Color(0.16, 0.22, 0.05), Color(1.0, 1.0, 1.0)],
		"tree1": [0.07, Color(0.18, 0.26, 0.05), Color(1.0, 1.0, 1.0)],
		"tree2": [0.08, Color(0.22, 0.3, 0.06), Color(1.0, 1.0, 1.0)],
		"tree3": [0.09, Color(0.26, 0.34, 0.07), Color(1.0, 1.0, 1.0)],
		"tree4": [0.1, Color(0.18, 0.26, 0.05), Color(1.0, 1.0, 1.0)],
		"tree5": [0.12, Color(0.24, 0.3, 0.14), Color(1.0, 1.0, 1.0)],
		"bush0": [0.05, Color(0.2, 0.28, 0.06), Color(1.0, 1.0, 1.0)],
		"bush1": [0.05, Color(0.2, 0.28, 0.06), Color(1.0, 1.0, 1.0)],
		"bush2": [0.05, Color(0.2, 0.28, 0.06), Color(1.0, 1.0, 1.0)],
	}[what]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/leafcard.gdshader")
	m.set_shader_parameter("leaf_col", load("res://assets/textures/leaves_col.png"))
	m.set_shader_parameter("leaf_nrm", load("res://assets/textures/leaves_nrm.png"))
	m.set_shader_parameter("sway", spec[0])
	m.set_shader_parameter("back", spec[1])
	m.set_shader_parameter("tint", spec[2])
	_mats["l" + what] = m
	return m

## A slight per-tree colour shift (custom data for _scatter), the same on every machine.
static func tint_at(x: float, z: float) -> Color:
	var h := fposmod(sin(x * 12.9898 + z * 78.233) * 43758.5453, 1.0)
	var h2 := fposmod(sin(x * 39.346 + z * 11.135) * 24634.6345, 1.0)
	return Color(0.9 + 0.22 * h, 0.92 + 0.14 * h2, 0.85 + 0.2 * (1.0 - h), 1.0)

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
