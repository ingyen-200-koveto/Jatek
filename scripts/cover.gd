class_name Cover
extends RefCounted
## What grows and lies on the ground: the sward, tussocks, flowering grass, clover and daisies,
## woodland flowers, moss, last autumn's leaves and twigs.
##
## Everything is built as square patches of plants that fit together on a plain grid. The patches know
## nothing about the place; the shader (cover.gdshaderinc) reads what may stand where from maps of the
## land made here, so grass thins out blade by blade along a path instead of stopping at a line, and
## goes down where somebody has walked.
##
## In the meshes: UV2 = the plant's root in the patch; COLOR.a = its number for how crowded a place has
## to be (0 stands nearly everywhere); UV.y = how far up the plant (0..1) plus a whole number 0..63 for
## how early it drops out with distance; UV.x = half the blade's width in metres, 0 for solid parts.

const V_STEPS := 64.0

static var _cache := {}

# --- building patches ------------------------------------------------------------------------

class Patch:
	const ARC := 12         # steps an arc is worked out in
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var low := 0            # for seeing from further off: 1 plain shapes, 2 the simplest that still read
	var most := 1.0         # leave out the plants numbered above this for distance: they are gone by then
	# the plant being built
	var root := Vector2.ZERO
	var num := 0.0          # crowding number
	var step := 0.0         # distance number, 0..63 whole
	var off := false

	func plant(at: Vector2, crowd: float, dist: float) -> void:
		root = at
		num = clampf(crowd, 0.0, 1.0)
		step = floorf(clampf(dist, 0.0, 0.999) * Cover.V_STEPS)
		off = dist > most

	func point(p: Vector3, nr: Vector3, side: Vector3, col: Color, half: float, k: float) -> int:
		v.push_back(p)
		n.push_back(nr)
		t.push_back(side.x)
		t.push_back(side.y)
		t.push_back(side.z)
		t.push_back(1.0)
		c.push_back(Color(col.r, col.g, col.b, num))
		uv.push_back(Vector2(half, step + clampf(k, 0.0, 1.0) * 0.98))
		uv2.push_back(root)
		return v.size() - 1

	func tri(a: int, b: int, d: int) -> void:
		# the front face is on the side the normals point to
		if (v[d] - v[a]).cross(v[b] - v[a]).dot(n[a] + n[b] + n[d]) < 0.0:
			idx.append_array(PackedInt32Array([a, d, b]))
		else:
			idx.append_array(PackedInt32Array([a, b, d]))

	## A blade: an arc of a given length that starts leaning `lean` radians from upright towards yaw and
	## bends `droop` radians more on the way to the tip. `from` lets it start up on another stem.
	## However few bends it is drawn with, its tip is where the arc ends: a plain one stands in for a fine
	## one without a jump.
	func blade(yaw: float, length: float, half: float, lean: float, droop: float, c0: Color, c1: Color, segs := 3,
			twist := 0.0, from := Vector3.INF, even := false) -> Vector3:
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var flat := Vector3.UP.cross(out)
		var p := Vector3(root.x, 0.0, root.y) if from == Vector3.INF else from
		if off:
			return p
		if low > 0:
			segs = mini(segs, 1 if even or (low == 2 and length < 0.2) else 2)
		var prev := -1
		var done := 0
		for i in segs + 1:
			var k := float(i) / segs
			while done < ARC * i / segs:
				var km := (done + 0.5) / ARC
				var tm := minf(lean + droop * km * km, 2.3)
				p += (Vector3.UP * cos(tm) + out * sin(tm)) * (length / ARC)
				done += 1
			var kd := k if segs > 1 else 0.5
			var th := minf(lean + droop * kd * kd, 2.3)
			var dir := Vector3.UP * cos(th) + out * sin(th)
			var side := flat.rotated(dir, twist * k) if twist != 0.0 else flat
			var nr := dir.cross(side)
			var w := half if even else half * (1.0 - pow(k, 2.4)) * (0.72 + 0.28 * minf(1.0, k * 4.0))
			var col := c0.lerp(c1, sqrt(k))
			if i == segs and not even:
				var tip := point(p, nr, side, col, 0.0, k)
				idx.append_array(PackedInt32Array([prev, prev + 1, tip]))
			else:
				var a := point(p, nr, side, col, -w, k)
				point(p, nr, side, col, w, k)
				if i > 0:
					idx.append_array(PackedInt32Array([prev, prev + 1, a + 1, prev, a + 1, a]))
				prev = a
		return p

	## A small solid leaf as a strip with a fold down the middle: `prof` lists half widths (metres) at
	## even steps along it; `cup` lifts its edges, `droop` bends it down along its length (radians).
	func leaf(from: Vector3, dir: Vector3, length: float, prof: Array, droop: float, cup: float, c0: Color, c1: Color,
			k0 := 0.5, mid := Color(0, 0, 0, 0), wave := 0.0) -> void:
		if off:
			return
		var flat := dir.cross(Vector3.UP)
		flat = flat.normalized() if flat.length() > 0.001 else Vector3.RIGHT
		if low > 0:
			# a kite: base, widest place, tip
			var dn := dir.normalized()
			var up2 := flat.cross(dn)
			if up2.y < 0.0:
				up2 = -up2
			var wide := 0.0
			for q in prof:
				wide = maxf(wide, q)
			if low == 2 and prof.size() < 5:
				# a leaflet or a petal: broad at the end
				var m3 := from + dn * length * 0.85 - Vector3(0, droop * length * 0.3, 0)
				tri(point(from, up2, flat, c0, 0.0, k0), point(m3 - flat * wide, up2, flat, c1, 0.0, 0.9), point(m3 + flat * wide, up2, flat, c1, 0.0, 0.9))
				return
			var m2 := from + dn * length * 0.55 - Vector3(0, droop * length * 0.12, 0)
			var e2 := from + dn * length * 0.97 - Vector3(0, droop * length * 0.4, 0)
			var i0 := point(from, up2, flat, c0, 0.0, k0)
			var i1 := point(m2 - flat * wide, up2, flat, c1, 0.0, 0.8)
			var i2 := point(m2 + flat * wide, up2, flat, c1, 0.0, 0.8)
			var i3 := point(e2, up2, flat, c1, 0.0, 1.0)
			tri(i0, i1, i2)
			tri(i1, i3, i2)
			return
		var axis := flat
		var p := from
		var d := dir.normalized()
		var steps := prof.size() - 1
		var prev := -1
		for i in steps + 1:
			var k := float(i) / steps
			if i > 0:
				d = d.rotated(axis, -droop / steps)
				p += d * (length / steps)
			var up := flat.cross(d)
			if up.y < 0.0 and absf(d.y) < 0.95:
				up = -up
			var w: float = prof[i]
			var lift := up * w * cup + up * (wave * sin(k * 17.0 + from.x * 90.0) * w)
			var col := c0.lerp(c1, k)
			var cm := col if mid.a == 0.0 else col.lerp(mid, mid.a)
			var ka := lerpf(k0, 1.0, k)
			var a := point(p - flat * w + lift, (up + flat * cup * 0.8).normalized(), d, col, 0.0, ka)
			point(p, up, d, cm, 0.0, ka)
			point(p + flat * w + lift, (up - flat * cup * 0.8).normalized(), d, col, 0.0, ka)
			if i > 0:
				tri(prev, prev + 1, a)
				tri(prev + 1, a + 1, a)
				tri(prev + 1, prev + 2, a + 1)
				tri(prev + 2, a + 2, a + 1)
			prev = a

	## A round or egg-shaped part: seed heads, flower hearts, moss cushions, acorns.
	func dome(at: Vector3, r: Vector3, col_top: Color, col_low: Color, seg := 7, rings := 4, lowest := -1.0, axis := Vector3.UP, bumps := 0.0) -> void:
		if off:
			return
		if low == 2 and r.y > r.x * 0.7 and r.x < 0.02:
			# too small to be more than a dot: a scrap that turns to whoever looks
			var up3 := axis.normalized()
			var fl := up3.cross(Vector3.FORWARD if absf(up3.z) < 0.9 else Vector3.RIGHT).normalized()
			var lo := at - up3 * r.y * 0.9
			var hi := at + up3 * r.y * 0.9
			var nn := fl.cross(up3)
			var q0 := point(lo, nn, fl, col_low, -r.x * 0.8, 1.0)
			point(lo, nn, fl, col_low, r.x * 0.8, 1.0)
			point(hi, nn, fl, col_top, r.x * 0.8, 1.0)
			point(hi, nn, fl, col_top, -r.x * 0.8, 1.0)
			idx.append_array(PackedInt32Array([q0, q0 + 1, q0 + 2, q0, q0 + 2, q0 + 3]))
			return
		if low > 0:
			seg = 4
			rings = 2 if lowest < -0.3 else 1
		var q := Quaternion(Vector3.UP, axis.normalized()) if absf(axis.normalized().y) < 0.9999 else Quaternion.IDENTITY
		var first := v.size()
		var a0 := asin(lowest)
		for j in rings + 1:
			var a := lerpf(a0, PI * 0.5, float(j) / rings)
			for i in seg:
				var b := TAU * i / seg
				var dirv := Vector3(cos(a) * cos(b), sin(a), cos(a) * sin(b))
				var bump := 1.0 + bumps * sin(b * 3.0 + at.x * 60.0) * cos(a * 5.0 + at.z * 40.0)
				var nr := (Vector3(dirv.x / r.x, dirv.y / r.y, dirv.z / r.z)).normalized()
				point(at + q * (dirv * r * bump), q * nr, Vector3.RIGHT, col_low.lerp(col_top, float(j) / rings), 0.0, 1.0)
		for j in rings:
			for i in seg:
				var a1 := first + j * seg + i
				var b1 := first + j * seg + (i + 1) % seg
				if j < rings - 1:
					tri(a1, b1, a1 + seg)
					tri(b1, b1 + seg, a1 + seg)
				else:
					tri(a1, b1, a1 + seg)

	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TANGENT] = t
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r

