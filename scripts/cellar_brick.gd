class_name CellarBrick
extends RefCounted
## The brickwork of the cellar after its plan (cellar_plan.gd): walls with their openings, a vault over every
## room, cross vaults on the cistern's columns, arches over whatever one walks through, ribs under the long
## vaults, and the steps down into the cistern's basin. Everything comes in pieces, one for each room, so that
## only the rooms one can look into are drawn.

const WALL := Color(0.50, 0.285, 0.195)
const UP := Color(0.47, 0.268, 0.185, 0.0)
const RING := 0.29                 # how deep the bricks on end round an arch are

## Four-cornered pieces on their way into a mesh.
class Heap:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var t := PackedFloat32Array()
	var idx := PackedInt32Array()

	## Corners, their normals and colours; for courses that follow a curve also texture coordinates (in metres) and
	## the directions these run in.
	func quad(p: Array, nn: Array, col: Array, at: Array, du := Vector3.RIGHT, dv := Vector3.UP) -> void:
		var k := v.size()
		for i in 4:
			v.append(p[i])
			n.append(nn[i])
			c.append(col[i])
			uv.append(at[i])
			t.append_array(PackedFloat32Array([du.x, du.y, du.z, 1.0 if (nn[i] as Vector3).cross(du).dot(dv) > 0.0 else -1.0]))
		var out: Vector3 = (nn[0] as Vector3) + nn[1] + nn[2] + nn[3]
		for f: Array in [[0, 1, 2], [0, 2, 3]]:
			var a: Vector3 = p[f[0]]
			if ((p[f[2]] as Vector3) - a).cross((p[f[1]] as Vector3) - a).dot(out) < 0.0:
				idx.append_array(PackedInt32Array([k + f[0], k + f[2], k + f[1]]))
			else:
				idx.append_array(PackedInt32Array([k + f[0], k + f[1], k + f[2]]))

	func mesh() -> ArrayMesh:
		var out := ArrayMesh.new()
		if v.is_empty():
			return out
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TANGENT] = t
		arr[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return out

	func add(o: Heap) -> void:
		var k := v.size()
		v.append_array(o.v)
		n.append_array(o.n)
		c.append_array(o.c)
		uv.append_array(o.uv)
		t.append_array(o.t)
		for i in o.idx:
			idx.append(i + k)

	func faces() -> PackedVector3Array:
		var out := PackedVector3Array()
		for i in idx:
			out.append(v[i])
		return out

const FLAT_UV := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]

var walls := {}                    # which part of the cellar -> the bricks (or stones) of its walls
var laid := {}                     # ... those laid round a curve
var level := {}                    # ... and level ones over arches
var pieces: Array = []             # every stretch of wall: [from, to, where it faces, its room, which door it is over (-1: none)]
var rib: Heap                      # the arch from one of the cistern's columns to the next, round the origin across z
var rib_level: Heap

func _init() -> void:
	_walls()
	_vaults()
	_arches()

static func heap(d: Dictionary, k: Variant) -> Heap:
	if not d.has(k):
		d[k] = Heap.new()
	return d[k]

## Which part of the cellar a place in this room belongs to: a room, or a third of the long bottle way.
static func part(room: int, z: float) -> int:
	if room == CellarPlan.BOTTLES:
		return 100 + clampi(int((11.2 - z) / 11.6), 0, 2)
	return 101 - 1 if room == CellarPlan.WAY else room

# --- walls -----------------------------------------------------------------------------------------------

## Takes the stretch lo..hi out of a list of stretches [from, to, mark], or marks it.
static func _less(cuts: Array, lo: float, hi: float, mark := -2) -> Array:
	var out: Array = []
	for c: Array in cuts:
		var a: float = c[0]
		var b: float = c[1]
		if hi <= a + 0.001 or lo >= b - 0.001 or c[2] >= 0:
			out.append(c)
			continue
		if lo > a + 0.001:
			out.append([a, lo, c[2]])
		if mark > -2:
			out.append([maxf(a, lo), minf(b, hi), mark])
		if hi < b - 0.001:
			out.append([hi, b, c[2]])
	return out

