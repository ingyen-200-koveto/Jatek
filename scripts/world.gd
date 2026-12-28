class_name World
extends Node3D
## The forest-edge meadow by the road: terrain, plants, props, sky, light, rain,
## and the queries the game needs (ground height, surface, where snails live).

const PLAY := Rect2(-46.0, -32.0, 92.0, 63.0)        # walkable area (x, z)
const INNER := Rect2(-58.0, -44.0, 116.0, 88.0)       # detailed terrain
const STEP := 0.5
const ROAD_Z := 30.0
const DITCH_Z := 23.4
const PAD := Rect2(1.0, 21.0, 13.0, 6.5)              # gravel pull-off where the buyer parks
const VAN_POS := Vector3(7.5, 0.0, 25.6)
const SCALE_POS := VAN_POS + Buyer.SCALE
const SPAWN := Vector3(4.0, 0.0, 21.0)
const WELL_POS := Vector3(-27.0, 0.0, 5.0)
const CROSS_POS := Vector3(-20.5, 0.0, 25.4)
const HIVES_POS := Vector3(19.0, 0.0, -9.0)
const STAND_POS := Vector3(33.0, 0.0, -14.5)
const TUB_POS := Vector3(25.0, 0.0, 9.0)
const NO_TRACK := Vector4(99, 0, 1, 0)
const TRACK := [Vector2(-16, 34), Vector2(-16.5, 22), Vector2(-14.5, 10), Vector2(-17.5, -2), Vector2(-21, -12), Vector2(-23, -24), Vector2(-24, -40)]

# Where things are on this map. The constants above are the forest edge's; other maps set their own
# in _layout(), and everything outside world.gd reads these instead of the constants.
var map_id := "szel"
var play := PLAY                   # walkable area (x, z)
var inner := INNER                 # detailed terrain
var spawn := SPAWN
var van_pos := VAN_POS
var scale_pos := SCALE_POS
var cart_at := SPAWN + Vector3(1.9, 0, 0.6)      # where the handcart waits at the start of the night
var cart_yaw := 2.3
var car_pos := VAN_POS + Vector3(-7.2, 0, 0.1)   # the team's own car, parked behind the van
var stall_yaw := 0.0               # how the buyer's pitch is turned: his table is on its -z side
var place_id := ""                 # tonight's place, where one world holds several (see set_place)
var has_paper := false                 # grandpa's map shows this place (the valley, not the cellar)
var night_on := false:             # a night is running: the things of the yard are left alone
	set(v):
		night_on = v
		_night_changed()
var feast := false                 # and it is the night of the Snail Festival: everybody is at the stage
var snail_reach := 0.0             # a wide world only has snails this near the pickers (0: everywhere)
var shroom_n := 14                 # how many mushrooms are up when the night begins
var shroom_low := 0                # and how many of them down in the valley's cellar
var field_back := DITCH_Z          # snails stay on the near side of this line (the road is beyond it)
var buyer_style := "van"           # "van": the buyer's van on the road; "cellar": at the foot of the stairs
var hog_ok := true                 # the hedgehog comes out here
var deer_ok := true                # ...and a deer from the wood
var people: Array = []             # where the pickers are just now
var outdoors := true               # sky, sun, moon and rain
var farm_track := false            # the farm track of TRACK runs through this map
var mud_spots: Array = []          # deep mud: [Vector2 centre, Vector2 radii, angle]
var snail_k := 1.0                 # share of the usual snail numbers that come out here
var light_k := 1.0                 # how much of the sky's light gets down to the ground (canopy, cellar)
var fog_k := 1.0                   # thicker air: forest damp, marsh mist
var water_y := -100.0              # open water (the marsh): nothing crawls below it
var lineup_pos: Array = []         # where the team stands while the menu camera looks on
var cam_views := {}                # menu camera: name -> [from, at], heights above the ground
var rare: Array = []               # rare snails that live here: [species, chance for each new snail]
var interactables: Array = []      # things to use with E: {"id", "pos", "r", "prompt"}
var pages: LostPages               # the torn pages of the notebook hidden here
var walls: Array = []              # where two of us get up to the top of a wall: {"x": its foot below whoever goes up, x along it, z out of it (Transform3D)}
var lofts := {}                    # places up a ladder: id -> {"at": floor (Transform3D), "half": how far you can go on it, "foot": where the ladder stands, "yaw"}
var damp_min := 0.0                # how damp it is even without rain (the cellar)
var own_air := true                # it brings its own sky, sun and air (the cellar under the valley takes turns with the valley's)
var home_at := Vector3.ZERO        # where it lies in the world it belongs to (see WorldValley.dig)
var amb := {"rain": 1.0, "frogs": 1.0, "crickets": 1.0}   # how loud each night sound is here
var water_mats: Array = []         # open water materials: their mirror colour follows the light
var rng := RandomNumberGenerator.new()
var env: Environment
var _we: WorldEnvironment
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D
var far_view := false             # up on a lookout: the eye looks far, nothing out there is blurred
var _blur := 32.0
var _vfog_ok := false             # this map uses volumetric fog (the settings may still switch it off)
var moon: DirectionalLight3D
var cam_attr: CameraAttributesPractical
var rain_fx: GPUParticles3D
var wind := -1.0                       # how hard it blows just now, 0..1 (-1: this place has only just been made)
var wind_k := 1.0                      # and how much of it gets here (0 under ground)
var _wind_to := 0.4
var _slant := -1.0
static var _air := Vector3.ZERO        # how far it has come and its two clocks: they run on from place to place
var fireflies: GPUParticles3D
var _noise: FastNoiseLite
var _noise2: FastNoiseLite
var _heights := PackedFloat32Array()
var _hw := 0
var _hd := 0
var _blockers: Array = []          # [Vector2 centre, radius, is it a plant] for placing things
var _planting := false             # trees and bushes are being placed right now
var _bgrid := {}                   # the same, by 4 m cell
const BCELL := 4.0
var _habitat: Array = []           # [Vector2 centre, radius, weight] spots snails like
var _mix_c := PackedColorArray()   # what the ground is made of at each terrain point (while building)
var _mix_w := PackedVector2Array() # ...and how wet it is: puddle, deep mud
var _leaf_spots: Array = []        # [Vector2 centre, radius, how thick]: fallen leaves under trees
var field_tex: ImageTexture        # maps of the land for the plants' shaders (see Cover)
var tread_img: Image
var tread_tex: ImageTexture
var _solid := PackedByteArray()    # 0.25 m cells over the play area that snails keep out of (props, water)
var _solid_w := 0
const SOLID_CELL := 0.25
var _trail_mm: MultiMesh
var _trail_i := 0
var _splat_mm: MultiMesh
var _splat_i := 0
var _flash := 0.0
var _flash_t := 0.0
var _time_k := 0.0
var _rain := 0.0
var _night_n := 1
const TRAIL_MAX := 6000
const SPLAT_MAX := 160

var _step_span := Vector2(0, 1)

## Long build steps (the grass) call this now and then with how far through they are.
func _sub_step(k: float) -> void:
	Game.build_step(lerpf(_step_span.x, _step_span.y, clampf(k, 0.0, 1.0)))

func build(seed_v := 2026) -> void:
	rng.seed = seed_v
	_make_noise()
	var t0 := Time.get_ticks_msec()
	var times := []
	var steps := [_layout, _solid_init, _environment, _terrain, _far_terrain, _props, _trees, _plants, _grass, _bounds, _effects, _snails]
	for i in steps.size():
		var step: Callable = steps[i]
		var ts := Time.get_ticks_msec()
		_step_span = Vector2(float(i) / steps.size(), (i + 1.0) / steps.size())
		_planting = step.get_method() in ["_trees", "_plants"]
		Game.stage = "world" + step.get_method()
		step.call()
		times.append("%s %d" % [step.get_method().trim_prefix("_"), Time.get_ticks_msec() - ts])
		Game.build_step((i + 1.0) / steps.size())
	set_time(0.0)
	set_rain(0.4)
	Blinds.limits(self)
	apply_quality()
	if not Game.graphics_changed.is_connected(apply_quality):
		Game.graphics_changed.connect(apply_quality)
	print("[build] %s %d ms (%s)" % [map_id, Time.get_ticks_msec() - t0, ", ".join(times)])

## The shells and bodies of all the snails there can be, near and far.
func _snails() -> void:
	if snails_live_here():
		Snail.prepare()

## (Not at home, unless the home is in the valley.)
func snails_live_here() -> bool:
	return map_id != "home"

func _make_noise() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = 11
	_noise.frequency = 0.025
	_noise.fractal_octaves = 3
	_noise2 = FastNoiseLite.new()
	_noise2.seed = 23
	_noise2.frequency = 0.11

## Sets this map's places (play area, spawn, the buyer, deep mud). Maps override it.
func _layout() -> void:
	farm_track = true
	lineup_pos = [Vector3(3.3, 0, 16.6), Vector3(4.5, 0, 16.0), Vector3(5.75, 0, 16.3), Vector3(6.9, 0, 16.9), Vector3(7.9, 0, 17.6)]
	# aimed a little left so the lineup clears the menu text
	cam_views = {"team": [Vector3(3.2, 1.2, 21.1), Vector3(3.95, 0.85, 16.2)]}
	rare = [[Snail.Species.ALBINO, 0.004]]
	# deep mud: in the wheel ruts where the track comes out of the forest, and by the ditch
	mud_spots = [
		[Vector2(-16.0, 4.0), Vector2(2.6, 4.2), 0.1],
		[Vector2(-20.0, -9.0), Vector2(3.0, 2.2), 0.5],
		[Vector2(-31.0, 19.6), Vector2(4.5, 1.6), 0.0],
		[Vector2(27.0, 18.5), Vector2(3.2, 2.0), -0.3],
	]

## The way back from an electric fence somebody at p is touching (zero: from none).
func live_wire(_p: Vector3) -> Vector3:
	return Vector3.ZERO

## How deep the mud is here: 0 = none, 1 = the middle of a deep patch that holds your boots.
func deep_mud(x: float, z: float) -> float:
	if mud_spots.is_empty():
		return 0.0
	var best := 0.0
	for sp in mud_spots:
		var c: Vector2 = sp[0]
		var r: Vector2 = sp[1]
		var a: float = sp[2]
		var dx := x - c.x
		var dz := z - c.y
		if absf(dx) > r.x + r.y + 2.0 or absf(dz) > r.x + r.y + 2.0:
			continue
		var qx := (dx * cos(a) + dz * sin(a)) / r.x
		var qz := (-dx * sin(a) + dz * cos(a)) / r.y
		var e := sqrt(qx * qx + qz * qz) + 0.2 * _noise2.get_noise_2d(x * 1.7, z * 1.7)
		best = maxf(best, smoothstep(1.0, 0.6, e))
	return best

## Would a snail come out on ground like this (see surface_mix)? Not on a road, nor in a puddle.
func snail_ground(m: Array) -> bool:
	return m[3] <= 0.3 and m[4] <= 0.55

## True where a snail may crawl or come out.
func snail_ok(x: float, z: float) -> bool:
	return play.grow(-1.0).has_point(Vector2(x, z)) and z <= field_back + 2.2 and walkable(x, z) and not is_solid(x, z)

func _solid_init() -> void:
	_solid_w = int(ceil(play.size.x / SOLID_CELL))
	_solid.resize(_solid_w * int(ceil(play.size.y / SOLID_CELL)))
	_solid.fill(0)

## True inside a prop's footprint or open water, where no snail can be.
func is_solid(x: float, z: float) -> bool:
	var i := int((x - play.position.x) / SOLID_CELL)
	var j := int((z - play.position.y) / SOLID_CELL)
	if i < 0 or j < 0 or i >= _solid_w:
		return false
	var k := j * _solid_w + i
	return k < _solid.size() and _solid[k] != 0

func _solid_set(x: float, z: float) -> void:
	var i := int((x - play.position.x) / SOLID_CELL)
	var j := int((z - play.position.y) / SOLID_CELL)
	if i < 0 or j < 0 or i >= _solid_w:
		return
	var k := j * _solid_w + i
	if k < _solid.size():
		_solid[k] = 1

## Keeps snails out of a box footprint (centre, half size, turned like a node's rotation.y).
func solid_box(c: Vector2, half: Vector2, yaw := 0.0) -> void:
	var r := half.length()
	var cs := cos(yaw)
	var sn := sin(yaw)
	var x := c.x - r
	while x <= c.x + r:
		var z := c.y - r
		while z <= c.y + r:
			var dx := x - c.x
			var dz := z - c.y
			if absf(dx * cs - dz * sn) <= half.x and absf(dx * sn + dz * cs) <= half.y:
				_solid_set(x, z)
			z += SOLID_CELL * 0.5
		x += SOLID_CELL * 0.5