# --- grass -----------------------------------------------------------------------------------

const ROOT_G := Color(0.055, 0.1, 0.022)
const FRESH := [Color(0.22, 0.4, 0.065), Color(0.3, 0.46, 0.09), Color(0.165, 0.35, 0.075), Color(0.37, 0.48, 0.13)]
const STRAW := Color(0.46, 0.37, 0.18)

## Short, dense meadow grass, 1 m square: little fans of blades over a thatch of last year's straw.
## level 1: the same patch with only the blades that are still drawn further off, with fewer bends.
static func sward(kind: int, level: int, k: float) -> ArrayMesh:
	var far := level > 0
	var key := "sward%d%d%.2f" % [kind, level, k]
	if _cache.has(key):
		return _cache[key]
	var r := _rng(100 + kind)
	var p := Patch.new()
	var cells := 12
	for j in cells:
		for i in cells:
			var at := Vector2((i + r.randf()) / cells - 0.5, (j + r.randf()) / cells - 0.5)
			var yaw0 := r.randf() * TAU
			var tone: Color = FRESH[r.randi() % FRESH.size()]
			for b in 4:
				var crowd := r.randf()
				var dist := r.randf()
				var yaw := yaw0 + b * 1.7 + r.randf_range(-0.6, 0.6)
				var length := r.randf_range(0.06, 0.145)
				var half := r.randf_range(0.0021, 0.0038)
				var lean := r.randf_range(0.1, 0.75)
				var droop := r.randf_range(0.2, 1.2)
				var twist := r.randf_range(-0.9, 0.9)
				var straw := r.randf() < 0.13
				var tip := tone.lerp(FRESH[r.randi() % FRESH.size()], 0.5)
				var off := Vector2(r.randf_range(-0.012, 0.012), r.randf_range(-0.012, 0.012))
				if crowd > k or (far and dist > 0.5):
					continue
				p.plant(at + off, crowd / k, dist)
				if straw:
					p.blade(yaw, length * 1.35, half * 0.8, lean * 0.6 + 0.95, 0.35, STRAW * 0.45, STRAW, 1)
				else:
					p.blade(yaw, length, half, lean, droop, ROOT_G, tip, 1 if far else (3 if length > 0.1 else 2), twist)
	# short young blades that fill the gaps, only close to the eye
	for i in 400:
		var at := Vector2(r.randf_range(-0.5, 0.5), r.randf_range(-0.5, 0.5))
		var crowd := r.randf()
		var tone: Color = FRESH[r.randi() % FRESH.size()] * r.randf_range(0.7, 0.95)
		var length := r.randf_range(0.03, 0.075)
		var half := r.randf_range(0.0024, 0.004)
		var yaw := r.randf() * TAU
		var lean := r.randf_range(0.2, 1.0)
		var droop := r.randf_range(0.2, 0.9)
		if far or crowd > k:
			continue
		p.plant(at, crowd / k, r.randf_range(0.52, 0.99))
		p.blade(yaw, length, half, lean, droop, ROOT_G, tone, 1)
	var m := p.mesh()
	_cache[key] = m
	return m

## Taller tussocks and loose long blades, 2 m square.
static func tussocks(kind: int, level: int, k: float) -> ArrayMesh:
	var most: float = [1.0, 0.5, 0.29][level]
	var key := "tuss%d%d%.2f" % [kind, level, k]
	if _cache.has(key):
		return _cache[key]
	var r := _rng(200 + kind)
	var p := Patch.new()
	var nx := 7
	for j in nx:
		for i in nx:
			var at := Vector2((i + r.randf()) / nx * 2.0 - 1.0, (j + r.randf()) / nx * 2.0 - 1.0)
			var crowd := r.randf()
			var sort := r.randf()
			var blades := r.randi_range(13, 24)
			var rad := r.randf_range(0.015, 0.05)
			var tall := r.randf_range(0.17, 0.33)
			var tone: Color = FRESH[r.randi() % FRESH.size()]
			var half := r.randf_range(0.0024, 0.0036)
			var stiff := r.randf_range(0.7, 1.3)
			if sort < 0.22:
				# cocksfoot: broad, blue-green, folded
				half = r.randf_range(0.0042, 0.0058)
				tone = Color(0.17, 0.34, 0.12)
			elif sort < 0.4:
				# fescue: a stiff pincushion of threads
				blades = int(blades * 1.5)
				half = 0.0014
				tall *= 0.7
				tone = Color(0.26, 0.38, 0.17)
			for b in blades:
				var yaw := TAU * b / blades + r.randf_range(-0.5, 0.5)
				var out := pow(r.randf(), 0.7)
				var length := tall * r.randf_range(0.6, 1.12) * (1.0 - 0.2 * out)
				var lean := 0.08 + 0.55 * out + r.randf_range(0.0, 0.2)
				var droop := r.randf_range(0.35, 1.5) / stiff
				var twist := r.randf_range(-1.1, 1.1)
				var dist := r.randf()
				var dry := r.randf()
				if dist > k or dist / k > most:
					continue
				var tip := tone.lerp(FRESH[(b + kind) % FRESH.size()], 0.35)
				if dry < 0.1:
					tip = STRAW
				elif dry < 0.22:
					tip = tip.lerp(STRAW, 0.45)
				p.plant(at + Vector2(cos(yaw), sin(yaw)) * rad * out, crowd * 0.95 + 0.05 * dist, dist / k)
				p.blade(yaw, length, half * r.randf_range(0.8, 1.15), lean, droop, ROOT_G, tip, [4 if length > 0.21 else 3, 2, 1][level], twist)
	# single long blades in between
	for i in 110:
		var at2 := Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1))
		var crowd2 := r.randf()
		var dist2 := r.randf()
		var yaw2 := r.randf() * TAU
		var len2 := r.randf_range(0.1, 0.22)
		var tone2: Color = FRESH[r.randi() % FRESH.size()]
		var lean2 := r.randf_range(0.1, 0.5)
		var droop2 := r.randf_range(0.4, 1.4)
		if dist2 > k or dist2 / k > most:
			continue
		p.plant(at2, crowd2, dist2 / k)
		p.blade(yaw2, len2, 0.0027, lean2, droop2, ROOT_G, tone2, [3, 2, 1][level], 0.6)
	var m := p.mesh()
	_cache[key] = m
	return m