func _walls() -> void:
	var opens: Array = CellarPlan.MOUTHS.duplicate()
	opens.append(CellarPlan.STAIRS)
	for q: Array in CellarPlan.ROOMS:
		opens.append(q[0])
	for x: float in CellarPlan.ARCADE:
		opens.append(CellarPlan.arcade(x))
	var steps := CellarPlan.ROOMS.size()
	for i in steps + 1:
		var r: Rect2 = CellarPlan.STAIRS if i == steps else CellarPlan.ROOMS[i][0]
		var run: int = 3 if i == steps else CellarPlan.ROOMS[i][3]
		for side in 4:
			var along_x := side < 2
			var at: float = [r.position.y, r.end.y, r.position.x, r.end.x][side]
			var face := 1.0 if side % 2 == 0 else -1.0
			var behind := at - face * 0.03
			var cuts: Array = [[r.position.x, r.end.x, -1] if along_x else [r.position.y, r.end.y, -1]]
			for q: Rect2 in opens:
				if along_x and behind > q.position.y and behind < q.end.y:
					cuts = _less(cuts, q.position.x, q.end.x)
				elif not along_x and behind > q.position.x and behind < q.end.x:
					cuts = _less(cuts, q.position.y, q.end.y)
			for k in CellarPlan.DOORS.size():
				var q: Array = CellarPlan.DOORS[k]
				var dr: Rect2 = q[0]
				if (q[1] == 1) != along_x:
					continue
				var mid := dr.get_center()
				var h: float = CellarPlan.HALF[q[2]] + (0.03 if q[2] < 2 else 0.0)
				if along_x and behind > dr.position.y and behind < dr.end.y:
					cuts = _less(cuts, mid.x - h, mid.x + h, k)
				elif not along_x and behind > dr.position.x and behind < dr.end.x:
					cuts = _less(cuts, mid.y - h, mid.y + h, k)
			var nrm := Vector3(0, 0, face) if along_x else Vector3(face, 0, 0)
			# where the roof is not level along this wall, short pieces follow it
			var bent := run >= 2 or (run == 0) != along_x
			for c: Array in cuts:
				var step := 0.11 if c[2] >= 0 else (0.25 if bent else 1.0)
				var n := maxi(1, int(ceil((float(c[1]) - float(c[0])) / step)))
				for k in n:
					var a: float = lerpf(c[0], c[1], float(k) / n)
					var b: float = lerpf(c[0], c[1], float(k + 1) / n)
					_wall(Vector2(a, at) if along_x else Vector2(at, a), Vector2(b, at) if along_x else Vector2(at, b), nrm, i, c[2])

## How much water comes out of the wall here (0..1).
static func seep(p: Vector2, room: int) -> float:
	var s := smoothstep(4.5, 2.0, p.distance_to(Vector2(7.2, -8.75)))
	if room == CellarPlan.CISTERN or room == CellarPlan.DRAIN:
		s = maxf(s, 0.8)
	elif room == CellarPlan.BOTTLES:
		s = maxf(s, smoothstep(-14.0, -22.0, p.y) * 0.6)
	return s

func _wall(a: Vector2, b: Vector2, nrm: Vector3, room: int, over: int) -> void:
	pieces.append([a, b, Vector2(nrm.x, nrm.z), room, over])
	var h := heap(walls, part(room, a.y))
	var wet := seep((a + b) * 0.5, room)
	var p: Array = []
	var col: Array = []
	for q: Vector2 in [a, b]:
		p.append(Vector3(q.x, -1.3 if room == CellarPlan.DRAIN else -0.3, q.y))
	for q: Vector2 in [b, a]:
		p.append(Vector3(q.x, CellarPlan.roof(q.x, q.y) + 0.08, q.y))
	if over >= 0:
		# from behind the stones of its arch
		p[0].y = over_door(over, a)
		p[1].y = over_door(over, b)
	for q: Vector3 in p:
		var c := WALL
		c.a = wet * clampf(1.0 - q.y / 1.2, 0.0, 1.0)
		col.append(c)
	h.quad(p, [nrm, nrm, nrm, nrm], col, FLAT_UV)

