class_name WorldSwamp
extends World
## Nádas-láp: a reed marsh below the road. The pickers park at the same kind of pull-off as at the
## field; below it the ground goes soft, then wet: sedge tussocks, open pools green with duckweed,
## reed beds taller than a person, pollarded willows and dead trunks standing in the water, and the
## long bend of an old river arm. A plank boardwalk on posts runs out across the wet to a bird hide
## on stilts. Water snails live right at the pool edges; the frogs are loud and mist lies low.

const WATER_Y := 0.0
const DECK_Y := 0.42           # boardwalk deck above the water
const WALK_W := 0.55           # boardwalk half width
const WALK := [Vector2(0.9, 19.7), Vector2(-0.7, 13.6), Vector2(-4.0, 7.4), Vector2(-4.6, 0.4),
	Vector2(-9.0, -6.6), Vector2(-10.6, -13.0), Vector2(-15.2, -18.2)]
const HIDE_HALF := Vector2(1.4, 1.1)
const BEND_C := Vector2(-6.0, -4.0)   # the old river arm curves round this point
const BEND_R := 19.0

var _seg_s := PackedFloat32Array()    # boardwalk: distance along it at each corner
var _deck := PackedFloat32Array()     # deck height every 0.5 m along it
var _hide_c := Vector2.ZERO
var _hide_yaw := 0.0

func _layout() -> void:
	lineup_pos = [Vector3(3.3, 0, 16.6), Vector3(4.5, 0, 16.0), Vector3(5.75, 0, 16.3), Vector3(6.9, 0, 16.9)]
	cam_views = {"team": [Vector3(3.2, 1.2, 21.1), Vector3(3.95, 0.85, 16.2)]}
	rare = [[Snail.Species.POND, 0.006], [Snail.Species.RAMSHORN, 0.004], [Snail.Species.ALBINO, 0.0015]]
	water_y = WATER_Y
	snail_k = 1.05
	light_k = 0.9
	fog_k = 1.7
	amb = {"rain": 1.0, "frogs": 1.6, "crickets": 0.35}
	# the boardwalk, and the hide at its end with its door on the walk
	_seg_s.resize(WALK.size())
	_seg_s[0] = 0.0
	for i in range(1, WALK.size()):
		_seg_s[i] = _seg_s[i - 1] + (WALK[i] as Vector2).distance_to(WALK[i - 1])
	var last: Vector2 = WALK[WALK.size() - 1]
	var d: Vector2 = (last - (WALK[WALK.size() - 2] as Vector2)).normalized()
	_hide_c = last + d * (HIDE_HALF.y + 0.02)
	_hide_yaw = atan2(-d.x, -d.y)
	_build_deck()
	# deep mud: where the wet margin is trodden by deer and boars
	mud_spots = []
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for attempt in 400:
		var p := Vector2(r.randf_range(-40, 40), r.randf_range(-28, 12))
		var e := _height(p.x, p.y) - WATER_Y
		if e < 0.02 or e > 0.14 or _walk_q(p.x, p.y).x < 3.0:
			continue
		var crowded := false
		for m in mud_spots:
			if (m[0] as Vector2).distance_to(p) < 12.0:
				crowded = true
		if crowded:
			continue
		mud_spots.append([p, Vector2(r.randf_range(2.0, 3.4), r.randf_range(1.2, 2.0)), r.randf() * PI])
		if mud_spots.size() >= 7:
			break

func _environment() -> void:
	super()
	# mist lies on the water
	env.fog_height = WATER_Y + 0.8
	env.fog_height_density = 0.22

# --- shape of the marsh --------------------------------------------------------------------------

## How wet a spot is (0 dry .. 1 open water).
func _wet(x: float, z: float) -> float:
	var n := _noise.get_noise_2d(x * 1.6 + 30.0, z * 1.6)
	var n2 := _noise2.get_noise_2d(x * 0.5, z * 0.5)
	var w := 0.5 + 0.55 * n + 0.22 * n2
	# the old river arm: a long curved pool
	var bend := absf(Vector2(x - BEND_C.x, (z - BEND_C.y) * 0.75).length() - BEND_R)
	w += 0.45 * smoothstep(4.5, 1.0, bend) * smoothstep(10.0, -4.0, x - BEND_C.x)
	# dry ground by the road, and towards the edges of the detailed ground
	w -= smoothstep(10.0, 17.0, z) * 1.2
	var ed := minf(minf(x - INNER.position.x, INNER.end.x - x), minf(z - INNER.position.y, INNER.end.y - z))
	w = lerpf(0.3, w, smoothstep(0.0, 9.0, ed))
	return w

func _height(x: float, z: float) -> float:
	var w := _wet(x, z)
	var deep := smoothstep(0.42, 0.9, w)
	var h := WATER_Y + 0.28 - 0.78 * deep
	# hummocks on the drier ground
	h += 0.1 * _noise2.get_noise_2d(x * 2.2, z * 2.2) * (1.0 - smoothstep(0.5, 0.8, w))
	var out := maxf(maxf(absf(x) - 55.0, -z - 45.0), 0.0)
	h += pow(out / 40.0, 1.6) * 6.0 * (0.6 + 0.4 * _noise.get_noise_2d(x * 0.4, z * 0.4))
	var pad_k := _pad_k(x, z)
	h -= 0.4 * exp(-pow((z - DITCH_Z) / 1.15, 2.0)) * (1.0 - pad_k)
	var road_k := smoothstep(25.8, 27.0, z) * (1.0 - smoothstep(33.2, 34.6, z))
	var road_h := 0.18 - 0.03 * pow((z - ROAD_Z) / 3.0, 2.0)
	if z > 45.0:
		h += (z - 45.0) * 0.015 * (1.0 + _noise.get_noise_2d(x * 0.2, z * 0.2))
	h = lerpf(h, road_h, road_k)
	h = lerpf(h, 0.3, pad_k * (1.0 - road_k))
	return h

