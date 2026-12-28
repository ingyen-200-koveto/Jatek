class_name WorldBase
extends World
## The team's own snail base: a yard at the end of the village with an open board shed, an old
## caravan whose propped-up side hatch shows the terrariums and the aquarium of rare snails, a garden
## that grows with what the team spends on it, and the map board where the next night's place is
## picked. The menu and the lobby are shown here.

const SHED_Z := -7.0                 # middle of the shed
const SHED_W := 6.2
const SHED_D := 3.4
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
const DOOR_X := Vector2(1.42, 2.22)
const DOOR_OPEN := 1.75             # the door swings out this far (radians)
const TANK_AT := [-1.93, -1.07, -0.21]   # terrariums on the counter (local x); the aquarium after them
const AQUA_AT := 0.73
const COUNTER_Z := 0.8
const BOARD := Vector3(6.7, 0.0, -5.7)      # at the end of the path, to the right of the shed
const BOARD_YAW := -0.4
const WALNUT := Vector2(-8.2, 2.2)
const GARDEN_AT := {"bed": Vector3(6.4, 0, -1.0), "barrel": Vector3(3.75, 0, -5.55), "compost": Vector3(10.0, 0, -4.6), "glass": Vector3(9.2, 0, 2.6),
	"ranch": Vector3(4.9, 0, 2.1), "pumpkins": Vector3(7.6, 0, 7.3)}
const GLASS_YAW := -0.15
const KETTLE := Vector3(-6.6, 0.0, 6.3)      # the fire in front of the bench under the walnut

signal vehicle_show(phase: String)   # trading the caravan up: "start", "swap" (the bus is there), "done"

var shed: Shed
var board: MapBoard
var fire: Campfire
var folk: Folk                       # the master, the bailiff and the people of the village
var _home: Node3D                    # rebuilt whenever the base changes
var _veh: Node3D                     # the caravan or the bus with everything of theirs, solids too
var _veh_root: Node3D                # its body frame
var bus_arm: StopArm                  # the bus's STOP arm, while it is the bus
var _veh_kind := -1                  # which of the two is built (Game.vehicle)
var _veh_busy := false               # the tarp show is on
var _kept: Array = []                # [model, tank centre, half size, phase] for the crawling collection
var _t := 0.0
var gate_at := Vector2(0.0, 9.0)     # the middle of the gate in our fence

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
	lineup_pos = [Vector3(-0.55, 0, -1.9), Vector3(0.65, 0, -1.35), Vector3(1.85, 0, -1.65), Vector3(3.0, 0, -2.15), Vector3(4.0, 0, -2.85)]
	cam_views = {
		"team": [Vector3(-2.5, 1.55, 5.0), Vector3(-0.35, 1.2, -2.2)],
		"garden": Shed.aim(Vector3(-2.2, 3.3, 10.2), Vector3(7.2, 0.4, 4.6)),
		"garden_bed": Shed.aim(Vector3(4.6, 1.5, 0.6), Vector3(6.4, 0.5, -1.0)),
		"garden_barrel": Shed.aim(Vector3(2.3, 1.45, -3.0), Vector3(3.75, 0.6, -5.55)),
		"garden_compost": Shed.aim(Vector3(8.2, 1.6, -2.2), Vector3(10.0, 0.5, -4.6)),
		"garden_glass": Shed.aim(Vector3(6.9, 1.7, 5.9), Vector3(9.2, 0.95, 2.6)),
		"garden_ranch": Shed.aim(Vector3(2.8, 1.85, 6.1), Vector3(4.9, 0.72, 2.3)),
		"garden_pumpkins": Shed.aim(Vector3(5.0, 1.55, 4.4), Vector3(7.1, 0.25, 7.1)),
		"caravan": [Vector3(-3.9, 1.85, -3.75), Vector3(-8.6, 1.42, -2.95)],
		"board": Shed.aim(Vector3(5.0, 1.55, -2.0), Vector3(6.7, 1.30, -5.7)),
	}

# --- the land --------------------------------------------------------------------------------

func _height(x: float, z: float) -> float:
	var h := 0.05 * _noise.get_noise_2d(x, z) + 0.02 * _noise2.get_noise_2d(x, z)
	# the yard is level; outside the fence the land rolls, and rises behind the shed to the forest
	var out := maxf(maxf(absf(x) - 13.0, -z - 11.0), maxf(z - 10.0, 0.0))
	h += 0.4 * _noise.get_noise_2d(x * 0.7, z * 0.7) * smoothstep(0.0, 8.0, out)
	h += clampf((-z - 13.0) * 0.06, 0.0, 3.0)
	h *= 1.0 - _dug(x, z)
	var far := maxf(maxf(absf(x) - 42.0, absf(z) - 40.0), 0.0)
	h += pow(far / 40.0, 1.6) * 9.0 * (0.6 + 0.4 * _noise.get_noise_2d(x * 0.4, z * 0.4))
	return h

## Where the ground is dug level for the garden's things.
func _dug(x: float, z: float) -> float:
	if x < 2.2 or z < -6.6 or z > 9.6 or x > 12.0:
		return 0.0
	var k := 0.0
	for q: Array in [["bed", 1.4, 0.8], ["barrel", 0.45, 0.45], ["compost", 0.75, 0.75], ["glass", 1.45, 1.9], ["ranch", 1.95, 1.35], ["pumpkins", 2.75, 1.35]]:
		var at: Vector3 = GARDEN_AT[q[0]]
		k = maxf(k, smoothstep(0.7, 0.1, maxf(absf(x - at.x) - float(q[1]), absf(z - at.z) - float(q[2]))))
	return k

## The plots of the greenhouse, the pumpkins and the ranch: raked bare whether anything is there yet or not.
func _plot_k(x: float, z: float) -> float:
	if x < 2.5 or x > 11.5 or z < 0.0 or z > 9.0:
		return 0.0
	var d := Vector2(x - GARDEN_AT.glass.x, z - GARDEN_AT.glass.z)
	var l := Vector2(d.x * cos(GLASS_YAW) - d.y * sin(GLASS_YAW), d.x * sin(GLASS_YAW) + d.y * cos(GLASS_YAW))
	var k := smoothstep(0.42, 0.10, maxf(absf(l.x) - 1.2, absf(l.y) - 1.5))
	k = maxf(k, smoothstep(0.35, 0.05, maxf(absf(x - GARDEN_AT.pumpkins.x) - 2.6, absf(z - GARDEN_AT.pumpkins.z) - 1.2)))
	# the pen is trodden bare, but for its corners and along the rails
	return maxf(k, 0.9 * smoothstep(0.10, -0.35, maxf(absf(x - GARDEN_AT.ranch.x) - 1.9, absf(z - GARDEN_AT.ranch.z) - 1.3) + 0.35 * _noise2.get_noise_2d(x * 3.0, z * 3.0)))

