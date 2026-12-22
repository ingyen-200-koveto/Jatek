class_name MarshVeg
extends RefCounted
## What grows in and by the water: common reed with last year's canes among this year's shoots,
## reedmace, tufted sedge on its stools, water lilies. Every plant has a near and a far version.
## Vertex colour = colour (linear), alpha = how much it sways (shaders/foliage.gdshader).

static var _cache := {}

static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r

static func _keep(key: String, st: SurfaceTool) -> ArrayMesh:
	_cache[key] = MeshLib.agree_winding(st.commit())
	return _cache[key]

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _tri(st: SurfaceTool, p: Array, n: Array, c: Array) -> void:
	for i in 3:
		st.set_normal(n[i])
		st.set_color(c[i])
		st.add_vertex(p[i])

## A long leaf growing out of `at` along `d`, bent over by its own weight (`pull`). `fold` is how deep
## its keel is (0: a flat strip), `twist` how far it turns on its way; sway goes from s0 to s1.
static func _arc(st: SurfaceTool, at: Vector3, d: Vector3, length: float, half: float, pull: float, c0: Color, c1: Color, segs: int,
		fold := 0.0, twist := 0.0, s0 := 0.0, s1 := 1.0, blunt := 2.4) -> Vector3:
	var p := at
	d = d.normalized()
	var side := d.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.05 else Vector3(1, 0, 0)
	var step := length / segs
	var last: Array = []
	for i in segs + 1:
		var u := float(i) / segs
		var s := side.rotated(d, twist * u)
		var w := half * minf(1.0, 0.45 + u * 3.0) * (1.0 - pow(u, blunt))
		var up := s.cross(d).normalized()
		if up.y < 0.0:
			up = -up
		var c := c0.lerp(c1, u)
		c.a = lerpf(s0, s1, u)
		var soft := (up + Vector3.UP * 0.45).normalized()
		var row: Array
		if fold > 0.0:
			var keel := p - up * w * fold
			row = [p - s * w, keel, p + s * w, (soft + s * fold * 0.8).normalized(), soft, (soft - s * fold * 0.8).normalized(), c]
		else:
			row = [p - s * w, p + s * w, soft, c]
		if not last.is_empty():
			if fold > 0.0:
				for h in 2:
					var na: Vector3 = last[3 + h * 2]
					var nb: Vector3 = row[3 + h * 2]
					_tri(st, [last[h], last[h + 1], row[h + 1]], [na, last[4], row[4]] if h == 0 else [last[4], na, nb], [last[6], last[6], row[6]])
					_tri(st, [last[h], row[h + 1], row[h]], [na, row[4], nb] if h == 0 else [last[4], nb, row[4]], [last[6], row[6], row[6]])
			else:
				_tri(st, [last[0], last[1], row[1]], [last[2], last[2], row[2]], [last[3], last[3], row[3]])
				_tri(st, [last[0], row[1], row[0]], [last[2], row[2], row[2]], [last[3], row[3], row[3]])
		last = row
		p += d * step
		d = (d + Vector3.DOWN * pull / segs * (0.4 + 1.2 * u)).normalized()
	return p

## A round stalk through the points; `seg` 0: only a flat strip (for the far versions).
static func _cane(st: SurfaceTool, pts: Array, r0: float, r1: float, c0: Color, c1: Color, seg: int, s0 := 0.0, s1 := 1.0) -> void:
	var n := pts.size()
	var last: Array = []
	for i in n:
		var u := float(i) / (n - 1)
		var d: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var a := d.cross(Vector3(0.37, 0.1, 0.92)).normalized()
		var b := a.cross(d).normalized()
		var r := lerpf(r0, r1, u)
		var c := c0.lerp(c1, u)
		c.a = lerpf(s0, s1, u * u)
		var row: Array = []
		if seg == 0:
			row = [[pts[i] - a * r * 1.4, b], [pts[i] + a * r * 1.4, b]]
		else:
			for k in seg:
				var q := a * cos(TAU * k / seg) + b * sin(TAU * k / seg)
				row.append([pts[i] + q * r, q])
		if not last.is_empty():
			var m: int = row.size()
			for k in (1 if seg == 0 else seg):
				var k2: int = (k + 1) % m
				_tri(st, [last[0][k][0], last[0][k2][0], row[k2][0]], [last[0][k][1], last[0][k2][1], row[k2][1]], [last[1], last[1], c])
				_tri(st, [last[0][k][0], row[k2][0], row[k][0]], [last[0][k][1], row[k2][1], row[k][1]], [last[1], c, c])
		last = [row, c]