func _mix(x: float, z: float) -> Array:
	var n := _noise2.get_noise_2d(x * 2.3, z * 2.3)
	var e := _height(x, z) - WATER_Y
	var mud := 0.15 + smoothstep(0.35, 0.7, n) * 0.3
	var grass := 1.0
	var leaves := 0.08
	var road := 0.0
	var puddle := 0.0
	# the wet margin: black mud between the sedges, water standing in every hollow
	var wet := smoothstep(0.16, 0.0, e)
	mud += wet * 1.1
	grass *= 1.0 - 0.55 * wet
	puddle = maxf(puddle, wet * smoothstep(-0.1, 0.4, _noise.get_noise_2d(x * 2.8, z * 2.8)) * 0.7)
	if e < 0.0:
		puddle = 1.0
		grass = 0.0
	var q := _walk_q(x, z)
	if q.x < WALK_W + 0.6:
		var k := smoothstep(WALK_W + 0.6, WALK_W - 0.1, q.x)
		mud += k * 0.5
		grass *= 1.0 - 0.6 * k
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
	var rk := smoothstep(26.2, 27.0, z) * (1.0 - smoothstep(33.4, 34.2, z))
	road = maxf(road, rk)
	if rk > 0.0:
		grass *= 1.0 - rk
		mud *= 1.0 - rk
		leaves *= 1.0 - rk
	return [maxf(mud, 0.0), maxf(grass, 0.0), maxf(leaves, 0.0), road, puddle]

## Long sedge grass along the wet margin and by the ditch.
func _tall_grass(x: float, z: float) -> float:
	var e := _height(x, z) - WATER_Y
	return clampf(smoothstep(0.22, 0.04, e) + exp(-pow((z - DITCH_Z) / 1.6, 2.0)) * (1.0 - _pad_k(x, z)), 0.0, 1.0)

func _flowers_ok(_x: float, z: float) -> bool:
	return z > 14.0 and z < DITCH_Z - 2.0

func _carpet_k(x: float, z: float) -> float:
	if _walk_q(x, z).x < WALK_W + 0.3 or _in_hide(x, z, 0.3):
		return 0.0
	return 1.0 - _pad_k(x, z)

## Snails keep out of the water (the water snails sit right at its edge).
func snail_ok(x: float, z: float) -> bool:
	return super(x, z) and water_depth(x, z) < 0.045

func water_snail_spot(r: RandomNumberGenerator) -> Vector3:
	for attempt in 300:
		var x := r.randf_range(play.position.x + 2, play.end.x - 2)
		var z := r.randf_range(play.position.y + 2, minf(play.end.y - 2, 12.0))
		var d := water_depth(x, z)
		if d < 0.004 or d > 0.04 or not snail_ok(x, z):
			continue
		return Vector3(x, ground_y(x, z), z)
	return snail_spot(r)

# --- the boardwalk ---------------------------------------------------------------------------------

