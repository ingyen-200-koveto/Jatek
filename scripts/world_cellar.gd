class_name WorldCellar
extends World
## Titkos pince: what lies under the hatch in the forester's house. Worn steps come down into a
## vaulted landing where the buyer has set up his table and work light. From there a long wine
## gallery of old barrels runs south, with a root cellar off one side and a spring room off the
## other; at its far end a narrow, half-fallen tunnel leads on into a natural cave. No rain and no
## moon down here: only the headlamps, the buyer's lamp, two lanterns he hung up so nobody gets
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

var _brick: ShaderMaterial
var _rubble: ShaderMaterial
var _rock: ShaderMaterial

func _layout() -> void:
	play = Rect2(-12.5, -35.5, 25.0, 55.5)
	inner = Rect2(-16.0, -40.0, 32.0, 64.0)
	spawn = Vector3(-0.4, 0.0, 12.2)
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
	env.ambient_light_energy = 0.055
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
	RenderingServer.global_shader_parameter_set("wind_strength", 0.0)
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
	_rubble = ShaderMaterial.new()
	_rubble.shader = load("res://shaders/stone.gdshader")
	_rubble.set_shader_parameter("brick", 0.0)
	_rubble.set_shader_parameter("scale", 0.8)
	# the cave: the stone the cellar was dug into, big lumps rather than laid courses
	_rock = ShaderMaterial.new()
	_rock.shader = load("res://shaders/stone.gdshader")
	_rock.set_shader_parameter("brick", 0.0)
	_rock.set_shader_parameter("scale", 0.3)
	_rock.set_shader_parameter("moss_k", 0.7)
	_rock.set_shader_parameter("joints", 0.15)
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
	var walls := [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]   # brick, tunnel stone, cave rock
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
				var kind := 0
				if _in_cave(m.y):
					kind = 2
				elif m.y < -14.1 and absf(m.x) < 1.0:
					kind = 1
				var st: SurfaceTool = walls[kind]
				var col := [Color(0.62, 0.4, 0.3), Color(0.6, 0.57, 0.5), Color(0.52, 0.5, 0.47)][kind] as Color
				# green slime where water seeps: by the spring and in the cave
				var wet := smoothstep(4.5, 2.0, m.distance_to(SPRING)) + (0.35 if kind > 0 else 0.0)
				var rows := 6 if kind == 2 else 1
				for rr in rows:
					var q := [_wall_pt(a2, float(rr) / rows, kind), _wall_pt(b2, float(rr) / rows, kind),
						_wall_pt(b2, float(rr + 1) / rows, kind), _wall_pt(a2, float(rr + 1) / rows, kind)]
					var fn := nrm
					if kind == 2:
						# the rock bulges: light each facet by its own slope
						fn = ((q[1] as Vector3) - (q[0] as Vector3)).cross((q[3] as Vector3) - (q[0] as Vector3)).normalized()
						if fn.dot(nrm) < 0.0:
							fn = -fn
					for k in [0, 1, 2, 0, 2, 3]:
						var c := col
						c.a = wet * clampf(1.0 - ((q[k] as Vector3).y) / 1.2, 0.0, 1.0)
						st.set_color(c)
						st.set_normal(fn)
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
	var mats := [_brick, _rubble, _rock]
	for idx in 3:
		var mesh := MeshLib.agree_winding((walls[idx] as SurfaceTool).commit())
		add_child(MeshLib.mi(mesh, mats[idx], Vector3.ZERO, Vector3.ZERO, true))
		faces.append_array(mesh.get_faces())
	coll.set_faces(faces)
	coll.backface_collision = true
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = coll
	body.add_child(cs)
	add_child(body)
	# the roofs: a height field facing down over every open cell
	var roofs := [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
	for r in roofs:
		(r as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	var g2 := 0.5
	var z := play.position.y - 0.5
	while z < play.end.y + 0.5:
		var x := play.position.x - 0.5
		while x < play.end.x + 0.5:
			if _f(x + g2 * 0.5, z + g2 * 0.5) < 0.45:
				var hatch := absf(x + g2 * 0.5) < 0.9 and z + g2 * 0.5 > STAIRS.end.y - 1.1
				if not hatch:
					var kind := 0
					if _in_cave(z + g2 * 0.5):
						kind = 2
					elif z + g2 * 0.5 < -14.1 and absf(x + g2 * 0.5) < 1.1:
						kind = 1
					var st: SurfaceTool = roofs[kind]
					var c := [Vector2(x, z), Vector2(x + g2, z), Vector2(x + g2, z + g2), Vector2(x, z + g2)]
					for k in [0, 1, 2, 0, 2, 3]:
						var cp: Vector2 = c[k]
						var h := ceil_h(cp.x, cp.y)
						var hx := ceil_h(cp.x + 0.1, cp.y) - ceil_h(cp.x - 0.1, cp.y)
						var hz := ceil_h(cp.x, cp.y + 0.1) - ceil_h(cp.x, cp.y - 0.1)
						st.set_color([Color(0.58, 0.38, 0.29, 0.0), Color(0.55, 0.52, 0.46, 0.0), Color(0.48, 0.46, 0.43, 0.0)][kind])
						st.set_normal(Vector3(hx / 0.2, -1.0, hz / 0.2).normalized())
						st.add_vertex(Vector3(cp.x, h, cp.y))
			x += g2
		z += g2
	for idx in 3:
		add_child(MeshLib.mi(MeshLib.agree_winding((roofs[idx] as SurfaceTool).commit()), mats[idx], Vector3.ZERO, Vector3.ZERO, false))
	# the open hatch at the top of the steps: the night sky, just
	var top := _stair_y(STAIRS.end.y - 0.2) + 2.3
	var sky := MeshLib.box(Vector3(1.8, 0.02, 1.1), MeshLib.std(Color(0, 0, 0), 1.0, 0.0, Color(0.1, 0.14, 0.26), 0.6), Vector3(0, top, STAIRS.end.y - 0.55))
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)

## Which way a wall faces (into the room) at a point on it.
func _wall_n(p: Vector2) -> Vector3:
	var grad := Vector2(_f(p.x + 0.05, p.y) - _f(p.x - 0.05, p.y), _f(p.x, p.y + 0.05) - _f(p.x, p.y - 0.05))
	return Vector3(-grad.x, 0, -grad.y).normalized()

## A point on a wall at height fraction t (0 under the floor, 1 at the roof). Cave rock bulges in
## and out; how far depends only on the point, so neighbouring pieces of wall meet.
func _wall_pt(p: Vector2, t: float, kind: int) -> Vector3:
	var y0 := -0.3
	var y1 := ceil_h(p.x, p.y) + 0.08
	var y := lerpf(y0, y1, t)
	if kind != 2 or t <= 0.0 or t >= 1.0:
		return Vector3(p.x, y, p.y)
	var n := _wall_n(p)
	var k := smoothstep(-23.0, -26.5, p.y)
	var bulge := 0.25 * _noise2.get_noise_3d(p.x * 2.5, y * 2.5, p.y * 2.5)
	bulge += 0.3 * _noise2.get_noise_3d(p.x * 6.0 + 17.0, y * 6.0, p.y * 6.0) + 0.1 * _noise2.get_noise_3d(p.x * 16.0, y * 16.0, p.y * 16.0)
	return Vector3(p.x, y, p.y) + n * bulge * (0.35 + 0.65 * k)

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
		var col := Color(0.46, 0.45, 0.43).darkened(r.randf() * 0.18)
		col.a = 0.0
		_box_into(st, Transform3D(Basis(), Vector3(0, top * 0.5, z + STEP_D * 0.5 + 0.2)), Vector3(STAIRS.size.x, top, STEP_D + 0.4), col)
		z += STEP_D
		k += 1
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), _rubble))

