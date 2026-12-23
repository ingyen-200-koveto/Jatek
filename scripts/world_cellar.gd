class_name WorldCellar
extends World
## Titkos pince: what lies under the hatch in the forester's house. Worn steps come down into a
## vaulted landing where the buyer has set up his table and work light. From there a long wine
## gallery of old barrels runs south, with a root cellar off one side and a spring room off the
## other; at its far end a narrow, half-fallen tunnel leads on into a natural cave full of dripstone
## (assets/props/barlang.glb, made by tools/blender/barlang_shape.py). No rain and hardly any moon down
## here: only the headlamps, the buyer's lamp, two lanterns he hung up so nobody gets
## lost, and a little moonlight down the stairs. It is always damp, and the glass snails that live
## in cellars come out.

## Rooms: rectangle (x0, z0, x1, z1), wall height, vault rise, vault runs along x.
const ROOMS := [
	[Rect2(-3.2, 7.5, 6.4, 5.6), 1.85, 0.75, true],      # the landing at the foot of the steps
	[Rect2(-2.4, -14.0, 4.8, 21.6), 1.75, 1.05, false],  # the wine gallery
	[Rect2(-11.5, -1.6, 8.5, 6.8), 1.7, 0.85, true],     # root cellar, west
	[Rect2(3.0, -9.2, 7.6, 9.4), 1.7, 0.9, true],        # spring room, east
	[Rect2(-0.85, -25.8, 1.7, 12.0), 1.55, 0.3, false],  # the tunnel, on into the cave
]
const DOORS := [Rect2(-3.15, 1.0, 0.9, 1.6), Rect2(2.25, -6.1, 0.9, 1.6)]
const DOOR_TOP := 1.9
const STAIRS := Rect2(-0.95, 13.0, 1.9, 6.5)
const STEP_D := 0.3
const STEP_H := 0.19
const CAVE_C := Vector2(-1.0, -28.6)
const CAVE_R := Vector2(9.0, 6.0)
const POOL := Vector2(3.2, -30.2)
const POOL_Y := -0.3
const SPRING := Vector2(7.6, -4.6)
const LAST := Vector2(-6.1, -31.2)      # the far end of the cave, where the last of the torn pages is

## What stands in the cave and cannot be walked through (from barlang_shape.py): x, z, radius, height.
const STANDING := [
	[6.35, -31.55, 0.32, 4.0], [5.45, -32.35, 0.26, 1.3], [4.75, -32.75, 0.20, 0.8], [6.85, -30.75, 0.18, 0.7], [5.95, -32.75, 0.16, 0.6],
	[6.95, -29.75, 0.14, 0.3], [-4.30, -25.75, 0.28, 4.0], [-3.72, -25.10, 0.18, 0.6], [-5.05, -25.45, 0.21, 0.9], [-4.75, -26.45, 0.15, 0.4],
	[3.35, -25.85, 0.23, 1.1], [4.05, -26.35, 0.18, 0.6], [2.75, -25.30, 0.15, 0.4], [4.20, -25.45, 0.13, 0.3], [-8.35, -27.65, 0.24, 1.1],
	[-8.75, -28.55, 0.19, 0.7], [-7.95, -26.95, 0.16, 0.5], [-7.45, -32.05, 0.22, 1.0], [-6.95, -32.65, 0.18, 0.6], [-4.75, -32.70, 0.17, 0.5],
	[2.05, -31.55, 0.16, 0.6], [4.25, -29.05, 0.14, 0.5], [3.75, -31.75, 0.17, 0.7], [0.95, -33.15, 0.21, 0.8], [0.25, -33.55, 0.18, 0.5],
	[0.28, -34.61, 0.26, 0.4], [6.77, -26.75, 0.44, 0.6], [6.45, -27.78, 0.44, 0.6], [-9.31, -30.49, 0.32, 0.5], [-8.29, -30.04, 0.28, 0.4],
	[7.92, -28.65, 0.32, 0.5], [5.65, -31.28, 0.29, 0.4], [-3.55, -34.47, 0.24, 0.3], [-5.79, -32.75, 0.24, 0.3], [-2.21, -23.46, 0.19, 0.3],
	[2.51, -23.55, 0.25, 0.4], [-10.04, -29.13, 0.21, 0.3], [4.44, -24.42, 0.25, 0.4], [-5.92, -33.17, 0.18, 0.2],
]
const CHIMNEY := Vector3(-5.05, 4.95, -32.42)

var _brick: ShaderMaterial
var _rock: ShaderMaterial

func _layout() -> void:
	play = Rect2(-12.5, -35.5, 25.0, 55.5)
	inner = Rect2(-16.0, -40.0, 32.0, 64.0)
	spawn = Vector3(-0.4, 0.0, 12.2)
	cart_at = Vector3(-2.1, 0.0, 10.6)
	cart_yaw = 2.7
	van_pos = Vector3(2.4, 0.0, 9.4)
	scale_pos = Vector3(1.9, 0.0, 9.3)
	field_back = 11.8
	buyer_style = "cellar"
	hog_ok = false
	deer_ok = false
	outdoors = false
	damp_min = 0.65
	water_y = POOL_Y
	snail_k = 0.35
	light_k = 0.0
	fog_k = 1.0
	amb = {"rain": 0.06, "frogs": 0.0, "crickets": 0.0}
	rare = [[Snail.Species.GLASS, 0.02], [Snail.Species.ALBINO, 0.003]]
	lineup_pos = [Vector3(-2.2, 0, 9.4), Vector3(-1.2, 0, 8.9), Vector3(-0.1, 0, 9.1), Vector3(0.9, 0, 9.7)]
	cam_views = {"team": [Vector3(-0.6, 1.3, 12.4), Vector3(-0.8, 0.9, 9.0)]}
	mud_spots = [[Vector2(7.0, -3.2), Vector2(1.6, 1.0), 0.3], [Vector2(-2.0, -27.5), Vector2(2.2, 1.4), 0.8]]

# --- the shape of the rooms ---------------------------------------------------------------------

static func _rect_d(p: Vector2, r: Rect2) -> float:
	var c := r.get_center()
	var h := r.size * 0.5
	var q := Vector2(absf(p.x - c.x), absf(p.y - c.y)) - h
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0)

