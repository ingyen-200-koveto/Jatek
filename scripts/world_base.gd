class_name WorldBase
extends World
## The team's own snail base: a yard at the end of the village with an open board shed, an old
## caravan whose propped-up side hatch shows the terrariums and the aquarium of rare snails, a garden
## that grows with what the team spends on it, and the map board where the next night's place is
## picked. The menu and the lobby are shown here.

const SHED_Z := -7.0                 # middle of the shed
const SHED_W := 6.2
const SHED_D := 3.4
const SHELF_Y := 0.86
# the old caravan: its long side with the hatch faces the yard (+x)
const CARAVAN := Vector3(-9.3, 0.0, -4.4)
const CV_YAW := PI / 2
const CV_L := 5.0
const CV_W := 2.1
const CV_H := 2.05
const CV_BOTTOM := 0.42              # underside of the body above the ground
const CV_FLOOR := 0.5
const COUNTER_Y := 1.32
const HATCH_X := Vector2(-2.35, 1.2) # the opening along its length (local x)
const HATCH_Y := Vector2(1.3, 2.15)  # and its height above the ground
const DOOR_X := Vector2(1.42, 2.22)
const DOOR_OPEN := 1.75             # the door swings out this far (radians)
const TANK_AT := [-1.93, -1.07, -0.21]   # terrariums on the counter (local x); the aquarium after them
const AQUA_AT := 0.73
const COUNTER_Z := 0.8
const BOARD := Vector3(-4.7, 0.0, -2.6)
const WALNUT := Vector2(-8.2, 2.2)
const GARDEN_AT := {"bed": Vector3(6.4, 0, -1.0), "barrel": Vector3(3.75, 0, -5.55), "compost": Vector3(10.0, 0, -4.6), "glass": Vector3(9.2, 0, 2.6)}

var _home: Node3D                    # rebuilt whenever the base changes
var _kept: Array = []                # [model, tank centre, half size, phase] for the crawling collection
var _t := 0.0

func _layout() -> void:
	play = Rect2(-14.0, -12.0, 28.0, 23.0)
	inner = Rect2(-46.0, -42.0, 92.0, 84.0)
	spawn = Vector3(0.6, 0.0, 1.5)
	van_pos = Vector3(0.0, 0.0, 30.0)
	scale_pos = Vector3(0.0, 0.0, 30.0)
	field_back = -100.0
	buyer_style = "none"
	hog_ok = false
	deer_ok = false
	mud_spots = [[Vector2(2.2, 7.2), Vector2(1.3, 0.8), 0.3]]
	lineup_pos = [Vector3(-0.55, 0, -1.9), Vector3(0.65, 0, -1.35), Vector3(1.85, 0, -1.65), Vector3(3.0, 0, -2.15)]
	cam_views = {
		"team": [Vector3(-2.5, 1.55, 5.0), Vector3(-0.35, 1.2, -2.2)],
		"garden": [Vector3(3.2, 1.75, 4.6), Vector3(7.6, 0.55, -1.6)],
		"caravan": [Vector3(-3.9, 1.85, -3.75), Vector3(-8.6, 1.42, -2.95)],
		"board": [Vector3(-3.0, 1.55, 0.6), Vector3(-4.75, 1.35, -2.6)],
	}

# --- the land --------------------------------------------------------------------------------

func _height(x: float, z: float) -> float:
	var h := 0.05 * _noise.get_noise_2d(x, z) + 0.02 * _noise2.get_noise_2d(x, z)
	# the yard is level; outside the fence the land rolls, and rises behind the shed to the forest
	var out := maxf(maxf(absf(x) - 13.0, -z - 11.0), maxf(z - 10.0, 0.0))
	h += 0.4 * _noise.get_noise_2d(x * 0.7, z * 0.7) * smoothstep(0.0, 8.0, out)
	h += clampf((-z - 13.0) * 0.06, 0.0, 3.0)
	var far := maxf(maxf(absf(x) - 42.0, absf(z) - 40.0), 0.0)
	h += pow(far / 40.0, 1.6) * 9.0 * (0.6 + 0.4 * _noise.get_noise_2d(x * 0.4, z * 0.4))
	return h

func _path_k(x: float, z: float) -> float:
	var k := 0.0
	if z > -5.6 and z < 11.0:
		k = smoothstep(0.9, 0.45, absf(x - 0.25 * sin(z * 0.35)))
	if x > 0.0 and x < 8.4:
		k = maxf(k, smoothstep(0.75, 0.4, absf(z + 3.1 - 0.2 * sin(x * 0.6))))
	return k

func _mix(x: float, z: float) -> Array:
	var k := _path_k(x, z)
	var n := _noise2.get_noise_2d(x * 2.3, z * 2.3)
	var fk := smoothstep(-13.0, -17.0, z) + smoothstep(17.0, 22.0, absf(x))
	fk = clampf(fk, 0.0, 1.0)
	var mud := 0.08 + smoothstep(0.4, 0.75, n) * 0.35 + k * 0.9
	var grass := (1.0 - k) * (1.0 - fk * 0.85)
	var leaves := fk
	var road := k * 0.45
	var puddle := k * smoothstep(0.25, 0.6, _noise.get_noise_2d(x * 2.0, z * 2.0)) * 0.8
	# trodden earth in front of the shed and under the walnut
	var sk := smoothstep(2.2, 0.6, absf(z + 4.6)) * smoothstep(3.6, 2.4, absf(x))
	var wk := smoothstep(3.0, 1.0, Vector2(x, z).distance_to(WALNUT))
	mud += sk * 0.6 + wk * 0.3
	grass *= 1.0 - sk * 0.6
	leaves = maxf(leaves, wk * 0.6)
	return [maxf(mud, 0.0), maxf(grass, 0.0), leaves, road, puddle]

func _tall_grass(x: float, z: float) -> float:
	# long grass along the fence and out in the field
	var fence := minf(minf(absf(absf(x) - 12.0), absf(z + 10.0)), absf(z - 9.0))
	return 0.8 * smoothstep(1.2, 0.2, fence) + 0.7 * smoothstep(12.5, 16.0, maxf(absf(x), absf(z)))

func _flowers_ok(x: float, z: float) -> bool:
	return absf(x) < 11.5 and z > -4.0 and z < 8.0 and _path_k(x, z) < 0.05

func _carpet_k(x: float, z: float) -> float:
	return 1.0 - _path_k(x, z)

func _far_col(x: float, z: float) -> Color:
	# meadows all round, the forest floor behind
	var fk := 1.0 if z < -40.0 else 0.0
	return Color(0.05, 1.0 - fk * 0.7, fk * 0.6, 0.0)

# --- trees and plants ----------------------------------------------------------------------

func _trees() -> void:
	var variants := {0: [], 1: [], 2: [], 3: [], 4: [], 5: []}
	var placed: Array = []
	for i in 2600:
		var x := rng.randf_range(-130, 130)
		var z := rng.randf_range(-150, 120)
		var behind := z < -15.0 + 2.0 * sin(x * 0.11)
		var side := absf(x) > 24.0 + 3.0 * sin(z * 0.13) and z < 60.0
		if not behind and not side:
			continue
		if z > 30.0 and rng.randf() < 0.7:
			continue
		var far := maxf(maxf(absf(x) - 45.0, -z - 45.0), 0.0)
		var spacing := 4.0 + far * 0.05
		var ok := true
		for p in placed:
			if Vector2(x, z).distance_to(p) < spacing:
				ok = false
				break
		if not ok:
			continue
		placed.append(Vector2(x, z))
		var kind: int = [0, 1, 2, 3][rng.randi() % 4]
		variants[kind].append([x, z, rng.randf() * TAU, rng.randf_range(0.85, 1.25)])
	# the old walnut in the yard, poplars along the lane, a willow by the ditch
	variants[0].append([WALNUT.x, WALNUT.y, 0.7, 1.05])
	_block(WALNUT, 1.8)
	var px := -60.0
	while px < 60.0:
		variants[4].append([px + rng.randf_range(-1, 1), 17.5 + rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(0.9, 1.15)])
		px += 9.0
	variants[5].append([15.5, 10.5, 0.3, 1.1])
	for kind in variants:
		var parts := VegLib.tree(kind)
		var xf: Array = []
		for t in variants[kind]:
			xf.append(_xf(t[0], t[1], t[2], t[3], 0.15, false))
		var vis := 170.0 if kind == 4 else 130.0
		_scatter(parts[1], VegLib.bark_mat("tree%d" % kind), xf, [], 30.0, vis, true, parts[4])
		_scatter(parts[0], VegLib.leaf_mat("tree%d" % kind), xf, _tree_tints(xf), 30.0, vis, true, parts[3])

func _plants() -> void:
	var bushes := {0: [], 1: [], 2: []}
	var nettles: Array = []
	var burdock: Array = []
	# lilac and elder along the fence, blossom on some
	# (the two by the caravan stand clear of its ends, so their crowns don't grow through it)
	for b in [Vector2(-11.2, -9.3), Vector2(-11.4, 1.6), Vector2(-10.8, 5.5), Vector2(11.4, -8.4), Vector2(11.6, 6.8), Vector2(-6.5, -9.6), Vector2(5.6, -9.7)]:
		var kind := rng.randi() % 3
		bushes[kind].append(_xf(b.x, b.y, rng.randf() * TAU, rng.randf_range(0.9, 1.3), 0.1))
		_block(b, 1.1)
	for i in 120:
		var x := rng.randf_range(-40, 40)
		var z := rng.randf_range(-30, 30)
		if absf(x) < 13.5 and z > -11.5 and z < 10.5:
			continue
		var kind := rng.randi() % 3
		bushes[kind].append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.8, 1.4), 0.1))
	# weeds where the mower doesn't reach: behind the shed and along the fence
	for i in 90:
		var x := rng.randf_range(-12.5, 12.5)
		var z := rng.randf_range(-10.5, -8.9)
		if rng.randf() < 0.5:
			z = rng.randf_range(-10, 9)
			x = (12.0 + rng.randf_range(-0.6, 0.3)) * (1.0 if rng.randf() < 0.5 else -1.0)
		if not _free_spot(Vector2(x, z), 0.5):
			continue
		if rng.randf() < 0.5:
			nettles.append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.7, 1.2)))
		else:
			burdock.append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.7, 1.1)))
	for kind in bushes:
		var parts := VegLib.bush(kind)
		_scatter(parts[0], VegLib.leaf_mat("bush%d" % kind), bushes[kind], _tree_tints(bushes[kind]), 20.0, 90.0, true, parts[2], 28.0)
		_scatter(parts[1], VegLib.bark_mat("bush%d" % kind), bushes[kind], [], 20.0, 60.0, false, parts[3], 28.0)
	_scatter(VegLib.nettle(), _leaf_mat(0.04), nettles, [], 16.0, 45.0, false)
	_scatter(VegLib.burdock(), _leaf_mat(0.035, Color(0.22, 0.3, 0.07)), burdock, [], 16.0, 55.0, true)

# --- the yard ----------------------------------------------------------------------------------

func _props() -> void:
	_block(Vector2(0, SHED_Z), 4.0)
	_block(Vector2(BOARD.x, BOARD.z), 1.2)
	_block(Vector2(CARAVAN.x, CARAVAN.z), 3.0)
	_shed()
	_caravan()
	_fence()
	_board_stand()
	_bench()
	_lamp_post()
	_cart()
	_woodpile()
	_crates()
	_home = Node3D.new()
	add_child(_home)
	refresh_home()
	Game.base_changed.connect(refresh_home)
	# things to walk up to and use with E
	interactables.append({"id": "board", "pos": Vector3(BOARD.x, ground_y(BOARD.x, BOARD.z) + 1.4, BOARD.z), "r": 1.0, "prompt": "use_board", "tab": "team"})
	interactables.append({"id": "shed", "pos": Vector3(0, ground_y(0, SHED_Z) + 1.1, SHED_Z), "r": 1.5, "prompt": "use_shed", "tab": "shop"})
	var gb: Vector3 = GARDEN_AT.bed
	interactables.append({"id": "garden", "pos": Vector3(gb.x, ground_y(gb.x, gb.z) + 0.5, gb.z), "r": 1.5, "prompt": "use_garden", "tab": "garden"})

func _plank_mat(c: Color) -> Material:
	return MeshLib.tex("wood_fine", c)

## The caravan's aluminium skin: the two-tone paint comes from the shell's vertex colours, the
## paint map adds orange peel, scratches and chips, and the shader draws the riveted sheet seams.
func _shell_mat() -> ShaderMaterial:
	var m: ShaderMaterial = MeshLib.tex("paint", Color.WHITE, 0.8, 1.0, 0.15, 1.0, true).duplicate()
	m.shader = load("res://shaders/surface_2s.gdshader")
	m.set_shader_parameter("panel", 0.62)
	return m

