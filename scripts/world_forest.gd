class_name WorldForest
extends World
## Öreg bükkös: an old beech wood along a gravel forest road. The pickers park at the same kind of
## pull-off as at the field, by a felling landing with stacked trunks, but here the trees close over
## them: tall grey beeches, a stream with a plank bridge, mossy fallen trunks and boulders, a high
## seat, and the ruin of a forester's house with a hatch in its floor nobody has opened for years.

const STREAM_Z0 := -60.0
const STREAM_Z1 := 25.4          # where the stream goes under the road
const WATER_Z0 := -43.5          # the water ribbon starts at a log jam inside the detailed ground
const WL_STEP := 0.5
const BRIDGE_Z := 7.0
const BRIDGE_L := 2.4            # half length
const BRIDGE_W := 0.62           # half width
const RUIN := Vector2(24.0, -14.0)
const RUIN_YAW := -0.5           # its door faces the trail
const RUIN_HALF := Vector2(3.5, 2.6)
const HATCH := Vector2(-1.45, -1.2)   # in the ruin's own frame
const SEAT := Vector2(-37.0, -15.0)
const CLEARING := Vector2(5.0, 18.5)
const CLEARING_R := Vector2(12.0, 7.0)
# trails: from the landing over the bridge to the west, and to the ruin in the east
const TRAILS := [
	[Vector2(3.0, 24.5), Vector2(2.2, 18.0), Vector2(-0.6, 10.6), Vector2(-3.0, 6.2), Vector2(-7.5, 7.8),
		Vector2(-12.0, 6.0), Vector2(-19.0, 1.0), Vector2(-25.0, -7.0), Vector2(-30.0, -17.0), Vector2(-33.0, -28.0), Vector2(-36.0, -46.0)],
	[Vector2(7.5, 22.0), Vector2(10.0, 12.0), Vector2(15.5, 2.0), Vector2(20.0, -7.0), Vector2(22.2, -10.8)],
]

var _wl := PackedFloat32Array()  # water level along the stream, every WL_STEP from STREAM_Z0
var _tgrid := PackedFloat32Array()   # distance to the nearest trail, 1 m cells over the detailed ground
var _tw := 0
var _td := 0
var _ruin_y := 0.0
var _br_c := Vector2.ZERO        # bridge: centre, direction along it, end heights, middle height
var _br_a := Vector2.ZERO
var _br_y0 := 0.0
var _br_y1 := 0.0
var _br_ym := 0.0
var _hatch_lid: Node3D
var _hatch_open := false
var _hatch_k := 0.0
var _big_trees: Array = []       # [Vector2, trunk radius at chest height] for the trail marks
var _stone: ShaderMaterial

func _layout() -> void:
	track_gauge = 1.1               # timber trucks go wider than a farm cart
	lineup_pos = [Vector3(3.3, 0, 16.6), Vector3(4.5, 0, 16.0), Vector3(5.75, 0, 16.3), Vector3(6.9, 0, 16.9), Vector3(7.9, 0, 17.6)]
	cam_views = {"team": [Vector3(3.2, 1.2, 21.1), Vector3(3.95, 0.85, 16.2)]}
	rare = [[Snail.Species.ALBINO, 0.0025], [Snail.Species.LEFTY, 0.0018]]
	snail_k = 1.15
	light_k = 0.55
	fog_k = 1.5
	amb = {"rain": 1.0, "frogs": 0.45, "crickets": 0.5}
	# trodden, waterlogged spots where the trails meet the stream and cross wet hollows
	mud_spots = [
		[Vector2(-2.4, 6.6), Vector2(1.6, 1.1), 0.4],
		[Vector2(-8.4, 7.6), Vector2(1.5, 1.2), -0.3],
		[Vector2(-0.4, 11.2), Vector2(2.0, 1.3), 1.1],
		[Vector2(15.0, 3.0), Vector2(2.4, 1.4), 1.0],
		[Vector2(-21.5, -3.0), Vector2(2.6, 1.6), 0.6],
	]
	_ruin_y = _base_h(RUIN.x, RUIN.y)
	_build_water_level()
	_build_trail_grid()
	_br_c = Vector2(stream_x(BRIDGE_Z), BRIDGE_Z)
	var t := Vector2(_stream_dx(BRIDGE_Z), 1.0).normalized()
	_br_a = Vector2(t.y, -t.x)

# --- the stream -------------------------------------------------------------------------------

func stream_x(z: float) -> float:
	return -14.0 + 7.0 * sin(0.075 * z + 0.6) + 2.5 * sin(0.19 * z)

func _stream_dx(z: float) -> float:
	return 0.525 * cos(0.075 * z + 0.6) + 0.475 * cos(0.19 * z)

## About how far a point is from the middle of the stream.
func _stream_d(x: float, z: float) -> float:
	if z > STREAM_Z1 + 1.5:
		return 999.0
	var s := _stream_dx(z)
	return absf(x - stream_x(z)) / sqrt(1.0 + s * s)

func _build_water_level() -> void:
	var n := int((STREAM_Z1 + 2.0 - STREAM_Z0) / WL_STEP) + 1
	_wl.resize(n)
	for i in n:
		var z := STREAM_Z0 + i * WL_STEP
		_wl[i] = _base_h(stream_x(z), z) - 0.22
	# water never runs uphill: downstream it only drops
	for i in range(1, n):
		_wl[i] = minf(_wl[i], _wl[i - 1] - 0.003)
	for pass_i in 6:
		var o := _wl.duplicate()
		for i in range(1, n - 1):
			o[i] = 0.25 * _wl[i - 1] + 0.5 * _wl[i] + 0.25 * _wl[i + 1]
		_wl = o

func water_level(z: float) -> float:
	var f := clampf((z - STREAM_Z0) / WL_STEP, 0.0, _wl.size() - 1.001)
	var i := int(f)
	return lerpf(_wl[i], _wl[i + 1], f - i)

func water_depth(x: float, z: float) -> float:
	if z > STREAM_Z1 + 0.3 or z < WATER_Z0:
		return 0.0
	if _stream_d(x, z) > 1.15:
		return 0.0
	return maxf(0.0, water_level(z) - ground_y(x, z))

# --- trails ----------------------------------------------------------------------------------

func _build_trail_grid() -> void:
	_tw = int(inner.size.x) + 1
	_td = int(inner.size.y) + 1
	_tgrid.resize(_tw * _td)
	_tgrid.fill(9.0)
	for tr in TRAILS:
		for i in (tr as Array).size() - 1:
			var a: Vector2 = tr[i]
			var b: Vector2 = tr[i + 1]
			var ab := b - a
			var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(4, 4)
			var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(4, 4)
			for gz in range(maxi(0, int(lo.y - inner.position.y)), mini(_td, int(hi.y - inner.position.y) + 1)):
				for gx in range(maxi(0, int(lo.x - inner.position.x)), mini(_tw, int(hi.x - inner.position.x) + 1)):
					var p := Vector2(inner.position.x + gx, inner.position.y + gz)
					var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
					var d := p.distance_to(a + ab * t)
					var k := gz * _tw + gx
					if d < _tgrid[k]:
						_tgrid[k] = d

func _trail_d(x: float, z: float) -> float:
	var fx := x - inner.position.x
	var fz := z - inner.position.y
	if fx < 0.0 or fz < 0.0 or fx >= _tw - 1 or fz >= _td - 1:
		return 9.0
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var a := lerpf(_tgrid[iz * _tw + ix], _tgrid[iz * _tw + ix + 1], tx)
	var b := lerpf(_tgrid[(iz + 1) * _tw + ix], _tgrid[(iz + 1) * _tw + ix + 1], tx)
	return lerpf(a, b, tz)

func _clearing_k(x: float, z: float) -> float:
	var q := (Vector2(x, z) - CLEARING) / CLEARING_R
	return smoothstep(1.15, 0.75, q.length())

