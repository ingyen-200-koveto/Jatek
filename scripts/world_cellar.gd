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
	[Rect2(-4.6, 7.5, 9.2, 5.6), 1.85, 0.75, true],      # the landing at the foot of the steps
	[Rect2(-2.4, -14.0, 4.8, 21.6), 1.75, 1.05, false],  # the wine gallery
	[Rect2(-11.5, -1.6, 8.5, 6.8), 1.7, 0.85, true],     # root cellar, west
	[Rect2(3.0, -9.2, 7.6, 9.4), 1.7, 0.9, true],        # spring room, east
	[Rect2(-0.85, -25.8, 1.7, 12.0), 1.55, 0.3, false],  # the tunnel, on into the cave
]
const DOORS := [Rect2(-3.15, 1.0, 0.9, 1.6), Rect2(2.25, -6.1, 0.9, 1.6)]      # dressed stone round them: pince.py
const DOOR_TOP := 1.9
const RIBS := [3.55, -0.15, -3.45, -7.2, -10.7]      # brick ribs under the gallery's vault
const RIB_FOOT := 1.62
const STAIRS := Rect2(-0.95, 13.0, 1.9, 6.5)
const STEP_D := 0.3
const STEP_H := 0.19
const WAY_IN := Vector3(0.0, 0.0, 17.75)      # where one arrives on the steps from above
const HATCH_AT := Vector3(0.0, 3.6, 18.5)     # and the way out over them
const DAMP := 0.65                            # it is always this damp
const OUT_K := 0.6                            # and so many of the usual snails are out
const CAVE_C := Vector2(-1.0, -28.6)
const CAVE_R := Vector2(9.0, 6.0)
const POOL := Vector2(3.2, -30.2)
const POOL_Y := -0.3
const SPRING := Vector2(7.2, -8.75)     # the trough under it; the water comes out of the back wall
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
var _laid: ShaderMaterial               # bricks laid round a curve: vaults and arches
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
	damp_min = DAMP
	water_y = POOL_Y
	snail_k = 0.35
	if not own_air:
		interactables.append({"id": "pince:fel", "pos": HATCH_AT, "r": 1.0, "prompt": "use_hatch_up"})
	light_k = 0.0
	fog_k = 1.0
	amb = {"rain": 0.06, "frogs": 0.0, "crickets": 0.0}
	rare = [[Snail.Species.GLASS, 0.02], [Snail.Species.ALBINO, 0.003]]
	lineup_pos = [Vector3(-2.2, 0, 9.4), Vector3(-1.2, 0, 8.9), Vector3(-0.1, 0, 9.1), Vector3(0.9, 0, 9.7)]
	cam_views = {"team": [Vector3(-0.6, 1.3, 12.4), Vector3(-0.8, 0.9, 9.0)]}
	mud_spots = [[Vector2(6.4, -6.5), Vector2(1.6, 1.0), 0.3], [Vector2(-2.0, -27.5), Vector2(2.2, 1.4), 0.8]]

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
	var d := _rooms_d(x, z)
	for r in DOORS:
		d = minf(d, _rect_d(Vector2(x, z), r))
	return d