func _shed() -> void:
	var gy := ground_y(0.0, SHED_Z)
	var root := Node3D.new()
	root.position = Vector3(0, gy, SHED_Z)
	add_child(root)
	var dark := _plank_mat(Color(0.2, 0.15, 0.11))
	var r := RandomNumberGenerator.new()
	r.seed = 31
	var front := SHED_D * 0.5
	shelter(Vector3(0, gy, SHED_Z + 0.1), Vector3(SHED_W + 0.6, 2.8, SHED_D + 0.6))
	# floor of planks, a little above the ground
	root.add_child(MeshLib.grain(MeshLib.box(Vector3(SHED_W, 0.12, SHED_D), MeshLib.tex("wood_planks", Color(0.34, 0.27, 0.19), 0.85), Vector3(0, 0.06, 0)), 0))
	# back and side walls: vertical boards on a dark backing
	root.add_child(MeshLib.box(Vector3(SHED_W, 2.5, 0.04), dark, Vector3(0, 1.3, -front + 0.02)))
	for s in [-1.0, 1.0]:
		root.add_child(MeshLib.box(Vector3(0.04, 2.5, SHED_D), dark, Vector3(s * (SHED_W * 0.5 - 0.02), 1.3, 0)))
	var x := -SHED_W * 0.5 + 0.1
	while x < SHED_W * 0.5 - 0.05:
		var c := Color(0.36, 0.27, 0.19).lerp(Color(0.46, 0.35, 0.24), r.randf())
		root.add_child(MeshLib.box(Vector3(0.17, 2.48 + r.randf_range(-0.03, 0.02), 0.03), _plank_mat(c), Vector3(x, 1.3, -front - 0.01)))
		x += 0.19
	for s in [-1.0, 1.0]:
		var z := -front + 0.1
		while z < front - 0.05:
			var c := Color(0.36, 0.27, 0.19).lerp(Color(0.46, 0.35, 0.24), r.randf())
			root.add_child(MeshLib.box(Vector3(0.03, 2.48 + r.randf_range(-0.03, 0.02), 0.17), _plank_mat(c), Vector3(s * (SHED_W * 0.5 + 0.01), 1.3, z)))
			z += 0.19
	# corner posts and the beam over the open front
	var post := _plank_mat(Color(0.3, 0.22, 0.15))
	for px in [-SHED_W * 0.5, SHED_W * 0.5, -1.0, 1.0]:
		if absf(px) < 2.0:
			continue
		root.add_child(MeshLib.box(Vector3(0.14, 2.62, 0.14), post, Vector3(px, 1.31, front)))
	root.add_child(MeshLib.box(Vector3(SHED_W + 0.2, 0.18, 0.14), post, Vector3(0, 2.55, front)))
	# corrugated roof, sloping gently to the back, with an overhang
	var roof := Node3D.new()
	roof.position = Vector3(0, 2.72, 0.05)
	roof.rotation.x = 0.07
	root.add_child(roof)
	# overlapping sheets of corrugated iron: most still galvanised, two gone to rust
	var tin := MeshLib.tex("metal", Color(0.55, 0.58, 0.56), 1.2, 1.1, 0.6, 1.0, true)
	var rusty := MeshLib.tex("rust", Color.WHITE, 1.2, 1.0, 0.1, 1.0, true)
	var sheets := 7
	var sw := (SHED_W + 0.7) / sheets
	var sheet := MeshLib.corrugated(sw + 0.08, SHED_D + 0.8)
	for i in sheets:
		var sx := -(SHED_W + 0.7) * 0.5 + (i + 0.5) * sw
		var m := rusty if i == 2 or i == 5 else tin
		roof.add_child(MeshLib.mi(sheet, m, Vector3(sx, 0.012 + 0.004 * (i % 2), 0), Vector3(0, 0, 0.004 * (i % 3 - 1))))
	roof.add_child(MeshLib.box(Vector3(SHED_W + 0.7, 0.02, SHED_D + 0.8), dark, Vector3(0, -0.012, 0)))
	roof.add_child(MeshLib.box(Vector3(SHED_W + 0.7, 0.16, 0.04), post, Vector3(0, -0.06, (SHED_D + 0.8) * 0.5)))
	for s in [-1.0, 1.0]:
		roof.add_child(MeshLib.box(Vector3(0.04, 0.22, SHED_D + 0.8), post, Vector3(s * (SHED_W + 0.7) * 0.5, -0.08, 0)))
	# shelves on the back wall: the tanks stand on the lower one
	var shelf := _plank_mat(Color(0.5, 0.39, 0.27))
	# the top shelf runs the whole wall; the lower one only on the left, the workbench is beside it
	root.add_child(MeshLib.box(Vector3(SHED_W - 0.3, 0.05, 0.55), shelf, Vector3(0, 1.62, -front + 0.33)))
	for bx in [-2.6, -0.5, 2.15, 2.75]:
		root.add_child(MeshLib.box(Vector3(0.05, 0.3, 0.05), post, Vector3(bx, 1.62 - 0.17, -front + 0.08)))
	root.add_child(MeshLib.box(Vector3(2.4, 0.05, 0.55), shelf, Vector3(-1.75, SHELF_Y, -front + 0.33)))
	for bx in [-2.6, -0.75]:
		root.add_child(MeshLib.box(Vector3(0.05, 0.3, 0.05), post, Vector3(bx, SHELF_Y - 0.17, -front + 0.08)))
	for lx in [-2.85, -0.62]:
		root.add_child(MeshLib.box(Vector3(0.06, SHELF_Y, 0.06), post, Vector3(lx, SHELF_Y * 0.5, -front + 0.55)))
	MeshLib.static_box(self, Vector3(2.45, 1.0, 0.6), Vector3(-1.75, gy + 0.5, SHED_Z - front + 0.33))
	_workshop(root, front, gy)
	# on the top shelf: jars, a box of lettuce seed, a field guide, a coil of rope
	var jar := MeshLib.std(Color(0.75, 0.82, 0.8, 1.0), 0.1)
	for i in 6:
		root.add_child(MeshLib.cyl(0.05, 0.05, 0.16, jar, Vector3(-2.4 + i * 0.16, 1.72, -front + 0.3), Vector3.ZERO, 10))
		root.add_child(MeshLib.cyl(0.052, 0.052, 0.025, MeshLib.std([Color(0.7, 0.15, 0.1), Color(0.85, 0.65, 0.15), Color(0.2, 0.4, 0.2)][i % 3], 0.5), Vector3(-2.4 + i * 0.16, 1.81, -front + 0.3), Vector3.ZERO, 10))
	root.add_child(MeshLib.box(Vector3(0.32, 0.22, 0.24), MeshLib.std(Color(0.75, 0.58, 0.35), 0.8), Vector3(-0.9, 1.755, -front + 0.3)))
	root.add_child(MeshLib.box(Vector3(0.24, 0.32, 0.05), MeshLib.std(Color(0.2, 0.35, 0.25), 0.7), Vector3(-0.35, 1.8, -front + 0.2), Vector3(0, 0, 0.1)))
	var rope := TorusMesh.new()
	rope.inner_radius = 0.1
	rope.outer_radius = 0.15
	root.add_child(MeshLib.mi(rope, MeshLib.std(Color(0.7, 0.6, 0.4), 0.9), Vector3(0.6, 1.67, -front + 0.3)))
	root.add_child(MeshLib.box(Vector3(0.2, 0.12, 0.1), MeshLib.std(Color(0.45, 0.28, 0.16), 0.6), Vector3(1.6, 1.705, -front + 0.25)))
	# on the lower shelf: flower pots, seed trays, a toolbox and a watering can
	var clay := MeshLib.tex("terracotta", Color.WHITE, 3.0, 1.0, 0.0, 1.0, true)
	for i in 5:
		var pot := MeshLib.mi(MeshLib.prop("pot"), clay, Vector3(-2.5 + i * 0.2, SHELF_Y + 0.025, -front + 0.3 + (i % 2) * 0.08), Vector3(0, i, 0))
		pot.scale = Vector3.ONE * 0.65
		root.add_child(pot)
	root.add_child(MeshLib.box(Vector3(0.55, 0.06, 0.34), MeshLib.std(Color(0.12, 0.12, 0.12), 0.7), Vector3(-1.2, SHELF_Y + 0.055, -front + 0.33)))
	for k in 6:
		var sprout := MeshLib.sphere(0.03, MeshLib.std(Color(0.3, 0.55, 0.15), 0.8), Vector3(-1.4 + (k % 3) * 0.2, SHELF_Y + 0.1, -front + 0.26 + (k / 3) * 0.14), 6)
		sprout.scale = Vector3(1.0, 0.6, 1.0)
		root.add_child(sprout)
	# the watering can on the floor by the bench, spare buckets by the door
	var can_m := MeshLib.tex("paint", Color(0.3, 0.45, 0.32), 3.0, 0.9, 0.5)
	root.add_child(MeshLib.cyl(0.11, 0.12, 0.26, can_m, Vector3(-2.2, 0.25, -1.35), Vector3.ZERO, 16))
	root.add_child(MeshLib.cyl(0.015, 0.025, 0.36, can_m, Vector3(-2.0, 0.34, -1.35), Vector3(0, 0, -0.9), 8))
	var b := MeshLib.bucket(Color(0.2, 0.45, 0.7))
	b.position = Vector3(-2.5, 0.12, 1.2)
	root.add_child(b)
	var b2 := MeshLib.bucket(Color(0.86, 0.42, 0.12))
	b2.position = Vector3(-2.1, 0.12, 1.3)
	b2.rotation.y = 0.8
	root.add_child(b2)
	# garden tools hung on nails along the left wall, and a coiled hose
	var handle := _plank_mat(Color(0.62, 0.47, 0.3))
	var steel := MeshLib.tex("metal", Color(0.42, 0.42, 0.44), 4.0, 1.0, 0.8)
	var wx := -SHED_W * 0.5 + 0.09
	var spade := Node3D.new()
	spade.position = Vector3(wx, 0.3, 0.2)
	spade.rotation.x = 0.05
	root.add_child(spade)
	spade.add_child(MeshLib.cyl(0.018, 0.018, 1.1, handle, Vector3(0, 0.85, 0), Vector3.ZERO, 6))
	spade.add_child(MeshLib.rbox(Vector3(0.02, 0.28, 0.2), 0.01, steel, Vector3(0, 0.18, 0)))
	spade.add_child(MeshLib.box(Vector3(0.03, 0.03, 0.14), handle, Vector3(0, 1.42, 0)))
	var rake := Node3D.new()
	rake.position = Vector3(wx, 0.4, 0.75)
	rake.rotation.x = -0.04
	root.add_child(rake)
	rake.add_child(MeshLib.cyl(0.016, 0.016, 1.5, handle, Vector3(0, 0.75, 0), Vector3.ZERO, 6))
	rake.add_child(MeshLib.box(Vector3(0.03, 0.03, 0.36), steel, Vector3(0, 1.5, 0)))
	for k in 10:
		rake.add_child(MeshLib.cyl(0.005, 0.004, 0.07, steel, Vector3(0.0, 1.55, -0.16 + k * 0.035), Vector3.ZERO, 4))
	var hose := TorusMesh.new()
	hose.inner_radius = 0.16
	hose.outer_radius = 0.22
	root.add_child(MeshLib.mi(hose, MeshLib.tex("rubber", Color(0.2, 0.5, 0.22), 6.0, 0.6), Vector3(wx + 0.02, 1.35, -0.4), Vector3(0, 0, PI / 2)))
	var hose2 := TorusMesh.new()
	hose2.inner_radius = 0.15
	hose2.outer_radius = 0.21
	root.add_child(MeshLib.mi(hose2, MeshLib.tex("rubber", Color(0.22, 0.54, 0.24), 6.0, 0.6), Vector3(wx + 0.05, 1.32, -0.38), Vector3(0.1, 0, PI / 2)))
	# a bare bulb under the roof and a string of little lights along the front
	var bulb := MeshLib.sphere(0.04, MeshLib.std(Color(1, 0.9, 0.7), 0.2, 0.0, Color(1.0, 0.8, 0.5), 2.5), Vector3(0.2, 2.2, -0.3), 10)
	root.add_child(bulb)
	root.add_child(MeshLib.cyl(0.004, 0.004, 0.42, MeshLib.std(Color(0.1, 0.1, 0.1), 0.5), Vector3(0.2, 2.44, -0.3)))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.2, 2.1, -0.3)
	lamp.light_color = Color(1.0, 0.78, 0.5)
	lamp.light_energy = 1.6
	lamp.omni_range = 6.5
	lamp.omni_attenuation = 1.2
	lamp.shadow_enabled = true
	lamp.light_volumetric_fog_energy = 0.6
	root.add_child(lamp)
	var bead := MeshLib.std(Color(1, 0.85, 0.6), 0.3, 0.0, Color(1.0, 0.72, 0.38), 5.0)
	var wire := MeshLib.std(Color(0.08, 0.08, 0.08), 0.6)
	for i in 17:
		var t := float(i) / 16.0
		var bx := lerpf(-SHED_W * 0.5 - 0.1, SHED_W * 0.5 + 0.1, t)
		var by := 2.42 - 0.16 * sin(fmod(t * 3.0, 1.0) * PI)
		root.add_child(MeshLib.sphere(0.022, bead, Vector3(bx, by, front + 0.12), 8))
		if i < 16:
			var t2 := float(i + 1) / 16.0
			var bx2 := lerpf(-SHED_W * 0.5 - 0.1, SHED_W * 0.5 + 0.1, t2)
			var by2 := 2.42 - 0.16 * sin(fmod(t2 * 3.0, 1.0) * PI)
			if fmod(t2 * 3.0, 1.0) < 0.001:
				by2 = 2.42
			var a := Vector3(bx, by, front + 0.12)
			var c2 := Vector3(bx2, by2, front + 0.12)
			var seg := MeshLib.cyl(0.003, 0.003, a.distance_to(c2), wire, (a + c2) * 0.5, Vector3(0, 0, -PI / 2 + atan2(c2.y - a.y, c2.x - a.x)), 4)
			seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(seg)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 2.3, front + 0.4)
	glow.light_color = Color(1.0, 0.72, 0.42)
	glow.light_energy = 0.7
	glow.omni_range = 5.0
	root.add_child(glow)
	# the hand-painted name board over the front
	var sign_board := MeshLib.box(Vector3(2.3, 0.42, 0.04), _plank_mat(Color(0.82, 0.78, 0.66)), Vector3(0, 2.95, front + 0.12), Vector3(-0.05, 0, 0))
	root.add_child(sign_board)
	var l := Label3D.new()
	l.text = "CSIGABÁZIS"
	l.font = load("res://assets/fonts/Fredoka.ttf")
	l.font_size = 96
	l.pixel_size = 0.0034
	l.modulate = Color(0.45, 0.16, 0.1)
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.position = Vector3(0, 2.95, front + 0.145)
	l.rotation.x = -0.05
	root.add_child(l)
	MeshLib.static_box(self, Vector3(SHED_W, 2.6, 0.2), Vector3(0, gy + 1.3, SHED_Z - front))
	for s in [-1.0, 1.0]:
		MeshLib.static_box(self, Vector3(0.2, 2.6, SHED_D), Vector3(s * SHED_W * 0.5, gy + 1.3, SHED_Z))

## The workbench where the gear gets fixed up: a thick beech top with a vice, a pegboard of
## tools each hanging over its painted outline, a clamp lamp, and odds and ends underneath.
func _workshop(root: Node3D, front: float, gy: float) -> void:
	var bx := 0.8
	var bz := -front + 0.43
	var top_y := 0.95
	var beech := MeshLib.tex_in("wood_fine", Color(0.78, 0.6, 0.4), 1.5, 0.8)
	var frame := MeshLib.tex_in("wood_planks", Color(0.46, 0.34, 0.22), 1.0)
	var steel := MeshLib.tex_in("metal", Color(0.55, 0.56, 0.58), 4.0, 0.8, 0.85)
	var iron := MeshLib.tex_in("paint", Color(0.2, 0.32, 0.4), 3.0, 0.8, 0.5)
	root.add_child(MeshLib.grain(MeshLib.box(Vector3(2.4, 0.07, 0.74), beech, Vector3(bx, top_y - 0.035, bz)), 0))
	root.add_child(MeshLib.box(Vector3(2.4, 0.08, 0.03), frame, Vector3(bx, top_y - 0.1, bz + 0.36)))
	for sx in [-1.12, 1.12]:
		for sz in [-0.3, 0.3]:
			root.add_child(MeshLib.grain(MeshLib.box(Vector3(0.08, top_y - 0.19, 0.08), frame, Vector3(bx + sx, (top_y - 0.19) * 0.5 + 0.12, bz + sz)), 1))
		root.add_child(MeshLib.box(Vector3(0.06, 0.06, 0.6), frame, Vector3(bx + sx, 0.3, bz)))
	root.add_child(MeshLib.grain(MeshLib.box(Vector3(2.3, 0.03, 0.62), frame, Vector3(bx, 0.33, bz)), 0))
	MeshLib.static_box(self, Vector3(2.4, 1.0, 0.75), Vector3(bx, gy + 0.5, SHED_Z + bz))
	# under the bench: a cardboard box, a tin of paint and an extension reel
	root.add_child(MeshLib.box(Vector3(0.5, 0.3, 0.4), MeshLib.tex_in("fabric", Color(0.62, 0.48, 0.32), 2.0), Vector3(bx - 0.6, 0.495, bz - 0.05), Vector3(0, 0.1, 0)))
	root.add_child(MeshLib.cyl(0.1, 0.1, 0.16, MeshLib.tex_in("paint", Color(0.85, 0.82, 0.75), 3.0, 0.8, 0.4), Vector3(bx + 0.2, 0.425, bz + 0.05), Vector3.ZERO, 14))
	root.add_child(MeshLib.cyl(0.101, 0.101, 0.05, MeshLib.tex_in("paint", Color(0.2, 0.42, 0.62), 3.0), Vector3(bx + 0.2, 0.42, bz + 0.05), Vector3.ZERO, 14))
	var reel := MeshLib.cyl(0.13, 0.13, 0.12, MeshLib.tex_in("paint", Color(0.9, 0.62, 0.1), 3.0, 0.8, 0.3), Vector3(bx + 0.72, 0.48, bz), Vector3(PI / 2, 0, 0), 16)
	root.add_child(reel)
	var cord := TorusMesh.new()
	cord.inner_radius = 0.06
	cord.outer_radius = 0.11
	root.add_child(MeshLib.mi(cord, MeshLib.tex_in("rubber", Color(0.12, 0.12, 0.13), 6.0), Vector3(bx + 0.72, 0.48, bz), Vector3(PI / 2, 0, 0)))
	# the vice at the left end, holding a rake head that lost a tine
	var vx := bx - 1.0
	var vz := bz + 0.3
	root.add_child(MeshLib.rbox(Vector3(0.2, 0.1, 0.16), 0.02, iron, Vector3(vx, top_y + 0.05, vz - 0.04)))
	for jz in [-0.02, 0.06]:
		root.add_child(MeshLib.box(Vector3(0.18, 0.09, 0.03), iron, Vector3(vx, top_y + 0.14, vz + jz)))
		root.add_child(MeshLib.box(Vector3(0.17, 0.035, 0.008), steel, Vector3(vx, top_y + 0.17, vz + jz + (0.019 if jz < 0.0 else -0.019))))
	root.add_child(MeshLib.cyl(0.012, 0.012, 0.22, steel, Vector3(vx, top_y + 0.11, vz + 0.17), Vector3(PI / 2, 0, 0), 8))
	root.add_child(MeshLib.cyl(0.008, 0.008, 0.2, steel, Vector3(vx, top_y + 0.11, vz + 0.27), Vector3(0, 0, PI / 2), 6))
	for hx in [-0.1, 0.1]:
		root.add_child(MeshLib.sphere(0.016, steel, Vector3(vx + hx, top_y + 0.11, vz + 0.27), 8))
	var rake_head := Node3D.new()
	rake_head.position = Vector3(vx, top_y + 0.2, vz + 0.02)
	root.add_child(rake_head)
	rake_head.add_child(MeshLib.box(Vector3(0.34, 0.03, 0.025), steel, Vector3(0, 0.0, 0)))
	for k in 9:
		if k == 6:
			continue
		rake_head.add_child(MeshLib.cyl(0.004, 0.003, 0.07, steel, Vector3(-0.15 + k * 0.0375, 0.045, 0.0), Vector3.ZERO, 4))
	# on the bench: a hammer, two screwdrivers, a tape measure, a mug, the red toolbox
	var handle := MeshLib.tex_in("wood_fine", Color(0.7, 0.52, 0.32), 4.0)
	var ham := Node3D.new()
	ham.position = Vector3(bx - 0.45, top_y + 0.02, bz + 0.12)
	ham.rotation.y = 0.5
	root.add_child(ham)
	ham.add_child(MeshLib.grain(MeshLib.cyl(0.014, 0.016, 0.3, handle, Vector3(0, 0, 0), Vector3(0, 0, PI / 2), 8), 1))
	ham.add_child(MeshLib.box(Vector3(0.035, 0.035, 0.11), steel, Vector3(0.16, 0.005, 0)))
	for i in 2:
		var sd := Node3D.new()
		sd.position = Vector3(bx - 0.15 + i * 0.09, top_y + 0.015, bz + 0.2 - i * 0.04)
		sd.rotation.y = -0.3 + i * 0.5
		root.add_child(sd)
		sd.add_child(MeshLib.cyl(0.016, 0.016, 0.1, MeshLib.std([Color(0.85, 0.2, 0.12), Color(0.95, 0.75, 0.1)][i], 0.4), Vector3(0, 0, 0), Vector3(0, 0, PI / 2), 8))
		sd.add_child(MeshLib.cyl(0.004, 0.004, 0.12, steel, Vector3(0.11, 0, 0), Vector3(0, 0, PI / 2), 6))
	root.add_child(MeshLib.cyl(0.035, 0.035, 0.03, MeshLib.std(Color(0.95, 0.78, 0.12), 0.4), Vector3(bx + 0.2, top_y + 0.035, bz + 0.22), Vector3(PI / 2, 0, 0), 14))
	root.add_child(MeshLib.cyl(0.04, 0.036, 0.09, MeshLib.std(Color(0.92, 0.9, 0.84), 0.3), Vector3(bx + 0.55, top_y + 0.045, bz + 0.18), Vector3.ZERO, 12))
	root.add_child(MeshLib.cyl(0.033, 0.033, 0.004, MeshLib.std(Color(0.22, 0.12, 0.05), 0.15), Vector3(bx + 0.55, top_y + 0.085, bz + 0.18), Vector3.ZERO, 12))
	root.add_child(MeshLib.rbox(Vector3(0.5, 0.22, 0.24), 0.015, MeshLib.tex_in("paint", Color(0.7, 0.14, 0.1), 3.0, 0.9, 0.3), Vector3(bx + 0.4, top_y + 0.11, bz - 0.18)))
	root.add_child(MeshLib.box(Vector3(0.52, 0.03, 0.04), MeshLib.tex_in("metal", Color(0.15, 0.15, 0.15), 4.0, 1.0, 0.5), Vector3(bx + 0.4, top_y + 0.235, bz - 0.18)))
	# the pegboard: every tool over its own painted outline, so you'd see at once what's missing
	var board_z := -front + 0.05
	var board := StandardMaterial3D.new()
	board.albedo_texture = _pegboard_tex()
	board.uv1_scale = Vector3(18, 5, 1)
	board.uv1_triplanar = false
	board.roughness = 0.85
	root.add_child(MeshLib.box(Vector3(2.3, 0.56, 0.015), board, Vector3(bx, 1.28, board_z)))
	var outline := MeshLib.std(Color(0.22, 0.16, 0.12), 0.9)
	var hang := func(size: Vector3, mat: Material, pos: Vector3, rot_z := 0.0) -> void:
		root.add_child(MeshLib.box(size + Vector3(0.016, 0.016, 0.0), outline, Vector3(pos.x, pos.y, board_z + 0.009), Vector3(0, 0, rot_z)))
		root.add_child(MeshLib.box(size, mat, Vector3(pos.x, pos.y, board_z + 0.012 + size.z * 0.5), Vector3(0, 0, rot_z)))
	# spanners, smallest to biggest
	for i in 6:
		var h := 0.13 + i * 0.025
		hang.call(Vector3(0.022 + i * 0.003, h, 0.008), steel, Vector3(bx - 1.0 + i * 0.07, 1.45 - h * 0.5, 0))
	# a saw
	hang.call(Vector3(0.5, 0.11, 0.004), steel, Vector3(bx - 0.25, 1.4, 0), -0.04)
	hang.call(Vector3(0.12, 0.1, 0.025), handle, Vector3(bx + 0.06, 1.41, 0))
	# a claw hammer and a mallet
	hang.call(Vector3(0.03, 0.3, 0.03), handle, Vector3(bx + 0.3, 1.27, 0))
	hang.call(Vector3(0.12, 0.035, 0.035), steel, Vector3(bx + 0.3, 1.43, 0))
	hang.call(Vector3(0.03, 0.26, 0.03), handle, Vector3(bx + 0.45, 1.25, 0))
	hang.call(Vector3(0.11, 0.06, 0.06), MeshLib.tex_in("rubber", Color(0.15, 0.15, 0.15), 6.0), Vector3(bx + 0.45, 1.41, 0))
	# pliers, a spirit level, a coil of wire
	hang.call(Vector3(0.025, 0.18, 0.012), MeshLib.std(Color(0.8, 0.15, 0.1), 0.5), Vector3(bx + 0.6, 1.3, 0), 0.12)
	hang.call(Vector3(0.025, 0.18, 0.012), MeshLib.std(Color(0.8, 0.15, 0.1), 0.5), Vector3(bx + 0.64, 1.3, 0), -0.12)
	hang.call(Vector3(0.5, 0.05, 0.03), MeshLib.tex_in("paint", Color(0.95, 0.72, 0.1), 3.0, 0.8, 0.3), Vector3(bx - 0.25, 1.1, 0))
	root.add_child(MeshLib.box(Vector3(0.06, 0.02, 0.005), MeshLib.std(Color(0.55, 0.85, 0.35), 0.1, 0.0, Color(0.4, 0.8, 0.2), 0.4), Vector3(bx - 0.25, 1.1, board_z + 0.044)))
	var wire := TorusMesh.new()
	wire.inner_radius = 0.06
	wire.outer_radius = 0.08
	root.add_child(MeshLib.mi(wire, MeshLib.tex_in("metal", Color(0.72, 0.45, 0.3), 6.0, 0.6, 0.9), Vector3(bx + 0.85, 1.25, board_z + 0.02), Vector3(PI / 2, 0, 0)))
	# the empty outline of the snail tongs: someone has them out tonight
	root.add_child(MeshLib.box(Vector3(0.03, 0.34, 0.002), outline, Vector3(bx + 1.0, 1.25, board_z + 0.009), Vector3(0, 0, 0.06)))
	# a clamp lamp on the back edge, aimed at the work
	var lamp_m := MeshLib.tex_in("paint", Color(0.16, 0.36, 0.3), 3.0, 0.7, 0.4)
	var lx := bx + 0.95
	var lz := bz - 0.3
	root.add_child(MeshLib.cyl(0.05, 0.06, 0.03, lamp_m, Vector3(lx, top_y + 0.015, lz), Vector3.ZERO, 14))
	root.add_child(MeshLib.cyl(0.01, 0.01, 0.42, steel, Vector3(lx - 0.06, top_y + 0.22, lz + 0.02), Vector3(0, 0, 0.3), 6))
	root.add_child(MeshLib.cyl(0.01, 0.01, 0.36, steel, Vector3(lx - 0.26, top_y + 0.44, lz + 0.08), Vector3(0.35, 0, -1.15), 6))
	var head := MeshLib.cyl(0.03, 0.075, 0.13, lamp_m, Vector3(lx - 0.43, top_y + 0.4, lz + 0.15), Vector3(0.4, 0, -0.5), 16)
	root.add_child(head)
	root.add_child(MeshLib.sphere(0.03, MeshLib.std(Color(1, 0.95, 0.85), 0.2, 0.0, Color(1.0, 0.85, 0.6), 4.0), Vector3(lx - 0.45, top_y + 0.36, lz + 0.17), 10))
	var spot := SpotLight3D.new()
	spot.position = Vector3(lx - 0.45, top_y + 0.36, lz + 0.17)
	root.add_child(spot)
	spot.look_at(root.to_global(Vector3(bx - 0.2, top_y, bz + 0.15)), Vector3.UP)
	spot.light_color = Color(1.0, 0.86, 0.62)
	spot.light_energy = 1.4
	spot.spot_range = 2.6
	spot.spot_angle = 48.0
	spot.shadow_enabled = false
	# the hand-painted board on the right wall, over the gear
	var sign_board := MeshLib.box(Vector3(0.04, 0.3, 1.2), _plank_mat(Color(0.82, 0.78, 0.66)), Vector3(SHED_W * 0.5 - 0.07, 2.05, 0.15))
	root.add_child(sign_board)
	var l := Label3D.new()
	l.text = "MŰHELY"
	l.font = load("res://assets/fonts/Fredoka.ttf")
	l.font_size = 72
	l.pixel_size = 0.0034
	l.modulate = Color(0.2, 0.3, 0.22)
	l.shaded = true
	l.double_sided = false
	l.position = Vector3(SHED_W * 0.5 - 0.095, 2.05, 0.15)
	l.rotation.y = -PI / 2
	root.add_child(l)
	# the rail of pegs the gear hangs on (what hangs there depends on what's been bought)
	root.add_child(MeshLib.box(Vector3(0.03, 0.08, 1.9), frame, Vector3(SHED_W * 0.5 - 0.06, 1.62, 0.15)))
	for k in 5:
		root.add_child(MeshLib.cyl(0.012, 0.014, 0.1, frame, Vector3(SHED_W * 0.5 - 0.11, 1.62, -0.6 + k * 0.38), Vector3(0, 0, PI / 2 - 0.25), 6))
	# a slatted boot rack on the floor
	for k in 4:
		root.add_child(MeshLib.box(Vector3(0.42, 0.025, 0.06), frame, Vector3(SHED_W * 0.5 - 0.32, 0.2, -0.5 + k * 0.12 + 0.6)))
	for sz in [0.02, 0.5]:
		root.add_child(MeshLib.box(Vector3(0.42, 0.08, 0.03), frame, Vector3(SHED_W * 0.5 - 0.32, 0.16, sz + 0.1)))
	MeshLib.static_box(self, Vector3(0.5, 1.0, 2.0), Vector3(SHED_W * 0.5 - 0.3, gy + 0.5, SHED_Z + 0.15))