func _ruin_local(x: float, z: float) -> Vector2:
	var dx := x - RUIN.x
	var dz := z - RUIN.y
	return Vector2(dx * cos(RUIN_YAW) - dz * sin(RUIN_YAW), dx * sin(RUIN_YAW) + dz * cos(RUIN_YAW))

func _ruin_world(l: Vector2) -> Vector2:
	return RUIN + Vector2(l.x * cos(RUIN_YAW) + l.y * sin(RUIN_YAW), -l.x * sin(RUIN_YAW) + l.y * cos(RUIN_YAW))

func _ruin_k(x: float, z: float) -> float:
	var l := _ruin_local(x, z)
	return smoothstep(1.6, 0.0, maxf(absf(l.x) - RUIN_HALF.x, absf(l.y) - RUIN_HALF.y))

# --- the land --------------------------------------------------------------------------------

func _base_h(x: float, z: float) -> float:
	var h := 0.45 * _noise.get_noise_2d(x, z) + 0.12 * _noise2.get_noise_2d(x, z)
	h += 0.16 * _noise2.get_noise_2d(x * 0.35 + 40.0, z * 0.35)     # old root plates and mounds
	h += clampf((-z - 4.0) * 0.03, -0.25, 1.4)
	var out := maxf(maxf(absf(x) - 55.0, -z - 45.0), 0.0)
	h += pow(out / 40.0, 1.6) * 9.0 * (0.6 + 0.4 * _noise.get_noise_2d(x * 0.4, z * 0.4))
	if z > 45.0:
		h += (z - 45.0) * 0.02 * (1.0 + _noise.get_noise_2d(x * 0.2, z * 0.2))
	return h

func _height(x: float, z: float) -> float:
	var h := _base_h(x, z)
	# the stream runs in its own small valley
	var sw := 0.0
	var sd := _stream_d(x, z)
	if sd < 9.0:
		var wl := water_level(z)
		var chan := wl - 0.3 + 0.52 * smoothstep(0.15, 1.45, sd) + 0.07 * maxf(sd - 1.45, 0.0)
		sw = smoothstep(9.0, 1.6, sd) * (1.0 - smoothstep(STREAM_Z1 - 0.6, STREAM_Z1 + 0.8, z))
		h = lerpf(h, chan, sw)
	# the forester's house stood on a level floor
	h = lerpf(h, _ruin_y, _ruin_k(x, z))
	var pad_k := _pad_k(x, z)
	h -= 0.35 * exp(-pow((z - DITCH_Z) / 1.1, 2.0)) * (1.0 - pad_k) * (1.0 - sw)
	h -= 0.05 * smoothstep(1.2, 0.2, _trail_d(x, z))
	var road_k := smoothstep(25.8, 27.0, z) * (1.0 - smoothstep(33.2, 34.6, z))
	var road_h := 0.18 - 0.03 * pow((z - ROAD_Z) / 3.0, 2.0)
	h = lerpf(h, road_h, road_k)
	h = lerpf(h, 0.12, pad_k * (1.0 - road_k))
	return h

func _mix(x: float, z: float) -> Array:
	var n := _noise2.get_noise_2d(x * 2.3, z * 2.3)
	var n2 := _noise.get_noise_2d(x * 0.9 + 17.0, z * 0.9)
	var leaves := 1.0
	var grass := 0.06 + 0.4 * smoothstep(0.2, 0.6, n2)       # moss and a little grass in the light gaps
	var mud := 0.12 + smoothstep(0.35, 0.7, n) * 0.4
	var road := 0.0
	var puddle := 0.0
	# the landing by the road is open to the sky: grass and weeds
	var ck := maxf(_clearing_k(x, z), smoothstep(21.0, 24.0, z))
	grass = lerpf(grass, 0.95, ck)
	leaves *= 1.0 - 0.75 * ck
	# stream banks: bare wet earth at the water, lush green above it
	var sd := _stream_d(x, z)
	if sd < 3.2:
		var bank := smoothstep(0.9, 1.5, sd) * smoothstep(3.2, 1.8, sd)
		mud += smoothstep(1.7, 0.9, sd) * 1.3
		grass += bank * 0.9
		leaves *= 0.35 + 0.65 * smoothstep(1.1, 2.8, sd)
		puddle = maxf(puddle, smoothstep(1.2, 0.9, sd) * 0.65)
	var td := _trail_d(x, z)
	if td < 1.5:
		var k := smoothstep(1.5, 0.35, td)
		mud += k * 0.95
		leaves *= 1.0 - 0.7 * k
		grass *= 1.0 - 0.85 * k
		puddle = maxf(puddle, k * smoothstep(0.2, 0.55, _noise.get_noise_2d(x * 2.4, z * 2.4)) * 0.8)
	var rk2 := _ruin_k(x, z)
	if rk2 > 0.0:
		mud += rk2 * 0.5
		road += rk2 * 0.25
		grass *= 1.0 - rk2 * 0.7
	var dk := exp(-pow((z - DITCH_Z) / 0.9, 2.0))
	mud += dk * 0.6
	puddle = maxf(puddle, dk * smoothstep(0.0, 0.5, _noise.get_noise_2d(x * 1.5, z)) * (1.0 - _pad_k(x, z)))
	var pk := _pad_k(x, z)
	if pk > 0.0:
		mud += pk * 1.2
		road += pk * 0.6
		grass *= 1.0 - pk
		leaves *= 1.0 - pk
		puddle = maxf(puddle, pk * smoothstep(0.2, 0.6, _noise.get_noise_2d(x * 2.0, z * 2.0)))
	# a gravel forest road: grey stones in brown earth, water standing in the wheel ruts
	var rk := smoothstep(26.2, 27.0, z) * (1.0 - smoothstep(33.4, 34.2, z))
	if rk > 0.0:
		var rut := exp(-pow((absf(z - ROAD_Z) - track_gauge) / 0.35, 2.0))
		road = maxf(road, rk * 0.55)
		mud = lerpf(mud, 0.9 + rut * 0.5, rk)
		grass *= 1.0 - rk
		leaves *= 1.0 - rk
		puddle = maxf(puddle, rk * rut * smoothstep(-0.1, 0.4, _noise.get_noise_2d(x * 1.1, z * 3.0)))
	return [maxf(mud, 0.0), maxf(grass, 0.0), maxf(leaves, 0.0), road, puddle]

## The gravel road carries the ruts here.
func _track_at(x: float, z: float) -> Vector4:
	return Vector4(z - ROAD_Z, x, 1, 0) if absf(z - ROAD_Z) < 3.0 else NO_TRACK

func _tall_grass(x: float, z: float) -> float:
	var sd := _stream_d(x, z)
	var bank := smoothstep(1.2, 1.7, sd) * smoothstep(3.0, 2.0, sd)
	var edge := smoothstep(0.3, 0.0, absf(_clearing_k(x, z) - 0.5) - 0.2)
	return clampf(exp(-pow((z - DITCH_Z) / 1.6, 2.0)) * (1.0 - _pad_k(x, z)) + bank + 0.6 * edge, 0.0, 1.0)

func _flowers_ok(x: float, z: float) -> bool:
	return _clearing_k(x, z) > 0.5 and z < DITCH_Z - 1.5

func _carpet_k(x: float, z: float) -> float:
	var rel := Vector2(x, z) - _br_c
	if absf(rel.dot(_br_a)) < BRIDGE_L + 0.4 and absf(rel.dot(Vector2(-_br_a.y, _br_a.x))) < BRIDGE_W + 0.4:
		return 0.0
	return 1.0 - _pad_k(x, z)

func _far_col(x: float, z: float) -> Color:
	if z > 26.6 and z < 33.6:
		return Color(0.9, 0.0, 0.0, 0.55)
	return Color(0.12, 0.12, 1.0, 0.0)