func _path_k(x: float, z: float) -> float:
	var k := 0.0
	if z > -5.6 and z < 11.0:
		k = smoothstep(0.9, 0.45, absf(x - 0.25 * sin(z * 0.35)))
	if x > 0.0 and x < 8.4:
		k = maxf(k, smoothstep(0.75, 0.4, absf(z + 3.1 - 0.2 * sin(x * 0.6))))
	if x > 0.0 and x < 9.4:                      # to the greenhouse's door
		k = maxf(k, 0.8 * smoothstep(0.55, 0.22, absf(z - 5.0 - 0.3 * sin(x * 0.7))) * smoothstep(9.4, 8.6, x))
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
	var pk := _plot_k(x, z)
	mud = maxf(mud, pk * 0.7)
	grass *= 1.0 - pk
	return [maxf(mud, 0.0), maxf(grass, 0.0), leaves, road, puddle]

func _tall_grass(x: float, z: float) -> float:
	# long grass along the fence and out in the field
	var fence := minf(minf(absf(absf(x) - 12.0), absf(z + 10.0)), absf(z - 9.0))
	return 0.8 * smoothstep(1.2, 0.2, fence) + 0.7 * smoothstep(12.5, 16.0, maxf(absf(x), absf(z)))

func _flowers_ok(x: float, z: float) -> bool:
	return absf(x) < 11.5 and z > -4.0 and z < 8.0 and _path_k(x, z) < 0.05 and _plot_k(x, z) < 0.01

func _carpet_k(x: float, z: float) -> float:
	return 1.0 - maxf(_path_k(x, z), _plot_k(x, z))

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
	# (the two by the caravan stand clear of the bus's back, so their crowns don't grow through it, and leave its
	# face to the road)
	for b in [Vector2(-11.7, 0.2), Vector2(-11.4, 1.6), Vector2(-10.8, 5.5), Vector2(11.4, -8.4), Vector2(11.6, 6.8), Vector2(-6.5, -9.6), Vector2(5.6, -9.7)]:
		var kind := rng.randi() % 3
		bushes[kind].append(_xf(b.x, b.y, rng.randf() * TAU, rng.randf_range(0.9, 1.3), VegLib.BUSH_SINK))
		_block(b, 1.1)
	for i in 120:
		var x := rng.randf_range(-40, 40)
		var z := rng.randf_range(-30, 30)
		if absf(x) < 13.5 and z > -11.5 and z < 10.5:
			continue
		var kind := rng.randi() % 3
		bushes[kind].append(_xf(x, z, rng.randf() * TAU, rng.randf_range(0.8, 1.4), VegLib.BUSH_SINK))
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
	_scatter(VegLib.nettle(), VegLib.veined_mat("nettle"), nettles, [], 16.0, 48.0, false, VegLib.nettle(true), 14.0)
	_scatter(VegLib.burdock(), VegLib.veined_mat("burdock"), burdock, [], 16.0, 55.0, true, VegLib.burdock(true), 14.0)

# --- the yard ----------------------------------------------------------------------------------

func _props() -> void:
	_block(Vector2(0, SHED_Z), 4.0)
	_block(Vector2(BOARD.x, BOARD.z), 1.2)
	_block(Vector2(BOARD.x - 1.6, BOARD.z - 0.3), 1.0)
	_block(Vector2(CARAVAN.x, CARAVAN.z), 3.0)
	# and the bus's length beyond it, so a trade-up never lands on a nettle
	_block(Vector2(BUS_AT.x, -7.7), 1.5)
	_block(Vector2(BUS_AT.x, -1.2), 0.9)
	_shed()
	_build_vehicle()
	_fence()
	_board_stand()
	_bench()
	_lamp_post()
	_yard_things()
	_kettle()
	_home = Node3D.new()
	add_child(_home)
	folk = Folk.new()
	add_child(folk)
	folk.setup(self)
	refresh_home()
	Game.base_changed.connect(refresh_home)
	Game.place_changed.connect(board.refresh)
	# things to walk up to and use with E
	interactables.append({"id": "board", "pos": Vector3(BOARD.x, ground_y(BOARD.x, BOARD.z) + 1.4, BOARD.z), "r": 1.0, "prompt": "use_board", "tab": "team"})
	var gb: Vector3 = GARDEN_AT.bed
	interactables.append({"id": "garden", "pos": Vector3(gb.x, ground_y(gb.x, gb.z) + 0.5, gb.z), "r": 1.5, "prompt": "use_garden", "tab": "garden"})
	for q: Array in [["ranch", 1.3, 1.0], ["pumpkins", -1.2, 1.2]]:
		var at: Vector3 = GARDEN_AT[q[0]]
		interactables.append({"id": "garden_" + String(q[0]), "pos": Vector3(at.x, ground_y(at.x, at.z) + 0.6, at.z + float(q[1])), "r": q[2], "prompt": "use_garden", "tab": "garden"})

func _plank_mat(c: Color) -> Material:
	return MeshLib.tex("wood_fine", c)

## The board shed: the workbench and the hand tools, and the team's gear on its hooks (scripts/shed.gd).
func _shed() -> void:
	var gy := ground_y(0.0, SHED_Z)
	shelter(Vector3(0, gy, SHED_Z + 0.1), Vector3(SHED_W + 0.6, 2.8, SHED_D + 0.6))
	shed = Shed.new()
	shed.position = Vector3(0, gy, SHED_Z)
	add_child(shed)
	shed.solids(self, shed.position)
	cam_views.merge(Shed.cam_views(Vector3(0, 0, SHED_Z), 50.0))
	Game.gear_changed.connect(shed.refresh)