## The lower edge of the wall over a doorway: along the middle of its arch.
static func over_door(k: int, p: Vector2) -> float:
	var q: Array = CellarPlan.DOORS[k]
	var mid: Vector2 = (q[0] as Rect2).get_center()
	var u := absf(p.x - mid.x) if q[1] == 1 else absf(p.y - mid.y)
	if q[2] < 2:
		return 0.959 + sqrt(maxf(0.0, 1.064 * 1.064 - u * u))      # (HALF, CROWN and RAD in pince.py)
	var half: float = CellarPlan.HALF[2]
	var foot: float = CellarPlan.SPRING_AT[2]
	return foot + (float(CellarPlan.CROWN[2]) - foot) * sqrt(maxf(0.0, 1.0 - pow(minf(u / half, 1.0), 2.0))) + 0.10

# --- vaults ----------------------------------------------------------------------------------------------

func _vaults() -> void:
	var corner := Rect2(-13.9, 9.4, 1.8, 1.8)
	for i in CellarPlan.ROOMS.size():
		var room: Array = CellarPlan.ROOMS[i]
		var rr: Rect2 = room[0]
		match i:
			CellarPlan.GALLERY:
				_vault(heap(laid, i), room, rr.position.y - 0.03, 7.35)
			CellarPlan.WAY:
				_vault(heap(laid, part(i, 0.0)), room, corner.end.x, rr.end.x + 0.03)
			CellarPlan.BOTTLES:
				var z := corner.position.y
				for k in 3:
					var to := maxf(11.2 - 11.6 * (k + 1), rr.position.y - 0.03)
					_vault(heap(laid, 100 + k), room, to, z)
					z = to
			CellarPlan.CISTERN:
				for b in 16:
					_cross(heap(laid, i), Rect2(rr.position + Vector2(b % 4, b / 4) * CellarPlan.BAY, Vector2.ONE * CellarPlan.BAY), room[1], room[2])
			_:
				if room[3] == 0:
					_vault(heap(laid, i), room, rr.position.x - 0.03, rr.end.x + 0.03)
				else:
					_vault(heap(laid, i), room, rr.position.y - 0.03, rr.end.y + 0.03)
	# where the bottle way turns
	var r: Array = CellarPlan.ROOMS[CellarPlan.WAY]
	_cross(heap(laid, 100), corner, r[1], r[2])
	# over the steps
	var h := heap(laid, CellarPlan.ROOMS.size())
	var w := CellarPlan.STAIRS.size.x * 0.5 + 0.05
	var rise := CellarPlan.STEP_H / CellarPlan.STEP_D
	var foot := CellarPlan.STAIRS.position.y + 0.4
	var end := CellarPlan.STAIRS.end.y - 1.1
	var high := 2.35 + (end - foot) * rise
	var line := [Vector2(13.2, 2.35), Vector2(foot, 2.35), Vector2(end, high)]
	var s := 0.0
	for i in 2:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var d := (b - a).normalized()
		var n := Vector3(0, -d.x, d.y)
		var l := a.distance_to(b)
		_quad(h, [Vector3(-w, a.y, a.x), Vector3(w, a.y, a.x), Vector3(w, b.y, b.x), Vector3(-w, b.y, b.x)], [n, n, n, n],
			[Vector2(-w, s), Vector2(w, s), Vector2(w, s + l), Vector2(-w, s + l)], Vector3.RIGHT, Vector3(0, d.y, d.x))
		s += l
	var back := Vector3(0, 0, 1)
	_quad(heap(level, CellarPlan.ROOMS.size()), [Vector3(-w, high, end), Vector3(w, high, end), Vector3(w, high + 0.9, end), Vector3(-w, high + 0.9, end)], [back, back, back, back])

static func _quad(h: Heap, p: Array, n: Array, uv := FLAT_UV, du := Vector3.RIGHT, dv := Vector3.UP) -> void:
	h.quad(p, n, [UP, UP, UP, UP], uv, du, dv)