static var _peg: ImageTexture

static func _pegboard_tex() -> ImageTexture:
	if _peg:
		return _peg
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	var base := Color(0.66, 0.53, 0.38)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length()
			var c := base.darkened(0.04 * sin(x * 0.7 + y * 0.3))
			if d < 4.0:
				c = Color(0.16, 0.12, 0.09)
			elif d < 5.5:
				c = base.darkened(0.25)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	_peg = ImageTexture.create_from_image(img)
	return _peg

## What hangs on the pegs and stands on the boot rack: everything the team has bought so far.
func _gear_rack() -> void:
	var gy := ground_y(0.0, SHED_Z)
	var root := Node3D.new()
	root.position = Vector3(SHED_W * 0.5 - 0.15, gy, SHED_Z)
	_home.add_child(root)
	# headlamps: the old grey one, then the brighter ones as they're bought
	var lamps := [Color(0.5, 0.5, 0.48), Color(0.9, 0.5, 0.1), Color(0.95, 0.82, 0.12)]
	for i in 1 + int(Game.lv.lamp):
		var z := -0.74 + i * 0.1
		var band := TorusMesh.new()
		band.inner_radius = 0.075
		band.outer_radius = 0.09
		root.add_child(MeshLib.mi(band, MeshLib.tex_in("fabric", Color(0.15, 0.15, 0.16), 4.0), Vector3(-0.02, 1.52, z), Vector3(0, 0, PI / 2 - 0.15)))
		root.add_child(MeshLib.rbox(Vector3(0.05, 0.05, 0.07), 0.012, MeshLib.std(lamps[i], 0.4, 0.2), Vector3(-0.04, 1.44, z)))
		root.add_child(MeshLib.cyl(0.018, 0.018, 0.01, MeshLib.std(Color(1, 0.97, 0.85), 0.1, 0.0, Color(1, 0.9, 0.6), 0.5 + i), Vector3(-0.068, 1.44, z), Vector3(0, 0, PI / 2), 10))
	# raincoats on the next pegs
	var coats := [Color(0.95, 0.78, 0.1), Color(0.9, 0.42, 0.1)]
	for i in int(Game.lv.coat):
		var z := 0.1 + i * 0.52
		var coat := Node3D.new()
		coat.position = Vector3(-0.08, 1.58, z)
		root.add_child(coat)
		var cm := MeshLib.tex_in("rubber", coats[i], 3.0, 0.7)
		coat.add_child(MeshLib.rbox(Vector3(0.1, 0.75, 0.42), 0.04, cm, Vector3(0, -0.42, 0)))
		coat.add_child(MeshLib.rbox(Vector3(0.12, 0.16, 0.3), 0.05, cm, Vector3(-0.01, -0.02, 0)))
		for sz in [-1.0, 1.0]:
			coat.add_child(MeshLib.rbox(Vector3(0.09, 0.55, 0.1), 0.04, cm, Vector3(-0.01, -0.35, sz * 0.25), Vector3(sz * 0.12, 0, 0)))
		for k in 4:
			coat.add_child(MeshLib.cyl(0.012, 0.012, 0.01, MeshLib.std(Color(0.15, 0.15, 0.15), 0.4), Vector3(-0.055, -0.2 - k * 0.15, 0.03), Vector3(0, 0, PI / 2), 8))
	# boots on the rack: the old ones always, new pairs as they're bought
	var boots := [Color(0.3, 0.22, 0.15), Color(0.2, 0.42, 0.2), Color(0.95, 0.75, 0.1)]
	for i in 1 + int(Game.lv.boots):
		for side in [-1.0, 1.0]:
			var bz: float = 0.12 + i * 0.2 + side * 0.045
			var h := 0.32 if i == 2 else 0.24
			var bm := MeshLib.tex_in("rubber", boots[i], 4.0, 0.7 if i > 0 else 1.0)
			root.add_child(MeshLib.rbox(Vector3(0.09, h, 0.08), 0.03, bm, Vector3(-0.17, 0.215 + h * 0.5, bz)))
			root.add_child(MeshLib.rbox(Vector3(0.24, 0.07, 0.085), 0.03, bm, Vector3(-0.23, 0.25, bz)))

func _fence() -> void:
	var wood: ShaderMaterial = _plank_mat(Color(0.78, 0.76, 0.7)).duplicate()
	wood.set_shader_parameter("grain_fixed", 1)
	var pickets: Array = []
	var rails: Array = []
	var corners := [Vector2(-12, -10), Vector2(12, -10), Vector2(12, 9), Vector2(-12, 9), Vector2(-12, -10)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[i + 1]
		var n := int(a.distance_to(b) / 0.16)
		var yaw := -atan2(b.y - a.y, b.x - a.x)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n)
			if absf(p.y - 9.0) < 0.01 and absf(p.x) < 1.3:
				continue    # the gate
			var h := 0.92 + 0.04 * sin(k * 1.7)
			var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(0.09, h, 0.022)), Vector3(p.x, ground_y(p.x, p.y) + h * 0.5 - 0.05, p.y))
			pickets.append(xf)
		for y in [0.28, 0.72]:
			var mid := (a + b) * 0.5
			rails.append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(a.distance_to(b), 0.07, 0.03)), Vector3(mid.x, ground_y(mid.x, mid.y) + y, mid.y) + Vector3(sin(yaw), 0, cos(yaw)) * 0.03))
	# the fence keeps walkers in the yard; the gate stays open
	var gy := ground_y(0, 0)
	MeshLib.static_box(self, Vector3(24.0, 1.4, 0.15), Vector3(0, gy + 0.7, -10.0))
	MeshLib.static_box(self, Vector3(0.15, 1.4, 19.0), Vector3(12.0, gy + 0.7, -0.5))
	MeshLib.static_box(self, Vector3(0.15, 1.4, 19.0), Vector3(-12.0, gy + 0.7, -0.5))
	for sx in [-1.0, 1.0]:
		MeshLib.static_box(self, Vector3(10.7, 1.4, 0.15), Vector3(sx * 6.65, gy + 0.7, 9.0))
	var bm := BoxMesh.new()
	_scatter(bm, wood, pickets, [], 12.0, 80.0, true)
	_scatter(bm, _plank_mat(Color(0.6, 0.58, 0.52)), rails, [], 30.0, 80.0, false)
	# the gate, standing open
	var gate := Node3D.new()
	_on_ground(gate, 1.25, 9.0, -1.9)
	for k in 7:
		gate.add_child(MeshLib.box(Vector3(0.09, 0.95, 0.022), wood, Vector3(-0.15 - k * 0.16, 0.47, 0)))
	gate.add_child(MeshLib.box(Vector3(1.15, 0.07, 0.03), wood, Vector3(-0.62, 0.3, 0.03)))
	gate.add_child(MeshLib.box(Vector3(1.15, 0.07, 0.03), wood, Vector3(-0.62, 0.75, 0.03)))
	for s in [-1.0, 1.0]:
		add_child(MeshLib.box(Vector3(0.12, 1.2, 0.12), _plank_mat(Color(0.4, 0.32, 0.24)), Vector3(s * 1.3, ground_y(s * 1.3, 9.0) + 0.55, 9.0)))
	# a letter box on the gate post
	var mb := Node3D.new()
	_on_ground(mb, -1.75, 9.25, 0.0)
	mb.add_child(MeshLib.box(Vector3(0.08, 1.1, 0.08), _plank_mat(Color(0.4, 0.32, 0.24)), Vector3(0, 0.55, 0)))
	mb.add_child(MeshLib.rbox(Vector3(0.3, 0.24, 0.36), 0.03, MeshLib.tex("paint", Color(0.2, 0.36, 0.24), 3.0, 1.0, 0.3), Vector3(0, 1.2, 0)))

func _board_stand() -> void:
	var root := Node3D.new()
	_on_ground(root, BOARD.x, BOARD.z, 0.45)
	var post := _plank_mat(Color(0.34, 0.26, 0.18))
	for s in [-1.0, 1.0]:
		root.add_child(MeshLib.box(Vector3(0.1, 2.1, 0.1), post, Vector3(s * 0.92, 1.05, 0)))
	root.add_child(MeshLib.box(Vector3(1.9, 1.15, 0.05), _plank_mat(Color(0.42, 0.32, 0.22)), Vector3(0, 1.38, 0)))
	var roof := MeshLib.box(Vector3(2.15, 0.04, 0.42), _plank_mat(Color(0.28, 0.2, 0.14)), Vector3(0, 2.12, 0.08), Vector3(0.35, 0, 0))
	root.add_child(roof)
	MeshLib.static_box(self, Vector3(2.0, 2.1, 0.3), Vector3(BOARD.x, ground_y(BOARD.x, BOARD.z) + 1.0, BOARD.z), 0.45)

func _bench() -> void:
	var root := Node3D.new()
	_on_ground(root, WALNUT.x + 0.6, WALNUT.y + 1.5, 0.35)
	var wood := _plank_mat(Color(0.45, 0.33, 0.22))
	for i in 3:
		root.add_child(MeshLib.box(Vector3(1.7, 0.035, 0.12), wood, Vector3(0, 0.45, -0.14 + i * 0.14)))
	for i in 2:
		root.add_child(MeshLib.box(Vector3(1.7, 0.12, 0.035), wood, Vector3(0, 0.68 + i * 0.16, -0.24), Vector3(-0.15, 0, 0)))
	for s in [-1.0, 1.0]:
		root.add_child(MeshLib.box(Vector3(0.06, 0.45, 0.42), _plank_mat(Color(0.2, 0.18, 0.16)), Vector3(s * 0.75, 0.225, 0)))
	MeshLib.static_box(self, Vector3(1.7, 0.6, 0.5), Vector3(WALNUT.x + 0.6, ground_y(WALNUT.x, WALNUT.y) + 0.3, WALNUT.y + 1.5), 0.35)

func _lamp_post() -> void:
	var root := Node3D.new()
	_on_ground(root, 2.2, 8.4, 0.0)
	var metal := MeshLib.tex("paint", Color(0.12, 0.13, 0.12), 3.0, 1.0, 0.6)
	root.add_child(MeshLib.cyl(0.05, 0.07, 2.6, metal, Vector3(0, 1.3, 0)))
	root.add_child(MeshLib.box(Vector3(0.5, 0.04, 0.04), metal, Vector3(-0.2, 2.55, 0)))
	var glass := MeshLib.std(Color(1, 0.9, 0.7), 0.2, 0.0, Color(1.0, 0.75, 0.42), 6.0)
	root.add_child(MeshLib.cyl(0.09, 0.12, 0.2, glass, Vector3(-0.42, 2.38, 0), Vector3.ZERO, 8))
	root.add_child(MeshLib.cyl(0.0, 0.17, 0.12, metal, Vector3(-0.42, 2.53, 0), Vector3.ZERO, 8))
	var l := OmniLight3D.new()
	l.position = Vector3(-0.42, 2.3, 0)
	l.light_color = Color(1.0, 0.76, 0.45)
	l.light_energy = 1.3
	l.omni_range = 9.0
	l.shadow_enabled = true
	root.add_child(l)

func _cart() -> void:
	var root := Node3D.new()
	_on_ground(root, 4.6, -3.9, -0.5)
	var wood := _plank_mat(Color(0.5, 0.36, 0.22))
	root.add_child(MeshLib.box(Vector3(1.1, 0.3, 0.7), wood, Vector3(0, 0.55, 0)))
	for s in [-1.0, 1.0]:
		MeshLib.wheel(root, Vector3(0.1, 0.24, s * 0.4), s, 0.8, 0.5, Color(0.55, 0.18, 0.12))
	root.add_child(MeshLib.box(Vector3(0.9, 0.04, 0.04), wood, Vector3(-0.95, 0.62, 0.22), Vector3(0, 0, 0.35)))
	root.add_child(MeshLib.box(Vector3(0.9, 0.04, 0.04), wood, Vector3(-0.95, 0.62, -0.22), Vector3(0, 0, 0.35)))
	for i in 3:
		var sack := MeshLib.sphere(0.16, MeshLib.tex("fabric", Color(0.62, 0.16, 0.1), 5.0), Vector3(-0.3 + i * 0.3, 0.78, 0.05 * i), 14)
		sack.scale = Vector3(1.0, 0.7, 0.9)
		root.add_child(sack)
	MeshLib.static_box(self, Vector3(1.2, 0.8, 0.9), Vector3(4.6, ground_y(4.6, -3.9) + 0.4, -3.9), -0.5)

func _woodpile() -> void:
	var p := Vector2(-4.3, -7.6)
	var root := Node3D.new()
	_on_ground(root, p.x, p.y, PI / 2)
	var bark := MeshLib.tex("bark_furrowed", Color(0.9, 0.85, 0.8), 2.5)
	var ends := MeshLib.tex("wood_fine", Color(0.72, 0.58, 0.4), 4.0)
	for row in 4:
		for i in 7 - row:
			var x := (i - (6 - row) * 0.5) * 0.22
			var y := 0.1 + row * 0.19
			root.add_child(MeshLib.grain(MeshLib.cyl(0.1, 0.11, 0.9, bark, Vector3(x, y, 0), Vector3(PI / 2, 0, 0), 10), 0))
			root.add_child(MeshLib.cyl(0.095, 0.095, 0.01, ends, Vector3(x, y, 0.45), Vector3(PI / 2, 0, 0), 9))
	MeshLib.static_box(self, Vector3(1.0, 0.9, 1.7), Vector3(p.x, ground_y(p.x, p.y) + 0.45, p.y))

func _crates() -> void:
	var green := MeshLib.tex("paint", Color(0.22, 0.45, 0.3), 2.0, 1.3)
	var pos := [Vector3(-3.6, 0, -4.8), Vector3(-3.55, 0.31, -4.78), Vector3(-3.0, 0, -5.0)]
	for i in pos.size():
		var p: Vector3 = pos[i]
		var c := MeshLib.box(Vector3(0.55, 0.3, 0.38), green, Vector3(p.x, ground_y(p.x, p.z) + p.y + 0.15, p.z), Vector3(0, 0.1 * i, 0))
		add_child(c)


# --- the caravan -------------------------------------------------------------------------------

## Half the body's length at a height above its underside: rounded ends, more at the roof.
func _cv_half(y: float) -> float:
	var hl := CV_L * 0.5
	var rb := 0.14
	var rt := 0.6
	if y < rb:
		return hl - rb + sqrt(maxf(0.0, rb * rb - (rb - y) * (rb - y)))
	if y > CV_H - rt:
		var d := y - (CV_H - rt)
		return hl - rt + sqrt(maxf(0.0, rt * rt - d * d))
	return hl