func _fence() -> void:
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
			if absf(p.y - gate_at.y) < 0.01 and absf(p.x - gate_at.x) < 1.3:
				continue    # the gate
			# their faces to the outside, no two quite as high or as straight
			var h := 0.95 + 0.035 * sin(k * 1.7)
			var b3 := Basis(Vector3.UP, yaw + PI) * Basis(Vector3.BACK, 0.016 * sin(k * 2.9 + i)) * Basis.from_scale(Vector3(1.0, h, 1.0))
			pickets.append(Transform3D(b3, Vector3(p.x, ground_y(p.x, p.y) - 0.05, p.y)))
		var runs := [[a, b]]
		if absf(a.y - gate_at.y) < 0.01 and absf(b.y - gate_at.y) < 0.01:
			var way := (b - a).normalized()
			runs = [[a, gate_at - way * 1.3], [gate_at + way * 1.3, b]]
		for run: Array in runs:
			for y: float in [0.28, 0.72]:
				var mid: Vector2 = (run[0] + run[1]) * 0.5
				rails.append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3((run[0] as Vector2).distance_to(run[1]), 0.07, 0.03)), Vector3(mid.x, ground_y(mid.x, mid.y) + y, mid.y) + Vector3(sin(yaw), 0, cos(yaw)) * 0.0165))
	# the fence keeps walkers in the yard; the gate stays open
	var gy := ground_y(0, 0)
	for z: float in [-10.0, 9.0]:
		if z != gate_at.y:
			MeshLib.static_box(self, Vector3(24.0, 1.4, 0.15), Vector3(0, gy + 0.7, z))
			continue
		for s: float in [-1.0, 1.0]:
			var x0 := gate_at.x + s * 1.3
			MeshLib.static_box(self, Vector3(absf(s * 12.0 - x0), 1.4, 0.15), Vector3((s * 12.0 + x0) * 0.5, gy + 0.7, z))
	MeshLib.static_box(self, Vector3(0.15, 1.4, 19.0), Vector3(12.0, gy + 0.7, -0.5))
	MeshLib.static_box(self, Vector3(0.15, 1.4, 19.0), Vector3(-12.0, gy + 0.7, -0.5))
	_scatter(Gear.mesh_of("karo", Gear.YARD), null, pickets, [], 12.0, 80.0, true)
	_scatter(BoxMesh.new(), _plank_mat(Color(0.6, 0.58, 0.52)), rails, [], 30.0, 80.0, false)
	# the gate: a post with a snail's shell on each side, both wings standing open into the yard, the letter
	# box beside it. In here the road is towards -z.
	var gate := Node3D.new()
	_on_ground(gate, gate_at.x, gate_at.y, 0.0 if gate_at.y < 0.0 else PI)
	for s: float in [-1.0, 1.0]:
		gate.add_child(Gear.part("kapufelfa", Vector3(s * 1.3, 0, 0), Gear.YARD))
		var wing := Gear.part("kapu", Vector3(s * 1.198, 0.02, 0.0), Gear.YARD)
		var t := PI * 0.5 + 0.16
		wing.basis = Basis(Vector3.UP, s * t + PI) * Basis.from_scale(Vector3(s, 1.0, 1.0))
		gate.add_child(wing)
		var way := Vector3(-s * cos(t), 0, sin(t))
		MeshLib.static_box(self, Vector3(1.14, 1.2, 0.06), gate.transform * (Vector3(s * 1.198, 0.6, 0.0) + way * 0.58), gate.rotation.y + atan2(-way.z, way.x))
	gate.add_child(Gear.part("postalada", Vector3(-1.78, 0, -0.26), Gear.YARD))
	(gate.get_child(-1) as Node3D).rotation.y = PI

func _board_stand() -> void:
	board = MapBoard.new()
	_on_ground(board, BOARD.x, BOARD.z, BOARD_YAW)
	MeshLib.static_box(self, Vector3(2.2, 2.4, 0.3), Vector3(BOARD.x, ground_y(BOARD.x, BOARD.z) + 1.2, BOARD.z), BOARD_YAW)
	var wing := board.transform * MapBoard.WING
	MeshLib.static_box(self, Vector3(1.40, 2.1, 0.12), wing * Vector3(-0.70, 1.05, 0.0), wing.basis.get_euler().y)

func _bench() -> void:
	_on_ground(Gear.part("pad_dio", Vector3.ZERO, Gear.YARD), WALNUT.x + 0.6, WALNUT.y + 1.5, 0.35)
	MeshLib.static_box(self, Vector3(1.7, 0.6, 0.5), Vector3(WALNUT.x + 0.6, ground_y(WALNUT.x, WALNUT.y) + 0.3, WALNUT.y + 1.5), 0.35)

func _lamp_post() -> void:
	var root := Node3D.new()
	_on_ground(root, gate_at.x + 2.2, gate_at.y - 0.6 * signf(gate_at.y), 0.0)
	root.add_child(Gear.part("lampaoszlop", Vector3.ZERO, Gear.YARD))
	var bulb := Gear.part("lampa_izzo", Vector3.ZERO, Gear.YARD)
	Konnyu.no_shadow(bulb)
	root.add_child(bulb)
	var l := OmniLight3D.new()
	l.position = Vector3(-0.42, 2.34, 0)
	l.light_color = Color(1.0, 0.76, 0.45)
	l.light_energy = 1.3
	l.omni_range = 9.0
	l.shadow_enabled = true
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_shadow = 14.0
	l.distance_fade_length = 10.0
	root.add_child(l)

## What stands about by the shed: the wheelbarrow, the wood pile with the chopping block, some crates
## (all from tools/blender/shed.py).
func _yard_things() -> void:
	for q in [
			# part, x, z, turn, the box to bump into and its middle
			["talicska", 4.55, -4.0, -0.55, Vector3(1.35, 0.8, 0.7), Vector3(0.17, 0.4, 0)],
			["farakas", -4.25, -7.45, 0.03, Vector3(1.75, 1.0, 0.5), Vector3(0, 0.5, 0)],
			["tonk", -4.75, -6.15, 0.6, Vector3(0.36, 0.7, 0.36), Vector3(0, 0.3, 0)],
			["ladak", -3.75, -4.75, 0.35, Vector3(1.15, 0.6, 0.5), Vector3(0.28, 0.3, 0)]]:
		var m := Gear.part(q[0], Vector3.ZERO, Gear.SHED)
		_on_ground(m, q[1], q[2], q[3])
		MeshLib.static_box(self, q[4], m.position + m.basis * (q[5] as Vector3), q[3])

func _kettle() -> void:
	_block(Vector2(KETTLE.x, KETTLE.z), 0.85)
	fire = Campfire.new()
	_on_ground(fire, KETTLE.x, KETTLE.z, 0.4)
	MeshLib.static_cyl(self, 0.56, 1.2, fire.position + Vector3(0, 0.6, 0))
	interactables.append({"id": "kettle", "pos": fire.position + Vector3(0, 0.6, 0), "r": 0.8, "prompt": "use_kettle", "tab": "garden"})
	cam_views["kettle"] = Shed.aim(Vector3(-5.0, 1.42, 8.3), Vector3(-6.75, 0.66, 6.2))