## On the bridge feet stand on its planks.
func floor_y(x: float, z: float) -> float:
	var g := ground_y(x, z)
	var rel := Vector2(x, z) - _br_c
	var s := rel.dot(_br_a)
	if absf(s) > BRIDGE_L + 0.05:
		return g
	if absf(rel.dot(Vector2(-_br_a.y, _br_a.x))) > BRIDGE_W:
		return g
	return maxf(g, _deck_y(s))

func _deck_y(s: float) -> float:
	var u := clampf((absf(s) - BRIDGE_L * 0.4) / (BRIDGE_L * 0.6), 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	var end_y := (_br_y0 if s < 0.0 else _br_y1) + 0.07
	return lerpf(_br_ym, end_y, u)

# --- props -----------------------------------------------------------------------------------

func _props() -> void:
	_stone = MeshLib.shader_mat("res://shaders/stone.gdshader")
	_block(Vector2(van_pos.x, van_pos.z), 4.5)
	_block(Vector2(car_pos.x, car_pos.z), 3.2)
	_block(Vector2(scale_pos.x, scale_pos.z), 2.0)
	_block(Vector2(spawn.x, spawn.z), 1.5)
	_block(Vector2(4.8, 16.5), 3.2)          # where the team lines up
	_block(RUIN, 5.0)
	_block(SEAT, 2.4)
	_water()
	_bridge()
	_culvert()
	_ruin()
	_high_seat(SEAT, 1.3)
	_landing()
	_sign()
	_logs()
	_boulders()
	_mark_water()
	# snails like the wet banks
	var z := play.position.y + 1.0
	while z < DITCH_Z:
		for sgn in [-1.0, 1.0]:
			var x: float = stream_x(z) + sgn * 1.7
			_habitat.append([Vector2(x, z), 1.2, 1.3])
		z += 2.5

func _water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := 1.15
	var prev: Array = []
	var along := 0.0
	var last := Vector3.ZERO
	var z := WATER_Z0
	while z <= STREAM_Z1 + 0.01:
		var c := Vector3(stream_x(z), water_level(z), z)
		if not prev.is_empty():
			along += Vector2(c.x - last.x, c.z - last.z).length()
		var t := Vector2(_stream_dx(z), 1.0).normalized()
		var n := Vector2(t.y, -t.x)
		var row := [Vector3(c.x - n.x * hw, c.y, c.z - n.y * hw), Vector3(c.x + n.x * hw, c.y, c.z + n.y * hw), along]
		if not prev.is_empty():
			var l0: Vector3 = prev[0]
			var r0: Vector3 = prev[1]
			var l1: Vector3 = row[0]
			var r1: Vector3 = row[1]
			var a0: float = prev[2]
			var way := Vector2(l1.x + r1.x - l0.x - r0.x, l1.z + r1.z - l0.z - r0.z)
			for v in [[l0, -hw, a0], [r0, hw, a0], [l1, -hw, along], [r0, hw, a0], [r1, hw, along], [l1, -hw, along]]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v[1], v[2]))
				st.set_uv2(way.normalized())
				st.set_color(Color(clampf((l0.y - l1.y) / maxf(0.1, way.length() * 0.5) / 0.16, 0.0, 1.0), 0.0, 0.0))
				st.add_vertex(v[0])
		prev = row
		last = c
		z += 0.5
	var wm := open_water("water", 0.42, Vector3(0.022, 0.028, 0.017), Vector3(1.30, 0.85, 1.35), 1.0, 0.34)
	add_child(MeshLib.mi(st.commit(), wm, Vector3.ZERO, Vector3.ZERO, false))
	# a jam of old trunks where the stream comes in from the hills, and stones in the water
	var jz := WATER_Z0 + 0.6
	var jx := stream_x(jz)
	var jy := water_level(jz)
	var logm := MeshLib.vc(0.85)
	for k in 3:
		var trunk := MeshLib.mi(MeshLib.log_mesh(), logm, Vector3(jx + 0.3 * k, jy + 0.1 + 0.25 * k, jz - 0.4 * k + 0.4))
		trunk.basis = Basis(Vector3.UP, PI / 2 + 0.25 * (k - 1) + 0.1) * Basis(Vector3.RIGHT, 0.08 * (k - 1)) * Basis.from_scale(Vector3(0.5 - 0.06 * k, 0.5 - 0.06 * k, 4.6 + k))
		add_child(trunk)
	var rocks: Array = []
	z = WATER_Z0 + 2.0
	while z < STREAM_Z1 - 1.0:
		if rng.randf() < 0.45:
			var off := rng.randf_range(-0.7, 0.7)
			var s := rng.randf_range(0.25, 0.55)
			var t2 := Vector2(_stream_dx(z), 1.0).normalized()
			var x := stream_x(z) + t2.y * off
			var zz := z - t2.x * off
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s, s * 0.8, s))
			rocks.append(Transform3D(b, Vector3(x, water_level(zz) - s * 0.18, zz)))
		z += 1.6
	_scatter(MeshLib.rock_mesh(1), MeshLib.vc(0.6), rocks, [], 20.0, 50.0, false)

## Snails can't be in the water or under the bridge.
func _mark_water() -> void:
	var z := play.position.y
	while z < play.end.y:
		if z <= STREAM_Z1 + 0.3:
			var cx := stream_x(z)
			var x := cx - 1.6
			while x < cx + 1.6:
				if water_depth(x, z) > 0.005:
					_solid_set(x, z)
				x += SOLID_CELL * 0.5
		z += SOLID_CELL * 0.5
	solid_box(_br_c, Vector2(BRIDGE_W + 0.1, BRIDGE_L), atan2(_br_a.x, _br_a.y))

func _bridge() -> void:
	var e0 := _br_c - _br_a * BRIDGE_L
	var e1 := _br_c + _br_a * BRIDGE_L
	_br_y0 = ground_y(e0.x, e0.y)
	_br_y1 = ground_y(e1.x, e1.y)
	var wl := water_level(BRIDGE_Z)
	_br_ym = maxf((_br_y0 + _br_y1) * 0.5 + 0.12, wl + 0.5)
	_block(_br_c, BRIDGE_L + 0.8)
	var root := Node3D.new()
	root.position = Vector3(_br_c.x, 0.0, _br_c.y)
	var yaw := atan2(_br_a.x, _br_a.y)       # local +z runs along the bridge
	root.rotation.y = yaw
	add_child(root)
	var woods := [MeshLib.std(Color(0.38, 0.33, 0.27), 0.9), MeshLib.std(Color(0.33, 0.29, 0.24), 0.92), MeshLib.std(Color(0.42, 0.37, 0.3), 0.88)]
	var r := RandomNumberGenerator.new()
	r.seed = 5
	# two trunks laid from bank to bank carry the planks
	var logm := MeshLib.vc(0.85)
	for sx in [-0.42, 0.42]:
		var beam := MeshLib.mi(MeshLib.log_mesh(), logm, Vector3(sx, _br_ym - 0.17, 0.0))
		# mossy side turned down and outwards: the planks keep the top dry
		beam.basis = Basis(Vector3.UP, 0.02 * sx) * Basis(Vector3(0, 0, 1), 2.3 * signf(sx)) * Basis.from_scale(Vector3(0.26, 0.26, BRIDGE_L * 1.7))
		root.add_child(beam)
	var s := -BRIDGE_L + 0.1
	while s < BRIDGE_L - 0.05:
		var y := _deck_y(s)
		var slope := (_deck_y(s + 0.05) - _deck_y(s - 0.05)) / 0.1
		var plank := MeshLib.box(Vector3(1.32 + r.randf_range(-0.06, 0.06), 0.05, 0.19), woods[r.randi() % 3],
			Vector3(r.randf_range(-0.04, 0.04), y - 0.025, s), Vector3(-atan(slope), r.randf_range(-0.04, 0.04), r.randf_range(-0.015, 0.015)))
		root.add_child(plank)
		s += 0.215 + r.randf_range(0.0, 0.02)
	# hand rails on posts
	var posts := [-BRIDGE_L * 0.85, -BRIDGE_L * 0.42, 0.0, BRIDGE_L * 0.42, BRIDGE_L * 0.85]
	for sx in [-0.6, 0.6]:
		var tops: Array = []
		for ps in posts:
			var py := _deck_y(ps)
			root.add_child(MeshLib.box(Vector3(0.09, 1.05, 0.09), woods[0], Vector3(sx, py + 0.45, ps), Vector3(0, 0, r.randf_range(-0.03, 0.03))))
			tops.append(Vector3(sx, py + 0.95, ps))
		for i in tops.size() - 1:
			var a: Vector3 = tops[i]
			var b: Vector3 = tops[i + 1]
			var rail := MeshLib.cyl(0.035, 0.035, a.distance_to(b) + 0.08, woods[1], (a + b) * 0.5, Vector3(PI / 2 - atan2(b.y - a.y, b.z - a.z), 0, 0), 8)
			root.add_child(rail)
		# you can't walk off the side, nor wade through under it
		var bottom := wl - 0.45
		var top := _br_ym + 1.1
		var c: Vector2 = _br_c + Vector2(cos(yaw), -sin(yaw)) * sx
		MeshLib.static_box(self, Vector3(0.12, top - bottom, BRIDGE_L * 1.7), Vector3(c.x, (top + bottom) * 0.5, c.y), yaw)