## Distance from the boardwalk's middle line and how far along it that is.
func _walk_q(x: float, z: float) -> Vector2:
	var p := Vector2(x, z)
	var best := Vector2(1e9, 0.0)
	for i in WALK.size() - 1:
		var a: Vector2 = WALK[i]
		var b: Vector2 = WALK[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best.x:
			best = Vector2(d, _seg_s[i] + t * ab.length())
	return best

## The point on the walk at distance s along it, and which way the walk runs there.
func _walk_at(s: float) -> Array:
	for i in WALK.size() - 1:
		if s <= _seg_s[i + 1] or i == WALK.size() - 2:
			var a: Vector2 = WALK[i]
			var b: Vector2 = WALK[i + 1]
			var t := clampf((s - _seg_s[i]) / (_seg_s[i + 1] - _seg_s[i]), 0.0, 1.0)
			return [a.lerp(b, t), (b - a).normalized()]
	return [WALK[0], Vector2(0, -1)]

## The deck stays level over the water and rises over any hummock under it; it starts on the dry
## ground by the pull-off with a short ramp.
func _build_deck() -> void:
	var length := _seg_s[_seg_s.size() - 1]
	var n := int(ceil(length / 0.5)) + 1
	var need := PackedFloat32Array()
	need.resize(n)
	for i in n:
		var w: Array = _walk_at(minf(i * 0.5, length))
		var c: Vector2 = w[0]
		var side := Vector2(-(w[1] as Vector2).y, (w[1] as Vector2).x)
		var g := maxf(_height(c.x, c.y), maxf(_height(c.x + side.x * WALK_W, c.y + side.y * WALK_W), _height(c.x - side.x * WALK_W, c.y - side.y * WALK_W)))
		need[i] = maxf(DECK_Y, g + 0.1)
	_deck = need.duplicate()
	for pass_i in 6:
		var nxt := _deck.duplicate()
		for i in range(1, n - 1):
			nxt[i] = maxf(need[i], (_deck[i - 1] + _deck[i] + _deck[i + 1]) / 3.0)
		_deck = nxt
	# the first few metres ramp up from the ground
	var g0 := _height((WALK[0] as Vector2).x, (WALK[0] as Vector2).y) + 0.06
	for i in n:
		var s := i * 0.5
		if s < 3.0:
			_deck[i] = lerpf(g0, _deck[i], smoothstep(0.0, 3.0, s))

func _deck_y(s: float) -> float:
	var f := clampf(s / 0.5, 0.0, float(_deck.size() - 1))
	var i := mini(int(f), _deck.size() - 2)
	return lerpf(_deck[i], _deck[i + 1], f - i)

func _hide_local(x: float, z: float) -> Vector2:
	var dx := x - _hide_c.x
	var dz := z - _hide_c.y
	return Vector2(dx * cos(_hide_yaw) - dz * sin(_hide_yaw), dx * sin(_hide_yaw) + dz * cos(_hide_yaw))

func _in_hide(x: float, z: float, grow := 0.0) -> bool:
	var l := _hide_local(x, z)
	return absf(l.x) < HIDE_HALF.x + grow and absf(l.y) < HIDE_HALF.y + grow

## On the boardwalk and in the hide feet stand on the planks.
func floor_y(x: float, z: float) -> float:
	var g := ground_y(x, z)
	if _in_hide(x, z):
		return maxf(g, DECK_Y)
	var q := _walk_q(x, z)
	if q.x < WALK_W:
		return maxf(g, _deck_y(q.y))
	return g

# --- props -----------------------------------------------------------------------------------

func _props() -> void:
	_block(Vector2(van_pos.x, van_pos.z), 4.5)
	_block(Vector2(car_pos.x, car_pos.z), 3.2)
	_block(Vector2(scale_pos.x, scale_pos.z), 2.0)
	_block(Vector2(spawn.x, spawn.z), 1.5)
	_block(Vector2(4.8, 16.5), 3.2)          # where the team lines up
	_block(_hide_c, 2.2)
	_water()
	_boardwalk()
	_hide()
	_sign()
	_boat()
	_reed_stacks()
	_heron()
	_fence_posts()
	# snails come up round the posts of the boardwalk
	var s := 4.0
	while s < _seg_s[_seg_s.size() - 1]:
		var w: Array = _walk_at(s)
		_habitat.append([w[0], 1.4, 0.9])
		s += 4.0

## One sheet of water over everything below the water line; the shores are where the ground
## comes up through it.
func _water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell := 4.0
	var z := inner.position.y
	while z < inner.end.y:
		var x := inner.position.x
		while x < inner.end.x:
			var low := 1e9
			for c in [Vector2(0, 0), Vector2(cell, 0), Vector2(0, cell), Vector2(cell, cell), Vector2(cell * 0.5, cell * 0.5),
					Vector2(cell * 0.5, 0), Vector2(0, cell * 0.5), Vector2(cell, cell * 0.5), Vector2(cell * 0.5, cell)]:
				low = minf(low, ground_y(x + c.x, z + c.y))
			if low < WATER_Y + 0.04:
				var q := [Vector3(x, WATER_Y, z), Vector3(x + cell, WATER_Y, z), Vector3(x + cell, WATER_Y, z + cell), Vector3(x, WATER_Y, z + cell)]
				for i in [0, 1, 2, 0, 2, 3]:
					st.set_normal(Vector3.UP)
					st.set_uv(Vector2((q[i] as Vector3).x, (q[i] as Vector3).z))
					st.add_vertex(q[i])
			x += cell
		z += cell
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/water.gdshader")
	wm.set_shader_parameter("flow", 0.0)
	wm.set_shader_parameter("murk", Vector3(0.022, 0.03, 0.018))
	wm.set_shader_parameter("duck", 1.0)
	water_mats.append(wm)
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), wm, Vector3.ZERO, Vector3.ZERO, false))

## Adds a box (centre and axes in xf) to a merged mesh.
static func _box_into(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	for axis in 3:
		for sgn in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sgn
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = 1.0
			var c := n * h[axis]
			var hu := u * h[(axis + 1) % 3]
			var hv := v * h[(axis + 2) % 3]
			var q := [c - hu - hv, c + hu - hv, c + hu + hv, c - hu + hv]
			var wn := (xf.basis * n).normalized()
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_normal(wn)
				st.set_color(col)
				st.add_vertex(xf * (q[i] as Vector3))

func _boardwalk() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var length := _seg_s[_seg_s.size() - 1]
	# planks across, with a gap between each
	var s := 0.12
	while s < length - 0.05:
		var w: Array = _walk_at(s)
		var c: Vector2 = w[0]
		var dir := Vector3((w[1] as Vector2).x, 0, (w[1] as Vector2).y)
		var side := Vector3.UP.cross(dir)
		var y := _deck_y(s) - 0.02
		var slope := (_deck_y(s + 0.1) - _deck_y(s - 0.1)) / 0.2
		var b := Basis(side, Vector3.UP, dir) * Basis(Vector3(1, 0, 0), -atan(slope))
		b = b * Basis(Vector3(0, 0, 1), r.randf_range(-0.015, 0.015))
		var col := Color(0.4, 0.35, 0.28).lerp(Color(0.5, 0.44, 0.35), r.randf()).darkened(r.randf_range(0.0, 0.15))
		_box_into(st, Transform3D(b, Vector3(c.x, y, c.y)), Vector3(WALK_W * 2.0 + r.randf_range(-0.04, 0.03), 0.04, 0.19), col)
		s += 0.215
	# under the planks: stringers in short lengths that follow the deck, posts down into the mud,
	# and a low kerb along both edges
	s = 0.0
	var post_acc := 0.0
	while s < length - 0.1:
		var step := minf(1.0, length - s)
		var w2: Array = _walk_at(s + step * 0.5)
		var c2: Vector2 = w2[0]
		var dir2 := Vector3((w2[1] as Vector2).x, 0, (w2[1] as Vector2).y)
		var side2 := Vector3.UP.cross(dir2)
		var ym := _deck_y(s + step * 0.5)
		var slope2 := (_deck_y(s + step) - _deck_y(s)) / step
		var b2 := Basis(side2, Vector3.UP, dir2) * Basis(Vector3(1, 0, 0), -atan(slope2))
		for sx in [-1.0, 1.0]:
			var o: Vector3 = Vector3(c2.x, 0, c2.y) + side2 * sx * (WALK_W - 0.12)
			_box_into(st, Transform3D(b2, o + Vector3(0, ym - 0.09, 0)), Vector3(0.08, 0.1, step + 0.02), Color(0.3, 0.26, 0.2))
			var ok: Vector3 = Vector3(c2.x, 0, c2.y) + side2 * sx * (WALK_W - 0.03)
			_box_into(st, Transform3D(b2, ok + Vector3(0, ym + 0.025, 0)), Vector3(0.06, 0.05, step + 0.02), Color(0.34, 0.29, 0.22))
		post_acc += step
		if post_acc >= 1.8:
			post_acc = 0.0
			for sx in [-1.0, 1.0]:
				var pp: Vector3 = Vector3(c2.x, 0, c2.y) + side2 * sx * (WALK_W - 0.06)
				var gy := ground_y(pp.x, pp.z) - 0.3
				var top := ym - 0.1
				_box_into(st, Transform3D(Basis(Vector3.UP, atan2(dir2.x, dir2.z)), Vector3(pp.x, (gy + top) * 0.5, pp.z)), Vector3(0.1, top - gy, 0.1), Color(0.27, 0.23, 0.18))
		s += step
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), MeshLib.vc(0.88)))