func _cave_d(p: Vector2) -> float:
	var q := (p - CAVE_C) / CAVE_R
	var d := (q.length() - 1.0) * minf(CAVE_R.x, CAVE_R.y)
	return d + 1.3 * _noise2.get_noise_2d(p.x * 1.1, p.y * 1.1) + 0.6 * _noise.get_noise_2d(p.x * 3.0, p.y * 3.0)

## Signed distance to the nearest wall: negative inside.
func _f(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := minf(_cave_d(p), _rect_d(p, STAIRS))
	for r in ROOMS:
		d = minf(d, _rect_d(p, r[0]))
	for r in DOORS:
		d = minf(d, _rect_d(p, r))
	return d

func walkable(x: float, z: float) -> bool:
	return _f(x, z) < -0.2

## Nothing crawls in the cave pool.
func snail_ok(x: float, z: float) -> bool:
	return super(x, z) and water_depth(x, z) < 0.01

func _in_cave(z: float) -> bool:
	return z < -22.6

## Bare rock rather than something that was built: the cave, and the tunnel hewn through to it.
func _is_rock(p: Vector2) -> bool:
	return p.y < -14.02

func _stair_y(z: float) -> float:
	if z < STAIRS.position.y + 0.4:
		return 0.0
	return (floor((z - STAIRS.position.y - 0.4) / STEP_D) + 1.0) * STEP_H

## How high the roof is over a point: barrel vaults over the rooms, flat lintels in the doorways,
## a slope over the steps and a low, lumpy dome over the cave.
func ceil_h(x: float, z: float) -> float:
	var p := Vector2(x, z)
	# in a doorway, between two rooms: the lintel
	for r in DOORS:
		if _rect_d(p, r) <= 0.0:
			var in_room := false
			for rm in ROOMS:
				if _rect_d(p, rm[0]) < 0.0:
					in_room = true
			if not in_room:
				return DOOR_TOP
	var best := -1e9
	var near_h := 2.0
	var near_d := 1e9
	for r in ROOMS:
		var rr: Rect2 = r[0]
		var d := _rect_d(p, rr)
		var u: float = (z - rr.get_center().y) / (rr.size.y * 0.5 + 0.25) if r[3] else (x - rr.get_center().x) / (rr.size.x * 0.5 + 0.25)
		var h: float = float(r[1]) + float(r[2]) * sqrt(maxf(0.0, 1.0 - u * u))
		if d < 0.4:
			best = maxf(best, h)
		if d < near_d:
			near_d = d
			near_h = h
	for r in DOORS:
		var d := _rect_d(p, r)
		if d < 0.4:
			best = maxf(best, DOOR_TOP)
		if d < near_d:
			near_d = d
			near_h = DOOR_TOP
	var sd := _rect_d(p, STAIRS)
	var sh := maxf(0.0, z - STAIRS.position.y - 0.4) / STEP_D * STEP_H + 2.35
	if sd < 0.4:
		best = maxf(best, sh)
	if sd < near_d:
		near_d = sd
		near_h = sh
	var cd := _cave_d(p)
	var ch := 2.3 + 0.7 * _noise.get_noise_2d(x * 2.0, z * 2.0) - 1.1 * smoothstep(-2.0, 0.3, cd)
	if cd < 0.4:
		best = maxf(best, ch)
	if cd < near_d:
		near_h = ch
	return best if best > -1e8 else near_h

func _height(x: float, z: float) -> float:
	var h := 0.015 * _noise2.get_noise_2d(x * 3.0, z * 3.0)
	# the tunnel floor is broken up; the cave floor dips and rises, with a pool in a hollow
	var ck := smoothstep(-21.5, -24.0, z)
	var cave := -0.12 + 0.2 * _noise2.get_noise_2d(x * 0.9, z * 0.9) + 0.06 * _noise.get_noise_2d(x * 4.0, z * 4.0)
	cave -= 0.42 * smoothstep(2.6, 0.6, Vector2(x, z).distance_to(POOL))
	h = lerpf(h, cave, ck)
	# a shallow runnel from the spring trough to a drain
	var sp := Vector2(x, z) - SPRING
	h -= 0.05 * exp(-pow(sp.y / 0.25, 2.0)) * smoothstep(0.6, 1.2, sp.x) * (1.0 - smoothstep(2.4, 2.9, sp.x))
	return h

func _mix(x: float, z: float) -> Array:
	var n := _noise2.get_noise_2d(x * 2.3, z * 2.3)
	var mud := 0.55 + 0.3 * smoothstep(0.2, 0.7, n)
	var road := 0.45
	var leaves := 0.0
	var puddle := 0.0
	# leaves blown down the steps
	leaves = smoothstep(9.5, 13.0, z) * 0.6 * smoothstep(-0.2, 0.3, _noise.get_noise_2d(x * 2.0, z * 2.0))
	# the spring room and the cave are wet underfoot
	var sk := smoothstep(4.0, 1.5, Vector2(x, z).distance_to(SPRING))
	puddle = maxf(puddle, sk * smoothstep(-0.2, 0.4, _noise.get_noise_2d(x * 2.6, z * 2.6)) * 0.85)
	mud += sk * 0.5
	if _in_cave(z):
		road = 0.25
		mud += 0.3
		puddle = maxf(puddle, smoothstep(0.15, 0.5, _noise.get_noise_2d(x * 1.7, z * 1.7)) * 0.7)
	return [mud, 0.0, leaves, road, puddle]

func _carpet_k(_x: float, _z: float) -> float:
	return 0.0

func _tall_grass(_x: float, _z: float) -> float:
	return 0.0

func _flowers_ok(_x: float, _z: float) -> bool:
	return false

## On the steps feet stand on the treads.
func floor_y(x: float, z: float) -> float:
	var g := ground_y(x, z)
	if absf(x - STAIRS.get_center().x) < STAIRS.size.x * 0.5 and z > STAIRS.position.y and z < STAIRS.end.y:
		return maxf(g, _stair_y(z))
	return g

# --- no sky down here ---------------------------------------------------------------------------

func _environment() -> void:
	super()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_aerial_perspective = 0.0
	env.fog_sky_affect = 0.0
	sun.visible = false
	moon.visible = false

func set_time(k: float) -> void:
	_time_k = clampf(k, 0.0, 1.0)
	sun.visible = false
	moon.visible = false
	env.ambient_light_color = Color(0.3, 0.32, 0.38)
	env.ambient_light_energy = 0.10
	env.fog_light_color = Color(0.02, 0.02, 0.025)
	env.fog_density = 0.02
	# dust and damp hang in the air: the lamps draw beams through it
	env.volumetric_fog_albedo = Color(0.8, 0.78, 0.74)
	env.volumetric_fog_emission = Color(0, 0, 0)
	env.volumetric_fog_density = 0.02
	env.tonemap_exposure = 1.45
	cam_attr.dof_blur_far_distance = 14.0
	for wm in water_mats:
		(wm as ShaderMaterial).set_shader_parameter("sky", Vector3(0.004, 0.005, 0.007))

func night_factor() -> float:
	return 1.0

func set_rain(r: float) -> void:
	_rain = clampf(r, 0.0, 1.0)
	# the walls sweat whatever the weather does outside
	RenderingServer.global_shader_parameter_set("rain_amount", 0.7)
	_wind_to = 0.0
	if rain_fx:
		rain_fx.emitting = false
		rain_fx.visible = false
	set_time(_time_k)

func set_season_night(n: int) -> void:
	_night_n = n
	if fireflies:
		fireflies.emitting = false
		fireflies.visible = false

func lightning() -> void:
	pass

func _far_terrain() -> void:
	pass

func _grass() -> void:
	pass

func _plants() -> void:
	pass

# --- walls, vaults and steps --------------------------------------------------------------------

func _props() -> void:
	_brick = ShaderMaterial.new()
	_brick.shader = load("res://shaders/stone.gdshader")
	_brick.set_shader_parameter("brick", 1.0)
	_brick.set_shader_parameter("moss_k", 1.0)
	# the cave: the stone the cellar was dug into
	_rock = MeshLib.own_shader_mat("res://shaders/barlang.gdshader")
	_rock.set_shader_parameter("ko_col", load("res://assets/textures/ko_col.png"))
	_rock.set_shader_parameter("ko_nrm", load("res://assets/textures/ko_nrm.png"))
	_block(Vector2(scale_pos.x, scale_pos.z), 2.0)
	_block(Vector2(spawn.x, spawn.z), 1.2)
	_shell()
	_steps()
	_barrels()
	_root_cellar()
	_spring()
	_tunnel()
	_block(LAST, 1.3)
	_cave()
	_last_page()
	_lights()

## Walls (traced round the rooms), the vaulted roofs and their collision.
func _shell() -> void:
	var g := 0.25
	var x0 := play.position.x - 1.0
	var z0 := play.position.y - 1.0
	var nx := int((play.size.x + 2.0) / g)
	var nz := int((play.size.y + 2.0) / g)
	var fv := PackedFloat32Array()
	fv.resize((nx + 1) * (nz + 1))
	for j in nz + 1:
		for i in nx + 1:
			fv[j * (nx + 1) + i] = _f(x0 + i * g, z0 + j * g)
	# brick, and where the rock is: its own mesh is there to be looked at, this only to be bumped into
	var walls := [SurfaceTool.new(), SurfaceTool.new()]
	for w in walls:
		(w as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	var hab_acc := 0.0
	for j in nz:
		for i in nx:
			var v := [fv[j * (nx + 1) + i], fv[j * (nx + 1) + i + 1], fv[(j + 1) * (nx + 1) + i + 1], fv[(j + 1) * (nx + 1) + i]]
			var p := [Vector2(x0 + i * g, z0 + j * g), Vector2(x0 + (i + 1) * g, z0 + j * g), Vector2(x0 + (i + 1) * g, z0 + (j + 1) * g), Vector2(x0 + i * g, z0 + (j + 1) * g)]
			var pts: Array = []
			for e in 4:
				var a: float = v[e]
				var b: float = v[(e + 1) % 4]
				if (a < 0.0) != (b < 0.0):
					pts.append((p[e] as Vector2).lerp(p[(e + 1) % 4], a / (a - b)))
			var segs: Array = []
			if pts.size() == 2:
				segs.append([pts[0], pts[1]])
			elif pts.size() == 4:
				segs.append([pts[0], pts[1]])
				segs.append([pts[2], pts[3]])
			for s in segs:
				var a2: Vector2 = s[0]
				var b2: Vector2 = s[1]
				var m := (a2 + b2) * 0.5
				var nrm := _wall_n(m)
				var rock := _is_rock(m)
				var st: SurfaceTool = walls[1 if rock else 0]
				var col := Color(0.62, 0.4, 0.3)
				# green slime where water seeps: by the spring and in the cave
				var wet := smoothstep(4.5, 2.0, m.distance_to(SPRING)) + (0.35 if rock else 0.0)
				var q := [_wall_pt(a2, 0.0), _wall_pt(b2, 0.0), _wall_pt(b2, 1.0), _wall_pt(a2, 1.0)]
				for k in [0, 1, 2, 0, 2, 3]:
					var c := col
					c.a = wet * clampf(1.0 - ((q[k] as Vector3).y) / 1.2, 0.0, 1.0)
					st.set_color(c)
					st.set_normal(nrm)
					st.add_vertex(q[k])
				# snails like the foot of a damp wall
				hab_acc += a2.distance_to(b2)
				if hab_acc > 2.5:
					hab_acc = 0.0
					var hp := m + Vector2(nrm.x, nrm.z) * 0.45
					if walkable(hp.x, hp.y):
						_habitat.append([hp, 0.9, 1.2 + wet])
	var coll := ConcavePolygonShape3D.new()
	var faces := PackedVector3Array()
	for idx in 2:
		var mesh := MeshLib.agree_winding((walls[idx] as SurfaceTool).commit())
		if idx == 0:
			add_child(MeshLib.mi(mesh, _brick, Vector3.ZERO, Vector3.ZERO, true))
		faces.append_array(mesh.get_faces())
	coll.set_faces(faces)
	coll.backface_collision = true
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = coll
	body.add_child(cs)
	add_child(body)
	# the roofs: a height field facing down over every open cell
	var roof := SurfaceTool.new()
	roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g2 := 0.5
	var z := play.position.y - 0.5
	while z < play.end.y + 0.5:
		var x := play.position.x - 0.5
		while x < play.end.x + 0.5:
			if _f(x + g2 * 0.5, z + g2 * 0.5) < 0.45:
				var hatch := absf(x + g2 * 0.5) < 0.9 and z + g2 * 0.5 > STAIRS.end.y - 1.1
				if not hatch and z + g2 * 0.5 > -14.3:
					var c := [Vector2(x, z), Vector2(x + g2, z), Vector2(x + g2, z + g2), Vector2(x, z + g2)]
					for k in [0, 1, 2, 0, 2, 3]:
						var cp: Vector2 = c[k]
						var h := ceil_h(cp.x, cp.y)
						var hx := ceil_h(cp.x + 0.1, cp.y) - ceil_h(cp.x - 0.1, cp.y)
						var hz := ceil_h(cp.x, cp.y + 0.1) - ceil_h(cp.x, cp.y - 0.1)
						roof.set_color(Color(0.58, 0.38, 0.29, 0.0))
						roof.set_normal(Vector3(hx / 0.2, -1.0, hz / 0.2).normalized())
						roof.add_vertex(Vector3(cp.x, h, cp.y))
			x += g2
		z += g2
	add_child(MeshLib.mi(MeshLib.agree_winding(roof.commit()), _brick, Vector3.ZERO, Vector3.ZERO, false))
	# the open hatch at the top of the steps: the night sky, just
	var top := _stair_y(STAIRS.end.y - 0.2) + 2.3
	var sky := MeshLib.box(Vector3(1.8, 0.02, 1.1), MeshLib.std(Color(0, 0, 0), 1.0, 0.0, Color(0.1, 0.14, 0.26), 0.6), Vector3(0, top, STAIRS.end.y - 0.55))
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)

## Which way a wall faces (into the room) at a point on it.
func _wall_n(p: Vector2) -> Vector3:
	var grad := Vector2(_f(p.x + 0.05, p.y) - _f(p.x - 0.05, p.y), _f(p.x, p.y + 0.05) - _f(p.x, p.y - 0.05))
	return Vector3(-grad.x, 0, -grad.y).normalized()

## A point on a wall at height fraction t (0 under the floor, 1 at the roof).
func _wall_pt(p: Vector2, t: float) -> Vector3:
	return Vector3(p.x, lerpf(-0.3, ceil_h(p.x, p.y) + 0.08, t), p.y)

## Adds a box (centre and axes in xf) to a merged mesh.
static func _box_into(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	WorldSwamp._box_into(st, xf, size, col)

## Worn stone steps up to the hatch.
func _steps() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var z := STAIRS.position.y + 0.4
	var k := 1
	while z < STAIRS.end.y - 0.01:
		var top := k * STEP_H
		var col := Color(0.27, 0.245, 0.21) * r.randf_range(0.82, 1.08)
		col.a = 0.08
		_box_into(st, Transform3D(Basis(), Vector3(0, top * 0.5, z + STEP_D * 0.5 + 0.2)), Vector3(STAIRS.size.x, top, STEP_D + 0.4), col)
		z += STEP_D
		k += 1
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), _rock))

