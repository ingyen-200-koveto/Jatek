class_name CellarRooms
extends RefCounted
## What stands in the further rooms of the cellar: the great casks in their two naves, the racks along the
## bottle way, the still that nobody was to find, the cistern on its columns with its overflow, and the
## landing stage by the lake under the rock. The things themselves come from tools/blender/pince_mely.py.

const GLB := Gear.PINCE2
const COLUMNS := [14.25, 17.25, 20.25]            # x of the cistern's columns ...
const ROWS := [-6.75, -3.75, -0.75]               # ... and z
## The great casks: x, z of their middle, which way (along z) the head looks, which of the three.
const GREAT := [[-9.35, -3.05, -1.0, 0], [-4.55, -3.05, -1.0, 1], [-10.35, -10.65, 1.0, 2], [-8.4, -10.65, 1.0, 0], [-6.45, -10.65, 1.0, 1], [-4.5, -10.65, 1.0, 2]]
## The racks of the bottle way: x, z, which way they look, how many bottles are left in them (0..1).
const RACKS := [
	[-6.3, 11.01, PI, 0.85], [-7.75, 11.01, PI, 0.7], [-10.0, 11.01, PI, 0.9], [-11.4, 11.01, PI, 0.6],
	[-13.71, 7.95, PI / 2, 0.8], [-13.71, 6.5, PI / 2, 0.55], [-13.71, 3.9, PI / 2, 0.75], [-13.71, 2.45, PI / 2, 0.5],
	[-13.71, -0.85, PI / 2, 0.6], [-13.71, -2.3, PI / 2, 0.35], [-13.71, -6.9, PI / 2, 0.4], [-13.71, -10.4, PI / 2, 0.25], [-13.71, -14.2, PI / 2, 0.08],
	[-1.62, -13.75, 0.0, 0.8],
]
const STILL := Vector2(9.72, -10.95)              # the kettle on its hearth; the barrel that cools it stands towards -z
const STAGE := Rect2(16.7, -33.0, 4.1, 0.96)      # the landing stage by the lake, and how high its boards are
const STAGE_Y := -0.90

var w: WorldCellar
var r := RandomNumberGenerator.new()

func _init(world: WorldCellar) -> void:
	w = world
	r.seed = 34

func furnish() -> void:
	_casks()
	_racks()
	_still()
	_cistern()
	_stage()

func _put(part: String, at: Vector3, yaw := 0.0, glb := GLB) -> MeshInstance3D:
	var m := Gear.part(part, at, glb)
	m.rotation.y = yaw
	w.add_child(m)
	return m

func _floor(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, w.ground_y(x, z) + up, z)

## Something square one bumps into, on the floor.
func _solid(at: Vector2, size: Vector3, yaw := 0.0) -> void:
	MeshLib.static_box(w, size, Vector3(at.x, w.ground_y(at.x, at.y) + size.y * 0.5, at.y), yaw)
	w.solid_box(at, Vector2(size.x, size.z) * 0.5, yaw)

func _round(at: Vector2, radius: float, high: float) -> void:
	MeshLib.static_cyl(w, radius, high, Vector3(at.x, w.ground_y(at.x, at.y) + high * 0.5, at.y))
	w.solid_circle(at, radius)

# --- the hall of the great casks ------------------------------------------------------------------------

func _casks() -> void:
	for q: Array in GREAT:
		var at := Vector2(q[0], q[1])
		_put("oriashordo_%s" % ["a", "b", "c"][q[3]], _floor(at.x, at.y), -PI / 2 * float(q[2]))
		_solid(at, Vector3(1.66, 1.75, 1.6))
		for side: float in [-1.0, 1.0]:
			w._habitat.append([at + Vector2(side * 0.95, float(q[2]) * 0.6), 0.6, 1.4])
	# the ribs over the two naves stand on stones, and so do those of the still's room
	for z: float in [-6.6, -2.2]:
		for x: float in CellarBrick.CASK_RIBS:
			if z == -2.2:
				w._corbel(Vector3(x, 1.60, z), PI / 2)
	for x: float in CellarBrick.CASK_RIBS:
		w._corbel(Vector3(x, 1.60, -11.5), -PI / 2)
	# the way up to the bungs, and what was left standing about
	# (in the corner where nobody comes by: along the other row one walks from the gallery's door straight ahead)
	_put("hordoletra", _floor(-4.98, -4.34), PI + 0.05)
	_solid(Vector2(-4.98, -4.15), Vector3(0.44, 1.5, 0.42))
	var press := Vector2(-10.55, -8.0)
	_put("szolopres", _floor(press.x, press.y), PI / 2 + 0.12, Gear.HEGY)
	_solid(press, Vector3(1.05, 1.5, 1.25), 0.12)
	for c: Array in [[Vector2(-3.42, -7.75), 0.4], [Vector2(-3.5, -4.35), 2.2]]:
		_put("aszok", _floor(c[0].x, c[0].y), c[1], Gear.HEGY)
		_solid(c[0], Vector3(0.62, 0.8, 0.86), c[1])

