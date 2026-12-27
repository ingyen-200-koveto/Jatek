class_name CellarPlan
extends RefCounted
## The plan of the cellar: which rooms there are, where one goes through from one into the next, how high
## the floor and the roof are, and how far a place is from the nearest wall. Everything else goes by it:
## the brickwork (cellar_brick.gd), the rock (tools/blender/barlang_shape.py, by way of
## tools/barlang_alap.gd), what stands in the rooms and where one can walk (world_cellar.gd).
##
##                      steps
##      bottle way --- landing
##          |             |
##          |  root cellar - wine gallery - spring room --- cistern
##          |      |            |     |          |             |
##          + -- great casks ---+     +- the still             | overflow
##          |                   |          |                   |
##          +------ cave ---- tunnel       +---- lake cave ----+
##                    +-------------------------+
##
## x to the right on it, z towards the steps.

enum { LANDING, GALLERY, ROOTS, SPRING, CASKS, CASKS2, WAY, BOTTLES, STILL, CISTERN, DRAIN }

## Rooms: where (x, z, width, depth), how high the walls are, how much the vault rises over them, and which
## way it runs: 0 along x, 1 along z, 2 both ways, in bays (the cistern).
const ROOMS := [
	[Rect2(-4.6, 7.5, 9.2, 5.6), 1.85, 0.75, 0],       # the landing at the foot of the steps
	[Rect2(-2.4, -14.0, 4.8, 21.6), 1.75, 1.05, 1],    # the wine gallery
	[Rect2(-11.5, -1.6, 8.5, 6.8), 1.7, 0.85, 0],      # the root cellar
	[Rect2(3.0, -9.2, 7.6, 9.4), 1.7, 0.9, 0],         # the spring room
	[Rect2(-11.5, -6.6, 8.5, 4.4), 1.85, 1.0, 0],      # the hall of the great casks: two naves ...
	[Rect2(-11.5, -11.5, 8.5, 4.4), 1.85, 1.0, 0],     # ... with an arcade between them
	[Rect2(-13.9, 9.4, 8.7, 1.8), 1.72, 0.6, 0],       # the bottle way, west from the landing ...
	[Rect2(-13.9, -23.4, 1.8, 34.6), 1.72, 0.6, 1],    # ... and down along everything to the rock
	[Rect2(3.0, -16.4, 7.8, 6.6), 1.8, 1.05, 0],       # the room with the still
	[Rect2(11.25, -9.75, 12.0, 12.0), 1.62, 1.12, 2],  # the cistern
	[Rect2(17.95, -22.0, 1.6, 12.3), 1.3, 0.5, 1],     # its overflow
]
const MARGIN := 0.25                         # a vault is that much wider on either side than its room: it meets the wall at an angle
const STAIRS := Rect2(-0.95, 13.0, 1.9, 6.5)
const STEP_D := 0.3
const STEP_H := 0.19

## Doorways through the walls (they are 60 cm thick): where, which way one walks through (0 along x, 1 along z), what is round
## them (0 dressed stone, 1 the same with its leaves of laths, 2 a brick arch), the side the leaves are on and how far they are open.
const DOORS := [
	[Rect2(-3.15, 1.0, 0.9, 1.6), 0, 1, -1.0, [2.62, 2.05]],       # gallery - root cellar
	[Rect2(2.25, -6.1, 0.9, 1.6), 0, 1, 1.0, [2.16, 2.55]],        # gallery - spring room
	[Rect2(-5.35, 9.5, 0.9, 1.6), 0, 2, 0.0, []],                  # landing - bottle way
	[Rect2(-3.15, -10.1, 0.9, 1.6), 0, 0, 0.0, []],                # gallery - great casks
	[Rect2(-12.25, -5.2, 0.9, 1.6), 0, 2, 0.0, []],                # bottle way - great casks
	[Rect2(-7.7, -2.35, 1.6, 0.9), 1, 2, 0.0, []],                 # root cellar - great casks
	[Rect2(3.7, -9.95, 1.6, 0.9), 1, 2, 0.0, []],                  # spring room - still
	[Rect2(2.25, -13.2, 0.9, 1.6), 0, 2, 0.0, []],                 # gallery - still
	[Rect2(10.475, -3.05, 0.9, 1.6), 0, 0, 0.0, []],               # spring room - cistern
]
const DOOR_TOP := 1.9
const HALF := [0.77, 0.77, 0.74]             # half the clear width by what is round it,
const SPRING_AT := [1.5, 1.5, 1.22]          # where its arch begins
const CROWN := [1.9, 1.9, 1.70]              # and its top (the stone ones: see pince.py)
const ARCADE := [-10.0, -7.25, -4.5]         # the middles of the arches between the naves
const ARCADE_R := 1.1