## Boards and beams, sorted by which way their grain runs: along their longest side.
func _wood() -> Array:
	var out: Array = []
	for i in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		out.append(st)
	return out

func _board(w: Array, xf: Transform3D, size: Vector3, col: Color) -> void:
	var k := 0.82 + 0.30 * fposmod(sin(xf.origin.dot(Vector3(12.9, 78.2, 37.7))) * 4375.5, 1.0)
	_box_into(w[size.max_axis_index()], xf, size, Color(col.r * k, col.g * k, col.b * k))

func _wood_done(w: Array) -> void:
	for i in 3:
		var mesh: ArrayMesh = (w[i] as SurfaceTool).commit()
		if mesh.get_surface_count() == 0:
			continue
		var m := MeshLib.mi(MeshLib.agree_winding(mesh), _timber(), Vector3.ZERO, Vector3.ZERO, true)
		m.set_instance_shader_parameter("grain_axis", i)
		add_child(m)

## Wood whose vertex colour is its colour.
static func _timber() -> ShaderMaterial:
	return MeshLib.tex("wood_fine", Color(1.85, 1.85, 1.85).linear_to_srgb(), 1.6, 1.1, 0.0, 0.0, true)

## A turned thing round the x axis: rows of [radius, x, colour]; `staves` cuts it into that many boards.
static func _turned(prof: Array, seg: int, staves := 0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := prof.size()
	var rings: Array = []
	for i in n:
		var p: Array = prof[i]
		var a: Array = prof[maxi(i - 1, 0)]
		var b: Array = prof[mini(i + 1, n - 1)]
		var n2 := Vector2(float(b[1]) - float(a[1]), -(float(b[0]) - float(a[0])))
		n2 = n2.normalized() if n2.length() > 1e-6 else Vector2(1, 0)
		var ring: Array = []
		for s in seg + 1:
			var th := TAU * float(s % seg) / seg
			var r: float = p[0]
			var c: Color = p[2]
			if staves > 0 and p.size() < 4:
				# a groove where two staves meet, each stave a shade of its own
				var k := s % seg * staves / float(seg)
				var own := fposmod(sin(floorf(k + 0.001) * 91.7) * 437.5, 1.0)
				c = c * (0.80 + 0.36 * own)
				if absf(k - roundf(k)) < 0.01:
					r -= 0.004
					c = c * 0.35
			ring.append([Vector3(p[1], cos(th) * r, sin(th) * r), Vector3(n2.y, cos(th) * n2.x, sin(th) * n2.x), c])
		rings.append(ring)
	for i in n - 1:
		for s in seg:
			for q in [rings[i][s], rings[i + 1][s], rings[i + 1][s + 1], rings[i][s], rings[i + 1][s + 1], rings[i][s + 1]]:
				st.set_color(q[2])
				st.set_normal(q[1])
				st.add_vertex(q[0])
	return MeshLib.agree_winding(st.commit())

## A barrel lying on its side: bulging staves, dark iron hoops, the head let into the staves.
func _barrel_mesh() -> ArrayMesh:
	var wood := Color(0.132, 0.082, 0.047)
	var head := Color(0.172, 0.113, 0.068)
	var hoop := Color(0.017, 0.0145, 0.013)
	var prof: Array = [[0.0, -0.512, head, 1], [0.328, -0.512, head * 0.8, 1], [0.334, -0.512, head * 0.25, 1], [0.334, -0.545, wood * 0.6, 1], [0.352, -0.550, wood * 0.9]]
	for i in 21:
		var u := float(i) / 20.0
		var x := lerpf(-0.54, 0.54, u)
		var r := 0.36 + 0.08 * sin(PI * u)
		var on := false
		for h: float in [0.07, 0.27, 0.73, 0.93]:
			on = on or absf(u - h) < 0.026
		if on:
			prof.append([r + 0.007, x, hoop, 1])
		else:
			prof.append([r, x, wood])
	prof.append_array([[0.352, 0.550, wood * 0.9], [0.334, 0.545, wood * 0.6, 1], [0.334, 0.512, head * 0.25, 1], [0.328, 0.512, head * 0.8, 1], [0.0, 0.512, head, 1]])
	# the edges of the hoops stand up sharply: each hoop is two rows, not a hump
	var out: Array = []
	for i in prof.size():
		var was_on: bool = i > 0 and (prof[i - 1] as Array).size() == 4 and i > 5 and i < 26
		var now_on: bool = (prof[i] as Array).size() == 4 and i > 5 and i < 26
		if now_on and not was_on:
			out.append([float(prof[i][0]) - 0.007, float(prof[i][1]) - 0.0165, wood * 0.5])
			out.append([prof[i][0], float(prof[i][1]) - 0.0155, hoop, 1])
			out.append([prof[i][0], float(prof[i][1]) + 0.0155, hoop, 1])
			out.append([float(prof[i][0]) - 0.007, float(prof[i][1]) + 0.0165, wood * 0.5])
		elif not now_on:
			out.append(prof[i])
	return _turned(out, 66, 22)

## Old barrels on timber cradles down both walls of the gallery, a bottle rack at the end.
func _barrels() -> void:
	var mesh := _barrel_mesh()
	var xf: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var st := _wood()
	var timber := Color(0.110, 0.078, 0.052)
	var font := load("res://assets/fonts/Nunito.ttf")
	for side in [-1.0, 1.0]:
		var x: float = side * 1.75
		var z := 5.6
		while z > -12.5:
			if not (side < 0.0 and z > 0.4 and z < 3.4) and not (side > 0.0 and z > -6.8 and z < -3.6):
				var b := Basis(Vector3.UP, r.randf_range(-0.04, 0.04)) * Basis(Vector3(1, 0, 0), r.randf() * TAU)
				xf.append(Transform3D(b, Vector3(x + side * 0.15, 0.6, z)))
				# a pair of chocks under it
				for cx in [-0.3, 0.3]:
					_board(st, Transform3D(Basis(Vector3.UP, r.randf_range(-0.05, 0.05)), Vector3(x + side * 0.15 + cx, 0.07, z)), Vector3(0.13, 0.14, 0.84), timber)
				MeshLib.static_box(self, Vector3(1.2, 1.0, 0.9), Vector3(x + side * 0.15, 0.5, z))
				solid_box(Vector2(x + side * 0.15, z), Vector2(0.6, 0.45))
				_habitat.append([Vector2(x - side * 0.6, z), 0.6, 1.0])
				# chalk marks on a few barrel heads
				if r.randf() < 0.35:
					var l := Label3D.new()
					l.text = ["1971", "'83", "VÖRÖS", "III", "1968", "OLASZ"][r.randi() % 6]
					l.font = font
					l.font_size = 40
					l.pixel_size = 0.0028
					l.modulate = Color(0.85, 0.84, 0.8, 0.85)
					l.outline_size = 0
					l.position = Vector3(x + side * 0.15 - side * 0.56, 0.62, z)
					l.rotation = Vector3(0, -side * PI / 2, r.randf_range(-0.15, 0.15))
					l.double_sided = false
					add_child(l)
			z -= 1.0
	_wood_done(st)
	var stave := _timber().duplicate() as ShaderMaterial
	stave.set_shader_parameter("grain_fixed", 0)
	_scatter(mesh, stave, xf, [], 12.0, 40.0, true)
	# a rack of dusty bottles across the far end, left of the tunnel: the necks towards you
	var rack := _wood()
	var bottles: Array = []
	for i in 5:
		for front: float in [-0.12, 0.13]:
			_board(rack, Transform3D(Basis(), Vector3(-1.62, 0.15 + i * 0.32, -13.75 + front)), Vector3(1.34, 0.05, 0.035), timber)
		for b2 in 9:
			if r.randf() < 0.8:
				var turn := Basis(Vector3.UP, -PI / 2 + r.randf_range(-0.05, 0.05)) * Basis(Vector3.RIGHT, r.randf() * TAU)
				bottles.append(Transform3D(turn, Vector3(-2.2 + b2 * 0.15 + r.randf_range(-0.012, 0.012), 0.212 + i * 0.32, -13.74 + r.randf_range(-0.02, 0.02))))
	for px in [-2.29, -0.95]:
		for pz: float in [-13.89, -13.60]:
			_board(rack, Transform3D(Basis(), Vector3(px, 0.82, pz)), Vector3(0.05, 1.64, 0.05), timber)
		_board(rack, Transform3D(Basis(), Vector3(px, 1.62, -13.75)), Vector3(0.045, 0.045, 0.34), timber)
	_wood_done(rack)
	var glass := Color(0.030, 0.050, 0.026)
	var dust := Color(0.115, 0.105, 0.085)
	var wax := Color(0.23, 0.030, 0.022)
	var bottle := _turned([[0.0, -0.140, glass], [0.034, -0.150, glass], [0.037, -0.140, dust], [0.037, 0.030, glass], [0.034, 0.052, dust], [0.020, 0.082, glass], [0.0145, 0.100, glass],
		[0.0140, 0.112, glass], [0.0155, 0.113, wax], [0.0155, 0.158, wax], [0.0, 0.160, wax]], 14)
	_scatter(bottle, MeshLib.vc(0.32), bottles, [], 12.0, 30.0, false)
	MeshLib.static_box(self, Vector3(1.45, 1.6, 0.45), Vector3(-1.62, 0.8, -13.75))
	solid_box(Vector2(-1.62, -13.75), Vector2(0.72, 0.25))

## Bins of old potatoes, crates, shelves of jars nobody came back for.
func _root_cellar() -> void:
	var st := _wood()
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var timber := Color(0.150, 0.110, 0.074)
	var spuds := SurfaceTool.new()
	spuds.begin(Mesh.PRIMITIVE_TRIANGLES)
	# slatted bins along the north wall
	for i in 3:
		var cx := -10.2 + i * 1.9
		var cz := 4.4
		for s in 4:
			_board(st, Transform3D(Basis(), Vector3(cx, 0.12 + s * 0.17, cz - 0.55)), Vector3(1.6, 0.1, 0.03), timber)
			_board(st, Transform3D(Basis(), Vector3(cx, 0.12 + s * 0.17, cz + 0.55)), Vector3(1.6, 0.1, 0.03), timber)
		for sx in [-0.78, 0.78]:
			_board(st, Transform3D(Basis(), Vector3(cx + sx, 0.35, cz)), Vector3(0.05, 0.7, 1.12), timber)
		# old potatoes, sprouting
		for k in 26:
			var pp := Vector3(cx + r.randf_range(-0.65, 0.65), 0.38 + r.randf() * 0.12, cz + r.randf_range(-0.45, 0.45))
			MeshLib.ellipsoid_into(spuds, pp, Vector3(0.05, 0.04, 0.04) * r.randf_range(0.8, 1.3), Color(0.45, 0.35, 0.22), 6)
			if r.randf() < 0.25:
				MeshLib.tube_into(spuds, [pp, pp + Vector3(r.randf_range(-0.05, 0.05), 0.08, r.randf_range(-0.05, 0.05))], 0.006, 0.003, Color(0.7, 0.66, 0.6), 4)
		MeshLib.static_box(self, Vector3(1.6, 0.75, 1.15), Vector3(cx, 0.37, cz))
		solid_box(Vector2(cx, cz), Vector2(0.8, 0.58))
		_habitat.append([Vector2(cx, cz - 0.9), 0.7, 1.6])
	# shelves of preserves against the west wall
	for s in 4:
		_board(st, Transform3D(Basis(), Vector3(-11.1, 0.3 + s * 0.45, 1.6)), Vector3(0.38, 0.03, 2.8), timber)
	for sz in [0.25, 2.95]:
		_board(st, Transform3D(Basis(), Vector3(-11.1, 0.85, sz)), Vector3(0.38, 1.7, 0.04), timber)
	_wood_done(st)
	add_child(MeshLib.mi(MeshLib.agree_winding(spuds.commit()), MeshLib.vc(0.8)))
	# preserving jars: what was in them has gone dark, the lids are rusty, dust on the shoulders
	var jars := SurfaceTool.new()
	jars.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in 4:
		var z := 0.45
		while z < 2.8:
			if r.randf() < 0.75:
				var fill: Color = [Color(0.20, 0.030, 0.018), Color(0.32, 0.165, 0.022), Color(0.10, 0.115, 0.028), Color(0.13, 0.022, 0.055)][r.randi() % 4]
				var c := Vector3(-11.1 + r.randf_range(-0.05, 0.05), 0.316 + s * 0.45, z)
				var k := r.randf_range(0.85, 1.15)
				var rows: Array = [[0.0, 0.0, fill], [0.046, 0.001, fill * 0.5], [0.050, 0.008, fill], [0.050, 0.112 * k, fill], [0.0495, 0.114 * k, Color(0.16, 0.16, 0.13)],
					[0.049, 0.128 * k, Color(0.15, 0.145, 0.12)], [0.040, 0.142 * k, Color(0.13, 0.125, 0.10)], [0.040, 0.144 * k, Color(0.17, 0.10, 0.055)], [0.0425, 0.145 * k, Color(0.19, 0.115, 0.065)],
					[0.0425, 0.158 * k, Color(0.15, 0.085, 0.045)], [0.039, 0.161 * k, Color(0.22, 0.15, 0.095)], [0.0, 0.161 * k, Color(0.24, 0.17, 0.11)]]
				jars.append_from(_turned(rows, 16), 0, Transform3D(Basis(Vector3.BACK, PI / 2) * Basis(Vector3.RIGHT, r.randf()), c))
			z += 0.14
	add_child(MeshLib.mi(jars.commit(), MeshLib.vc(0.28)))
	MeshLib.static_box(self, Vector3(0.45, 1.8, 2.9), Vector3(-11.1, 0.9, 1.6))
	# a couple of loose crates, and two sacks nobody carried up again
	for c in [[Vector2(-5.2, -0.6), 0.3], [Vector2(-4.6, -0.9), 1.1], [Vector2(-8.0, 0.0), 0.7]]:
		var p: Vector2 = c[0]
		var crate := Gear.part("lada", Vector3(p.x, ground_y(p.x, p.y), p.y), Gear.KIS)
		crate.rotation.y = c[1]
		add_child(crate)
		MeshLib.static_box(self, Vector3(0.62, 0.36, 0.42), Vector3(p.x, 0.18, p.y), c[1])
		solid_box(p, Vector2(0.32, 0.22), c[1])
	for c in [[Vector2(-9.6, -0.8), 0.4, 1.75], [Vector2(-9.05, -0.95), 2.1, 1.55]]:
		var p: Vector2 = c[0]
		var sack := Gear.part("zsak", Vector3(p.x, ground_y(p.x, p.y), p.y), Gear.FELV)
		sack.basis = Basis(Vector3.UP, c[1]).scaled(Vector3.ONE * float(c[2]))
		add_child(sack)
		MeshLib.static_cyl(self, 0.24, 0.6, Vector3(p.x, 0.3, p.y))
		solid_circle(p, 0.26)

## A stone trough fed by a spring through an iron pipe; it overflows along a runnel to a drain.
func _spring() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.285, 0.26, 0.22, 0.30)
	var c := Vector3(SPRING.x, 0.0, SPRING.y)
	_box_into(st, Transform3D(Basis(), c + Vector3(0, 0.03, 0)), Vector3(1.5, 0.06, 0.7), stone)
	for sx in [-1.0, 1.0]:
		_box_into(st, Transform3D(Basis(), c + Vector3(sx * 0.7, 0.3, 0)), Vector3(0.1, 0.6, 0.7), stone)
	for sz in [-1.0, 1.0]:
		_box_into(st, Transform3D(Basis(), c + Vector3(0, 0.3, sz * 0.3)), Vector3(1.5, 0.6, 0.1), stone)
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), _rock))
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/water.gdshader")
	wm.set_shader_parameter("flow", 0.0)
	water_mats.append(wm)
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.3, 0.5)
	add_child(MeshLib.mi(plane, wm, c + Vector3(0, 0.55, 0), Vector3.ZERO, false))
	# the pipe out of the back wall, and the drip from it
	var iron := MeshLib.std(Color(0.25, 0.16, 0.1), 0.6, 0.6)
	add_child(MeshLib.cyl(0.025, 0.025, 0.6, iron, c + Vector3(0, 0.85, -0.6), Vector3(PI / 2, 0, 0), 8))
	add_child(MeshLib.cyl(0.03, 0.03, 0.06, iron, c + Vector3(0, 0.83, -0.3), Vector3.ZERO, 8))
	MeshLib.static_box(self, Vector3(1.5, 0.6, 0.7), c + Vector3(0, 0.3, 0))
	solid_box(SPRING, Vector2(0.78, 0.38))
	_habitat.append([SPRING + Vector2(0, 0.7), 1.2, 2.2])
	_habitat.append([SPRING + Vector2(1.8, 0.0), 1.0, 1.8])