## A bird hide on stilts at the end of the walk: dark boards, a long slot facing the water, a bench,
## a chart of the marsh birds and a logbook for what was seen.
func _hide() -> void:
	var root := Node3D.new()
	root.position = Vector3(_hide_c.x, DECK_Y, _hide_c.y)
	root.rotation.y = _hide_yaw
	add_child(root)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := HIDE_HALF.x
	var hz := HIDE_HALF.y
	var board := Color(0.3, 0.25, 0.2)
	var dark := Color(0.2, 0.17, 0.14)
	var I := Basis()
	# floor and stilts
	_box_into(st, Transform3D(I, Vector3(0, -0.03, 0)), Vector3(hx * 2.0, 0.06, hz * 2.0), Color(0.38, 0.33, 0.26))
	for px in [-hx + 0.08, 0.0, hx - 0.08]:
		for pz in [-hz + 0.08, hz - 0.08]:
			var wp := root.position + Basis(Vector3.UP, _hide_yaw) * Vector3(px, 0, pz)
			var gy := ground_y(wp.x, wp.z) - 0.3 - DECK_Y
			_box_into(st, Transform3D(I, Vector3(px, gy * 0.5 - 0.03, pz)), Vector3(0.12, -gy, 0.12), dark)
	var wall_h := 2.05
	# the back wall, towards the water, with the viewing slot from 0.95 to 1.25
	_box_into(st, Transform3D(I, Vector3(0, 0.475, -hz + 0.04)), Vector3(hx * 2.0, 0.95, 0.08), board)
	_box_into(st, Transform3D(I, Vector3(0, 1.25 + (wall_h + 0.25 - 1.25) * 0.5, -hz + 0.04)), Vector3(hx * 2.0, wall_h + 0.25 - 1.25, 0.08), board)
	for sx in [-1.0, 1.0]:
		_box_into(st, Transform3D(I, Vector3(sx * (hx - 0.06), 1.1, -hz + 0.04)), Vector3(0.12, 0.3, 0.08), board)
		# side walls, up to the sloping roof
		_box_into(st, Transform3D(I, Vector3(sx * (hx - 0.04), (wall_h + 0.12) * 0.5, 0)), Vector3(0.08, wall_h + 0.12, hz * 2.0), board)
	# the front wall with its doorway onto the walk
	var door := 0.42
	for sx in [-1.0, 1.0]:
		var w := hx - door
		_box_into(st, Transform3D(I, Vector3(sx * (door + w * 0.5), wall_h * 0.5, hz - 0.04)), Vector3(w, wall_h, 0.08), board)
	_box_into(st, Transform3D(I, Vector3(0, wall_h - 0.12, hz - 0.04)), Vector3(door * 2.0, 0.24, 0.08), board)
	# a pent roof, higher over the slot
	_box_into(st, Transform3D(Basis(Vector3(1, 0, 0), -0.13), Vector3(0, wall_h + 0.2, 0)), Vector3(hx * 2.0 + 0.3, 0.06, hz * 2.0 + 0.45), Color(0.18, 0.18, 0.17))
	# vertical battens so it reads as boards
	for i in 15:
		var x := -hx + 0.1 + i * (hx * 2.0 - 0.2) / 14.0
		_box_into(st, Transform3D(I, Vector3(x, 0.475, -hz - 0.005)), Vector3(0.025, 0.95, 0.02), dark)
		if absf(x) > door + 0.05:
			_box_into(st, Transform3D(I, Vector3(x, wall_h * 0.5, hz + 0.005)), Vector3(0.025, wall_h, 0.02), dark)
	# inside: a shelf under the slot, a bench
	_box_into(st, Transform3D(I, Vector3(0, 0.93, -hz + 0.2)), Vector3(hx * 2.0 - 0.2, 0.04, 0.26), Color(0.42, 0.36, 0.28))
	_box_into(st, Transform3D(I, Vector3(0, 0.45, -hz + 0.55)), Vector3(hx * 2.0 - 0.4, 0.05, 0.32), Color(0.42, 0.36, 0.28))
	for sx in [-1.0, 1.0]:
		_box_into(st, Transform3D(I, Vector3(sx * (hx - 0.4), 0.22, -hz + 0.55)), Vector3(0.05, 0.44, 0.28), dark)
	root.add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), MeshLib.vc(0.9)))
	# the bird chart and the logbook
	root.add_child(MeshLib.box(Vector3(0.62, 0.44, 0.01), MeshLib.std(Color(0.86, 0.84, 0.74), 0.8), Vector3(-hx + 0.09, 1.5, 0.15), Vector3(0, PI / 2, 0)))
	var l := Label3D.new()
	l.text = "A NÁDAS MADARAI\n\nszürke gém · nádirigó\nbarna rétihéja · bölömbika\ntőkés réce · nádi sármány"
	l.font = load("res://assets/fonts/Nunito.ttf")
	l.font_size = 26
	l.pixel_size = 0.0016
	l.modulate = Color(0.16, 0.2, 0.14)
	l.outline_size = 0
	l.position = Vector3(-hx + 0.1, 1.5, 0.15)
	l.rotation.y = PI / 2
	root.add_child(l)
	root.add_child(MeshLib.box(Vector3(0.2, 0.025, 0.27), MeshLib.std(Color(0.22, 0.34, 0.2), 0.7), Vector3(0.5, 0.965, -hz + 0.22), Vector3(0, 0.2, 0)))
	root.add_child(MeshLib.box(Vector3(0.19, 0.004, 0.25), MeshLib.std(Color(0.93, 0.92, 0.86), 0.8), Vector3(0.5, 0.98, -hz + 0.22), Vector3(0, 0.2, 0)))
	# walls stop the pickers; the doorway lets them in
	var yb := Basis(Vector3.UP, _hide_yaw)
	var base := root.position
	for wall in [[Vector3(0, 1.1, -hz + 0.04), Vector3(hx * 2.0, 2.2, 0.12)],
			[Vector3(-(hx - 0.04), 1.1, 0), Vector3(0.12, 2.2, hz * 2.0)], [Vector3(hx - 0.04, 1.1, 0), Vector3(0.12, 2.2, hz * 2.0)],
			[Vector3(-(door + (hx - door) * 0.5), 1.1, hz - 0.04), Vector3(hx - door, 2.2, 0.12)],
			[Vector3(door + (hx - door) * 0.5, 1.1, hz - 0.04), Vector3(hx - door, 2.2, 0.12)]]:
		var wc: Vector3 = base + yb * (wall[0] as Vector3)
		MeshLib.static_box(self, wall[1], wc, _hide_yaw)
		solid_box(Vector2(wc.x, wc.z), Vector2((wall[1] as Vector3).x, (wall[1] as Vector3).z) * 0.5, _hide_yaw)