# the rock
const TUNNEL := Rect2(-0.85, -25.8, 1.7, 12.0)          # hewn, from the end of the gallery
const CAVE_C := Vector2(-1.0, -28.6)
const CAVE_R := Vector2(9.0, 6.0)
const CAVE2_C := Vector2(21.0, -31.5)
const CAVE2_R := Vector2(9.5, 8.0)
const LOW := -0.95                           # so much lower lies the floor of the second cave
## Ways through the rock: half their width, then the line they follow.
const WAYS := [
	[0.88, Vector2(-13.0, -23.0), Vector2(-12.95, -24.3), Vector2(-11.7, -25.35), Vector2(-9.7, -25.6), Vector2(-7.2, -25.4)],                              # bottle way - first cave
	[0.88, Vector2(8.6, -16.0), Vector2(8.6, -17.6), Vector2(9.6, -19.6), Vector2(11.7, -21.3), Vector2(14.0, -23.2), Vector2(16.0, -25.8)],              # still - second cave
	[0.80, Vector2(18.75, -21.6), Vector2(18.85, -25.0)],                                                                                                  # overflow - second cave
	[0.82, Vector2(5.7, -27.0), Vector2(7.9, -26.7), Vector2(9.8, -27.3), Vector2(11.6, -28.9), Vector2(13.6, -30.2)],                                     # one cave - the other
]
## Where these leave the brick rooms: the openings in the walls.
const MOUTHS := [Rect2(-0.85, -15.0, 1.7, 1.2), Rect2(-13.8, -24.4, 1.6, 1.15), Rect2(7.8, -17.4, 1.6, 1.15), Rect2(18.0, -23.0, 1.5, 1.15)]

# water
const POOL := Vector2(3.2, -30.2)            # the black pool in the first cave
const POOL_Y := -0.3
const LAKE := Vector2(23.2, -33.2)           # the lake in the second
const LAKE_R := Vector2(5.6, 4.5)
const LAKE_Y := -1.25
const LAKE_DEEP := 0.62
const BASIN := Rect2(12.5, -8.5, 9.5, 9.5)   # the cistern's basin: steps go down into it all round
const BASIN_STEP := 0.36
const BASIN_H := 0.15
const BASIN_N := 3
const BASIN_Y := -0.20
const BAY := 3.0

var _noise: FastNoiseLite
var _noise2: FastNoiseLite

func _init(a: FastNoiseLite, b: FastNoiseLite) -> void:
	_noise = a
	_noise2 = b

# --- how far it is to a wall ----------------------------------------------------------------------------

static func rect_d(p: Vector2, r: Rect2) -> float:
	var c := r.get_center()
	var h := r.size * 0.5
	var q := Vector2(absf(p.x - c.x), absf(p.y - c.y)) - h
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0)

func _hall_d(p: Vector2, c: Vector2, r: Vector2) -> float:
	var q := (p - c) / r
	var d := (q.length() - 1.0) * minf(r.x, r.y)
	return d + 1.3 * _noise2.get_noise_2d(p.x * 1.1, p.y * 1.1) + 0.6 * _noise.get_noise_2d(p.x * 3.0, p.y * 3.0)

func cave_d(p: Vector2) -> float:
	return _hall_d(p, CAVE_C, CAVE_R)

func cave2_d(p: Vector2) -> float:
	return _hall_d(p, CAVE2_C, CAVE2_R)

static func way_d(p: Vector2, w: Array) -> float:
	var d := INF
	for i in range(1, w.size() - 1):
		var a: Vector2 = w[i]
		var ab: Vector2 = (w[i + 1] as Vector2) - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		d = minf(d, p.distance_squared_to(a + ab * t))
	return sqrt(d) - float(w[0])

## A place so far (m) down one of the ways, and which way it runs there.
static func along(w: Array, s: float) -> Array:
	for i in range(1, w.size() - 1):
		var a: Vector2 = w[i]
		var b: Vector2 = w[i + 1]
		var l := a.distance_to(b)
		if s <= l or i == w.size() - 2:
			return [a.lerp(b, s / l), (b - a) / l]
		s -= l
	return []

## Below zero in the caves, the tunnel and the ways between them.
func rock_d(p: Vector2) -> float:
	var d := rect_d(p, TUNNEL)
	if p.x < 11.0 and p.y < -20.0:
		d = minf(d, cave_d(p))
	if p.x > 8.0 and p.y < -20.0:
		d = minf(d, cave2_d(p))
	for w: Array in WAYS:
		d = minf(d, way_d(p, w))
	return d