## The same as if the doorways were still walled up.
func _rooms_d(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := minf(_cave_d(p), _rect_d(p, STAIRS))
	for r in ROOMS:
		d = minf(d, _rect_d(p, r[0]))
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

## How high the roof is over a point: barrel vaults over the rooms, low in the doorways, a slope over
## the steps and a low, lumpy dome over the cave.
func ceil_h(x: float, z: float) -> float:
	var p := Vector2(x, z)
	# in a doorway, between two rooms
	for r in DOORS:
		if _rect_d(p, r) <= 0.0 and _rooms_d(x, z) > 0.02:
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
	# under the sills of the doorways
	for r: Rect2 in DOORS:
		h = lerpf(h, minf(h, -0.02), smoothstep(0.14, -0.02, _rect_d(Vector2(x, z), r.grow_individual(-0.10, 0.0, -0.10, 0.0))))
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

## On the steps feet stand on the treads, in a doorway on its sill.
func floor_y(x: float, z: float) -> float:
	var g := ground_y(x, z)
	for r: Rect2 in DOORS:
		if absf(x - r.get_center().x) < 0.37 and absf(z - r.get_center().y) < 0.79:
			return maxf(g, 0.013)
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

func set_time(k: float) -> void:
	_time_k = clampf(k, 0.0, 1.0)
	if own_air:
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
	if own_air:
		RenderingServer.global_shader_parameter_set("rain_amount", DAMP)
	_wind_to = 0.0
	set_time(_time_k)

func set_season_night(n: int) -> void:
	_night_n = n

## Trails and squashed ones, but neither rain nor fireflies.
func _effects() -> void:
	super()
	for n in [rain_fx, fireflies]:
		(n as Node).free()
	rain_fx = null
	fireflies = null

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
	_laid = _brick.duplicate()
	_laid.set_shader_parameter("laid", 1.0)
	_laid.set_shader_parameter("bond", 0.0)
	# the cave: the stone the cellar was dug into
	_rock = MeshLib.own_shader_mat("res://shaders/barlang.gdshader")
	_rock.set_shader_parameter("ko_col", load("res://assets/textures/ko_col.png"))
	_rock.set_shader_parameter("ko_nrm", load("res://assets/textures/ko_nrm.png"))
	_block(Vector2(scale_pos.x, scale_pos.z), 2.0)
	_block(Vector2(spawn.x, spawn.z), 1.2)
	_shell()
	_vaults()
	_doorways()
	_steps()
	_barrels()
	_root_cellar()
	_spring()
	_tunnel()
	_block(LAST, 1.3)
	_cave()
	_last_page()
	_lights()

## Walls, traced round the rooms, and their collision.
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
			fv[j * (nx + 1) + i] = _rooms_d(x0 + i * g, z0 + j * g)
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
				if (v[e] < 0.0) != (v[(e + 1) % 4] < 0.0):
					pts.append(_wall_on(p[e], p[(e + 1) % 4]))
			var segs: Array = []
			for k in range(0, pts.size() - 1, 2):
				var c = _corner(pts[k], pts[k + 1], p[0], g)
				if c is Vector2:
					segs.append_array([[pts[k], c], [c, pts[k + 1]]])
				else:
					segs.append([pts[k], pts[k + 1]])
			var pieces: Array = []
			for s in segs:
				if (s[0] as Vector2).distance_to(s[1]) > 0.0005:
					pieces.append_array(_past_doors(s[0], s[1]))
			for s in pieces:
				var a2: Vector2 = s[0]
				var b2: Vector2 = s[1]
				var m := (a2 + b2) * 0.5
				var nrm := _wall_n(m)
				var rock := _is_rock(m)
				var st: SurfaceTool = walls[1 if rock else 0]
				var col := Color(0.50, 0.285, 0.195)
				# green slime where water seeps: by the spring and in the cave
				var wet := smoothstep(4.5, 2.0, m.distance_to(SPRING)) + (0.35 if rock else 0.0)
				var q := [_wall_pt(a2, 0.0), _wall_pt(b2, 0.0), _wall_pt(b2, 1.0), _wall_pt(a2, 1.0)]
				if s[2]:
					# over a doorway: from behind the stones of its arch
					q[0].y = _over_door(a2)
					q[1].y = _over_door(b2)
				for k in [0, 1, 2, 0, 2, 3]:
					var c := col
					c.a = wet * clampf(1.0 - ((q[k] as Vector3).y) / 1.2, 0.0, 1.0)
					st.set_color(c)
					st.set_normal(nrm)
					st.add_vertex(q[k])
				if s[2]:
					continue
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
	body.add_to_group("ground")
	cs.shape = coll
	body.add_child(cs)
	add_child(body)
	# the open hatch at the top of the steps: the night sky, just
	var top := _stair_y(STAIRS.end.y - 0.2) + 2.3
	var sky := MeshLib.box(Vector3(1.8, 0.02, 1.1), MeshLib.std(Color(0, 0, 0), 1.0, 0.0, Color(0.1, 0.14, 0.26), 0.6), Vector3(0, top, STAIRS.end.y - 0.55))
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)