func solid_circle(c: Vector2, r: float) -> void:
	var x := c.x - r
	while x <= c.x + r:
		var z := c.y - r
		while z <= c.y + r:
			if Vector2(x, z).distance_to(c) <= r:
				_solid_set(x, z)
			z += SOLID_CELL * 0.5
		x += SOLID_CELL * 0.5

## Maps with walls (the cellar) say where the floor is.
func walkable(_x: float, _z: float) -> bool:
	return true

## Where feet stand: the ground, or a boardwalk or bridge on top of it.
func floor_y(x: float, z: float) -> float:
	return ground_y(x, z)

## How deep the open water is here (0 on dry land).
func water_depth(x: float, z: float) -> float:
	return maxf(0.0, water_y - ground_y(x, z))

## Something to use with E within reach of the eye, or an empty dictionary.
func interactable(from: Vector3, dir: Vector3) -> Dictionary:
	var best := {}
	var best_d := 3.0
	for it in interactables:
		if bool(it.get("off", false)) or (night_on and it.has("tab") and not Talk.takes(String(it.id))):
			continue                                 # (at night nothing is bought, but whoever is there will talk)
		var p: Vector3 = it.pos
		var d := from.distance_to(p)
		if d > best_d:
			continue
		var to := (p - from).normalized()
		if to.dot(dir) < 0.75 - 0.25 * clampf(1.0 - d / 3.0, 0.0, 1.0):
			continue
		best = it
		best_d = d
	return best

## Here one of us can help the other up to the top of a wall. x: see `walls`; the top has to be Pair.TOP above the ground.
func add_wall(x: Transform3D) -> void:
	interactables.append({"id": "bak:%d" % walls.size(), "pos": x * Vector3(0.10, 0.85, 0.06), "prompt": "prompt_bak"})
	walls.append({"x": x})

## The buyer comes to where the red pin is on the map. True if his pitch has to be set up again.
func set_place(_id: String) -> bool:
	return false

func _night_changed() -> void:
	pass

## Who is at home, and what have they come for? (only the base has people: folk.gd)
func refresh_folk() -> void:
	pass

## A spot of the buyer's pitch, measured from the middle of his table.
func stall(x: float, z: float) -> Vector3:
	var p := scale_pos + Vector3(x, 0, z).rotated(Vector3.UP, stall_yaw)
	p.y = ground_y(p.x, p.z)
	return p

## The share of the usual snails that come out round here.
func snail_k_at(_p: Vector3) -> float:
	return snail_k

## The rare ones that live round here.
## In the light of the village's street lamps, where the deer does not dare to go.
func lit_at(_p: Vector3) -> bool:
	return false

func rare_at(_p: Vector3) -> Array:
	return rare

## Shallow water for a snail that lives in it (INF: there is none about).
func water_spot(r: RandomNumberGenerator, _near: Vector3) -> Vector3:
	return water_snail_spot(r)

## Where the hedgehog or the deer comes out: well away from everyone (INF: not now).
func beast_spot(r: RandomNumberGenerator, pickers: Array, away: float) -> Vector3:
	var best := Vector3.INF
	var best_d := -1.0
	for i in 30:
		var c := snail_spot(r)
		var d := INF
		for p in pickers:
			d = minf(d, (p as Vector3).distance_to(c))
		if d > best_d:
			best_d = d
			best = c
		if d > away:
			break
	return best

## A thing got used (every machine runs this when the host says so).
func use(_id: String) -> void:
	pass

# --- a place under the ground that belongs to this world (the valley's cellar) ------------------------

signal air_changed                 # our eyes went from the one air into the other: under the ground or out of it

## It is made now, if it has not been yet.
func dig() -> void:
	pass

## Is this spot under the ground?
func is_under(_p: Vector3) -> bool:
	return false

## Is there a sky over any of it? (`outdoors` says whether there is one over our own head.)
func has_sky() -> bool:
	return outdoors

## Where somebody at `from` has to go first on their way to `to`.
func way(_from: Vector3, to: Vector3) -> Vector3:
	return to

## And how far that is altogether.
func far(from: Vector3, to: Vector3) -> float:
	return from.distance_to(to)

## The spot on grandpa's map for a place: what is under the ground is drawn where one goes down.
func on_map(p: Vector3) -> Vector3:
	return p

## Somewhere down there that snails like.
func low_spot(r: RandomNumberGenerator) -> Vector3:
	return snail_spot(r)

## Where the torn page `id` is still waiting to be found (INF: not here, or found already).
func page_at(id: String) -> Vector3:
	return pages.waiting(id) if pages else Vector3.INF

func refresh_pages() -> void:
	if pages:
		pages.refresh()

# --- shape of the land ----------------------------------------------------------------------

func forest_edge(x: float) -> float:
	return -12.5 + 2.6 * sin(x * 0.083) + 1.6 * sin(x * 0.21 + 1.0)

func _track_dist(x: float, z: float) -> float:
	var best := 999.0
	var p := Vector2(x, z)
	for i in TRACK.size() - 1:
		var a: Vector2 = TRACK[i]
		var b: Vector2 = TRACK[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best

## A farm track with wheel ruts here: (metres from its middle, metres along it, its direction x and z).
## Far from any track the first is 99.
func _track_at(x: float, z: float) -> Vector4:
	var p := Vector2(x, z)
	var out := NO_TRACK
	if not farm_track or absf(x + 19.0) > 9.0:
		return out
	var best := 4.0
	var before := 0.0
	for i in TRACK.size() - 1:
		var a: Vector2 = TRACK[i]
		var ab: Vector2 = TRACK[i + 1] - a
		var n := ab.length()
		var d := ab / n
		var t := (p - a).dot(d)
		var q := p.distance_to(a + d * clampf(t, 0.0, n))
		if q < best:
			best = q
			out = Vector4((p - a).dot(Vector2(-d.y, d.x)), before + t, d.x, d.y)
		before += n
	return out

## Water that shows on the ground besides what surface_mix() says: along the ruts of a track.
func _rut_water(x: float, z: float, lat: float) -> float:
	return smoothstep(track_gauge + 0.85, track_gauge + 0.35, absf(lat)) * smoothstep(-0.3, 0.35, _noise.get_noise_2d(x * 3.0, z * 3.0)) * 0.85

func height(x: float, z: float) -> float:
	return _height(x, z) - 0.07 * deep_mud(x, z)

func _height(x: float, z: float) -> float:
	var h := 0.38 * _noise.get_noise_2d(x, z) + 0.1 * _noise2.get_noise_2d(x, z)
	h += clampf((-z - 4.0) * 0.035, -0.25, 1.6)
	# far surroundings rise into hills
	var out := maxf(maxf(absf(x) - 55.0, -z - 45.0), 0.0)
	h += pow(out / 40.0, 1.6) * 9.0 * (0.6 + 0.4 * _noise.get_noise_2d(x * 0.4, z * 0.4))
	if z > 45.0:
		h += (z - 45.0) * 0.015 * (1.0 + _noise.get_noise_2d(x * 0.2, z * 0.2))
	# the ditch along the road, filled in where the buyer's pull-off crosses it
	var pad_k := _pad_k(x, z)
	h -= 0.55 * exp(-pow((z - DITCH_Z) / 1.15, 2.0)) * (1.0 - pad_k)
	# dirt track: slightly sunk, with two ruts
	var td := _track_dist(x, z)
	if td < 2.0:
		h -= 0.06 * (1.0 - td / 2.0) + 0.04 * exp(-pow((td - 0.65) / 0.16, 2.0))
	# road and gravel pad are level
	var road_k := smoothstep(25.8, 27.0, z) * (1.0 - smoothstep(33.2, 34.6, z))
	var road_h := 0.18 - 0.03 * pow((z - ROAD_Z) / 3.0, 2.0)
	h = lerpf(h, road_h, road_k)
	h = lerpf(h, 0.12, pad_k * (1.0 - road_k))
	return h

## Long grass and weeds (0..1): by the ditch and along the forest.
func _tall_grass(x: float, z: float) -> float:
	return exp(-pow((z - DITCH_Z) / 1.6, 2.0)) * (1.0 - _pad_k(x, z)) + 0.6 * smoothstep(3.0, 0.0, absf(z - forest_edge(x) - 1.5))

## Where meadow flowers grow.
func _flowers_ok(x: float, z: float) -> bool:
	return z > forest_edge(x) + 3.0 and z < DITCH_Z - 2.0

## The short grass carpet near the players (0..1).
func _carpet_k(x: float, z: float) -> float:
	return 1.0 - _pad_k(x, z)

func _pad_k(x: float, z: float) -> float:
	var kx := smoothstep(PAD.position.x - 1.5, PAD.position.x, x) * (1.0 - smoothstep(PAD.end.x, PAD.end.x + 1.5, x))
	var kz := smoothstep(PAD.position.y - 1.5, PAD.position.y, z)
	return kx * kz

## Ground mix at a point: r mud, g grass, b leaf litter, a road; and puddle (0..1).
func surface_mix(x: float, z: float) -> Array:
	var m := _mix(x, z)
	var d := deep_mud(x, z)
	if d > 0.0:
		m[0] = float(m[0]) + d * 1.6
		m[1] = float(m[1]) * (1.0 - d)
		m[2] = float(m[2]) * (1.0 - d * 0.85)
		m[4] = maxf(float(m[4]), d * smoothstep(-0.25, 0.45, _noise.get_noise_2d(x * 2.6, z * 2.6)) * 0.9)
	return m

func _mix(x: float, z: float) -> Array:
	var mud := 0.0
	var grass := 1.0
	var leaves := 0.0
	var road := 0.0
	var puddle := 0.0
	var n := _noise2.get_noise_2d(x * 2.3, z * 2.3)
	var edge := forest_edge(x)
	var fk := smoothstep(edge + 2.5, edge - 3.0, z)
	leaves = fk
	grass = 1.0 - fk * 0.85
	mud += smoothstep(0.35, 0.7, n) * 0.6 * (1.0 - fk)
	var td := _track_dist(x, z)
	if td < 2.2:
		var rut := exp(-pow((td - 0.65) / 0.3, 2.0))
		mud += (1.0 - td / 2.2) * 0.8 + rut
		# a strip of grass between the ruts, more of it again towards the edges
		grass *= maxf(0.2 + td / 2.2 * 0.6, 0.75 * smoothstep(0.55, 0.1, td)) * (1.0 - 0.7 * rut)
		puddle = maxf(puddle, rut * smoothstep(-0.2, 0.4, _noise.get_noise_2d(x * 3.0, z * 3.0)))
	var dk := exp(-pow((z - DITCH_Z) / 0.9, 2.0))
	mud += dk * 0.7
	puddle = maxf(puddle, dk * smoothstep(0.0, 0.5, _noise.get_noise_2d(x * 1.5, z)) * (1.0 - _pad_k(x, z)))
	var pk := _pad_k(x, z)
	if pk > 0.0:
		mud += pk * 1.2
		road += pk * 0.6
		grass *= 1.0 - pk
		puddle = maxf(puddle, pk * smoothstep(0.2, 0.6, _noise.get_noise_2d(x * 2.0, z * 2.0)))
	var rk := smoothstep(26.2, 27.0, z) * (1.0 - smoothstep(33.4, 34.2, z))
	road = maxf(road, rk)
	if rk > 0.0:
		grass *= 1.0 - rk
		mud *= 1.0 - rk
		leaves *= 1.0 - rk
	# trampled ring around the well and the van
	var wd := Vector2(x, z).distance_to(Vector2(WELL_POS.x, WELL_POS.z))
	if wd < 3.5:
		mud += (1.0 - wd / 3.5) * 0.9
		puddle = maxf(puddle, smoothstep(2.0, 0.8, wd) * 0.7)
	return [maxf(mud, 0.0), maxf(grass, 0.0), maxf(leaves, 0.0), road, puddle]

func ground_y(x: float, z: float) -> float:
	var fx := (x - inner.position.x) / STEP
	var fz := (z - inner.position.y) / STEP
	if fx < 0.0 or fz < 0.0 or fx >= _hw - 1 or fz >= _hd - 1:
		return height(x, z)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var h00 := _heights[iz * _hw + ix]
	var h10 := _heights[iz * _hw + ix + 1]
	var h01 := _heights[(iz + 1) * _hw + ix]
	var h11 := _heights[(iz + 1) * _hw + ix + 1]
	# same split as the mesh triangles
	if tx + tz <= 1.0:
		return h00 + (h10 - h00) * tx + (h01 - h00) * tz
	return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)

