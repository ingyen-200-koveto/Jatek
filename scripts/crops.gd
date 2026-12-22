class_name Crops
extends RefCounted
## What the village grows: wheat, sunflowers, cabbages, and the vines on the hill. Built like the wild
## plants of veg_lib.gd and with its helpers; `far` is the light version for the distance.

static var _cache := {}

## A strip along pts with half widths w0 to w1. What stands higher sways more, so leaves and ears stay
## on their stalks.
static func _strip(st: SurfaceTool, pts: Array, side: Vector3, w0: float, w1: float, c0: Color, c1: Color, tall: float, lift := 0.45) -> void:
	var l := Vector3.ZERO
	var r := Vector3.ZERO
	var ca := c0
	for i in pts.size():
		var k := float(i) / (pts.size() - 1)
		var p: Vector3 = pts[i]
		var w := lerpf(w0, w1, k)
		var c := c0.lerp(c1, k)
		c.a = pow(clampf(p.y / tall, 0.0, 1.0), 1.4)
		var a := p - side * w
		var b := p + side * w
		if i > 0:
			var n := side.cross(p - (pts[i - 1] as Vector3)).normalized()
			if n.y < 0.0:
				n = -n
			VegLib._quad(st, l, r, b, a, (n + Vector3.UP * lift).normalized(), ca, ca, c, c)
		l = a
		r = b
		ca = c

## A tuft of wheat about half a metre across, half green and half gold, the ears nodding.
static func wheat(far := false) -> ArrayMesh:
	var key := "wheat%s" % far
	if _cache.has(key):
		return _cache[key]
	var st := VegLib._st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var tall := 0.84
	for i in 15:
		var r := RandomNumberGenerator.new()
		r.seed = rng.randi()
		if far and i % 3 == 2:
			continue
		var a := i * 2.4
		var spread := 0.29 * sqrt((i + 0.5) / 15.0)
		var at := Vector3(cos(a) * spread + r.randf_range(-0.05, 0.05), -0.02, sin(a) * spread + r.randf_range(-0.05, 0.05))
		var b := r.randf() * TAU
		var out := Vector3(cos(b), 0, sin(b))
		var side := out.cross(Vector3.UP)
		side = side.rotated(Vector3.UP, r.randf_range(-0.9, 0.9))
		var h := r.randf_range(0.56, 0.72)
		var lean := r.randf_range(0.03, 0.11)
		var ripe := smoothstep(0.1, 0.8, r.randf())
		var low := Color(0.13, 0.17, 0.045).lerp(Color(0.33, 0.24, 0.08), ripe)
		var high := Color(0.30, 0.31, 0.08).lerp(Color(0.62, 0.42, 0.13), ripe)
		var pts: Array = []
		var n := 2 if far else 3
		for k in n + 1:
			var u := float(k) / n
			pts.append(at + Vector3.UP * h * u + out * lean * u * u)
		_strip(st, pts, side, 0.0075 if far else 0.0032, 0.0055 if far else 0.0022, low, high, tall)
		# the ear goes on from the stalk and hangs over
		var d := (Vector3.UP + out * lean * 2.4).normalized()
		var over := r.randf_range(0.5, 1.5) * lerpf(0.6, 1.0, ripe)
		var axis := Vector3.UP.cross(out).normalized()
		var p: Vector3 = pts[-1]
		var gold := Color(0.42, 0.40, 0.12).lerp(Color(0.72, 0.47, 0.14), ripe)
		var length := r.randf_range(0.085, 0.115)
		if far:
			var tip := p + d.rotated(axis, over * 0.6) * length * 1.15
			for s: Vector3 in [side, side.cross(d).normalized()]:
				_strip(st, [p, (p + tip) * 0.5, tip], s, 0.011, 0.007, gold, gold * 1.05, tall)
			continue
		# two rows of grain: fat and thin by turns
		var fat := [0.0035, 0.0105, 0.0075, 0.0110, 0.0078, 0.0095, 0.0030]
		var rings: Array = []
		for k in fat.size():
			if k > 0:
				d = d.rotated(axis, over / 6.0)
				p += d * length / 6.0
			var w := axis
			var q := w.cross(d).normalized()
			var ring: Array = []
			for s in 4:
				var o := (w * cos(TAU * s / 4.0) + q * sin(TAU * s / 4.0))
				ring.append([p + o * float(fat[k]) * (1.0 if s % 2 == 0 else 0.72), (o + d * 0.25).normalized()])
			rings.append([ring, gold * (1.0 if k % 2 == 1 else 0.62), pow(clampf(p.y / tall, 0.0, 1.0), 1.4)])
			if k in [1, 3, 5]:
				for s: float in [-1.0, 1.0]:
					var e := (d + w * s * 0.35 + q * r.randf_range(-0.25, 0.25)).normalized() * r.randf_range(0.05, 0.075)
					var c := gold * 0.9
					c.a = rings[-1][2]
					VegLib._v(st, p - q * 0.0011, q, c)
					VegLib._v(st, p + q * 0.0011, q, c)
					VegLib._v(st, p + w * s * float(fat[k]) + e, q, c)
		for k in rings.size() - 1:
			var ca: Color = rings[k][1]
			var cb: Color = rings[k + 1][1]
			ca.a = rings[k][2]
			cb.a = rings[k + 1][2]
			for s in 4:
				var e0: Array = rings[k][0][s]
				var e1: Array = rings[k][0][(s + 1) % 4]
				var f0: Array = rings[k + 1][0][s]
				var f1: Array = rings[k + 1][0][(s + 1) % 4]
				for v: Array in [[e0, ca], [f0, cb], [f1, cb], [e0, ca], [f1, cb], [e1, ca]]:
					VegLib._v(st, v[0][0], v[0][1], v[1])
		# the long leaves, the lower one dry already
		for j in 2:
			var u := [0.36, 0.68][j] as float
			var from := at + Vector3.UP * h * u + out * lean * u * u
			var g := r.randf() * TAU
			var o := Vector3(cos(g), 0, sin(g))
			var l := r.randf_range(0.13, 0.20)
			var dry := Color(0.36, 0.26, 0.09) if j == 0 else Color(0.20, 0.25, 0.06).lerp(Color(0.44, 0.33, 0.10), ripe)
			_strip(st, [from, from + o * l * 0.45 + Vector3.UP * l * 0.55, from + o * l * 1.05 + Vector3.UP * l * (0.35 - 0.5 * r.randf())], o.cross(Vector3.UP), 0.0055, 0.0008, dry * 0.8, dry, tall)
	var m := VegLib._done(st)
	_cache[key] = m
	return m