# --- the caravan -------------------------------------------------------------------------------

## The team's old caravan: scripts/van_model.gd is what you see, here is what you bump into and use.
func _caravan() -> void:
	var gy := ground_y(CARAVAN.x, CARAVAN.z)
	var root := Node3D.new()
	root.position = Vector3(CARAVAN.x, gy, CARAVAN.z)
	root.rotation.y = CV_YAW
	_veh.add_child(root)
	_veh_root = root
	var cbox := GPUParticlesCollisionBox3D.new()
	cbox.size = Vector3(CV_L + 0.1, CV_BOTTOM + CV_H + 0.05, CV_W + 0.1)
	cbox.position = Vector3(0, cbox.size.y * 0.5, 0)
	root.add_child(cbox)
	VanModel.build(root, DOOR_OPEN)
	var hw := CV_W * 0.5
	var ex := CV_L * 0.5
	_potted(root, Vector3(DOOR_X.x - 0.45, 0, hw + 0.35), 0.4)
	_potted(root, Vector3(ex + 0.12, 0, hw + 0.42), 2.1, 1)
	# where everybody steps: under the stairs and the doormat
	var dcx := (DOOR_X.x + DOOR_X.y) * 0.5
	_bare(_cv_world(Vector3(dcx, 0, hw + 0.62)), Vector2(0.46, 0.62), CV_YAW)
	# the walls, with the doorway open
	_cv_solid(Vector3(CV_L, 2.6, 0.12), Vector3(0, 1.3, -hw))
	for e in [-1.0, 1.0]:
		_cv_solid(Vector3(0.12, 2.6, CV_W), Vector3(e * (ex - 0.06), 1.3, 0))
	_cv_solid(Vector3(DOOR_X.x + ex, 2.6, 0.12), Vector3((DOOR_X.x - ex) * 0.5, 1.3, hw))
	_cv_solid(Vector3(ex - DOOR_X.y, 2.6, 0.12), Vector3((DOOR_X.y + ex) * 0.5, 1.3, hw))
	# outside: the open door, the drawbar with the gas bottle, the cable reel, the water roller
	_cv_solid(Vector3(0.8, 2.0, 0.05), VanModel.HINGE + Basis(Vector3.UP, DOOR_OPEN) * Vector3(-0.4, 0, 0) + Vector3(0, 1.0, 0), DOOR_OPEN)
	_cv_solid(Vector3(1.4, 1.0, 0.7), Vector3(-ex - 0.75, 0.5, 0))
	_cv_solid(Vector3(0.36, 0.4, 0.36), Vector3(ex + 0.95, 0.2, -0.95))
	_cv_solid(Vector3(0.5, 0.48, 0.5), Vector3(-ex - 0.30, 0.24, -hw + 0.25))
	# inside: the cupboard under the hatch, the sofa, the table, the stove's hearth, the chest, the kitchen
	for b: Array in [[-2.39, 1.25, 0.52, 1.0, 1.6], [-2.39, -1.80, -0.99, 0.52, 1.3], [-1.72, -1.05, -0.99, -0.42, 1.4],
			[-0.24, 0.64, -0.99, -0.54, 1.6], [0.735, 1.42, -0.99, -0.60, 1.2], [1.50, 2.39, -0.99, -0.42, 1.6]]:
		_cv_solid(Vector3(b[1] - b[0], b[4], b[3] - b[2]), Vector3((b[0] + b[1]) * 0.5, b[4] * 0.5, (b[2] + b[3]) * 0.5))
	interactables.append({"id": "tanks", "pos": _cv_world(Vector3((HATCH_X.x + HATCH_X.y) * 0.5, COUNTER_Y + 0.25, COUNTER_Z - 0.05)), "r": 1.0, "prompt": "use_tanks", "tab": "tanks"})
	interactables.append({"id": "notebook", "pos": _cv_world(Vector3(-1.45, 1.32, -hw + 0.40)), "r": 0.8, "prompt": "use_notebook", "tab": "story"})

## Build the team's vehicle as it is now: the old caravan, or the Csigabusz.
func _build_vehicle() -> void:
	if _veh:
		remove_child(_veh)
		_veh.queue_free()
	_veh = Node3D.new()
	_veh.name = "Vehicle"
	add_child(_veh)
	interactables = interactables.filter(func(it): return not (String(it.id) in ["tanks", "notebook"]))
	_veh_kind = Game.vehicle
	if _veh_kind >= 1:
		_bus()
		var at := _bus_world(Vector3(-0.575, 0, 0))
		cam_views["caravan"] = [_bus_world(Vector3(0.2, 2.15, BUS_HW + 5.4)), at + Vector3(0, 1.75, 0) + Basis(Vector3.UP, CV_YAW) * Vector3(0, 0, 0.9)]
	else:
		_caravan()
		cam_views["caravan"] = [Vector3(-3.9, 1.85, -3.75), Vector3(-8.6, 1.42, -2.95)]

## Where a player standing inside the new vehicle's walls should go: out in front of its hatch.
func vehicle_exit() -> Vector3:
	if _veh_kind >= 1:
		return _bus_world(Vector3(-0.6, 0, BUS_HW + 2.2))
	return _cv_world(Vector3(-0.5, 0, CV_W * 0.5 + 2.0))

## Trodden bare: a rectangle where no grass grows (the valley does it, see there).
func _bare(_middle: Vector3, _half: Vector2, _yaw: float) -> void:
	pass

## Whether a point is inside the vehicle's body (its walls, not its doorway step).
func in_vehicle(p: Vector3) -> bool:
	if _veh_kind >= 1:
		var l := Basis(Vector3.UP, CV_YAW).inverse() * (p - Vector3(BUS_AT.x, p.y, BUS_AT.z))
		return l.x > BUS_BACK - 0.3 and l.x < BUS_FRONT + 0.3 and absf(l.z) < BUS_HW + 0.3
	var c := Basis(Vector3.UP, CV_YAW).inverse() * (p - Vector3(CARAVAN.x, p.y, CARAVAN.z))
	return absf(c.x) < CV_L * 0.5 + 0.3 and absf(c.z) < CV_W * 0.5 + 0.3

## A clay pot of geraniums standing at pos (its foot): 0 red ones, 1 pink.
func _potted(parent: Node3D, pos: Vector3, yaw: float, kind := 0) -> void:
	for n: String in ["cserep", "muskatli_" + "ab"[kind]]:
		var m := Gear.part(n, pos + Vector3(0, 0.0 if n == "cserep" else 0.190, 0), Gear.YARD)
		m.rotation.y = yaw
		parent.add_child(m)

