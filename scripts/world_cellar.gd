class_name WorldCellar
extends World
## Titkos pince: what lies under the hatch in the forester's house. Worn steps come down into a vaulted
## landing where the buyer has set up his table and work light. From there a long wine gallery of old barrels
## runs south, with a root cellar off one side and a spring room off the other. Behind the root cellar lie the
## great casks in their two naves; behind the spring room a cistern on nine columns, and a room with a still
## that nobody was supposed to find. A narrow way lined with bottles leads round the whole west side, and at the
## far end everything comes out in the rock: a cave full of dripstone, and another one with a lake
## (assets/props/barlang.glb, made by tools/blender/barlang_shape.py). One can walk round and round down here.
## No rain and hardly any moon: only the headlamps, the buyer's lamp and the lanterns he hung up so nobody
## gets lost. It is always damp, and the glass snails that live in cellars come out.
##
## The plan is in cellar_plan.gd, the brickwork in cellar_brick.gd, what stands in the further rooms in
## cellar_rooms.gd; here is the rest: the air, the floor, the first rooms and the caves.

const STAIRS := CellarPlan.STAIRS
const STEP_D := CellarPlan.STEP_D
const STEP_H := CellarPlan.STEP_H
const WAY_IN := Vector3(0.0, 0.0, 17.75)      # where one arrives on the steps from above
const HATCH_AT := Vector3(0.0, 3.6, 18.5)     # and the way out over them
const DAMP := 0.65                            # it is always this damp
const OUT_K := 0.6                            # and so many of the usual snails are out
const SPRING := Vector2(7.2, -8.75)     # the trough under it; the water comes out of the back wall
const LAST := Vector2(-6.1, -31.2)      # the far end of the cave, where the last of the torn pages is
const CHIMNEY := Vector3(-5.05, 4.95, -32.42)
const CHIMNEY2 := Vector3(24.46, 4.60, -33.95)   # and the one over the lake
## Where the water has turned to stone on its way down a wall: from (x, z), so many metres along x.
const FROZEN := [[Vector2(-2.15, -34.45), 2.9], [Vector2(21.0, -39.0), 3.2]]
## Render layers of the masonry: a lantern lights its own rooms, not what is behind their walls.
const ZONES := {"a": 1 << 11, "b": 1 << 12, "c": 1 << 13, "d": 1 << 14, "e": 1 << 15, "f": 1 << 16}
const GLOW := 1 << 17                  # the lanterns themselves
const ZONE_OF := {
	CellarPlan.LANDING: "a", CellarPlan.GALLERY: "a", CellarPlan.ROOTS: "b", CellarPlan.SPRING: "c", CellarPlan.CASKS: "d", CellarPlan.CASKS2: "d",
	CellarPlan.STILL: "c", CellarPlan.CISTERN: "f", CellarPlan.DRAIN: "f",
}

var plan: CellarPlan
var brick: CellarBrick
var _brick: ShaderMaterial
var _laid: ShaderMaterial               # bricks laid round a curve: vaults and arches
var _rock: ShaderMaterial

func _layout() -> void:
	plan = CellarPlan.new(_noise, _noise2)
	plan.measure(Rect2(-17.0, -43.0, 50.0, 66.0))
	play = Rect2(-15.0, -41.0, 47.0, 61.0)
	inner = plan.area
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
	water_y = CellarPlan.POOL_Y
	snail_k = 0.35
	shroom_n = 30
	if not own_air:
		interactables.append({"id": "pince:fel", "pos": HATCH_AT, "r": 1.0, "prompt": "use_hatch_up"})
	light_k = 0.0
	fog_k = 1.0
	amb = {"rain": 0.06, "frogs": 0.0, "crickets": 0.0}
	rare = [[Snail.Species.GLASS, 0.02], [Snail.Species.ALBINO, 0.003]]
	lineup_pos = [Vector3(-2.2, 0, 9.4), Vector3(-1.2, 0, 8.9), Vector3(-0.1, 0, 9.1), Vector3(0.9, 0, 9.7), Vector3(1.7, 0, 10.4)]
	cam_views = {"team": [Vector3(-0.6, 1.3, 12.4), Vector3(-0.8, 0.9, 9.0)]}
	mud_spots = [[Vector2(6.4, -6.5), Vector2(1.6, 1.0), 0.3], [Vector2(-2.0, -27.5), Vector2(2.2, 1.4), 0.8], [Vector2(15.6, -28.6), Vector2(1.8, 1.3), 0.7]]