## A barrel lying on its side: bulging staves, dark iron hoops.
func _barrel_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := Color(0.33, 0.22, 0.14)
	var head := Color(0.4, 0.29, 0.19)
	var hoop := Color(0.12, 0.11, 0.1)
	var prof: Array = [[0.0, 0.035, head], [0.33, 0.035, head], [0.355, 0.0, wood]]
	for i in 13:
		var u := float(i) / 12.0
		var y := lerpf(0.02, 1.08, u)
		var r := 0.36 + 0.08 * sin(PI * u)
		var hp := absf(u - 0.1) < 0.045 or absf(u - 0.3) < 0.045 or absf(u - 0.7) < 0.045 or absf(u - 0.9) < 0.045
		prof.append([r + (0.008 if hp else 0.0), y, hoop if hp else wood])
	prof.append_array([[0.355, 1.1, wood], [0.33, 1.065, head], [0.0, 1.065, head]])
	var n := prof.size()
	var rings: Array = []
	for i in n:
		var p: Array = prof[i]
		var a: Array = prof[maxi(i - 1, 0)]
		var b: Array = prof[mini(i + 1, n - 1)]
		var n2 := Vector2(float(b[1]) - float(a[1]), -(float(b[0]) - float(a[0]))).normalized()
		var ring: Array = []
		for s in 19:
			var th := TAU * float(s) / 18.0
			# lying down: the barrel's axis is local x
			var pos := Vector3(float(p[1]) - 0.55, cos(th) * float(p[0]), sin(th) * float(p[0]))
			var nrm := Vector3(n2.y, cos(th) * n2.x, sin(th) * n2.x)
			ring.append([pos, nrm, p[2]])
		rings.append(ring)
	for i in n - 1:
		for s in 18:
			for q in [rings[i][s], rings[i + 1][s], rings[i + 1][s + 1], rings[i][s], rings[i + 1][s + 1], rings[i][s + 1]]:
				st.set_color(q[2])
				st.set_normal(q[1])
				st.add_vertex(q[0])
	return MeshLib.agree_winding(st.commit())

