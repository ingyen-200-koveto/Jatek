class_name World
extends Node3D
## Builds the night-time housing estate, its lights and weather, and spawns trees.

const BOUNDS := Rect2(-47.0, -27.5, 90.0, 58.5)   # walkable courtyard (x, z)
const CHIPPER_POS := Vector3(-38.0, 0.0, 6.0)
const PLAYGROUND := Vector3(18.0, 0.0, 9.0)
# layout shared with the minimap
const BLOCKS := [   # centre, size
	[Vector3(-28, 0, -36), Vector3(44, 29, 12)],
	[Vector3(26, 0, -36), Vector3(48, 29, 12)],
	[Vector3(52, 0, 2), Vector3(12, 15, 52)],
]
const PATHS := [    # centre, size, yaw
	[Vector3(-1, 0, -26.5), Vector3(92, 0, 3.2), 0.0],
	[Vector3(-41, 0, 2), Vector3(3.2, 0, 56), 0.0],
	[Vector3(0, 0, 3), Vector3(3.0, 0, 62), 0.62],
	[Vector3(-20, 0, 6), Vector3(38, 0, 3.0), 0.0],
	[Vector3(43.5, 0, 2), Vector3(3.0, 0, 56), 0.0],
]
const LAMPS := [
	Vector3(-38, 0, -24.5), Vector3(-18, 0, -24.5), Vector3(2, 0, -24.5), Vector3(22, 0, -24.5), Vector3(40, 0, -24.5),
	Vector3(-39, 0, -8), Vector3(-39, 0, 18), Vector3(-6, 0, 4), Vector3(9, 0, 20), Vector3(-22, 0, 8),
	Vector3(41.5, 0, -6), Vector3(41.5, 0, 16), Vector3(-12, 0, 24), Vector3(24, 0, -6),
]

var rng := RandomNumberGenerator.new()
var trees_root: Node3D
var doors: Array[Vector3] = []
var blockers: Array = []   # [Vector3 centre, radius]
var env: Environment
var _trail_mm: MultiMesh
var _trail_i := 0
const TRAIL_MAX := 4000

func build() -> void:
	rng.seed = 2027
	_environment()
	_ground()
	_buildings()
	_backdrop()
	_paths()
	_lamps()
	_props()
	_bounds()
	_trails()
	trees_root = Node3D.new()
	trees_root.name = "Trees"
	add_child(trees_root)

# --- atmosphere -----------------------------------------------------------------