## Something plump on a stalk: a spike of reedmace, a bud. `prof`: [height, radius] from below.
static func _plump(st: SurfaceTool, at: Vector3, d: Vector3, prof: Array, col: Color, col2: Color, seg: int, sway: float) -> void:
	var a := d.cross(Vector3(0.37, 0.1, 0.92)).normalized()
	var b := a.cross(d).normalized()
	for i in prof.size() - 1:
		var y0: float = prof[i][0]
		var y1: float = prof[i + 1][0]
		var r0: float = prof[i][1]
		var r1: float = prof[i + 1][1]
		var rise := d * (r0 - r1) / maxf(y1 - y0, 0.001)
		var ca := col.lerp(col2, float(i) / (prof.size() - 1))
		var cb := col.lerp(col2, float(i + 1) / (prof.size() - 1))
		ca.a = sway
		cb.a = sway
		for k in seg:
			var q0 := a * cos(TAU * k / seg) + b * sin(TAU * k / seg)
			var q1 := a * cos(TAU * (k + 1) / seg) + b * sin(TAU * (k + 1) / seg)
			var n0 := (q0 + rise).normalized()
			var n1 := (q1 + rise).normalized()
			_tri(st, [at + d * y0 + q0 * r0, at + d * y0 + q1 * r0, at + d * y1 + q1 * r1], [n0, n1, n1], [ca, ca, cb])
			_tri(st, [at + d * y0 + q0 * r0, at + d * y1 + q1 * r1, at + d * y1 + q0 * r1], [n0, n1, n0], [ca, cb, cb])

const STRAW0 := Color(0.43, 0.33, 0.185)
const STRAW1 := Color(0.62, 0.51, 0.32)