## Where the wall crosses the line from a to b (one of them in a room, the other not).
func _wall_on(a: Vector2, b: Vector2) -> Vector2:
	var in_a := _rooms_d(a.x, a.y) < 0.0
	for i in 14:
		var m := (a + b) * 0.5
		if (_rooms_d(m.x, m.y) < 0.0) == in_a:
			a = m
		else:
			b = m
	return (a + b) * 0.5

## The corner of the room between two places on its walls, if there is one in this square of the grid.
func _corner(a: Vector2, b: Vector2, at: Vector2, g: float) -> Variant:
	var na := _wall_n(a, 0.006)
	var nb := _wall_n(b, 0.006)
	if na.dot(nb) > 0.85:
		return null
	var da := Vector2(-na.z, na.x)
	var db := Vector2(-nb.z, nb.x)
	var c = Geometry2D.line_intersects_line(a, da, b, db)
	if c is Vector2 and Rect2(at, Vector2(g, g)).grow(0.02).has_point(c):
		return c
	return null

## A stretch of wall, cut where a doorway goes through: [from, to, true for the part over the doorway].
static func _past_doors(a: Vector2, b: Vector2) -> Array:
	for r: Rect2 in DOORS:
		if absf(a.x - b.x) > 0.01 or a.x < r.position.x or a.x > r.end.x or maxf(a.y, b.y) <= r.position.y or minf(a.y, b.y) >= r.end.y:
			continue
		var t0 := clampf((r.position.y - a.y) / (b.y - a.y), 0.0, 1.0)
		var t1 := clampf((r.end.y - a.y) / (b.y - a.y), 0.0, 1.0)
		var out: Array = []
		if minf(t0, t1) > 0.001:
			out.append([a, a.lerp(b, minf(t0, t1)), false])
		out.append([a.lerp(b, minf(t0, t1)), a.lerp(b, maxf(t0, t1)), true])
		if maxf(t0, t1) < 0.999:
			out.append([a.lerp(b, maxf(t0, t1)), b, false])
		return out
	return [[a, b, false]]

## The lower edge of the wall over a doorway: along the middle of its arch (HALF, CROWN and RAD in pince.py).
static func _over_door(p: Vector2) -> float:
	for r: Rect2 in DOORS:
		if p.x > r.position.x and p.x < r.end.x and p.y > r.position.y - 0.01 and p.y < r.end.y + 0.01:
			var u := absf(p.y - r.get_center().y)
			return 0.959 + sqrt(maxf(0.0, 1.064 * 1.064 - u * u))
	return DOOR_TOP

## The brick over your head: a vault over every room, its courses along it; ribs under the long one; an arch
## wherever one roof meets another.
func _vaults() -> void:
	var laid := SurfaceTool.new()
	laid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var level := SurfaceTool.new()
	level.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var rr: Rect2 = ROOMS[i][0]
		if ROOMS[i][3]:
			_vault(laid, ROOMS[i], rr.position.x - 0.03, rr.end.x + 0.03)
		else:
			_vault(laid, ROOMS[i], rr.position.y - 0.03, 7.35)
	# over the steps
	var w := STAIRS.size.x * 0.5 + 0.05
	var rise := STEP_H / STEP_D
	var foot := STAIRS.position.y + 0.4
	var end := STAIRS.end.y - 1.1
	var high := 2.35 + (end - foot) * rise
	var line := [Vector2(13.2, 2.35), Vector2(foot, 2.35), Vector2(end, high)]
	var s := 0.0
	for i in 2:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var d := (b - a).normalized()
		var n := Vector3(0, -d.x, d.y)
		_quad(laid, [Vector3(-w, a.y, a.x), Vector3(w, a.y, a.x), Vector3(w, b.y, b.x), Vector3(-w, b.y, b.x)], [n, n, n, n],
			[Vector2(-w, s), Vector2(w, s), Vector2(w, s + a.distance_to(b)), Vector2(-w, s + a.distance_to(b))], Vector3.RIGHT, Vector3(0, d.y, d.x))
		s += a.distance_to(b)
	var back := Vector3(0, 0, 1)
	_quad(level, [Vector3(-w, high, end), Vector3(w, high, end), Vector3(w, high + 0.9, end), Vector3(-w, high + 0.9, end)], [back, back, back, back])
	# arches
	var long: Callable = _under.bind(ROOMS[1])
	var land := func(_x: float) -> float: return _under(7.5, ROOMS[0])
	_arch(laid, level, 7.15, 7.53, 2.36, 2.36, 1.50, 2.07, true, long, land)
	_arch(laid, level, 13.07, 13.36, 0.91, 0.91, 1.68, 2.06, true, land, func(_x: float) -> float: return 2.35)
	_arch(laid, level, -14.2, -13.97, 1.1, 0.845, 1.55, 1.85, true, Callable(), long)
	for z: float in RIBS:
		_arch(laid, level, z - 0.13, z + 0.13, 2.27, 2.27, RIB_FOOT, 2.67, false, long, long)
		for side: float in [-1.0, 1.0]:
			var stone := Gear.part("pince_gyam", Vector3(side * 2.4, RIB_FOOT, z), Gear.PINCE)
			stone.rotation.y = 0.0 if side < 0.0 else PI
			add_child(stone)
	var m := MeshLib.agree_winding(laid.commit())
	add_child(MeshLib.mi(m, _laid, Vector3.ZERO, Vector3.ZERO, false))
	add_child(MeshLib.mi(MeshLib.agree_winding(level.commit()), _brick, Vector3.ZERO, Vector3.ZERO, false))