func _sign() -> void:
	# beside the start of the boardwalk, not in front of the players' noses when the night begins
	var p := Vector2(6.4, 19.2)
	var yaw := 2.1
	var root := Node3D.new()
	_on_ground(root, p.x, p.y, yaw)
	var wood := _wood_mat(Color(0.36, 0.27, 0.19))
	root.add_child(MeshLib.box(Vector3(0.12, 1.9, 0.12), wood, Vector3(-0.75, 0.95, 0)))
	root.add_child(MeshLib.box(Vector3(0.12, 1.9, 0.12), wood, Vector3(0.75, 0.95, 0)))
	root.add_child(MeshLib.box(Vector3(1.9, 0.75, 0.06), _wood_mat(Color(0.46, 0.34, 0.22)), Vector3(0, 1.45, 0)))
	root.add_child(MeshLib.box(Vector3(2.1, 0.06, 0.3), wood, Vector3(0, 1.88, 0)))
	var l := Label3D.new()
	l.text = "NÁDAS-LÁP\nláp tanösvény · madárles"
	l.font = load("res://assets/fonts/Nunito.ttf")
	l.font_size = 64
	l.pixel_size = 0.0031
	l.modulate = Color(0.93, 0.86, 0.66)
	l.outline_size = 0
	l.position = Vector3(0, 1.45, -0.035)
	l.rotation.y = PI
	l.double_sided = false
	root.add_child(l)
	MeshLib.static_box(self, Vector3(1.9, 1.9, 0.2), Vector3(p.x, ground_y(p.x, p.y) + 0.95, p.y), yaw)
	_block(p, 1.2)

## Finds a spot near p whose ground lies between lo and hi above the water.
func _find_level(p: Vector2, radius: float, lo: float, hi: float, r: RandomNumberGenerator) -> Vector2:
	for attempt in 200:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * radius
		var c := p + Vector2(cos(a), sin(a)) * d
		var e := ground_y(c.x, c.y) - WATER_Y
		if e > lo and e < hi and _walk_q(c.x, c.y).x > 2.5 and _free_spot(c, 1.5):
			return c
	return Vector2.INF