func ground_normal(x: float, z: float) -> Vector3:
	var e := 0.25
	var hx := ground_y(x + e, z) - ground_y(x - e, z)
	var hz := ground_y(x, z + e) - ground_y(x, z - e)
	return Vector3(-hx, 2.0 * e, -hz).normalized()

## "mud", "road", "leaves" or "grass", for footsteps and speed (in the valley also "dirt": a cart road
## trodden hard, and "wood": planks).
func surface(x: float, z: float) -> String:
	var m := surface_mix(x, z)
	if m[3] > 0.6:
		return "road"
	if m[0] > 0.75 or m[4] > 0.5:
		return "mud"
	if m[2] > 0.6:
		return "leaves"
	return "grass"

func in_play(x: float, z: float) -> bool:
	return play.has_point(Vector2(x, z))

# --- atmosphere --------------------------------------------------------------------------

static var _cloud_shape: NoiseTexture2D
static var _cloud_detail: NoiseTexture2D

## Tileable noise for the sky shader: soft fractal forms, and cell noise for the billowed edges.
## Made once (on a worker thread, by NoiseTexture2D) and shared by every map.
static func _cloud_tex(detail: bool) -> NoiseTexture2D:
	if detail and _cloud_detail:
		return _cloud_detail
	if not detail and _cloud_shape:
		return _cloud_shape
	var n := FastNoiseLite.new()
	n.seed = 77 if detail else 41
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	var t := NoiseTexture2D.new()
	t.seamless = true
	t.generate_mipmaps = true
	if detail:
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		n.frequency = 0.045
		n.fractal_octaves = 3
		t.invert = true
		t.width = 256
		t.height = 256
	else:
		n.noise_type = FastNoiseLite.TYPE_PERLIN
		n.frequency = 0.012
		n.fractal_octaves = 6
		n.fractal_gain = 0.5
		t.width = 512
		t.height = 512
	t.noise = n
	if detail:
		_cloud_detail = t
	else:
		_cloud_shape = t
	return t