# --- the shape of the rooms ---------------------------------------------------------------------

func walkable(x: float, z: float) -> bool:
	return plan.at(x, z) < -0.2

## Nothing crawls in the pools, nor down the steps of the cistern.
func snail_ok(x: float, z: float) -> bool:
	return super(x, z) and not CellarPlan.BASIN.grow(0.12).has_point(Vector2(x, z)) and water_depth(x, z) < 0.01

## (packed earth and paving are as good to them as any other floor down here)
func snail_ground(m: Array) -> bool:
	return float(m[4]) <= 0.55

func water_depth(x: float, z: float) -> float:
	return CellarPlan.water(x, z, floor_y(x, z))

func ceil_h(x: float, z: float) -> float:
	return CellarPlan.roof(x, z, 0.1)

func _height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if CellarPlan.BASIN.grow(0.01).has_point(p):
		return -0.6                            # out of the way under the steps of the cistern
	var h := plan.height(x, z)
	# a shallow runnel from the spring trough to a drain
	var sp := p - SPRING
	h -= 0.05 * exp(-pow(sp.y / 0.25, 2.0)) * smoothstep(0.6, 1.2, sp.x) * (1.0 - smoothstep(2.4, 2.9, sp.x))
	# under the sills of the doorways
	for q: Array in CellarPlan.DOORS:
		if q[2] < 2:
			var r: Rect2 = q[0]
			h = lerpf(h, minf(h, -0.02), smoothstep(0.14, -0.02, CellarPlan.rect_d(p, r.grow_individual(-0.10, 0.0, -0.10, 0.0) if q[1] == 0 else r.grow_individual(0.0, -0.10, 0.0, -0.10))))
	return h

func _mix(x: float, z: float) -> Array:
	var p := Vector2(x, z)
	if CellarPlan.BASIN.has_point(p):
		return [0.0, 0.0, 0.0, 1.0, 0.0]
	var n := _noise2.get_noise_2d(x * 2.3, z * 2.3)
	var mud := 0.55 + 0.3 * smoothstep(0.2, 0.7, n)
	var road := 0.45
	var leaves := 0.0
	var puddle := 0.0
	# leaves blown down the steps
	leaves = smoothstep(9.5, 13.0, z) * smoothstep(-5.5, -4.5, x) * 0.6 * smoothstep(-0.2, 0.3, _noise.get_noise_2d(x * 2.0, z * 2.0))
	# the spring room, the far end of the bottle way and the caves are wet underfoot, and so is where the cistern runs over
	var sk := smoothstep(4.0, 1.5, p.distance_to(SPRING))
	if x < -11.9:
		sk = maxf(sk, smoothstep(-13.0, -22.0, z) * 0.8)
	puddle = maxf(puddle, sk * smoothstep(-0.2, 0.4, _noise.get_noise_2d(x * 2.6, z * 2.6)) * 0.85)
	mud += sk * 0.5
	var drain := CellarPlan.rect_d(p, CellarPlan.ROOMS[CellarPlan.DRAIN][0])
	if drain < 0.4:
		puddle = maxf(puddle, smoothstep(0.75, 0.2, absf(x - 18.75)) * 0.95)
		road = 0.8
	elif z < -13.9 and plan.is_rock(p):
		road = 0.25
		mud += 0.3
		puddle = maxf(puddle, smoothstep(0.15, 0.5, _noise.get_noise_2d(x * 1.7, z * 1.7)) * 0.7 * smoothstep(-20.0, -23.0, z))
	return [mud, 0.0, leaves, road, puddle]

## Round the basin one walks on stone and brick, whatever the earth does under it, and in it on its steps.
func ground_y(x: float, z: float) -> float:
	if CellarPlan.BASIN.grow(0.6).has_point(Vector2(x, z)):
		return CellarPlan.basin_y(x, z)
	return super(x, z)

func _carpet_k(_x: float, _z: float) -> float:
	return 0.0

func _tall_grass(_x: float, _z: float) -> float:
	return 0.0

func _flowers_ok(_x: float, _z: float) -> bool:
	return false