## An old flat-bottomed boat, half full of rainwater, pulled up at a pool edge and forgotten.
func _boat() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 31
	var p := _find_level(Vector2(-8.0, 3.0), 9.0, -0.12, 0.02, r)
	if p == Vector2.INF:
		return
	var yaw := r.randf() * TAU
	var root := Node3D.new()
	root.position = Vector3(p.x, ground_y(p.x, p.y) + 0.05, p.y)
	root.rotation = Vector3(0.06, yaw, -0.1)
	add_child(root)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := Color(0.25, 0.36, 0.3)
	var wood := Color(0.36, 0.3, 0.23)
	_box_into(st, Transform3D(Basis(), Vector3(0, 0.02, 0)), Vector3(0.95, 0.04, 3.2), wood)
	for sx in [-1.0, 1.0]:
		_box_into(st, Transform3D(Basis(Vector3(0, 0, 1), sx * 0.32), Vector3(sx * 0.55, 0.2, 0)), Vector3(0.035, 0.42, 3.2), paint)
		_box_into(st, Transform3D(Basis(), Vector3(sx * 0.64, 0.41, 0)), Vector3(0.07, 0.04, 3.2), paint.lightened(0.2))
	_box_into(st, Transform3D(Basis(), Vector3(0, 0.22, 1.6)), Vector3(1.25, 0.42, 0.04), paint)
	_box_into(st, Transform3D(Basis(Vector3(1, 0, 0), 0.5), Vector3(0, 0.25, -1.7)), Vector3(1.2, 0.45, 0.04), paint)
	_box_into(st, Transform3D(Basis(), Vector3(0, 0.3, 0.2)), Vector3(1.1, 0.04, 0.26), wood)
	root.add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), MeshLib.vc(0.85)))
	root.add_child(MeshLib.box(Vector3(0.9, 0.01, 2.9), MeshLib.std(Color(0.04, 0.05, 0.04), 0.05, 0.3), Vector3(0, 0.1, 0)))
	MeshLib.static_box(self, Vector3(1.3, 0.8, 3.3), root.position + Vector3(0, 0.3, 0), yaw)
	solid_box(p, Vector2(0.7, 1.7), yaw)
	_block(p, 2.0)
	_habitat.append([p, 2.0, 1.2])

## Bundles of cut reed stood up together to dry, as the reed cutters leave them.
func _reed_stacks() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 41
	var straw := MeshLib.std(Color(0.66, 0.56, 0.38), 0.95)
	var tie := MeshLib.std(Color(0.3, 0.24, 0.16), 0.9)
	for p in [Vector2(13.5, 14.0), Vector2(17.2, 12.4), Vector2(-14.0, 13.6)]:
		if not _free_spot(p, 1.6):
			continue
		var root := Node3D.new()
		_on_ground(root, p.x, p.y, r.randf() * TAU)
		var n := 14
		for i in n:
			var a := TAU * i / n + r.randf_range(-0.1, 0.1)
			var bundle := Node3D.new()
			bundle.position = Vector3(cos(a) * 0.62, 0.0, sin(a) * 0.62)
			bundle.rotation = Vector3(0, -a + PI / 2, 0)
			bundle.rotate_object_local(Vector3(1, 0, 0), -(0.32 + r.randf_range(-0.04, 0.04)))
			var len := r.randf_range(1.9, 2.3)
			bundle.add_child(MeshLib.cyl(0.07, 0.11, len, straw, Vector3(0, len * 0.5, 0), Vector3.ZERO, 7))
			bundle.add_child(MeshLib.cyl(0.095, 0.095, 0.05, tie, Vector3(0, len * 0.4, 0), Vector3.ZERO, 7))
			root.add_child(bundle)
		MeshLib.static_cyl(self, 0.75, 2.0, Vector3(p.x, ground_y(p.x, p.y) + 1.0, p.y))
		solid_circle(p, 0.8)
		_block(p, 1.4)
		_habitat.append([p, 1.6, 1.3])

## A grey heron standing still in the old river arm, as they do for hours.
func _heron() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 52
	var p := _find_level(Vector2(-25.0, -5.0), 8.0, -0.3, -0.12, r)
	if p == Vector2.INF:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grey := Color(0.52, 0.55, 0.58)
	var pale := Color(0.82, 0.83, 0.84)
	var dark := Color(0.12, 0.13, 0.15)
	var legs := Color(0.45, 0.4, 0.3)
	var water := WATER_Y - ground_y(p.x, p.y)
	for sx in [-0.06, 0.06]:
		MeshLib.tube_into(st, [Vector3(sx, -water, 0), Vector3(sx, 0.35, 0.02), Vector3(sx * 0.6, 0.62, 0.03)], 0.012, 0.01, legs, 5, false, false)
	MeshLib.ellipsoid_into(st, Vector3(0, 0.82, 0.0), Vector3(0.14, 0.17, 0.3), grey, 12, Basis(Vector3(1, 0, 0), -0.55))
	MeshLib.ellipsoid_into(st, Vector3(0, 0.74, -0.28), Vector3(0.08, 0.05, 0.18), dark, 8, Basis(Vector3(1, 0, 0), -0.6))
	var neck := [Vector3(0, 0.92, 0.2), Vector3(0, 1.05, 0.25), Vector3(0, 1.13, 0.17), Vector3(0, 1.2, 0.22), Vector3(0, 1.27, 0.3)]
	MeshLib.tube_into(st, neck, 0.05, 0.035, pale, 8, false, false)
	MeshLib.ellipsoid_into(st, Vector3(0, 1.29, 0.32), Vector3(0.045, 0.045, 0.07), pale, 10)
	MeshLib.ellipsoid_into(st, Vector3(0, 1.32, 0.3), Vector3(0.03, 0.012, 0.06), dark, 8)
	MeshLib.tube_into(st, [Vector3(0, 1.29, 0.37), Vector3(0, 1.28, 0.5)], 0.013, 0.003, Color(0.85, 0.7, 0.25), 6, false, true)
	var bird := MeshLib.mi(MeshLib.agree_winding(st.commit()), MeshLib.vc(0.8))
	bird.position = Vector3(p.x, WATER_Y, p.y)
	bird.rotation.y = r.randf() * TAU
	add_child(bird)