func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	Game.breathe()
	sky_mat.set_shader_parameter("shape_tex", _cloud_tex(false))
	sky_mat.set_shader_parameter("detail_tex", _cloud_tex(true))
	if outdoors:
		_our_water(Gear.mat("viz"))
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	# the clouds drift, so the reflections follow them, a few faces a frame
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.4
	env.ssao_detail = 0.2
	env.ssao_sharpness = 0.7
	env.ssao_light_affect = 0.2
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(1, 0.6)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(5, 0.8)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.003
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.25
	env.volumetric_fog_enabled = true
	_vfog_ok = true
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_ambient_inject = 0.35
	env.volumetric_fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.22
	env.adjustment_contrast = 1.06
	Game.breathe()
	cam_attr = CameraAttributesPractical.new()
	cam_attr.dof_blur_far_enabled = true
	cam_attr.dof_blur_far_distance = 32.0
	cam_attr.dof_blur_far_transition = 40.0
	cam_attr.dof_blur_amount = 0.07
	Game.breathe()
	if not own_air:
		return
	_we = WorldEnvironment.new()
	_we.environment = env
	if not Game.nan_guard_off:
		var comp := Compositor.new()
		comp.compositor_effects = [NanGuard.new()]
		_we.compositor = comp
	Game.breathe()
	_we.camera_attributes = cam_attr
	Game.breathe()
	add_child(_we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	# plain filtered shadows: angular-distance (PCSS) ones come out grainy on things close to the eye
	sun.shadow_blur = 1.2
	sun.shadow_normal_bias = 1.6
	sun.light_angular_distance = 0.0
	sun.light_volumetric_fog_energy = 0.7
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.light_energy = 0.0
	moon.rotation = Vector3(deg_to_rad(-40), deg_to_rad(150), 0)
	# no moon shadows: under the trees they made the forest too dark to find anything in
	moon.shadow_enabled = false
	moon.light_specular = 0.35
	moon.light_volumetric_fog_energy = 0.6
	add_child(moon)

## The graphics settings that live in this world: SSAO, glow, volumetric fog, the sun's shadows
## and the shadows of the lamps placed around the map.
func apply_quality() -> void:
	if env == null:
		return
	var st := Game.settings
	var q := clampi(int(st.shadows), 0, 4)
	env.ssao_enabled = bool(st.ssao)
	env.glow_enabled = bool(st.glow)
	env.volumetric_fog_enabled = bool(st.vfog) and _vfog_ok
	env.adjustment_brightness = clampf(float(st.bright), 0.6, 1.6)
	for m: ShaderMaterial in water_mats:
		if m.has_meta("water"):
			water_look(m)
	if sun:
		sun.shadow_enabled = q > 0
		sun.directional_shadow_max_distance = [40.0, 40.0, 50.0, 60.0, 80.0][q]
		# the low sun shines through whole rows of trees, and every split draws them all again
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q == 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_split_1 = 0.1 if q == 4 else 0.22
	for l in find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D:
			continue
		var light := l as Light3D
		if not light.has_meta("shadow0"):
			light.set_meta("shadow0", light.shadow_enabled)
		light.shadow_enabled = bool(light.get_meta("shadow0")) and q >= 2

const KEYS := [
	# k, sun elevation, sun colour, sun energy, ambient colour, ambient energy, zenith, horizon, fog colour, night, exposure
	[0.0, 13.0, Color(1.0, 0.74, 0.44), 2.8, Color(0.70, 0.67, 0.66), 1.05, Color(0.36, 0.48, 0.7), Color(1.0, 0.72, 0.45), Color(0.95, 0.72, 0.52), 0.0, 1.0],
	[0.16, 5.0, Color(1.0, 0.56, 0.28), 2.0, Color(0.60, 0.54, 0.62), 1.0, Color(0.26, 0.32, 0.58), Color(1.0, 0.55, 0.32), Color(0.88, 0.55, 0.42), 0.05, 1.05],
	[0.28, -2.5, Color(0.95, 0.38, 0.25), 0.25, Color(0.34, 0.34, 0.50), 0.58, Color(0.12, 0.16, 0.36), Color(0.6, 0.34, 0.36), Color(0.38, 0.32, 0.45), 0.35, 1.15],
	[0.42, -9.0, Color(0.6, 0.4, 0.5), 0.0, Color(0.16, 0.2, 0.34), 0.36, Color(0.035, 0.055, 0.13), Color(0.13, 0.13, 0.22), Color(0.12, 0.14, 0.22), 0.85, 1.3],
	[1.0, -16.0, Color(0.5, 0.5, 0.6), 0.0, Color(0.12, 0.15, 0.27), 0.33, Color(0.015, 0.022, 0.055), Color(0.06, 0.07, 0.12), Color(0.07, 0.08, 0.14), 1.0, 1.35],
]

## k: how far into the outing (0 = golden dusk, 1 = deep night).
func set_time(k: float) -> void:
	_time_k = clampf(k, 0.0, 1.0)
	var a: Array = KEYS[0]
	var b: Array = KEYS[KEYS.size() - 1]
	for i in KEYS.size() - 1:
		if _time_k >= KEYS[i][0] and _time_k <= KEYS[i + 1][0]:
			a = KEYS[i]
			b = KEYS[i + 1]
			break
	var t: float = 0.0 if b[0] == a[0] else (_time_k - a[0]) / (b[0] - a[0])
	t = t * t * (3.0 - 2.0 * t)
	var elev: float = lerpf(a[1], b[1], t)
	var overcast := clampf(_rain * 1.1, 0.0, 0.85)
	sun.rotation = Vector3(deg_to_rad(-elev), deg_to_rad(-78.0), 0)
	sun.light_color = (a[2] as Color).lerp(b[2], t)
	sun.light_energy = lerpf(a[3], b[3], t) * (1.0 - overcast * 0.6) * light_k
	sun.visible = sun.light_energy > 0.01
	env.ambient_light_color = (a[4] as Color).lerp(b[4], t)
	env.ambient_light_energy = lerpf(a[5], b[5], t) * (0.45 + 0.55 * light_k)
	var night: float = lerpf(a[9], b[9], t)
	moon.light_energy = 0.16 * night * (1.0 - overcast * 0.5) * light_k
	var zen: Color = (a[6] as Color).lerp(b[6], t)
	var hor: Color = (a[7] as Color).lerp(b[7], t)
	var grey := Color(0.4, 0.42, 0.46) * (1.0 - night * 0.85)
	_sky_set("zenith", zen.lerp(grey, overcast * 0.45))
	_sky_set("horizon", hor.lerp(grey * 1.2, overcast * 0.35))
	_sky_set("sun_col", sun.light_color)
	_sky_set("cloud_lit", (a[7] as Color).lerp(b[7], t).lightened(0.2))
	_sky_set("cloud_dark", zen.lerp(Color(0.2, 0.2, 0.25), 0.5) * (1.0 - night * 0.6))
	_sky_set("night", night)
	_sky_set("ground_col", hor * 0.15)
	_sky_set("sun_dir", sun.transform.basis.z.normalized())
	_sky_set("moon_dir", moon.transform.basis.z.normalized())
	var fog: Color = (a[8] as Color).lerp(b[8], t)
	# a real fog: grey rather than dark, and thick enough to lose somebody in
	fog = fog.lerp(Color(0.66, 0.68, 0.72).lerp(Color(0.235, 0.262, 0.305), night), _fog * 0.92)
	env.fog_light_color = fog
	env.fog_density = (0.0018 + 0.0035 * _rain + 0.002 * night) * fog_k + 0.082 * _fog
	env.fog_aerial_perspective = 0.35 * (1.0 - _fog)
	var lin := fog.srgb_to_linear()
	sky_mat.set_shader_parameter("mist", Vector4(lin.r, lin.g, lin.b, _fog * 0.97))
	env.volumetric_fog_albedo = fog.lerp(Color(0.8, 0.82, 0.86), 0.5)
	env.volumetric_fog_density = (0.0025 + 0.004 * _rain + 0.004 * night) * fog_k + 0.020 * _fog
	# (in the fog it gives as much light as it takes, or whatever is far off would turn black in it)
	env.volumetric_fog_emission = (fog * 0.06).srgb_to_linear().lerp(lin * env.volumetric_fog_density, _fog).linear_to_srgb()
	env.tonemap_exposure = lerpf(a[10], b[10], t)
	var amb := env.ambient_light_color.srgb_to_linear() * env.ambient_light_energy
	for wm: ShaderMaterial in water_mats:
		wm.set_shader_parameter("skylight", Vector3(amb.r, amb.g, amb.b))
	# the trees round open water, as it mirrors them: leaves in what light there is, a little haze over them
	amb += sun.light_color.srgb_to_linear() * sun.light_energy * 0.08
	var hz := fog.srgb_to_linear() * 0.045
	_sky_set("bank", Vector3(amb.r * 0.055 + hz.r, amb.g * 0.085 + hz.g, amb.b * 0.035 + hz.b), true)
	_blur = lerpf(32.0, 18.0, night)
	cam_attr.dof_blur_far_distance = 420.0 if far_view else _blur

## A value of the sky, for the sky itself and for the open water that mirrors it.
func _sky_set(what: String, v: Variant, water_only := false) -> void:
	if not water_only:
		sky_mat.set_shader_parameter(what, v)
	for m: ShaderMaterial in water_mats:
		if m.get_meta("sky", false):
			m.set_shader_parameter(what, v)

# --- open water (shaders/water.gdshaderinc) --------------------------------------------------------

const RINGS := 24
static var _water_t := 0.0         # the clock its rings go by
static var _water_f := -1
static var _rings := PackedVector4Array()
static var _ring_i := 0
var _rings_new := false
var _waded := {}                   # who -> [where they last stirred it, when]

## A material for open water. kind: "water", "water_hull" (a boat may lie on it) or "water_in" (under a roof);
## flow: how fast it runs along its ribbon (m/s, 0: it stands); murk: what its depths send back of the light;
## drinks: how much of each colour a metre of it swallows; chop: how much the wind gets at it.
func open_water(kind: String, flow: float, murk: Vector3, drinks: Vector3, chop := 1.0, banks := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	water_look(m, kind)
	m.set_shader_parameter("flow", flow)
	m.set_shader_parameter("murk", murk)
	m.set_shader_parameter("drinks", drinks)
	m.set_shader_parameter("chop", chop)
	m.set_shader_parameter("banks", banks)
	_our_water(m)
	return m

## It lies under this world's sky.
func _our_water(m: ShaderMaterial) -> void:
	if m in water_mats:
		return
	if m.get_meta("water") != "water_in":
		m.set_meta("sky", true)
		for t in ["shape_tex", "detail_tex"]:
			m.set_shader_parameter(t, sky_mat.get_shader_parameter(t))
	water_mats.append(m)

## Makes open water of a material, as it is drawn on this machine.
static func water_look(m: ShaderMaterial, kind := "") -> void:
	if kind != "":
		m.set_meta("water", kind)
		m.render_priority = -1             # whatever else one can see through hangs over it
		m.set_shader_parameter("hullam", load("res://assets/textures/hullam.png"))
	m.shader = load("res://shaders/%s%s.gdshader" % [m.get_meta("water"), "" if bool(Game.settings.fine_water) else "_plain"])

## Something stirs the water at a place: a ring runs out from there.
func ring(at: Vector3, strength: float) -> void:
	if water_mats.is_empty() or strength < 0.02:
		return
	if _rings.is_empty():
		_rings.resize(RINGS)
	_rings[_ring_i] = Vector4(at.x, at.z, _water_t, strength)
	_ring_i = (_ring_i + 1) % RINGS
	_rings_new = true

func _ripple(dt: float) -> void:
	if _water_f != Engine.get_process_frames():
		_water_f = Engine.get_process_frames()
		_water_t += dt
		RenderingServer.global_shader_parameter_set("water_now", _water_t)
	if _rings_new:
		_rings_new = false
		for m: ShaderMaterial in water_mats:
			if m.has_meta("water"):
				m.set_shader_parameter("rings", _rings)

## Somebody's feet are at p. In the water every step sends out a ring, and nobody stands in it quite still.
func _wade(who: Variant, p: Vector3, big: float) -> void:
	if water_mats.is_empty():
		return
	var d := water_depth(p.x, p.z)
	if d < 0.02 or p.y > ground_y(p.x, p.z) + 0.25:
		_waded.erase(who)
		return
	var k := big * clampf(d / 0.15, 0.25, 1.0)
	if not _waded.has(who):
		_waded[who] = [p, _water_t]          # in it with both feet
		ring(p, 1.3 * k)
		return
	var last: Array = _waded[who]
	var go := Vector2(p.x - (last[0] as Vector3).x, p.z - (last[0] as Vector3).z)
	if go.length() > 0.40:
		var side := Vector3(-go.y, 0.0, go.x).normalized() * (0.10 if _ring_i % 2 == 0 else -0.10)
		ring(p + side, k * clampf(0.35 + 0.5 * go.length() / maxf(0.05, _water_t - float(last[1])) / 1.4, 0.4, 1.15))
	elif _water_t - float(last[1]) > 1.7:
		ring(p + Vector3(randf_range(-0.12, 0.12), 0.0, randf_range(-0.12, 0.12)), 0.20 * k)
	else:
		return
	_waded[who] = [p, _water_t]

func look_far(on: bool) -> void:
	far_view = on
	cam_attr.dof_blur_far_distance = 420.0 if on else _blur

func night_factor() -> float:
	return clampf((_time_k - 0.2) / 0.25, 0.0, 1.0)

func set_rain(r: float) -> void:
	_rain = clampf(r, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("rain_amount", clampf(0.35 + _rain, 0.0, 1.0))
	_wind_to = (0.30 + _rain * 0.62 + 0.30 * _storm - 0.22 * _fog) * wind_k
	if rain_fx:
		rain_fx.amount_ratio = clampf(_rain * 1.1 - 0.08, 0.0, 1.0)
		rain_fx.emitting = rain_fx.amount_ratio > 0.01
	_sky_set("cloud_cover", 0.35 + _rain * 0.55)
	set_time(_time_k)

var _storm := 0.0
var _fog := 0.0

## A thunderstorm passing over, or fog lying on the land: how much of each there is right now (0..1).
func set_sky(storm: float, fog: float) -> void:
	if absf(storm - _storm) < 0.003 and absf(fog - _fog) < 0.003:
		return
	_storm = storm
	_fog = fog
	set_rain(_rain)

## The air moves on (see shaders/wind.gdshaderinc). How hard it blows changes slowly, and how far it has
## come is added up frame by frame: so nothing the wind moves ever jumps.
func _blow(dt: float) -> void:
	var lull := 0.88 + 0.12 * sin(_air.y * 0.11) * sin(_air.y * 0.047 + 1.0)
	wind = move_toward(wind, _wind_to * lull, dt * 0.09) if wind >= 0.0 else _wind_to
	_air.x = fposmod(_air.x + dt * (1.0 + 5.4 * wind), 448.0)
	_air.y = fposmod(_air.y + dt * (0.75 + 0.60 * wind), TAU * 1000.0)
	_air.z = fposmod(_air.z + dt * (0.80 + 1.00 * wind), TAU * 1000.0)
	RenderingServer.global_shader_parameter_set("wind_strength", wind)
	RenderingServer.global_shader_parameter_set("wind_go", Vector4(_air.x, _air.y, _air.z, 0.0))
	# the rain comes down slanting before it
	if rain_fx and absf(wind - _slant) > 0.03:
		_slant = wind
		(rain_fx.process_material as ParticleProcessMaterial).direction = Vector3(0.910 * (0.03 + 0.30 * wind), -1.0, 0.4146 * (0.03 + 0.30 * wind))

func set_season_night(n: int) -> void:
	_night_n = n
	if fireflies:
		fireflies.emitting = n >= 14

func lightning() -> void:
	_flash = 1.0
	_flash_t = 0.0

func set_players(positions: Array) -> void:
	people = positions
	for i in Net.MAX_PLAYERS:
		var v := Vector4(0, -100, 0, 0)
		if i < positions.size():
			var p: Vector3 = positions[i]
			v = Vector4(p.x, p.y, p.z, 1)
		RenderingServer.global_shader_parameter_set("pp%d" % i, v)
	_walkers(positions)

# --- trodden grass ---------------------------------------------------------------------------
# Where people and deer walk the grass stays down for a while (see Cover): one pass leaves a faint
# line that is gone in a minute or two, a way walked again and again becomes a path.

const TREAD_UP := 270.0            # seconds until flat grass stands again
var _trod := PackedInt32Array()    # cells of tread_img that are not standing yet
var _trod_in := {}                 # the same as a set
var _trod_i := 0
var _trod_last := {}               # who -> where their last step was
var _trod_new := false             # steps the graphics card has not seen yet
var _trod_t := 0.0
var _trod_up := 0.0

func _walkers(positions: Array) -> void:
	for i in positions.size():
		step_at(i, positions[i], 0.34, 0.3)

## Somebody or something (`who` is any key) is at p. Leaves trodden grass once it has moved a step.
func step_at(who: Variant, p: Vector3, amount: float, r: float) -> void:
	_wade(who, p, r / 0.3)
	if tread_tex == null:
		return
	var last: Vector3 = _trod_last.get(who, Vector3.INF)
	var d := Vector2(p.x - last.x, p.z - last.z)
	if last != Vector3.INF and d.length() < 0.17:
		return
	_trod_last[who] = p
	# just placed there, or walking on planks
	if last == Vector3.INF or d.length() > 2.0 or p.y > ground_y(p.x, p.z) + 0.3:
		return
	tread(Vector2(p.x, p.z), d.normalized(), amount, r)

func tread(at: Vector2, dir: Vector2, amount: float, r: float) -> void:
	var c := (at - inner.position) * 4.0
	var rr := r * 4.0
	var w := tread_img.get_width()
	for y in range(maxi(0, int(c.y - rr)), mini(tread_img.get_height(), int(c.y + rr) + 1)):
		for x in range(maxi(0, int(c.x - rr)), mini(w, int(c.x + rr) + 1)):
			var q := Vector2(x + 0.5, y + 0.5).distance_to(c) / rr
			if q >= 1.0:
				continue
			var a := amount * (1.0 - q * q)
			var px := tread_img.get_pixel(x, y)
			# it lies the way the last feet went
			var lie := (Vector2(px.b, px.a) * 2.0 - Vector2.ONE).lerp(dir, clampf(a / maxf(0.05, px.g + a), 0.0, 1.0))
			tread_img.set_pixel(x, y, Color(px.r, minf(1.0, px.g + a), lie.x * 0.5 + 0.5, lie.y * 0.5 + 0.5))
			var i := y * w + x
			if not _trod_in.has(i):
				_trod_in[i] = true
				_trod.push_back(i)
	_trod_new = true

## Lets trodden grass rise again, a few cells at a time, and sends the map to the graphics card.
func _rise(dt: float) -> void:
	_trod_t += dt
	_trod_up += dt
	if _trod_t < 0.12 or _trod.is_empty():
		return
	# each cell comes round every 3 seconds or so
	var n := mini(_trod.size(), int(ceil(_trod.size() * _trod_t / 3.0)))
	var less := 3.0 / TREAD_UP
	var w := tread_img.get_width()
	for q in n:
		if _trod.is_empty():
			break
		_trod_i = _trod_i % _trod.size()
		var i := _trod[_trod_i]
		var px := tread_img.get_pixel(i % w, i / w)
		px.g = maxf(0.0, px.g - less)
		tread_img.set_pixel(i % w, i / w, px)
		if px.g <= 0.0:
			_trod_in.erase(i)
			_trod[_trod_i] = _trod[_trod.size() - 1]
			_trod.resize(_trod.size() - 1)
		else:
			_trod_i += 1
	if _trod_new or _trod_up > 1.0:
		tread_tex.update(tread_img)
		_trod_new = false
		_trod_up = 0.0
	_trod_t = 0.0

func follow(cam_pos: Vector3) -> void:
	if rain_fx:
		rain_fx.global_position = cam_pos + Vector3(0, 9, 0)
	if fireflies:
		fireflies.global_position = cam_pos

func _process(dt: float) -> void:
	_blow(dt)
	_ripple(dt)
	if tread_tex:
		_rise(dt)
	if _flash > 0.0:
		_flash_t += dt
		var f := 0.0
		if _flash_t < 0.08 or (_flash_t > 0.18 and _flash_t < 0.26):
			f = 1.0
		elif _flash_t < 0.7:
			f = 0.3 * (1.0 - _flash_t / 0.7)
		else:
			_flash = 0.0
		_sky_set("flash", f)
		moon.light_energy = (0.16 * night_factor() + f * 2.5) * light_k

# --- terrain -------------------------------------------------------------------------------

func _terrain() -> void:
	_hw = int(inner.size.x / STEP) + 1
	_hd = int(inner.size.y / STEP) + 1
	_heights.resize(_hw * _hd)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uv2 := PackedVector2Array()
	var uv := PackedVector2Array()
	var tan := PackedFloat32Array()
	uv.resize(_hw * _hd)
	tan.resize(_hw * _hd * 4)
	_mix_w.resize(_hw * _hd)
	verts.resize(_hw * _hd)
	norms.resize(_hw * _hd)
	cols.resize(_hw * _hd)
	uv2.resize(_hw * _hd)
	for j in _hd:
		var z := inner.position.y + j * STEP
		for i in _hw:
			var x := inner.position.x + i * STEP
			var h := height(x, z)
			_heights[j * _hw + i] = h
			verts[j * _hw + i] = Vector3(x, h, z)
			var m := surface_mix(x, z)
			cols[j * _hw + i] = Color(m[0], m[1], m[2], m[3])
			var q := j * _hw + i
			_mix_w[q] = Vector2(m[4], deep_mud(x, z))
			uv2[q] = _mix_w[q]
			var tr := _track_at(x, z)
			uv[q] = Vector2(tr.x, tr.y)
			tan[q * 4] = tr.z
			tan[q * 4 + 2] = tr.w
			tan[q * 4 + 3] = 1.0
			if absf(tr.x) < 2.0:
				uv2[q].x = maxf(uv2[q].x, _rut_water(x, z, tr.x))
	_mix_c = cols
	for j in _hd:
		for i in _hw:
			var hl := _heights[j * _hw + maxi(i - 1, 0)]
			var hr := _heights[j * _hw + mini(i + 1, _hw - 1)]
			var hd := _heights[maxi(j - 1, 0) * _hw + i]
			var hu := _heights[mini(j + 1, _hd - 1) * _hw + i]
			norms[j * _hw + i] = Vector3(hl - hr, 2.0 * STEP, hd - hu).normalized()
	var idx := PackedInt32Array()
	idx.resize((_hw - 1) * (_hd - 1) * 6)
	var k := 0
	for j in _hd - 1:
		for i in _hw - 1:
			var a := j * _hw + i
			idx[k] = a
			idx[k + 1] = a + 1
			idx[k + 2] = a + _hw
			idx[k + 3] = a + 1
			idx[k + 4] = a + _hw + 1
			idx[k + 5] = a + _hw
			k += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TANGENT] = tan
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var gm := ground_mat()
	var g := MeshLib.mi(mesh, gm, Vector3.ZERO, Vector3.ZERO, false)
	add_child(g)
	# collision: 1 m height field over the detailed area
	var cw := int(inner.size.x) + 1
	var cd := int(inner.size.y) + 1
	var data := PackedFloat32Array()
	data.resize(cw * cd)
	for j in cd:
		for i in cw:
			data[j * cw + i] = _heights[(j * 2) * _hw + i * 2]
	var shape := HeightMapShape3D.new()
	shape.map_width = cw
	shape.map_depth = cd
	shape.map_data = data
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	body.add_to_group("ground")
	cs.shape = shape
	body.add_child(cs)
	body.position = Vector3(inner.get_center().x, 0, inner.get_center().y)
	add_child(body)

## The terrain material: the hand-made ground textures, shared by the near and far terrain.
var _ground_mat: ShaderMaterial

func ground_mat() -> ShaderMaterial:
	if _ground_mat:
		return _ground_mat
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = load("res://shaders/ground.gdshader")
	for t in ["grass", "mud", "litter", "road"]:
		_ground_mat.set_shader_parameter(t + "_col", load("res://assets/textures/%s_col.png" % t))
		_ground_mat.set_shader_parameter(t + "_nrm", load("res://assets/textures/%s_nrm.png" % t))
	_ground_mat.set_shader_parameter("grass_tint", grass_tint)
	_ground_mat.set_shader_parameter("litter_tint", litter_tint)
	_ground_mat.set_shader_parameter("gauge", track_gauge)
	return _ground_mat

## Each map can shift the colour of its grass and leaf litter.
var grass_tint := Color(1, 1, 1)
var track_gauge := 0.65            # from the middle of a farm track to each of its ruts
var litter_tint := Color(1, 1, 1)

func _far_terrain() -> void:
	var step := 4.0
	var x0 := -260.0
	var z0 := -220.0
	var nx := 131
	var nz := 121
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hv := PackedFloat32Array()
	hv.resize(nx * nz)
	for j in nz:
		for i in nx:
			hv[j * nx + i] = height(x0 + i * step, z0 + j * step)
	for j in nz - 1:
		for i in nx - 1:
			var cx := x0 + (i + 0.5) * step
			var cz := z0 + (j + 0.5) * step
			if inner.grow(-1.0).has_point(Vector2(cx, cz)):
				continue
			var q := [[i, j], [i + 1, j], [i, j + 1], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			for c in q:
				var x: float = x0 + c[0] * step
				var z: float = z0 + c[1] * step
				var h := hv[c[1] * nx + c[0]]
				var hl := hv[c[1] * nx + maxi(c[0] - 1, 0)]
				var hr := hv[c[1] * nx + mini(c[0] + 1, nx - 1)]
				var hd := hv[maxi(c[1] - 1, 0) * nx + c[0]]
				var hu := hv[mini(c[1] + 1, nz - 1) * nx + c[0]]
				st.set_normal(Vector3(hl - hr, 2.0 * step, hd - hu).normalized())
				st.set_color(_far_col(x, z))
				st.set_uv2(Vector2(0, 0))
				st.set_uv(Vector2(99, 0))
				st.set_tangent(Plane(1, 0, 0, 1))
				st.add_vertex(Vector3(x, h - 0.02, z))
	add_child(MeshLib.mi(st.commit(), ground_mat(), Vector3.ZERO, Vector3.ZERO, false))

## Ground colour far away: the road, ploughed fields beyond it, the forest floor.
func _far_col(x: float, z: float) -> Color:
	var road := 1.0 if (z > 26.6 and z < 33.6) else 0.0
	var field := 0.0
	if z > 40.0:
		field = 0.5 + 0.5 * sin(x * 0.09 + floor(z / 30.0) * 2.0)
	return Color(0.3 * field, 1.0 - road, 0.6 * (1.0 - field) * float(z < -40.0), road)

func _bounds() -> void:
	var r := play
	var h := 6.0
	MeshLib.static_box(self, Vector3(r.size.x + 2, h, 1), Vector3(r.get_center().x, h / 2, r.position.y - 0.5))
	MeshLib.static_box(self, Vector3(r.size.x + 2, h, 1), Vector3(r.get_center().x, h / 2, r.end.y + 0.5))
	MeshLib.static_box(self, Vector3(1, h, r.size.y + 2), Vector3(r.position.x - 0.5, h / 2, r.get_center().y))
	MeshLib.static_box(self, Vector3(1, h, r.size.y + 2), Vector3(r.end.x + 0.5, h / 2, r.get_center().y))

## True if a circle at p fits between the things placed so far. Placed things are kept in 4 m cells:
## two circles that overlap share a point, so they always share a cell.
func _free_spot(p: Vector2, r: float) -> bool:
	for cz in range(int(floor((p.y - r) / BCELL)), int(floor((p.y + r) / BCELL)) + 1):
		for cx in range(int(floor((p.x - r) / BCELL)), int(floor((p.x + r) / BCELL)) + 1):
			var cell = _bgrid.get(Vector2i(cx, cz))
			if cell == null:
				continue
			for b in cell:
				if p.distance_to(b[0]) < r + float(b[1]):
					return false
	return true

func _block(p: Vector2, r: float) -> void:
	var e := [p, r, _planting]
	_blockers.append(e)
	if _planting and r >= 1.0:
		_leaf_spots.append([p, r + 1.0, 0.8])
	for cz in range(int(floor((p.y - r) / BCELL)), int(floor((p.y + r) / BCELL)) + 1):
		for cx in range(int(floor((p.x - r) / BCELL)), int(floor((p.x + r) / BCELL)) + 1):
			var k := Vector2i(cx, cz)
			if not _bgrid.has(k):
				_bgrid[k] = []
			_bgrid[k].append(e)

func _on_ground(n: Node3D, x: float, z: float, yaw := 0.0) -> Node3D:
	n.position = Vector3(x, ground_y(x, z), z)
	n.rotation.y = yaw
	add_child(n)
	return n

# --- props -----------------------------------------------------------------------------------

func _wood_mat(col := Color(0.42, 0.3, 0.2)) -> Material:
	return MeshLib.tex("wood_fine", col)

func _props() -> void:
	_block(Vector2(van_pos.x, van_pos.z), 4.5)
	_block(Vector2(car_pos.x, car_pos.z), 3.2)
	_block(Vector2(scale_pos.x, scale_pos.z), 2.0)
	_block(Vector2(spawn.x, spawn.z), 1.5)
	_well()
	_cross()
	_hives()
	_stand()
	_tub()
	_logs()
	_fence()
	_poles()
	_sign()
	_village()
	_stones()

func _well() -> void:
	var p := WELL_POS
	var root := Node3D.new()
	_on_ground(root, p.x, p.z)
	_block(Vector2(p.x, p.z), 2.2)
	var wood := _wood_mat(Color(0.36, 0.27, 0.19))
	# round curb of stacked planks
	for i in 3:
		var t := TorusMesh.new()
		t.inner_radius = 0.62
		t.outer_radius = 0.78
		t.rings = 20
		t.ring_segments = 6
		root.add_child(MeshLib.mi(t, wood, Vector3(0, 0.15 + i * 0.2, 0)))
	var water := MeshLib.cyl(0.62, 0.62, 0.02, MeshLib.std(Color(0.02, 0.03, 0.03), 0.05, 0.0), Vector3(0, 0.3, 0))
	root.add_child(water)
	MeshLib.static_cyl(self, 0.8, 1.2, p + Vector3(0, ground_y(p.x, p.z) + 0.6, 0))
	solid_circle(Vector2(p.x, p.z), 0.85)
	# forked post and the long sweep with its counterweight
	var post := Vector3(-2.4, 0, 0.0)
	root.add_child(MeshLib.cyl(0.13, 0.17, 4.2, wood, post + Vector3(0, 2.1, 0)))
	root.add_child(MeshLib.cyl(0.07, 0.1, 0.8, wood, post + Vector3(0.18, 4.5, 0), Vector3(0, 0, -0.35)))
	root.add_child(MeshLib.cyl(0.07, 0.1, 0.8, wood, post + Vector3(-0.18, 4.5, 0), Vector3(0, 0, 0.35)))
	MeshLib.static_cyl(self, 0.2, 4.0, p + post + Vector3(0, ground_y(p.x, p.z) + 2.0, 0))
	var pivot := post + Vector3(0, 4.55, 0)
	var sweep_len := 8.0
	var ang := 0.42
	var dir := Vector3(cos(ang), sin(ang), 0)
	var tip := pivot + dir * (sweep_len * 0.32)
	var tail := pivot - dir * (sweep_len * 0.68)
	var sweep := MeshLib.cyl(0.06, 0.1, sweep_len, wood, (tip + tail) / 2, Vector3(0, 0, -PI / 2 + ang))
	root.add_child(sweep)
	var weight := MeshLib.box(Vector3(0.5, 0.35, 0.35), MeshLib.std(Color(0.4, 0.38, 0.36), 0.9), tail + Vector3(0.1, -0.2, 0))
	root.add_child(weight)
	# the pole and bucket hang over the well
	var hang := tip
	var pole_bottom := Vector3(0, 1.1, 0)
	var pole := MeshLib.cyl(0.035, 0.035, hang.distance_to(pole_bottom), wood, (hang + pole_bottom) / 2, Vector3(0, 0, -atan2(hang.x - pole_bottom.x, hang.y - pole_bottom.y)))
	root.add_child(pole)
	var b := MeshLib.bucket(Color(0.32, 0.3, 0.28))
	b.position = Vector3(0, 0.75, 0)
	b.scale = Vector3.ONE * 1.2
	root.add_child(b)
	# stone trough next to it
	var trough := MeshLib.box(Vector3(2.2, 0.45, 0.6), MeshLib.std(Color(0.5, 0.48, 0.44), 0.8), Vector3(1.6, 0.22, 1.4), Vector3(0, 0.4, 0))
	root.add_child(trough)
	var tw := MeshLib.box(Vector3(2.0, 0.02, 0.45), MeshLib.std(Color(0.05, 0.07, 0.07), 0.05), Vector3(1.6, 0.42, 1.4), Vector3(0, 0.4, 0))
	root.add_child(tw)
	MeshLib.static_box(self, Vector3(2.2, 0.6, 0.6), p + Vector3(1.6, ground_y(p.x, p.z) + 0.3, 1.4), 0.4)
	solid_box(Vector2(p.x + 1.6, p.z + 1.4), Vector2(1.1, 0.3), 0.4)

func _cross() -> void:
	var root := Node3D.new()
	_on_ground(root, CROSS_POS.x, CROSS_POS.z, 0.2)
	_block(Vector2(CROSS_POS.x, CROSS_POS.z), 1.6)
	var stone := MeshLib.std(Color(0.62, 0.6, 0.55), 0.85)
	root.add_child(MeshLib.box(Vector3(0.7, 0.5, 0.7), stone, Vector3(0, 0.25, 0)))
	root.add_child(MeshLib.box(Vector3(0.5, 0.5, 0.5), stone, Vector3(0, 0.75, 0)))
	root.add_child(MeshLib.box(Vector3(0.14, 2.2, 0.14), MeshLib.std(Color(0.18, 0.15, 0.14), 0.7), Vector3(0, 2.0, 0)))
	root.add_child(MeshLib.box(Vector3(0.9, 0.12, 0.12), MeshLib.std(Color(0.18, 0.15, 0.14), 0.7), Vector3(0, 2.6, 0)))
	root.add_child(MeshLib.box(Vector3(0.42, 0.06, 0.2), MeshLib.std(Color(0.7, 0.62, 0.35), 0.5, 0.6), Vector3(0, 3.02, 0.02)))
	# a little picket fence around it, and a jar of fresh flowers
	var wood := _wood_mat(Color(0.82, 0.8, 0.74))
	for i in 12:
		var a := TAU * i / 12.0
		root.add_child(MeshLib.box(Vector3(0.05, 0.55, 0.03), wood, Vector3(cos(a) * 1.05, 0.27, sin(a) * 1.05), Vector3(0, -a, 0)))
	var jar := MeshLib.cyl(0.05, 0.045, 0.14, MeshLib.std(Color(0.8, 0.9, 0.95), 0.05, 0.0), Vector3(0.12, 1.07, 0.18))
	root.add_child(jar)
	for i in 5:
		root.add_child(MeshLib.sphere(0.03, MeshLib.std([Color(0.9, 0.2, 0.25), Color(1, 0.85, 0.2), Color(0.95, 0.95, 0.9)][i % 3], 0.6), Vector3(0.12 + randf_range(-0.04, 0.04), 1.22, 0.18 + randf_range(-0.04, 0.04)), 8))
	MeshLib.static_box(self, Vector3(0.7, 3.0, 0.7), CROSS_POS + Vector3(0, ground_y(CROSS_POS.x, CROSS_POS.z) + 1.5, 0))
	solid_box(Vector2(CROSS_POS.x, CROSS_POS.z), Vector2(0.35, 0.35), 0.2)

func _hives() -> void:
	var cols := [Color(0.25, 0.48, 0.75), Color(0.95, 0.75, 0.2), Color(0.35, 0.6, 0.35), Color(0.82, 0.3, 0.25), Color(0.95, 0.95, 0.9), Color(0.45, 0.65, 0.8)]
	for i in 6:
		var x := HIVES_POS.x + i * 1.25
		var z := HIVES_POS.z + sin(i * 1.7) * 0.2
		var root := Node3D.new()
		_on_ground(root, x, z, 0.05 * i)
		var c: Color = cols[i]
		root.add_child(MeshLib.box(Vector3(0.6, 0.12, 0.6), _wood_mat(), Vector3(0, 0.25, 0)))
		for leg in [Vector2(-0.25, -0.25), Vector2(0.25, -0.25), Vector2(-0.25, 0.25), Vector2(0.25, 0.25)]:
			root.add_child(MeshLib.box(Vector3(0.06, 0.25, 0.06), _wood_mat(), Vector3(leg.x, 0.12, leg.y)))
		root.add_child(MeshLib.box(Vector3(0.52, 0.32, 0.52), MeshLib.std(c, 0.7), Vector3(0, 0.47, 0)))
		root.add_child(MeshLib.box(Vector3(0.52, 0.28, 0.52), MeshLib.std(c.darkened(0.1), 0.7), Vector3(0, 0.77, 0)))
		root.add_child(MeshLib.box(Vector3(0.62, 0.06, 0.62), MeshLib.std(Color(0.5, 0.52, 0.55), 0.4, 0.6), Vector3(0, 0.94, 0)))
		root.add_child(MeshLib.box(Vector3(0.18, 0.03, 0.02), MeshLib.std(Color(0.05, 0.04, 0.03), 0.9), Vector3(0, 0.35, 0.27)))
		MeshLib.static_box(self, Vector3(0.6, 1.0, 0.6), Vector3(x, ground_y(x, z) + 0.5, z))
		solid_box(Vector2(x, z), Vector2(0.3, 0.3), 0.05 * i)
	_block(Vector2(HIVES_POS.x + 3.0, HIVES_POS.z), 4.5)

func _stand() -> void:
	var root := Node3D.new()
	_on_ground(root, STAND_POS.x, STAND_POS.z, 0.6)
	_block(Vector2(STAND_POS.x, STAND_POS.z), 2.5)
	var wood := _wood_mat(Color(0.34, 0.26, 0.18))
	for leg in [Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(-0.8, 0.8), Vector2(0.8, 0.8)]:
		root.add_child(MeshLib.cyl(0.07, 0.09, 4.2, wood, Vector3(leg.x * 0.85, 2.1, leg.y * 0.85), Vector3(leg.y * 0.05, 0, -leg.x * 0.05)))
		MeshLib.static_cyl(self, 0.1, 4.0, Vector3(STAND_POS.x, ground_y(STAND_POS.x, STAND_POS.z) + 2.0, STAND_POS.z) + Basis(Vector3.UP, 0.6) * Vector3(leg.x * 0.85, 0, leg.y * 0.85))
	root.add_child(MeshLib.box(Vector3(1.6, 0.08, 1.6), wood, Vector3(0, 3.6, 0)))
	for s in [Vector3(0, 4.05, -0.78), Vector3(-0.78, 4.05, 0), Vector3(0.78, 4.05, 0)]:
		var w := MeshLib.box(Vector3(1.6 if s.z != 0 else 0.06, 0.9, 0.06 if s.z != 0 else 1.6), wood, s)
		root.add_child(w)
	root.add_child(MeshLib.box(Vector3(1.9, 0.08, 1.9), MeshLib.std(Color(0.25, 0.22, 0.2), 0.9), Vector3(0, 4.75, 0), Vector3(0.15, 0, 0)))
	# ladder
	for r in 9:
		root.add_child(MeshLib.box(Vector3(0.5, 0.04, 0.05), wood, Vector3(0, 0.35 + r * 0.38, 1.25 - r * 0.04)))
	root.add_child(MeshLib.box(Vector3(0.05, 3.7, 0.05), wood, Vector3(-0.25, 1.8, 1.08), Vector3(-0.12, 0, 0)))
	root.add_child(MeshLib.box(Vector3(0.05, 3.7, 0.05), wood, Vector3(0.25, 1.8, 1.08), Vector3(-0.12, 0, 0)))

func _tub() -> void:
	var root := Node3D.new()
	_on_ground(root, TUB_POS.x, TUB_POS.z, 0.4)
	_block(Vector2(TUB_POS.x, TUB_POS.z), 1.6)
	var enamel := MeshLib.std(Color(0.88, 0.88, 0.84), 0.2)
	var outer := MeshLib.sphere(0.5, enamel, Vector3(0, 0.42, 0), 18)
	outer.scale = Vector3(1.7, 0.75, 0.85)
	root.add_child(outer)
	var water := MeshLib.box(Vector3(1.55, 0.02, 0.7), MeshLib.std(Color(0.03, 0.05, 0.05), 0.04), Vector3(0, 0.66, 0))
	root.add_child(water)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.46
	rim.outer_radius = 0.52
	var rim_i := MeshLib.mi(rim, enamel, Vector3(0, 0.68, 0))
	rim_i.scale = Vector3(1.7, 1.0, 0.85)
	root.add_child(rim_i)
	for f in [Vector3(-0.6, 0.06, -0.25), Vector3(0.6, 0.06, -0.25), Vector3(-0.6, 0.06, 0.25), Vector3(0.6, 0.06, 0.25)]:
		root.add_child(MeshLib.sphere(0.07, MeshLib.std(Color(0.3, 0.25, 0.2), 0.4, 0.7), f, 8))
	MeshLib.static_box(self, Vector3(1.7, 0.7, 0.85), Vector3(TUB_POS.x, ground_y(TUB_POS.x, TUB_POS.z) + 0.35, TUB_POS.z), 0.4)
	solid_box(Vector2(TUB_POS.x, TUB_POS.z), Vector2(0.85, 0.42), 0.4)

func _logs() -> void:
	var p := Vector2(-24.5, -10.5)
	var root := Node3D.new()
	_on_ground(root, p.x, p.y, 0.3)
	_block(p, 2.6)
	var bark := MeshLib.tex("bark_furrowed", Color(0.9, 0.85, 0.8), 1.6)
	var ends := MeshLib.tex("wood_fine", Color(0.72, 0.58, 0.4), 3.0)
	for row in 3:
		for i in 4 - row:
			var x := (i - (3 - row) * 0.5) * 0.42
			var y := 0.2 + row * 0.36
			root.add_child(MeshLib.grain(MeshLib.cyl(0.19, 0.2, 2.6, bark, Vector3(x, y, 0), Vector3(PI / 2, 0, 0), 14), 0))
			root.add_child(MeshLib.cyl(0.18, 0.18, 0.02, ends, Vector3(x, y, 1.3), Vector3(PI / 2, 0, 0), 14))
	MeshLib.static_box(self, Vector3(1.8, 1.2, 2.6), Vector3(p.x, ground_y(p.x, p.y) + 0.6, p.y), 0.3)
	solid_box(p, Vector2(0.9, 1.3), 0.3)

func _fence() -> void:
	# an old field fence along the ditch, with gaps where boards have fallen off
	var wood := _wood_mat(Color(0.4, 0.33, 0.26))
	var x := -44.0
	while x < 44.0:
		if x > PAD.position.x - 2 and x < PAD.end.x + 2 or absf(x - (-16.5)) < 3.0:
			x += 2.4
			continue
		var z := DITCH_Z - 1.9 + sin(x * 0.3) * 0.08
		var post := MeshLib.box(Vector3(0.1, 1.1, 0.1), wood, Vector3(x, ground_y(x, z) + 0.5, z), Vector3(randf_range(-0.08, 0.08), 0, randf_range(-0.1, 0.1)))
		add_child(post)
		if rng.randf() < 0.75:
			var z2 := DITCH_Z - 1.9 + sin((x + 1.2) * 0.3) * 0.08
			var y := (ground_y(x, z) + ground_y(x + 2.4, z2)) * 0.5
			add_child(MeshLib.box(Vector3(2.4, 0.09, 0.03), wood, Vector3(x + 1.2, y + 0.75, z + 0.06), Vector3(0, 0, rng.randf_range(-0.04, 0.04))))
		if rng.randf() < 0.5:
			add_child(MeshLib.box(Vector3(2.4, 0.09, 0.03), wood, Vector3(x + 1.2, ground_y(x, z) + 0.4, z + 0.06), Vector3(0, 0, rng.randf_range(-0.08, 0.08))))
		x += 2.4

func _poles() -> void:
	var conc := MeshLib.std(Color(0.62, 0.6, 0.57), 0.8)
	var tops: Array = []
	var x := -120.0
	while x <= 120.0:
		var z := 35.5
		var y := height(x, z)
		add_child(MeshLib.box(Vector3(0.22, 8.0, 0.16), conc, Vector3(x, y + 4.0, z)))
		add_child(MeshLib.box(Vector3(1.4, 0.1, 0.1), conc, Vector3(x, y + 7.6, z)))
		tops.append(Vector3(x, y + 7.65, z))
		x += 32.0
	var wire := MeshLib.std(Color(0.1, 0.1, 0.1), 0.6, 0.4)
	for i in tops.size() - 1:
		for off in [-0.6, 0.0, 0.6]:
			var a: Vector3 = tops[i] + Vector3(0, 0, 0) + Vector3(0, 0.05, 0)
			var b: Vector3 = tops[i + 1] + Vector3(0, 0.05, 0)
			a.x += off * 0.0
			var pts: Array = []
			for k in 9:
				var t := float(k) / 8.0
				var p := a.lerp(b, t) + Vector3(0, -0.9 * sin(PI * t), off)
				pts.append(p)
			for k in 8:
				var p0: Vector3 = pts[k]
				var p1: Vector3 = pts[k + 1]
				var mid := (p0 + p1) / 2
				var l := p0.distance_to(p1)
				var seg := MeshLib.cyl(0.012, 0.012, l, wire, mid, Vector3(0, 0, -PI / 2 + atan2(p1.y - p0.y, p1.x - p0.x)), 4)
				seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(seg)

func _sign() -> void:
	var x := -34.0
	var z := 26.6
	var root := Node3D.new()
	_on_ground(root, x, z, PI)
	var metal := MeshLib.std(Color(0.6, 0.6, 0.62), 0.4, 0.8)
	root.add_child(MeshLib.box(Vector3(0.08, 2.0, 0.08), metal, Vector3(-0.6, 1.0, 0)))
	root.add_child(MeshLib.box(Vector3(0.08, 2.0, 0.08), metal, Vector3(0.6, 1.0, 0)))
	root.add_child(MeshLib.box(Vector3(1.7, 0.6, 0.04), MeshLib.std(Color(0.95, 0.95, 0.95), 0.4), Vector3(0, 1.7, 0)))
	var l := Label3D.new()
	l.text = "Snail Hollow"
	l.font = load("res://assets/fonts/Nunito.ttf")
	l.font_size = 96
	l.pixel_size = 0.0032
	l.modulate = Color(0.08, 0.08, 0.1)
	l.outline_size = 0
	l.position = Vector3(0, 1.7, -0.03)
	l.rotation.y = PI
	l.double_sided = false
	root.add_child(l)
	var frame := MeshLib.box(Vector3(1.6, 0.5, 0.01), MeshLib.std(Color(0.08, 0.08, 0.1), 0.5), Vector3(0, 1.7, -0.022))
	frame.visible = false
	root.add_child(frame)
	# km stone
	var km := Node3D.new()
	_on_ground(km, 14.5, 26.7)
	km.add_child(MeshLib.box(Vector3(0.25, 0.6, 0.15), MeshLib.std(Color(0.92, 0.92, 0.9), 0.6), Vector3(0, 0.3, 0)))
	km.add_child(MeshLib.box(Vector3(0.26, 0.12, 0.16), MeshLib.std(Color(0.8, 0.15, 0.12), 0.6), Vector3(0, 0.56, 0)))

func _village() -> void:
	# lit windows and a church tower across the fields to the south
	var wall := MeshLib.std(Color(0.75, 0.72, 0.66), 0.9)
	var roof := MeshLib.std(Color(0.45, 0.2, 0.14), 0.8)
	var lit := MeshLib.std(Color(1.0, 0.75, 0.4), 0.5, 0.0, Color(1.0, 0.7, 0.35), 3.0)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 26:
		var x := r.randf_range(-110, 90)
		var z := r.randf_range(150, 190)
		var y := height(x, z)
		var w := r.randf_range(6, 10)
		var d := r.randf_range(7, 11)
		add_child(MeshLib.box(Vector3(w, 3.2, d), wall, Vector3(x, y + 1.6, z)))
		var rf := MeshLib.box(Vector3(w * 0.75, w * 0.75, d), roof, Vector3(x, y + 3.2, z), Vector3(0, 0, PI / 4))
		add_child(rf)
		for k in 2:
			if r.randf() < 0.65:
				add_child(MeshLib.box(Vector3(0.9, 0.9, 0.05), lit, Vector3(x - w * 0.25 + k * w * 0.5, y + 1.6, z - d / 2 - 0.03)))
	var cx := -20.0
	var cz := 170.0
	var cy := height(cx, cz)
	add_child(MeshLib.box(Vector3(5, 18, 5), wall, Vector3(cx, cy + 9, cz)))
	add_child(MeshLib.cyl(0.0, 3.2, 8, MeshLib.std(Color(0.3, 0.32, 0.3), 0.5, 0.5), Vector3(cx, cy + 22, cz), Vector3.ZERO, 4))
	add_child(MeshLib.box(Vector3(1.2, 1.2, 0.05), lit, Vector3(cx, cy + 14, cz - 2.53)))
	add_child(MeshLib.box(Vector3(14, 8, 8), wall, Vector3(cx, cy + 4, cz + 6)))

func _stones() -> void:
	var stone := MeshLib.std(Color(0.5, 0.49, 0.46), 0.85)
	for i in 30:
		var x := rng.randf_range(PLAY.position.x, PLAY.end.x)
		var z := rng.randf_range(PLAY.position.y, 20.0)
		if not _free_spot(Vector2(x, z), 1.0):
			continue
		var s := MeshLib.sphere(rng.randf_range(0.12, 0.35), stone, Vector3(x, ground_y(x, z) - 0.05, z), 10)
		s.scale = Vector3(rng.randf_range(0.8, 1.5), rng.randf_range(0.4, 0.8), rng.randf_range(0.8, 1.4))
		add_child(s)
		_habitat.append([Vector2(x, z), 0.8, 0.6])

# --- trees and plants ------------------------------------------------------------------------

func _leaf_mat(sway: float, back := Color(0.2, 0.28, 0.06)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foliage.gdshader")
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("back", back)
	return m

## Puts instances of a mesh into MultiMeshes split by chunk, each with its own visibility range.
## With a far mesh (lod), the full mesh shows up to lod_from metres and the far one beyond it; the
## shadows are always cast by the far mesh, which is plenty for a soft shadow and much cheaper.
func _scatter(mesh: Mesh, mat: Material, xforms: Array, tints: Array, chunk: float, vis_end: float, shadows := false,
		lod: Mesh = null, lod_from := 35.0) -> void:
	# the view distance setting draws everything a little nearer on slower machines
	var vk := Game.view_k()
	vis_end *= vk
	lod_from = minf(lod_from * lerpf(0.75, 1.0, (vk - 0.5) * 2.0), vis_end * 0.6)
	var groups := {}
	for i in xforms.size():
		var t: Transform3D = xforms[i]
		var key := Vector2i(int(floor(t.origin.x / chunk)), int(floor(t.origin.z / chunk)))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(i)
	var on := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var off := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var only := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for key in groups:
		var ids: Array = groups[key]
		# [mesh, visible from, visible to, shadow mode]
		var versions := [[mesh, 0.0, vis_end, on if shadows else off]]
		if lod != null:
			versions = [[mesh, 0.0, lod_from, off], [lod, lod_from, vis_end, on if shadows else off]]
			if shadows:
				versions.append([lod, 0.0, lod_from, only])
		for v in versions:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = v[0]
			mm.instance_count = ids.size()
			for k in ids.size():
				mm.set_instance_transform(k, xforms[ids[k]])
				mm.set_instance_custom_data(k, tints[ids[k]] if tints.size() > 0 else Color(1, 1, 1, 0))
			var inst := MultiMeshInstance3D.new()
			inst.multimesh = mm
			inst.material_override = mat
			inst.cast_shadow = v[3]
			var begin: float = v[1]
			var end: float = v[2]
			if begin > 0.0:
				inst.visibility_range_begin = begin
				inst.visibility_range_begin_margin = 3.0
			if end > 0.0:
				inst.visibility_range_end = end
				if end == vis_end:
					inst.visibility_range_end_margin = vis_end * 0.15
					inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				else:
					inst.visibility_range_end_margin = 3.0
			add_child(inst)

## Per-tree colour shifts for a list of transforms (see VegLib.tint_at).
func _tree_tints(xforms: Array) -> Array:
	var out: Array = []
	for t in xforms:
		out.append(VegLib.tint_at((t as Transform3D).origin.x, (t as Transform3D).origin.z))
	return out

func _xf(x: float, z: float, yaw: float, s: float, sink := 0.0, tilt := true) -> Transform3D:
	var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
	if tilt:
		var n := ground_normal(x, z)
		var axis := Vector3.UP.cross(n)
		if axis.length() > 0.001:
			b = Basis(axis.normalized(), Vector3.UP.angle_to(n) * 0.7) * b
	return Transform3D(b, Vector3(x, ground_y(x, z) - sink, z))

func _trees() -> void:
	var variants := {0: [], 1: [], 2: [], 3: [], 4: [], 5: []}
	var placed: Array = []
	# forest: dense behind the edge, thinning into the distance
	for i in 3800:
		var x := rng.randf_range(-130, 130)
		var z := rng.randf_range(-160, 10)
		var edge := forest_edge(x)
		var inside := z < edge - 1.5 or absf(x) > 62.0 and z < 18.0
		if not inside:
			continue
		var far := maxf(maxf(absf(x) - 50.0, -z - 45.0), 0.0)
		var spacing := 3.7 + far * 0.04
		var ok := true
		for p in placed:
			if Vector2(x, z).distance_to(p) < spacing:
				ok = false
				break
		if not ok:
			continue
		if not _free_spot(Vector2(x, z), 2.0):
			continue
		placed.append(Vector2(x, z))
		var kind: int = [0, 1, 2, 3][rng.randi() % 4]
		if z > edge - 5.0 and rng.randf() < 0.5:
			kind = 3
		variants[kind].append([x, z, rng.randf() * TAU, rng.randf_range(0.8, 1.25)])
		_block(Vector2(x, z), 1.2)
		_habitat.append([Vector2(x, z), 3.0, 0.5])
	# poplars along the far side of the road, willows by the ditch, two big solitary trees
	var px := -125.0
	while px < 125.0:
		variants[4].append([px + rng.randf_range(-1, 1), 38.5 + rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(0.9, 1.15)])
		px += 8.5
	for w in [Vector2(-38, 21.2), Vector2(-29, 21.6), Vector2(23, 21.3), Vector2(36, 21.5), Vector2(-6, 21.4)]:
		variants[5].append([w.x, w.y, rng.randf() * TAU, rng.randf_range(0.9, 1.2)])
		_block(w, 1.5)
		_leaf_spots.append([w, 4.0, 0.7])
		_habitat.append([w, 2.5, 1.0])
	for s in [Vector2(-8, 2), Vector2(14, -2)]:
		variants[0].append([s.x, s.y, rng.randf() * TAU, 1.35])
		_block(s, 2.5)
		_leaf_spots.append([s, 6.5, 1.0])
		_habitat.append([s, 4.5, 0.9])
	for kind in variants:
		var parts := VegLib.tree(kind)
		var xf: Array = []
		for t in variants[kind]:
			xf.append(_xf(t[0], t[1], t[2], t[3], 0.15, false))
			if in_play(t[0], t[1]) or play.grow(3.0).has_point(Vector2(t[0], t[1])):
				var r: float = parts[2] * t[3]
				MeshLib.static_cyl(self, r, 4.0, Vector3(t[0], ground_y(t[0], t[1]) + 2.0, t[1]))
		var vis := 160.0 if kind == 4 else 120.0
		_scatter(parts[1], VegLib.bark_mat("tree%d" % kind), xf, [], 30.0, vis, true, parts[4])
		_scatter(parts[0], VegLib.leaf_mat("tree%d" % kind), xf, _tree_tints(xf), 30.0, vis, true, parts[3])
	# hops hanging from the edge trees
	var vines: Array = []
	for t in variants[0] + variants[1]:
		if t[1] > forest_edge(t[0]) - 6.0 and t[1] < forest_edge(t[0]) and rng.randf() < 0.6:
			var a: float = rng.randf() * TAU
			vines.append(Transform3D(Basis(Vector3.UP, a), Vector3(t[0] + cos(a) * 2.0, ground_y(t[0], t[1]) + 5.5, t[1] + sin(a) * 2.0 + 1.0)))
	_scatter(VegLib.vines(), _leaf_mat(0.12), vines, [], 30.0, 70.0, false)

func _plants() -> void:
	var bushes := {0: [], 1: [], 2: []}
	var burdock: Array = []
	var ferns: Array = []
	var nettles: Array = []
	var garlic: Array = []
	# bushes: along the forest edge and in a few clumps in the meadow
	for i in 140:
		var x := rng.randf_range(-60, 60)
		var edge := forest_edge(x)
		var z := edge + rng.randf_range(-2.5, 3.5)
		if i % 4 == 0:
			z = rng.randf_range(-6, 19)
			if rng.randf() < 0.6:
				continue
		if not _free_spot(Vector2(x, z), 1.6):
			continue
		_block(Vector2(x, z), 1.1)
		var kind := rng.randi() % 3
		bushes[kind].append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.8, 1.4), VegLib.BUSH_SINK))
		_habitat.append([Vector2(x, z), 2.2, 1.0])
	# burdock along the edge, the ditch and the track
	for i in 160:
		var x := rng.randf_range(PLAY.position.x - 4, PLAY.end.x + 4)
		var where := rng.randf()
		var z := 0.0
		if where < 0.45:
			z = forest_edge(x) + rng.randf_range(0.0, 5.0)
		elif where < 0.75:
			z = DITCH_Z + rng.randf_range(-2.8, -1.0)
		else:
			z = rng.randf_range(-10, 20)
			x = -16.0 + rng.randf_range(-3.5, 3.5) + sin(z * 0.1) * 2.0
		if not _free_spot(Vector2(x, z), 0.7) or _pad_k(x, z) > 0.1:
			continue
		_block(Vector2(x, z), 0.45)
		burdock.append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.8, 1.3)))
		_habitat.append([Vector2(x, z), 1.0, 1.4])
	# ferns and wild garlic on the forest floor
	for i in 900:
		var x := rng.randf_range(-62, 62)
		var z := rng.randf_range(-48, forest_edge(x) + 1.0)
		if not _free_spot(Vector2(x, z), 0.4):
			continue
		var n := _noise.get_noise_2d(x * 2.0, z * 2.0)
		if n > 0.05:
			garlic.append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.8, 1.3)))
			if rng.randf() < 0.25:
				_habitat.append([Vector2(x, z), 0.8, 0.9])
		elif rng.randf() < 0.5:
			ferns.append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.7, 1.3)))
	# nettle patches
	for p in 14:
		var cx := rng.randf_range(-42, 42)
		var cz := rng.randf_range(forest_edge(cx) - 2.0, 21.0)
		if p % 3 == 0:
			cz = DITCH_Z - rng.randf_range(1.5, 2.6)
		if not _free_spot(Vector2(cx, cz), 1.5) or _pad_k(cx, cz) > 0.1:
			continue
		var r := rng.randf_range(1.0, 2.2)
		_block(Vector2(cx, cz), r * 0.6)
		_habitat.append([Vector2(cx, cz), r + 1.0, 1.6])
		for s in int(r * r * 9):
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * r
			var x := cx + cos(a) * d
			var z := cz + sin(a) * d
			nettles.append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.6, 1.2) * (1.0 - 0.3 * d / r)))
	for kind in bushes:
		var parts := VegLib.bush(kind)
		_scatter(parts[0], VegLib.leaf_mat("bush%d" % kind), bushes[kind], _tree_tints(bushes[kind]), 20.0, 90.0, true, parts[2], 28.0)
		_scatter(parts[1], VegLib.bark_mat("bush%d" % kind), bushes[kind], [], 20.0, 60.0, false, parts[3], 28.0)
	_scatter(VegLib.burdock(), VegLib.veined_mat("burdock"), burdock, [], 16.0, 55.0, true, VegLib.burdock(true), 14.0)
	_scatter(VegLib.fern(), VegLib.veined_mat("fern"), ferns, [], 16.0, 48.0, false, VegLib.fern(true), 15.0)
	_scatter(VegLib.nettle(), VegLib.veined_mat("nettle"), nettles, [], 16.0, 48.0, false, VegLib.nettle(true), 14.0)
	_scatter(VegLib.wild_garlic(), _leaf_mat(0.03), garlic, [], 16.0, 40.0, false)