## A box to bump into, given in the caravan's own frame.
func _cv_solid(size: Vector3, local: Vector3, yaw := 0.0) -> void:
	MeshLib.static_box(_veh, size, _cv_world(local), CV_YAW + yaw)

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
	if _veh_kind >= 1:
		return _bus_floor(x, z, gy)
	if absf(lx) < CV_L * 0.5 - 0.1 and lz > -hw and lz < hw + 0.02:
		return ground_y(CARAVAN.x, CARAVAN.z) + CV_FLOOR + 0.02
	var dcx := (DOOR_X.x + DOOR_X.y) * 0.5
	if absf(lx - dcx) < 0.42 and lz >= hw + 0.02 and lz < hw + 0.66:
		var k := clampf((hw + 0.66 - lz) / 0.64, 0.0, 1.0)
		return lerpf(gy, ground_y(CARAVAN.x, CARAVAN.z) + CV_FLOOR + 0.02, k)
	return gy

## The bus's floor inside, and the step box up to its door.
func _bus_floor(x: float, z: float, gy: float) -> float:
	var l := Basis(Vector3.UP, CV_YAW).inverse() * Vector3(x - BUS_AT.x, 0, z - BUS_AT.z)
	var base := ground_y(BUS_AT.x, BUS_AT.z)
	if l.x > BUS_BACK + 0.05 and l.x < BUS_FRONT - 0.1 and absf(l.z) < BUS_HW + 0.02:
		return base + BUS_FLOOR + 0.02
	if l.x > BUS_DOOR.x - 0.05 and l.x < BUS_DOOR.y + 0.05 and l.z >= BUS_HW + 0.02 and l.z < BUS_HW + 0.7:
		var k := clampf((BUS_HW + 0.7 - l.z) / 0.68, 0.0, 1.0)
		return lerpf(gy, base + BUS_FLOOR + 0.02, k)
	return gy

# --- what changes: the garden, the tanks and their snails, the map board ----------------------

func refresh_home() -> void:
	if _home == null:
		return
	if _veh != null and Game.vehicle != _veh_kind and not _veh_busy:
		if Game.vehicle > _veh_kind and is_inside_tree():
			_trade_up()
			return
		_build_vehicle()
	for c in _home.get_children():
		c.queue_free()
	_kept.clear()
	_garden()
	_tanks()
	board.refresh()
	shed.refresh()
	folk.refresh()
	fire.set_cooking(Game.kit.has("paprikas"))

func refresh_folk() -> void:
	if folk:
		folk.refresh()

func _night_changed() -> void:
	if shed:
		shed.set_out(night_on)

## In the shed what one looks at on the wall comes first: {"id": "shed:7", "shed": 7}, 7 out of Shed.PLACES.
func interactable(from: Vector3, dir: Vector3) -> Dictionary:
	var it := super(from, dir)
	var i := -1 if night_on or shed == null else shed.aimed(from, dir)
	if i < 0 or (not it.is_empty() and String(it.id) == "mester" and ((it.pos as Vector3) - from).normalized().dot(dir) > 0.965):
		return it
	return {"id": "shed:%d" % i, "pos": shed.global_position, "prompt": "", "shed": i}

## Where the mayor and the shopkeeper stand: {"polgi": [place, which way], "boltos": ...} where there is a village.
func village_spots() -> Dictionary:
	return {}

## A place in the garden: its things stand on the ground there, solids with them.
func _spot(p: Vector3, yaw: float) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(p.x, ground_y(p.x, p.z), p.z)
	root.rotation.y = yaw
	_home.add_child(root)
	return root

func _garden() -> void:
	if Game.garden.has("bed"):
		var bed := _spot(GARDEN_AT.bed, 0.05)
		HomeModel.bed(bed)
		MeshLib.static_box(bed, Vector3(2.72, 1.0, 1.42), Vector3(0, 0.0, 0))
		MeshLib.static_cyl(bed, 0.2, 0.5, Vector3(1.62, 0.2, 0.52))
	if Game.garden.has("barrel"):
		var barrel := _spot(GARDEN_AT.barrel, 0.0)
		HomeModel.barrel(barrel)
		MeshLib.static_cyl(barrel, 0.4, 1.4, Vector3(0, 0.7, 0))
	if Game.garden.has("compost"):
		var compost := _spot(GARDEN_AT.compost, -0.2)
		HomeModel.compost(compost)
		MeshLib.static_box(compost, Vector3(1.55, 1.4, 1.32), Vector3(0.08, 0.7, 0))
	var glass := _spot(GARDEN_AT.glass, GLASS_YAW)
	if Game.garden.has("glass"):
		HomeModel.greenhouse(glass)
		for q: Array in HomeModel.GLASS_WALLS:
			MeshLib.static_box(glass, q[0], q[1])
		MeshLib.static_box(glass, Vector3(0.80, 1.8, 0.07), HomeModel.DOOR + Basis(Vector3.UP, HomeModel.DOOR_OPEN) * Vector3(0.40, 0.9, 0), HomeModel.DOOR_OPEN)
	else:
		HomeModel.plot(glass)
	var pumpkins := _spot(GARDEN_AT.pumpkins, PI)
	HomeModel.pumpkins(pumpkins, Game.garden.has("pumpkins"))
	if Game.garden.has("pumpkins"):
		for q: Array in HomeModel.PUMPKINS:
			MeshLib.static_cyl(pumpkins, float(q[2]) * 0.9, 1.0, Vector3(q[0], 0.3, q[1]))
		MeshLib.static_box(pumpkins, Vector3(0.62, 1.0, 0.46), Vector3(2.34, 0.3, 0.72), -0.30)
		MeshLib.static_box(pumpkins, Vector3(0.66, 1.2, 0.10), Vector3(0.40, 0.6, 1.24))
	var ranch := _spot(GARDEN_AT.ranch, 0.0)
	HomeModel.ranch(ranch, Game.garden.has("ranch"))
	if Game.garden.has("ranch"):
		# the pen is theirs: nobody climbs in to tread on them
		MeshLib.static_box(ranch, Vector3(4.0, 1.5, 2.8), Vector3(0, 0.75, 0))
		for sx: float in [-0.66, 0.66]:
			MeshLib.static_cyl(ranch, 0.09, 2.0, Vector3(sx, 1.0, 1.3))
		for i in HomeModel.OWN.size():
			var q: Array = HomeModel.OWN[i]
			var s := Snail.make_model(float(q[4]) * Snail.VIS_K, Snail.Species.ROMAN, i * 0.173)
			ranch.add_child(s)
			_kept.append([s, Vector3(q[0], 0.0, q[1]), Vector2(q[2], q[3]), i * 2.3])