## Timber props holding the tunnel up, and the fall of rubble that half blocks it.
func _tunnel() -> void:
	# frames of round timber, the bark still on: two props and a cap over them
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var up := SurfaceTool.new()
	up.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := SurfaceTool.new()
	across.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: float in [-14.12, -15.9, -17.6, -20.4, -22.3]:
		var top := 1.52 + r.randf_range(-0.03, 0.03)
		for sx: float in [-0.735, 0.735]:
			var foot := Vector3(sx, ground_y(sx, z) - 0.1, z + r.randf_range(-0.04, 0.04))
			var head := Vector3(sx * 0.93, top, z)
			var bow := Vector3(r.randf_range(-0.02, 0.02), 0, r.randf_range(-0.02, 0.02))
			MeshLib.tube_into(up, [foot, foot.lerp(head, 0.33) + bow, foot.lerp(head, 0.7) + bow, head], 0.068, 0.058, Color.WHITE, 10)
		var tilt := r.randf_range(-0.02, 0.02)
		MeshLib.tube_into(across, [Vector3(-0.86, top + 0.055 - tilt, z), Vector3(-0.3, top + 0.045, z + 0.012), Vector3(0.3, top + 0.045, z + 0.012), Vector3(0.86, top + 0.055 + tilt, z)],
			0.066, 0.060, Color.WHITE, 10)
	var bark := MeshLib.tex_in("bark_furrowed", Color(0.62, 0.52, 0.42), 1.6, 1.0)
	var posts := MeshLib.mi(MeshLib.agree_winding(up.commit()), bark, Vector3.ZERO, Vector3.ZERO, true)
	posts.set_instance_shader_parameter("grain_axis", 1)
	add_child(posts)
	add_child(MeshLib.mi(MeshLib.agree_winding(across.commit()), bark, Vector3.ZERO, Vector3.ZERO, true))
	# the fall of stone along one side
	MeshLib.static_box(self, Vector3(0.55, 0.5, 1.4), Vector3(0.62, 0.25, -19.0))
	solid_box(Vector2(0.62, -19.0), Vector2(0.28, 0.7))
	var rocks: Array = []
	for i in 22:
		var p := Vector3(r.randf_range(-0.55, 0.45), 0.0, r.randf_range(-20.3, -17.9))
		var k := r.randf_range(0.03, 0.09)
		rocks.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * k), Vector3(p.x, ground_y(p.x, p.z) + k * 0.25, p.z)))
	_scatter(_bare(MeshLib.rock_mesh(1)), _rock, rocks, [], 12.0, 30.0, true)