func _grass() -> void:
	Cover.lay(self)
	_mix_c = PackedColorArray()
	_mix_w = PackedVector2Array()

# --- snails' habitat ------------------------------------------------------------------------

## Picks a point snails like: near plants, stones, the edge and the ditch; never on the road.
func snail_spot(r: RandomNumberGenerator) -> Vector3:
	for attempt in 40:
		var p: Vector2
		if r.randf() < 0.72 and _habitat.size() > 0:
			var h: Array = _habitat[r.randi() % _habitat.size()]
			var a := r.randf() * TAU
			var d := sqrt(r.randf()) * float(h[1])
			p = (h[0] as Vector2) + Vector2(cos(a), sin(a)) * d
			if r.randf() > float(h[2]) / 1.6:
				continue
		else:
			p = Vector2(r.randf_range(play.position.x + 1, play.end.x - 1), r.randf_range(play.position.y + 1, minf(play.end.y - 1, field_back + 1.5)))
		if not snail_ok(p.x, p.y):
			continue
		var m := surface_mix(p.x, p.y)
		if not snail_ground(m):
			continue
		if not _free_spot(p, 0.0):
			# inside a plant's footprint is fine for snails, but not inside props
			pass
		return Vector3(p.x, ground_y(p.x, p.y), p.y)
	return Vector3(spawn.x, ground_y(spawn.x, spawn.z - 3.0), spawn.z - 3.0)