## The tanks on the caravan's counter, and every kept snail in its own tank.
func _tanks() -> void:
	var bus := _veh_kind >= 1
	var at := BUS_AT if bus else CARAVAN
	var root := Node3D.new()
	root.position = Vector3(at.x, ground_y(at.x, at.z), at.z)
	root.rotation.y = CV_YAW
	_home.add_child(root)
	var tank_at: Array = BUS_TANK_AT if bus else TANK_AT
	var cy := BUS_COUNTER_Y if bus else COUNTER_Y
	var cz := BUS_COUNTER_Z if bus else COUNTER_Z
	var land: Array = []
	var water: Array = []
	for e in Game.collection:
		if int(e[0]) == Snail.Species.GOLDEN:
			continue                   # (see Keepsakes)
		if Snail.lives_in_water(int(e[0])):
			water.append(e)
		else:
			land.append(e)
	for i in mini(Game.tanks, tank_at.size()):
		var c := Vector3(float(tank_at[i]), cy, cz)
		HomeModel.terrarium(root, c, i)
		var mine := land.slice(i * Game.TANK_SLOTS, (i + 1) * Game.TANK_SLOTS)
		for k in mine.size():
			_put_snail(root, mine[k], c + Vector3(0, 0.06, 0), Vector2(0.31, 0.13), k, Game.TANK_SLOTS)
	if Game.aquarium:
		var ca := Vector3(BUS_AQUA_AT if bus else AQUA_AT, cy, cz)
		HomeModel.aquarium(root, ca)
		var n := mini(water.size(), Game.slots(true))
		for k in n:
			_put_snail(root, water[k], ca + Vector3(0, 0.0535, 0), Vector2(0.35, 0.13), k, maxi(4, n))
	# grandpa's jar and photograph and what came after them, once the last page is written
	if Game.story_done() or int(Game.fest.held) > 0:
		if bus:
			var lean := Basis(Vector3.RIGHT, -0.14)
			Keepsakes.put(root, BusModel.JAR, Transform3D(lean, BusModel.PHOTO), Transform3D(lean, BusModel.PHOTO_NEW))
		else:
			Keepsakes.put(root, VanModel.JAR, Transform3D(Basis(), VanModel.PHOTO), Transform3D(Basis(Vector3.BACK, -0.02), VanModel.PHOTO_NEW))

func _put_snail(parent: Node3D, e: Array, c: Vector3, half: Vector2, k: int, n := 4) -> void:
	var sp := int(e[0])
	var m := Snail.make_model(float(e[1]) * 3.5, sp, float(e[2]))
	m.position = c + Vector3(-half.x + (k + 0.5) * half.x * 2.0 / float(n), 0, sin(k * 2.1) * half.y)
	m.rotation.y = k * 1.9
	parent.add_child(m)
	_kept.append([m, c, half, float(k) * 1.7 + float(e[2])])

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
# --- the Csigabusz -------------------------------------------------------------------------------
# The old coach the caravan is traded up for (Game.vehicle 1): scripts/bus_model.gd is what you see, here
# is what you bump into and use. In its own frame the front is towards +x, and the folding door and the
# long serving hatch are on the yard side (+z), the near side for traffic on the right.

## Where the bus stands and its outline (in its own frame, metres above the ground under it).
const BUS_AT := Vector3(-9.4, 0.0, -4.55)
const BUS_HW := BusModel.HALF_W
const BUS_FRONT := 4.25
const BUS_BACK := -3.85
const BUS_ROOF := 3.06
const BUS_FLOOR := 0.62
const BUS_DOOR := BusModel.DOOR
const BUS_COUNTER_Y := 1.48
const BUS_COUNTER_Z := 0.9
const BUS_TANK_AT := [-2.33, -1.45, -0.57, 0.31]
const BUS_AQUA_AT := 1.2

func _bus_world(local: Vector3) -> Vector3:
	return Vector3(BUS_AT.x, ground_y(BUS_AT.x, BUS_AT.z), BUS_AT.z) + Basis(Vector3.UP, CV_YAW) * local

## A box to bump into, given in the bus's own frame by its corners.
func _bus_solid(x0: float, x1: float, z0: float, z1: float, top: float) -> void:
	MeshLib.static_box(_veh, Vector3(x1 - x0, top, z1 - z0), _bus_world(Vector3((x0 + x1) * 0.5, top * 0.5, (z0 + z1) * 0.5)), CV_YAW)