## A barrel over a room, its courses along it, between two places along it.
static func _vault(h: Heap, room: Array, from: float, to: float) -> void:
	var rr: Rect2 = room[0]
	var along_x: bool = room[3] == 0
	var half := (rr.size.y if along_x else rr.size.x) * 0.5
	var mid := rr.get_center().y if along_x else rr.get_center().x
	var r := half + CellarPlan.MARGIN
	var up: float = room[2]
	var last := asin((half + 0.05) / r)
	var n := 14 if half < 1.2 else 30
	var s := 0.0
	for i in n:
		var t := [lerpf(-last, last, float(i) / n), lerpf(-last, last, float(i + 1) / n)]
		var p: Array = []
		var q: Array = []
		for k in 2:
			p.append(Vector2(mid + r * sin(t[k]), float(room[1]) + up * cos(t[k])))
			var m := -Vector2(up * sin(t[k]), r * cos(t[k])).normalized()
			q.append(_place(along_x, m.x, m.y, 0.0))
		var step: float = (p[0] as Vector2).distance_to(p[1])
		var d: Vector2 = ((p[1] as Vector2) - p[0]).normalized()
		_quad(h, [_place(along_x, p[0].x, p[0].y, from), _place(along_x, p[0].x, p[0].y, to), _place(along_x, p[1].x, p[1].y, to), _place(along_x, p[1].x, p[1].y, from)],
			[q[0], q[0], q[1], q[1]], [Vector2(from, s), Vector2(to, s), Vector2(to, s + step), Vector2(from, s + step)], _place(along_x, 0.0, 0.0, 1.0), _place(along_x, d.x, d.y, 0.0))
		s += step

static func _place(along_x: bool, across: float, y: float, along: float) -> Vector3:
	return Vector3(along, y, across) if along_x else Vector3(across, y, along)

## A cross vault over a square bay: two barrels through each other, of either what is higher.
static func _cross(h: Heap, bay: Rect2, foot: float, up: float) -> void:
	const N := 16
	var half := bay.size.x * 0.5
	var r := half + CellarPlan.MARGIN
	var c := bay.get_center()
	for along_x: bool in [false, true]:
		var mid := c.y if along_x else c.x
		var far := c.x if along_x else c.y
		var s := 0.0
		var p: Array = []
		var q: Array = []
		for i in N + 1:
			var a := half * sin(lerpf(-PI / 2, PI / 2, float(i) / N))       # closer together towards the springing
			var u := a / r
			var y := sqrt(maxf(0.0, 1.0 - u * u))
			p.append(Vector2(a, foot + up * y))
			q.append(-Vector2(up * u, r * y).normalized())
		for i in N:
			var step: float = (p[i] as Vector2).distance_to(p[i + 1])
			var d: Vector2 = ((p[i + 1] as Vector2) - p[i]).normalized()
			var n0 := _place(along_x, q[i].x, q[i].y, 0.0)
			var n1 := _place(along_x, q[i + 1].x, q[i + 1].y, 0.0)
			for side: float in [-1.0, 1.0]:
				var e := far + side * (half + 0.001)
				var a0 := far + side * absf(p[i].x)
				var a1 := far + side * absf(p[i + 1].x)
				_quad(h, [_place(along_x, mid + p[i].x, p[i].y, a0), _place(along_x, mid + p[i].x, p[i].y, e), _place(along_x, mid + p[i + 1].x, p[i + 1].y, e), _place(along_x, mid + p[i + 1].x, p[i + 1].y, a1)],
					[n0, n0, n1, n1], [Vector2(a0, s), Vector2(e, s), Vector2(e, s + step), Vector2(a1, s + step)], _place(along_x, 0.0, 0.0, 1.0), _place(along_x, d.x, d.y, 0.0))
			s += step

# --- arches ----------------------------------------------------------------------------------------------