## Two-tone paint: faded mint below a dark stripe, cream above; grime towards the bottom.
func _cv_col(y: float) -> Color:
	var c := Color(0.88, 0.84, 0.72)
	if y < 0.55:
		c = Color(0.4, 0.6, 0.56)
	elif y < 0.61:
		c = Color(0.22, 0.27, 0.27)
	return c.lerp(Color(0.32, 0.3, 0.24), smoothstep(0.35, 0.0, y) * 0.5)

func _cv_quad(st: SurfaceTool, q: Array, n: Vector3, cols: Array, ns := []) -> void:
	var tri := [0, 1, 2, 0, 2, 3]
	if Vector3(q[2] - q[0]).cross(q[1] - q[0]).dot(n) < 0.0:
		tri = [0, 2, 1, 0, 3, 2]
	for k in tri:
		st.set_normal(ns[k] if ns.size() == 4 else n)
		st.set_color(cols[k])
		st.add_vertex(q[k])

## The aluminium body in one mesh: the rounded shell swept across, two flat sides, holes in the
## yard side for the hatch and the door. Heights are above the underside.
func _caravan_shell() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hy0 := HATCH_Y.x - CV_BOTTOM
	var hy1 := HATCH_Y.y - CV_BOTTOM
	var dy0 := CV_FLOOR - CV_BOTTOM + 0.04
	var dy1 := CV_FLOOR - CV_BOTTOM + 0.04 + 1.63
	var ys := [0.0, 0.035, 0.08, 0.14, 0.55, 0.61, dy0, hy0, hy1, dy1]
	for i in 7:
		ys.append(CV_H - 0.6 + 0.6 * float(i + 1) / 7.0)
	ys.sort()
	var uniq: Array = []
	for y in ys:
		if uniq.is_empty() or float(y) - float(uniq[-1]) > 0.004:
			uniq.append(y)
	ys = uniq
	var hw := CV_W * 0.5
	# the outline, anticlockwise: up the back end, across the roof, down the front, along the floor
	var pts: Array = []
	for y in ys:
		pts.append(Vector2(_cv_half(y), y))
	for i in range(ys.size() - 1, -1, -1):
		pts.append(Vector2(-_cv_half(ys[i]), ys[i]))
	var n := pts.size()
	var seg_n: Array = []
	for i in n:
		var t: Vector2 = (pts[(i + 1) % n] - pts[i]).normalized()
		seg_n.append(Vector2(t.y, -t.x))
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		if a.distance_to(b) < 0.001:
			continue
		var sn: Vector2 = seg_n[i]
		var na: Vector2 = (seg_n[(i - 1 + n) % n] + sn).normalized()
		var nb: Vector2 = (seg_n[(i + 1) % n] + sn).normalized()
		# keep hard edges where the shell turns sharply (the floor)
		if na.dot(sn) < 0.9:
			na = sn
		if nb.dot(sn) < 0.9:
			nb = sn
		var c := _cv_col((a.y + b.y) * 0.5)
		var q := [Vector3(a.x, a.y, -hw), Vector3(b.x, b.y, -hw), Vector3(b.x, b.y, hw), Vector3(a.x, a.y, hw)]
		var ns := [Vector3(na.x, na.y, 0), Vector3(nb.x, nb.y, 0), Vector3(nb.x, nb.y, 0), Vector3(na.x, na.y, 0)]
		_cv_quad(st, q, Vector3(sn.x, sn.y, 0), [c, c, c, c], ns)
	# the flat sides, in bands
	for side in [-1.0, 1.0]:
		var z: float = side * hw
		var nrm := Vector3(0, 0, side)
		for i in ys.size() - 1:
			var y0: float = ys[i]
			var y1: float = ys[i + 1]
			var mid := (y0 + y1) * 0.5
			var c := _cv_col(mid)
			var l0 := _cv_half(y0)
			var l1 := _cv_half(y1)
			# the parts of this band to fill, from the back end to the front
			var cuts: Array = []
			if side > 0.0:
				if mid > hy0 and mid < hy1:
					cuts.append(HATCH_X)
				if mid > dy0 and mid < dy1:
					cuts.append(DOOR_X)
			cuts.sort_custom(func(p, q): return p.x < q.x)
			var x_from := -1.0
			var spans: Array = []
			for cut in cuts:
				spans.append([x_from, (cut as Vector2).x])
				x_from = 2.0 + (cut as Vector2).y
			spans.append([x_from, 1.0])
			for sp in spans:
				# -1 / 1 mean the rounded ends; anything else is a straight cut (stored +2 when it closes a hole)
				var xa: float = sp[0]
				var xb: float = sp[1]
				var a0 := -l0 if xa == -1.0 else (xa - 2.0 if xa > 1.5 else xa)
				var a1 := -l1 if xa == -1.0 else (xa - 2.0 if xa > 1.5 else xa)
				var b0 := l0 if xb == 1.0 else xb
				var b1 := l1 if xb == 1.0 else xb
				if b0 - a0 < 0.001 and b1 - a1 < 0.001:
					continue
				_cv_quad(st, [Vector3(a0, y0, z), Vector3(b0, y0, z), Vector3(b1, y1, z), Vector3(a1, y1, z)], nrm, [c, c, c, c])
	return st.commit()

func _caravan() -> void:
	var gy := ground_y(CARAVAN.x, CARAVAN.z)
	var root := Node3D.new()
	root.position = Vector3(CARAVAN.x, gy, CARAVAN.z)
	root.rotation.y = CV_YAW
	add_child(root)
	shelter(root.position, Vector3(CV_L + 0.1, CV_BOTTOM + CV_H + 0.05, CV_W + 0.1), CV_YAW)
	var hw := CV_W * 0.5
	var shell := MeshLib.mi(_caravan_shell(), _shell_mat(), Vector3(0, CV_BOTTOM, 0))
	root.add_child(shell)
	var alu := MeshLib.tex("metal", Color(0.72, 0.73, 0.72), 2.0, 1.25, 0.55)
	var dark := MeshLib.tex("paint", Color(0.07, 0.08, 0.08), 1.5, 0.9, 0.2)
	var glass := MeshLib.std(Color(0.05, 0.07, 0.08), 0.08, 0.2)
	var rubber := MeshLib.tex("rubber", Color(0.07, 0.07, 0.07), 2.0)
	var inside := _panel_mat(Color(0.47, 0.37, 0.27))
	# inside: a lino floor, walls of tongue-and-groove boards, a painted ceiling
	root.add_child(MeshLib.box(Vector3(CV_L - 0.2, 0.04, CV_W - 0.1), MeshLib.tex_in("vinyl", Color.WHITE, 1.6), Vector3(0, CV_FLOOR, 0)))
	root.add_child(MeshLib.grain(MeshLib.box(Vector3(CV_L - 0.3, 1.9, 0.03), inside, Vector3(0, CV_FLOOR + 0.95, -hw + 0.04)), 1))
	root.add_child(MeshLib.box(Vector3(CV_L - 0.6, 0.03, CV_W - 0.1), MeshLib.tex_in("paint", Color(0.82, 0.78, 0.66), 1.0), Vector3(0, CV_BOTTOM + CV_H - 0.06, 0)))
	for e in [-1.0, 1.0]:
		root.add_child(MeshLib.grain(MeshLib.box(Vector3(0.03, 1.6, CV_W - 0.1), inside, Vector3(e * (CV_L * 0.5 - 0.12), CV_FLOOR + 0.8, 0)), 1))
	# the counter under the hatch, with an aluminium trim round the opening
	var hx0 := HATCH_X.x
	var hx1 := HATCH_X.y
	var hcx := (hx0 + hx1) * 0.5
	var hl := hx1 - hx0
	root.add_child(MeshLib.box(Vector3(hl + 0.1, 0.05, 0.56), MeshLib.tex_in("wood_fine", Color(0.55, 0.42, 0.28)), Vector3(hcx, COUNTER_Y - 0.025, COUNTER_Z)))
	root.add_child(MeshLib.box(Vector3(hl + 0.1, 0.04, 0.08), _plank_mat(Color(0.45, 0.33, 0.22)), Vector3(hcx, COUNTER_Y - 0.04, hw + 0.03)))
	for y in [HATCH_Y.x, HATCH_Y.y]:
		root.add_child(MeshLib.box(Vector3(hl + 0.08, 0.04, 0.03), alu, Vector3(hcx, y, hw + 0.01)))
	for x in [hx0, hx1]:
		root.add_child(MeshLib.box(Vector3(0.04, HATCH_Y.y - HATCH_Y.x + 0.04, 0.03), alu, Vector3(x, (HATCH_Y.x + HATCH_Y.y) * 0.5, hw + 0.01)))
	# the hatch flap, propped up as an awning, with a string of little lights along its edge
	var flap := Node3D.new()
	flap.position = Vector3(hcx, HATCH_Y.y + 0.02, hw + 0.02)
	flap.rotation.x = -1.22
	root.add_child(flap)
	var flap_h := HATCH_Y.y - HATCH_Y.x + 0.06
	flap.add_child(MeshLib.box(Vector3(hl + 0.06, flap_h, 0.035), MeshLib.tex("paint", Color(0.88, 0.84, 0.72), 0.8, 1.0, 0.15), Vector3(0, -flap_h * 0.5, 0)))
	flap.add_child(MeshLib.box(Vector3(hl + 0.07, 0.05, 0.045), alu, Vector3(0, -flap_h, 0)))
	var tip := Vector3(0, -flap_h * cos(1.22), flap_h * sin(1.22))
	for x in [hx0 + 0.15, hx1 - 0.15]:
		var top := Vector3(x, HATCH_Y.y + 0.02, hw + 0.02) + tip + Vector3(0, -0.02, -0.03)
		var foot := Vector3(x, HATCH_Y.x - 0.25, hw + 0.03)
		var mid := (top + foot) * 0.5
		var strut := MeshLib.cyl(0.015, 0.015, top.distance_to(foot), alu, mid, Vector3(atan2(top.z - foot.z, top.y - foot.y), 0, 0), 6)
		root.add_child(strut)
	var bead := MeshLib.std(Color(1, 0.85, 0.6), 0.3, 0.0, Color(1.0, 0.72, 0.38), 5.0)
	var edge_y := HATCH_Y.y + 0.02 + tip.y - 0.06
	var edge_z := hw + 0.02 + tip.z
	for i in 15:
		var t := float(i) / 14.0
		var bx := lerpf(hx0 + 0.05, hx1 - 0.05, t)
		root.add_child(MeshLib.sphere(0.02, bead, Vector3(bx, edge_y - 0.07 * sin(fmod(t * 3.0, 1.0) * PI), edge_z), 8))
	# windows: the front, the back end and the far side, dark glass in aluminium frames
	for w in [[Vector3(-CV_L * 0.5 - 0.005, CV_BOTTOM + 1.2, 0), Vector3(0.02, 0.48, 1.3)], [Vector3(CV_L * 0.5 + 0.005, CV_BOTTOM + 1.25, 0), Vector3(0.02, 0.4, 0.9)],
			[Vector3(-1.2, CV_BOTTOM + 1.3, -hw - 0.005), Vector3(1.1, 0.5, 0.02)], [Vector3(1.0, CV_BOTTOM + 1.3, -hw - 0.005), Vector3(0.8, 0.5, 0.02)]]:
		var p: Vector3 = w[0]
		var sz: Vector3 = w[1]
		var on_end := sz.x < 0.1
		# the frame is a little bigger in the wall's plane, the glass stands a little proud of it
		var fsz := Vector3(0.02, sz.y + 0.06, sz.z + 0.06) if on_end else Vector3(sz.x + 0.06, sz.y + 0.06, 0.02)
		var gsz := Vector3(0.035, sz.y, sz.z) if on_end else Vector3(sz.x, sz.y, 0.035)
		root.add_child(MeshLib.box(fsz, alu, p))
		var ssz := Vector3(0.014, fsz.y + 0.03, fsz.z + 0.03) if on_end else Vector3(fsz.x + 0.03, fsz.y + 0.03, 0.014)
		root.add_child(MeshLib.box(ssz, rubber, p))
		root.add_child(MeshLib.box(gsz, glass, p))
	# lace curtains on the far window, seen from inside
	var net := MeshLib.tex_in("fabric", Color(0.92, 0.9, 0.84), 5.0)
	root.add_child(MeshLib.box(Vector3(0.5, 0.46, 0.01), net, Vector3(-1.45, CV_BOTTOM + 1.3, -hw + 0.07)))
	root.add_child(MeshLib.box(Vector3(0.5, 0.46, 0.01), net, Vector3(-0.95, CV_BOTTOM + 1.3, -hw + 0.07)))
	# the door, a step and two pots of red geraniums
	var dcx := (DOOR_X.x + DOOR_X.y) * 0.5
	# the door stands open on its hinge, so anyone can step in
	var dw := DOOR_X.y - DOOR_X.x
	var hinge := Node3D.new()
	hinge.position = Vector3(DOOR_X.y, 0, hw + 0.03)
	hinge.rotation.y = DOOR_OPEN
	root.add_child(hinge)
	var door_paint := MeshLib.tex("paint", Color(0.86, 0.82, 0.7), 0.8, 1.0, 0.15)
	hinge.add_child(MeshLib.box(Vector3(dw, 1.65, 0.035), door_paint, Vector3(-dw * 0.5, CV_FLOOR + 0.04 + 0.825, 0)))
	hinge.add_child(MeshLib.box(Vector3(dw - 0.08, 0.04, 0.045), MeshLib.tex("paint", Color(0.4, 0.6, 0.56), 1.0, 1.0, 0.1), Vector3(-dw * 0.5, CV_FLOOR + 0.6, 0)))
	hinge.add_child(MeshLib.box(Vector3(0.34, 0.4, 0.05), glass, Vector3(-dw * 0.5, CV_FLOOR + 1.3, 0)))
	hinge.add_child(MeshLib.box(Vector3(0.4, 0.46, 0.042), alu, Vector3(-dw * 0.5, CV_FLOOR + 1.3, 0)))
	for side in [-1.0, 1.0]:
		hinge.add_child(MeshLib.box(Vector3(0.11, 0.025, 0.02), alu, Vector3(-dw + 0.1, CV_FLOOR + 0.95, side * 0.032)))
	for hy in [0.35, 1.35]:
		hinge.add_child(MeshLib.cyl(0.012, 0.012, 0.1, alu, Vector3(0.0, CV_FLOOR + hy, 0.0)))
	var mid := hinge.transform * Vector3(-dw * 0.5, 0, 0)
	_cv_solid(Vector3(dw, 2.0, 0.05), mid + Vector3(0, 1.0, 0), DOOR_OPEN)
	# two wooden steps up to the door
	var tread := _plank_mat(Color(0.42, 0.32, 0.22))
	root.add_child(MeshLib.box(Vector3(0.74, 0.17, 0.3), tread, Vector3(dcx, 0.085, hw + 0.47)))
	root.add_child(MeshLib.box(Vector3(0.74, 0.34, 0.3), tread, Vector3(dcx, 0.17, hw + 0.17)))
	for sx in [-1.0, 1.0]:
		root.add_child(MeshLib.box(Vector3(0.04, 0.36, 0.62), _plank_mat(Color(0.33, 0.25, 0.17)), Vector3(dcx + sx * 0.37, 0.17, hw + 0.32)))
	# the coir doormat
	root.add_child(MeshLib.box(Vector3(0.6, 0.012, 0.42), MeshLib.tex("fabric", Color(0.42, 0.3, 0.16), 3.0), Vector3(dcx, 0.006, hw + 0.9)))
	for k in 2:
		var px := DOOR_X.x - 0.45 + k * 1.25
		_potted(root, Vector3(px, 0.0, hw + 0.35), 1.0, k * 2.1, true)
	# running gear: one axle, mudguards, wind-down legs on blocks, the drawbar on its jockey wheel
	for side in [-1.0, 1.0]:
		MeshLib.wheel(root, Vector3(0.2, 0.285, side * (hw + 0.05)), side)
		# a mudguard arched over the wheel
		root.add_child(MeshLib.mi(_arch_mesh(0.37, 0.24, 0.25, PI - 0.25), alu, Vector3(0.2, 0.27, side * (hw + 0.07))))
		for ex in [-CV_L * 0.5 + 0.35, CV_L * 0.5 - 0.35]:
			root.add_child(MeshLib.box(Vector3(0.05, CV_BOTTOM, 0.05), dark, Vector3(ex, CV_BOTTOM * 0.5, side * (hw - 0.15))))
			root.add_child(MeshLib.box(Vector3(0.36, 0.1, 0.22), MeshLib.std(Color(0.55, 0.53, 0.5), 0.9), Vector3(ex, 0.05, side * (hw - 0.15))))
	var nose := Vector3(-CV_L * 0.5 - 1.15, 0.42, 0)
	for side in [-1.0, 1.0]:
		var back := Vector3(-CV_L * 0.5 + 0.1, 0.36, side * 0.55)
		var bar := MeshLib.box(Vector3(back.distance_to(nose), 0.07, 0.06), dark, (back + nose) * 0.5, Vector3(0, atan2(-(nose.z - back.z), nose.x - back.x) + PI, 0))
		root.add_child(bar)
	root.add_child(MeshLib.box(Vector3(0.22, 0.1, 0.12), dark, nose + Vector3(-0.08, 0.02, 0)))
	root.add_child(MeshLib.cyl(0.035, 0.035, 0.42, dark, nose + Vector3(0.25, -0.16, 0)))
	MeshLib.wheel(root, nose + Vector3(0.25, -0.32, 0), 1.0, 0.27)
	root.add_child(MeshLib.box(Vector3(0.3, 0.06, 0.25), _plank_mat(Color(0.4, 0.3, 0.2)), nose + Vector3(0.25, -0.41, 0)))
	# the gas bottle on a plate on the drawbar, strapped down
	root.add_child(MeshLib.box(Vector3(0.36, 0.02, 0.36), dark, nose + Vector3(0.65, 0.0, 0)))
	root.add_child(MeshLib.mi(MeshLib.prop("gas_bottle"), MeshLib.tex("paint", Color(0.7, 0.16, 0.12), 2.0, 1.0, 0.2, 1.0, true), nose + Vector3(0.65, 0.01, 0), Vector3(0, 0.4, 0)))
	root.add_child(MeshLib.mi(MeshLib.prop("gas_valve"), MeshLib.tex("metal", Color(0.75, 0.56, 0.26), 3.0, 0.6, 0.9, 1.0, true), nose + Vector3(0.65, 0.01, 0), Vector3(0, 0.4, 0)))
	var strap := TorusMesh.new()
	strap.inner_radius = 0.143
	strap.outer_radius = 0.149
	strap.rings = 32
	strap.ring_segments = 4
	var strap_mi := MeshLib.mi(strap, MeshLib.tex("fabric", Color(0.12, 0.14, 0.18), 6.0), nose + Vector3(0.65, 0.3, 0))
	strap_mi.scale = Vector3(1, 4.0, 1)
	root.add_child(strap_mi)
	# the back end: tail lights, number plate; an aluminium trim on the stripe; a wall vent
	for side in [-1.0, 1.0]:
		root.add_child(MeshLib.rbox(Vector3(0.04, 0.1, 0.16), 0.02, MeshLib.std(Color(0.6, 0.05, 0.03), 0.3, 0.0, Color(0.7, 0.05, 0.02), 0.6), Vector3(CV_L * 0.5 + 0.01, CV_BOTTOM + 0.2, side * (hw - 0.2))))
		root.add_child(MeshLib.rbox(Vector3(0.04, 0.06, 0.1), 0.015, MeshLib.std(Color(1.0, 0.55, 0.1), 0.3, 0.0, Color(1.0, 0.45, 0.05), 0.3), Vector3(CV_L * 0.5 + 0.01, CV_BOTTOM + 0.2, side * (hw - 0.36))))
		root.add_child(MeshLib.box(Vector3(CV_L - 0.3, 0.02, 0.015), alu, Vector3(0, CV_BOTTOM + 0.58, side * (hw + 0.008))))
	root.add_child(MeshLib.box(Vector3(0.012, 0.11, 0.52), MeshLib.tex("paint", Color(0.94, 0.94, 0.9), 3.0), Vector3(CV_L * 0.5 + 0.015, CV_BOTTOM + 0.12, 0)))
	var cplate := Label3D.new()
	cplate.text = "CSG-007"
	cplate.font = load("res://assets/fonts/Nunito.ttf")
	cplate.font_size = 40
	cplate.pixel_size = 0.0018
	cplate.modulate = Color(0.05, 0.05, 0.05)
	cplate.outline_size = 0
	cplate.shaded = true
	cplate.double_sided = false
	cplate.position = Vector3(CV_L * 0.5 + 0.023, CV_BOTTOM + 0.12, 0)
	cplate.rotation.y = PI / 2
	root.add_child(cplate)
	root.add_child(MeshLib.rbox(Vector3(0.3, 0.16, 0.02), 0.02, MeshLib.tex("paint", Color(0.82, 0.8, 0.72), 2.0), Vector3(-1.6, CV_BOTTOM + 1.85, -hw - 0.01)))
	for k in 4:
		root.add_child(MeshLib.box(Vector3(0.24, 0.012, 0.012), MeshLib.tex("paint", Color(0.3, 0.3, 0.28), 2.0), Vector3(-1.6, CV_BOTTOM + 1.8 + k * 0.032, -hw - 0.022)))
	# a roof light, and a bulb inside so the tanks show at night
	root.add_child(MeshLib.rbox(Vector3(0.5, 0.1, 0.5), 0.03, MeshLib.tex("paint", Color(0.85, 0.85, 0.8), 1.5), Vector3(-0.6, CV_BOTTOM + CV_H + 0.04, 0)))
	root.add_child(MeshLib.box(Vector3(0.4, 0.02, 0.4), MeshLib.std(Color(0.55, 0.55, 0.5, 1.0), 0.2), Vector3(-0.6, CV_BOTTOM + CV_H + 0.095, 0)))
	var bulb := MeshLib.sphere(0.04, MeshLib.std(Color(1, 0.9, 0.7), 0.2, 0.0, Color(1.0, 0.8, 0.5), 2.5), Vector3(hcx, CV_BOTTOM + CV_H - 0.2, 0.1), 10)
	root.add_child(bulb)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(hcx, CV_BOTTOM + CV_H - 0.3, 0.2)
	lamp.light_color = Color(1.0, 0.8, 0.55)
	lamp.light_energy = 1.1
	lamp.omni_range = 4.0
	lamp.omni_attenuation = 1.3
	root.add_child(lamp)
	# a shelf on the far wall: jars of shells, a radio, the logbook, a fern in a pot
	var shelf := MeshLib.tex_in("wood_fine", Color(0.55, 0.42, 0.28))
	root.add_child(MeshLib.box(Vector3(2.6, 0.035, 0.22), shelf, Vector3(-0.5, CV_FLOOR + 1.62, -hw + 0.16)))
	var jar := MeshLib.std(Color(0.75, 0.82, 0.8), 0.1)
	for i in 5:
		root.add_child(MeshLib.cyl(0.045, 0.045, 0.14, jar, Vector3(-1.6 + i * 0.13, CV_FLOOR + 1.71, -hw + 0.15), Vector3.ZERO, 10))
	root.add_child(MeshLib.box(Vector3(0.3, 0.17, 0.12), MeshLib.tex_in("wood_fine", Color(0.45, 0.3, 0.18), 2.0, 0.6), Vector3(-0.6, CV_FLOOR + 1.72, -hw + 0.15)))
	root.add_child(MeshLib.box(Vector3(0.22, 0.05, 0.16), MeshLib.std(Color(0.2, 0.3, 0.45), 0.7), Vector3(0.0, CV_FLOOR + 1.665, -hw + 0.15), Vector3(0, 0.2, 0)))
	var fern := MeshLib.mi(VegLib.fern(), _leaf_mat(0.0), Vector3(0.5, CV_FLOOR + 1.7, -hw + 0.15), Vector3.ZERO, false)
	fern.scale = Vector3.ONE * 0.35
	root.add_child(fern)
	var fpot := MeshLib.mi(MeshLib.prop("pot"), MeshLib.tex("terracotta", Color.WHITE, 4.0, 1.0, 0.0, 0.0, true), Vector3(0.5, CV_FLOOR + 1.637, -hw + 0.15))
	fpot.scale = Vector3.ONE * 0.5
	root.add_child(fpot)
	var fsoil := MeshLib.mi(MeshLib.prop("pot_soil"), MeshLib.tex("mud", Color(0.7, 0.62, 0.55), 6.0, 1.0, 0.0, 0.0, true), fpot.position)
	fsoil.scale = fpot.scale
	root.add_child(fsoil)
	_caravan_inside(root)
	_caravan_extras(root)
	# walls to bump into, with the doorway open
	var ex := CV_L * 0.5
	_cv_solid(Vector3(CV_L, 2.6, 0.12), Vector3(0, 1.3, -hw))
	for e in [-1.0, 1.0]:
		_cv_solid(Vector3(0.12, 2.6, CV_W), Vector3(e * (ex - 0.06), 1.3, 0))
	_cv_solid(Vector3(DOOR_X.x + ex, 2.6, 0.12), Vector3((DOOR_X.x - ex) * 0.5, 1.3, hw))
	_cv_solid(Vector3(ex - DOOR_X.y, 2.6, 0.12), Vector3((DOOR_X.y + ex) * 0.5, 1.3, hw))
	_cv_solid(Vector3(1.4, 1.0, 0.7), Vector3(-ex - 0.75, 0.5, 0))         # the drawbar and the gas bottle
	interactables.append({"id": "tanks", "pos": _cv_world(Vector3((HATCH_X.x + HATCH_X.y) * 0.5, COUNTER_Y + 0.25, COUNTER_Z - 0.05)), "r": 1.0, "prompt": "use_tanks", "tab": "tanks"})