## Common reed: a dozen straw canes from last year, their plumes all blown to one side, dry leaves
## flagging the same way; between them this year's green shoots.
static func reed(variant := 0, far := false) -> ArrayMesh:
	var key := "reed%d%s" % [variant, far]
	if _cache.has(key):
		return _cache[key]
	var st := _st()
	var r := _rng(700 + variant)
	var wind := Vector3(0.8, 0, 0.6)
	for i in 12:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * 0.34
		var base := Vector3(cos(a) * d, -0.05, sin(a) * d)
		var h := r.randf_range(1.75, 2.6)
		var lean := Vector3(r.randf_range(-0.14, 0.14), 0, r.randf_range(-0.14, 0.14)) + Vector3(cos(a), 0, sin(a)) * 0.10 + wind * r.randf_range(0.05, 0.16)
		var pts: Array = []
		var rings := 3 if far else 5
		for k in rings:
			var u := float(k) / (rings - 1)
			pts.append(base + Vector3(0, h * u, 0) + lean * u * u)
		var tone := r.randf()
		var straw := STRAW0.lerp(STRAW1, tone)
		_cane(st, pts, 0.0062, 0.0034, straw * Color(0.8, 0.78, 0.72), straw, 0 if far else 3)
		# the plume: an axis that nods to the lee, thin tassels hanging off both sides of it
		var top: Vector3 = pts[rings - 1]
		var lee := (wind + Vector3(r.randf_range(-0.5, 0.5), 0, r.randf_range(-0.5, 0.5))).normalized()
		var fluff := Color(0.36, 0.29, 0.235).lerp(Color(0.60, 0.53, 0.45), r.randf())
		var size := r.randf_range(0.21, 0.32)
		var broken := r.randf() < 0.14
		if not broken:
			if far:
				_arc(st, top - Vector3(0, 0.02, 0), Vector3.UP * 1.3 + lee * 0.6, size * 1.15, 0.030, 1.5, fluff, fluff * 1.12, 3, 0.0, 0.0, 1.0, 1.0, 1.6)
			else:
				var ax: Array = []
				var p := top
				var q := (Vector3.UP * 1.6 + lee * 0.5).normalized()
				for k in 5:
					ax.append(p)
					p += q * size * 0.25
					q = (q + lee * 0.16 + Vector3.DOWN * 0.24).normalized()
				_cane(st, ax, 0.0030, 0.0012, straw, fluff, 3, 1.0, 1.0)
				var many := 17
				for k in many:
					var u := (k + 0.3) / many
					var f := u * 4.0
					var g := mini(int(f), 3)
					var at: Vector3 = (ax[g] as Vector3).lerp(ax[g + 1], f - g)
					var ang := k * 2.4 + r.randf_range(-0.4, 0.4)
					var out := (Vector3(cos(ang), 0.55, sin(ang)) + lee * 0.75).normalized()
					_arc(st, at, out, size * lerpf(0.52, 0.26, u) * r.randf_range(0.8, 1.2), 0.0085, 2.2, fluff * r.randf_range(0.82, 1.0), fluff * r.randf_range(1.05, 1.3), 2, 0.0, 0.0, 1.0, 1.0, 1.5)
		# dry leaves, blown out to the same side
		for l in (1 if far else r.randi_range(1, 3)):
			var u := r.randf_range(0.30, 0.80)
			var at: Vector3 = base + Vector3(0, h * u, 0) + lean * u * u
			var out := (lee + Vector3(r.randf_range(-0.5, 0.5), r.randf_range(0.3, 1.1), r.randf_range(-0.5, 0.5))).normalized()
			_arc(st, at, out, r.randf_range(0.28, 0.44), 0.0095, r.randf_range(1.6, 3.4), straw * 0.92, straw * Color(1.12, 1.08, 1.0), 2 if far else 4,
				0.0 if far else 0.35, r.randf_range(-1.6, 1.6), u, 1.0)
	# this year's shoots: leaves by turns left and right, held out and arching
	for i in 8:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * 0.36
		var base := Vector3(cos(a) * d, -0.05, sin(a) * d)
		var h := r.randf_range(0.55, 1.35)
		var tip := base + Vector3(cos(a) * 0.05 + r.randf_range(-0.05, 0.05), h, sin(a) * 0.05 + r.randf_range(-0.05, 0.05))
		var g0 := Color(0.115, 0.205, 0.055)
		var g1 := Color(0.17, 0.29, 0.085)
		_cane(st, [base, base.lerp(tip, 0.5), tip], 0.0062, 0.0030, g0, g1, 0 if far else 3, 0.0, h * 0.4)
		var turn := r.randf() * TAU
		var leaves := (2 if far else 3) + int(h * (1.6 if far else 3.2))
		for l in leaves:
			var u := lerpf(0.30, 1.0, (l + 0.5) / leaves)
			var la := turn + l * PI + r.randf_range(-0.35, 0.35)
			var len := lerpf(0.42, 0.26, u) * r.randf_range(0.85, 1.15)
			var blue := r.randf()
			_arc(st, base.lerp(tip, u), Vector3(cos(la), lerpf(0.7, 1.5, u), sin(la)), len, 0.0125, r.randf_range(1.0, 2.0),
				Color(0.085, 0.165, 0.055).lerp(Color(0.10, 0.19, 0.045), blue), Color(0.17, 0.29, 0.105).lerp(Color(0.25, 0.34, 0.09), blue), 2 if far else 4,
				0.0 if far else 0.30, r.randf_range(-0.7, 0.7), u * h * 0.4, minf(1.0, 0.3 + h * 0.5))
	return _keep(key, st)