## Grass in flower by the ditch and along the wood, 2 m square: foxtail, cocksfoot and brome.
static func stems(kind: int, level: int, k: float) -> ArrayMesh:
	var key := "stem%d%d%.2f" % [kind, level, k]
	if _cache.has(key):
		return _cache[key]
	var r := _rng(300 + kind)
	var p := Patch.new()
	p.low = level
	p.most = 0.5 if level > 1 else 1.0
	for i in 22:
		var at := Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1))
		var crowd := r.randf()
		var dist := r.randf()
		var sort := r.randi() % 3
		var h := r.randf_range(0.42, 0.72)
		p.plant(at, crowd, dist)
		var green: Color = FRESH[r.randi() % FRESH.size()] * 0.9
		for b in 4:
			p.blade(r.randf() * TAU, r.randf_range(0.26, 0.5), r.randf_range(0.0032, 0.0048), r.randf_range(0.1, 0.4),
				r.randf_range(0.6, 1.7), ROOT_G, green.lerp(STRAW, r.randf() * 0.3), 4, r.randf_range(-1.0, 1.0))
		for s in r.randi_range(1, 3):
			var yaw := r.randf() * TAU
			var lean := r.randf_range(0.03, 0.2)
			var hs := h * r.randf_range(0.75, 1.1)
			var bend := r.randf_range(0.1, 0.35) if sort != 2 else r.randf_range(0.6, 1.0)
			var top := p.blade(yaw, hs, 0.0011, lean, bend, green * 0.8, green.lerp(STRAW, 0.45), 4, 0.0, Vector3.INF, true)
			var out := Vector3(cos(yaw), 0, sin(yaw))
			var th := lean + bend
			var ax := Vector3.UP * cos(th) + out * sin(th)
			if sort == 0:
				# meadow foxtail: one soft, thick spike with a purple bloom
				p.dome(top + ax * 0.03, Vector3(0.0052, 0.036, 0.0052), Color(0.42, 0.4, 0.24), Color(0.26, 0.3, 0.15), 6, 4, -1.0, ax)
			elif sort == 1:
				# cocksfoot: tight clusters on short side stems
				for q in 6:
					var side := Vector3(cos(q * 2.4), 0.5, sin(q * 2.4)).normalized() * (0.024 - q * 0.003)
					var at3 := top - ax * (0.055 - q * 0.013) + side
					p.dome(at3, Vector3(0.0052, 0.0095, 0.0052), Color(0.45, 0.42, 0.25), Color(0.28, 0.33, 0.16), 4, 3, -1.0, (ax + side * 12.0).normalized())
			else:
				# brome: spikelets hanging on threads
				for q in 5:
					var a := q * 1.26 + yaw
					var tip := p.blade(a, 0.055 + 0.008 * q, 0.0006, 0.7, 1.4, green.lerp(STRAW, 0.5), green.lerp(STRAW, 0.6), 2, 0.0, top - ax * (0.07 - 0.015 * q), true)
					p.dome(tip - Vector3(0, 0.01, 0), Vector3(0.0032, 0.0115, 0.0032), Color(0.45, 0.4, 0.22), Color(0.4, 0.38, 0.22), 4, 3)
	var m := p.mesh()
	_cache[key] = m
	return m

# --- herbs -----------------------------------------------------------------------------------

const CLOVER := Color(0.075, 0.235, 0.04)
const PALE := Color(0.3, 0.46, 0.2, 0.42)

# three heart-shaped leaflets on a thin stalk
static func _trefoil(p: Patch, r: RandomNumberGenerator, h: float, size: float, col: Color, mark: Color) -> void:
	var yaw := r.randf() * TAU
	var top := p.blade(yaw, h, 0.0008, r.randf_range(0.05, 0.4), r.randf_range(0.0, 0.5), Color(0.1, 0.2, 0.05), Color(0.2, 0.34, 0.1), 2, 0.0, Vector3.INF, true)
	var tilt := r.randf_range(0.0, 0.35)
	for q in 3:
		var a := yaw + q * TAU / 3.0
		var d := Vector3(cos(a), tilt * cos(a - yaw) + 0.12, sin(a)).normalized()
		var c := col * r.randf_range(0.88, 1.14)
		p.leaf(top, d, size, [0.0006, size * 0.3, size * 0.48, size * 0.4], 0.35, 0.28, c * 0.85, c, 0.9, mark)

static func _clover(p: Patch, r: RandomNumberGenerator, at: Vector2, rad: float, leaves: int, crowd: float) -> void:
	for i in leaves:
		var a := r.randf() * TAU
		var d := sqrt(r.randf())
		p.plant(at + Vector2(cos(a), sin(a)) * d * rad, crowd + 0.25 * d * d, r.randf())
		_trefoil(p, r, r.randf_range(0.035, 0.085) * (1.1 - 0.4 * d), r.randf_range(0.014, 0.021), CLOVER, PALE)
	for i in 3:
		var a := r.randf() * TAU
		p.plant(at + Vector2(cos(a), sin(a)) * rad * r.randf() * 0.7, crowd + 0.05, r.randf() * 0.6)
		var top := p.blade(a, r.randf_range(0.08, 0.12), 0.0011, 0.08, 0.2, Color(0.12, 0.24, 0.06), Color(0.24, 0.38, 0.12), 3, 0.0, Vector3.INF, true)
		p.dome(top, Vector3(0.0105, 0.0095, 0.0105), Color(0.85, 0.82, 0.74), Color(0.66, 0.5, 0.44), 8, 4, -0.6, Vector3.UP, 0.1)

static func _daisy(p: Patch, r: RandomNumberGenerator, at: Vector2, crowd: float) -> void:
	p.plant(at, crowd, r.randf() * 0.5)
	for i in 7:
		var a := TAU * i / 7.0 + r.randf_range(-0.3, 0.3)
		var l := r.randf_range(0.024, 0.036)
		p.leaf(Vector3(at.x, 0.003, at.y), Vector3(cos(a), 0.35, sin(a)).normalized(), l, [0.0016, 0.0026, 0.0068, 0.0072, 0.002], 0.55, 0.15,
			Color(0.08, 0.2, 0.04), Color(0.13, 0.29, 0.06), 0.1)
	for f in r.randi_range(1, 3):
		var yaw := r.randf() * TAU
		var top := p.blade(yaw, r.randf_range(0.055, 0.095), 0.0011, r.randf_range(0.03, 0.3), r.randf_range(0.0, 0.3), Color(0.12, 0.26, 0.06), Color(0.22, 0.36, 0.1), 3, 0.0, Vector3.INF, true)
		var ax := (Vector3.UP + Vector3(cos(yaw), 0, sin(yaw)) * r.randf_range(0.0, 0.5)).normalized()
		_ray_flower(p, top, ax, 17, 0.0115, 0.0016, Color(0.84, 0.82, 0.8), Color(0.86, 0.72, 0.74), Color(0.85, 0.5, 0.03), 0.0042, r.randf_range(0.1, 0.5))

# petals in a ring round a small dome; `up` closes the ring (1 = petals straight along the axis)
static func _ray_flower(p: Patch, at: Vector3, ax: Vector3, petals: int, length: float, half: float, col: Color, tip: Color, heart: Color, heart_r: float, up: float) -> void:
	if p.off:
		return
	if p.low > 0:
		petals = 6 if p.low == 1 else 3
		half = length * (0.5 if p.low == 1 else 0.8)
	var u := ax.cross(Vector3.FORWARD if absf(ax.z) < 0.9 else Vector3.RIGHT).normalized()
	var w := ax.cross(u)
	for i in petals:
		var a := TAU * i / petals
		var d := (u * cos(a) + w * sin(a)) * (1.0 - up * 0.6) + ax * up
		d = d.normalized()
		var side := ax.cross(d).normalized()
		var nr := d.cross(side)
		if nr.dot(ax) < 0.0:
			nr = -nr
		var b := at + (u * cos(a) + w * sin(a)) * heart_r * 0.7
		var e := b + d * length
		var m := b + d * length * 0.6 + ax * length * 0.06
		var i0 := p.point(b, nr, side, col * 0.9, 0.0, 1.0)
		var i1 := p.point(m - side * half, nr, side, col, 0.0, 1.0)
		var i2 := p.point(m + side * half, nr, side, col, 0.0, 1.0)
		var i3 := p.point(e, nr, side, tip, 0.0, 1.0)
		p.tri(i0, i1, i2)
		p.tri(i1, i3, i2)
	if p.low < 2:
		p.dome(at, Vector3(heart_r, heart_r * 0.7, heart_r), heart, heart * 0.7, 7, 3, 0.0, ax)