func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.015, 0.025, 0.06)
	sm.sky_horizon_color = Color(0.09, 0.11, 0.2)
	sm.ground_bottom_color = Color(0.02, 0.025, 0.04)
	sm.ground_horizon_color = Color(0.09, 0.11, 0.2)
	sm.sun_angle_max = 2.0
	sm.sky_energy_multiplier = 0.6
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(1, 1.0)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(5, 0.6)
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.03
	env.volumetric_fog_albedo = Color(0.75, 0.8, 0.95)
	env.volumetric_fog_emission = Color(0.03, 0.04, 0.08)
	env.volumetric_fog_emission_energy = 0.6
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_sky_affect = 0.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.72, 1.0)
	moon.light_energy = 0.32
	moon.rotation = Vector3(deg_to_rad(-38), deg_to_rad(-35), 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 70.0
	moon.light_volumetric_fog_energy = 0.4
	add_child(moon)

func _ground() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(240, 240)
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/ground.gdshader")
	var g := MeshLib.mi(pm, gm, Vector3.ZERO, Vector3.ZERO, false)
	add_child(g)
	MeshLib.static_box(self, Vector3(240, 1, 240), Vector3(0, -0.5, 0))

# --- buildings ------------------------------------------------------------------

func _facade(seed_v: float, panel: Color, stripe: Color, lit := 0.5) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/facade.gdshader")
	m.set_shader_parameter("panel_col", panel)
	m.set_shader_parameter("stripe_col", stripe)
	m.set_shader_parameter("seed", seed_v)
	m.set_shader_parameter("lit_ratio", lit)
	return m

func _block(center: Vector3, size: Vector3, seed_v: float, panel: Color, stripe: Color, door_face := Vector3.ZERO, collide := true, lit := 0.5) -> void:
	var b := MeshLib.box(size, _facade(seed_v, panel, stripe, lit), center + Vector3(0, size.y / 2, 0))
	add_child(b)
	if collide:
		MeshLib.static_box(self, size, center + Vector3(0, size.y / 2, 0))
	# rooftop machine rooms
	var roof := MeshLib.snowy(Color(0.5, 0.5, 0.52), 0.9, 0.0, 1.0)
	var along_x := size.x > size.z
	var long_side := size.x if along_x else size.z
	var count := int(long_side / 18.0)
	for i in count:
		var off := (i + 0.5) / count * long_side - long_side / 2
		var p := center + (Vector3(off, size.y + 1.2, 0) if along_x else Vector3(0, size.y + 1.2, off))
		add_child(MeshLib.box(Vector3(4, 2.4, 4), roof, p))
	if door_face != Vector3.ZERO:
		_entrances(center, size, door_face, seed_v)
		_balconies(center, size, door_face, seed_v)

func _entrances(center: Vector3, size: Vector3, face: Vector3, seed_v: float) -> void:
	var along_x := absf(face.z) > 0.5
	var long_side := size.x if along_x else size.z
	var n := int(long_side / 15.0)
	var depth := size.z if along_x else size.x
	var door_m := MeshLib.std(Color(0.22, 0.16, 0.12), 0.6)
	var glass := MeshLib.std(Color(1.0, 0.85, 0.6), 0.2, 0.0, Color(1.0, 0.75, 0.45), 2.5)
	var canopy := MeshLib.snowy(Color(0.45, 0.45, 0.47), 0.8)
	for i in n:
		var off := (i + 0.5) / n * long_side - long_side / 2
		var base := center + (Vector3(off, 0, 0) if along_x else Vector3(0, 0, off)) + face * (depth / 2)
		var rot_y := 0.0 if along_x else PI / 2
		var door := Node3D.new()
		door.position = base
		door.rotation.y = rot_y if face.z > 0 or face.x > 0 else rot_y + PI
		add_child(door)
		door.add_child(MeshLib.box(Vector3(2.0, 2.5, 0.1), door_m, Vector3(0, 1.25, 0.03)))
		door.add_child(MeshLib.box(Vector3(1.4, 0.7, 0.04), glass, Vector3(0, 1.85, 0.1)))
		door.add_child(MeshLib.box(Vector3(3.2, 0.18, 1.6), canopy, Vector3(0, 2.85, 0.8)))
		door.add_child(MeshLib.box(Vector3(3.0, 0.15, 1.4), MeshLib.snowy(Color(0.6, 0.6, 0.62), 0.9), Vector3(0, 0.075, 0.7)))
		var lamp := MeshLib.box(Vector3(0.3, 0.12, 0.2), MeshLib.std(Color(1, 0.9, 0.7), 0.3, 0.0, Color(1.0, 0.8, 0.55), 5.0), Vector3(0, 2.72, 0.6))
		door.add_child(lamp)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.78, 0.5)
		l.light_energy = 1.6
		l.omni_range = 7.0
		l.light_volumetric_fog_energy = 1.5
		l.position = Vector3(0, 2.5, 1.0)
		door.add_child(l)
		doors.append(base + face * 1.5)
		# bins next to the door
		var bin := MeshLib.bin_container()
		bin.position = Vector3(3.2, 0, 1.4)
		bin.rotation.y = rng.randf_range(-0.2, 0.2)
		door.add_child(bin)
		blockers.append([door.to_global(Vector3(3.2, 0, 1.4)), 1.2])
		MeshLib.static_box(self, Vector3(1.5, 1.4, 1.1), door.to_global(Vector3(3.2, 0.7, 1.4)), door.rotation.y)