func _culvert() -> void:
	var z := STREAM_Z1 + 0.15
	var x := stream_x(z)
	var wl := water_level(z)
	var conc := MeshLib.std(Color(0.55, 0.54, 0.5), 0.9)
	var root := Node3D.new()
	root.position = Vector3(x, wl, z)
	add_child(root)
	root.add_child(MeshLib.box(Vector3(2.8, 1.2, 0.35), conc, Vector3(0, 0.45, 0.25)))
	root.add_child(MeshLib.cyl(0.46, 0.46, 0.5, conc, Vector3(0, 0.18, 0.0), Vector3(PI / 2, 0, 0), 20))
	root.add_child(MeshLib.cyl(0.4, 0.4, 0.52, MeshLib.std(Color(0.01, 0.01, 0.01), 1.0), Vector3(0, 0.18, 0.02), Vector3(PI / 2, 0, 0), 20))
	MeshLib.static_box(self, Vector3(2.8, 1.4, 0.5), Vector3(x, wl + 0.5, z + 0.25))

# --- the ruin --------------------------------------------------------------------------------

## A broken wall from a to b (ruin frame), its top following `tops`, into one vertex-coloured mesh.
func _wall_into(st: SurfaceTool, a: Vector2, b: Vector2, thick: float, tops: Array, y0: float) -> void:
	var dir := (b - a).normalized()
	var nrm := Vector2(dir.y, -dir.x)
	var n := tops.size()
	var outer: Array = []
	var inner_p: Array = []
	for i in n:
		var p := a.lerp(b, float(i) / float(n - 1))
		var y: float = tops[i]
		outer.append([Vector3(p.x + nrm.x * thick * 0.5, y0, p.y + nrm.y * thick * 0.5), y])
		inner_p.append([Vector3(p.x - nrm.x * thick * 0.5, y0, p.y - nrm.y * thick * 0.5), y])
	var n3 := Vector3(nrm.x, 0, nrm.y)
	for side in [[outer, n3], [inner_p, -n3]]:
		var pts: Array = side[0]
		var fn: Vector3 = side[1]
		for i in n - 1:
			var p0: Vector3 = pts[i][0]
			var p1: Vector3 = pts[i + 1][0]
			var h0: float = pts[i][1]
			var h1: float = pts[i + 1][1]
			_quad_into(st, [p0, p1, p1 + Vector3(0, h1, 0), p0 + Vector3(0, h0, 0)], fn, y0, [h0, h1, h1, h0])
	# the broken top
	for i in n - 1:
		var o0: Vector3 = outer[i][0] + Vector3(0, outer[i][1], 0)
		var o1: Vector3 = outer[i + 1][0] + Vector3(0, outer[i + 1][1], 0)
		var i0: Vector3 = inner_p[i][0] + Vector3(0, inner_p[i][1], 0)
		var i1: Vector3 = inner_p[i + 1][0] + Vector3(0, inner_p[i + 1][1], 0)
		var tn := Vector3(o1 - o0).cross(i0 - o0).normalized()
		if tn.y < 0.0:
			tn = -tn
		_quad_into(st, [o0, o1, i1, i0], tn, y0, [-1.0, -1.0, -1.0, -1.0])
	# end caps
	for e in [[0, -1.0], [n - 1, 1.0]]:
		var o: Array = outer[e[0]]
		var ip: Array = inner_p[e[0]]
		var cn := Vector3(dir.x, 0, dir.y) * float(e[1])
		var oh: float = o[1]
		var ih: float = ip[1]
		_quad_into(st, [o[0], ip[0], ip[0] + Vector3(0, ih, 0), o[0] + Vector3(0, oh, 0)], cn, y0, [oh, ih, ih, oh])

## One flat quad, wound so its front faces along `fn` (Godot's fronts are clockwise).
func _quad_into(st: SurfaceTool, q: Array, fn: Vector3, y0: float, tops: Array) -> void:
	var tri := [0, 1, 2, 0, 2, 3]
	if Vector3(q[2] - q[0]).cross(q[1] - q[0]).dot(fn) < 0.0:
		tri = [0, 2, 1, 0, 3, 2]
	for k in tri:
		var v: Vector3 = q[k]
		st.set_normal(fn)
		st.set_color(_wall_col(v, y0, tops[k]))
		st.add_vertex(v)

## Stone colour, damp at the foot; alpha is moss, from the ground up and from the broken top down.
func _wall_col(v: Vector3, y0: float, top: float) -> Color:
	var h := v.y - y0
	var c := Color(0.66, 0.62, 0.53).lerp(Color(0.5, 0.47, 0.42), 0.5 + 0.5 * sin(v.x * 2.1 + v.z * 1.3))
	c = c.lerp(Color(0.34, 0.32, 0.27), smoothstep(0.6, 0.0, h) * 0.6)
	if top < 0.0:
		c.a = 0.9
	else:
		c.a = clampf(smoothstep(0.5, 0.0, h) * 0.7 + smoothstep(0.45, 0.0, absf(top - h)) * 0.55, 0.0, 1.0)
	return c