## The height of a room's vault at a place across it.
static func _under(across: float, room: Array) -> float:
	var rr: Rect2 = room[0]
	var mid := rr.get_center().y if room[3] else rr.get_center().x
	var r := (rr.size.y if room[3] else rr.size.x) * 0.5 + 0.25
	var u := (across - mid) / r
	return float(room[1]) + float(room[2]) * sqrt(maxf(0.0, 1.0 - u * u))

const BRICK_UP := Color(0.47, 0.268, 0.185, 0.0)

## Four corners of brickwork: places, normals and, for courses that follow a curve, texture coordinates with
## the directions they run in.
static func _quad(st: SurfaceTool, p: Array, n: Array, uv := [], du := Vector3.ZERO, dv := Vector3.ZERO) -> void:
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(BRICK_UP)
		st.set_normal(n[k])
		if not uv.is_empty():
			st.set_uv(uv[k])
			st.set_tangent(Plane(du.x, du.y, du.z, 1.0 if (n[k] as Vector3).cross(du).dot(dv) > 0.0 else -1.0))
		st.add_vertex(p[k])

func _vault(st: SurfaceTool, room: Array, from: float, to: float) -> void:
	const N := 30
	var rr: Rect2 = room[0]
	var along_x: bool = room[3]
	var half := (rr.size.y if along_x else rr.size.x) * 0.5
	var mid := rr.get_center().y if along_x else rr.get_center().x
	var r := half + 0.25
	var up: float = room[2]
	var last := asin((half + 0.05) / r)
	var place := func(across: float, y: float, along: float) -> Vector3: return Vector3(along, y, across) if along_x else Vector3(across, y, along)
	var s := 0.0
	for i in N:
		var t := [lerpf(-last, last, float(i) / N), lerpf(-last, last, float(i + 1) / N)]
		var p: Array = []
		var n: Array = []
		for k in 2:
			p.append(Vector2(mid + r * sin(t[k]), float(room[1]) + up * cos(t[k])))
			var q := -Vector2(up * sin(t[k]), r * cos(t[k])).normalized()
			n.append(place.call(q.x, q.y, 0.0))
		var step: float = (p[0] as Vector2).distance_to(p[1])
		var d: Vector2 = ((p[1] as Vector2) - p[0]).normalized()
		_quad(st, [place.call(p[0].x, p[0].y, from), place.call(p[0].x, p[0].y, to), place.call(p[1].x, p[1].y, to), place.call(p[1].x, p[1].y, from)], [n[0], n[0], n[1], n[1]],
			[Vector2(from, s), Vector2(to, s), Vector2(to, s + step), Vector2(from, s + step)], place.call(0.0, 0.0, 1.0), place.call(d.x, d.y, 0.0))
		s += step