func _arches() -> void:
	var P := CellarPlan
	var rooms := CellarPlan.ROOMS
	var long: Callable = CellarPlan.under.bind(rooms[P.GALLERY])
	var land := func(_x: float) -> float: return CellarPlan.under(7.5, rooms[P.LANDING])
	var flat := func(h: float) -> Callable: return func(_x: float) -> float: return h
	var here := Transform3D()
	# from the gallery to the landing, on to the steps, and into the tunnel
	_arch(P.GALLERY, here, [7.15, 7.53], 2.36, 2.36, 1.50, 2.07, true, long, land)
	_arch(P.LANDING, here, [13.07, 13.36], 0.91, 0.91, 1.68, 2.06, true, land, flat.call(2.35))
	_arch(P.GALLERY, here, [-14.2, -13.97], 1.1, 0.845, 1.55, 1.85, true, Callable(), long)
	for z: float in RIBS:
		_arch(P.GALLERY, here, [z - 0.13, z + 0.13], 2.27, 2.27, RIB_FOOT, 2.67, false, long, long)
	# between the two naves
	var by_wall := CellarPlan.under(-6.6, rooms[P.CASKS])
	for x: float in P.ARCADE:
		_arch(P.CASKS, Transform3D(Basis(), Vector3(x, 0, -6.85)), [-0.285, 0.285], P.ARCADE_R, P.ARCADE_R, 1.10, 1.94, true, flat.call(by_wall), flat.call(by_wall), 0.25)
	# and across both of them, from the pillars to the walls
	for room: int in [P.CASKS, P.CASKS2]:
		var rr: Rect2 = rooms[room][0]
		var over: Callable = CellarPlan.under.bind([Rect2(-2.2, 0, 4.4, 1), rooms[room][1], rooms[room][2], 1])
		for x: float in CASK_RIBS:
			_arch(room, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(x, 0, rr.get_center().y)), [-0.14, 0.14], 2.07, 2.07, 1.60, 2.71, false, over, over)
	# round the doorways without stone
	for q: Array in P.DOORS:
		if q[2] == 2:
			var mid: Vector2 = (q[0] as Rect2).get_center()
			var xf := Transform3D(Basis(Vector3.UP, 0.0 if q[1] == 1 else PI / 2), Vector3(mid.x, 0, mid.y))
			var sides: Array = []
			for s: float in [-1.0, 1.0]:
				var p := xf * Vector3(0, 0, s * 0.40)
				sides.append(flat.call(CellarPlan.roof(p.x, p.z, 0.1)))
			_arch(_room_at(mid), xf, [-0.335, 0.335], P.HALF[2], P.HALF[2], P.SPRING_AT[2], P.CROWN[2], true, sides[0], sides[1], 0.25, false)
	# out of the brick into the rock
	_arch(P.BOTTLES, Transform3D(Basis(), Vector3(-13.0, 0, -23.4)), [-0.2, 0.03], 1.1, 0.80, 1.50, 1.82, true, Callable(), CellarPlan.under.bind([Rect2(-0.9, 0, 1.8, 1), 1.72, 0.6, 1]), 0.25)
	_arch(P.STILL, Transform3D(Basis(), Vector3(8.6, 0, -16.4)), [-0.2, 0.03], 1.1, 0.80, 1.46, 1.80, true, Callable(), flat.call(CellarPlan.under(-16.4, rooms[P.STILL])), 0.25)
	_arch(P.DRAIN, Transform3D(Basis(), Vector3(18.75, 0, -22.0)), [-0.2, 0.03], 1.1, 0.75, 1.0, 1.35, true, Callable(), CellarPlan.under.bind([Rect2(-0.8, 0, 1.6, 1), 1.3, 0.5, 1]), 0.25)
	# where the cistern runs over
	_arch(P.CISTERN, Transform3D(Basis(), Vector3(18.75, 0, -9.75)), [-0.33, 0.03], 0.80, 0.80, 1.20, 1.60, true, Callable(), func(x: float) -> float: return 1.62 + 1.12 * sqrt(1.0 - pow(x / 1.75, 2.0)), 0.27)
	# bands under the bottle way and the still's vault
	var low: Callable = CellarPlan.under.bind([Rect2(-0.9, 0, 1.8, 1), 1.72, 0.6, 1])
	for z: float in WAY_BANDS:
		_arch(P.BOTTLES, Transform3D(Basis(), Vector3(-13.0, 0, z)), [-0.13, 0.13], 1.06, 0.90, 1.70, 2.23, false, low, low, 0.12)
	for x: float in [-8.9, -12.2]:
		_arch(P.WAY, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(x, 0, 10.3)), [-0.13, 0.13], 1.06, 0.90, 1.70, 2.23, false, low, low, 0.12)
	var mid_still: Callable = CellarPlan.under.bind([Rect2(-3.3, 0, 6.6, 1), rooms[P.STILL][1], rooms[P.STILL][2], 1])
	_arch(P.STILL, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(6.9, 0, -13.1)), [-0.14, 0.14], 3.16, 3.16, 1.62, 2.72, false, mid_still, mid_still)
	# the cistern: from column to column (every one alike)
	var was := [laid, level]
	laid = {}
	level = {}
	var bay := func(x: float) -> float: return 1.62 + 1.12 * sqrt(1.0 - pow(minf(absf(x) / 1.75, 1.0), 2.0))
	_arch(0, here, [-0.15, 0.15], 1.42, 1.32, RIB_Y, 2.58, false, bay, bay, 0.20)
	rib = heap(laid, 0)
	rib_level = heap(level, 0)
	laid = was[0]
	level = was[1]