## Old barrels on timber cradles down both walls of the gallery, a bottle rack at the end.
func _barrels() -> void:
	var mesh := _barrel_mesh()
	var xf: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var timber := Color(0.27, 0.2, 0.14)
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
					_box_into(st, Transform3D(Basis(Vector3.UP, r.randf_range(-0.05, 0.05)), Vector3(x + side * 0.15 + cx, 0.07, z)), Vector3(0.13, 0.14, 0.84), timber)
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
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), MeshLib.vc(0.9)))
	_scatter(mesh, MeshLib.vc(0.75), xf, [], 12.0, 40.0, true)
	# a rack of dusty bottles across the far end, left of the tunnel
	var rack := SurfaceTool.new()
	rack.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bottles: Array = []
	for i in 5:
		_box_into(rack, Transform3D(Basis(), Vector3(-1.62, 0.15 + i * 0.32, -13.75)), Vector3(1.4, 0.03, 0.4), timber)
		for b2 in 9:
			if r.randf() < 0.8:
				var bb := Basis(Vector3(1, 0, 0), PI / 2)
				bottles.append(Transform3D(bb, Vector3(-2.2 + b2 * 0.15, 0.25 + i * 0.32, -13.75)))
	for px in [-2.29, -0.95]:
		_box_into(rack, Transform3D(Basis(), Vector3(px, 0.8, -13.75)), Vector3(0.05, 1.6, 0.4), timber)
	add_child(MeshLib.mi(MeshLib.agree_winding(rack.commit()), MeshLib.vc(0.9)))
	var bottle := CylinderMesh.new()
	bottle.top_radius = 0.035
	bottle.bottom_radius = 0.037
	bottle.height = 0.3
	bottle.radial_segments = 8
	_scatter(bottle, MeshLib.std(Color(0.08, 0.13, 0.08), 0.35, 0.1), bottles, [], 12.0, 30.0, false)
	MeshLib.static_box(self, Vector3(1.45, 1.6, 0.45), Vector3(-1.62, 0.8, -13.75))
	solid_box(Vector2(-1.62, -13.75), Vector2(0.72, 0.25))