## A brick arch across a way that runs along z, from z0 to z1: half its width (that of the whole curve and
## that of the opening), where it springs and its top; legs: with its jambs, down to the floor. Its faces go
## up to the roofs on either side (their heights by x): first a ring of bricks on end, then level courses.
func _arch(laid: SurfaceTool, level: SurfaceTool, z0: float, z1: float, half: float, clear: float, foot: float, crown: float, legs: bool, roof0: Callable, roof1: Callable) -> void:
	const N := 26
	const RING := 0.29
	var last := asin(minf(clear / half, 1.0))
	var up := crown - foot
	var line: Array = []             # place, its normal (into the opening), how far along
	var s := 0.0
	var spring := foot + up * cos(last)
	if legs:
		line.append([Vector2(-clear, -0.1), Vector2(1, 0), 0.0])
		s = spring + 0.1
		line.append([Vector2(-clear, spring), Vector2(1, 0), s])
	for i in N + 1:
		var t := lerpf(-last, last, float(i) / N)
		var p := Vector2(half * sin(t), foot + up * cos(t))
		if i > 0:
			s += p.distance_to(line[-1][0])
		line.append([p, -Vector2(up * sin(t), half * cos(t)).normalized(), s])
	if legs:
		line.append([Vector2(clear, spring), Vector2(-1, 0), s])
		line.append([Vector2(clear, -0.1), Vector2(-1, 0), s + spring + 0.1])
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
			_quad(laid, [Vector3(pa.x, pa.y, z0), Vector3(pa.x, pa.y, z1), Vector3(pb.x, pb.y, z1), Vector3(pb.x, pb.y, z0)], [_flat(na), _flat(na), _flat(nb), _flat(nb)],
				[Vector2(z0, a[2]), Vector2(z1, a[2]), Vector2(z1, b[2]), Vector2(z0, b[2])], Vector3.BACK, along)
		for f in [[z0, -1.0, roof0], [z1, 1.0, roof1]]:
			var roof: Callable = f[2]
			if not roof.is_valid():
				continue
			var z: float = f[0]
			var n := Vector3(0, 0, f[1])
			var qa := _ring_out(pa, na, RING, roof)
			var qb := _ring_out(pb, nb, RING, roof)
			if pa.distance_to(pb) < 0.0005:
				# where a flat arch leaves its jamb: level bricks fill the corner between them
				if qa.distance_to(qb) > 0.002:
					_quad(level, [Vector3(pa.x, pa.y, z), Vector3(qa.x, qa.y, z), Vector3(qb.x, qb.y, z), Vector3(pb.x, pb.y, z)], [n, n, n, n])
				continue
			_quad(laid, [Vector3(pa.x, pa.y, z), Vector3(qa.x, qa.y, z), Vector3(qb.x, qb.y, z), Vector3(pb.x, pb.y, z)], [n, n, n, n],
				[Vector2(0, a[2]), Vector2(pa.distance_to(qa), a[2]), Vector2(pb.distance_to(qb), b[2]), Vector2(0, b[2])], _flat(-(na + nb).normalized()), along)
			# the ring stands out from the wall a little: its outer edge
			var o := _flat(-na)
			var o2 := _flat(-nb)
			_quad(laid, [Vector3(qa.x, qa.y, z), Vector3(qa.x, qa.y, z - 0.05 * f[1]), Vector3(qb.x, qb.y, z - 0.05 * f[1]), Vector3(qb.x, qb.y, z)], [o, o, o2, o2],
				[Vector2(0, a[2]), Vector2(0.05, a[2]), Vector2(0.05, b[2]), Vector2(0, b[2])], Vector3(0, 0, -f[1]), along)
			if absf(qa.x - qb.x) > 0.001 and pa.y > spring - 0.01 and pb.y > spring - 0.01:
				var ta: float = roof.call(qa.x) + 0.03
				var tb: float = roof.call(qb.x) + 0.03
				if maxf(ta - qa.y, tb - qb.y) > 0.004:
					var back := z - 0.03 * float(f[1])
					_quad(level, [Vector3(qa.x, qa.y, back), Vector3(qb.x, qb.y, back), Vector3(qb.x, maxf(tb, qb.y), back), Vector3(qa.x, maxf(ta, qa.y), back)], [n, n, n, n])

static func _flat(v: Vector2) -> Vector3:
	return Vector3(v.x, v.y, 0.0)