## The caravan lived in: gutters and drip rails, a porch light, road dirt, a hitch lock, the hook-up
## cable on its reel, a water roller, a chock, a camping chair, a flue and a snail on the weathervane;
## inside a clock, fairy lights and a knitted snail on the bench.
func _caravan_extras(root: Node3D) -> void:
	var hw := CV_W * 0.5
	var hl := CV_L * 0.5
	var top := CV_BOTTOM + CV_H
	var alu := MeshLib.tex("metal", Color(0.72, 0.73, 0.72), 2.0, 1.25, 0.55)
	var dark := MeshLib.tex("paint", Color(0.07, 0.08, 0.08), 1.5, 0.9, 0.2)
	var vcm := MeshLib.vc(0.6)
	# gutters along both eaves; drip rails over the far windows and the door
	for s: float in [-1.0, 1.0]:
		root.add_child(MeshLib.box(Vector3(4.0, 0.03, 0.025), alu, Vector3(0, top - 0.03, s * (hw + 0.012))))
	for w in [[-1.2, 1.1], [1.0, 0.8]]:
		root.add_child(MeshLib.box(Vector3(float(w[1]) + 0.14, 0.022, 0.035), alu, Vector3(float(w[0]), CV_BOTTOM + 1.61, -hw - 0.02)))
	var dcx := (DOOR_X.x + DOOR_X.y) * 0.5
	var door_top := CV_FLOOR + 0.04 + 1.65
	root.add_child(MeshLib.box(Vector3(DOOR_X.y - DOOR_X.x + 0.16, 0.022, 0.05), alu, Vector3(dcx, door_top + 0.06, hw + 0.025)))
	# the porch light over the door
	root.add_child(MeshLib.rbox(Vector3(0.2, 0.09, 0.07), 0.02, dark, Vector3(dcx, door_top + 0.17, hw + 0.035)))
	root.add_child(MeshLib.rbox(Vector3(0.17, 0.065, 0.03), 0.015, MeshLib.std(Color(1.0, 0.92, 0.75), 0.4, 0.0, Color(1.0, 0.78, 0.45), 3.0), Vector3(dcx, door_top + 0.17, hw + 0.075)))
	var porch := OmniLight3D.new()
	porch.position = Vector3(dcx, door_top + 0.12, hw + 0.3)
	porch.light_color = Color(1.0, 0.78, 0.5)
	porch.light_energy = 0.7
	porch.omni_range = 3.2
	porch.omni_attenuation = 1.6
	root.add_child(porch)
	# road dirt thrown up behind the wheel and onto the front end by the car towing it
	var dirt := [[Vector3(1.0, CV_BOTTOM + 0.2, hw + 0.02), Vector3(1.4, 0.42, 0.08), 11], [Vector3(-1.55, CV_BOTTOM + 0.16, hw + 0.02), Vector3(1.1, 0.34, 0.08), 12],
			[Vector3(0.9, CV_BOTTOM + 0.2, -hw - 0.02), Vector3(1.6, 0.42, 0.08), 13], [Vector3(-1.5, CV_BOTTOM + 0.16, -hw - 0.02), Vector3(1.3, 0.34, 0.08), 14]]
	for m in dirt:
		root.add_child(TeamCar.mud_decal(m[0], m[1], m[2]))
	root.add_child(TeamCar.mud_decal(Vector3(-hl - 0.03, CV_BOTTOM + 0.25, 0), Vector3(0.12, 0.5, 1.9), 15, true))
	# a bright yellow lock on the hitch, so nobody tows the snails away
	var nose := Vector3(-hl - 1.15, 0.42, 0)
	var yellow := MeshLib.tex("paint", Color(0.95, 0.72, 0.08), 1.5, 0.7, 0.1)
	root.add_child(MeshLib.rbox(Vector3(0.17, 0.13, 0.17), 0.03, yellow, nose + Vector3(-0.1, 0.05, 0)))
	root.add_child(MeshLib.cyl(0.018, 0.018, 0.01, dark, nose + Vector3(-0.1, 0.05, 0.088), Vector3(PI / 2, 0, 0), 10))
	# the hook-up: a socket on the back end, the orange cable across the grass to its reel
	root.add_child(MeshLib.rbox(Vector3(0.03, 0.12, 0.1), 0.015, MeshLib.tex("paint", Color(0.85, 0.85, 0.82), 2.0), Vector3(hl + 0.012, CV_BOTTOM + 0.45, -0.55)))
	var reel_at := Vector3(hl + 0.95, 0.0, -0.95)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshLib.tube_into(st, [Vector3(hl + 0.035, CV_BOTTOM + 0.42, -0.55), Vector3(hl + 0.1, CV_BOTTOM + 0.3, -0.56), Vector3(hl + 0.18, 0.12, -0.58),
			Vector3(hl + 0.28, 0.018, -0.62), Vector3(hl + 0.5, 0.016, -0.7), Vector3(hl + 0.62, 0.02, -0.88), Vector3(hl + 0.75, 0.05, -0.98),
			reel_at + Vector3(-0.12, 0.2, 0.02)], 0.011, 0.011, Color(0.75, 0.16, 0.02), 6)
	root.add_child(MeshLib.mi(st.commit(), vcm))
	var reel := Node3D.new()
	reel.position = reel_at
	reel.rotation.y = 0.5
	root.add_child(reel)
	var orange := MeshLib.tex("paint", Color(0.92, 0.4, 0.08), 1.5, 0.8, 0.1)
	for e: float in [-1.0, 1.0]:
		reel.add_child(MeshLib.cyl(0.17, 0.17, 0.02, orange, Vector3(e * 0.1, 0.19, 0), Vector3(0, 0, PI / 2), 18))
		reel.add_child(MeshLib.box(Vector3(0.02, 0.36, 0.03), dark, Vector3(e * 0.125, 0.18, 0)))
	reel.add_child(MeshLib.cyl(0.12, 0.12, 0.19, MeshLib.tex("rubber", Color(0.75, 0.2, 0.03), 4.0), Vector3(0, 0.19, 0), Vector3(0, 0, PI / 2), 16))
	reel.add_child(MeshLib.cyl(0.015, 0.015, 0.3, dark, Vector3(0, 0.38, 0), Vector3(0, 0, PI / 2), 6))
	_cv_solid(Vector3(0.36, 0.4, 0.36), reel_at + Vector3(0, 0.2, 0))
	# the water roller by the front corner, its handle down on the grass
	var roll_at := Vector3(-hl - 0.35, 0.0, -hw + 0.25)
	var blue := MeshLib.tex("paint", Color(0.12, 0.33, 0.62), 1.5, 0.75, 0.15)
	root.add_child(MeshLib.cyl(0.23, 0.23, 0.42, blue, roll_at + Vector3(0, 0.23, 0), Vector3(PI / 2, 0, 0), 20))
	for e: float in [-1.0, 1.0]:
		root.add_child(MeshLib.cyl(0.2, 0.2, 0.03, MeshLib.tex("paint", Color(0.08, 0.22, 0.45), 1.5, 0.8), roll_at + Vector3(0, 0.23, e * 0.22), Vector3(PI / 2, 0, 0), 20))
	root.add_child(MeshLib.cyl(0.05, 0.05, 0.04, MeshLib.tex("paint", Color(0.85, 0.85, 0.8), 2.0), roll_at + Vector3(0, 0.46, 0), Vector3.ZERO, 10))
	root.add_child(MeshLib.box(Vector3(0.6, 0.02, 0.02), alu, roll_at + Vector3(0.32, 0.13, 0.0), Vector3(0, 0, -0.35)))
	_cv_solid(Vector3(0.5, 0.48, 0.5), roll_at + Vector3(0.05, 0.24, 0))
	# a chock against the wheel
	root.add_child(MeshLib.box(Vector3(0.13, 0.09, 0.17), yellow, Vector3(0.53, 0.045, hw + 0.05), Vector3(0, 0, 0.45)))
	# a folding chair out front, a mug by it
	var chair := Node3D.new()
	chair.position = Vector3(-0.35, 0.0, hw + 1.05)
	chair.rotation.y = 0.35
	root.add_child(chair)
	var canvas := MeshLib.tex("fabric", Color(0.2, 0.42, 0.4), 4.0)
	var cream := MeshLib.tex("fabric", Color(0.9, 0.86, 0.74), 4.0)
	chair.add_child(MeshLib.box(Vector3(0.48, 0.025, 0.42), canvas, Vector3(0, 0.42, 0.02), Vector3(-0.08, 0, 0)))
	chair.add_child(MeshLib.box(Vector3(0.48, 0.5, 0.025), canvas, Vector3(0, 0.68, -0.22), Vector3(-0.25, 0, 0)))
	chair.add_child(MeshLib.box(Vector3(0.48, 0.1, 0.03), cream, Vector3(0, 0.7, -0.225), Vector3(-0.25, 0, 0)))
	for e: float in [-1.0, 1.0]:
		chair.add_child(MeshLib.cyl(0.011, 0.011, 0.62, alu, Vector3(e * 0.25, 0.3, 0.02), Vector3(0.62, 0, 0), 6))
		chair.add_child(MeshLib.cyl(0.011, 0.011, 0.62, alu, Vector3(e * 0.25, 0.3, 0.02), Vector3(-0.62, 0, 0), 6))
		chair.add_child(MeshLib.box(Vector3(0.04, 0.025, 0.4), dark, Vector3(e * 0.27, 0.6, 0.0)))
	chair.add_child(MeshLib.cyl(0.04, 0.035, 0.1, MeshLib.tex("paint", Color(0.75, 0.18, 0.12), 2.0), Vector3(0.38, 0.05, 0.2), Vector3.ZERO, 12))
	_cv_solid(Vector3(0.6, 0.9, 0.6), chair.position + Vector3(0, 0.45, 0))
	# a flue for the heater and the weathervane: a copper snail riding an arrow
	root.add_child(MeshLib.cyl(0.045, 0.045, 0.14, alu, Vector3(-1.35, top + 0.07, -0.5), Vector3.ZERO, 12))
	root.add_child(MeshLib.cyl(0.1, 0.07, 0.05, dark, Vector3(-1.35, top + 0.16, -0.5), Vector3.ZERO, 14))
	# wrought iron, with a copper snail that has gone green at the edges
	var iron := MeshLib.std(Color(0.06, 0.06, 0.06), 0.6, 0.5)
	var copper := MeshLib.std(Color(0.7, 0.42, 0.24), 0.4, 0.7)
	var verd := MeshLib.std(Color(0.3, 0.52, 0.44), 0.6, 0.3)
	var vane := Node3D.new()
	vane.position = Vector3(1.55, top, 0.0)
	root.add_child(vane)
	vane.add_child(MeshLib.cyl(0.06, 0.07, 0.04, iron, Vector3(0, 0.02, 0), Vector3.ZERO, 12))
	vane.add_child(MeshLib.cyl(0.016, 0.02, 0.8, iron, Vector3(0, 0.4, 0), Vector3.ZERO, 8))
	for k in 2:
		vane.add_child(MeshLib.box(Vector3(0.5, 0.018, 0.018), iron, Vector3(0, 0.55, 0), Vector3(0, k * PI / 2, 0)))
	for k in 4:
		var a := k * PI / 2
		vane.add_child(MeshLib.sphere(0.025, iron, Vector3(cos(a) * 0.25, 0.55, sin(a) * 0.25), 8))
	var turn := Node3D.new()
	turn.position = Vector3(0, 0.84, 0)
	turn.rotation.y = 0.7
	vane.add_child(turn)
	turn.add_child(MeshLib.box(Vector3(0.82, 0.022, 0.02), iron, Vector3.ZERO))
	turn.add_child(MeshLib.box(Vector3(0.1, 0.1, 0.016), iron, Vector3(0.41, 0, 0), Vector3(0, 0, PI / 4)))
	turn.add_child(MeshLib.box(Vector3(0.17, 0.18, 0.012), iron, Vector3(-0.37, 0.03, 0), Vector3(0, 0, 0.2)))
	# the snail riding the arrow: foot, head up, horns, and a big shell with its whorls
	turn.add_child(MeshLib.box(Vector3(0.34, 0.05, 0.022), copper, Vector3(0.06, 0.045, 0)))
	turn.add_child(MeshLib.box(Vector3(0.08, 0.1, 0.022), copper, Vector3(0.23, 0.09, 0), Vector3(0, 0, -0.35)))
	for e: float in [-1.0, 1.0]:
		turn.add_child(MeshLib.cyl(0.006, 0.006, 0.1, copper, Vector3(0.27 + e * 0.012, 0.18, 0), Vector3(0, 0, -0.4 + e * 0.15), 5))
		turn.add_child(MeshLib.sphere(0.012, copper, Vector3(0.29 + e * 0.03, 0.225, 0), 6))
	turn.add_child(MeshLib.cyl(0.11, 0.11, 0.026, copper, Vector3(0.02, 0.17, 0), Vector3(PI / 2, 0, 0), 22))
	turn.add_child(MeshLib.cyl(0.075, 0.075, 0.03, verd, Vector3(0.03, 0.168, 0), Vector3(PI / 2, 0, 0), 20))
	turn.add_child(MeshLib.cyl(0.045, 0.045, 0.034, copper, Vector3(0.038, 0.172, 0), Vector3(PI / 2, 0, 0), 16))
	turn.add_child(MeshLib.cyl(0.02, 0.02, 0.038, verd, Vector3(0.044, 0.176, 0), Vector3(PI / 2, 0, 0), 12))
	# inside: a clock between the hatch and the door
	var zi := hw - 0.045
	var cx := (HATCH_X.y + DOOR_X.x) * 0.5
	var clock := Node3D.new()
	clock.position = Vector3(cx, 2.0, zi - 0.02)
	root.add_child(clock)
	clock.add_child(MeshLib.cyl(0.085, 0.085, 0.03, MeshLib.tex_in("wood_fine", Color(0.34, 0.25, 0.16), 1.5), Vector3.ZERO, Vector3(PI / 2, 0, 0), 20))
	clock.add_child(MeshLib.cyl(0.072, 0.072, 0.01, MeshLib.tex_in("paint", Color(0.93, 0.9, 0.8), 1.0), Vector3(0, 0, -0.012), Vector3(PI / 2, 0, 0), 20))
	var ink := MeshLib.tex_in("paint", Color(0.05, 0.05, 0.05), 2.0)
	for h in 12:
		var a := h * TAU / 12.0
		clock.add_child(MeshLib.box(Vector3(0.006, 0.012 if h % 3 else 0.02, 0.004), ink, Vector3(sin(a) * 0.06, cos(a) * 0.06, -0.018), Vector3(0, 0, -a)))
	clock.add_child(MeshLib.box(Vector3(0.008, 0.04, 0.004), ink, Vector3(0.017, 0.01, -0.021), Vector3(0, 0, -2.1)))
	clock.add_child(MeshLib.box(Vector3(0.006, 0.058, 0.004), ink, Vector3(-0.012, 0.025, -0.023), Vector3(0, 0, 0.45)))
	# fairy lights along the far wall under the ceiling
	var bulbs := [Color(1.0, 0.75, 0.4), Color(0.95, 0.45, 0.3), Color(0.6, 0.85, 0.5), Color(1.0, 0.85, 0.55)]
	var wire := SurfaceTool.new()
	wire.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wpts: Array = []
	for i in 19:
		var t := float(i) / 18.0
		var x := lerpf(-2.05, 1.95, t)
		var y := top - 0.13 - 0.07 * sin(fmod(t * 4.0, 1.0) * PI)
		wpts.append(Vector3(x, y, -hw + 0.1))
		if i % 2 == 1:
			var c: Color = bulbs[(i / 2) % bulbs.size()]
			root.add_child(MeshLib.sphere(0.016, MeshLib.std(c, 0.3, 0.0, c, 3.0), Vector3(x, y - 0.02, -hw + 0.1), 8))
	MeshLib.tube_into(wire, wpts, 0.003, 0.003, Color(0.02, 0.03, 0.02), 4)
	root.add_child(MeshLib.mi(wire.commit(), vcm, Vector3.ZERO, Vector3.ZERO, false))
	# a knitted snail sitting on the bench between the cushions
	var ex := CV_L * 0.5 - 0.135
	var plush := Node3D.new()
	plush.position = Vector3(-ex + 0.33, CV_FLOOR + 0.02 + 0.5, 0.2)
	plush.rotation.y = -1.2
	root.add_child(plush)
	var wool := MeshLib.tex_in("fabric", Color(0.55, 0.78, 0.45), 8.0)
	var wool2 := MeshLib.tex_in("fabric", Color(0.88, 0.5, 0.62), 8.0)
	var body := MeshLib.sphere(0.06, wool, Vector3(0, 0.035, 0.02), 12)
	body.scale = Vector3(0.75, 0.6, 2.0)
	plush.add_child(body)
	plush.add_child(MeshLib.sphere(0.045, wool, Vector3(0, 0.075, 0.12), 12))
	var sh := MeshLib.sphere(0.075, wool2, Vector3(0, 0.11, -0.02), 14)
	sh.scale = Vector3(0.55, 1.0, 1.0)
	plush.add_child(sh)
	for e: float in [-1.0, 1.0]:
		plush.add_child(MeshLib.cyl(0.006, 0.006, 0.05, wool, Vector3(e * 0.018, 0.13, 0.13), Vector3(0.3, 0, e * 0.3), 5))
		plush.add_child(MeshLib.sphere(0.011, MeshLib.tex_in("paint", Color(0.03, 0.03, 0.03), 1.0, 0.3), Vector3(e * 0.026, 0.155, 0.14), 8))