# --- the bottle way --------------------------------------------------------------------------------------

func _racks() -> void:
	var beds: Array = []
	var bottles: Array = [[], []]
	for q: Array in RACKS:
		var at := Vector2(q[0], q[1])
		var turn := Basis(Vector3.UP, q[2])
		var xf := Transform3D(turn, _floor(at.x, at.y))
		beds.append(xf)
		_solid(at, Vector3(1.38, 1.62, 0.36), q[2])
		w._habitat.append([at + Vector2(sin(q[2]), cos(q[2])) * 0.5, 0.7, 1.3])
		for row in 9:                         # (as in pince_mely.py)
			for k in 9:
				if r.randf() < float(q[3]):
					var lie := Basis(Vector3.UP, r.randf_range(-0.04, 0.04)) * Basis(Vector3.BACK, r.randf() * TAU)
					bottles[0 if r.randf() < 0.72 else 1].append(xf * Transform3D(lie, Vector3(-0.60 + k * 0.15 + r.randf_range(-0.004, 0.004), 0.150 + row * 0.165, 0.01 + r.randf_range(-0.012, 0.018))))
	w._scatter(Gear.mesh_of("palacktarto", GLB), null, beds, [], 6.0, 30.0, true)
	for i in 2:
		var kind: String = ["palack_a", "palack_b"][i]
		w._scatter(Gear.mesh_of(kind, GLB), null, bottles[i], [], 6.0, 22.0, false, Gear.mesh_of(kind + "_tav", GLB), 4.0)
	# in the bend, and further down where nobody came any more
	for c: Array in [[Vector2(-13.52, 10.82), 0.4], [Vector2(-13.05, 10.95), 2.0]]:
		_put("demizson", _floor(c[0].x, c[0].y), c[1], Gear.HEGY)
		_round(c[0], 0.19, 0.5)
	for c: Array in [[Vector2(-13.5, 5.25), 1.62], [Vector2(-13.48, -8.6), 1.5], [Vector2(-13.42, -12.3), 1.35]]:
		_put("lada", _floor(c[0].x, c[0].y), c[1], Gear.KIS)
		_solid(c[0], Vector3(0.62, 0.36, 0.42), c[1])

# --- the still --------------------------------------------------------------------------------------------