## The outer end of an arch's brick: `deep` out from p, or where it meets the roof.
static func _ring_out(p: Vector2, n: Vector2, deep: float, roof: Callable) -> Vector2:
	var q := p - n * deep
	if q.y <= float(roof.call(q.x)) + 0.03:
		return q
	var a := 0.0
	var b := deep
	for i in 14:
		var m := (a + b) * 0.5
		q = p - n * m
		if q.y <= float(roof.call(q.x)) + 0.03:
			a = m
		else:
			b = m
	return p - n * a

## Dressed stone round the two doorways, and their leaves of open laths, long since left standing open.
func _doorways() -> void:
	const AJAR := [[2.62, 2.05], [2.16, 2.55]]
	for i in DOORS.size():
		var r: Rect2 = DOORS[i]
		var turn := 0.0 if i == 0 else PI       # the leaves are on the side away from the gallery
		var way := Node3D.new()
		way.position = Vector3(r.get_center().x, 0.0, r.get_center().y)
		way.rotation.y = turn
		add_child(way)
		way.add_child(Gear.part("pince_kapu", Vector3.ZERO, Gear.PINCE))
		for k in 2:
			var side := -1.0 if k == 0 else 1.0
			var leaf := Gear.part("pince_szarny_b" if k == 0 else "pince_szarny_j", Vector3(-0.361, 0.0, side * 0.805), Gear.PINCE)
			leaf.rotation.y = side * float(AJAR[i][k])
			way.add_child(leaf)
			var mid := way.transform * (leaf.transform * Vector3(-0.02, 0.9, -side * 0.38))
			solid_box(Vector2(mid.x, mid.z), Vector2(0.05, 0.38), turn + leaf.rotation.y)
			MeshLib.static_box(self, Vector3(0.08, 1.8, 0.76), mid, turn + leaf.rotation.y)
			# the jambs
			MeshLib.static_box(self, Vector3(0.68, 2.0, 0.26), Vector3(way.position.x, 0.95, way.position.z + side * 0.90))

## Which way a wall faces (into the room) at a point on it.
func _wall_n(p: Vector2, e := 0.05) -> Vector3:
	var grad := Vector2(_rooms_d(p.x + e, p.y) - _rooms_d(p.x - e, p.y), _rooms_d(p.x, p.y + e) - _rooms_d(p.x, p.y - e))
	return Vector3(-grad.x, 0, -grad.y).normalized()

## A point on a wall at height fraction t (0 under the floor, 1 at the roof).
func _wall_pt(p: Vector2, t: float) -> Vector3:
	return Vector3(p.x, lerpf(-0.3, ceil_h(p.x, p.y) + 0.08, t), p.y)