func _ruin() -> void:
	var root := Node3D.new()
	root.position = Vector3(RUIN.x, _ruin_y, RUIN.y)
	root.rotation.y = RUIN_YAW
	add_child(root)
	var hx := RUIN_HALF.x
	var hz := RUIN_HALF.y
	var t := 0.5
	# [from, to, tops] in the ruin's frame; gaps for the door and the windows
	var walls := [
		[Vector2(-hx - 0.25, -hz), Vector2(hx + 0.25, -hz), [2.7, 2.8, 2.5, 2.0, 1.3, 0.85, 1.15, 1.7, 1.4]],
		[Vector2(-hx, hz + 0.25), Vector2(-hx, -hz - 0.25), [0.5, 0.75, 0.42, 0.95, 1.6, 2.3, 2.7]],
		[Vector2(hx, -hz - 0.25), Vector2(hx, -0.6), [1.4, 1.7, 1.5]],
		[Vector2(hx, -0.6), Vector2(hx, 0.45), [0.85, 0.8]],
		[Vector2(hx, 0.45), Vector2(hx, hz + 0.25), [1.55, 1.1, 0.6]],
		[Vector2(hx + 0.25, hz), Vector2(1.5, hz), [0.95, 1.4, 1.75]],
		[Vector2(0.5, hz), Vector2(-1.2, hz), [1.95, 2.05, 1.7]],
		[Vector2(-1.2, hz), Vector2(-2.2, hz), [0.85, 0.82]],
		[Vector2(-2.2, hz), Vector2(-hx - 0.25, hz), [1.4, 0.9, 0.5]],
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for w in walls:
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var tops: Array = w[2]
		_wall_into(st, a, b, t, tops, -0.15)
		var top := 0.0
		for v in tops:
			top = maxf(top, float(v))
		var c := _ruin_world((a + b) * 0.5)
		var along_x := absf(b.x - a.x) > absf(b.y - a.y)
		var size := Vector3(absf(b.x - a.x), top, t) if along_x else Vector3(t, top, absf(b.y - a.y))
		MeshLib.static_box(self, size, Vector3(c.x, _ruin_y + top * 0.5, c.y), RUIN_YAW)
		solid_box(c, Vector2(size.x, size.z) * 0.5 + Vector2(0.05, 0.05), RUIN_YAW)
		var steps := int(a.distance_to(b) / 1.5) + 1
		for k in steps:
			_habitat.append([_ruin_world(a.lerp(b, (k + 0.5) / steps)), 1.4, 1.6])
	root.add_child(MeshLib.mi(st.commit(), _stone))
	# the chimney stack still stands in the back corner
	var brick := ShaderMaterial.new()
	brick.shader = _stone.shader
	brick.set_shader_parameter("brick", 1.0)
	brick.set_shader_parameter("tint", Color(0.62, 0.34, 0.25))
	brick.set_shader_parameter("moss_k", 0.15)
	root.add_child(MeshLib.box(Vector3(0.72, 3.9, 0.72), brick, Vector3(-hx + 0.55, 1.8, -hz + 0.5), Vector3(0, 0, 0.025)))
	# the roof is long gone: one beam lies across the floor, stones in heaps along the walls
	var beam := MeshLib.mi(MeshLib.log_mesh(), MeshLib.vc(0.85), Vector3(0.6, 0.45, 0.2))
	beam.basis = Basis(Vector3.UP, 1.1) * Basis(Vector3.RIGHT, -0.16) * Basis.from_scale(Vector3(0.2, 0.22, 4.6))
	root.add_child(beam)
	var rubble: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 31
	for k in 46:
		var l := Vector2(r.randf_range(-hx - 0.9, hx + 0.9), r.randf_range(-hz - 0.9, hz + 0.9))
		var on_wall := absf(absf(l.x) - hx) < 0.9 or absf(absf(l.y) - hz) < 0.9
		if not on_wall and r.randf() < 0.7:
			continue
		if (l - HATCH).length() < 1.0 or (l - Vector2(1.0, hz)).length() < 1.0:
			continue
		var w := _ruin_world(l)
		var s := r.randf_range(0.18, 0.42)
		var b := Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3(s * 1.3, s * 0.55, s))
		rubble.append(Transform3D(b, Vector3(w.x, ground_y(w.x, w.y) - s * 0.1, w.y)))
	_scatter(MeshLib.rock_mesh(2), MeshLib.vc(0.9), rubble, [], 30.0, 60.0, true)
	_hatch(root)

func _hatch(root: Node3D) -> void:
	var p := Vector3(HATCH.x, 0.0, HATCH.y)
	var frame := MeshLib.std(Color(0.5, 0.48, 0.43), 0.9)
	# a stone curb round the opening, a dark shaft and the first step
	for e in [[Vector3(0, 0.07, -0.47), Vector3(1.24, 0.22, 0.16)], [Vector3(0, 0.07, 0.47), Vector3(1.24, 0.22, 0.16)],
			[Vector3(-0.54, 0.07, 0), Vector3(0.16, 0.22, 0.8)], [Vector3(0.54, 0.07, 0), Vector3(0.16, 0.22, 0.8)]]:
		root.add_child(MeshLib.box(e[1], frame, p + e[0]))
	var hole := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.94, 0.8)
	hole.mesh = pm
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.0, 0.0, 0.0)
	hole.material_override = black
	hole.position = p + Vector3(0, 0.12, 0)
	root.add_child(hole)
	root.add_child(MeshLib.box(Vector3(0.86, 0.05, 0.26), frame, p + Vector3(0, 0.1, 0.26)))
	# the lid hinges on its far edge
	_hatch_lid = Node3D.new()
	_hatch_lid.position = p + Vector3(0, 0.19, -0.42)
	root.add_child(_hatch_lid)
	var wood := MeshLib.std(Color(0.34, 0.27, 0.2), 0.9)
	for k in 5:
		_hatch_lid.add_child(MeshLib.box(Vector3(0.19, 0.05, 0.92), wood, Vector3(-0.42 + k * 0.21, 0.0, 0.43)))
	for zz in [0.18, 0.7]:
		_hatch_lid.add_child(MeshLib.box(Vector3(0.98, 0.035, 0.08), wood, Vector3(0, 0.035, zz)))
	var iron := MeshLib.std(Color(0.22, 0.17, 0.14), 0.6, 0.6)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.045
	ring.outer_radius = 0.065
	_hatch_lid.add_child(MeshLib.mi(ring, iron, Vector3(0, 0.035, 0.78)))
	for bx in [-0.32, 0.32]:
		_hatch_lid.add_child(MeshLib.box(Vector3(0.05, 0.02, 0.3), iron, Vector3(bx, 0.035, 0.15)))
	var w := _ruin_world(HATCH)
	solid_circle(w, 0.7)
	if Maps.unlocked("pince"):
		_hatch_open = true
		_hatch_k = 1.0
		_hatch_lid.rotation.x = -1.95

func use(id: String) -> void:
	if id != "hatch" or _hatch_open:
		return
	_hatch_open = true
	interactables = interactables.filter(func(it): return it.id != "hatch")
	var w := _ruin_world(HATCH)
	Game.play_at("slide", Vector3(w.x, _ruin_y + 0.3, w.y), self, 0.0)

func _process(dt: float) -> void:
	super._process(dt)
	if _hatch_open and _hatch_k < 1.0 and _hatch_lid:
		_hatch_k = minf(1.0, _hatch_k + dt * 0.7)
		_hatch_lid.rotation.x = -1.95 * (1.0 - pow(1.0 - _hatch_k, 3.0))

# --- the rest of the wood ------------------------------------------------------------------