static func _plantain(p: Patch, r: RandomNumberGenerator, at: Vector2, crowd: float) -> void:
	p.plant(at, crowd, r.randf() * 0.4)
	var n := r.randi_range(6, 9)
	for i in n:
		var a := TAU * i / n + r.randf_range(-0.25, 0.25)
		var l := r.randf_range(0.07, 0.125)
		var w := l * r.randf_range(0.17, 0.24)
		var c := Color(0.1, 0.25, 0.05) * r.randf_range(0.85, 1.2)
		p.leaf(Vector3(at.x, 0.004, at.y), Vector3(cos(a), r.randf_range(0.35, 0.8), sin(a)).normalized(), l,
			[0.0022, 0.003, w * 0.7, w, w * 0.86, w * 0.4, 0.0006], r.randf_range(0.6, 1.1), 0.22, c * 0.7, c, 0.1, Color(0.26, 0.4, 0.13, 0.5), 0.12)
	for i in r.randi_range(0, 3):
		var yaw := r.randf() * TAU
		var top := p.blade(yaw, r.randf_range(0.12, 0.2), 0.0012, r.randf_range(0.05, 0.3), 0.15, Color(0.14, 0.24, 0.07), Color(0.24, 0.32, 0.12), 3, 0.0, Vector3.INF, true)
		p.dome(top, Vector3(0.0036, 0.02, 0.0036), Color(0.3, 0.27, 0.14), Color(0.22, 0.2, 0.1), 6, 5)

static func _buttercup(p: Patch, r: RandomNumberGenerator, at: Vector2, crowd: float) -> void:
	p.plant(at, crowd, r.randf() * 0.5)
	for i in 9:
		p.blade(r.randf() * TAU, r.randf_range(0.05, 0.12), 0.0032, r.randf_range(0.4, 1.0), 0.5, ROOT_G, Color(0.14, 0.31, 0.06), 3)
	for i in r.randi_range(2, 3):
		var yaw := r.randf() * TAU
		var top := p.blade(yaw, r.randf_range(0.15, 0.26), 0.0012, r.randf_range(0.03, 0.25), 0.25, Color(0.12, 0.24, 0.05), Color(0.2, 0.34, 0.08), 4, 0.0, Vector3.INF, true)
		var c := Color(0.82, 0.54, 0.012)
		for q in 5:
			var a := TAU * q / 5.0 + yaw
			p.leaf(top, Vector3(cos(a), 0.75, sin(a)).normalized(), 0.0125, [0.002, 0.0062, 0.0074, 0.004], 0.35, 0.2, c * 0.75, c, 0.95)
		p.dome(top + Vector3(0, 0.003, 0), Vector3(0.0035, 0.003, 0.0035), Color(0.75, 0.6, 0.1), Color(0.45, 0.5, 0.1), 6, 3)

static func _dandelion(p: Patch, r: RandomNumberGenerator, at: Vector2, crowd: float, clock: bool) -> void:
	p.plant(at, crowd, r.randf() * 0.4)
	var n := r.randi_range(7, 10)
	for i in n:
		var a := TAU * i / n + r.randf_range(-0.3, 0.3)
		var l := r.randf_range(0.075, 0.13)
		var w := l * 0.15
		var c := Color(0.1, 0.27, 0.05) * r.randf_range(0.8, 1.2)
		# teeth pointing back towards the root
		p.leaf(Vector3(at.x, 0.004, at.y), Vector3(cos(a), r.randf_range(0.25, 0.65), sin(a)).normalized(), l,
			[0.0016, w * 0.55, w * 0.2, w * 0.8, w * 0.3, w * 1.0, w * 0.42, w * 1.15, w * 0.75, 0.0006], r.randf_range(0.5, 1.0), 0.15,
			c * 0.7, c, 0.1, Color(0.27, 0.33, 0.13, 0.35))
	for i in (1 if clock else r.randi_range(1, 3)):
		var yaw := r.randf() * TAU
		var h := r.randf_range(0.13, 0.2) if clock else r.randf_range(0.06, 0.13)
		var top := p.blade(yaw, h, 0.0017, r.randf_range(0.02, 0.2), r.randf_range(0.0, 0.25), Color(0.26, 0.22, 0.13), Color(0.3, 0.42, 0.14), 4, 0.0, Vector3.INF, true)
		if clock:
			p.dome(top, Vector3(0.0036, 0.0036, 0.0036), Color(0.4, 0.33, 0.2), Color(0.3, 0.25, 0.15), 6, 4)
			for q in 54:
				# seeds evenly round a ball, each with its little parasol
				var y := 1.0 - (q + 0.5) * 2.0 / 54.0
				var b := q * 2.39996
				var d := Vector3(cos(b) * sqrt(1.0 - y * y), y, sin(b) * sqrt(1.0 - y * y))
				var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
				var w2 := d.cross(u)
				var e := top + d * 0.0165
				var white := Color(0.72, 0.72, 0.7)
				for s in 5:
					var a1 := TAU * s / 5.0
					var a2 := a1 + 0.42
					var i0 := p.point(e, d, u, white * 0.7, 0.0, 1.0)
					var i1 := p.point(e + (u * cos(a1) + w2 * sin(a1)) * 0.0062 + d * 0.0035, d, u, white, 0.0, 1.0)
					var i2 := p.point(e + (u * cos(a2) + w2 * sin(a2)) * 0.0062 + d * 0.0035, d, u, white, 0.0, 1.0)
					p.tri(i0, i1, i2)
		else:
			var ax := (Vector3.UP + Vector3(cos(yaw), 0, sin(yaw)) * r.randf_range(0.0, 0.35)).normalized()
			var yel := Color(0.78, 0.44, 0.008)
			p.dome(top - ax * 0.0035, Vector3(0.0058, 0.0062, 0.0058), Color(0.16, 0.28, 0.07), Color(0.13, 0.24, 0.06), 7, 4, -1.0, ax)
			_ray_flower(p, top, ax, 21, 0.0165, 0.0019, yel * 0.92, yel, yel * 0.85, 0.0052, 0.12)
			_ray_flower(p, top + ax * 0.0018, ax, 16, 0.0122, 0.0018, yel, Color(0.84, 0.52, 0.02), yel * 0.8, 0.0045, 0.42)
			_ray_flower(p, top + ax * 0.003, ax, 10, 0.0075, 0.0016, yel * 0.9, yel, Color(0.62, 0.32, 0.008), 0.003, 0.8)

## Clover, daisies, dandelions, plantain and buttercups of a grazed meadow, 2 m square.
static func herbs(kind: int, level: int, k: float) -> ArrayMesh:
	var key := "herb%d%d%.2f" % [kind, level, k]
	if _cache.has(key):
		return _cache[key]
	var r := _rng(400 + kind)
	var p := Patch.new()
	p.low = level
	p.most = 0.5 if level > 1 else 1.0
	_clover(p, r, Vector2(r.randf_range(-0.6, 0.6), r.randf_range(-0.6, 0.6)), r.randf_range(0.26, 0.4), int(42 * k), 0.12)
	_clover(p, r, Vector2(r.randf_range(-0.9, 0.9), r.randf_range(-0.9, 0.9)), r.randf_range(0.14, 0.24), int(20 * k), 0.5)
	for i in 3:
		_plantain(p, r, Vector2(r.randf_range(-0.9, 0.9), r.randf_range(-0.9, 0.9)), 0.2 + 0.25 * i)
	for g in 2:
		var c := Vector2(r.randf_range(-0.8, 0.8), r.randf_range(-0.8, 0.8))
		for i in r.randi_range(3, 5):
			_daisy(p, r, c + Vector2(r.randf_range(-0.16, 0.16), r.randf_range(-0.16, 0.16)), 0.1 + 0.4 * g + 0.05 * i)
	for i in 3:
		_dandelion(p, r, Vector2(r.randf_range(-0.95, 0.95), r.randf_range(-0.95, 0.95)), 0.15 + 0.25 * i, i == 1)
	for i in 2:
		_buttercup(p, r, Vector2(r.randf_range(-0.9, 0.9), r.randf_range(-0.9, 0.9)), 0.3 + 0.4 * i)
	var m := p.mesh()
	_cache[key] = m
	return m