func _balconies(center: Vector3, size: Vector3, face: Vector3, seed_v: float) -> void:
	var along_x := absf(face.z) > 0.5
	var long_side := size.x if along_x else size.z
	var depth := size.z if along_x else size.x
	var floors := int(size.y / 2.9)
	var bays := int(long_side / 3.6)
	var slab := BoxMesh.new()
	slab.size = Vector3(3.0, 0.14, 1.2)
	var rail := BoxMesh.new()
	rail.size = Vector3(3.0, 1.0, 0.07)
	var mm_s := MultiMesh.new()
	mm_s.transform_format = MultiMesh.TRANSFORM_3D
	mm_s.mesh = slab
	var mm_r := MultiMesh.new()
	mm_r.transform_format = MultiMesh.TRANSFORM_3D
	mm_r.mesh = rail
	var xs := []
	var r := RandomNumberGenerator.new()
	r.seed = int(seed_v * 1000) + 5
	for b in bays:
		if b % 3 != 1:
			continue
		for f in range(1, floors):
			xs.append(Transform3D(Basis(), Vector3(-long_side / 2 + (b + 0.5) * 3.6, f * 2.9 + 0.05, 0)))
	mm_s.instance_count = xs.size()
	mm_r.instance_count = xs.size()
	var rot := Basis(Vector3.UP, 0.0 if along_x else PI / 2)
	if (along_x and face.z < 0) or (not along_x and face.x < 0):
		rot = Basis(Vector3.UP, PI if along_x else -PI / 2)
	var origin := center + face * (depth / 2)
	for i in xs.size():
		var t: Transform3D = xs[i]
		mm_s.set_instance_transform(i, Transform3D(rot, origin + rot * (t.origin + Vector3(0, 0, 0.6))))
		mm_r.set_instance_transform(i, Transform3D(rot, origin + rot * (t.origin + Vector3(0, 0.55, 1.17))))
	var a := MultiMeshInstance3D.new()
	a.multimesh = mm_s
	a.material_override = MeshLib.snowy(Color(0.7, 0.68, 0.64), 0.9, 0.0, 1.0)
	add_child(a)
	var b2 := MultiMeshInstance3D.new()
	b2.multimesh = mm_r
	b2.material_override = MeshLib.snowy(Color(0.55, 0.58, 0.62), 0.6, 0.3, 0.4)
	add_child(b2)

func _buildings() -> void:
	var beige := Color(0.78, 0.74, 0.66)
	var grey := Color(0.68, 0.7, 0.72)
	var cream := Color(0.82, 0.78, 0.68)
	_block(BLOCKS[0][0], BLOCKS[0][1], 1.0, beige, Color(0.76, 0.46, 0.3), Vector3(0, 0, 1))
	_block(BLOCKS[1][0], BLOCKS[1][1], 2.0, grey, Color(0.28, 0.55, 0.56), Vector3(0, 0, 1))
	_block(BLOCKS[2][0], BLOCKS[2][1], 3.0, cream, Color(0.8, 0.62, 0.25), Vector3(-1, 0, 0))

func _backdrop() -> void:
	var far := [
		[Vector3(-35, 0, -75), Vector3(60, 32, 12)], [Vector3(40, 0, -80), Vector3(70, 38, 12)],
		[Vector3(-20, 0, 62), Vector3(70, 29, 12)], [Vector3(55, 0, 60), Vector3(40, 26, 12)],
		[Vector3(-85, 0, 10), Vector3(12, 29, 70)], [Vector3(90, 0, -10), Vector3(12, 35, 60)],
	]
	var i := 10.0
	for f in far:
		_block(f[0], f[1], i, Color(0.6, 0.6, 0.62), Color(0.5, 0.45, 0.42), Vector3.ZERO, false, 0.35)
		i += 1.0

# --- ground details -------------------------------------------------------------

func _paths() -> void:
	var asphalt := MeshLib.snowy(Color(0.3, 0.32, 0.36), 0.75, 0.0, 0.25)
	var road := MeshLib.snowy(Color(0.17, 0.18, 0.21), 0.45, 0.0, 0.15)
	for s in PATHS:
		var m := MeshLib.box(Vector3(s[1].x, 0.03, s[1].z), asphalt, s[0] + Vector3(0, 0.005, 0), Vector3(0, s[2], 0))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		# snow banks along the long edges
		var length: float = maxf(s[1].x, s[1].z)
		var along_x: bool = s[1].x > s[1].z
		var half_w: float = minf(s[1].x, s[1].z) / 2 + 0.55
		var basis := Basis(Vector3.UP, s[2] + (0.0 if along_x else PI / 2))
		for side in [-1, 1]:
			var bank := MeshLib.snow_bank(length - 1.0, rng.randf_range(1.1, 1.4), rng.randf_range(0.32, 0.45), rng)
			bank.transform = Transform3D(basis, s[0] + basis * Vector3(0, 0, side * half_w))
			add_child(bank)
	# roads outside the courtyard
	add_child(MeshLib.box(Vector3(12, 0.03, 140), road, Vector3(-56, 0.005, 10)))
	add_child(MeshLib.box(Vector3(140, 0.03, 12), road, Vector3(0, 0.005, 39)))
	var line := MeshLib.std(Color(0.8, 0.8, 0.75), 0.6)
	var z := -50.0
	while z < 70.0:
		add_child(MeshLib.box(Vector3(0.15, 0.035, 2.5), line, Vector3(-56, 0.01, z)))
		z += 6.0
	var x := -60.0
	while x < 70.0:
		add_child(MeshLib.box(Vector3(2.5, 0.035, 0.15), line, Vector3(x, 0.01, 39)))
		x += 6.0
	# parked cars
	var colors := [Color(0.55, 0.12, 0.14), Color(0.16, 0.3, 0.55), Color(0.78, 0.78, 0.8), Color(0.2, 0.21, 0.24), Color(0.4, 0.45, 0.22), Color(0.85, 0.75, 0.5)]
	var cz := -40.0
	while cz < 60.0:
		if rng.randf() < 0.8:
			var c := MeshLib.car(colors[rng.randi() % colors.size()])
			c.position = Vector3(-51.5, 0, cz)
			c.rotation.y = PI / 2 + rng.randf_range(-0.04, 0.04)
			add_child(c)
		cz += rng.randf_range(5.2, 6.5)
	var cx := -45.0
	while cx < 60.0:
		if rng.randf() < 0.8:
			var c2 := MeshLib.car(colors[rng.randi() % colors.size()])
			c2.position = Vector3(cx, 0, 34.5)
			c2.rotation.y = rng.randf_range(-0.04, 0.04) + (PI if rng.randf() < 0.5 else 0.0)
			add_child(c2)
		cx += rng.randf_range(5.2, 6.5)