static func _p(st: SurfaceTool, p: Vector3, n: Vector3, c: Color, id := 0.0) -> void:
	st.set_normal(n)
	st.set_uv(Vector2(0, -9))
	st.set_uv2(Vector2(id, 0))
	st.set_tangent(Plane(Vector3.RIGHT, 1.0))
	st.set_color(c)
	st.add_vertex(p)

## A sunflower taller than most of the pickers, looking along +z.
static func sunflower(far := false) -> ArrayMesh:
	var key := "sunflower%s" % far
	if _cache.has(key):
		return _cache[key]
	var st := VegLib._st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var top := 1.16
	var pts: Array = []
	var n := 3 if far else 5
	for i in n + 1:
		var u := float(i) / n
		pts.append(Vector3(0.018 * sin(u * 3.6), -0.03 + (top + 0.03) * u, -0.012 * sin(u * 5.0)))
	var stem := Color(0.10, 0.16, 0.045)
	VegLib._stalk(st, pts, 0.018, 0.011, stem, stem * 1.4, 0.3, 3 if far else 6, Vector2(0.0, 0.8))
	var at: Vector3 = pts[-1]
	var c := at + Vector3(0, 0.022, 0.075)
	VegLib._stalk(st, [at, at + Vector3(0, 0.030, 0.022), c], 0.011, 0.015, stem * 1.4, stem * 1.5, 0.3, 3 if far else 6, Vector2(0.8, 0.8))
	# leaves up the stalk, the big ones low
	var many := 4 if far else 8
	for i in many:
		var k := float(i) / (many - 1)
		var y := lerpf(0.24, 1.02, k)
		var a := i * 2.4 + rng.randf_range(-0.3, 0.3) + 0.7
		var out := Vector3(cos(a), 0, sin(a))
		var from := Vector3(0, y, 0)
		var arm := lerpf(0.11, 0.05, k)
		var tip := from + out * arm + Vector3(0, arm * 0.55, 0)
		var sw := 0.8 * y / top
		VegLib._stalk(st, [from, tip], 0.0055, 0.004, stem * 1.3, stem * 1.6, i * 0.11, 3 if far else 5, Vector2(sw, sw))
		var col := Color(0.075, 0.17, 0.035).lerp(Color(0.12, 0.25, 0.05), k) * rng.randf_range(0.9, 1.12)
		VegLib._big_leaf(st, rng, tip, (out + Vector3(0, 0.35, 0)).normalized(), lerpf(0.30, 0.17, k) * rng.randf_range(0.9, 1.1), col, i * 0.11 + 0.03,
			3 if far else 7, 1 if far else 3, 0.43, 0.20, Vector2(0.9, 1.6), Vector2(sw, minf(1.0, sw + 0.35)))
	# the head
	var f := Vector3(0, -0.22, 0.975).normalized()
	var u := Vector3.RIGHT
	var w := f.cross(u).normalized()
	var ring := func(r: float, a: float, out_: float) -> Vector3: return c + (u * cos(a) + w * sin(a)) * r + f * out_
	var sway := 0.8
	for row in (1 if far else 2):
		var count: int = [11, 0][0] if far else [21, 15][row]
		for i in count:
			var a := TAU * (i + 0.5 * row) / count + rng.randf_range(-0.05, 0.05)
			var l := (0.085 if row == 0 else 0.066) * rng.randf_range(0.88, 1.12)
			var half := 0.85 * PI * 0.095 / count
			var d := u * cos(a) + w * sin(a)
			var s := f.cross(d)
			var lift := (0.004 + 0.012 * row) + rng.randf_range(-0.003, 0.003)
			var b0: Vector3 = ring.call(0.064, a, lift)
			var mid := b0 + d * l * 0.52 + f * (0.010 + 0.010 * row)
			var end := b0 + d * l + f * rng.randf_range(-0.022, 0.012)
			var deep := Color(0.80, 0.34, 0.012, sway)
			var pale := Color(0.98, 0.62, 0.030, sway) * rng.randf_range(0.88, 1.05)
			pale.a = sway
			var nn := (f + d * 0.3).normalized()
			for q: Array in [[b0 - s * half * 0.6, deep], [b0 + s * half * 0.6, deep], [mid + s * half, pale], [b0 - s * half * 0.6, deep], [mid + s * half, pale], [mid - s * half, pale], [mid - s * half, pale], [mid + s * half, pale], [end, pale]]:
				_p(st, q[0], nn, q[1], 0.5)
	var seg := 7 if far else 14
	# the seeds: green in the middle, then black, the last florets still golden at the rim
	var rr := [[0.0, 0.010, Color(0.12, 0.11, 0.03)], [0.020, 0.013, Color(0.075, 0.05, 0.015)], [0.043, 0.015, Color(0.030, 0.016, 0.008)], [0.058, 0.013, Color(0.10, 0.045, 0.012)], [0.070, 0.004, Color(0.42, 0.20, 0.02)]]
	if far:
		rr = [rr[0], rr[2], rr[4]]
	for k in rr.size() - 1:
		for i in seg:
			for q: Array in [[k, 0], [k + 1, 0], [k + 1, 1], [k, 0], [k + 1, 1], [k, 1]]:
				var e: Array = rr[q[0]]
				var a := TAU * (i + int(q[1])) / seg
				var bump := 1.0 + (0.07 * sin(a * 9.0) if q[0] == rr.size() - 1 else 0.0)
				var col: Color = e[2]
				col.a = sway
				_p(st, ring.call(float(e[0]) * bump, a, float(e[1])), (f + (u * cos(a) + w * sin(a)) * float(e[0]) * 9.0).normalized(), col, 0.5)
	# and the green back with its pointed leaves
	var green := Color(0.11, 0.20, 0.045, sway)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var back: Vector3 = c - f * 0.012
		for q: Array in [[0.075, 0.002, a0], [0.075, 0.002, a1], [0.030, -0.026, a1], [0.075, 0.002, a0], [0.030, -0.026, a1], [0.030, -0.026, a0]]:
			_p(st, ring.call(float(q[0]), float(q[2]), float(q[1])), ((u * cos(q[2]) + w * sin(q[2])) * 0.8 - f).normalized(), green, 0.5)
		for q: Array in [[0.030, -0.026, a0], [0.030, -0.026, a1]]:
			_p(st, ring.call(float(q[0]), float(q[2]), float(q[1])), -f, green, 0.5)
		_p(st, back - f * 0.016, -f, green, 0.5)
		if not far:
			for q: Array in [[0.072, 0.0, a0], [0.072, 0.0, a1], [0.110, -0.012, (a0 + a1) * 0.5]]:
				_p(st, ring.call(float(q[0]), float(q[2]), float(q[1])), -f, green * 1.15, 0.5)
	var m := VegLib._done(st)
	_cache[key] = m
	return m