## What a boot comes down on: trodden earth in the rooms, stone on the steps and round the water, clay in the caves.
func surface(x: float, z: float) -> String:
	var p := Vector2(x, z)
	if STAIRS.has_point(p) or (CellarPlan.ROOMS[CellarPlan.CISTERN][0] as Rect2).has_point(p):
		return "road"
	var s := super(x, z)
	if s == "grass" or s == "mud" and not plan.is_rock(p) and float(surface_mix(x, z)[4]) < 0.5 and deep_mud(x, z) < 0.1:
		return "dirt"
	return s

## On the steps feet stand on the treads, in a doorway on its sill.
func floor_y(x: float, z: float) -> float:
	var g := ground_y(x, z)
	var p := Vector2(x, z)
	for q: Array in CellarPlan.DOORS:
		if q[2] < 2:
			var d := p - (q[0] as Rect2).get_center()
			if absf(d.x if q[1] == 0 else d.y) < 0.37 and absf(d.y if q[1] == 0 else d.x) < 0.79:
				return maxf(g, 0.013)
	if absf(x - STAIRS.get_center().x) < STAIRS.size.x * 0.5 and z > STAIRS.position.y and z < STAIRS.end.y:
		return maxf(g, CellarPlan.stair_y(z))
	if CellarRooms.STAGE.has_point(p):
		return maxf(g, CellarRooms.STAGE_Y)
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
	# the caves: the stone the cellar was dug into
	_rock = MeshLib.own_shader_mat("res://shaders/barlang.gdshader")
	_rock.set_shader_parameter("ko_col", load("res://assets/textures/ko_col.png"))
	_rock.set_shader_parameter("ko_nrm", load("res://assets/textures/ko_nrm.png"))
	_block(Vector2(scale_pos.x, scale_pos.z), 2.0)
	_block(Vector2(spawn.x, spawn.z), 1.2)
	_masonry()
	_doorways()
	_steps()
	_barrels()
	_root_cellar()
	_spring()
	CellarRooms.new(self).furnish()
	_tunnels()
	_block(LAST, 1.3)
	_caves()
	_last_page()
	_lights()

## The walls with everything over them, and what one bumps into.
func _masonry() -> void:
	brick = CellarBrick.new()
	var solid := PackedVector3Array()
	for k: int in brick.walls:
		var h: CellarBrick.Heap = brick.walls[k]
		solid.append_array(h.faces())
		if brick.level.has(k):
			h.add(brick.level[k])
		_part(h, _brick, k, true)
	for k: int in brick.laid:
		_part(brick.laid[k], _laid, k, false)
	# snails like the foot of a damp wall
	var acc := 0.0
	for q: Array in brick.pieces:
		if q[4] >= 0:
			continue
		acc += (q[0] as Vector2).distance_to(q[1])
		if acc > 2.5:
			acc = 0.0
			var m: Vector2 = ((q[0] as Vector2) + q[1]) * 0.5 + (q[2] as Vector2) * 0.45
			if walkable(m.x, m.y):
				_habitat.append([m, 0.9, 1.2 + CellarBrick.seep(m, q[3])])
	# where the rock is: its own mesh is there to be looked at, this only to be bumped into
	for s: Array in plan.rock_edge():
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var p := [Vector3(a.x, -1.8, a.y), Vector3(b.x, -1.8, b.y), Vector3(b.x, 3.0, b.y), Vector3(a.x, 3.0, a.y)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			solid.append(p[i])
		acc += a.distance_to(b)
		if acc > 2.0:
			acc = 0.0
			var m := (a + b) * 0.5
			var e := 0.2
			var up := Vector2(plan.at(m.x + e, m.y) - plan.at(m.x - e, m.y), plan.at(m.x, m.y + e) - plan.at(m.x, m.y - e)).normalized()
			m -= up * 0.5
			if walkable(m.x, m.y):
				_habitat.append([m, 0.9, 1.5])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(solid)
	shape.backface_collision = true
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	body.add_to_group("ground")
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	# what stands between two openings of the arcade, and beside the doorways
	var edge: Array = [CellarPlan.ROOMS[CellarPlan.CASKS][0].position.x]
	for x: float in CellarPlan.ARCADE:
		edge.append_array([x - CellarPlan.ARCADE_R, x + CellarPlan.ARCADE_R])
	edge.append(CellarPlan.ROOMS[CellarPlan.CASKS][0].end.x)
	for i in range(0, edge.size(), 2):
		MeshLib.static_box(self, Vector3(float(edge[i + 1]) - float(edge[i]), 2.4, 0.55), Vector3((float(edge[i]) + float(edge[i + 1])) * 0.5, 1.1, -6.85))
	# the stones the ribs spring from
	for z: float in CellarBrick.RIBS:
		for side: float in [-1.0, 1.0]:
			_corbel(Vector3(side * 2.4, CellarBrick.RIB_FOOT, z), 0.0 if side < 0.0 else PI)
	brick.blinds().put(self)
	# the open hatch at the top of the steps: the night sky, just
	var top := CellarPlan.stair_y(STAIRS.end.y - 0.2) + 2.3
	var sky := MeshLib.box(Vector3(1.8, 0.02, 1.1), MeshLib.std(Color(0, 0, 0), 1.0, 0.0, Color(0.1, 0.14, 0.26), 0.6), Vector3(0, top, STAIRS.end.y - 0.55))
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)