static func _anemone(p: Patch, r: RandomNumberGenerator, at: Vector2, crowd: float) -> void:
	p.plant(at, crowd, r.randf() * 0.6)
	var yaw := r.randf() * TAU
	var h := r.randf_range(0.075, 0.12)
	var mid := p.blade(yaw, h * 0.62, 0.0012, 0.1, 0.1, Color(0.16, 0.14, 0.06), Color(0.22, 0.24, 0.1), 2, 0.0, Vector3.INF, true)
	var green := Color(0.1, 0.27, 0.06) * r.randf_range(0.9, 1.15)
	for q in 3:
		# each leaf is cut into three toothed fingers
		for f in 3:
			var a := yaw + q * TAU / 3.0 + (f - 1) * 0.5
			var l := 0.034 if f == 1 else 0.027
			p.leaf(mid, Vector3(cos(a), 0.28, sin(a)).normalized(), l, [0.001, 0.0045, 0.0062, 0.0006], 0.7, 0.2, green * 0.8, green, 0.6)
	var top := p.blade(yaw, h * 0.42, 0.001, 0.15, 0.6, Color(0.24, 0.26, 0.12), Color(0.34, 0.3, 0.2), 3, 0.0, mid, true)
	for q in 6:
		var a := TAU * q / 6.0
		p.leaf(top, Vector3(cos(a), 0.3 + 0.12 * (q % 2), sin(a)).normalized(), 0.0165, [0.0024, 0.0056, 0.0062, 0.0012], 0.25, 0.22,
			Color(0.72, 0.7, 0.72), Color(0.88, 0.87, 0.88), 0.95)
	p.dome(top + Vector3(0, 0.002, 0), Vector3(0.0036, 0.0036, 0.0036), Color(0.8, 0.7, 0.2), Color(0.5, 0.55, 0.15), 6, 3)

static func _violet(p: Patch, r: RandomNumberGenerator, at: Vector2, crowd: float) -> void:
	p.plant(at, crowd, r.randf() * 0.6)
	for i in 6:
		var a := TAU * i / 6.0 + r.randf_range(-0.3, 0.3)
		var top := p.blade(a, r.randf_range(0.03, 0.05), 0.001, 0.5, 0.4, Color(0.1, 0.18, 0.05), Color(0.16, 0.28, 0.08), 2, 0.0, Vector3.INF, true)
		var l := r.randf_range(0.024, 0.034)
		var c := Color(0.075, 0.21, 0.05) * r.randf_range(0.85, 1.2)
		p.leaf(top, Vector3(cos(a), 0.25, sin(a)).normalized(), l, [0.004, l * 0.46, l * 0.42, l * 0.2, 0.0006], 0.6, 0.3, c * 0.85, c, 0.7)
	for i in r.randi_range(1, 3):
		var yaw := r.randf() * TAU
		var top := p.blade(yaw, r.randf_range(0.055, 0.075), 0.0009, 0.15, 0.9, Color(0.14, 0.2, 0.07), Color(0.24, 0.24, 0.14), 3, 0.0, Vector3.INF, true)
		var c := Color(0.2, 0.085, 0.42)
		for q in 5:
			var a := TAU * q / 5.0 + yaw
			p.leaf(top, (Vector3(cos(yaw), 0, sin(yaw)) * 0.45 + Vector3(cos(a), sin(a) * 0.7, sin(a))).normalized(), 0.0088, [0.0016, 0.0036, 0.0034, 0.001], 0.2, 0.1, Color(0.42, 0.34, 0.55), c, 0.95)

# star moss: low cushions, each a dark mound under a coat of tiny green spikes
static func _moss(p: Patch, r: RandomNumberGenerator, at: Vector2, rad: float, crowd: float) -> void:
	var late := r.randf() * 0.45
	for i in r.randi_range(3, 5):
		var a := r.randf() * TAU
		var d := rad * sqrt(r.randf()) * 0.8
		var s := rad * r.randf_range(0.4, 0.75)
		var tall := s * r.randf_range(0.28, 0.42)
		var c := Color(0.1, 0.16, 0.03).lerp(Color(0.17, 0.21, 0.045), r.randf())
		var mid := Vector2(at.x + cos(a) * d, at.y + sin(a) * d)
		p.plant(at, crowd, late)
		p.dome(Vector3(mid.x, -0.004, mid.y), Vector3(s, tall, s), c * 0.55, c * 0.25, 9, 3, 0.0, Vector3.UP, 0.12)
		for q in int(1500.0 * s):
			var b := r.randf() * TAU
			var e := sqrt(r.randf()) * 0.97
			p.plant(at, crowd, late if q % 4 == 0 else r.randf_range(0.51, 0.9))
			var from := Vector3(mid.x + cos(b) * e * s, tall * sqrt(1.0 - e * e) - 0.005, mid.y + sin(b) * e * s)
			p.blade(b + r.randf_range(-0.9, 0.9), r.randf_range(0.009, 0.017), 0.0016, 0.25 + e * 0.8, 0.5, c * 0.7, c * r.randf_range(1.3, 2.0), 2, 0.0, from)

## The forest floor in April, 2 m square: wood anemones, violets, wood sorrel, moss.
static func woodland(kind: int, level: int, k: float) -> ArrayMesh:
	var key := "wood%d%d%.2f" % [kind, level, k]
	if _cache.has(key):
		return _cache[key]
	var r := _rng(500 + kind)
	var p := Patch.new()
	p.low = level
	p.most = 0.5 if level > 1 else 1.0
	for g in 2:
		var c := Vector2(r.randf_range(-0.8, 0.8), r.randf_range(-0.8, 0.8))
		for i in int(r.randi_range(9, 14) * k):
			var a := r.randf() * TAU
			_anemone(p, r, c + Vector2(cos(a), sin(a)) * sqrt(r.randf()) * 0.3, 0.12 + 0.45 * g + 0.02 * i)
	var vc := Vector2(r.randf_range(-0.8, 0.8), r.randf_range(-0.8, 0.8))
	for i in int(6 * k):
		_violet(p, r, vc + Vector2(r.randf_range(-0.16, 0.16), r.randf_range(-0.16, 0.16)), 0.28 + 0.05 * i)
	var sc := Vector2(r.randf_range(-0.8, 0.8), r.randf_range(-0.8, 0.8))
	for i in int(34 * k):
		var a := r.randf() * TAU
		var d := sqrt(r.randf())
		p.plant(sc + Vector2(cos(a), sin(a)) * d * 0.28, 0.35 + 0.25 * d, r.randf())
		_trefoil(p, r, r.randf_range(0.03, 0.06), r.randf_range(0.013, 0.018), Color(0.2, 0.4, 0.07), Color(0, 0, 0, 0))
	for i in 3:
		_moss(p, r, Vector2(r.randf_range(-0.9, 0.9), r.randf_range(-0.9, 0.9)), r.randf_range(0.06, 0.13), 0.1 + 0.3 * i)
	var m := p.mesh()
	_cache[key] = m
	return m

# --- fallen leaves ---------------------------------------------------------------------------

const DEAD := [Color(0.19, 0.105, 0.05), Color(0.25, 0.15, 0.07), Color(0.145, 0.078, 0.04), Color(0.31, 0.215, 0.115),
	Color(0.1, 0.062, 0.038), Color(0.21, 0.17, 0.11), Color(0.25, 0.125, 0.055), Color(0.2, 0.18, 0.14)]