## Where a water snail comes out: the edge of open water (maps without water use any spot).
func water_snail_spot(r: RandomNumberGenerator) -> Vector3:
	return snail_spot(r)

## A habitat spot within a ring around a point (new snails come out near the pickers too).
## A spot between rmin and rmax from c. With `avoid` (a flat unit vector), skips directions within
## the cone whose cosine is above `avoid_cos`: the way a picker is looking.
func snail_spot_near(r: RandomNumberGenerator, c: Vector3, rmin: float, rmax: float, avoid := Vector3.ZERO, avoid_cos := 2.0) -> Vector3:
	for attempt in 30:
		var a := r.randf() * TAU
		if avoid != Vector3.ZERO and Vector3(cos(a), 0, sin(a)).dot(avoid) > avoid_cos:
			continue
		var d := r.randf_range(rmin, rmax)
		var p := Vector2(c.x + cos(a) * d, c.z + sin(a) * d)
		if not snail_ok(p.x, p.y):
			continue
		var m := surface_mix(p.x, p.y)
		if not snail_ground(m):
			continue
		# prefer plants and edges, but anywhere green will do
		var best := 0.0
		for h in _habitat:
			var dd := (h[0] as Vector2).distance_to(p)
			if dd < float(h[1]) * 1.5:
				best = maxf(best, float(h[2]))
		if r.randf() > 0.35 + best * 0.5:
			continue
		return Vector3(p.x, ground_y(p.x, p.y), p.y)
	return snail_spot(r)