## Reedmace: flat sword leaves in a fan, last year's brown spikes, one of them bursting into fluff.
static func cattail(far := false) -> ArrayMesh:
	var key := "cattail%s" % far
	if _cache.has(key):
		return _cache[key]
	var st := _st()
	var r := _rng(410)
	for i in 13:
		var a := r.randf() * TAU
		var tilt := r.randf_range(0.03, 0.24)
		var h := r.randf_range(0.95, 1.65)
		var g := r.randf()
		var dead := i > 10
		var c0 := STRAW0 if dead else Color(0.105, 0.185, 0.085)
		var c1 := STRAW1 if dead else Color(0.15, 0.25, 0.115).lerp(Color(0.25, 0.33, 0.12), g)
		_arc(st, Vector3(cos(a) * 0.05, -0.05, sin(a) * 0.05), Vector3(cos(a) * tilt, 1.0, sin(a) * tilt), h, 0.0135, r.randf_range(0.15, 0.6) * (2.2 if dead else 1.0),
			c0, c1, 3 if far else 6, 0.0 if far else 0.22, r.randf_range(-1.4, 1.4), 0.0, 1.0, 5.0)
	for i in 4:
		var a := r.randf() * TAU
		var base := Vector3(cos(a) * 0.09, -0.05, sin(a) * 0.09)
		var h := r.randf_range(1.15, 1.6)
		var top := base + Vector3(r.randf_range(-0.09, 0.09), h, r.randf_range(-0.09, 0.09))
		var d := (top - base).normalized()
		_cane(st, [base, base.lerp(top, 0.5), top], 0.0055, 0.0036, Color(0.27, 0.25, 0.12), Color(0.36, 0.30, 0.15), 0 if far else 4)
		var brown := Color(0.135, 0.062, 0.028)
		var seg := 4 if far else 9
		var prof := [[-0.004, 0.004], [0.004, 0.0125], [0.02, 0.0155], [0.09, 0.0165], [0.150, 0.0155], [0.168, 0.0115], [0.174, 0.003]]
		if i == 0:
			# this one is letting go of its down
			prof = [[-0.004, 0.004], [0.004, 0.0125], [0.05, 0.0155], [0.085, 0.0165], [0.105, 0.0215], [0.140, 0.0235], [0.168, 0.0150], [0.178, 0.003]]
		_plump(st, top, d, prof, brown, Color(0.30, 0.215, 0.13) if i == 0 else brown * 1.15, seg, 1.0)
		if not far:
			_cane(st, [top + d * 0.172, top + d * 0.225, top + d * 0.275], 0.0026, 0.0010, Color(0.30, 0.24, 0.13), Color(0.40, 0.33, 0.19), 3, 1.0, 1.0)
	return _keep(key, st)