## Old fence posts marching into the water where a meadow used to be grazed.
func _fence_posts() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 61
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector2(14.0, 6.0)
	var b := Vector2(26.0, -14.0)
	var n := 10
	for i in n:
		var c := a.lerp(b, float(i) / (n - 1)) + Vector2(r.randf_range(-0.2, 0.2), r.randf_range(-0.2, 0.2))
		var gy := ground_y(c.x, c.y)
		var h := r.randf_range(0.7, 1.15)
		var tilt := Basis(Vector3(1, 0, 0), r.randf_range(-0.12, 0.12)) * Basis(Vector3(0, 0, 1), r.randf_range(-0.12, 0.12))
		_box_into(st, Transform3D(tilt, Vector3(c.x, gy + h * 0.5 - 0.2, c.y)), Vector3(0.1, h + 0.4, 0.1), Color(0.33, 0.3, 0.26).darkened(r.randf() * 0.2))
		if in_play(c.x, c.y):
			MeshLib.static_cyl(self, 0.08, 2.0, Vector3(c.x, gy + 1.0, c.y))
			solid_circle(c, 0.1)
			_habitat.append([c, 0.8, 1.0])
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), MeshLib.vc(0.92)))

# --- trees and plants --------------------------------------------------------------------------------

func _trees() -> void:
	var variants := {0: [], 1: [], 3: [], 4: [], 5: []}
	var placed := {}
	# pollarded willows on the drier hummocks out in the marsh
	for i in 900:
		var x := rng.randf_range(-48, 48)
		var z := rng.randf_range(-34, 14)
		var p := Vector2(x, z)
		var e := _height(x, z) - WATER_Y
		if e < 0.12 or _walk_q(x, z).x < 3.0 or _in_hide(x, z, 2.0) or not _free_spot(p, 2.5):
			continue
		if not _grid_ok(placed, p, 7.0):
			continue
		_grid_put(placed, p)
		variants[5].append([x, z, rng.randf() * TAU, rng.randf_range(0.95, 1.35)])
		_block(p, 1.4)
		_habitat.append([p, 2.4, 1.0])
		if variants[5].size() >= 26:
			break
	# alder and oak woods round the marsh, beyond the play area
	for i in 5000:
		var x := rng.randf_range(-140, 140)
		var z := rng.randf_range(-170, 20)
		var p := Vector2(x, z)
		if play.grow(6.0).has_point(p) or (z > 14.0 and absf(x) < 70.0):
			continue
		var far := maxf(maxf(absf(x) - 50.0, -z - 40.0), 0.0)
		if not _grid_ok(placed, p, 4.2 + far * 0.04):
			continue
		_grid_put(placed, p)
		var roll := rng.randf()
		var kind := 1 if roll < 0.5 else (0 if roll < 0.75 else 3)
		variants[kind].append([x, z, rng.randf() * TAU, rng.randf_range(0.85, 1.3)])
	# poplars along the far side of the road, willows by the ditch
	var px := -125.0
	while px < 125.0:
		variants[4].append([px + rng.randf_range(-1, 1), 38.5 + rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(0.9, 1.15)])
		px += 8.5
	for w in [Vector2(-38, 21.2), Vector2(-24, 21.6), Vector2(24, 21.3), Vector2(37, 21.5)]:
		variants[5].append([w.x, w.y, rng.randf() * TAU, rng.randf_range(0.9, 1.2)])
		_block(w, 1.5)
		_habitat.append([w, 2.5, 1.0])
	for kind in variants:
		var parts := VegLib.tree(kind)
		var xf: Array = []
		for t in variants[kind]:
			xf.append(_xf(t[0], t[1], t[2], t[3], 0.15, false))
			if play.grow(3.0).has_point(Vector2(t[0], t[1])):
				var rr: float = parts[2] * t[3]
				MeshLib.static_cyl(self, rr, 4.0, Vector3(t[0], ground_y(t[0], t[1]) + 2.0, t[1]))
				if in_play(t[0], t[1]):
					solid_circle(Vector2(t[0], t[1]), rr * 1.05)
		var vis := 160.0 if kind == 4 else 130.0
		_scatter(parts[1], VegLib.bark_mat("tree%d" % kind), xf, [], 30.0, vis, true, parts[4])
		_scatter(parts[0], VegLib.leaf_mat("tree%d" % kind), xf, _tree_tints(xf), 30.0, vis, true, parts[3])
	# dead trunks standing in the water, drowned when the marsh rose
	var snags: Array = []
	for i in 600:
		var x := rng.randf_range(-50, 50)
		var z := rng.randf_range(-40, 10)
		var p := Vector2(x, z)
		if ground_y(x, z) > WATER_Y - 0.12 or _walk_q(x, z).x < 2.5 or _in_hide(x, z, 2.0) or not _free_spot(p, 3.0):
			continue
		_block(p, 1.5)
		snags.append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.55, 0.85), 0.3, false))
		if in_play(x, z):
			MeshLib.static_cyl(self, 0.28, 4.0, Vector3(x, ground_y(x, z) + 2.0, z))
			solid_circle(p, 0.3)
		if snags.size() >= 11:
			break
	_scatter(VegLib.snag()[0], VegLib.bark_mat("snag"), snags, [], 30.0, 130.0, true, VegLib.snag()[1])

func _grid_ok(grid: Dictionary, p: Vector2, spacing: float) -> bool:
	var c := Vector2i(int(floor(p.x / 8.0)), int(floor(p.y / 8.0)))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for q in grid.get(c + Vector2i(dx, dz), []):
				if (q as Vector2).distance_to(p) < spacing:
					return false
	return true

func _grid_put(grid: Dictionary, p: Vector2) -> void:
	var c := Vector2i(int(floor(p.x / 8.0)), int(floor(p.y / 8.0)))
	if not grid.has(c):
		grid[c] = []
	grid[c].append(p)