func _high_seat(p: Vector2, yaw: float) -> void:
	var root := Node3D.new()
	_on_ground(root, p.x, p.y, yaw)
	var wood := _wood_mat(Color(0.35, 0.29, 0.22))
	var dark := _wood_mat(Color(0.27, 0.22, 0.17))
	var gy := ground_y(p.x, p.y)
	var lean := atan2(0.33, 3.2)
	for leg in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var mid: Vector2 = leg * 0.785
		root.add_child(MeshLib.cyl(0.07, 0.09, 3.3, wood, Vector3(mid.x, 1.6, mid.y), Vector3(-leg.y * lean, 0, leg.x * lean)))
		var foot: Vector2 = leg * 0.95
		var w := p + Vector2(foot.x * cos(yaw) + foot.y * sin(yaw), -foot.x * sin(yaw) + foot.y * cos(yaw))
		MeshLib.static_cyl(self, 0.12, 3.0, Vector3(w.x, gy + 1.5, w.y))
		solid_circle(w, 0.15)
	# cross braces
	for side in [[Vector3(0, 1.4, -0.8), 0.0], [Vector3(0, 1.4, 0.8), 0.0], [Vector3(-0.8, 1.4, 0), PI / 2], [Vector3(0.8, 1.4, 0), PI / 2]]:
		root.add_child(MeshLib.box(Vector3(2.0, 0.06, 0.05), dark, side[0], Vector3(0, side[1], 0.75)))
	root.add_child(MeshLib.box(Vector3(1.5, 0.08, 1.5), wood, Vector3(0, 3.2, 0)))
	# the hide: boarded sides with a long slot to look out of
	for s in [[Vector3(0, 3.55, -0.72), Vector3(1.5, 0.6, 0.05)], [Vector3(-0.72, 3.55, 0), Vector3(0.05, 0.6, 1.5)], [Vector3(0.72, 3.55, 0), Vector3(0.05, 0.6, 1.5)],
			[Vector3(0, 3.5, 0.72), Vector3(1.5, 0.5, 0.05)], [Vector3(0, 4.18, -0.72), Vector3(1.5, 0.28, 0.05)], [Vector3(-0.72, 4.18, 0), Vector3(0.05, 0.28, 1.5)], [Vector3(0.72, 4.18, 0), Vector3(0.05, 0.28, 1.5)]]:
		root.add_child(MeshLib.box(s[1], wood, s[0]))
	for c in [Vector2(-0.72, -0.72), Vector2(0.72, -0.72), Vector2(-0.72, 0.72), Vector2(0.72, 0.72)]:
		root.add_child(MeshLib.box(Vector3(0.07, 1.15, 0.07), dark, Vector3(c.x, 3.8, c.y)))
	root.add_child(MeshLib.box(Vector3(1.85, 0.05, 1.9), MeshLib.std(Color(0.12, 0.12, 0.12), 0.7), Vector3(0, 4.42, 0.05), Vector3(-0.12, 0, 0)))
	# the ladder up the front
	for x in [-0.25, 0.25]:
		root.add_child(MeshLib.box(Vector3(0.06, 3.5, 0.06), wood, Vector3(x, 1.65, 1.4), Vector3(-0.2, 0, 0)))
	for k in 10:
		root.add_child(MeshLib.box(Vector3(0.5, 0.04, 0.05), dark, Vector3(0, 0.3 + k * 0.32, 1.72 - k * 0.064)))
	_habitat.append([p, 2.0, 0.8])

## The felling landing by the road: stacked trunks with painted ends, a red-and-white barrier.
func _landing() -> void:
	var bark := MeshLib.std(Color(0.47, 0.45, 0.41), 0.9)
	var ends := MeshLib.std(Color(0.78, 0.66, 0.5), 0.8)
	var paint := MeshLib.std(Color(0.85, 0.16, 0.1), 0.6)
	for pile in [[Vector2(13.0, 16.0), 0.18, 6.0], [Vector2(-3.8, 16.6), -0.12, 5.0]]:
		var p: Vector2 = pile[0]
		var yaw: float = pile[1] + PI / 2
		var length: float = pile[2]
		var root := Node3D.new()
		_on_ground(root, p.x, p.y, yaw)
		var r := RandomNumberGenerator.new()
		r.seed = int(p.x * 7.0)
		for row in 3:
			for i in 4 - row:
				var rad := r.randf_range(0.2, 0.27)
				var x := (i - (3 - row) * 0.5) * 0.5
				var y := 0.24 + row * 0.42
				var off := r.randf_range(-0.25, 0.25)
				root.add_child(MeshLib.cyl(rad, rad + 0.02, length, bark, Vector3(x, y, off), Vector3(PI / 2, 0, 0), 12))
				root.add_child(MeshLib.cyl(rad - 0.01, rad - 0.01, 0.02, ends, Vector3(x, y, off + length * 0.5), Vector3(PI / 2, 0, 0), 12))
				if r.randf() < 0.6:
					root.add_child(MeshLib.cyl(0.05, 0.05, 0.022, paint, Vector3(x + 0.05, y + 0.04, off + length * 0.5 + 0.002), Vector3(PI / 2, 0, 0), 8))
		MeshLib.static_box(self, Vector3(2.1, 1.4, length), Vector3(p.x, ground_y(p.x, p.y) + 0.7, p.y), yaw)
		solid_box(p, Vector2(1.05, length * 0.5), yaw)
		_block(p, length * 0.5 + 0.5)
		for k in 3:
			var o := Vector2(sin(yaw), cos(yaw)) * (k - 1) * length * 0.35
			_habitat.append([p + o, 1.6, 1.2])
	# the barrier where the ruin trail leaves the landing
	var bp := Vector2(8.8, 19.4)
	var root2 := Node3D.new()
	_on_ground(root2, bp.x, bp.y, 1.15)
	var metal := MeshLib.std(Color(0.3, 0.3, 0.3), 0.5, 0.6)
	root2.add_child(MeshLib.cyl(0.06, 0.06, 1.0, metal, Vector3(-1.6, 0.5, 0)))
	root2.add_child(MeshLib.cyl(0.06, 0.06, 1.0, metal, Vector3(1.6, 0.5, 0)))
	for k in 8:
		var col := Color(0.82, 0.12, 0.1) if k % 2 == 0 else Color(0.9, 0.9, 0.88)
		root2.add_child(MeshLib.cyl(0.045, 0.045, 0.4, MeshLib.std(col, 0.5), Vector3(-1.4 + k * 0.4, 0.92, 0), Vector3(0, 0, PI / 2), 8))

func _sign() -> void:
	var p := Vector2(-0.2, 22.3)
	var yaw := PI + 0.25
	var root := Node3D.new()
	_on_ground(root, p.x, p.y, yaw)
	var wood := _wood_mat(Color(0.36, 0.27, 0.19))
	root.add_child(MeshLib.box(Vector3(0.12, 1.9, 0.12), wood, Vector3(-0.75, 0.95, 0)))
	root.add_child(MeshLib.box(Vector3(0.12, 1.9, 0.12), wood, Vector3(0.75, 0.95, 0)))
	root.add_child(MeshLib.box(Vector3(1.9, 0.75, 0.06), _wood_mat(Color(0.46, 0.34, 0.22)), Vector3(0, 1.45, 0)))
	root.add_child(MeshLib.box(Vector3(2.1, 0.06, 0.3), wood, Vector3(0, 1.88, 0)))
	var l := Label3D.new()
	l.text = "BEECH WOODS\nnature trail"
	l.font = load("res://assets/fonts/Nunito.ttf")
	l.font_size = 64
	l.pixel_size = 0.0034
	l.modulate = Color(0.93, 0.86, 0.66)
	l.outline_size = 0
	l.position = Vector3(0, 1.45, -0.035)
	l.rotation.y = PI
	l.double_sided = false
	root.add_child(l)
	MeshLib.static_box(self, Vector3(1.9, 1.9, 0.2), Vector3(p.x, ground_y(p.x, p.y) + 0.95, p.y), yaw)
	_block(p, 1.2)

func _log_ok(c: Vector2, dir: Vector2, length: float, d: float) -> bool:
	for k in 5:
		var q := c + dir * length * (k / 4.0 - 0.5)
		if not play.grow(-1.5).has_point(q):
			return false
		if not _free_spot(q, d * 0.6 + 0.4):
			return false
		if _trail_d(q.x, q.y) < 1.9 or _stream_d(q.x, q.y) < 2.3 or _clearing_k(q.x, q.y) > 0.2:
			return false
	return true