# half width of a leaf (share of its length) at u, 0 = stalk, 1 = tip
static func _outline(sort: int, u: float) -> float:
	match sort:
		0:  # beech
			return 0.3 * sin(PI * pow(u, 0.8))
		1:  # oak: round lobes
			var w := 0.35 * sin(PI * pow(u, 0.72) * 0.96 + 0.06)
			return w * (0.56 + 0.44 * pow(absf(cos(PI * u * 4.5)), 0.6))
		2:  # hornbeam
			return 0.265 * sin(PI * pow(u, 0.75))
		_:  # poplar: nearly a triangle
			return 0.46 * pow(u, 0.34) * pow(1.0 - u, 0.82) * 2.05

static func _dead_leaf(p: Patch, r: RandomNumberGenerator, at: Vector2, sort: int, size: float, far: bool) -> void:
	var yaw := r.randf() * TAU
	var along := Vector3(cos(yaw), 0, sin(yaw))
	var flat := Vector3(-sin(yaw), 0, cos(yaw))
	var arch := r.randf_range(-0.25, 0.9)
	var cup := r.randf_range(-0.2, 1.1)
	var roll := r.randf_range(-0.35, 0.35)
	var pitch := r.randf_range(-0.15, 0.3)
	var wave := r.randf_range(0.0, 0.035)
	var ph := r.randf() * TAU
	var col: Color = DEAD[r.randi() % DEAD.size()] * r.randf_range(0.8, 1.2)
	var steps: int = 3 if far else (14 if sort == 1 else 6)
	var pts := PackedVector3Array()
	var low := INF
	for i in steps + 1:
		var u := float(i) / steps
		var w := _outline(sort, u) * size if not far else (0.3 * size if i in [1, 2] else 0.0)
		var y := arch * size * 0.16 * sin(PI * u) + pitch * (u - 0.3) * size * 0.6
		for q in [-1.0, 0.0, 1.0]:
			var e: float = q
			var yy := y + absf(e) * cup * w * w / size * 1.5 + e * roll * w + absf(e) * wave * size * sin(u * 13.0 + ph + e)
			var pt := Vector3(at.x, yy, at.y) + along * (u - 0.45) * size + flat * e * w
			low = minf(low, yy)
			pts.push_back(pt)
	# normals from the neighbours
	var first := p.v.size()
	for i in steps + 1:
		for q in 3:
			var a := pts[maxi(i - 1, 0) * 3 + q]
			var b := pts[mini(i + 1, steps) * 3 + q]
			var l := pts[i * 3 + maxi(q - 1, 0)]
			var rr := pts[i * 3 + mini(q + 1, 2)]
			var nr := (b - a).cross(rr - l)
			if nr.y > 0.0:
				nr = nr
			else:
				nr = -nr
			nr = nr.normalized() if nr.length() > 1e-9 else Vector3.UP
			var pt := pts[i * 3 + q]
			pt.y += 0.002 - low
			p.v.push_back(pt)
			p.n.push_back(nr)
			p.t.append_array(PackedFloat32Array([along.x, along.y, along.z, 1.0]))
			p.c.push_back(Color(col.r, col.g, col.b, p.num) if q == 1 else Color(col.r * 0.86, col.g * 0.84, col.b * 0.84, p.num))
			p.uv.push_back(Vector2(p.step + float(i) / steps * 0.98, float(q - 1)))
			p.uv2.push_back(p.root)
	for i in steps:
		var a := first + i * 3
		p.tri(a, a + 1, a + 3)
		p.tri(a + 1, a + 4, a + 3)
		p.tri(a + 1, a + 2, a + 4)
		p.tri(a + 2, a + 5, a + 4)
	if not far:
		# the stalk
		var s0 := pts[1]
		s0.y += 0.002 - low
		_rod(p, s0, s0 - along * size * 0.2 + Vector3(0, r.randf_range(-0.1, 0.25) * size * 0.2, 0) + flat * size * r.randf_range(-0.05, 0.05), 0.0009, 0.0007, col * 0.7, 3)

# a thin stick from a to b; UV keeps the leaf veins off it
static func _rod(p: Patch, a: Vector3, b: Vector3, ra: float, rb: float, col: Color, seg := 5) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := d.cross(u)
	var first := p.v.size()
	for e in 2:
		for i in seg:
			var ang := TAU * i / seg
			var o := u * cos(ang) + w * sin(ang)
			p.v.push_back((a if e == 0 else b) + o * (ra if e == 0 else rb))
			p.n.push_back(o)
			p.t.append_array(PackedFloat32Array([d.x, d.y, d.z, 1.0]))
			p.c.push_back(Color(col.r, col.g, col.b, p.num))
			p.uv.push_back(Vector2(p.step, 0.8))
			p.uv2.push_back(p.root)
	for i in seg:
		var i0 := first + i
		var i1 := first + (i + 1) % seg
		p.tri(i0, i1, i0 + seg)
		p.tri(i1, i1 + seg, i0 + seg)

## Dead leaves, twigs, acorns and beech husks, 1 m square.
static func litter(kind: int, level: int) -> ArrayMesh:
	var far := level > 0                   # plain leaves without stalks, no twigs
	var key := "litter%d%d" % [kind, level]
	if _cache.has(key):
		return _cache[key]
	var r := _rng(600 + kind)
	var p := Patch.new()
	for i in 30:
		var at := Vector2(r.randf_range(-0.5, 0.5), r.randf_range(-0.5, 0.5))
		var sort: int = [0, 0, 0, 1, 1, 1, 2, 2, 3][r.randi() % 9]
		var size := r.randf_range(0.052, 0.088) * (1.2 if sort == 1 else 1.0)
		var crowd := (i + r.randf()) / 30.0
		var dist := r.randf()
		var rr := _rng(r.randi())
		if level > 1 and dist > 0.5:
			continue
		p.plant(at, crowd, dist)
		_dead_leaf(p, rr, at, sort, size, far)
	p.low = level
	if level < 2:
		for i in 3:
			var at := Vector2(r.randf_range(-0.5, 0.5), r.randf_range(-0.5, 0.5))
			p.plant(at, 0.15 + 0.3 * i, r.randf() * 0.5)
			var col := Color(0.12, 0.085, 0.055) * r.randf_range(0.7, 1.4)
			var yaw := r.randf() * TAU
			var a := Vector3(at.x, 0.006, at.y)
			var rad := r.randf_range(0.0018, 0.0042)
			for s in 3:
				yaw += r.randf_range(-0.45, 0.45)
				var b := a + Vector3(cos(yaw), r.randf_range(-0.02, 0.1), sin(yaw)) * r.randf_range(0.05, 0.1)
				_rod(p, a, b, rad * (1.0 - s * 0.22), rad * (0.78 - s * 0.22), col)
				if s == 1:
					var c := a + Vector3(cos(yaw + 0.9), 0.15, sin(yaw + 0.9)) * 0.045
					_rod(p, a, c, rad * 0.6, rad * 0.3, col, 4)
				a = b
		for i in 2:
			var at := Vector2(r.randf_range(-0.5, 0.5), r.randf_range(-0.5, 0.5))
			p.plant(at, 0.35 + 0.4 * i, 0.9)
			var yaw := r.randf() * TAU
			var ax := Vector3(cos(yaw), 0.15, sin(yaw)).normalized()
			var from := p.uv.size()
			p.dome(Vector3(at.x, 0.008, at.y), Vector3(0.0075, 0.0125, 0.0075), Color(0.3, 0.17, 0.06), Color(0.24, 0.15, 0.06), 8, 6, -1.0, ax)
			p.dome(Vector3(at.x, 0.008, at.y) - ax * 0.0055, Vector3(0.0088, 0.0075, 0.0088), Color(0.16, 0.12, 0.07), Color(0.13, 0.1, 0.06), 8, 4, -0.1, -ax, 0.06)
			for q in range(from, p.uv.size()):
				p.uv[q] = Vector2(p.step, 0.8)
	var m := p.mesh()
	_cache[key] = m
	return m