## Below zero in the rooms and on the steps.
static func brick_d(p: Vector2) -> float:
	var d := rect_d(p, STAIRS)
	for r: Array in ROOMS:
		d = minf(d, rect_d(p, r[0]))
	return d

static func door_d(p: Vector2) -> float:
	var d := INF
	for r: Array in DOORS:
		d = minf(d, rect_d(p, r[0]))
	for x: float in ARCADE:
		d = minf(d, rect_d(p, arcade(x)))
	return d

static func arcade(x: float) -> Rect2:
	return Rect2(x - ARCADE_R, -7.25, ARCADE_R * 2.0, 0.8)

## Below zero wherever one can be.
func d(p: Vector2) -> float:
	return minf(minf(brick_d(p), rock_d(p)), door_d(p))

## Bare rock here rather than something that was built?
func is_rock(p: Vector2) -> bool:
	return rock_d(p) < minf(brick_d(p), door_d(p))

# --- roofs ----------------------------------------------------------------------------------------------

## The height of a room's vault over a place in it.
static func vault_h(i: int, x: float, z: float) -> float:
	var r: Array = ROOMS[i]
	var rr: Rect2 = r[0]
	if r[3] == 2:
		return float(r[1]) + float(r[2]) * maxf(_curve(x - rr.position.x), _curve(z - rr.position.y))
	var across := z if r[3] == 0 else x
	return under(across, r)

## (how high in its bay a cross vault is, 0..1, along a wall)
static func _curve(a: float) -> float:
	var u := (fposmod(a, BAY) - BAY * 0.5) / (BAY * 0.5 + MARGIN)
	return sqrt(maxf(0.0, 1.0 - u * u))

static func under(across: float, room: Array) -> float:
	var rr: Rect2 = room[0]
	var mid := rr.get_center().y if room[3] == 0 else rr.get_center().x
	var r := (rr.size.y if room[3] == 0 else rr.size.x) * 0.5 + MARGIN
	var u := (across - mid) / r
	return float(room[1]) + float(room[2]) * sqrt(maxf(0.0, 1.0 - u * u))

static func stairs_h(z: float) -> float:
	return maxf(0.0, z - STAIRS.position.y - 0.4) / STEP_D * STEP_H + 2.35

## How high the roof is over a point of a brick room (or by the wall of one).
static func roof(x: float, z: float, by := 0.02) -> float:
	var best := -INF
	var p := Vector2(x, z)
	for i in ROOMS.size():
		if (ROOMS[i][0] as Rect2).grow(by).has_point(p):
			best = maxf(best, vault_h(i, x, z))
	if STAIRS.grow(by).has_point(p):
		best = maxf(best, stairs_h(z))
	return best if best > -INF else DOOR_TOP

# --- floors ---------------------------------------------------------------------------------------------

static func stair_y(z: float) -> float:
	if z < STAIRS.position.y + 0.4:
		return 0.0
	return (floor((z - STAIRS.position.y - 0.4) / STEP_D) + 1.0) * STEP_H

## How far the floor has gone down on the way to the second cave.
static func level(x: float, z: float) -> float:
	if z < -24.0 and x < 14.0:
		return LOW * smoothstep(7.8, 13.6, x)
	return LOW * smoothstep(1.85, 1.0, ((Vector2(x, z) - CAVE2_C) / CAVE2_R).length())

## The steps down into the cistern's basin, and its floor (0 beside it).
static func basin_y(x: float, z: float) -> float:
	var in_by := -rect_d(Vector2(x, z), BASIN)
	return 0.0 if in_by < 0.0 else -BASIN_H * minf(floorf(in_by / BASIN_STEP) + 1.0, BASIN_N)

func height(x: float, z: float) -> float:
	var h := 0.015 * _noise2.get_noise_2d(x * 3.0, z * 3.0)
	# in the caves the floor dips and rises, with a pool in a hollow of the first and a lake in the second
	var ck := smoothstep(-21.5, -24.0, z)
	if ck > 0.0:
		var cave := -0.12 + 0.2 * _noise2.get_noise_2d(x * 0.9, z * 0.9) + 0.06 * _noise.get_noise_2d(x * 4.0, z * 4.0)
		cave -= 0.42 * smoothstep(2.6, 0.6, Vector2(x, z).distance_to(POOL))
		var by := ((Vector2(x, z) - LAKE) / LAKE_R).length()
		cave += 0.20 * smoothstep(0.85, 1.12, by) * smoothstep(1.7, 1.3, by) - LAKE_DEEP * smoothstep(1.0, 0.45, by)
		h = lerpf(h, cave, ck)
	h += level(x, z)
	return h