## A spot right beside another snail (they like the same damp patch), or the same spot if none fits.
func snail_spot_beside(r: RandomNumberGenerator, c: Vector3, rmin: float, rmax: float) -> Vector3:
	for attempt in 8:
		var a := r.randf() * TAU
		var d := r.randf_range(rmin, rmax)
		var p := Vector2(c.x + cos(a) * d, c.z + sin(a) * d)
		if not snail_ok(p.x, p.y):
			continue
		var m := surface_mix(p.x, p.y)
		if not snail_ground(m):
			continue
		return Vector3(p.x, ground_y(p.x, p.y), p.y)
	return c

# --- effects: rain, slime trails, splats, fireflies ------------------------------------------

## Keeps the rain out from under a roof: a particle collider filling the covered space.
## `bottom` is the floor in world space, `size` the covered box, turned by `yaw`.
func shelter(bottom: Vector3, size: Vector3, yaw := 0.0) -> GPUParticlesCollisionBox3D:
	var c := GPUParticlesCollisionBox3D.new()
	c.size = size
	c.position = bottom + Vector3(0, size.y * 0.5, 0)
	c.rotation.y = yaw
	add_child(c)
	return c


func _effects() -> void:
	rain_fx = GPUParticles3D.new()
	rain_fx.amount = 7000
	rain_fx.lifetime = 1.1
	rain_fx.preprocess = 1.0
	rain_fx.local_coords = false
	rain_fx.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 30, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 0.5, 16)
	pm.direction = Vector3(0.08, -1, 0.04)
	pm.spread = 3.0
	pm.initial_velocity_min = 11.0
	pm.initial_velocity_max = 14.0
	pm.gravity = Vector3(0, -4, 0)
	pm.particle_flag_align_y = true
	# drops vanish when they hit a roof (see shelter())
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	pm.collision_use_scale = false
	rain_fx.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.45)
	var rm := StandardMaterial3D.new()
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rm.billboard_keep_scale = true
	rm.albedo_color = Color(0.78, 0.82, 0.88, 0.32)
	rm.roughness = 0.15
	rm.emission_enabled = true
	rm.emission = Color(0.03, 0.035, 0.05)
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0))
	gr.add_point(0.5, Color(1, 1, 1, 1))
	gr.set_color(gr.get_point_count() - 1, Color(1, 1, 1, 0))
	gt.gradient = gr
	gt.fill_from = Vector2(0.5, 0)
	gt.fill_to = Vector2(0.5, 1)
	gt.width = 8
	gt.height = 64
	rm.albedo_texture = gt
	# a drop right in front of the lens would be a huge bright bar in the headlamp: fade it out up close
	rm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	rm.distance_fade_min_distance = 0.8
	rm.distance_fade_max_distance = 2.6
	q.material = rm
	rain_fx.draw_pass_1 = q
	rain_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain_fx)
	# slime trails
	_trail_mm = MultiMesh.new()
	_trail_mm.transform_format = MultiMesh.TRANSFORM_3D
	_trail_mm.use_custom_data = true
	var tq := QuadMesh.new()
	tq.size = Vector2(0.011, 0.045)   # about the width of the foot that left it
	tq.orientation = PlaneMesh.FACE_Y
	_trail_mm.mesh = tq
	_trail_mm.instance_count = TRAIL_MAX
	_trail_mm.visible_instance_count = 0
	var tmat := ShaderMaterial.new()
	tmat.shader = load("res://shaders/slime.gdshader")
	var ti := MultiMeshInstance3D.new()
	ti.multimesh = _trail_mm
	ti.material_override = tmat
	ti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ti)
	# squashed snails
	_splat_mm = MultiMesh.new()
	_splat_mm.transform_format = MultiMesh.TRANSFORM_3D
	_splat_mm.mesh = _splat_mesh()
	_splat_mm.instance_count = SPLAT_MAX
	_splat_mm.visible_instance_count = 0
	var si := MultiMeshInstance3D.new()
	si.multimesh = _splat_mm
	si.material_override = MeshLib.vc(0.15)
	si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(si)
	# fireflies in June
	fireflies = GPUParticles3D.new()
	fireflies.amount = 90
	fireflies.lifetime = 6.0
	fireflies.preprocess = 6.0
	fireflies.local_coords = false
	fireflies.visibility_aabb = AABB(Vector3(-25, -5, -25), Vector3(50, 12, 50))
	var fm := ParticleProcessMaterial.new()
	fm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fm.emission_box_extents = Vector3(22, 1.2, 22)
	fm.gravity = Vector3.ZERO
	fm.initial_velocity_min = 0.05
	fm.initial_velocity_max = 0.25
	fm.spread = 180.0
	fm.turbulence_enabled = true
	fm.turbulence_noise_strength = 0.6
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.2, 1))
	curve.add_point(Vector2(0.5, 0.2))
	curve.add_point(Vector2(0.7, 1))
	curve.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = curve
	fm.scale_curve = ct
	fireflies.process_material = fm
	var fq := SphereMesh.new()
	fq.radius = 0.012
	fq.height = 0.024
	fq.radial_segments = 6
	fq.rings = 3
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(0.85, 1.0, 0.4)
	fmat.emission_enabled = true
	fmat.emission = Color(0.7, 1.0, 0.3)
	fmat.emission_energy_multiplier = 6.0
	fq.material = fmat
	fireflies.draw_pass_1 = fq
	fireflies.emitting = false
	add_child(fireflies)