func _part(h: CellarBrick.Heap, m: Material, room: int, shadows: bool) -> MeshInstance3D:
	var mi := MeshLib.mi(h.mesh(), m, Vector3.ZERO, Vector3.ZERO, shadows)
	mi.layers = zone(room)
	add_child(mi)
	return mi

## The render layer of a room's masonry (100 and more: the bottle way, 200: the rock).
static func zone(room: int) -> int:
	return 1 if room >= 200 else ZONES[ZONE_OF.get(room, "e" if room >= 100 else "a")]

## What a lamp in this room lights: everything but the masonry of other rooms.
static func lit(room: int) -> int:
	var all := GLOW
	for z: int in ZONES.values():
		all |= z
	return 0xFFFFF & ~all | zone(room)

## The stone a rib springs from, on a wall: yaw 0 looks towards +x.
func _corbel(at: Vector3, yaw: float) -> void:
	var stone := Gear.part("pince_gyam", at, Gear.PINCE)
	stone.rotation.y = yaw
	add_child(stone)

## Dressed stone round some of the doorways, and their leaves of open laths, long since left standing open.
func _doorways() -> void:
	for q: Array in CellarPlan.DOORS:
		var at := (q[0] as Rect2).get_center()
		var turn := 0.0 if q[1] == 0 else -PI / 2
		if float(q[3]) > 0.0:
			turn += PI                          # the leaves are on the far side
		var way := Node3D.new()
		way.transform = Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, 0.0, at.y))
		add_child(way)
		# the jambs
		var stone: bool = q[2] < 2
		for side: float in [-1.0, 1.0]:
			var c := way.transform * Vector3(0.0, 0.95, side * (0.90 if stone else 0.87))
			MeshLib.static_box(self, Vector3(0.68, 2.0, 0.26), c, turn)
		if not stone:
			continue
		way.add_child(Gear.part("pince_kapu", Vector3.ZERO, Gear.PINCE))
		if q[2] == 0:
			continue
		for k in 2:
			var side := -1.0 if k == 0 else 1.0
			var leaf := Gear.part("pince_szarny_b" if k == 0 else "pince_szarny_j", Vector3(-0.361, 0.0, side * 0.805), Gear.PINCE)
			leaf.rotation.y = side * float(q[4][k])
			way.add_child(leaf)
			var mid := way.transform * (leaf.transform * Vector3(-0.02, 0.9, -side * 0.38))
			solid_box(Vector2(mid.x, mid.z), Vector2(0.05, 0.38), turn + leaf.rotation.y)
			MeshLib.static_box(self, Vector3(0.08, 1.8, 0.76), mid, turn + leaf.rotation.y)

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

# --- the first rooms ----------------------------------------------------------------------------

## Old casks on their beams down both walls of the gallery, a rack of bottles at the end.
func _barrels() -> void:
	const CASK := [0.6, 0.514]               # how high its middle lies, how far from there its head is
	var xf: Array = [[], [], []]
	var beds: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var font := load("res://assets/fonts/Nunito.ttf")
	for side: float in [-1.0, 1.0]:
		var z := 5.6
		var k := 0
		while z > -12.5:
			# (not in front of a doorway)
			var free := not (side < 0.0 and z < -12.0)
			for q: Array in CellarPlan.DOORS:
				var c := (q[0] as Rect2).get_center()
				if q[1] == 0 and absf(c.x - side * 2.7) < 0.1 and absf(c.y - z) < 1.35:
					free = false
			if free:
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
					l.text = ["1926", "RYE", "XXX", "III", "CORN", "1931"][r.randi() % 6]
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
	for c in [[Vector2(-5.2, -0.6), 0.3], [Vector2(-4.6, -0.9), 1.1], [Vector2(-8.5, -0.35), 0.7]]:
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
	snd.ready.connect(Game.swell.bind(snd))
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