## The cave: rock and dripstone, a black pool, and a chimney with roots in it that lets a little of the
## moon down onto grandad's crate.
func _cave() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 8
	var hall := (load("res://assets/props/barlang.glb") as PackedScene).instantiate() as Node3D
	for m: MeshInstance3D in hall.find_children("*", "MeshInstance3D", true, false):
		m.material_override = _rock
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(hall)
	for e: Array in STANDING:
		var at := Vector2(e[0], e[1])
		var g := ground_y(at.x, at.y)
		_block(at, float(e[2]) + 0.12)
		solid_circle(at, e[2])
		MeshLib.static_cyl(self, float(e[2]) * 0.85, float(e[3]) + 0.4, Vector3(at.x, g + float(e[3]) * 0.5 - 0.2, at.y))
		_habitat.append([at, float(e[2]) + 0.6, 1.3])
	# the way up to the open, where the roots come down
	var night := MeshLib.cyl(0.5, 0.5, 0.02, MeshLib.std(Color(0, 0, 0), 1.0, 0.0, Color(0.12, 0.17, 0.32), 0.7), CHIMNEY + Vector3(0, 0.03, 0))
	night.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(night)
	var moonlight := SpotLight3D.new()
	moonlight.light_color = Color(0.55, 0.66, 1.0)
	moonlight.light_energy = 2.4
	moonlight.spot_range = 8.0
	moonlight.spot_angle = 13.0
	moonlight.spot_attenuation = 0.6
	moonlight.shadow_enabled = true
	moonlight.light_volumetric_fog_energy = 3.0
	moonlight.transform = Transform3D(Basis.looking_at(Vector3(LAST.x + 0.1, 0.0, LAST.y) - CHIMNEY, Vector3.UP), CHIMNEY - Vector3(0, 0.1, 0))
	add_child(moonlight)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var a := TAU * i / 9.0 + r.randf_range(-0.3, 0.3)
		var pts: Array = []
		var out := r.randf_range(0.20, 0.30)
		var length := r.randf_range(1.3, 2.9)
		for k in 9:
			var u := float(k) / 8.0
			var c := CHIMNEY.lerp(Vector3(-5.50, CHIMNEY.y - length, -31.80), u) + Vector3(cos(a + u * 0.9), 0, sin(a + u * 0.9)) * out * (1.0 - 0.35 * u)
			pts.append(c + Vector3(r.randfn(0, 0.025), 0, r.randfn(0, 0.025)))
		var brown := Color(0.115, 0.075, 0.048).lightened(r.randf() * 0.08)
		MeshLib.tube_into(st, pts, r.randf_range(0.010, 0.022), 0.002, brown, 6)
		for b in 5:
			var bp: Vector3 = pts[2 + b]
			var d := Vector3(r.randf_range(-0.10, 0.10), -r.randf_range(0.12, 0.34), r.randf_range(-0.10, 0.10))
			MeshLib.tube_into(st, [bp, bp + d * 0.5 + Vector3(r.randfn(0, 0.02), 0, r.randfn(0, 0.02)), bp + d], 0.0045, 0.001, brown.lightened(0.05), 4)
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), MeshLib.vc(0.9), Vector3.ZERO, Vector3.ZERO, true))
	# loose stones fallen from the roof over the floor
	var pebbles: Array = []
	for i in 600:
		var x := r.randf_range(CAVE_C.x - CAVE_R.x, CAVE_C.x + CAVE_R.x)
		var z := r.randf_range(CAVE_C.y - CAVE_R.y, -21.0)
		if _f(x, z) > -0.3 or water_depth(x, z) > 0.02:
			continue
		var s := r.randf_range(0.05, 0.16)
		pebbles.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * 0.6, s)), Vector3(x, ground_y(x, z) - s * 0.15, z)))
		if pebbles.size() >= 150:
			break
	_scatter(_bare(MeshLib.rock_mesh(2)), _rock, pebbles, [], 12.0, 25.0, false)
	# the pool: shallow and clear along its edge, black further out, the roof upside down in it
	var wm := MeshLib.own_shader_mat("res://shaders/barlang_to.gdshader")
	wm.set_shader_parameter("ko_col", load("res://assets/textures/ko_col.png"))
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 10:
		for k in 40:
			var q: Array = []
			for c: Vector2 in [Vector2(ring, k), Vector2(ring + 1, k), Vector2(ring + 1, k + 1), Vector2(ring, k + 1)]:
				q.append(POOL + Vector2.from_angle(TAU * c.y / 40.0) * 3.0 * c.x / 10.0)
			for i: int in [0, 1, 2, 0, 2, 3]:
				var at: Vector2 = q[i]
				sheet.set_color(Color(clampf((POOL_Y - ground_y(at.x, at.y)) / 0.8, 0.0, 1.0), 0, 0))
				sheet.set_normal(Vector3.UP)
				sheet.add_vertex(Vector3(at.x, POOL_Y, at.y))
	add_child(MeshLib.mi(sheet.commit(), wm, Vector3.ZERO, Vector3.ZERO, false))