# --- laying it out ---------------------------------------------------------------------------

## The maps of the land the shaders read. mix: what the ground is made of at every terrain point;
## wet: puddle and deep mud there. Returns the field map as raw RGBA8 bytes.
static func _field(w: World) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(w._hw * w._hd * 4)
	var i := 0
	for j in w._hd:
		if j % 24 == 0:
			w._sub_step(0.5 * j / w._hd)
		var z := w.inner.position.y + j * World.STEP
		for q in w._hw:
			var m := w._mix_c[i]
			var wet := w._mix_w[i]
			var x := w.inner.position.x + q * World.STEP
			var sum := maxf(0.01, m.r + m.g + m.b + m.a)
			var g := m.g / sum
			var room := (1.0 - wet.x) * (1.0 - wet.y)
			var grass := 0.0
			if g > 0.12 and room > 0.02:
				grass = smoothstep(0.12, 0.72, g) * room * clampf(w._carpet_k(x, z), 0.0, 1.0)
			var tall := 0.0
			var flowers := 0.0
			if grass > 0.02:
				tall = clampf(w._tall_grass(x, z), 0.0, 1.0)
				flowers = 1.0 if w._flowers_ok(x, z) else 0.0
			var o := i * 4
			out[o] = int(grass * 255.0)
			out[o + 1] = int(tall * 255.0)
			out[o + 2] = int(clampf(m.b / sum * 1.3, 0.0, 1.0) * room * (1.0 - clampf(m.a, 0.0, 1.0)) * 255.0)
			out[o + 3] = int(flowers * 255.0)
			i += 1
	# leaves lie thick under each tree, wherever it stands
	for s in w._leaf_spots:
		var c: Vector2 = s[0]
		var r: float = s[1]
		var x0 := maxi(0, int((c.x - r - w.inner.position.x) / World.STEP))
		var x1 := mini(w._hw - 1, int((c.x + r - w.inner.position.x) / World.STEP) + 1)
		var y0 := maxi(0, int((c.y - r - w.inner.position.y) / World.STEP))
		var y1 := mini(w._hd - 1, int((c.y + r - w.inner.position.y) / World.STEP) + 1)
		for yy in range(y0, y1 + 1):
			for xx in range(x0, x1 + 1):
				var d := (w.inner.position + Vector2(xx, yy) * World.STEP).distance_to(c) / r
				if d < 1.0:
					var o := (yy * w._hw + xx) * 4 + 2
					var k := yy * w._hw + xx
					var room: float = (1.0 - w._mix_w[k].x) * (1.0 - w._mix_w[k].y) * (1.0 - clampf(w._mix_c[k].a, 0.0, 1.0))
					out[o] = maxi(out[o], int(255.0 * 0.5 * (1.0 - d * d) * room * float(s[2])))
	return out

## Room to grow in 0.25 m cells: nothing inside props, short grass under bushes and round rocks.
static func _tread(w: World) -> PackedByteArray:
	var nx := int(w.inner.size.x * 4.0)
	var nz := int(w.inner.size.y * 4.0)
	var out := PackedByteArray()
	out.resize(nx * nz * 4)
	out.fill(128)
	for i in nx * nz:
		out[i * 4] = 255
		out[i * 4 + 1] = 0
	for b in w._blockers:
		var c: Vector2 = ((b[0] as Vector2) - w.inner.position) * 4.0
		# grass grows right up to a stem, but keeps clear of the things people put there
		var r: float = float(b[1]) * 4.0 + 0.4 if not b[2] else minf(float(b[1]) * 1.1, 1.7)
		for y in range(maxi(0, int(c.y - r)), mini(nz, int(c.y + r) + 1)):
			for x in range(maxi(0, int(c.x - r)), mini(nx, int(c.x + r) + 1)):
				if Vector2(x + 0.5, y + 0.5).distance_to(c) < r:
					out[(y * nx + x) * 4] = 115
	if w._solid_w > 0:
		var ox := int(round((w.play.position.x - w.inner.position.x) * 4.0))
		var oz := int(round((w.play.position.y - w.inner.position.y) * 4.0))
		for i in w._solid.size():
			if w._solid[i] != 0:
				var x := i % w._solid_w + ox
				var z := i / w._solid_w + oz
				if x >= 0 and z >= 0 and x < nx and z < nz:
					out[(z * nx + x) * 4] = 0
	return out

## Covers the detailed ground of a map.
static func lay(w: World) -> void:
	var data := _field(w)
	var room := _tread(w)
	var nx := int(w.inner.size.x * 4.0)
	var nz := int(w.inner.size.y * 4.0)
	w.field_tex = ImageTexture.create_from_image(Image.create_from_data(w._hw, w._hd, false, Image.FORMAT_RGBA8, data))
	w.tread_img = Image.create_from_data(nx, nz, false, Image.FORMAT_RGBA8, room)
	w.tread_tex = ImageTexture.create_from_image(w.tread_img)
	var ht := ImageTexture.create_from_image(Image.create_from_data(w._hw, w._hd, false, Image.FORMAT_RF, w._heights.to_byte_array()))
	w.ground_mat().set_shader_parameter("tread", w.tread_tex)
	w.ground_mat().set_shader_parameter("org", w.inner.position)
	var reach := _reach()
	var mats := _mats(w, ht, reach)
	var layers := _layers()
	var area := w.inner.grow(-1.0)
	for li in layers.size():
		w._sub_step(0.6 + 0.4 * li / layers.size())
		_spread(w, data, li, layers[li], reach[li], mats[li], area if li in [1, 2, 4] else w.play.grow(4.0).intersection(area))

## How far each layer is seen (see `reach` in cover.gdshaderinc). A chunk changes to its simpler mesh
## only once its nearest corner is past the distance where the last of the extra plants has gone, so
## the change itself never shows.
static func _reach() -> Array:
	var vk := Game.view_k()
	var near := lerpf(0.75, 1.0, (vk - 0.5) * 2.0)
	return [Vector4(15.5 * near, 5.6, 3.8, 0.5), Vector4(38.0 * vk, 9.0, 6.0, 0.5), Vector4(42.0 * vk, 11.0, 8.0, 0.5),
		Vector4(23.0 * vk, 7.5, 5.0, 0.5), Vector4(23.0 * vk, 7.5, 5.0, 0.5), Vector4(23.0 * vk, 7.0, 4.5, 0.5)]

static func _mats(w: World, heights: Texture2D, reach: Array) -> Array:
	var mats: Array = []
	for i in 6:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/litter.gdshader" if i == 5 else "res://shaders/grass.gdshader")
		m.set_shader_parameter("field", w.field_tex)
		m.set_shader_parameter("tread", w.tread_tex)
		m.set_shader_parameter("heights", heights)
		m.set_shader_parameter("org", w.inner.position)
		m.set_shader_parameter("tint", w.litter_tint if i == 5 else w.grass_tint)
		if i < 5:
			m.set_shader_parameter("layer", i)
		m.set_shader_parameter("reach", reach[i])
		mats.append(m)
	return mats

## The six layers: [patch size, meshes by level and kind, field channel it needs, least of it (0..255)]
static func _layers() -> Array:
	var k := Game.grass_k()
	return [
		[1.0, _kinds(3, 2, func(v, l): return sward(v, l, k)), 0, 6],
		[2.0, _kinds(3, 3, func(v, l): return tussocks(v, l, k)), 0, 40],
		[2.0, _kinds(2, 3, func(v, l): return stems(v, l, k)), 1, 12],
		[2.0, _kinds(3, 3, func(v, l): return herbs(v, l, k)), 3, 20],
		[2.0, _kinds(3, 3, func(v, l): return woodland(v, l, k)), 2, 40],
		[1.0, _kinds(3, 3, func(v, l): return litter(v, l)), 2, 5],
	]