# --- in the rock --------------------------------------------------------------------------------

## Timber props holding the ways through the rock up, and the fall of rubble that half blocks the first of them.
func _tunnels() -> void:
	# frames of round timber, the bark still on: two props and a cap over them
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var frames: Array = []
	for z: float in [-14.12, -15.9, -17.6, -20.4, -22.3]:
		frames.append([Vector2(0.0, z), Vector2(0.0, -1.0), 0.735])
	for q: Array in [[0, [1.0, 2.9]], [1, [0.7, 3.0, 5.4, 8.0, 10.4]], [3, [1.5, 3.8, 6.3]]]:
		for s: float in q[1]:
			var p := CellarPlan.along(CellarPlan.WAYS[q[0]], s)
			frames.append([p[0], p[1], float(CellarPlan.WAYS[q[0]][0]) - 0.13])
	var up := SurfaceTool.new()
	up.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := SurfaceTool.new()
	across.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in frames:
		var c: Vector2 = q[0]
		var d: Vector2 = q[1]
		var w: float = q[2]
		var side := Vector3(-d.y, 0, d.x)
		var ahead := Vector3(d.x, 0, d.y)
		var base := Vector3(c.x, ground_y(c.x, c.y), c.y)
		var top := 1.52 + r.randf_range(-0.03, 0.03)
		for s: float in [-1.0, 1.0]:
			var foot := base + side * s * w + ahead * r.randf_range(-0.04, 0.04)
			foot.y = ground_y(foot.x, foot.z) - 0.1
			var head := base + side * s * w * 0.93 + Vector3(0, top, 0)
			var bow := Vector3(r.randf_range(-0.02, 0.02), 0, r.randf_range(-0.02, 0.02))
			MeshLib.tube_into(up, [foot, foot.lerp(head, 0.33) + bow, foot.lerp(head, 0.7) + bow, head], 0.068, 0.058, Color.WHITE, 10)
			_block(Vector2(foot.x, foot.z), 0.15)
		var tilt := r.randf_range(-0.02, 0.02)
		var half := w * 1.17
		var cap: Array = []
		for t: float in [-1.0, -0.35, 0.35, 1.0]:
			cap.append(base + side * half * t + Vector3(0, top + (0.055 + tilt * t if absf(t) > 0.5 else 0.045), 0) + ahead * (0.0 if absf(t) > 0.5 else 0.012))
		MeshLib.tube_into(across, cap, 0.066, 0.060, Color.WHITE, 10)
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