func _lamps() -> void:
	var i := 0
	for p in LAMPS:
		var post := MeshLib.lamp_post()
		post.position = p
		post.rotation.y = rng.randf() * TAU
		add_child(post)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.68, 0.38)
		l.light_energy = 3.2
		l.omni_range = 15.0
		l.omni_attenuation = 1.2
		l.light_volumetric_fog_energy = 5.0
		l.shadow_enabled = i % 2 == 0
		post.add_child(l)
		l.position = Vector3(0.75, 5.1, 0)
		MeshLib.static_box(self, Vector3(0.3, 4, 0.3), p + Vector3(0, 2, 0))
		blockers.append([p, 1.0])
		i += 1

func _props() -> void:
	# playground
	var s := MeshLib.slide()
	s.position = PLAYGROUND + Vector3(-4, 0, 0)
	add_child(s)
	var w := MeshLib.swing()
	w.position = PLAYGROUND + Vector3(5, 0, -1)
	add_child(w)
	var sand := MeshLib.snowy(Color(0.45, 0.32, 0.2), 0.8, 0.0, 1.0)
	for e in [[Vector3(0, 0.15, 3.5), Vector3(5, 0.3, 0.25)], [Vector3(0, 0.15, 8.5), Vector3(5, 0.3, 0.25)], [Vector3(-2.4, 0.15, 6), Vector3(0.25, 0.3, 5)], [Vector3(2.4, 0.15, 6), Vector3(0.25, 0.3, 5)]]:
		add_child(MeshLib.box(e[1], sand, PLAYGROUND + e[0]))
	var mound := MeshLib.snow_mound(Vector3(4.6, 0.8, 4.6))
	mound.position = PLAYGROUND + Vector3(0, 0.05, 6)
	add_child(mound)
	blockers.append([PLAYGROUND, 7.5])
	for b in [[Vector3(-6, 0, 2), 0.0], [Vector3(10, 0, 12), PI], [Vector3(-14, 0, 22), PI / 2], [Vector3(30, 0, 18), -PI / 2], [Vector3(-30, 0, -20), 0.0]]:
		var be := MeshLib.bench()
		be.position = b[0]
		be.rotation.y = b[1]
		add_child(be)
		MeshLib.static_box(self, Vector3(1.9, 1.0, 0.7), b[0] + Vector3(0, 0.5, 0), b[1])
		blockers.append([b[0], 1.5])
	# bare trees
	var tr := RandomNumberGenerator.new()
	tr.seed = 99
	for p in [Vector3(-30, 0, -12), Vector3(-12, 0, -14), Vector3(10, 0, -16), Vector3(32, 0, -12), Vector3(-28, 0, 20), Vector3(-8, 0, 14), Vector3(28, 0, 26), Vector3(36, 0, 4), Vector3(-44, 0, 26), Vector3(14, 0, 26)]:
		var t := MeshLib.bare_tree(tr)
		t.position = p
		t.rotation.y = tr.randf() * TAU
		t.scale = Vector3.ONE * tr.randf_range(1.0, 1.4)
		add_child(t)
		var mnd := MeshLib.snow_mound(Vector3(1.4, 0.3, 1.4))
		mnd.position = p
		add_child(mnd)
		MeshLib.static_box(self, Vector3(0.5, 4, 0.5), p + Vector3(0, 2, 0))
		blockers.append([p, 1.5])
	blockers.append([CHIPPER_POS, 8.0])