## From where to where each level of a layer is drawn, measured to the middle of its chunk. The sward's
## two change where the extra blades have gone, and so do the tussocks' first two; the others change to
## plain shapes as soon as nobody could tell, and to fewer and plainer ones where the extra ones have gone.
const PLAIN_FROM := [0.0, 0.0, 5.2, 4.2, 4.2, 3.8]
static func _ends(li: int, reach: Vector4) -> Array:
	var corner := CHUNK * 0.7072
	match li:
		0:
			return [reach.y + corner, reach.x + corner]
		1:
			return [reach.y + corner, lerpf(reach.x, reach.y, 0.29 / reach.w) + corner, reach.x + corner]
	return [PLAIN_FROM[li] + corner, reach.y + corner, reach.x + corner]

## The same for a land too big to be covered at once: every layer and level has just enough chunks for
## a window round the camera, and they move along with it. Nothing is worked out on the way: a chunk
## is one of a few ready arrangements of patches, and the shaders know what may stand where.
## `cells`: lowest and highest ground of each 4 m cell; `bits`: which layers have anything there.
class Stream:
	extends Node3D
	var rings: Array = []        # [half the window, its side, nodes, the cell each of them is at, layer bit, arrangements]
	var org := Vector2.ZERO
	var nx := 0
	var nz := 0
	var cells := PackedFloat32Array()
	var bits := PackedByteArray()
	var at := Vector2i(1 << 20, 0)

	func setup(w: World, heights: Texture2D, cell_y: PackedFloat32Array, cell_bits: PackedByteArray) -> void:
		org = w.inner.position
		nx = int(w.inner.size.x / Cover.CHUNK)
		nz = int(w.inner.size.y / Cover.CHUNK)
		cells = cell_y
		bits = cell_bits
		var reach := Cover._reach()
		var mats := Cover._mats(w, heights, reach)
		var layers := Cover._layers()
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for li in layers.size():
			var size: float = layers[li][0]
			var levels: Array = layers[li][1]
			var ends := Cover._ends(li, reach[li])
			var per := int(round(Cover.CHUNK / size))
			# four ways of turning the patches
			var turns: Array = []
			for t in 4:
				var buf := PackedFloat32Array()
				for j in per:
					for i in per:
						var q := r.randi() & 3
						var cs: float = [1.0, 0.0, -1.0, 0.0][q]
						var sn: float = [0.0, 1.0, 0.0, -1.0][q]
						buf.append_array(PackedFloat32Array([cs, 0, sn, (i + 0.5) * size - Cover.CHUNK * 0.5, 0, 1, 0, 0, -sn, 0, cs, (j + 0.5) * size - Cover.CHUNK * 0.5]))
				turns.append(buf)
			var from := 0.0
			for e in levels.size():
				Game.breathe()
				var ready: Array = []
				for mesh: Mesh in levels[e]:
					for buf: PackedFloat32Array in turns:
						var mm := MultiMesh.new()
						mm.transform_format = MultiMesh.TRANSFORM_3D
						mm.mesh = mesh
						mm.instance_count = per * per
						mm.buffer = buf
						ready.append(mm)
				var half := int(floor(float(ends[e]) / Cover.CHUNK + 0.5))
				var side := half * 2 + 1
				var nodes: Array = []
				var where: Array = []
				for i in side * side:
					var inst := MultiMeshInstance3D.new()
					inst.material_override = mats[li]
					inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					inst.visibility_range_begin = from
					inst.visibility_range_end = ends[e]
					inst.visible = false
					inst.set_meta("kind", "cover%d.%d" % [li, e])
					add_child(inst)
					nodes.append(inst)
					where.append(Vector2i(1 << 20, 0))
				rings.append([half, side, nodes, where, 1 << li, ready])
				from = ends[e]

	func follow(p: Vector3) -> void:
		var c := Vector2i(int(floor((p.x - org.x) / Cover.CHUNK)), int(floor((p.z - org.y) / Cover.CHUNK)))
		if c == at:
			return
		var d := (c - at).abs()
		for ring: Array in rings:
			var half: int = ring[0]
			var far: bool = d.x > half or d.y > half
			for z in range(c.y - half, c.y + half + 1):
				if far or absi(z - at.y) > half:
					for x in range(c.x - half, c.x + half + 1):
						_put(ring, x, z)
				elif c.x > at.x:
					for x in range(at.x + half + 1, c.x + half + 1):
						_put(ring, x, z)
				elif c.x < at.x:
					for x in range(c.x - half, at.x - half):
						_put(ring, x, z)
		at = c

	func _put(ring: Array, x: int, z: int) -> void:
		var side: int = ring[1]
		var i := posmod(x, side) + posmod(z, side) * side
		if ring[3][i] == Vector2i(x, z):
			return
		ring[3][i] = Vector2i(x, z)
		var n: MultiMeshInstance3D = ring[2][i]
		if x < 0 or z < 0 or x >= nx or z >= nz or bits[z * nx + x] & int(ring[4]) == 0:
			n.visible = false
			return
		var lo := cells[(z * nx + x) * 2]
		var up := cells[(z * nx + x) * 2 + 1] - lo
		var ready: Array = ring[5]
		n.multimesh = ready[((x * 73856093) ^ (z * 19349663) & 0x7fffffff) % ready.size()]
		n.position = Vector3(org.x + (x + 0.5) * Cover.CHUNK, lo, org.y + (z + 0.5) * Cover.CHUNK)
		n.custom_aabb = AABB(Vector3(-2.7, -0.2, -2.7), Vector3(5.4, up + 1.3, 5.4))
		n.visible = true

static func _kinds(kinds: int, levels: int, make: Callable) -> Array:
	var out: Array = []
	for l in levels:
		var row: Array = []
		for v in kinds:
			row.append(make.call(v, l))
		out.append(row)
	return out

const CHUNK := 4.0

static func _spread(w: World, data: PackedByteArray, id: int, l: Array, reach: Vector4, mat: ShaderMaterial, area: Rect2) -> void:
	var size: float = l[0]
	var levels: Array = l[1]
	var channel: int = l[2]
	var least: int = l[3]
	var per := int(round(CHUNK / size))
	var half := int(round(size / World.STEP))
	var ends := _ends(id, reach)
	for cz in range(int(floor(area.position.y / CHUNK)), int(ceil(area.end.y / CHUNK))):
		for cx in range(int(floor(area.position.x / CHUNK)), int(ceil(area.end.x / CHUNK))):
			var buf := PackedFloat32Array()
			var count := 0
			var h := hash(Vector2i(cx * 7 + id * 131, cz * 13))
			for j in per:
				for i in per:
					var x := cx * CHUNK + (i + 0.5) * size
					var z := cz * CHUNK + (j + 0.5) * size
					h = (h * 1103515245 + 12345) & 0x7fffffff
					if not area.has_point(Vector2(x, z)):
						continue
					# is there anything here at all?
					var ix := int((x - size * 0.5 - w.inner.position.x) / World.STEP)
					var iz := int((z - size * 0.5 - w.inner.position.y) / World.STEP)
					var most := 0
					for b in half + 1:
						for a in half + 1:
							var qx := clampi(ix + a, 0, w._hw - 1)
							var qz := clampi(iz + b, 0, w._hd - 1)
							most = maxi(most, data[(qz * w._hw + qx) * 4 + channel])
					if most < least and not (id == 5 and (h >> 20) & 3 == 0):
						continue
					var turn := (h >> 16) & 3
					var cs: float = [1.0, 0.0, -1.0, 0.0][turn]
					var sn: float = [0.0, 1.0, 0.0, -1.0][turn]
					buf.append_array(PackedFloat32Array([cs, 0, sn, x, 0, 1, 0, w.ground_y(x, z), -sn, 0, cs, z]))
					count += 1
			if count == 0:
				continue
			var kind: int = (h >> 8) % (levels[0] as Array).size()
			var from := 0.0
			for e in levels.size():
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = levels[e][kind]
				mm.instance_count = count
				mm.buffer = buf
				var inst := MultiMeshInstance3D.new()
				inst.multimesh = mm
				inst.material_override = mat
				inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				inst.extra_cull_margin = 0.6
				inst.visibility_range_begin = from
				inst.visibility_range_end = ends[e]
				w.add_child(inst)
				from = ends[e]