## A curved band (part of a tube wall, along z): a mudguard over a wheel.
func _arch_mesh(r: float, w: float, a0: float, a1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	var th := 0.02
	for side in [1.0, -1.0]:
		var rr: float = r + th * 0.5 * side
		for i in n:
			var a := lerpf(a0, a1, float(i) / n)
			var b := lerpf(a0, a1, float(i + 1) / n)
			var na: Vector3 = Vector3(cos(a), sin(a), 0) * side
			var nb: Vector3 = Vector3(cos(b), sin(b), 0) * side
			var p := [Vector3(cos(a) * rr, sin(a) * rr, -w * 0.5), Vector3(cos(b) * rr, sin(b) * rr, -w * 0.5),
				Vector3(cos(b) * rr, sin(b) * rr, w * 0.5), Vector3(cos(a) * rr, sin(a) * rr, w * 0.5)]
			var ns := [na, nb, nb, na]
			var tri := [0, 1, 2, 0, 2, 3]
			if (Vector3(p[1]) - p[0]).cross(Vector3(p[2]) - p[0]).dot(na) > 0.0:
				tri = [0, 2, 1, 0, 3, 2]
			for k in tri:
				st.set_normal(ns[k])
				st.add_vertex(p[k])
	return st.commit()

## Tongue-and-groove boards for the caravan's walls (run the grain up them with MeshLib.grain).
func _panel_mat(c: Color) -> Material:
	return MeshLib.tex_in("wood_planks", c, 1.0)

## A terracotta pot of red geraniums standing at pos (its foot), outdoors or in.
func _potted(parent: Node3D, pos: Vector3, s: float, yaw: float, outdoor: bool) -> void:
	var o := 1.0 if outdoor else 0.0
	for part in [["pot", MeshLib.tex("terracotta", Color.WHITE, 3.0, 1.0, 0.0, o, true)], ["pot_soil", MeshLib.tex("mud", Color(0.7, 0.62, 0.55), 5.0, 1.0, 0.0, o, true)]]:
		var m := MeshLib.mi(MeshLib.prop(part[0]), part[1], pos, Vector3(0, yaw, 0))
		m.scale = Vector3.ONE * s
		parent.add_child(m)
	var plant := MeshLib.mi(MeshLib.prop("geranium"), MeshLib.vc(0.65, 0.0, true), pos + Vector3(0, 0.17 * s, 0), Vector3(0, yaw, 0), false)
	plant.scale = Vector3.ONE * s * 1.25
	parent.add_child(plant)

## A box to bump into, given in the caravan's own frame.
func _cv_solid(size: Vector3, local: Vector3, yaw := 0.0) -> void:
	MeshLib.static_box(self, size, _cv_world(local), CV_YAW + yaw)

func _cv_world(local: Vector3) -> Vector3:
	return Vector3(CARAVAN.x, ground_y(CARAVAN.x, CARAVAN.z), CARAVAN.z) + Basis(Vector3.UP, CV_YAW) * local

## Feet inside the caravan stand on its floor; the steps at the door make a ramp up to it.
func floor_y(x: float, z: float) -> float:
	var gy := ground_y(x, z)
	var d := Vector2(x - CARAVAN.x, z - CARAVAN.z)
	var lx := -d.y
	var lz := d.x
	var hw := CV_W * 0.5
	if absf(x) < SHED_W * 0.5 and absf(z - SHED_Z) < SHED_D * 0.5:
		return gy + 0.12
	if absf(lx) < CV_L * 0.5 - 0.1 and lz > -hw and lz < hw + 0.02:
		return ground_y(CARAVAN.x, CARAVAN.z) + CV_FLOOR + 0.02
	var dcx := (DOOR_X.x + DOOR_X.y) * 0.5
	if absf(lx - dcx) < 0.42 and lz >= hw + 0.02 and lz < hw + 0.66:
		var k := clampf((hw + 0.66 - lz) / 0.64, 0.0, 1.0)
		return lerpf(gy, ground_y(CARAVAN.x, CARAVAN.z) + CV_FLOOR + 0.02, k)
	return gy

## Inside the caravan: panelling round the hatch and the door, a bench under the front window,
## a little kitchen by the door, a table with the logbook, a rug, a poster, coats and boots.
func _caravan_inside(root: Node3D) -> void:
	var hw := CV_W * 0.5
	var ft := CV_FLOOR + 0.02
	var top := CV_BOTTOM + CV_H - 0.075
	var ex := CV_L * 0.5 - 0.135
	var panel := _panel_mat(Color(0.47, 0.37, 0.27))
	var trim := MeshLib.tex_in("wood_fine", Color(0.34, 0.25, 0.16), 1.5)
	var cream := MeshLib.tex_in("paint", Color(0.86, 0.83, 0.74), 1.5)
	var mint := MeshLib.tex_in("paint", Color(0.4, 0.6, 0.56), 1.5)
	var metal := MeshLib.tex_in("metal", Color(0.6, 0.61, 0.6), 3.0, 0.6, 0.8)
	var black := MeshLib.tex_in("paint", Color(0.05, 0.05, 0.05), 2.0)
	var zi := hw - 0.045
	# the yard side seen from inside, round the hatch and the door
	var door_top := CV_FLOOR + 0.04 + 1.63
	for sp in [[-ex, HATCH_X.x, ft, top], [HATCH_X.x, HATCH_X.y, HATCH_Y.y, top], [-ex, HATCH_X.y, ft, HATCH_Y.x],
			[HATCH_X.y, DOOR_X.x, ft, top], [DOOR_X.x, DOOR_X.y, door_top, top], [DOOR_X.y, ex, ft, top]]:
		var x0: float = sp[0]
		var x1: float = sp[1]
		var y0: float = sp[2]
		var y1: float = sp[3]
		if x1 - x0 > 0.01 and y1 - y0 > 0.01:
			root.add_child(MeshLib.grain(MeshLib.box(Vector3(x1 - x0, y1 - y0, 0.03), panel, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, zi)), 1))
	for x in [DOOR_X.x, DOOR_X.y]:
		root.add_child(MeshLib.box(Vector3(0.05, door_top - ft, 0.08), trim, Vector3(x, (ft + door_top) * 0.5, hw - 0.02)))
	root.add_child(MeshLib.box(Vector3(DOOR_X.y - DOOR_X.x + 0.1, 0.05, 0.08), trim, Vector3((DOOR_X.x + DOOR_X.y) * 0.5, door_top, hw - 0.02)))
	# skirting along the floor
	for z in [-hw + 0.06, zi - 0.02]:
		root.add_child(MeshLib.box(Vector3(2.0 * ex, 0.07, 0.02), trim, Vector3(0, ft + 0.035, z)))
	# window panes seen from inside: the dusk sky shows through
	var sky := MeshLib.std(Color(0.1, 0.13, 0.18), 0.1, 0.0, Color(0.2, 0.26, 0.36), 0.7)
	for w in [[Vector3(-1.2, CV_BOTTOM + 1.3, -hw + 0.06), Vector3(1.1, 0.5, 0.012)], [Vector3(1.0, CV_BOTTOM + 1.3, -hw + 0.06), Vector3(0.8, 0.5, 0.012)],
			[Vector3(-ex + 0.005, CV_BOTTOM + 1.2, 0), Vector3(0.012, 0.48, 1.3)], [Vector3(ex - 0.005, CV_BOTTOM + 1.25, 0), Vector3(0.012, 0.4, 0.9)]]:
		var p: Vector3 = w[0]
		var sz: Vector3 = w[1]
		root.add_child(MeshLib.box(sz, sky, p))
		var on_end := sz.x < 0.1
		var fr := Vector3(0.03, sz.y + 0.07, sz.z + 0.07) if on_end else Vector3(sz.x + 0.07, sz.y + 0.07, 0.03)
		var back := Vector3(0.012, 0, 0) * signf(-p.x) if on_end else Vector3(0, 0, -0.012)
		root.add_child(MeshLib.box(fr, trim, p + back))
		var sill := Vector3(0.1, 0.03, sz.z + 0.1) if on_end else Vector3(sz.x + 0.1, 0.03, 0.1)
		var inward := Vector3(0.05 * signf(-p.x), 0, 0) if on_end else Vector3(0, 0, 0.05)
		root.add_child(MeshLib.box(sill, trim, p + Vector3(0, -sz.y * 0.5 - 0.05, 0) + inward))
	# the lace curtains, drawn aside
	var lace := MeshLib.tex_in("fabric", Color(0.93, 0.91, 0.85), 5.0)
	for c in [[-1.7, 0.26], [-0.7, 0.26], [0.66, 0.2], [1.34, 0.2]]:
		for f in 3:
			var cx: float = float(c[0]) + (f - 1) * float(c[1]) * 0.3
			var fold := MeshLib.box(Vector3(float(c[1]) * 0.36, 0.56, 0.012), lace, Vector3(cx, CV_BOTTOM + 1.3, -hw + 0.085 + 0.012 * (f % 2)))
			root.add_child(fold)
	root.add_child(MeshLib.cyl(0.008, 0.008, 2.9, metal, Vector3(-0.35, CV_BOTTOM + 1.6, -hw + 0.09), Vector3(0, 0, PI / 2), 6))
	# the cupboard under the counter, with three doors
	var cab0 := -1.55
	var cab1 := HATCH_X.y + 0.05
	var cz0 := COUNTER_Z - 0.27
	root.add_child(MeshLib.box(Vector3(cab1 - cab0, COUNTER_Y - 0.05 - ft, zi - cz0), cream, Vector3((cab0 + cab1) * 0.5, (ft + COUNTER_Y - 0.05) * 0.5, (cz0 + zi) * 0.5)))
	var dn := 3
	for i in dn:
		var dx := cab0 + (cab1 - cab0) * (i + 0.5) / dn
		var dwid := (cab1 - cab0) / dn - 0.05
		root.add_child(MeshLib.box(Vector3(dwid, COUNTER_Y - ft - 0.16, 0.02), mint, Vector3(dx, (ft + COUNTER_Y - 0.08) * 0.5, cz0 - 0.01)))
		root.add_child(MeshLib.sphere(0.018, metal, Vector3(dx + dwid * 0.38, COUNTER_Y - 0.22, cz0 - 0.03), 8))
	_cv_solid(Vector3(cab1 - cab0, 1.6, zi - cz0 + 0.1), Vector3((cab0 + cab1) * 0.5, 0.8, (cz0 + zi) * 0.5 + 0.05))
	# a bench across the front end, with cushions
	var bx := -ex + 0.29
	root.add_child(MeshLib.box(Vector3(0.58, 0.4, CV_W - 0.12), trim, Vector3(bx, ft + 0.2, 0)))
	root.add_child(MeshLib.box(Vector3(0.56, 0.1, CV_W - 0.16), MeshLib.tex_in("fabric", Color(0.62, 0.3, 0.2), 3.0), Vector3(bx + 0.01, ft + 0.45, 0)))
	root.add_child(MeshLib.box(Vector3(0.12, 0.38, CV_W - 0.16), MeshLib.tex_in("fabric", Color(0.58, 0.27, 0.18), 3.0), Vector3(-ex + 0.07, ft + 0.68, 0)))
	for pc in [[Vector3(bx - 0.05, ft + 0.62, -0.6), Color(0.25, 0.4, 0.55)], [Vector3(bx - 0.08, ft + 0.6, -0.15), Color(0.85, 0.66, 0.22)]]:
		var pil := MeshLib.sphere(0.16, MeshLib.tex_in("fabric", pc[1], 4.0), pc[0], 14)
		pil.scale = Vector3(0.55, 0.85, 1.0)
		pil.rotation.z = 0.3
		root.add_child(pil)
	var blanket := MeshLib.box(Vector3(0.5, 0.03, 0.6), MeshLib.tex_in("fabric", Color(0.3, 0.42, 0.28), 4.0), Vector3(bx + 0.02, ft + 0.515, 0.55), Vector3(0, 0.15, 0))
	root.add_child(blanket)
	_cv_solid(Vector3(0.6, 1.2, CV_W), Vector3(bx, 0.6, 0))
	# a fold-down table by the bench: the logbook, a mug, a magnifier and a spare shell
	var tx := -1.45
	var tz := -hw + 0.36
	root.add_child(MeshLib.box(Vector3(0.72, 0.04, 0.6), MeshLib.tex_in("wood_fine", Color(0.6, 0.46, 0.3)), Vector3(tx, ft + 0.72, tz)))
	root.add_child(MeshLib.cyl(0.025, 0.025, 0.7, metal, Vector3(tx + 0.1, ft + 0.35, tz + 0.08), Vector3.ZERO, 8))
	root.add_child(MeshLib.cyl(0.14, 0.14, 0.015, metal, Vector3(tx + 0.1, ft + 0.008, tz + 0.08), Vector3.ZERO, 12))
	var page := MeshLib.std(Color(0.92, 0.88, 0.76), 0.9)
	for sd in [-1.0, 1.0]:
		root.add_child(MeshLib.box(Vector3(0.14, 0.012, 0.2), page, Vector3(tx - 0.1 + sd * 0.072, ft + 0.75 + 0.006, tz + 0.02), Vector3(0, 0.2, sd * 0.06)))
	root.add_child(MeshLib.box(Vector3(0.3, 0.008, 0.21), MeshLib.std(Color(0.25, 0.32, 0.22), 0.7), Vector3(tx - 0.1, ft + 0.745, tz + 0.02), Vector3(0, 0.2, 0)))
	for li in 5:
		root.add_child(MeshLib.box(Vector3(0.1, 0.002, 0.006), MeshLib.std(Color(0.3, 0.3, 0.4), 0.9), Vector3(tx - 0.03 + 0.0, ft + 0.7625, tz - 0.05 + li * 0.03), Vector3(0, 0.2, 0)))
	var mug := MeshLib.cyl(0.04, 0.036, 0.09, MeshLib.std(Color(0.75, 0.2, 0.15), 0.4), Vector3(tx + 0.22, ft + 0.785, tz - 0.12), Vector3.ZERO, 12)
	root.add_child(mug)
	root.add_child(MeshLib.cyl(0.033, 0.033, 0.005, MeshLib.std(Color(0.2, 0.1, 0.05), 0.2), Vector3(tx + 0.22, ft + 0.825, tz - 0.12), Vector3.ZERO, 12))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.035
	ring.outer_radius = 0.045
	root.add_child(MeshLib.mi(ring, metal, Vector3(tx + 0.12, ft + 0.75, tz + 0.18)))
	root.add_child(MeshLib.box(Vector3(0.1, 0.015, 0.02), black, Vector3(tx + 0.2, ft + 0.75, tz + 0.2), Vector3(0, -0.4, 0)))
	var spare := Snail.make_model(34.0, 0, 0.3)
	spare.position = Vector3(tx - 0.24, ft + 0.74, tz + 0.17)
	spare.rotation.y = 0.8
	root.add_child(spare)
	_cv_solid(Vector3(0.74, 1.2, 0.62), Vector3(tx, 0.6, tz))
	# the little kitchen by the door: cupboard, worktop, sink, two-ring hob with the kettle
	var kx := ex - 0.42
	var kz := -hw + 0.36
	root.add_child(MeshLib.box(Vector3(0.82, 0.84, 0.6), cream, Vector3(kx, ft + 0.42, kz)))
	for i in 2:
		root.add_child(MeshLib.box(Vector3(0.38, 0.7, 0.02), mint, Vector3(kx - 0.2 + i * 0.4, ft + 0.43, kz + 0.305)))
		root.add_child(MeshLib.box(Vector3(0.12, 0.02, 0.02), metal, Vector3(kx - 0.2 + i * 0.4, ft + 0.7, kz + 0.325)))
	root.add_child(MeshLib.box(Vector3(0.86, 0.035, 0.64), MeshLib.tex_in("wood_fine", Color(0.62, 0.48, 0.32)), Vector3(kx, ft + 0.858, kz)))
	root.add_child(MeshLib.box(Vector3(0.34, 0.02, 0.3), metal, Vector3(kx - 0.2, ft + 0.872, kz)))
	root.add_child(MeshLib.box(Vector3(0.28, 0.025, 0.24), MeshLib.std(Color(0.2, 0.21, 0.22), 0.3, 0.7), Vector3(kx - 0.2, ft + 0.874, kz)))
	root.add_child(MeshLib.cyl(0.012, 0.012, 0.2, metal, Vector3(kx - 0.2, ft + 0.98, kz - 0.2), Vector3.ZERO, 6))
	root.add_child(MeshLib.cyl(0.01, 0.01, 0.12, metal, Vector3(kx - 0.2, ft + 1.07, kz - 0.15), Vector3(PI / 2, 0, 0), 6))
	root.add_child(MeshLib.box(Vector3(0.32, 0.02, 0.36), black, Vector3(kx + 0.2, ft + 0.885, kz)))
	for bz in [-0.08, 0.09]:
		root.add_child(MeshLib.cyl(0.065, 0.065, 0.012, MeshLib.tex_in("metal", Color(0.12, 0.12, 0.12), 4.0, 0.7, 0.6), Vector3(kx + 0.2, ft + 0.9, kz + bz), Vector3.ZERO, 14))
	var kettle_m := MeshLib.tex_in("paint", Color(0.2, 0.42, 0.62), 4.0, 0.5, 0.3)
	var kettle := MeshLib.sphere(0.085, kettle_m, Vector3(kx + 0.2, ft + 0.97, kz - 0.08), 14)
	kettle.scale = Vector3(1.0, 0.85, 1.0)
	root.add_child(kettle)
	root.add_child(MeshLib.cyl(0.012, 0.02, 0.1, kettle_m, Vector3(kx + 0.12, ft + 0.99, kz - 0.08), Vector3(0, 0, 0.9), 8))
	var handle := TorusMesh.new()
	handle.inner_radius = 0.045
	handle.outer_radius = 0.058
	root.add_child(MeshLib.mi(handle, black, Vector3(kx + 0.2, ft + 1.05, kz - 0.08), Vector3(PI / 2, 0, 0)))
	# the wall cupboard above, and a light under it
	root.add_child(MeshLib.box(Vector3(0.82, 0.4, 0.32), cream, Vector3(kx, ft + 1.6, -hw + 0.21)))
	for i in 2:
		root.add_child(MeshLib.box(Vector3(0.38, 0.34, 0.02), mint, Vector3(kx - 0.2 + i * 0.4, ft + 1.6, -hw + 0.375)))
	var under := OmniLight3D.new()
	under.position = Vector3(kx, ft + 1.32, kz + 0.1)
	under.light_color = Color(1.0, 0.82, 0.6)
	under.light_energy = 0.45
	under.omni_range = 2.2
	root.add_child(under)
	_cv_solid(Vector3(0.84, 1.2, 0.62), Vector3(kx, 0.6, kz))
	# a striped rag rug down the middle
	var rug_cols := [Color(0.55, 0.2, 0.16), Color(0.85, 0.75, 0.5), Color(0.22, 0.32, 0.45), Color(0.55, 0.2, 0.16), Color(0.36, 0.46, 0.3)]
	for i in 11:
		var c: Color = rug_cols[i % rug_cols.size()]
		root.add_child(MeshLib.box(Vector3(0.21, 0.008, 0.72), MeshLib.tex_in("fabric", c, 4.0), Vector3(-1.0 + i * 0.21, ft + 0.004, 0.0)))
	# a hand-drawn snail poster between the windows
	var px := -0.03
	var py := CV_BOTTOM + 1.12
	var pz := -hw + 0.075
	root.add_child(MeshLib.box(Vector3(0.42, 0.56, 0.006), MeshLib.std(Color(0.9, 0.85, 0.7), 0.9), Vector3(px, py, pz)))
	var ink := MeshLib.std(Color(0.42, 0.26, 0.14), 0.8)
	for i in 26:
		var a := float(i) * 0.42
		var r := 0.012 + 0.0042 * a
		root.add_child(MeshLib.box(Vector3(0.012, 0.012, 0.004), ink, Vector3(px + 0.03 + cos(a) * r, py + 0.07 + sin(a) * r, pz + 0.005)))
	var foot := MeshLib.sphere(0.1, MeshLib.std(Color(0.6, 0.48, 0.34), 0.8), Vector3(px - 0.03, py - 0.04, pz + 0.004), 10)
	foot.scale = Vector3(1.4, 0.22, 0.04)
	root.add_child(foot)
	var cap := Label3D.new()
	cap.text = "Helix pomatia"
	cap.font = load("res://assets/fonts/Fredoka.ttf")
	cap.font_size = 32
	cap.pixel_size = 0.0011
	cap.modulate = Color(0.3, 0.2, 0.12)
	cap.outline_size = 0
	cap.shaded = true
	cap.double_sided = false
	cap.position = Vector3(px, py - 0.2, pz + 0.006)
	root.add_child(cap)
	for k in 2:
		root.add_child(MeshLib.sphere(0.008, MeshLib.std(Color(0.75, 0.1, 0.08), 0.4), Vector3(px + (k * 2 - 1) * 0.18, py + 0.25, pz + 0.008), 6))
	# coats on hooks by the door, boots under them, a broom in the corner
	var hook_z := 0.74
	root.add_child(MeshLib.box(Vector3(0.03, 0.05, 0.5), trim, Vector3(ex - 0.02, ft + 1.5, hook_z)))
	var coat := MeshLib.box(Vector3(0.09, 0.72, 0.3), MeshLib.tex_in("rubber", Color(0.86, 0.66, 0.12), 2.0, 0.7), Vector3(ex - 0.07, ft + 1.1, hook_z - 0.08))
	root.add_child(coat)
	var hood := MeshLib.sphere(0.1, MeshLib.tex_in("rubber", Color(0.86, 0.66, 0.12), 2.0, 0.7), Vector3(ex - 0.08, ft + 1.43, hook_z - 0.08), 10)
	hood.scale = Vector3(0.7, 0.8, 1.0)
	root.add_child(hood)
	root.add_child(MeshLib.box(Vector3(0.05, 0.6, 0.12), MeshLib.tex_in("fabric", Color(0.7, 0.18, 0.14), 4.0), Vector3(ex - 0.05, ft + 1.2, hook_z + 0.15)))
	for b in 2:
		var bz := hook_z - 0.15 + b * 0.16
		root.add_child(MeshLib.cyl(0.05, 0.055, 0.3, MeshLib.tex_in("rubber", Color(0.16, 0.3, 0.16), 3.0, 0.7), Vector3(ex - 0.12, ft + 0.15, bz), Vector3.ZERO, 10))
		root.add_child(MeshLib.box(Vector3(0.2, 0.06, 0.1), MeshLib.tex_in("rubber", Color(0.16, 0.3, 0.16), 3.0, 0.7), Vector3(ex - 0.17, ft + 0.03, bz)))
	var broom := Node3D.new()
	broom.position = Vector3(HATCH_X.y + 0.12, ft, zi - 0.1)
	broom.rotation.x = -0.12
	root.add_child(broom)
	broom.add_child(MeshLib.cyl(0.014, 0.014, 1.2, MeshLib.tex_in("wood_fine", Color(0.62, 0.48, 0.3)), Vector3(0, 0.75, 0), Vector3.ZERO, 6))
	broom.add_child(MeshLib.box(Vector3(0.22, 0.16, 0.05), MeshLib.tex_in("fabric", Color(0.72, 0.6, 0.3), 5.0), Vector3(0, 0.1, 0)))
	# a shade on the ceiling bulb
	var shade := MeshLib.cyl(0.05, 0.17, 0.12, MeshLib.std(Color(0.9, 0.86, 0.72), 0.6, 0.0, Color(1.0, 0.8, 0.5), 0.35), Vector3((HATCH_X.x + HATCH_X.y) * 0.5, CV_BOTTOM + CV_H - 0.17, 0.1), Vector3.ZERO, 16)
	root.add_child(shade)