## A cabbage: the head wrapped in its own leaves and the big blue-green ones round it, which the
## snails have been at.
static func cabbage(far := false) -> ArrayMesh:
	var key := "cabbage%s" % far
	if _cache.has(key):
		return _cache[key]
	var st := VegLib._st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	var c := Vector3(0, 0.145, 0)
	var r := 0.118
	var along := 4 if far else 7
	var side := 1 if far else 3
	for i in (3 if far else 5):
		var a0 := i * TAU / (3.0 if far else 5.0) * 2.0 + 0.2
		var half := 1.35 if far else 1.05
		var col := Color(0.24, 0.37, 0.135).lerp(Color(0.33, 0.45, 0.19), rng.randf())
		var grid: Array = []
		for k in along + 1:
			var row: Array = []
			var u := float(k) / along
			for j in range(-side, side + 1):
				var v := float(j) / side
				var phi := lerpf(2.75, 0.10, u)
				var az := a0 + v * half * (1.0 - 0.25 * u)
				var rr := r * (1.0 + 0.012 * i + 0.055 * v * v * (0.3 + u) + 0.012 * sin(v * 9.0 + u * 5.0 + i))
				var d := Vector3(sin(phi) * cos(az), cos(phi) * 0.86, sin(phi) * sin(az))
				row.append([c + d * rr, d.normalized(), Vector2(u, v)])
			grid.append(row)
		for k in along:
			for j in side * 2:
				for q: Array in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
					var e: Array = grid[k + q[0]][j + q[1]]
					st.set_normal(e[1])
					st.set_uv(e[2])
					st.set_uv2(Vector2(i * 0.17 + 0.05, 0))
					st.set_tangent(Plane(((grid[mini(k + 1, along)][j + q[1]][0] as Vector3) - (grid[maxi(k - 1, 0)][j + q[1]][0] as Vector3)).normalized(), 1.0))
					st.set_color(Color(col.r, col.g, col.b, 0.0))
					st.add_vertex(e[0])
	var many := 5 if far else 9
	for i in many:
		var inner := i % 3 == 2
		var a := i * 2.4 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var col := Color(0.095, 0.185, 0.095).lerp(Color(0.17, 0.28, 0.12), rng.randf() * (1.0 if inner else 0.5))
		VegLib._big_leaf(st, rng, out * 0.035 + Vector3(0, 0.035, 0), (out + Vector3(0, 1.05 if inner else 0.42, 0)).normalized(), rng.randf_range(0.25, 0.32) * (0.85 if inner else 1.0), col, i * 0.13 + 0.61,
			4 if far else 9, 1 if far else 4, 0.56, 0.05, Vector2(0.35, 0.75) if inner else Vector2(0.6, 1.15), Vector2(0.0, 0.6))
	var m := VegLib._done(st)
	_cache[key] = m
	return m