func _bounds() -> void:
	var hedge := MeshLib.snowy(Color(0.16, 0.24, 0.16), 0.9, 0.0, 1.0)
	var r := BOUNDS
	# low hedges on the open sides (west and south)
	add_child(MeshLib.box(Vector3(1.0, 1.1, r.size.y), hedge, Vector3(r.position.x - 0.8, 0.55, r.get_center().y)))
	add_child(MeshLib.box(Vector3(r.size.x - 6, 1.1, 1.0), hedge, Vector3(r.get_center().x - 3, 0.55, r.end.y + 0.8)))
	MeshLib.static_box(self, Vector3(1, 6, r.size.y + 4), Vector3(r.position.x - 1.0, 3, r.get_center().y))
	MeshLib.static_box(self, Vector3(1, 6, r.size.y + 4), Vector3(r.end.x + 1.0, 3, r.get_center().y))
	MeshLib.static_box(self, Vector3(r.size.x + 4, 6, 1), Vector3(r.get_center().x, 3, r.position.y - 1.0))
	MeshLib.static_box(self, Vector3(r.size.x + 4, 6, 1), Vector3(r.get_center().x, 3, r.end.y + 1.0))

# --- trails in the snow ---------------------------------------------------------

func _trails() -> void:
	_trail_mm = MultiMesh.new()
	_trail_mm.transform_format = MultiMesh.TRANSFORM_3D
	_trail_mm.use_colors = true
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	_trail_mm.mesh = pm
	_trail_mm.instance_count = TRAIL_MAX
	_trail_mm.visible_instance_count = 0
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/trail.gdshader")
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = _trail_mm
	inst.material_override = m
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)

func mark(pos: Vector3, size: Vector2, yaw: float, strength := 1.0) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(size.x, 1, size.y)), Vector3(pos.x, 0.02 + (_trail_i % 7) * 0.0006, pos.z))
	_trail_mm.set_instance_transform(_trail_i, t)
	_trail_mm.set_instance_color(_trail_i, Color(1, 1, 1, strength))
	_trail_i = (_trail_i + 1) % TRAIL_MAX
	_trail_mm.visible_instance_count = maxi(_trail_mm.visible_instance_count, _trail_i if _trail_i > 0 else TRAIL_MAX)

# --- trees ----------------------------------------------------------------------------

func free_trees() -> Array:
	var out := []
	for t in trees_root.get_children():
		if t is TreeActor and t.state == TreeActor.State.FREE:
			out.append(t)
	return out

func all_trees() -> Array:
	return trees_root.get_children().filter(func(t): return t is TreeActor and t.state != TreeActor.State.GONE)

func spawn_day(day: int) -> void:
	var have := free_trees().size()
	var add := mini(8 + day * 3, Game.MAX_FREE_TREES - have)
	for i in add:
		spawn_tree()

func spawn_tree() -> void:
	var p := Vector3.ZERO
	for attempt in 40:
		if rng.randf() < 0.45 and doors.size() > 0:
			var d: Vector3 = doors[rng.randi() % doors.size()]
			p = d + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-1, 3))
		else:
			p = Vector3(rng.randf_range(BOUNDS.position.x + 2, BOUNDS.end.x - 2), 0, rng.randf_range(BOUNDS.position.y + 2, BOUNDS.end.y - 2))
		if _clear(p):
			break
	var t := TreeActor.new()
	trees_root.add_child(t)
	t.setup(rng, rng.randi_range(0, 9))
	t.position = Vector3(p.x, 0, p.z)
	t.rotation = Vector3(0, t.heading, 0)

func _clear(p: Vector3) -> bool:
	if not BOUNDS.grow(-1.5).has_point(Vector2(p.x, p.z)):
		return false
	for b in blockers:
		if p.distance_to(b[0]) < b[1] + 1.5:
			return false
	for t in trees_root.get_children():
		if t is TreeActor and t.state == TreeActor.State.FREE and t.position.distance_to(p) < 2.6:
			return false
	return true