## Tufted sedge: a stool of old roots and leaf bases as thick as a thigh, green blades fountaining out
## of its top, and last year's hanging down round it to the water.
static func tussock(far := false) -> ArrayMesh:
	var key := "tussock%s" % far
	if _cache.has(key):
		return _cache[key]
	var st := _st()
	var r := _rng(523)
	# the stool, rough all round
	var top := 0.30
	var seg := 7 if far else 14
	var rings := 3 if far else 6
	var rows: Array = []
	for i in rings:
		var u := float(i) / (rings - 1)
		var row: Array = []
		for k in seg:
			var a := TAU * k / seg
			var rr := lerpf(0.135, 0.120, u) * (1.0 + 0.16 * sin(a * 3.0 + u * 4.0) + 0.11 * sin(a * 7.0 - u * 9.0)) * (1.0 if i < rings - 1 else 0.55)
			row.append(Vector3(cos(a) * rr, -0.12 + (top + 0.12) * u, sin(a) * rr))
		rows.append(row)
	for i in rings - 1:
		for k in seg:
			var k2 := (k + 1) % seg
			var q := [rows[i][k], rows[i][k2], rows[i + 1][k2], rows[i + 1][k]]
			var n: Array = []
			var c: Array = []
			for v: Vector3 in q:
				n.append(Vector3(v.x, 0.02, v.z).normalized())
				var dark := lerpf(0.55, 1.0, smoothstep(-0.05, top, v.y)) * (0.8 + 0.4 * absf(sin(v.x * 97.0 + v.z * 61.0)))
				c.append(Color(0.070 * dark, 0.052 * dark, 0.033 * dark, 0.0))
			_tri(st, [q[0], q[1], q[2]], [n[0], n[1], n[2]], [c[0], c[1], c[2]])
			_tri(st, [q[0], q[2], q[3]], [n[0], n[2], n[3]], [c[0], c[2], c[3]])
	var wide := 1.7 if far else 1.0
	# last year's leaves
	for i in (24 if far else 96):
		var a := r.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a))
		var tone := r.randf()
		var col := Color(0.34, 0.255, 0.14).lerp(Color(0.55, 0.45, 0.28), tone)
		var u := r.randf()
		# the older they are the lower they sit and the closer they hang
		_arc(st, o * lerpf(0.05, 0.125, u) + Vector3(0, top - 0.16 * u * u, 0), o * lerpf(1.0, 0.55, u) + Vector3(r.randf_range(-0.35, 0.35), lerpf(1.3, 0.15, u), r.randf_range(-0.35, 0.35)), lerpf(0.60, 0.30, u) * r.randf_range(0.8, 1.15), 0.0056 * wide,
			lerpf(3.4, 7.0, u) * r.randf_range(0.8, 1.2), col * lerpf(0.8, 0.45, u), col * lerpf(1.0, 0.62, u), 3 if far else 5, 0.0, r.randf_range(-0.9, 0.9), 0.0, 0.25)
	# this year's
	for i in (26 if far else 78):
		var a := r.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a))
		var u := sqrt(r.randf())
		var tone := r.randf()
		_arc(st, o * 0.11 * u + Vector3(0, top - 0.03, 0), Vector3(o.x * u * 0.75 + r.randf_range(-0.12, 0.12), 1.0, o.z * u * 0.75 + r.randf_range(-0.12, 0.12)), r.randf_range(0.42, 0.78), 0.0056 * wide,
			r.randf_range(1.0, 3.0), Color(0.075, 0.135, 0.03), Color(0.19, 0.30, 0.07).lerp(Color(0.32, 0.38, 0.11), tone), 3 if far else 5, 0.0, r.randf_range(-0.8, 0.8), 0.0, 0.7)
	# its flowers: thin stalks with a black-brown ear, over the leaves
	if not far:
		for i in 6:
			var a := r.randf() * TAU
			var o := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.05, 0.22)
			var base := Vector3(o.x * 0.3, top, o.z * 0.3)
			var tip := base + Vector3(o.x, r.randf_range(0.50, 0.68), o.z)
			_cane(st, [base, base.lerp(tip, 0.55) + Vector3(0, 0.03, 0), tip], 0.0022, 0.0016, Color(0.12, 0.19, 0.05), Color(0.17, 0.22, 0.07), 3, 0.0, 0.7)
			_plump(st, tip, (tip - base).normalized(), [[-0.002, 0.0015], [0.010, 0.0046], [0.026, 0.0050], [0.040, 0.0012]], Color(0.05, 0.035, 0.022), Color(0.16, 0.12, 0.06), 5, 0.7)
	return _keep(key, st)