func _logs() -> void:
	var logm := MeshLib.vc(0.85)
	var placed := 0
	for attempt in 140:
		if placed >= 20:
			break
		var c := Vector2(rng.randf_range(play.position.x + 2.0, play.end.x - 2.0), rng.randf_range(play.position.y + 2.0, 12.0))
		var yaw := rng.randf() * TAU
		var dir := Vector2(sin(yaw), cos(yaw))
		var length := rng.randf_range(3.0, 8.5)
		var d := rng.randf_range(0.35, 0.78)
		if not _log_ok(c, dir, length, d):
			continue
		var a := c - dir * length * 0.5
		var b := c + dir * length * 0.5
		var ya := ground_y(a.x, a.y)
		var yb := ground_y(b.x, b.y)
		var trunk := MeshLib.mi(MeshLib.log_mesh(), logm, Vector3(c.x, (ya + yb) * 0.5 + d * 0.32, c.y))
		trunk.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -atan2(yb - ya, length)) * Basis.from_scale(Vector3(d, d, length))
		add_child(trunk)
		MeshLib.static_box(self, Vector3(d * 0.9, d + 0.4, length), Vector3(c.x, (ya + yb) * 0.5 + d * 0.3, c.y), yaw)
		solid_box(c, Vector2(d * 0.48, length * 0.5 + 0.05), yaw)
		var n := int(length / 2.0) + 1
		for k in n:
			var q := a.lerp(b, (k + 0.5) / n)
			_block(q, d * 0.6 + 0.3)
			_habitat.append([q, 1.0 + d, 1.5])
		placed += 1
	# more trunks out in the wood, past where anyone walks
	var far: Array = []
	for i in 160:
		var x := rng.randf_range(-110, 110)
		var z := rng.randf_range(-120, 90)
		if play.grow(1.0).has_point(Vector2(x, z)) or (z > 24.0 and z < 37.0):
			continue
		var yaw := rng.randf() * TAU
		var d := rng.randf_range(0.35, 0.85)
		var length := rng.randf_range(3.0, 9.0)
		var b := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(d, d, length))
		far.append(Transform3D(b, Vector3(x, height(x, z) + d * 0.3, z)))
	_scatter(MeshLib.log_mesh(), logm, far, [], 30.0, 70.0, true)
	# broken stumps, mossy on their north side
	var stumps: Array = []
	for i in 40:
		var x := rng.randf_range(-70, 70)
		var z := rng.randf_range(-60, 20)
		if not _free_spot(Vector2(x, z), 1.0) or _trail_d(x, z) < 1.5 or _stream_d(x, z) < 2.0 or _clearing_k(x, z) > 0.3:
			continue
		var d := rng.randf_range(0.5, 0.95)
		var h := rng.randf_range(0.6, 2.4)
		var b := Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)) * Basis(Vector3.RIGHT, -PI / 2) * Basis.from_scale(Vector3(d, d, h))
		stumps.append(Transform3D(b, Vector3(x, ground_y(x, z) + h * 0.5 - 0.1, z)))
		if in_play(x, z):
			MeshLib.static_cyl(self, d * 0.45, h, Vector3(x, ground_y(x, z) + h * 0.5, z))
			solid_circle(Vector2(x, z), d * 0.48)
			_habitat.append([Vector2(x, z), 1.3, 1.2])
		_block(Vector2(x, z), d * 0.5 + 0.3)
	_scatter(MeshLib.log_mesh(), logm, stumps, [], 30.0, 70.0, true)

func _boulders() -> void:
	var near: Array = []
	var far: Array = []
	for i in 260:
		var x := rng.randf_range(-100, 100)
		var z := rng.randf_range(-110, 80)
		var in_p := play.grow(1.0).has_point(Vector2(x, z))
		if in_p and (near.size() >= 22 or rng.randf() < 0.3):
			continue
		if (z > 24.0 and z < 37.0) or _trail_d(x, z) < 1.6 or _clearing_k(x, z) > 0.2:
			continue
		var s := rng.randf_range(0.5, 1.9) if rng.randf() < 0.7 else rng.randf_range(0.3, 0.6)
		if _stream_d(x, z) < 1.4 + s * 0.5:
			continue
		if not _free_spot(Vector2(x, z), s * 0.5 + 0.3):
			continue
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s, s, s))
		var t := Transform3D(b, Vector3(x, ground_y(x, z) - s * 0.12, z))
		if in_p:
			near.append(t)
			MeshLib.static_cyl(self, s * 0.45, s * 0.62, Vector3(x, ground_y(x, z) + s * 0.2, z))
			solid_circle(Vector2(x, z), s * 0.47)
			_habitat.append([Vector2(x, z), s * 0.5 + 1.0, 1.3])
		else:
			far.append(t)
		_block(Vector2(x, z), s * 0.5 + 0.2)
	var half := near.size() / 2
	_scatter(MeshLib.rock_mesh(0), MeshLib.vc(0.8), near.slice(0, half), [], 30.0, 90.0, true)
	_scatter(MeshLib.rock_mesh(3), MeshLib.vc(0.8), near.slice(half), [], 30.0, 90.0, true)
	_scatter(MeshLib.rock_mesh(4), MeshLib.vc(0.8), far, [], 30.0, 70.0, true)

# --- trees and plants ----------------------------------------------------------------------

func _grid_free(grid: Dictionary, p: Vector2, spacing: float) -> bool:
	var k := Vector2i(int(floor(p.x / 10.0)), int(floor(p.y / 10.0)))
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var cell: Array = grid.get(k + Vector2i(dx, dz), [])
			for q in cell:
				if p.distance_to(q) < spacing:
					return false
	return true

func _grid_add(grid: Dictionary, p: Vector2) -> void:
	var k := Vector2i(int(floor(p.x / 10.0)), int(floor(p.y / 10.0)))
	if not grid.has(k):
		grid[k] = []
	grid[k].append(p)

func _trees() -> void:
	var variants := {0: [], 1: [], 2: [], 3: []}
	var grid := {}
	for i in 6500:
		var x := rng.randf_range(-140, 140)
		var z := rng.randf_range(-160, 130)
		if z > 24.5 and z < 36.5:
			continue
		if _stream_d(x, z) < 2.4 or _trail_d(x, z) < 1.7 or _clearing_k(x, z) > 0.15 or _ruin_k(x, z) > 0.0:
			continue
		var far := maxf(maxf(absf(x) - 52.0, maxf(-z - 40.0, z - 45.0)), 0.0)
		var spacing := 6.2 + far * 0.05
		var p := Vector2(x, z)
		if not _grid_free(grid, p, spacing):
			continue
		if not _free_spot(p, 1.4):
			continue
		_grid_add(grid, p)
		var roll := rng.randf()
		var kind := 2 if roll < 0.62 else (1 if roll < 0.82 else (0 if roll < 0.92 else 3))
		var s: float = [rng.randf_range(1.05, 1.4), rng.randf_range(1.0, 1.3), rng.randf_range(1.3, 1.75), rng.randf_range(0.9, 1.3)][kind]
		variants[kind].append([x, z, rng.randf() * TAU, s])
		if play.grow(8.0).has_point(p):
			_block(p, 1.3)
			_habitat.append([p, 2.4, 0.5])
	# young beeches in the gaps, where an old tree fell
	for i in 420:
		var x := rng.randf_range(-70, 70)
		var z := rng.randf_range(-60, 24)
		var p := Vector2(x, z)
		if _stream_d(x, z) < 2.2 or _trail_d(x, z) < 1.5 or _clearing_k(x, z) > 0.35 or _ruin_k(x, z) > 0.0:
			continue
		if not _grid_free(grid, p, 2.6) or not _free_spot(p, 1.0):
			continue
		_grid_add(grid, p)
		variants[3].append([x, z, rng.randf() * TAU, rng.randf_range(0.55, 1.0)])
		if in_play(x, z):
			_block(p, 0.8)
	for kind in variants:
		var parts := VegLib.tree(kind)
		var xf: Array = []
		for t in variants[kind]:
			xf.append(_xf(t[0], t[1], t[2], t[3], 0.15, false))
			if play.grow(3.0).has_point(Vector2(t[0], t[1])):
				var r: float = parts[2] * t[3]
				MeshLib.static_cyl(self, r, 4.0, Vector3(t[0], ground_y(t[0], t[1]) + 2.0, t[1]))
				if in_play(t[0], t[1]):
					solid_circle(Vector2(t[0], t[1]), r * 1.05)
				if kind == 2:
					_big_trees.append([Vector2(t[0], t[1]), r * 0.94])
		_scatter(parts[1], VegLib.bark_mat("tree%d" % kind), xf, [], 30.0, 130.0, true, parts[4])
		_scatter(parts[0], VegLib.leaf_mat("tree%d" % kind), xf, _tree_tints(xf), 30.0, 130.0, true, parts[3])
	# dead standing trees: bare grey branches against the sky
	var snags: Array = []
	for i in 40:
		var x := rng.randf_range(-90, 90)
		var z := rng.randf_range(-100, 20)
		var p := Vector2(x, z)
		if _trail_d(x, z) < 2.5 or _stream_d(x, z) < 2.5 or _clearing_k(x, z) > 0.1 or not _grid_free(grid, p, 4.0) or not _free_spot(p, 1.5):
			continue
		_grid_add(grid, p)
		snags.append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.85, 1.15), 0.15, false))
		if play.grow(3.0).has_point(p):
			MeshLib.static_cyl(self, 0.45, 4.0, Vector3(x, ground_y(x, z) + 2.0, z))
			if in_play(x, z):
				solid_circle(p, 0.48)
		if snags.size() >= 10:
			break
	_scatter(VegLib.snag()[0], VegLib.bark_mat("snag"), snags, [], 30.0, 130.0, true, VegLib.snag()[1])
	_trail_marks()