## A vine leaf: five lobes round the end of its stalk.
static func _palm(st: SurfaceTool, r: RandomNumberGenerator, at: Vector3, dir: Vector3, size: float, col: Color, id: float, sway: float, far: bool) -> void:
	if far:
		VegLib._big_leaf(st, r, at, dir, size * 1.15, col, id, 2, 1, 0.60, 0.25, Vector2(0.4, 1.0), Vector2(sway, sway + 0.2))
		return
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir).normalized()
	for q: Array in [[0.0, 1.0, 0.0], [0.85, 0.80, 0.0012], [-0.85, 0.80, 0.0016], [1.95, 0.52, 0.0024], [-1.95, 0.52, 0.0028]]:
		VegLib._big_leaf(st, r, at - up * float(q[2]), dir.rotated(up, float(q[0])), size * float(q[1]), col * (1.0 - 0.05 * absf(float(q[0]))), id, 3, 1, 0.40, 0.0, Vector2(0.25, 0.6), Vector2(sway, sway + 0.2))

## A vine on its stake; the row runs along z. Two canes tied out along it, blue grapes under them.
static func vine(far := false) -> ArrayMesh:
	var key := "vine%s" % far
	if _cache.has(key):
		return _cache[key]
	var st := VegLib._st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var wood := Color(0.21, 0.155, 0.105)
	VegLib._stalk(st, [Vector3(0, -0.1, 0), Vector3(0.012, 0.78, 0.01), Vector3(-0.006, 1.56, 0.0)], 0.024, 0.019, wood * 0.8, wood * 1.25, 0.7, 4 if far else 6, Vector2.ZERO)
	var bark := Color(0.115, 0.075, 0.05)
	var trunk: Array = []
	for i in 7:
		var u := i / 6.0
		trunk.append(Vector3(0.055 * (1.0 - u * 0.4) + 0.022 * sin(u * 7.0), -0.04 + 0.62 * u, 0.03 * sin(u * 5.0 + 1.0)))
	VegLib._stalk(st, trunk if not far else [trunk[0], trunk[3], trunk[6]], 0.030, 0.016, bark, bark * 1.3, 0.2, 4 if far else 7, Vector2.ZERO)
	var top: Vector3 = trunk[-1]
	var shoots: Array = []
	for s: float in [-1.0, 1.0]:
		shoots.append([[top, top + Vector3(-0.02, 0.16, s * 0.14), top + Vector3(-0.045, 0.21, s * 0.36), top + Vector3(-0.05, 0.16, s * 0.62), top + Vector3(-0.03, 0.05, s * 0.82)], 13])
	for i in 5:
		var a := i * 1.35 + 0.4
		var o := Vector3(cos(a), 0, sin(a)) * 0.13
		shoots.append([[top, Vector3(o.x * 0.5, 0.86, o.z * 0.7), Vector3(o.x, 1.16, o.z), Vector3(o.x * 1.3, 1.38 + 0.05 * i, o.z * 1.5), Vector3(o.x * 2.2, 1.40 + 0.04 * i, o.z * 2.8)], 9])
	var id := 0
	for q: Array in shoots:
		var way: Array = q[0]
		VegLib._stalk(st, way if not far else [way[0], way[2], way[4]], 0.0075, 0.0030, bark * 1.7, Color(0.17, 0.24, 0.06), 0.4, 3 if far else 5, Vector2(0.0, 0.7))
		var count := int(q[1])
		for i in count:
			if far and i % 2 == 0:
				continue
			var u := (i + 0.7) / count
			var k := mini(int(u * 4.0), 3)
			var p := (way[k] as Vector3).lerp(way[k + 1], u * 4.0 - k)
			id += 1
			var a := id * 2.4
			var out := Vector3(cos(a), rng.randf_range(0.05, 0.5), sin(a)).normalized()
			var tip := p + out * rng.randf_range(0.04, 0.10)
			if not far:
				VegLib._stalk(st, [p, tip], 0.0022, 0.0018, Color(0.20, 0.10, 0.05), Color(0.17, 0.22, 0.06), 0.1, 3, Vector2(u * 0.7, u * 0.7))
			var col := Color(0.10, 0.21, 0.035).lerp(Color(0.20, 0.33, 0.06), rng.randf() * (0.5 + 0.5 * u))
			if rng.randf() < 0.12:
				col = Color(0.34, 0.24, 0.045)
			_palm(st, rng, tip, (out + Vector3(0, -0.45, 0)).normalized(), rng.randf_range(0.135, 0.20), col, id * 0.073, u * 0.7, far)
	# the grapes
	for b: Array in [[-0.30, 0.70, 0.15], [0.26, 0.72, 0.17], [0.58, 0.66, 0.13], [-0.60, 0.66, 0.12]]:
		var from := Vector3(-0.045 + 0.03, float(b[1]) + 0.05, float(b[0]))
		var l := float(b[2])
		if far:
			_berry(st, from - Vector3(0, l * 0.55, 0), Vector3(0.042, l * 0.55, 0.042), Color(0.045, 0.036, 0.105), 5)
			continue
		VegLib._stalk(st, [from + Vector3(0, 0.03, 0), from - Vector3(0, l * 0.7, 0)], 0.0022, 0.0015, Color(0.17, 0.2, 0.06), Color(0.17, 0.2, 0.06), 0.1, 3, Vector2.ZERO)
		var count := int(l * 150.0)
		for i in count:
			var u := (i + 0.5) / count
			var rad := 0.043 * pow(1.0 - u, 0.65) * (0.75 + 0.5 * rng.randf())
			var a := i * 2.4
			var at := from + Vector3(cos(a) * rad, -l * u - 0.004, sin(a) * rad)
			var col := Color(0.040, 0.030, 0.095).lerp(Color(0.105, 0.095, 0.22), rng.randf() * rng.randf())
			if rng.randf() < 0.08:
				col = Color(0.16, 0.06, 0.09)
			_berry(st, at, Vector3.ONE * rng.randf_range(0.0105, 0.0135), col, 5)
	var m := VegLib._done(st)
	_cache[key] = m
	return m