## Bins of old potatoes, crates, shelves of jars nobody came back for.
func _root_cellar() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var timber := Color(0.36, 0.28, 0.19)
	var spuds := SurfaceTool.new()
	spuds.begin(Mesh.PRIMITIVE_TRIANGLES)
	# slatted bins along the north wall
	for i in 3:
		var cx := -10.2 + i * 1.9
		var cz := 4.4
		for s in 4:
			_box_into(st, Transform3D(Basis(), Vector3(cx, 0.12 + s * 0.17, cz - 0.55)), Vector3(1.6, 0.1, 0.03), timber)
			_box_into(st, Transform3D(Basis(), Vector3(cx, 0.12 + s * 0.17, cz + 0.55)), Vector3(1.6, 0.1, 0.03), timber)
		for sx in [-0.78, 0.78]:
			_box_into(st, Transform3D(Basis(), Vector3(cx + sx, 0.35, cz)), Vector3(0.05, 0.7, 1.12), timber)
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
		_box_into(st, Transform3D(Basis(), Vector3(-11.1, 0.3 + s * 0.45, 1.6)), Vector3(0.38, 0.03, 2.8), timber)
	for sz in [0.25, 2.95]:
		_box_into(st, Transform3D(Basis(), Vector3(-11.1, 0.85, sz)), Vector3(0.38, 1.7, 0.04), timber)
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), MeshLib.vc(0.85)))
	add_child(MeshLib.mi(MeshLib.agree_winding(spuds.commit()), MeshLib.vc(0.8)))
	var jars := SurfaceTool.new()
	jars.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in 4:
		var z := 0.45
		while z < 2.8:
			if r.randf() < 0.75:
				var fill: Color = [Color(0.5, 0.12, 0.08), Color(0.62, 0.42, 0.08), Color(0.3, 0.35, 0.1), Color(0.4, 0.1, 0.25)][r.randi() % 4]
				var c := Vector3(-11.1 + r.randf_range(-0.05, 0.05), 0.32 + s * 0.45, z)
				MeshLib.tube_into(jars, [c, c + Vector3(0, 0.15, 0)], 0.05, 0.05, fill.darkened(0.3), 10)
				MeshLib.tube_into(jars, [c + Vector3(0, 0.15, 0), c + Vector3(0, 0.18, 0)], 0.04, 0.04, Color(0.55, 0.5, 0.42), 10)
			z += 0.14
	add_child(MeshLib.mi(MeshLib.agree_winding(jars.commit()), MeshLib.vc(0.25, 0.1)))
	MeshLib.static_box(self, Vector3(0.45, 1.8, 2.9), Vector3(-11.1, 0.9, 1.6))
	# a couple of loose crates and a sack
	for c in [[Vector2(-5.2, -0.6), 0.3], [Vector2(-4.6, -0.9), 1.1], [Vector2(-8.0, 0.0), 0.7]]:
		var p: Vector2 = c[0]
		var crate := MeshLib.box(Vector3(0.55, 0.38, 0.4), MeshLib.std(Color(0.42, 0.33, 0.22), 0.9), Vector3(p.x, 0.19, p.y), Vector3(0, c[1], 0))
		add_child(crate)
		MeshLib.static_box(self, Vector3(0.55, 0.4, 0.4), Vector3(p.x, 0.2, p.y), c[1])
		solid_box(p, Vector2(0.3, 0.22), c[1])
	var sack := MeshLib.sphere(0.3, MeshLib.std(Color(0.5, 0.42, 0.3), 0.95), Vector3(-9.6, 0.2, -0.8), 10)
	sack.scale = Vector3(1.0, 0.7, 0.8)
	add_child(sack)