## At the far end of the cave: a crate, the preserving jar that stood empty on the stage in '87, and the
## last of the torn pages.
func _last_page() -> void:
	var xf := Transform3D(Basis(Vector3.UP, 0.75), Vector3(LAST.x, ground_y(LAST.x, LAST.y), LAST.y))
	# a fruit crate standing on its head
	var crate := Gear.part("lada", Vector3.ZERO, Gear.KIS)
	var top := crate.mesh.get_aabb().size.y
	crate.transform = xf * Transform3D(Basis(Vector3.BACK, PI), Vector3(0, top, 0))
	add_child(crate)
	for part: String in ["befottes", "befottes_uveg"]:
		var jar := Gear.part(part, Vector3.ZERO, Gear.KIS)
		jar.transform = xf * Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.165, top, -0.05))
		add_child(jar)
	MeshLib.static_box(self, Vector3(0.6, 0.7, 0.45), xf.origin + Vector3(0, 0.35, 0), 0.75)
	solid_box(LAST, Vector2(0.32, 0.24), 0.75)
	pages = LostPages.new(self)
	add_child(pages)
	pages.lay("pince", xf * Transform3D(Basis(Vector3.UP, -0.15), Vector3(-0.12, top + 0.004, 0.02)))
	var way := PackedVector2Array()
	for q: Array in [[4.6, 2.6], [3.4, 2.9], [2.3, 2.0], [1.6, 1.1], [0.8, 1.05], [0.25, 0.55]]:
		way.append(LAST + Vector2(q[0], q[1]))
	pages.track("pince", way)