## The caves: rock and dripstone, a black pool in the one and a lake in the other, and in each a chimney with
## roots in it that lets a little of the moon down: onto grandpa's crate, and onto the lake.
func _caves() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 8
	for part in ["barlang_szikla", "barlang_cseppko", "tavas_szikla", "tavas_cseppko"]:
		var m := Gear.part(part, Vector3.ZERO, Gear.BARLANG)
		m.material_override = _rock
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(m)
	for e: Array in CellarStones.CAVE + CellarStones.LAKE:
		var at := Vector2(e[0], e[1])
		var g := ground_y(at.x, at.y)
		_block(at, float(e[2]) + 0.12)
		solid_circle(at, e[2])
		MeshLib.static_cyl(self, float(e[2]) * 0.85, float(e[3]) + 0.4, Vector3(at.x, g + float(e[3]) * 0.5 - 0.2, at.y))
		_habitat.append([at, float(e[2]) + 0.6, 1.3])
	for q: Array in FROZEN:
		for i in 7:
			var u := float(i) / 6.0
			var at: Vector2 = (q[0] as Vector2) + Vector2(float(q[1]) * u, 0.60 * sin(PI * u))
			solid_circle(at, 0.45)
			MeshLib.static_cyl(self, 0.42, 2.4, Vector3(at.x, ground_y(at.x, at.y) + 1.0, at.y))
			_block(at, 0.6)
	_chimney(CHIMNEY, Vector3(LAST.x + 0.1, 0.0, LAST.y), Vector3(-5.50, 0.0, -31.80), 2.4, r)
	_chimney(CHIMNEY2, Vector3(24.0, CellarPlan.LAKE_Y, -33.3), Vector3(24.12, 0.0, -33.52), 3.2, r)
	# loose stones fallen from the roof over the floor
	var pebbles: Array = []
	for i in 1400:
		var x := r.randf_range(-13.5, 31.0)
		var z := r.randf_range(-40.0, -17.0)
		if plan.at(x, z) > -0.3 or water_depth(x, z) > 0.02 or CellarRooms.STAGE.grow(0.1).has_point(Vector2(x, z)):
			continue
		var s := r.randf_range(0.05, 0.16)
		pebbles.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * 0.6, s)), Vector3(x, ground_y(x, z) - s * 0.15, z)))
		if pebbles.size() >= 360:
			break
	_scatter(_bare(MeshLib.rock_mesh(2)), _rock, pebbles, [], 12.0, 25.0, false)
	_sheet(CellarPlan.POOL, Vector2(3.0, 3.0), CellarPlan.POOL_Y, CellarPlan.CAVE_C, CellarPlan.CAVE_R * 0.92, 3.1)
	_sheet(CellarPlan.LAKE, CellarPlan.LAKE_R * 1.2, CellarPlan.LAKE_Y, CellarPlan.CAVE2_C, CellarPlan.CAVE2_R * 0.92, 2.6, Vector4(20.455, 0.0, -32.693, 1.0))

## The way up to the open (from: just under its top), where the moon shines down to `to` and the roots come down
## towards `low`.
func _chimney(from: Vector3, to: Vector3, low: Vector3, bright: float, r: RandomNumberGenerator) -> void:
	var night := MeshLib.cyl(0.5, 0.5, 0.02, MeshLib.std(Color(0, 0, 0), 1.0, 0.0, Color(0.12, 0.17, 0.32), 0.7), from + Vector3(0, 0.03, 0))
	night.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(night)
	var moonlight := SpotLight3D.new()
	moonlight.light_color = Color(0.55, 0.66, 1.0)
	moonlight.light_energy = bright
	moonlight.spot_range = 8.0
	moonlight.spot_angle = 13.0
	moonlight.spot_attenuation = 0.6
	moonlight.shadow_enabled = true
	moonlight.light_volumetric_fog_energy = 3.0
	moonlight.transform = Transform3D(Basis.looking_at(to - from, Vector3.UP), from - Vector3(0, 0.1, 0))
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
			var c := from.lerp(Vector3(low.x, from.y - length, low.z), u) + Vector3(cos(a + u * 0.9), 0, sin(a + u * 0.9)) * out * (1.0 - 0.35 * u)
			pts.append(c + Vector3(r.randfn(0, 0.025), 0, r.randfn(0, 0.025)))
		var brown := Color(0.115, 0.075, 0.048).lightened(r.randf() * 0.08)
		MeshLib.tube_into(st, pts, r.randf_range(0.010, 0.022), 0.002, brown, 6)
		for b in 5:
			var bp: Vector3 = pts[2 + b]
			var d := Vector3(r.randf_range(-0.10, 0.10), -r.randf_range(0.12, 0.34), r.randf_range(-0.10, 0.10))
			MeshLib.tube_into(st, [bp, bp + d * 0.5 + Vector3(r.randfn(0, 0.02), 0, r.randfn(0, 0.02)), bp + d], 0.0045, 0.001, brown.lightened(0.05), 4)
	add_child(MeshLib.mi(MeshLib.agree_winding(st.commit()), MeshLib.vc(0.9), Vector3.ZERO, Vector3.ZERO, true))