## How deep the water is over a floor of this height (0: dry).
static func water(x: float, z: float, floor_h: float) -> float:
	if z < -22.0:
		if x < 9.0:
			return maxf(0.0, POOL_Y - floor_h) if Vector2(x, z).distance_to(POOL) < 3.2 else 0.0
		return maxf(0.0, LAKE_Y - floor_h) if ((Vector2(x, z) - LAKE) / LAKE_R).length() < 1.25 else 0.0
	return maxf(0.0, BASIN_Y - floor_h) if BASIN.has_point(Vector2(x, z)) else 0.0

# --- all of it measured once, to be looked up ------------------------------------------------------------

const G := 0.25
var area := Rect2()
var _nx := 0
var _nz := 0
var _map := PackedFloat32Array()

## Measures the whole plan (r: whole metres). A metre apart first, and closely only where a wall is near.
func measure(r: Rect2) -> void:
	area = r
	_nx = int(r.size.x / G) + 1
	_nz = int(r.size.y / G) + 1
	_map.resize(_nx * _nz)
	_map.fill(2.0)
	const N := 4
	# everything there is, each with the box it lies in, so that a place only asks what is about
	var all: Array = [[STAIRS, STAIRS, 0]]
	for q: Array in ROOMS:
		all.append([q[0], q[0], 0])
	for q: Array in DOORS:
		all.append([q[0], q[0], 0])
	for x: float in ARCADE:
		all.append([arcade(x), arcade(x), 0])
	all.append([TUNNEL, TUNNEL, 0])
	for w: Array in WAYS:
		var b := Rect2(w[1], Vector2.ZERO)
		for k in range(2, w.size()):
			b = b.expand(w[k])
		all.append([b.grow(w[0]), w, 1])
	all.append([Rect2(CAVE_C - CAVE_R, CAVE_R * 2.0).grow(1.6), CAVE_R, 2])
	all.append([Rect2(CAVE2_C - CAVE2_R, CAVE2_R * 2.0).grow(1.6), CAVE2_R, 3])
	for j in range(0, _nz - 1, N):
		for i in range(0, _nx - 1, N):
			var cell := Rect2(r.position + Vector2(i, j) * G, Vector2.ONE * G * N)
			var near: Array = []
			var by := cell.grow(1.5)
			for s: Array in all:
				if by.intersects(s[0]):
					near.append(s)
			for b in N:
				for a in N:
					var k := (j + b) * _nx + i + a
					var v := 2.0
					var p := cell.position + Vector2(a, b) * G
					for s: Array in near:
						match s[2]:
							0: v = minf(v, rect_d(p, s[1]))
							1: v = minf(v, way_d(p, s[1]))
							2: v = minf(v, cave_d(p))
							3: v = minf(v, cave2_d(p))
					_map[k] = v

## d(), looked up.
func at(x: float, z: float) -> float:
	var u := (x - area.position.x) / G
	var v := (z - area.position.y) / G
	if u < 0.0 or v < 0.0 or u >= _nx - 1 or v >= _nz - 1:
		return 2.0
	var i := int(u)
	var j := int(v)
	var k := j * _nx + i
	return lerpf(lerpf(_map[k], _map[k + 1], u - i), lerpf(_map[k + _nx], _map[k + _nx + 1], u - i), v - j)

## The outline of the rock as short stretches [from, to], after the measured plan.
func rock_edge() -> Array:
	var out: Array = []
	var last := int((-13.6 - area.position.y) / G)
	for j in last:
		for i in _nx - 1:
			var k := j * _nx + i
			var v := [_map[k], _map[k + 1], _map[k + _nx + 1], _map[k + _nx]]
			var n := int(v[0] < 0.0) + int(v[1] < 0.0) + int(v[2] < 0.0) + int(v[3] < 0.0)
			if n == 0 or n == 4:
				continue
			var p := area.position + Vector2(i, j) * G
			if not is_rock(p + Vector2(G, G) * 0.5):
				continue
			var c := [p, p + Vector2(G, 0), p + Vector2(G, G), p + Vector2(0, G)]
			var cut: Array = []
			for e in 4:
				var a: float = v[e]
				var b: float = v[(e + 1) % 4]
				if (a < 0.0) != (b < 0.0):
					cut.append((c[e] as Vector2).lerp(c[(e + 1) % 4], a / (a - b)))
			for q in range(0, cut.size() - 1, 2):
				if (cut[q] as Vector2).distance_to(cut[q + 1]) > 0.0005:
					out.append([cut[q], cut[q + 1]])
	return out