func _plants() -> void:
	var reeds := [[], []]
	var cattails: Array = []
	var tussocks: Array = []
	var lilies := [[], []]
	var bushes: Array = []
	var nettles: Array = []
	var area := inner.grow(-2.0)
	# reed beds on the wet margin and out into the shallows, in big patches
	var z := area.position.y
	while z < minf(area.end.y, 15.0):
		var x := area.position.x
		while x < area.end.x:
			var jx := x + rng.randf_range(-0.45, 0.45)
			var jz := z + rng.randf_range(-0.45, 0.45)
			var e := _height(jx, jz) - WATER_Y
			var patch := _noise2.get_noise_2d(jx * 0.55 + 5.0, jz * 0.55)
			if e < 0.06 and e > -0.3 and patch > -0.12 and rng.randf() < 0.85:
				if _walk_q(jx, jz).x > WALK_W + 0.25 and not _in_hide(jx, jz, 0.6) and _free_spot(Vector2(jx, jz), 0.3):
					var xf := _xf(jx, jz, rng.randf() * TAU, rng.randf_range(0.85, 1.15), 0.0, false)
					reeds[rng.randi() % 2].append(xf)
					if in_play(jx, jz) and e > -0.03 and rng.randf() < 0.15:
						_habitat.append([Vector2(jx, jz), 0.9, 0.9])
			x += 1.05
		z += 1.05
	# reedmace in the deeper shallows, sedge tussocks on the wet margin, lilies on the open pools
	for i in 16000:
		var x := rng.randf_range(area.position.x, area.end.x)
		var zz := rng.randf_range(area.position.y, 14.0)
		var p := Vector2(x, zz)
		var e := _height(x, zz) - WATER_Y
		var patch := _noise.get_noise_2d(x * 3.0 + 9.0, zz * 3.0)
		if _walk_q(x, zz).x < WALK_W + 0.3 or _in_hide(x, zz, 0.5):
			continue
		if e < -0.08 and e > -0.32 and patch > 0.15 and cattails.size() < 700:
			cattails.append(_xf(x, zz, rng.randf() * TAU, rng.randf_range(0.8, 1.15), 0.0, false))
		elif e > -0.02 and e < 0.12 and patch < -0.05 and tussocks.size() < 520 and _free_spot(p, 0.5):
			tussocks.append(_xf(x, zz, rng.randf() * TAU, rng.randf_range(0.8, 1.25), 0.04))
			_block(p, 0.35)
			if in_play(x, zz):
				_habitat.append([p, 0.9, 1.7])
				MeshLib.static_cyl(self, 0.22, 1.0, Vector3(x, ground_y(x, zz) + 0.4, zz))
		elif e < -0.25 and patch > 0.0 and lilies[0].size() + lilies[1].size() < 260:
			var lx := Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(x, WATER_Y, zz))
			lilies[1 if rng.randf() < 0.3 else 0].append(lx)
	# willow scrub on the dry hummocks, nettles by the pull-off
	for i in 700:
		var x := rng.randf_range(-50, 50)
		var zz := rng.randf_range(-36, 15)
		var p := Vector2(x, zz)
		var e := _height(x, zz) - WATER_Y
		if e < 0.14 or _walk_q(x, zz).x < 2.0 or not _free_spot(p, 1.8):
			continue
		_block(p, 1.1)
		bushes.append(_xf(x, zz, rng.randf() * TAU, rng.randf_range(0.8, 1.3), VegLib.BUSH_SINK))
		_habitat.append([p, 2.0, 1.0])
		if bushes.size() >= 45:
			break
	for c in 8:
		var cx := rng.randf_range(-40, 40)
		var cz := rng.randf_range(15.5, 20.5)
		if not _free_spot(Vector2(cx, cz), 1.5) or _pad_k(cx, cz) > 0.1 or _walk_q(cx, cz).x < 2.0:
			continue
		var r := rng.randf_range(1.0, 2.0)
		_block(Vector2(cx, cz), r * 0.6)
		_habitat.append([Vector2(cx, cz), r + 1.0, 1.6])
		for s in int(r * r * 9):
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * r
			nettles.append(_xf(cx + cos(a) * d, cz + sin(a) * d, rng.randf() * TAU, rng.randf_range(0.6, 1.2) * (1.0 - 0.3 * d / r)))
	var reed_m := _leaf_mat(0.07, Color(0.3, 0.27, 0.16))
	for v in 2:
		_scatter(VegLib.reed_clump(v), reed_m, reeds[v], [], 12.0, 70.0, false)
	_scatter(VegLib.cattail(), _leaf_mat(0.05, Color(0.2, 0.26, 0.12)), cattails, [], 12.0, 60.0, false)
	_scatter(VegLib.tussock(), _leaf_mat(0.02, Color(0.3, 0.27, 0.16)), tussocks, [], 12.0, 55.0, false)
	for v in 2:
		_scatter(VegLib.lily_pads(v == 1), _leaf_mat(0.0, Color(0.12, 0.2, 0.06)), lilies[v], [], 16.0, 50.0, false)
	var bk := VegLib.bush(0)
	_scatter(bk[0], VegLib.leaf_mat("bush0"), bushes, _tree_tints(bushes), 20.0, 90.0, true, bk[2], 28.0)
	_scatter(bk[1], VegLib.bark_mat("bush0"), bushes, [], 20.0, 60.0, false, bk[3], 28.0)
	_scatter(VegLib.nettle(), VegLib.veined_mat("nettle"), nettles, [], 16.0, 48.0, false, VegLib.nettle(true), 14.0)