## A raft of water-lily leaves: notched, a little dished, veined from the middle, red at the rim.
## Variant 1 has a white flower and a bud, 0 the yellow one that stands above the water.
static func lily(variant := 0, far := false) -> ArrayMesh:
	var key := "lily%d%s" % [variant, far]
	if _cache.has(key):
		return _cache[key]
	var st := _st()
	var r := _rng(612 + variant)
	var spots: Array = []
	for i in 40:
		var a := r.randf() * TAU
		var p := Vector2(cos(a), sin(a)) * sqrt(r.randf()) * 0.62
		var size := r.randf_range(0.085, 0.165)
		var ok := true
		for s: Array in spots:
			ok = ok and (s[0] as Vector2).distance_to(p) > (float(s[1]) + size) * 0.86
		if ok:
			spots.append([p, size])
		if spots.size() >= 10:
			break
	for i in spots.size():
		var c := Vector3(spots[i][0].x, 0.004 + i * 0.0012, spots[i][0].y)
		var size: float = spots[i][1]
		var notch := r.randf() * TAU
		var col := Color(0.055, 0.125, 0.028).lerp(Color(0.115, 0.185, 0.045), r.randf())
		if r.randf() < 0.15:
			col = Color(0.20, 0.16, 0.05)
		var seg := 10 if far else 24
		var lift := r.randf_range(0.0, 0.012)
		var la := r.randf() * TAU
		for s in seg:
			var t0 := notch + 0.16 + (TAU - 0.32) * float(s) / seg
			var t1 := notch + 0.16 + (TAU - 0.32) * float(s + 1) / seg
			var edge: Array = []
			for t: float in [t0, t1]:
				# the lobes by the notch are rounded off
				var near := minf(t - notch, TAU - (t - notch))
				var rad := size * (1.0 - 0.13 * exp(-(near - 0.16) * 5.0)) * (1.0 + 0.012 * sin(t * 11.0))
				edge.append([c + Vector3(cos(t) * rad, 0.003 + lift * maxf(0.0, cos(t - la)), sin(t) * rad), c + Vector3(cos(t) * rad * 0.80, 0.0005, sin(t) * rad * 0.80)])
			var vein := 1.0 if s % 3 != 0 else 1.45
			var ca := col * vein * 1.15
			var cb := col * (1.0 if s % 3 != 0 else 1.18)
			var rim := col.lerp(Color(0.19, 0.075, 0.03), 0.45)
			for q: Color in [ca, cb, rim]:
				q.a = 0.0
			ca.a = 0.0
			cb.a = 0.0
			rim.a = 0.0
			var tilt0 := Vector3(-cos(t0) * 0.10, 1.0, -sin(t0) * 0.10).normalized()
			var tilt1 := Vector3(-cos(t1) * 0.10, 1.0, -sin(t1) * 0.10).normalized()
			_tri(st, [c, edge[0][1], edge[1][1]], [Vector3.UP, Vector3.UP, Vector3.UP], [ca, cb, cb])
			_tri(st, [edge[0][1], edge[0][0], edge[1][0]], [Vector3.UP, tilt0, tilt1], [cb, rim, rim])
			_tri(st, [edge[0][1], edge[1][0], edge[1][1]], [Vector3.UP, tilt1, Vector3.UP], [cb, rim, cb])
	if variant == 1:
		var f := Vector3(spots[0][0].x, 0.0, spots[0][0].y) + Vector3(spots[0][1] + 0.05, 0.020, 0.02)
		for ring in (2 if far else 4):
			var n: int = [9, 8, 7, 5][ring]
			for k in n:
				var a := TAU * k / n + ring * 0.37
				var up: float = [0.18, 0.55, 1.05, 1.9][ring]
				_arc(st, f + Vector3(cos(a), 0, sin(a)) * 0.008, Vector3(cos(a), up, sin(a)), 0.066 - ring * 0.008, 0.0150 - ring * 0.0018, -0.7,
					Color(0.80, 0.80, 0.74), Color(0.92, 0.91, 0.90) if ring > 0 else Color(0.86, 0.78, 0.78), 2 if far else 3, 0.0 if far else 0.45, 0.0, 0.0, 0.0, 3.0)
		_plump(st, f, Vector3.UP, [[0.004, 0.013], [0.016, 0.014], [0.024, 0.008], [0.027, 0.001]], Color(0.75, 0.48, 0.05), Color(0.90, 0.66, 0.12), 5 if far else 9, 0.0)
		var b := f + Vector3(-0.16, -0.012, 0.19)
		_plump(st, b, Vector3(0.15, 1, 0).normalized(), [[0.0, 0.004], [0.010, 0.014], [0.026, 0.016], [0.045, 0.008], [0.055, 0.001]], Color(0.11, 0.17, 0.05), Color(0.62, 0.64, 0.50), 5 if far else 8, 0.0)
	else:
		var f := Vector3(spots[0][0].x, 0.0, spots[0][0].y) + Vector3(0.02, 0.0, spots[0][1] + 0.04)
		var tip := f + Vector3(0.02, 0.075, 0.01)
		_cane(st, [f - Vector3(0, 0.03, 0), tip], 0.0045, 0.0036, Color(0.09, 0.15, 0.04), Color(0.13, 0.19, 0.05), 0 if far else 5, 0.0, 0.0)
		for k in 5:
			var a := TAU * k / 5.0
			_arc(st, tip, Vector3(cos(a), 0.85, sin(a)), 0.033, 0.0165, -3.4, Color(0.55, 0.42, 0.04), Color(0.90, 0.66, 0.05), 2 if far else 4, 0.0 if far else 0.5, 0.0, 0.0, 0.0, 4.0)
		_plump(st, tip, Vector3.UP, [[0.0, 0.006], [0.012, 0.009], [0.019, 0.011], [0.021, 0.001]], Color(0.42, 0.42, 0.06), Color(0.72, 0.62, 0.12), 5 if far else 8, 0.0)
	return _keep(key, st)