const RIBS := [3.55, -0.15, -3.45, -7.2, -10.7]      # under the gallery's vault
const RIB_FOOT := 1.62
const CASK_RIBS := [-8.625, -5.875]                  # across the naves, at the pillars
const WAY_BANDS := [9.27, 5.2, 0.6, -8.2, -12.6, -17.0]
const RIB_Y := 1.62                                  # how high the cistern's arches spring: on top of the columns

static func _room_at(p: Vector2) -> int:
	for i in CellarPlan.ROOMS.size():
		if (CellarPlan.ROOMS[i][0] as Rect2).grow(0.4).has_point(p):
			return i
	return 0

## A brick arch across a way that runs along z, in xf's space, from zz[0] to zz[1]: half its width (that of the
## whole curve and that of the opening), where it springs and its top; legs: with its jambs, down to the floor.
## Its faces go up to the roofs on either side (their heights by x): first a ring of bricks on end, then (fill)
## level courses.
func _arch(room: int, xf: Transform3D, zz: Array, half: float, clear: float, foot: float, crown: float, legs: bool, roof0: Callable, roof1: Callable, ring := RING, fill := true) -> void:
	var where := part(room, xf.origin.z)
	var hl := heap(laid, where)
	var hv := heap(level, where)
	var z0: float = zz[0]
	var z1: float = zz[1]
	var n := 16 if half < 1.2 else 26
	var last := asin(minf(clear / half, 1.0))
	var up := crown - foot
	var line: Array = []             # place, its normal (into the opening), how far along
	var s := 0.0
	var spring := foot + up * cos(last)
	var floor_at := -1.2 if room == CellarPlan.DRAIN else -0.1
	if legs:
		line.append([Vector2(-clear, floor_at), Vector2(1, 0), 0.0])
		s = spring - floor_at
		line.append([Vector2(-clear, spring), Vector2(1, 0), s])
	for i in n + 1:
		var t := lerpf(-last, last, float(i) / n)
		var p := Vector2(half * sin(t), foot + up * cos(t))
		if i > 0:
			s += p.distance_to(line[-1][0])
		line.append([p, -Vector2(up * sin(t), half * cos(t)).normalized(), s])
	if legs:
		line.append([Vector2(clear, spring), Vector2(-1, 0), s])
		line.append([Vector2(clear, floor_at), Vector2(-1, 0), s + spring - floor_at])
	for i in line.size() - 1:
		var a: Array = line[i]
		var b: Array = line[i + 1]
		var pa: Vector2 = a[0]
		var pb: Vector2 = b[0]
		var na: Vector2 = a[1]
		var nb: Vector2 = b[1]
		var d := (pb - pa).normalized()
		var along := Vector3(d.x, d.y, 0)
		if pa.distance_to(pb) > 0.0005:
			_put(hl, xf, [Vector3(pa.x, pa.y, z0), Vector3(pa.x, pa.y, z1), Vector3(pb.x, pb.y, z1), Vector3(pb.x, pb.y, z0)], [_flat(na), _flat(na), _flat(nb), _flat(nb)],
				[Vector2(z0, a[2]), Vector2(z1, a[2]), Vector2(z1, b[2]), Vector2(z0, b[2])], Vector3.BACK, along)
		for f: Array in [[z0, -1.0, roof0], [z1, 1.0, roof1]]:
			var over: Callable = f[2]
			if not over.is_valid():
				continue
			var z: float = f[0]
			var m := Vector3(0, 0, f[1])
			var qa := _ring_out(pa, na, ring, over)
			var qb := _ring_out(pb, nb, ring, over)
			if pa.distance_to(pb) < 0.0005:
				# where a flat arch leaves its jamb: level bricks fill the corner between them
				if qa.distance_to(qb) > 0.002:
					_put(hv, xf, [Vector3(pa.x, pa.y, z), Vector3(qa.x, qa.y, z), Vector3(qb.x, qb.y, z), Vector3(pb.x, pb.y, z)], [m, m, m, m])
				continue
			_put(hl, xf, [Vector3(pa.x, pa.y, z), Vector3(qa.x, qa.y, z), Vector3(qb.x, qb.y, z), Vector3(pb.x, pb.y, z)], [m, m, m, m],
				[Vector2(0, a[2]), Vector2(pa.distance_to(qa), a[2]), Vector2(pb.distance_to(qb), b[2]), Vector2(0, b[2])], _flat(-(na + nb).normalized()), along)
			# the ring stands out from the wall a little: its outer edge
			var o := _flat(-na)
			var o2 := _flat(-nb)
			_put(hl, xf, [Vector3(qa.x, qa.y, z), Vector3(qa.x, qa.y, z - 0.05 * f[1]), Vector3(qb.x, qb.y, z - 0.05 * f[1]), Vector3(qb.x, qb.y, z)], [o, o, o2, o2],
				[Vector2(0, a[2]), Vector2(0.05, a[2]), Vector2(0.05, b[2]), Vector2(0, b[2])], Vector3(0, 0, -f[1]), along)
			if fill and absf(qa.x - qb.x) > 0.001 and pa.y > spring - 0.01 and pb.y > spring - 0.01:
				var ta: float = over.call(qa.x) + 0.03
				var tb: float = over.call(qb.x) + 0.03
				if maxf(ta - qa.y, tb - qb.y) > 0.004:
					var back := z - 0.03 * float(f[1])
					_put(hv, xf, [Vector3(qa.x, qa.y, back), Vector3(qb.x, qb.y, back), Vector3(qb.x, maxf(tb, qb.y), back), Vector3(qa.x, maxf(ta, qa.y), back)], [m, m, m, m])