func _splat_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 4
	# a glossy dark smear with shell bits on it
	var n := 14
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var r0 := 0.035 * r.randf_range(0.7, 1.3)
		var r1 := 0.035 * r.randf_range(0.7, 1.3)
		st.set_normal(Vector3.UP)
		st.set_color(Color(0.16, 0.14, 0.11))
		st.add_vertex(Vector3(0, 0.004, 0))
		st.add_vertex(Vector3(cos(a1) * r1, 0.003, sin(a1) * r1 * 1.4))
		st.add_vertex(Vector3(cos(a0) * r0, 0.003, sin(a0) * r0 * 1.4))
	for k in 6:
		var c := Vector3(r.randf_range(-0.02, 0.02), 0.006, r.randf_range(-0.025, 0.025))
		var s := r.randf_range(0.006, 0.012)
		var col := Color(0.5, 0.36, 0.22) if k % 2 == 0 else Color(0.32, 0.2, 0.1)
		for i in 5:
			var a0 := TAU * i / 5 + k
			var a1 := TAU * (i + 1) / 5 + k
			st.set_normal(Vector3.UP)
			st.set_color(col)
			st.add_vertex(c + Vector3(0, 0.002, 0))
			st.add_vertex(c + Vector3(cos(a1) * s, 0, sin(a1) * s))
			st.add_vertex(c + Vector3(cos(a0) * s, 0, sin(a0) * s))
	return st.commit()

## A dab of slime behind a crawling snail (local visuals only).
func trail(pos: Vector3, yaw: float, size: float) -> void:
	var i := _trail_i % TRAIL_MAX
	var n := ground_normal(pos.x, pos.z)
	var b := Basis(Vector3.UP, yaw).scaled(Vector3(size, 1, size))
	var axis := Vector3.UP.cross(n)
	if axis.length() > 0.001:
		b = Basis(axis.normalized(), Vector3.UP.angle_to(n)) * b
	_trail_mm.set_instance_transform(i, Transform3D(b, pos + n * 0.006))
	_trail_mm.set_instance_custom_data(i, Color(1, 1, 1, 1))
	_trail_i += 1
	_trail_mm.visible_instance_count = mini(_trail_i, TRAIL_MAX)

func splat(pos: Vector3, yaw: float) -> void:
	var i := _splat_i % SPLAT_MAX
	_splat_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1.5, 1.0, 1.5)), Vector3(pos.x, ground_y(pos.x, pos.z) + 0.002, pos.z)))
	_splat_i += 1
	_splat_mm.visible_instance_count = mini(_splat_i, SPLAT_MAX)

func clear_marks() -> void:
	_trod_last.clear()
	if tread_tex:
		for i in _trod:
			var px := tread_img.get_pixel(i % tread_img.get_width(), i / tread_img.get_width())
			px.g = 0.0
			tread_img.set_pixel(i % tread_img.get_width(), i / tread_img.get_width(), px)
		_trod.clear()
		_trod_in.clear()
		tread_tex.update(tread_img)
	_trail_i = 0
	_trail_mm.visible_instance_count = 0
	_splat_i = 0
	_splat_mm.visible_instance_count = 0