## A stone trough fed by a spring through an iron pipe; it overflows along a runnel to a drain.
func _spring() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.55, 0.53, 0.48, 0.4)
	var c := Vector3(SPRING.x, 0.0, SPRING.y)
	_box_into(st, Transform3D(Basis(), c + Vector3(0, 0.03, 0)), Vector3(1.5, 0.06, 0.7), stone)
	for sx in [-1.0, 1.0]:
		_box_into(st, Transform3D(Basis(), c + Vector3(sx * 0.7, 0.3, 0)), Vector3(0.1, 0.6, 0.7), stone)
	for sz in [-1.0, 1.0]:
		_box_into(st, Transform3D(Basis(), c + Vector3(0, 0.3, sz * 0.3)), Vector3(1.5, 0.6, 0.1), stone)
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), _rubble))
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
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var timber := Color(0.2, 0.15, 0.1)
	var z := -15.0
	while z > -24.8:
		var top := ceil_h(0.0, z) - 0.05
		for sx in [-0.72, 0.72]:
			_box_into(st, Transform3D(Basis(Vector3(0, 0, 1), sx * 0.06), Vector3(sx, top * 0.5, z)), Vector3(0.12, top, 0.12), timber)
		_box_into(st, Transform3D(Basis(), Vector3(0, top - 0.06, z)), Vector3(1.7, 0.12, 0.14), timber)
		z -= 1.9
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), MeshLib.vc(0.92)))
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var rocks: Array = []
	for i in 14:
		var p := Vector3(r.randf_range(0.0, 0.7) * (1.0 if i % 2 == 0 else -1.0), 0.0, r.randf_range(-19.8, -18.2))
		var s := r.randf_range(0.12, 0.3)
		rocks.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, ground_y(p.x, p.z) + s * 0.25, p.z)))
	_scatter(_bare(MeshLib.rock_mesh(1)), _rubble, rocks, [], 12.0, 30.0, true)
	MeshLib.static_box(self, Vector3(0.6, 0.5, 1.4), Vector3(0.55, 0.25, -19.0))
	solid_box(Vector2(0.55, -19.0), Vector2(0.3, 0.7))