# --- what changes: the garden, the tanks and their snails, the map board ----------------------

func refresh_home() -> void:
	if _home == null:
		return
	for c in _home.get_children():
		c.queue_free()
	_kept.clear()
	if Game.garden.has("bed"):
		_bed(GARDEN_AT.bed)
	if Game.garden.has("barrel"):
		_barrel(GARDEN_AT.barrel)
	if Game.garden.has("compost"):
		_compost(GARDEN_AT.compost)
	if Game.garden.has("glass"):
		_greenhouse(GARDEN_AT.glass)
	_tanks()
	_map_pins()
	_gear_rack()

func _bed(p: Vector3) -> void:
	var root := Node3D.new()
	root.position = Vector3(p.x, ground_y(p.x, p.z), p.z)
	root.rotation.y = 0.05
	_home.add_child(root)
	var wood := _plank_mat(Color(0.42, 0.3, 0.2))
	var seam := _plank_mat(Color(0.2, 0.14, 0.09))
	for s in [-1.0, 1.0]:
		# two boards a side, a dark seam between them
		for k in 2:
			var tone := _plank_mat(Color(0.42, 0.3, 0.2).lerp(Color(0.5, 0.38, 0.26), float(k) * 0.5 + 0.2 * s))
			root.add_child(MeshLib.box(Vector3(2.6, 0.15, 0.06), tone, Vector3(0, 0.08 + k * 0.16, s * 0.62)))
			root.add_child(MeshLib.box(Vector3(0.06, 0.15, 1.3), tone, Vector3(s * 1.3, 0.08 + k * 0.16, 0)))
		root.add_child(MeshLib.box(Vector3(2.62, 0.012, 0.062), seam, Vector3(0, 0.16, s * 0.62)))
		root.add_child(MeshLib.box(Vector3(0.062, 0.012, 1.32), seam, Vector3(s * 1.3, 0.16, 0)))
		# a cap rail to sit on
		root.add_child(MeshLib.box(Vector3(2.72, 0.035, 0.12), wood, Vector3(0, 0.335, s * 0.64)))
		root.add_child(MeshLib.box(Vector3(0.12, 0.035, 1.4), wood, Vector3(s * 1.32, 0.335, 0)))
		for z in [-1.0, 1.0]:
			root.add_child(MeshLib.box(Vector3(0.09, 0.4, 0.09), seam, Vector3(s * 1.3, 0.18, z * 0.62)))
	root.add_child(MeshLib.box(Vector3(2.56, 0.04, 1.2), MeshLib.tex("mud", Color(0.6, 0.55, 0.5), 2.0), Vector3(0, 0.28, 0)))
	# the soil is not flat: little ridges along the rows
	var soil := MeshLib.tex("mud", Color(0.75, 0.68, 0.62), 2.0)
	for k in 2:
		var ridge := MeshLib.sphere(0.5, soil, Vector3(0, 0.29, -0.3 + k * 0.6), 12)
		ridge.scale = Vector3(2.4, 0.06, 0.32)
		root.add_child(ridge)
	# a name stake and a watering can on the corner
	root.add_child(MeshLib.box(Vector3(0.02, 0.32, 0.02), wood, Vector3(-1.15, 0.42, 0.5)))
	root.add_child(MeshLib.box(Vector3(0.16, 0.08, 0.012), _plank_mat(Color(0.86, 0.8, 0.66)), Vector3(-1.15, 0.56, 0.51)))
	var tag := Label3D.new()
	tag.text = Game.t("lettuce_tag")
	tag.font = load("res://assets/fonts/Fredoka.ttf")
	tag.font_size = 28
	tag.pixel_size = 0.0012
	tag.modulate = Color(0.25, 0.18, 0.1)
	tag.outline_size = 0
	tag.shaded = true
	tag.double_sided = false
	tag.position = Vector3(-1.15, 0.56, 0.518)
	root.add_child(tag)
	var can := Node3D.new()
	can.position = Vector3(1.55, 0, 0.75)
	can.rotation.y = 0.6
	root.add_child(can)
	var zinc := MeshLib.tex("metal", Color(0.55, 0.58, 0.56), 3.0, 1.0, 0.8)
	can.add_child(MeshLib.cyl(0.13, 0.14, 0.3, zinc, Vector3(0, 0.15, 0), Vector3.ZERO, 16))
	can.add_child(MeshLib.cyl(0.02, 0.03, 0.45, zinc, Vector3(0.24, 0.28, 0), Vector3(0, 0, -0.9), 8))
	can.add_child(MeshLib.cyl(0.05, 0.03, 0.05, zinc, Vector3(0.42, 0.42, 0), Vector3(0, 0, -0.9), 10))
	var hnd := TorusMesh.new()
	hnd.inner_radius = 0.1
	hnd.outer_radius = 0.12
	can.add_child(MeshLib.mi(hnd, zinc, Vector3(-0.02, 0.32, 0), Vector3(PI / 2, 0, 0)))
	var lm := _lettuce_mesh()
	var mat := MeshLib.vc(0.6)
	for i in 10:
		var lx := -1.0 + (i % 5) * 0.5
		var lz := -0.3 + (i / 5) * 0.6
		var m := MeshLib.mi(lm, mat, Vector3(lx, 0.29, lz), Vector3(0, i * 1.7, 0))
		m.scale = Vector3.ONE * (0.85 + 0.3 * sin(i * 2.3))
		root.add_child(m)

func _lettuce_mesh() -> ArrayMesh:
	var key := "lettuce"
	if MeshLib._cache.has(key):
		return MeshLib._cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for i in 14:
		var a := TAU * i / 7.0 + r.randf() * 0.4
		var ring := 0 if i < 7 else 1
		var tilt := 0.9 - 0.45 * ring
		var d := Vector3(cos(a) * sin(tilt), cos(tilt), sin(a) * sin(tilt))
		var c := (0.05 - ring * 0.025) * Vector3(cos(a), 0, sin(a)) + Vector3(0, 0.05 + ring * 0.03, 0)
		var col := Color(0.35, 0.62, 0.16).lerp(Color(0.62, 0.82, 0.3), ring * 0.7 + r.randf() * 0.2)
		MeshLib.ellipsoid_into(st, c + d * 0.05, Vector3(0.07, 0.012, 0.055), col, 8, Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, tilt))
	MeshLib.ellipsoid_into(st, Vector3(0, 0.07, 0), Vector3(0.045, 0.04, 0.045), Color(0.7, 0.86, 0.4), 8)
	st.generate_normals()
	var m := st.commit()
	MeshLib._cache[key] = m
	return m

func _barrel(p: Vector3) -> void:
	var root := Node3D.new()
	root.position = Vector3(p.x, ground_y(p.x, p.z), p.z)
	_home.add_child(root)
	var wood := _plank_mat(Color(0.4, 0.27, 0.16))
	var hoop := MeshLib.tex("rust", Color(0.55, 0.5, 0.48), 4.0, 1.0, 0.3)
	# on two bricks, staves with dark gaps, a brass tap near the bottom
	var brick := MeshLib.tex("terracotta", Color(0.85, 0.62, 0.55), 2.5)
	for bx in [-0.14, 0.14]:
		root.add_child(MeshLib.box(Vector3(0.12, 0.07, 0.25), brick, Vector3(bx, 0.035, 0)))
	root.add_child(MeshLib.cyl(0.36, 0.33, 0.95, wood, Vector3(0, 0.545, 0), Vector3.ZERO, 18))
	var gap := _plank_mat(Color(0.18, 0.11, 0.06))
	for k in 16:
		var a := TAU * k / 16.0
		root.add_child(MeshLib.box(Vector3(0.008, 0.93, 0.012), gap, Vector3(cos(a) * 0.35, 0.545, sin(a) * 0.35), Vector3(0, -a, 0.0)))
	var brass := MeshLib.tex("metal", Color(0.75, 0.56, 0.26), 4.0, 0.6, 0.9)
	root.add_child(MeshLib.cyl(0.02, 0.02, 0.1, brass, Vector3(0, 0.24, 0.37), Vector3(PI / 2, 0, 0), 8))
	root.add_child(MeshLib.cyl(0.015, 0.015, 0.06, brass, Vector3(0, 0.21, 0.42), Vector3.ZERO, 8))
	root.add_child(MeshLib.box(Vector3(0.06, 0.012, 0.015), brass, Vector3(0, 0.27, 0.41)))
	# a half lid of boards
	var lid := Node3D.new()
	lid.position = Vector3(0.1, 1.03, 0.05)
	lid.rotation = Vector3(0.0, 0.4, 0.05)
	root.add_child(lid)
	for k in 3:
		lid.add_child(MeshLib.box(Vector3(0.2, 0.025, 0.62 - abs(k - 1) * 0.16), wood, Vector3(-0.2 + k * 0.21, 0, 0)))
	for y in [0.22, 0.57, 0.89]:
		var t := TorusMesh.new()
		t.inner_radius = 0.35
		t.outer_radius = 0.375
		root.add_child(MeshLib.mi(t, hoop, Vector3(0, y, 0)))
	root.add_child(MeshLib.cyl(0.33, 0.33, 0.02, MeshLib.std(Color(0.03, 0.05, 0.05), 0.04), Vector3(0, 0.97, 0), Vector3.ZERO, 18))
	# the downpipe from the shed roof
	var pipe := MeshLib.tex("metal", Color(0.5, 0.52, 0.5), 4.0, 1.0, 0.7)
	root.add_child(MeshLib.cyl(0.045, 0.045, 1.9, pipe, Vector3(-0.12, 1.85, -0.02)))
	root.add_child(MeshLib.cyl(0.045, 0.045, 0.3, pipe, Vector3(-0.05, 0.95, 0.0), Vector3(0, 0, -0.6)))
	MeshLib.static_cyl(self, 0.38, 1.0, root.position + Vector3(0, 0.5, 0))