## Still water under the rock: shallow and clear along its edge, black further out, the roof of its hall upside
## down in it.
func _sheet(c: Vector2, r: Vector2, y: float, hall: Vector2, hall_r: Vector2, roof: float, lamp := Vector4.ZERO) -> void:
	var wm := MeshLib.own_shader_mat("res://shaders/barlang_to.gdshader")
	wm.set_shader_parameter("ko_col", load("res://assets/textures/ko_col.png"))
	wm.set_shader_parameter("hall_c", Vector3(hall.x, 0.0, hall.y) + home_at)
	wm.set_shader_parameter("hall_r", hall_r)
	wm.set_shader_parameter("roof", roof)
	wm.set_shader_parameter("drops_at", c + Vector2(home_at.x, home_at.z))
	wm.set_shader_parameter("lantern", lamp + Vector4(home_at.x, home_at.y, home_at.z, 0.0))
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 12:
		for k in 48:
			var q: Array = []
			for e: Vector2 in [Vector2(ring, k), Vector2(ring + 1, k), Vector2(ring + 1, k + 1), Vector2(ring, k + 1)]:
				q.append(c + Vector2.from_angle(TAU * e.y / 48.0) * r * e.x / 12.0)
			for i: int in [0, 1, 2, 0, 2, 3]:
				var at: Vector2 = q[i]
				sheet.set_color(Color(clampf((y - ground_y(at.x, at.y)) / 0.8, 0.0, 1.0), 0, 0))
				sheet.set_normal(Vector3.UP)
				sheet.add_vertex(Vector3(at.x, y, at.y))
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

## The buyer's storm lanterns: where they hang, in which room, how far and how brightly they shine.
const LAMPS := [
	[Vector3(-0.3, 2.12, 2.0), CellarPlan.GALLERY, 6.0, 0.9],
	[Vector3(0.0, 2.08, -13.0), CellarPlan.GALLERY, 6.0, 0.9],
	[Vector3(-7.25, 1.50, -6.85), CellarPlan.CASKS, 6.0, 1.0],
	[Vector3(-13.0, 1.80, 4.6), 100, 4.5, 0.6],
	[Vector3(-13.0, 1.80, -11.6), 101, 4.5, 0.6],
	[Vector3(6.3, 2.20, -13.1), CellarPlan.STILL, 5.5, 0.8],
	[Vector3(15.75, 1.95, -5.25), CellarPlan.CISTERN, 7.0, 1.1],
]

func _lights() -> void:
	for q: Array in LAMPS:
		var p: Vector3 = q[0]
		lantern(p, CellarPlan.roof(p.x, p.z, 0.1) - p.y if q[1] != CellarPlan.CASKS else 1.94 - p.y, q[1], q[2], q[3])
	# and the moon down the steps
	var moonlight := SpotLight3D.new()
	moonlight.light_color = Color(0.55, 0.65, 1.0)
	moonlight.light_energy = 1.1
	moonlight.spot_range = 16.0
	moonlight.spot_angle = 17.0
	moonlight.shadow_enabled = true
	moonlight.light_volumetric_fog_energy = 2.2
	var from := Vector3(0, CellarPlan.stair_y(STAIRS.end.y - 0.2) + 2.5, STAIRS.end.y - 0.4)
	moonlight.transform = Transform3D(Basis.looking_at(Vector3(-0.2, 0.0, 12.4) - from, Vector3.UP), from)
	add_child(moonlight)

## A lantern at p on `up` metres of wire.
func lantern(p: Vector3, up: float, room: int, reach: float, bright: float) -> void:
	var lamp := Node3D.new()
	lamp.position = p
	add_child(lamp)
	var storm := Gear.part("kocsi_lampas", Vector3(0, 0.02, 0))
	storm.scale = Vector3.ONE * 2.2
	storm.rotation.y = p.z
	storm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	storm.layers = GLOW                    # (its own light, a hand from it, would burn it white: its glass shines of itself)
	storm.set_surface_override_material(2, MeshLib.std(Color(0.55, 0.36, 0.18), 0.25, 0.0, Color(1.0, 0.66, 0.32), 2.8))
	storm.set_surface_override_material(3, MeshLib.std(Color(1.0, 0.9, 0.6), 0.5, 0.0, Color(1.0, 0.86, 0.55), 5.0))
	lamp.add_child(storm)
	if up > 0.0:
		lamp.add_child(MeshLib.cyl(0.004, 0.004, up, MeshLib.std(Color(0.10, 0.09, 0.08), 0.6, 0.6), Vector3(0, up * 0.5, 0), Vector3.ZERO, 5))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.72, 0.42)
	l.light_energy = bright
	l.omni_range = reach
	l.omni_attenuation = 1.6
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 0.45
	l.light_cull_mask = lit(room)
	l.position.y = -0.2
	lamp.add_child(l)

func _trees() -> void:
	pass