static func _berry(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, seg: int) -> void:
	col.a = 0.0
	for j in 3:
		for i in seg:
			for tri: Array in [[[0, 0], [1, 0], [1, 1]], [[0, 0], [1, 1], [0, 1]]]:
				if j == 0 and tri[2][0] == 0 or j == 2 and tri[1][1] == 0:
					continue                                   # nothing of it at the poles
				for q: Array in tri:
					var phi := PI * (j + int(q[0])) / 3.0
					var th := TAU * (i + int(q[1])) / seg
					var d := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
					_p(st, c + d * r, d, col, 0.0)

## The roof of vines over an arbour w wide (x) and d deep (z) whose frame ends at y = 0: leaves on top
## and hanging over its edges, bunches of grapes between the bars.
static func arbour(w: float, d: float) -> ArrayMesh:
	var key := "arbour%.2f_%.2f" % [w, d]
	if _cache.has(key):
		return _cache[key]
	var st := VegLib._st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var bark := Color(0.115, 0.075, 0.05)
	# two trunks climb the front posts and spread over the frame
	for s: float in [-1.0, 1.0]:
		var x := s * (w * 0.5 + 0.06)
		var up: Array = []
		for i in 9:
			var u := i / 8.0
			up.append(Vector3(x + 0.05 * sin(u * 9.0 + s), -2.1 + 2.15 * u, d * 0.5 + 0.05 * cos(u * 8.0)))
		VegLib._stalk(st, up, 0.030, 0.014, bark, bark * 1.2, 0.2, 7, Vector2.ZERO)
		for k in 4:
			var way: Array = []
			for i in 7:
				var u := i / 6.0
				way.append(Vector3(x - s * u * w * (0.62 + 0.1 * k), 0.05 + 0.03 * sin(u * 8.0 + k), d * 0.5 - d * (0.06 + 0.29 * k) * minf(1.0, u * 2.4) + 0.05 * sin(u * 6.0 + k * 2.0)))
			VegLib._stalk(st, way, 0.011, 0.004, bark * 1.6, Color(0.17, 0.22, 0.06), 0.4, 5, Vector2.ZERO)
	var many := int(w * d * 46.0)
	for i in many:
		var x := rng.randf_range(-0.5, 0.5) * (w + 0.35)
		var z := rng.randf_range(-0.5, 0.5) * (d + 0.25)
		var edge := maxf(absf(x) - w * 0.5, absf(z) - d * 0.5) > -0.06
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), rng.randf_range(-0.2, 0.35), sin(a))
		if edge:
			out = Vector3(x / w, rng.randf_range(-0.9, 0.0), z / d).normalized()
		var col := Color(0.09, 0.195, 0.03).lerp(Color(0.19, 0.32, 0.055), rng.randf())
		if rng.randf() < 0.08:
			col = Color(0.33, 0.24, 0.045)
		_palm(st, rng, Vector3(x, rng.randf_range(0.03, 0.15) - (0.10 * rng.randf() if edge else 0.0), z), out.normalized(), rng.randf_range(0.13, 0.20), col, i * 0.073, 0.35, false)
	for i in int(w * d * 3.0):
		var from := Vector3(rng.randf_range(-0.44, 0.44) * w, 0.02, rng.randf_range(-0.44, 0.44) * d)
		var l := rng.randf_range(0.13, 0.19)
		VegLib._stalk(st, [from + Vector3(0, 0.05, 0), from - Vector3(0, l * 0.7, 0)], 0.0022, 0.0015, Color(0.17, 0.2, 0.06), Color(0.17, 0.2, 0.06), 0.1, 3, Vector2.ZERO)
		var count := int(l * 140.0)
		for k in count:
			var u := (k + 0.5) / count
			var rad := 0.046 * pow(1.0 - u, 0.65) * (0.75 + 0.5 * rng.randf())
			_berry(st, from + Vector3(cos(k * 2.4) * rad, -l * u - 0.004, sin(k * 2.4) * rad), Vector3.ONE * rng.randf_range(0.0105, 0.0135), Color(0.040, 0.030, 0.095).lerp(Color(0.105, 0.095, 0.22), rng.randf() * rng.randf()), 5)
	var m := VegLib._done(st)
	_cache[key] = m
	return m