## The cave: boulders, roots that found their way down through the roof, a black pool.
func _cave() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 8
	var rocks: Array = []
	for i in 900:
		var x := r.randf_range(CAVE_C.x - CAVE_R.x - 1.0, CAVE_C.x + CAVE_R.x + 1.0)
		var z := r.randf_range(CAVE_C.y - CAVE_R.y - 1.0, CAVE_C.y + CAVE_R.y + 1.0)
		var f := _f(x, z)
		if f > 0.2 or f < -1.6 or water_depth(x, z) > 0.05 or not _free_spot(Vector2(x, z), 0.8):
			continue
		var s := r.randf_range(0.3, 0.8)
		_block(Vector2(x, z), s * 0.7)
		rocks.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * 1.1, s)), Vector3(x, ground_y(x, z) - s * 0.06, z)))
		if f < -0.25:
			MeshLib.static_cyl(self, s * 0.5, 1.0, Vector3(x, ground_y(x, z) + 0.3, z))
			solid_circle(Vector2(x, z), s * 0.5)
			_habitat.append([Vector2(x, z), s + 0.6, 1.3])
		if rocks.size() >= 44:
			break
	# and a few big ones fallen out of the roof long ago, out in the open
	var big := 0
	for i in 400:
		var x := r.randf_range(CAVE_C.x - CAVE_R.x, CAVE_C.x + CAVE_R.x)
		var z := r.randf_range(CAVE_C.y - CAVE_R.y, -26.5)
		if _f(x, z) > -2.0 or water_depth(x, z) > 0.0 or not _free_spot(Vector2(x, z), 1.7):
			continue
		var s := r.randf_range(0.9, 1.4)
		_block(Vector2(x, z), s * 0.6)
		rocks.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * 1.5, s * 0.9)), Vector3(x, ground_y(x, z) + s * 0.05, z)))
		MeshLib.static_cyl(self, s * 0.42, 1.4, Vector3(x, ground_y(x, z) + 0.5, z))
		solid_circle(Vector2(x, z), s * 0.45)
		_habitat.append([Vector2(x, z), s + 0.5, 1.5])
		big += 1
		if big >= 5:
			break
	for v in 3:
		var part: Array = []
		for i in rocks.size():
			if i % 3 == v:
				part.append(rocks[i])
		_scatter(_bare(MeshLib.rock_mesh(v)), _rock, part, [], 12.0, 40.0, true)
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
	# roots hanging from the roof
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 40:
		var x := r.randf_range(CAVE_C.x - CAVE_R.x * 0.8, CAVE_C.x + CAVE_R.x * 0.8)
		var z := r.randf_range(CAVE_C.y - CAVE_R.y * 0.8, CAVE_C.y + CAVE_R.y * 0.8)
		if _f(x, z) > -0.4:
			continue
		var top := ceil_h(x, z) + 0.1
		var length := r.randf_range(0.4, 1.2)
		var pts: Array = []
		for k in 5:
			var u := float(k) / 4.0
			pts.append(Vector3(x + sin(u * 3.0 + i) * 0.08, top - length * u, z + cos(u * 2.0 + i) * 0.08))
		MeshLib.tube_into(st, pts, 0.03, 0.004, Color(0.32, 0.24, 0.16), 5)
		for b in 2:
			var bp: Vector3 = pts[1 + b]
			MeshLib.tube_into(st, [bp, bp + Vector3(r.randf_range(-0.25, 0.25), -r.randf_range(0.2, 0.5), r.randf_range(-0.25, 0.25))], 0.012, 0.003, Color(0.36, 0.28, 0.18), 4)
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), MeshLib.vc(0.9), Vector3.ZERO, Vector3.ZERO, false))
	# the pool
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/water.gdshader")
	wm.set_shader_parameter("flow", 0.0)
	water_mats.append(wm)
	var disc := CylinderMesh.new()
	disc.top_radius = 2.7
	disc.bottom_radius = 2.7
	disc.height = 0.002
	disc.radial_segments = 32
	add_child(MeshLib.mi(disc, wm, Vector3(POOL.x, POOL_Y, POOL.y), Vector3.ZERO, false))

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
		var c := Color(0.3, 0.29, 0.27).lerp(Color(0.44, 0.42, 0.39), v)
		c.a = 0.05
		cols[i] = c
	arr[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out

## The buyer's two storm lanterns down the gallery, and the moon down the steps.
func _lights() -> void:
	for p in [Vector3(-0.3, 1.55, 2.0), Vector3(0.0, 1.45, -13.0)]:
		var lamp := Node3D.new()
		lamp.position = p
		add_child(lamp)
		lamp.add_child(MeshLib.cyl(0.07, 0.08, 0.2, MeshLib.std(Color(0.95, 0.8, 0.5), 0.3, 0.0, Color(1.0, 0.7, 0.35), 3.0), Vector3.ZERO, Vector3.ZERO, 10))
		lamp.add_child(MeshLib.cyl(0.09, 0.09, 0.03, MeshLib.std(Color(0.6, 0.12, 0.1), 0.5, 0.4), Vector3(0, 0.12, 0), Vector3.ZERO, 10))
		lamp.add_child(MeshLib.cyl(0.005, 0.005, 0.3, MeshLib.std(Color(0.2, 0.2, 0.2), 0.5, 0.6), Vector3(0, 0.27, 0)))
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.42)
		l.light_energy = 0.9
		l.omni_range = 6.0
		l.omni_attenuation = 1.6
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = 0.6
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