## A copy of a field stone without its moss: nothing green grows where no light falls.
static func _bare(m: ArrayMesh) -> ArrayMesh:
	var arr := m.surface_get_arrays(0)
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for i in cols.size():
		var v := clampf((cols[i].r - 0.2) / 0.36, 0.0, 1.0)
		var c := Color(0.13, 0.115, 0.095).lerp(Color(0.23, 0.205, 0.17), v)
		c.a = 0.05
		cols[i] = c
	arr[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out

## The buyer's two storm lanterns down the gallery, and the moon down the steps.
func _lights() -> void:
	for p in [Vector3(-0.3, 2.12, 2.0), Vector3(0.0, 2.08, -13.0)]:
		var lamp := Node3D.new()
		lamp.position = p
		add_child(lamp)
		var storm := Gear.part("kocsi_lampas", Vector3(0, 0.02, 0))
		storm.scale = Vector3.ONE * 2.2
		storm.rotation.y = p.z
		storm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(storm)
		var up: float = ceil_h(p.x, p.z) - p.y
		lamp.add_child(MeshLib.cyl(0.004, 0.004, up, MeshLib.std(Color(0.10, 0.09, 0.08), 0.6, 0.6), Vector3(0, up * 0.5, 0), Vector3.ZERO, 5))
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.42)
		l.light_energy = 0.9
		l.omni_range = 6.0
		l.omni_attenuation = 1.6
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = 0.6
		l.position.y = -0.2
		lamp.add_child(l)
	var moonlight := SpotLight3D.new()
	moonlight.light_color = Color(0.55, 0.65, 1.0)
	moonlight.light_energy = 1.1
	moonlight.spot_range = 16.0
	moonlight.spot_angle = 17.0
	moonlight.shadow_enabled = true
	moonlight.light_volumetric_fog_energy = 2.2
	var from := Vector3(0, _stair_y(STAIRS.end.y - 0.2) + 2.5, STAIRS.end.y - 0.4)
	moonlight.transform = Transform3D(Basis.looking_at(Vector3(-0.2, 0.0, 12.4) - from, Vector3.UP), from)
	add_child(moonlight)

func _trees() -> void:
	pass