func _bus() -> void:
	var root := Node3D.new()
	root.position = Vector3(BUS_AT.x, ground_y(BUS_AT.x, BUS_AT.z), BUS_AT.z)
	root.rotation.y = CV_YAW
	_veh.add_child(root)
	_veh_root = root
	var hw := BUS_HW
	var c := GPUParticlesCollisionBox3D.new()
	c.size = Vector3(BUS_FRONT - BUS_BACK + 0.1, BUS_ROOF + 0.05, hw * 2.0 + 0.1)
	c.position = Vector3((BUS_FRONT + BUS_BACK) * 0.5, c.size.y * 0.5, 0)
	root.add_child(c)
	BusModel.build(root)
	bus_arm = StopArm.new()
	root.add_child(bus_arm)
	bus_arm.setup(self, _bus_world(Vector3((BUS_DOOR.x + BUS_DOOR.y) * 0.5, 0.9, hw + 0.15)), root.get_node("busz_villogo"))
	# the caravan's own steps, a little higher, and its mat: they came along; two pots of geraniums
	var dcx := (BUS_DOOR.x + BUS_DOOR.y) * 0.5
	var to := Vector3(dcx - (DOOR_X.x + DOOR_X.y) * 0.5, 0, hw - CV_W * 0.5)
	var steps := Gear.part("lepcso", to, Gear.VAN)
	steps.scale.y = 1.22
	root.add_child(steps)
	root.add_child(Gear.part("labtorlo", to, Gear.VAN))
	_bare(_bus_world(Vector3(dcx, 0, hw + 0.62)), Vector2(0.46, 0.62), CV_YAW)
	for k in 2:
		_potted(root, Vector3(BUS_DOOR.x - 0.35 - k * 0.5, 0.0, hw + 0.32), k * 2.1, k % 2)
	# the walls, with the doorway open; the bumpers
	_bus_solid(BUS_BACK, BUS_FRONT, -hw - 0.02, -hw + 0.10, 3.0)
	_bus_solid(BUS_BACK, BUS_DOOR.x, hw - 0.10, hw + 0.02, 3.0)
	_bus_solid(BUS_DOOR.y, BUS_FRONT, hw - 0.10, hw + 0.02, 3.0)
	_bus_solid(BUS_FRONT - 0.19, BUS_FRONT - 0.05, -hw, hw, 3.0)
	_bus_solid(BUS_BACK, BUS_BACK + 0.12, -hw, hw, 3.0)
	_bus_solid(BUS_FRONT - 0.05, BUS_FRONT + 0.10, -hw + 0.1, hw - 0.1, 1.0)
	_bus_solid(BUS_BACK - 0.10, BUS_BACK, -hw + 0.1, hw - 0.1, 1.0)
	# inside: the counter; along the far side the bed (right across the back), the box over the wheel, the
	# seats with the table, the bookcase, the two seats over the front wheel, the partition, the driver's
	# seat with its levers, the dashboard
	for b: Array in [[-2.82, 2.775, 0.57, 1.15, 1.6], [-3.80, -2.88, -1.15, 1.15, 1.5], [-2.89, -1.70, -1.15, -0.48, 1.6],
			[-1.72, 0.42, -1.15, -0.45, 1.5], [0.545, 1.436, -1.15, -0.77, 1.4], [1.43, 2.80, -1.15, -0.49, 2.0],
			[2.80, 2.90, -1.15, -0.43, 2.2], [2.90, 3.60, -1.15, -0.12, 1.4], [3.66, 4.20, -1.15, 0.90, 1.5]]:
		_bus_solid(b[0], b[1], b[2], b[3], b[4])
	# outside: the chairs and the table, the reel and the water roller
	for b: Array in [[-4.00, -3.42, 1.81, 2.39, 0.9], [-3.14, -2.56, 1.96, 2.54, 0.9], [-3.60, -2.92, 2.43, 2.95, 0.75], [-5.02, -4.68, 1.24, 1.60, 0.4], [-4.60, -4.06, -0.84, -0.30, 0.45]]:
		_bus_solid(b[0], b[1], b[2], b[3], b[4])
	interactables.append({"id": "tanks", "pos": _bus_world(Vector3((BusModel.HATCH.x + BusModel.HATCH.y) * 0.5, BUS_COUNTER_Y + 0.25, BUS_COUNTER_Z - 0.05)), "r": 1.2, "prompt": "use_tanks", "tab": "tanks"})
	interactables.append({"id": "notebook", "pos": _bus_world(BusModel.NOTEBOOK), "r": 0.9, "prompt": "use_notebook", "tab": "story"})

# --- trading up: the tarp show -------------------------------------------------------------------

## A blue tarp thrown over something: a rounded box that hangs in folds to the ground, `size` long,
## high and wide, with a hem of brass eyelets. Origin on the ground under its middle.
func _tarp_mesh(size: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 72
	var nv := 18
	var grid: Array = []
	for j in nv + 1:
		var phi := PI * 0.5 * float(j) / nv          # 0 at the hem, PI/2 on top
		var row: Array = []
		for i in nu:
			var th := TAU * float(i) / nu
			var cx := cos(th)
			var cz := sin(th)
			var cp := cos(phi)
			# a superellipsoid: boxy sides, rounded edges and top
			var px := signf(cx) * pow(absf(cx) * cp, 0.28) * size.x * 0.5
			var pz := signf(cz) * pow(absf(cz) * cp, 0.28) * size.z * 0.5
			var py := pow(sin(phi), 0.4) * size.y
			# folds hanging down, deeper towards the hem; the hem flares out a little
			var low := 1.0 - float(j) / nv
			var fold := sin(th * 23.0 + sin(th * 5.0) * 2.0) * 0.06 * low * low + sin(th * 9.0 + 1.3) * 0.03 * low
			var out := Vector2(px, pz)
			var dirn := out.normalized() if out.length() > 0.001 else Vector2.ZERO
			out += dirn * (fold + 0.12 * pow(low, 4.0))
			row.append(Vector3(out.x, py + (0.04 * sin(th * 13.0) * (1.0 - low) if j > 0 else 0.0), out.y))
		grid.append(row)
	var col := Color(1, 1, 1)
	for j in nv:
		for i in nu:
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j][(i + 1) % nu]
			var c: Vector3 = grid[j + 1][(i + 1) % nu]
			var d: Vector3 = grid[j + 1][i]
			for p in [a, c, b, a, d, c]:
				st.set_color(col)
				st.add_vertex(p)
	st.generate_normals()
	return st.commit()

## The tarp node: the cloth, and brass eyelets along the hem.
func _tarp(size: Vector3) -> Node3D:
	var n := Node3D.new()
	var m := MeshLib.tex("fabric", Color(0.16, 0.34, 0.66), 2.5, 0.9).duplicate() as ShaderMaterial
	m.shader = load("res://shaders/surface_2s.gdshader")
	n.add_child(MeshLib.mi(_tarp_mesh(size), m))
	var brass := MeshLib.std(Color(0.8, 0.62, 0.3), 0.35, 0.8)
	for i in 28:
		var th := TAU * float(i) / 28.0
		var cx := cos(th)
		var cz := sin(th)
		var p := Vector3(signf(cx) * pow(absf(cx), 0.28) * size.x * 0.5, 0.1, signf(cz) * pow(absf(cz), 0.28) * size.z * 0.5) * 1.03
		n.add_child(MeshLib.sphere(0.03, brass, p, 6))
	return n