## Adds a box (centre and axes in xf) to a merged mesh.
static func _box_into(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	WorldSwamp._box_into(st, xf, size, col)

## Worn stone steps up to the hatch.
func _steps() -> void:
	var at: Array = [[], [], []]
	var z := STAIRS.position.y + 0.4
	var k := 1
	while z < STAIRS.end.y - 0.01:
		at[(k * 2 + k / 3) % 3].append(Transform3D(Basis(), Vector3(0, k * STEP_H, z)))
		z += STEP_D
		k += 1
	for i in 3:
		_scatter(Gear.mesh_of("pince_fok%d" % (i + 1), Gear.PINCE), null, at[i], [], 40.0, 40.0, true)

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

## Old casks on their beams down both walls of the gallery, a bottle rack at the end.
func _barrels() -> void:
	const CASK := [0.6, 0.514]               # how high its middle lies, how far from there its head is
	var xf: Array = [[], [], []]
	var beds: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var timber := Color(0.110, 0.078, 0.052)
	var font := load("res://assets/fonts/Nunito.ttf")
	for side: float in [-1.0, 1.0]:
		var z := 5.6
		var k := 0
		while z > -12.5:
			if not (side < 0.0 and z > 0.4 and z < 3.4) and not (side > 0.0 and z > -6.8 and z < -3.6):
				# its head to the way through; every fourth or so has a tap
				var at := Vector3(side * 1.87, CASK[0], z)
				var turn := Basis(Vector3.UP, (PI if side > 0.0 else 0.0) + r.randf_range(-0.03, 0.03))
				var kind: int = 2 if (k * 7 + (3 if side > 0.0 else 0)) % 9 < 2 else r.randi() % 2
				var roll := 0.0 if kind == 2 else r.randf_range(-0.35, 0.35)
				xf[kind].append(Transform3D(turn * Basis(Vector3.RIGHT, roll), at))
				beds.append(Transform3D(turn, Vector3(at.x, 0.0, z)))
				MeshLib.static_box(self, Vector3(1.12, 1.0, 0.9), Vector3(at.x, 0.5, z))
				solid_box(Vector2(at.x, z), Vector2(0.58, 0.45))
				_habitat.append([Vector2(side * 1.15, z), 0.6, 1.0])
				# chalk marks on a few of them
				if r.randf() < 0.35:
					var l := Label3D.new()
					l.text = ["1971", "'83", "VÖRÖS", "III", "1968", "OLASZ"][r.randi() % 6]
					l.font = font
					l.font_size = 40
					l.pixel_size = 0.0028
					l.modulate = Color(0.85, 0.84, 0.8, 0.85)
					l.outline_size = 0
					l.position = at + turn * Vector3(CASK[1], 0.05, 0.0)
					l.basis = turn * Basis(Vector3.UP, PI / 2) * Basis(Vector3.BACK, r.randf_range(-0.15, 0.15))
					l.double_sided = false
					add_child(l)
			z -= 1.0
			k += 1
	for i in 3:
		_scatter(Gear.mesh_of("pince_hordo%d" % (i + 1), Gear.PINCE), null, xf[i], [], 12.0, 40.0, true)
	_scatter(Gear.mesh_of("pince_bak", Gear.PINCE), null, beds, [], 12.0, 40.0, true)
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
	for i in 3:
		var at := Vector2(-10.2 + i * 1.9, 4.5)
		var bin := _on_floor("pince_krumpli", at, PI + [0.02, -0.015, 0.03][i])
		MeshLib.static_box(self, Vector3(1.66, 0.8, 1.15), bin.position + Vector3(0, 0.38, 0))
		solid_box(at, Vector2(0.83, 0.57))
		_habitat.append([at - Vector2(0, 0.9), 0.7, 1.6])
	# preserves against the west wall
	_on_floor("pince_polc", Vector2(-11.27, 1.6), PI / 2)
	_on_floor("pince_polc_uveg", Vector2(-11.27, 1.6), PI / 2).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	MeshLib.static_box(self, Vector3(0.45, 1.8, 2.9), Vector3(-11.27, 0.9, 1.6))
	solid_box(Vector2(-11.27, 1.6), Vector2(0.24, 1.45))
	for c in [[Vector2(-10.9, 3.42), 0.4], [Vector2(-10.95, -0.28), 1.9]]:
		var jug := Gear.part("demizson", Vector3(c[0].x, ground_y(c[0].x, c[0].y), c[0].y), Gear.HEGY)
		jug.rotation.y = c[1]
		add_child(jug)
		MeshLib.static_cyl(self, 0.18, 0.5, jug.position + Vector3(0, 0.25, 0))
		solid_circle(c[0], 0.19)
	# a couple of loose crates, and two sacks nobody carried up again
	for c in [[Vector2(-5.2, -0.6), 0.3], [Vector2(-4.6, -0.9), 1.1], [Vector2(-8.0, 0.0), 0.7]]:
		var p: Vector2 = c[0]
		var crate := Gear.part("lada", Vector3(p.x, ground_y(p.x, p.y), p.y), Gear.KIS)
		crate.rotation.y = c[1]
		add_child(crate)
		MeshLib.static_box(self, Vector3(0.62, 0.36, 0.42), Vector3(p.x, 0.18, p.y), c[1])
		solid_box(p, Vector2(0.32, 0.22), c[1])
	for c in [["pince_zsak1", Vector2(-9.6, -1.10), 0.4], ["pince_zsak2", Vector2(-9.0, -1.02), 2.1], ["pince_zsak1", Vector2(-10.12, -0.98), 3.6]]:
		var p: Vector2 = c[1]
		_on_floor(c[0], p, c[2])
		MeshLib.static_cyl(self, 0.24, 0.6, Vector3(p.x, 0.3, p.y))
		solid_circle(p, 0.26)

## One of the cellar's own things, on the floor.
func _on_floor(part: String, at: Vector2, yaw := 0.0) -> MeshInstance3D:
	var m := Gear.part(part, Vector3(at.x, ground_y(at.x, at.y), at.y), Gear.PINCE)
	m.rotation.y = yaw
	add_child(m)
	return m

## The spring: out of the mouth of a stone snail on the back wall into a trough; what the trough cannot hold
## runs along a groove in the floor to a drain.
func _spring() -> void:
	const LIP := Vector3(0.214, 0.905, 0.150)        # as in pince_butor.py: x from the middle, z from the wall
	const WATER := 0.532
	var wall := Vector3(SPRING.x, 0.0, -9.2)
	var stone := Gear.part("pince_forras", wall, Gear.PINCE)
	add_child(stone)
	_on_floor("pince_racs", SPRING + Vector2(2.62, 0.0)).position.y -= 0.004
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/water.gdshader")
	wm.set_shader_parameter("flow", 0.0)
	water_mats.append(wm)
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.27, 0.46)
	add_child(MeshLib.mi(plane, wm, Vector3(SPRING.x, WATER, SPRING.y), Vector3.ZERO, false))
	# the stream, and where it runs over the edge
	var fall := SurfaceTool.new()
	fall.begin(Mesh.PRIMITIVE_TRIANGLES)
	_pour(fall, wall + LIP + Vector3(0, 0.055, -0.045), Vector3(-0.02, 0, 0.42), WATER - 0.01, 0.017, 0.0095)
	_pour(fall, wall + Vector3(0.52, WATER + 0.004, 0.775), Vector3(0, 0, 0.16), 0.02, 0.011, 0.006)
	var wet := ShaderMaterial.new()
	wet.shader = load("res://shaders/csorgo.gdshader")
	add_child(MeshLib.mi(fall.commit(), wet, Vector3.ZERO, Vector3.ZERO, false))
	var snd := AudioStreamPlayer3D.new()
	snd.stream = load("res://assets/sounds/csorgo_loop.wav")
	snd.unit_size = 2.2
	snd.max_distance = 16.0
	snd.volume_db = -6.0
	snd.autoplay = true
	snd.position = wall + Vector3(0.2, 0.6, 0.4)
	add_child(snd)
	MeshLib.static_box(self, Vector3(1.55, 0.6, 0.85), Vector3(SPRING.x, 0.3, -9.2 + 0.42))
	MeshLib.static_box(self, Vector3(1.06, 1.5, 0.16), Vector3(SPRING.x, 0.75, -9.2 + 0.07))
	solid_box(Vector2(SPRING.x, -8.80), Vector2(0.79, 0.42))
	_habitat.append([SPRING + Vector2(0, 0.95), 1.2, 2.2])
	_habitat.append([SPRING + Vector2(1.8, 0.2), 1.0, 1.8])