func _compost(p: Vector3) -> void:
	var root := Node3D.new()
	root.position = Vector3(p.x, ground_y(p.x, p.z), p.z)
	root.rotation.y = -0.2
	_home.add_child(root)
	var wood := _plank_mat(Color(0.38, 0.3, 0.2))
	for y in 5:
		for s in [-1.0, 1.0]:
			root.add_child(MeshLib.box(Vector3(1.3, 0.12, 0.04), wood, Vector3(0, 0.1 + y * 0.18, s * 0.6)))
			root.add_child(MeshLib.box(Vector3(0.04, 0.12, 1.2), wood, Vector3(s * 0.65, 0.1 + y * 0.18, 0)))
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			root.add_child(MeshLib.box(Vector3(0.07, 1.0, 0.07), _plank_mat(Color(0.28, 0.22, 0.15)), Vector3(cx * 0.65, 0.5, cz * 0.6)))
	var heap := MeshLib.sphere(0.6, MeshLib.tex("litter", Color(0.7, 0.62, 0.55), 2.0), Vector3(0, 0.55, 0), 16)
	heap.scale = Vector3(1.0, 0.55, 0.95)
	root.add_child(heap)
	# lumps of fresh scraps on top: peel, an eggshell, a cabbage leaf
	for sc in [[Vector3(0.15, 0.86, 0.1), Color(0.9, 0.5, 0.12), 0.06], [Vector3(-0.2, 0.84, -0.05), Color(0.92, 0.9, 0.82), 0.035],
			[Vector3(0.05, 0.87, -0.22), Color(0.45, 0.62, 0.25), 0.08], [Vector3(-0.1, 0.85, 0.25), Color(0.32, 0.2, 0.1), 0.09]]:
		var lump := MeshLib.sphere(float(sc[2]), MeshLib.std(sc[1], 0.8), sc[0], 8)
		lump.scale = Vector3(1.2, 0.45, 1.0)
		root.add_child(lump)
	# a garden fork leaning on the front
	var fork := Node3D.new()
	fork.position = Vector3(0.45, 0.0, 0.72)
	fork.rotation = Vector3(-0.28, 0.0, 0.08)
	root.add_child(fork)
	var steel := MeshLib.tex("metal", Color(0.4, 0.4, 0.42), 4.0, 1.0, 0.8)
	fork.add_child(MeshLib.cyl(0.018, 0.018, 0.95, _plank_mat(Color(0.6, 0.45, 0.28)), Vector3(0, 0.75, 0), Vector3.ZERO, 6))
	fork.add_child(MeshLib.box(Vector3(0.16, 0.03, 0.02), steel, Vector3(0, 0.27, 0)))
	for k in 4:
		fork.add_child(MeshLib.cyl(0.006, 0.004, 0.24, steel, Vector3(-0.06 + k * 0.04, 0.15, 0), Vector3.ZERO, 5))
	for i in 6:
		var leaf := MeshLib.box(Vector3(0.12, 0.01, 0.07), MeshLib.std([Color(0.5, 0.6, 0.2), Color(0.6, 0.4, 0.15)][i % 2], 0.8), Vector3(randf_range(-0.4, 0.4), 0.84 + randf_range(-0.04, 0.03), randf_range(-0.35, 0.35)), Vector3(0, i, 0.2))
		root.add_child(leaf)
	MeshLib.static_box(self, Vector3(1.3, 1.0, 1.2), root.position + Vector3(0, 0.5, 0), -0.2)

func _greenhouse(p: Vector3) -> void:
	var root := Node3D.new()
	root.position = Vector3(p.x, ground_y(p.x, p.z), p.z)
	root.rotation.y = -0.15
	_home.add_child(root)
	var frame := MeshLib.tex("paint", Color(0.9, 0.9, 0.88), 3.0, 0.9, 0.2)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.82, 0.92, 0.95, 0.16)
	glass.roughness = 0.08
	glass.metallic_specular = 0.8
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var w := 2.4
	var d := 3.0
	var h := 1.7
	for x in [-w / 2, w / 2]:
		for z in [-d / 2, 0.0, d / 2]:
			root.add_child(MeshLib.box(Vector3(0.05, h, 0.05), frame, Vector3(x, h / 2, z)))
	for s in [-1.0, 1.0]:
		root.add_child(MeshLib.box(Vector3(0.02, h, d), glass, Vector3(s * w / 2, h / 2, 0)))
		var pane := MeshLib.box(Vector3(w * 0.56, 0.02, d), glass, Vector3(s * w * 0.25, h + 0.32, 0), Vector3(0, 0, s * -0.5))
		root.add_child(pane)
		root.add_child(MeshLib.box(Vector3(w * 0.56, 0.04, 0.05), frame, Vector3(s * w * 0.25, h + 0.33, d / 2), Vector3(0, 0, s * -0.5)))
		root.add_child(MeshLib.box(Vector3(w * 0.56, 0.04, 0.05), frame, Vector3(s * w * 0.25, h + 0.33, -d / 2), Vector3(0, 0, s * -0.5)))
	root.add_child(MeshLib.box(Vector3(w, h, 0.02), glass, Vector3(0, h / 2, -d / 2)))
	root.add_child(MeshLib.box(Vector3(0.06, 0.06, d), frame, Vector3(0, h + 0.6, 0)))
	# glazing bars, a door with a handle, the ridge cap
	for s in [-1.0, 1.0]:
		for k in 5:
			root.add_child(MeshLib.box(Vector3(0.025, h, 0.025), frame, Vector3(s * w / 2, h / 2, -d / 2 + k * d / 4.0)))
		root.add_child(MeshLib.box(Vector3(0.04, 0.04, d), frame, Vector3(s * w / 2, h, 0)))
		root.add_child(MeshLib.box(Vector3(0.04, 0.04, d), frame, Vector3(s * w / 2, 0.55, 0)))
	for x in [-w / 2, -w / 4, w / 4, w / 2]:
		root.add_child(MeshLib.box(Vector3(0.025, h, 0.025), frame, Vector3(x, h / 2, -d / 2)))
	var door := Node3D.new()
	door.position = Vector3(-0.35, 0, d / 2)
	door.rotation.y = -0.5
	root.add_child(door)
	door.add_child(MeshLib.box(Vector3(0.7, h - 0.05, 0.02), glass, Vector3(0.35, h / 2, 0)))
	for x in [0.0, 0.7]:
		door.add_child(MeshLib.box(Vector3(0.035, h - 0.05, 0.035), frame, Vector3(x, h / 2, 0)))
	for y in [0.03, h / 2, h - 0.05]:
		door.add_child(MeshLib.box(Vector3(0.7, 0.035, 0.035), frame, Vector3(0.35, y, 0)))
	door.add_child(MeshLib.box(Vector3(0.03, 0.1, 0.03), MeshLib.std(Color(0.2, 0.2, 0.2), 0.5, 0.6), Vector3(0.64, 0.95, 0.03)))
	for x in [0.35, w / 2]:
		root.add_child(MeshLib.box(Vector3(0.03, h, 0.03), frame, Vector3(x, h / 2, d / 2)))
	root.add_child(MeshLib.box(Vector3(w / 2 - 0.35, h, 0.02), glass, Vector3((0.35 + w / 2) * 0.5, h / 2, d / 2)))
	# slatted staging along one side, pots of seedlings on it
	var slat := _plank_mat(Color(0.55, 0.42, 0.28))
	for k in 4:
		root.add_child(MeshLib.box(Vector3(0.1, 0.025, d - 0.3), slat, Vector3(w / 2 - 0.12 - k * 0.12, 0.72, 0)))
	for z in [-1.2, 0.0, 1.2]:
		root.add_child(MeshLib.box(Vector3(0.04, 0.72, 0.04), slat, Vector3(w / 2 - 0.3, 0.36, z)))
	var clay := MeshLib.tex("terracotta", Color.WHITE, 4.0)
	for k in 6:
		var pz := -1.05 + k * 0.42
		root.add_child(MeshLib.cyl(0.06, 0.045, 0.09, clay, Vector3(w / 2 - 0.3, 0.78, pz), Vector3.ZERO, 10))
		var sprout := MeshLib.sphere(0.05, MeshLib.std(Color(0.3, 0.55, 0.18), 0.8), Vector3(w / 2 - 0.3, 0.85, pz), 8)
		sprout.scale = Vector3(1.0, 0.6, 1.0)
		root.add_child(sprout)
	# tomatoes and lettuce growing inside
	var lm := _lettuce_mesh()
	for i in 8:
		root.add_child(MeshLib.mi(lm, MeshLib.vc(0.6), Vector3(-0.6 + (i % 2) * 1.2, 0.02, -1.1 + (i / 2) * 0.7), Vector3(0, i, 0)))
	var parts := VegLib.bush(0)
	var tom := MeshLib.std(Color(0.8, 0.12, 0.06), 0.35)
	for i in 3:
		var bsh := MeshLib.mi(parts[0], VegLib.leaf_mat("bush0"), Vector3(-0.1, 0, -1.0 + i), Vector3(0, i, 0))
		bsh.scale = Vector3(0.5, 0.75, 0.5)
		root.add_child(bsh)
		root.add_child(MeshLib.cyl(0.01, 0.01, 1.3, _plank_mat(Color(0.55, 0.45, 0.3)), Vector3(-0.1, 0.65, -1.0 + i), Vector3.ZERO, 5))
		for k in 4:
			root.add_child(MeshLib.sphere(0.035, tom, Vector3(-0.1 + 0.12 * cos(k * 1.9 + i), 0.45 + k * 0.12, -1.0 + i + 0.12 * sin(k * 1.9 + i)), 8))
	MeshLib.static_box(self, Vector3(w, 2.2, d), root.position + Vector3(0, 1.1, 0), -0.15)

func _glass_mat() -> StandardMaterial3D:
	var key := "tank_glass"
	if MeshLib._cache.has(key):
		return MeshLib._cache[key]
	var g := StandardMaterial3D.new()
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.albedo_color = Color(0.85, 0.95, 0.95, 0.12)
	g.roughness = 0.08
	g.metallic_specular = 0.9
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	MeshLib._cache[key] = g
	return g

## The tanks on the caravan's counter, and every kept snail in its own tank.
func _tanks() -> void:
	var root := Node3D.new()
	root.position = Vector3(CARAVAN.x, ground_y(CARAVAN.x, CARAVAN.z), CARAVAN.z)
	root.rotation.y = CV_YAW
	_home.add_child(root)
	var land: Array = []
	var water: Array = []
	for e in Game.collection:
		if Snail.lives_in_water(int(e[0])):
			water.append(e)
		else:
			land.append(e)
	for i in mini(Game.tanks, TANK_AT.size()):
		var c := Vector3(TANK_AT[i], COUNTER_Y, COUNTER_Z)
		_terrarium(root, c)
		var mine := land.slice(i * Game.TANK_SLOTS, (i + 1) * Game.TANK_SLOTS)
		for k in mine.size():
			_put_snail(root, mine[k], c + Vector3(0, 0.06, 0), Vector2(0.31, 0.13), k)
	if Game.aquarium:
		var ca := Vector3(AQUA_AT, COUNTER_Y, COUNTER_Z)
		_aquarium(root, ca)
		for k in water.size():
			_put_snail(root, water[k], ca + Vector3(0, 0.05, 0), Vector2(0.35, 0.13), k)

func _terrarium(parent: Node3D, c: Vector3) -> void:
	var root := Node3D.new()
	root.position = c
	parent.add_child(root)
	var size := Vector3(0.8, 0.46, 0.42)
	root.add_child(MeshLib.box(size, _glass_mat(), Vector3(0, size.y * 0.5, 0)))
	var edge := MeshLib.std(Color(0.12, 0.12, 0.12), 0.5, 0.5)
	for x in [-1.0, 1.0]:
		for zz in [-1.0, 1.0]:
			root.add_child(MeshLib.box(Vector3(0.015, size.y, 0.015), edge, Vector3(x * size.x * 0.5, size.y * 0.5, zz * size.z * 0.5)))
	root.add_child(MeshLib.box(Vector3(size.x + 0.01, 0.015, size.z + 0.01), MeshLib.std(Color(0.15, 0.15, 0.15), 0.6, 0.3), Vector3(0, size.y, 0)))
	# soil, moss, a piece of bark, a lettuce leaf and a cuttlefish bone for the shells
	root.add_child(MeshLib.box(Vector3(size.x - 0.02, 0.07, size.z - 0.02), MeshLib.std(Color(0.16, 0.1, 0.06), 0.95), Vector3(0, 0.035, 0)))
	for i in 4:
		var moss := MeshLib.sphere(0.06, MeshLib.std(Color(0.2, 0.38, 0.1), 0.9), Vector3(-0.3 + i * 0.19, 0.07, 0.12 - (i % 2) * 0.22), 8)
		moss.scale = Vector3(1.4, 0.35, 1.0)
		root.add_child(moss)
	root.add_child(MeshLib.box(Vector3(0.28, 0.04, 0.12), MeshLib.std(Color(0.3, 0.22, 0.15), 0.9), Vector3(0.19, 0.09, -0.06), Vector3(0, 0.4, 0.25)))
	root.add_child(MeshLib.box(Vector3(0.12, 0.012, 0.05), MeshLib.std(Color(0.92, 0.9, 0.84), 0.7), Vector3(-0.26, 0.075, -0.1), Vector3(0, 0.6, 0)))
	var leaf := MeshLib.mi(_lettuce_mesh(), MeshLib.vc(0.6), Vector3(0.05, 0.06, 0.08))
	leaf.scale = Vector3(0.8, 0.5, 0.8)
	root.add_child(leaf)

func _aquarium(parent: Node3D, c: Vector3) -> void:
	var root := Node3D.new()
	root.position = c
	parent.add_child(root)
	var size := Vector3(0.9, 0.48, 0.42)
	root.add_child(MeshLib.box(size, _glass_mat(), Vector3(0, size.y * 0.5, 0)))
	var water := StandardMaterial3D.new()
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.2, 0.42, 0.38, 0.32)
	water.roughness = 0.08
	water.emission_enabled = true
	water.emission = Color(0.05, 0.16, 0.14)
	root.add_child(MeshLib.box(Vector3(size.x - 0.02, size.y * 0.8, size.z - 0.02), water, Vector3(0, size.y * 0.4 + 0.01, 0)))
	root.add_child(MeshLib.box(Vector3(size.x - 0.02, 0.05, size.z - 0.02), MeshLib.std(Color(0.62, 0.55, 0.42), 0.9), Vector3(0, 0.025, 0)))
	var edge := MeshLib.std(Color(0.12, 0.12, 0.12), 0.5, 0.5)
	for x in [-1.0, 1.0]:
		for zz in [-1.0, 1.0]:
			root.add_child(MeshLib.box(Vector3(0.015, size.y, 0.015), edge, Vector3(x * size.x * 0.5, size.y * 0.5, zz * size.z * 0.5)))
	# water plants and pebbles
	var weed := _leaf_mat(0.0)
	for i in 5:
		var w := MeshLib.mi(VegLib.tall_weed(), weed, Vector3(-0.36 + i * 0.17, 0.05, -0.12 + (i % 3) * 0.08), Vector3(0, i * 1.3, 0), false)
		w.scale = Vector3(0.5, 0.55, 0.5)
		root.add_child(w)
	for i in 8:
		var pb := MeshLib.sphere(0.025, MeshLib.std(Color(0.45, 0.43, 0.4).lerp(Color(0.7, 0.66, 0.6), fmod(i * 0.37, 1.0)), 0.6), Vector3(-0.38 + i * 0.1, 0.055, 0.12 - fmod(i * 0.53, 1.0) * 0.2), 8)
		pb.scale = Vector3(1.3, 0.6, 1.0)
		root.add_child(pb)
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(0, size.y + 0.02, 0)
	bulb.light_color = Color(0.7, 0.95, 0.9)
	bulb.light_energy = 0.35
	bulb.omni_range = 0.9
	root.add_child(bulb)

func _put_snail(parent: Node3D, e: Array, c: Vector3, half: Vector2, k: int) -> void:
	var sp := int(e[0])
	var m := Snail.make_model(float(e[1]) * 3.0, sp, float(e[2]))
	m.position = c + Vector3(-half.x + (k + 0.5) * half.x * 2.0 / 4.0, 0, sin(k * 2.1) * half.y)
	m.rotation.y = k * 1.9
	parent.add_child(m)
	_kept.append([m, c, half, float(k) * 1.7 + float(e[2])])

## The map board: a painted map with a pin in the chosen place; places not yet open are pale.
func _map_pins() -> void:
	var root := Node3D.new()
	_home.add_child(root)
	root.position = Vector3(BOARD.x, ground_y(BOARD.x, BOARD.z), BOARD.z)
	root.rotation.y = 0.45
	var paper := MeshLib.std(Color(0.86, 0.8, 0.64), 0.9)
	root.add_child(MeshLib.box(Vector3(1.7, 0.95, 0.01), paper, Vector3(0, 1.38, 0.03)))
	var spots := {"szel": [Vector2(-0.45, -0.18), Color(0.45, 0.62, 0.25)], "erdo": [Vector2(-0.2, 0.2), Color(0.2, 0.4, 0.18)],
		"mocsar": [Vector2(0.45, -0.05), Color(0.3, 0.5, 0.55)], "pince": [Vector2(0.05, 0.28), Color(0.3, 0.25, 0.22)]}
	for id in Maps.LIST:
		var sp: Array = spots[id]
		var p: Vector2 = sp[0]
		var open := Maps.unlocked(id)
		if id == "pince" and not open:
			continue
		var col: Color = sp[1]
		if not open:
			col = col.lerp(Color(0.86, 0.8, 0.64), 0.65)
		var blob := MeshLib.sphere(0.2, MeshLib.std(col, 0.9), Vector3(p.x, 1.38 + p.y, 0.04), 12)
		blob.scale = Vector3(1.3, 0.75, 0.04)
		root.add_child(blob)
		var l := Label3D.new()
		l.text = Maps.title(id)
		l.font = load("res://assets/fonts/Fredoka.ttf")
		l.font_size = 40
		l.pixel_size = 0.0016
		l.modulate = Color(0.2, 0.14, 0.1, 1.0 if open else 0.5)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(p.x, 1.38 + p.y - 0.17, 0.05)
		root.add_child(l)
		if id == Game.map:
			var pin := MeshLib.std(Color(0.85, 0.12, 0.08), 0.4)
			root.add_child(MeshLib.cyl(0.004, 0.004, 0.09, MeshLib.std(Color(0.7, 0.7, 0.7), 0.3, 0.8), Vector3(p.x, 1.38 + p.y, 0.08), Vector3(PI / 2, 0, 0)))
			root.add_child(MeshLib.sphere(0.025, pin, Vector3(p.x, 1.38 + p.y, 0.125), 10))
	# a dotted line of the way between the places
	var ink := MeshLib.std(Color(0.35, 0.25, 0.18), 0.9)
	for i in 14:
		var t := float(i) / 13.0
		var q := Vector2(-0.45, -0.18).lerp(Vector2(0.45, -0.05), t) + Vector2(0, 0.12 * sin(t * PI))
		root.add_child(MeshLib.box(Vector3(0.025, 0.008, 0.004), ink, Vector3(q.x, 1.38 + q.y, 0.04)))

func _process(dt: float) -> void:
	super(dt)
	_t += dt
	# the kept snails potter about their tanks
	for k in _kept:
		var m: Node3D = k[0]
		if not is_instance_valid(m):
			continue
		var c: Vector3 = k[1]
		var half: Vector2 = k[2]
		var ph: float = k[3]
		var a := _t * 0.05 + ph
		var p := Vector3(sin(a) * half.x * 0.85, 0, sin(a * 1.7 + ph) * half.y * 0.8)
		var nxt := Vector3(sin(a + 0.05) * half.x * 0.85, 0, sin((a + 0.05) * 1.7 + ph) * half.y * 0.8)
		m.position = c + p
		var d := nxt - p
		if d.length() > 0.0001:
			m.rotation.y = atan2(-d.x, -d.z)