## A one-shot spray: sparks from a grinder, sawdust, or confetti.
func _burst(at: Vector3, kind: String) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.local_coords = false
	var q := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	match kind:
		"sparks":
			p.amount = 40
			p.lifetime = 0.6
			q.size = Vector2(0.025, 0.025)
			p.direction = Vector3(0, 1, 0)
			p.spread = 70.0
			p.initial_velocity_min = 2.5
			p.initial_velocity_max = 5.0
			p.gravity = Vector3(0, -9.0, 0)
			p.color = Color(1.0, 0.75, 0.3)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.6, 0.2)
			mat.emission_energy_multiplier = 6.0
		"dust":
			p.amount = 50
			p.lifetime = 1.4
			q.size = Vector2(0.3, 0.3)
			p.direction = Vector3(0, 0.3, 0)
			p.spread = 180.0
			p.initial_velocity_min = 0.8
			p.initial_velocity_max = 2.2
			p.gravity = Vector3(0, -0.3, 0)
			p.damping_min = 1.5
			p.damping_max = 2.5
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.6
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(3.5, 0.1, 1.4)
			p.color = Color(0.62, 0.55, 0.45, 0.35)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			# soft round puffs, not squares
			var puff := GradientTexture2D.new()
			puff.fill = GradientTexture2D.FILL_RADIAL
			puff.fill_from = Vector2(0.5, 0.5)
			puff.fill_to = Vector2(1.0, 0.5)
			puff.width = 64
			puff.height = 64
			var pg := Gradient.new()
			pg.set_color(0, Color(1, 1, 1, 1))
			pg.set_color(1, Color(1, 1, 1, 0))
			pg.add_point(0.45, Color(1, 1, 1, 0.6))
			puff.gradient = pg
			mat.albedo_texture = puff
			var fade := Gradient.new()
			fade.set_color(0, Color(1, 1, 1, 0.5))
			fade.set_color(1, Color(1, 1, 1, 0.0))
			p.color_ramp = fade
		"confetti":
			p.amount = 220
			p.lifetime = 3.2
			q.size = Vector2(0.05, 0.035)
			p.direction = Vector3(0, 1, 0)
			p.spread = 50.0
			p.initial_velocity_min = 5.0
			p.initial_velocity_max = 9.0
			p.gravity = Vector3(0, -3.0, 0)
			p.damping_min = 1.0
			p.damping_max = 2.0
			p.angular_velocity_min = -720.0
			p.angular_velocity_max = 720.0
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(3.0, 0.2, 1.0)
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
			var hues := Gradient.new()
			hues.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
			hues.colors = PackedColorArray([Color(0.95, 0.3, 0.2), Color(1.0, 0.8, 0.2), Color(0.3, 0.75, 0.45), Color(0.3, 0.55, 0.95), Color(0.9, 0.45, 0.8)])
			p.color_initial_ramp = hues
	q.material = mat
	p.mesh = q
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.5).timeout.connect(p.queue_free)

## The caravan goes under a tarp, there's hammering and drilling and sparks, the tarp swells to
## the size of a bus and is whipped off: the Csigabusz, with a toot of its horn.
func _trade_up() -> void:
	_veh_busy = true
	print("[bus] trading the caravan for the bus")
	vehicle_show.emit("start")
	var gy := ground_y(BUS_AT.x, BUS_AT.z)
	var small := Vector3(CV_L + 0.5, CV_BOTTOM + CV_H + 0.3, CV_W + 0.5)
	var big := Vector3(BUS_FRONT - BUS_BACK + 0.6, BUS_ROOF + 0.35, BUS_HW * 2.0 + 0.6)
	var tarp := _tarp(big)
	var from := Vector3(CARAVAN.x, gy, CARAVAN.z)
	var to := _bus_world(Vector3((BUS_FRONT + BUS_BACK) * 0.5, 0, 0))
	tarp.position = from + Vector3(0, 5.0, 0)
	tarp.rotation.y = CV_YAW
	tarp.scale = Vector3(small.x / big.x, small.y / big.y, small.z / big.z)
	add_child(tarp)
	Game.play("tarp", -2.0, 0.9)
	var tw := create_tween()
	tw.tween_property(tarp, "position", from, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	_burst(from + Vector3(0, 0.1, 0), "dust")
	# packed away under the cloth: nothing of it (awning, lights) pokes out any more
	if is_instance_valid(_veh):
		_veh.visible = false
	# work going on under it: knocks, the drill, sparks, the cloth jumping
	var rr := RandomNumberGenerator.new()
	rr.seed = 7
	var t := 0.0
	var next_hit := 0.2
	var grow_from := 1.4
	var grow_len := 1.6
	var swapped := false
	while t < 4.6:
		var dt := get_process_delta_time()
		t += dt
		var k := clampf((t - grow_from) / grow_len, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		var base_s := Vector3(small.x / big.x, small.y / big.y, small.z / big.z).lerp(Vector3.ONE, k)
		var wob := sin(t * 23.0) * 0.012 + sin(t * 37.0) * 0.008
		tarp.scale = base_s * Vector3(1.0 + wob, 1.0 - wob * 1.5, 1.0 + wob)
		tarp.position = from.lerp(to, k)
		tarp.rotation.z = sin(t * 17.0) * 0.006
		if t >= next_hit:
			var spot := tarp.position + Basis(Vector3.UP, CV_YAW) * Vector3(rr.randf_range(-0.4, 0.4) * big.x * base_s.x, rr.randf_range(0.4, 0.95) * big.y * base_s.y, (big.z * 0.5 + 0.05) * base_s.z * (1.0 if rr.randf() < 0.6 else -1.0))
			if rr.randf() < 0.3:
				Game.play("drill", -6.0, rr.randf_range(0.9, 1.15))
				next_hit = t + rr.randf_range(0.6, 0.9)
			else:
				Game.play("hammer", -4.0, rr.randf_range(0.85, 1.2))
				next_hit = t + rr.randf_range(0.18, 0.4)
			_burst(spot, "sparks")
		if not swapped and t > grow_from + grow_len + 0.1:
			swapped = true
			_build_vehicle()
			refresh_home()
			if is_instance_valid(_veh):
				_veh.visible = false
			vehicle_show.emit("swap")
		if not is_inside_tree():
			return
		await get_tree().process_frame
	if not swapped:
		_build_vehicle()
		refresh_home()
		vehicle_show.emit("swap")
	if is_instance_valid(_veh):
		_veh.visible = true
	# off it comes
	Game.play("tarp", -1.0, 1.1)
	var off := create_tween().set_parallel(true)
	off.tween_property(tarp, "position", tarp.position + Basis(Vector3.UP, CV_YAW) * Vector3(-3.0, 6.0, -2.0), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	off.tween_property(tarp, "rotation", Vector3(0.9, CV_YAW + 0.8, 0.5), 0.9)
	off.tween_property(tarp, "scale", Vector3(0.6, 0.15, 0.6), 0.9)
	_burst(to + Vector3(0, BUS_ROOF + 0.3, 0), "confetti")
	_burst(to + Vector3(0, 0.1, 0), "dust")
	await off.finished
	tarp.queue_free()
	Game.play("horn", -2.0)
	if is_instance_valid(bus_arm):
		bus_arm.greet()
	if not is_inside_tree():
		return
	await get_tree().create_timer(1.2, false).timeout
	_veh_busy = false
	print("[bus] here")
	vehicle_show.emit("done")