## Hiking trail marks painted on the beeches along the trails: a yellow bar on white.
func _trail_marks() -> void:
	var white := MeshLib.std(Color(0.86, 0.86, 0.82), 0.75)
	var yellow := MeshLib.std(Color(0.95, 0.75, 0.08), 0.7)
	var used := {}
	for tr in TRAILS:
		var pts: Array = tr
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var n := int(a.distance_to(b) / 10.0) + 1
			for k in n:
				var q := a.lerp(b, (k + 0.5) / n)
				var best := -1
				var best_d := 4.5
				for j in _big_trees.size():
					var d := (_big_trees[j][0] as Vector2).distance_to(q)
					if d < best_d and not used.has(j):
						best_d = d
						best = j
				if best < 0:
					continue
				used[best] = true
				var c: Vector2 = _big_trees[best][0]
				var r: float = _big_trees[best][1]
				var to := (q - c).normalized()
				var root := Node3D.new()
				root.position = Vector3(c.x + to.x * r, ground_y(c.x, c.y) + 1.75, c.y + to.y * r)
				root.rotation.y = atan2(to.x, to.y)
				add_child(root)
				root.add_child(MeshLib.box(Vector3(0.11, 0.16, 0.012), white, Vector3(0, 0, 0.004)))
				root.add_child(MeshLib.box(Vector3(0.112, 0.055, 0.014), yellow, Vector3(0, 0, 0.006)))

func _plants() -> void:
	var bushes := {0: [], 1: [], 2: []}
	var ferns: Array = []
	var garlic: Array = []
	var nettles: Array = []
	var burdock: Array = []
	# bushes round the landing and along the road; elders by the ruin
	for i in 160:
		var x := rng.randf_range(-60, 60)
		var z := rng.randf_range(-40, 25)
		var ck := _clearing_k(x, z)
		var edge := (ck > 0.05 and ck < 0.6) or (z > 21.5 and z < 24.5)
		if not edge and rng.randf() < 0.85:
			continue
		if _trail_d(x, z) < 1.8 or _stream_d(x, z) < 2.0 or not _free_spot(Vector2(x, z), 1.5) or _pad_k(x, z) > 0.05:
			continue
		_block(Vector2(x, z), 1.1)
		bushes[rng.randi() % 3 if edge else 0].append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.8, 1.3), VegLib.BUSH_SINK))
		_habitat.append([Vector2(x, z), 2.0, 1.0])
	for k in 7:
		var a := TAU * k / 7.0 + rng.randf_range(-0.3, 0.3)
		var w := _ruin_world(Vector2(cos(a) * (RUIN_HALF.x + 2.0), sin(a) * (RUIN_HALF.y + 2.0)))
		if _trail_d(w.x, w.y) < 1.6:
			continue
		bushes[1].append(_xf(w.x, w.y, rng.randf() * TAU, rng.randf_range(1.0, 1.4), VegLib.BUSH_SINK))
		_block(w, 1.2)
	# wild garlic carpets the damp hollows, ferns the drier slopes
	for i in 11000:
		var x := rng.randf_range(inner.position.x + 2, inner.end.x - 2)
		var z := rng.randf_range(inner.position.y + 2, 24.0)
		var n := _noise.get_noise_2d(x * 1.7 + 50.0, z * 1.7)
		var wet := smoothstep(6.0, 2.0, _stream_d(x, z))
		var g := n + wet * 0.35
		if g < 0.1 and n > -0.14:
			continue
		if _trail_d(x, z) < 1.0 or _stream_d(x, z) < 1.25 or _clearing_k(x, z) > 0.6 or _ruin_k(x, z) > 0.6:
			continue
		if not _free_spot(Vector2(x, z), 0.3):
			continue
		if g >= 0.1:
			garlic.append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.8, 1.35)))
			if rng.randf() < 0.12 and in_play(x, z):
				_habitat.append([Vector2(x, z), 0.9, 1.0])
		elif rng.randf() < 0.55:
			ferns.append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.8, 1.45)))
	# hazel and elder in the understorey
	for i in 70:
		var x := rng.randf_range(-58, 58)
		var z := rng.randf_range(-42, 20)
		if _trail_d(x, z) < 2.0 or _stream_d(x, z) < 2.5 or _clearing_k(x, z) > 0.3 or not _free_spot(Vector2(x, z), 1.6):
			continue
		_block(Vector2(x, z), 1.1)
		bushes[0 if rng.randf() < 0.7 else 1].append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.9, 1.5), VegLib.BUSH_SINK))
		_habitat.append([Vector2(x, z), 2.0, 1.0])
	# nettles grow where people once lived, burdock where the trucks turn
	for i in 520:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.0, 1.0)
		var l := Vector2(cos(a), sin(a)) * Vector2(RUIN_HALF.x + 0.6 + d * 3.5, RUIN_HALF.y + 0.6 + d * 3.5)
		if rng.randf() < 0.3:
			l = Vector2(rng.randf_range(-RUIN_HALF.x + 0.5, RUIN_HALF.x - 0.5), rng.randf_range(-RUIN_HALF.y + 0.5, RUIN_HALF.y - 0.5))
			if (l - HATCH).length() < 1.1:
				continue
		var w := _ruin_world(l)
		if _trail_d(w.x, w.y) < 1.0:
			continue
		nettles.append(_xf(w.x, w.y, rng.randf() * TAU, rng.randf_range(0.6, 1.2)))
	for i in 120:
		var x := rng.randf_range(-12, 22)
		var z := rng.randf_range(10, 24)
		var ck := _clearing_k(x, z)
		if ck < 0.05 or ck > 0.7 or not _free_spot(Vector2(x, z), 0.6) or _pad_k(x, z) > 0.05 or _trail_d(x, z) < 1.2:
			continue
		_block(Vector2(x, z), 0.4)
		burdock.append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.8, 1.3)))
		_habitat.append([Vector2(x, z), 1.0, 1.4])
	for kind in bushes:
		var parts := VegLib.bush(kind)
		_scatter(parts[0], VegLib.leaf_mat("bush%d" % kind), bushes[kind], _tree_tints(bushes[kind]), 20.0, 90.0, true, parts[2], 28.0)
		_scatter(parts[1], VegLib.bark_mat("bush%d" % kind), bushes[kind], [], 20.0, 60.0, false, parts[3], 28.0)
	_scatter(VegLib.fern(), VegLib.veined_mat("fern"), ferns, [], 16.0, 48.0, false, VegLib.fern(true), 15.0)
	_scatter(VegLib.wild_garlic(), _leaf_mat(0.03), garlic, [], 16.0, 40.0, false)
	_scatter(VegLib.nettle(), VegLib.veined_mat("nettle"), nettles, [], 16.0, 48.0, false, VegLib.nettle(true), 14.0)
	_scatter(VegLib.burdock(), VegLib.veined_mat("burdock"), burdock, [], 16.0, 55.0, true, VegLib.burdock(true), 14.0)