static func _put(h: Heap, xf: Transform3D, p: Array, n: Array, uv := FLAT_UV, du := Vector3.RIGHT, dv := Vector3.UP) -> void:
	if xf != Transform3D():
		p = p.map(func(q: Vector3) -> Vector3: return xf * q)
		n = n.map(func(q: Vector3) -> Vector3: return xf.basis * q)
		du = xf.basis * du
		dv = xf.basis * dv
	_quad(h, p, n, uv, du, dv)

static func _flat(v: Vector2) -> Vector3:
	return Vector3(v.x, v.y, 0.0)

## The outer end of an arch's brick: `deep` out from p, or where it meets the roof.
static func _ring_out(p: Vector2, n: Vector2, deep: float, over: Callable) -> Vector2:
	var q := p - n * deep
	if q.y <= float(over.call(q.x)) + 0.03:
		return q
	var a := 0.0
	var b := deep
	for i in 14:
		var m := (a + b) * 0.5
		q = p - n * m
		if q.y <= float(over.call(q.x)) + 0.03:
			a = m
		else:
			b = m
	return p - n * a

# --- the cistern's basin ---------------------------------------------------------------------------------

## Steps of bricks on edge down into the water, all round, and the floor under it.
static func basin() -> Heap:
	var h := Heap.new()
	var silt := Color(0.30, 0.215, 0.150, 0.0)
	for k in CellarPlan.BASIN_N:
		var r := CellarPlan.BASIN.grow(-CellarPlan.BASIN_STEP * k)
		var r2 := r.grow(-CellarPlan.BASIN_STEP)
		var y := -CellarPlan.BASIN_H * (k + 1)
		var last: bool = k == CellarPlan.BASIN_N - 1
		var up := y + CellarPlan.BASIN_H
		var c: Array = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		var c2: Array = [r2.position, Vector2(r2.end.x, r2.position.y), r2.end, Vector2(r2.position.x, r2.end.y)]
		for s in 4:
			var a: Vector2 = c[s]
			var b: Vector2 = c[(s + 1) % 4]
			var d := (b - a).normalized()
			var inn := Vector2(-d.y, d.x)
			var n := Vector3(inn.x, 0, inn.y)
			var along := Vector3(d.x, 0, d.y)
			var l := a.distance_to(b)
			var col := WALL.lerp(silt, 0.3 + 0.35 * k)
			var cols := [col, col, col, col]
			h.quad([Vector3(a.x, up, a.y), Vector3(b.x, up, b.y), Vector3(b.x, y, b.y), Vector3(a.x, y, a.y)], [n, n, n, n], cols,
				[Vector2(0, 0.0), Vector2(0, l), Vector2(0.15, l), Vector2(0.15, 0.0)], Vector3.DOWN, along)
			if not last:
				var a2: Vector2 = c2[s]
				var b2: Vector2 = c2[(s + 1) % 4]
				var w := CellarPlan.BASIN_STEP
				h.quad([Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(b2.x, y, b2.y), Vector3(a2.x, y, a2.y)], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], cols,
					[Vector2(0, 0.0), Vector2(0, l), Vector2(w, l - w), Vector2(w, w)], n, along)
	var f := CellarPlan.BASIN.grow(-CellarPlan.BASIN_STEP * (CellarPlan.BASIN_N - 1))
	var y := -CellarPlan.BASIN_H * CellarPlan.BASIN_N
	var p := [Vector3(f.position.x, y, f.position.y), Vector3(f.end.x, y, f.position.y), Vector3(f.end.x, y, f.end.y), Vector3(f.position.x, y, f.end.y)]
	var uv := [f.position, Vector2(f.end.x, f.position.y), f.end, Vector2(f.position.x, f.end.y)]
	h.quad(p, [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], [silt, silt, silt, silt], uv, Vector3.RIGHT, Vector3.BACK)
	return h