## Water falling from `from` with the speed `v` down to the height `to`, r0 thick at first, r1 at last.
static func _pour(st: SurfaceTool, from: Vector3, v: Vector3, to: float, r0: float, r1: float) -> void:
	const N := 14
	const SEG := 8
	var long := sqrt(maxf(0.0, 2.0 * (from.y - to) / 9.81))
	var rows: Array = []
	var down := 0.0
	var last := from
	for i in N + 1:
		var t := long * float(i) / N
		var c := from + v * t + Vector3(0, -4.905 * t * t, 0)
		down += c.distance_to(last)
		last = c
		var row: Array = []
		for k in SEG + 1:
			var a := TAU * k / SEG
			var n := Vector3(cos(a), 0, sin(a))
			row.append([c + n * lerpf(r0, r1, sqrt(float(i) / N)), n, Vector2(float(k) / SEG, down)])
		rows.append(row)
	for i in N:
		for k in SEG:
			for q in [rows[i][k], rows[i + 1][k], rows[i + 1][k + 1], rows[i][k], rows[i + 1][k + 1], rows[i][k + 1]]:
				st.set_normal(q[1])
				st.set_uv(q[2])
				st.add_vertex(q[0])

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
	for part in ["barlang_szikla", "barlang_cseppko"]:
		var m := Gear.part(part, Vector3.ZERO, Gear.BARLANG)
		m.material_override = _rock
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(m)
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