func _still() -> void:
	# the kettle's fire is all but out; its neck reaches over to the barrel with the worm in it
	var yaw := PI / 2
	_put("ust", _floor(STILL.x, STILL.y), yaw)
	_put("ust_parazs", _floor(STILL.x, STILL.y), yaw).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_solid(STILL, Vector3(1.3, 1.5, 1.3))
	_round(STILL + Vector2(0.0, -1.85), 0.44, 1.2)
	_round(STILL + Vector2(-0.574, -1.85), 0.14, 0.36)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.42, 0.13)
	glow.light_energy = 0.8
	glow.omni_range = 3.2
	glow.omni_attenuation = 1.4
	glow.light_volumetric_fog_energy = 0.3
	glow.light_cull_mask = w.lit(CellarPlan.STILL)
	glow.position = _floor(STILL.x - 1.0, STILL.y, 0.35)
	w.add_child(glow)
	# tubs of mash along the far wall, sugar in sacks, wood for the fire
	for c: Array in [[Vector2(4.05, -15.65), 0.3], [Vector2(5.35, -15.75), 1.7]]:
		_put("kad", _floor(c[0].x, c[0].y), c[1])
		_round(c[0], 0.52, 0.8)
	for c: Array in [["pince_zsak1", Vector2(3.42, -14.42), 0.6], ["pince_zsak1", Vector2(3.40, -10.75), 2.3], ["pince_zsak2", Vector2(3.52, -11.28), 4.0]]:
		_put(c[0], _floor(c[1].x, c[1].y), c[2], Gear.PINCE)
		_round(c[1], 0.26, 0.6)
	_put("farakas", _floor(7.2, -10.12), 0.0, Gear.SHED)
	_solid(Vector2(7.2, -10.12), Vector3(1.72, 1.0, 0.5))
	# what it was all for: jugs, most of them empty by now
	for c: Array in [["korso_a", 10.42, -13.72, 0.3], ["korso_b", 10.35, -14.12, 1.9], ["korso_a", 10.02, -13.98, 4.1], ["korso_b", 10.45, -14.55, 5.0], ["korso_a", 10.05, -14.46, 2.6],
			["korso_a", 6.35, -16.10, 0.9], ["korso_b", 6.72, -16.05, 3.0]]:
		_put(c[0], _floor(c[1], c[2]), c[3])
		_round(Vector2(c[1], c[2]), 0.15, 0.36)
	_put("korso_a", _floor(9.62, -14.62, 0.128), 0.8).rotation.z = PI / 2 - 0.06      # this one fell over
	w._habitat.append([Vector2(4.7, -14.9), 0.9, 1.6])

# --- the cistern ------------------------------------------------------------------------------------------