## A floor of bricks laid flat over a piece of the ground, `by` its height at a place.
static func paving(h: Heap, r: Rect2, by: Callable, step := 1.0, col := Color(0.40, 0.255, 0.185, 0.25)) -> void:
	var nx := maxi(1, int(ceil(r.size.x / step)))
	var nz := maxi(1, int(ceil(r.size.y / step)))
	for j in nz:
		for i in nx:
			var p: Array = []
			var uv: Array = []
			for q: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var at := r.position + q * Vector2(r.size.x / nx, r.size.y / nz)
				p.append(Vector3(at.x, by.call(at.x, at.y), at.y))
				uv.append(at)
			var dx: Vector3 = (p[1] as Vector3) - p[0]
			var dz: Vector3 = (p[3] as Vector3) - p[0]
			var n := dz.cross(dx).normalized()
			# (cut along the same diagonal as the ground under it)
			h.quad([p[1], p[2], p[3], p[0]], [n, n, n, n], [col, col, col, col], [uv[1], uv[2], uv[3], uv[0]], dx.normalized(), dz.normalized())

# --- what hides what -------------------------------------------------------------------------------------

## Unseen walls in the middle of the masonry, so that rooms behind it are not drawn.
func blinds() -> Blinds:
	const TOP := 3.5
	var b := Blinds.new()
	var run: Array = []
	for q: Array in pieces:
		# (pieces side by side are one wall)
		if not run.is_empty() and run[2] == q[2] and run[3] == q[3] and (run[4] >= 0) == (q[4] >= 0) and (run[1] as Vector2).is_equal_approx(q[0]):
			run[1] = q[1]
			continue
		_blind(b, run, TOP)
		run = q.duplicate()
	_blind(b, run, TOP)
	b.four(Vector3(-15, TOP, -22), Vector3(24, TOP, -22), Vector3(24, TOP, 12.9), Vector3(-15, TOP, 12.9))
	return b

static func _blind(b: Blinds, q: Array, top: float) -> void:
	if q.is_empty() or q[3] == CellarPlan.ROOMS.size():
		return
	var out: Vector2 = (q[2] as Vector2) * -(0.25 if q[3] in [CellarPlan.CASKS, CellarPlan.CASKS2] and absf(q[0].y + 6.85) < 0.3 and q[2].x == 0.0 else 0.3)
	b.wall((q[0] as Vector2) + out, (q[1] as Vector2) + out, 2.15 if q[4] >= 0 else -1.5, top)