func _cistern() -> void:
	var room: Rect2 = CellarPlan.ROOMS[CellarPlan.CISTERN][0]
	var layer := WorldCellar.zone(CellarPlan.CISTERN)
	# nine columns, and an arch from each to the next and to the walls
	var feet: Array = []
	for x: float in COLUMNS:
		for z: float in ROWS:
			feet.append(Transform3D(Basis(Vector3.UP, PI / 2 * (r.randi() % 4)), Vector3(x, 0.0, z)))
			MeshLib.static_cyl(w, 0.24, 2.6, Vector3(x, 0.9, z))
			w.solid_circle(Vector2(x, z), 0.26)
	w._scatter(Gear.mesh_of("oszlop", GLB), null, feet, [], 40.0, 40.0, true)
	var ribs: Array = []
	for i in 4:
		for k in 3:
			var mid := (i + 0.5) * CellarPlan.BAY
			ribs.append(Transform3D(Basis(), Vector3(room.position.x + mid, 0.0, ROWS[k])))
			ribs.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(COLUMNS[k], 0.0, room.position.y + mid)))
	for m: Array in [[w.brick.rib.mesh(), w._laid], [w.brick.rib_level.mesh(), w._brick]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m[0]
		mm.instance_count = ribs.size()
		for i in ribs.size():
			mm.set_instance_transform(i, ribs[i])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = m[1]
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.layers = layer
		w.add_child(inst)
	for k in 3:
		w._corbel(Vector3(room.position.x, CellarBrick.RIB_Y, ROWS[k]), 0.0)
		w._corbel(Vector3(room.end.x, CellarBrick.RIB_Y, ROWS[k]), PI)
		w._corbel(Vector3(COLUMNS[k], CellarBrick.RIB_Y, room.position.y), -PI / 2)
		w._corbel(Vector3(COLUMNS[k], CellarBrick.RIB_Y, room.end.y), PI / 2)
	# round the basin: kerb stones, then bricks laid flat up to the walls
	var b := CellarPlan.BASIN
	var kerb: Array = [[], [], []]
	var corner := [Vector2(b.position.x - 0.5, b.position.y - 0.25), Vector2(b.end.x + 0.25, b.position.y - 0.5), Vector2(b.end.x + 0.5, b.end.y + 0.25), Vector2(b.position.x - 0.25, b.end.y + 0.5)]
	for s in 4:
		var d := Vector2.RIGHT.rotated(PI / 2 * s)
		for i in 10:
			var p: Vector2 = corner[s] + d * (i + 0.5)
			kerb[r.randi() % 3].append(Transform3D(Basis(Vector3.UP, -PI / 2 * s + (PI if r.randf() < 0.5 else 0.0)), Vector3(p.x, 0.022, p.y)))
	for i in 3:
		w._scatter(Gear.mesh_of("perem_%s" % ["a", "b", "c"][i], GLB), null, kerb[i], [], 40.0, 40.0, false)
	var flat := CellarBrick.basin()
	var out := b.grow(0.5)
	for q: Rect2 in [Rect2(room.position.x, room.position.y, room.size.x, out.position.y - room.position.y), Rect2(room.position.x, out.end.y, room.size.x, room.end.y - out.end.y),
			Rect2(room.position.x, out.position.y, out.position.x - room.position.x, out.size.y), Rect2(out.end.x, out.position.y, room.end.x - out.end.x, out.size.y)]:
		CellarBrick.paving(flat, q, _paved, 0.25)
	# and down the overflow
	var drain: Rect2 = CellarPlan.ROOMS[CellarPlan.DRAIN][0]
	CellarBrick.paving(flat, Rect2(drain.position.x, drain.position.y + 0.8, drain.size.x, drain.size.y - 0.8), _paved, 0.25, Color(0.34, 0.225, 0.165, 0.45))
	w._part(flat, w._laid, CellarPlan.CISTERN, false)
	# black water, and the columns standing on their heads in it
	var wm := MeshLib.own_shader_mat("res://shaders/ciszterna_to.gdshader")
	wm.set_shader_parameter("at", w.home_at)
	w.water_mats.append(wm)
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(1, CellarPlan.BASIN_N):
		var inner := b.grow(-CellarPlan.BASIN_STEP * k)
		var deep := (CellarPlan.BASIN_H * (k + 1) + CellarPlan.BASIN_Y) / 0.8
		var hole := inner.grow(-CellarPlan.BASIN_STEP)
		var parts: Array = [inner] if k == CellarPlan.BASIN_N - 1 else [Rect2(inner.position, Vector2(inner.size.x, CellarPlan.BASIN_STEP)), Rect2(inner.position.x, hole.end.y, inner.size.x, CellarPlan.BASIN_STEP),
			Rect2(inner.position.x, hole.position.y, CellarPlan.BASIN_STEP, hole.size.y), Rect2(hole.end.x, hole.position.y, CellarPlan.BASIN_STEP, hole.size.y)]
		for q: Rect2 in parts:
			var c := [q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)]
			for i: int in [0, 1, 2, 0, 2, 3]:
				sheet.set_color(Color(deep, 0, 0))
				sheet.set_normal(Vector3.UP)
				sheet.add_vertex(Vector3(c[i].x, CellarPlan.BASIN_Y, c[i].y))
	w.add_child(MeshLib.mi(sheet.commit(), wm, Vector3.ZERO, Vector3.ZERO, false))
	for x: float in [room.position.x + 0.7, room.end.x - 0.7]:
		for z: float in ROWS:
			w._habitat.append([Vector2(x, z), 1.0, 1.7])
	# an iron grate where the culvert ends; somebody got it open long ago
	_put("racsajto", _floor(18.02, -21.72), -1.32)
	MeshLib.static_box(w, Vector3(0.10, 1.4, 1.2), _floor(18.12, -21.12, 0.7), 0.0)
	w.solid_box(Vector2(18.12, -21.12), Vector2(0.07, 0.6))

func _paved(x: float, z: float) -> float:
	return w.ground_y(x, z) + 0.005

# --- by the lake --------------------------------------------------------------------------------------------

func _stage() -> void:
	var c := STAGE.get_center()
	_put("stegpallo", Vector3(c.x, STAGE_Y, c.y))
	# its post, and the lamp on the arm
	var post := Vector2(STAGE.end.x - 0.16, STAGE.position.y + 0.075)
	MeshLib.static_cyl(w, 0.05, 1.6, Vector3(post.x, STAGE_Y + 0.8, post.y))
	w.solid_circle(post, 0.06)
	w.lantern(Vector3(post.x - 0.185, STAGE_Y + 1.10, post.y + 0.232), 0.27, 200, 6.5, 1.0)
	w._habitat.append([Vector2(STAGE.position.x - 0.6, c.y), 1.2, 1.8])
