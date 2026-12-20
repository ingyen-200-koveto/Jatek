class_name Deer
extends Node3D
## A roe deer out of the wood. It browses along the edge of the field, and when someone has a good
## few snails in their bucket it creeps up behind them, takes the bucket by the handle and bounds
## off with it, dropping it somewhere out in the dark. Catch it in your headlamp first and it
## freezes, stares at you, barks and bolts. A twig snapping behind you is the warning.
## The host runs it and sends [x, z, yaw, state, carry, buck] about ten times a second; everyone
## else follows.

enum S { ROAM, STALK, FREEZE, FLEE, BOLT }

const SPOT_R := 17.0            # a headlamp catches its eyes this far off...
const SPOT_COS := 0.945         # ...within about 19 degrees of where you look
const GRAB_R := 0.95
const BODY_R := 0.34            # pickers cannot walk through it
const MIN_SNAILS := 3           # it only bothers with a bucket worth taking
const FIRST_REST := Vector2(10.0, 25.0)

var world: World
var field: SnailField
var state := S.ROAM
var buck := false               # a buck has antlers; a doe has none
var carry := 0                  # whose bucket it has in its mouth (0: none)
var victim := 0                 # host: whose bucket it is after
var rng := RandomNumberGenerator.new()

var _body: Node3D
var _neck: Node3D
var _head: Node3D
var _ears: Array = []
var _tail: Node3D
var _legs: Array = []           # [hip, knee, front]
var _shine_mat: StandardMaterial3D
var _carried: Node3D
var _carried_tier := -1
var _carried_grip := 0.4
var _target := Vector3.ZERO
var _look := Vector3.ZERO       # who it stares at when it freezes
var _t := 0.0
var _cd := 0.0                  # host: rest before it goes after anyone again
var _lit_cd := 0.0
var _graze := 0.0
var _speed := 0.0
var _gait := 0.0
var _gait_prev := 0.0
var _twig_t := 3.0
var _flick_t := 1.0
var _flick := 0.0
var _neck_x := 0.0
var _head_x := 0.0
var _head_y := 0.0
var _tail_up := 0.0
var _swing := 0.0
var _swing_v := 0.0
var _dip := 0.0
var _flick_ear := 0
var _after_freeze := S.BOLT
var _prev_state := -1
# clients
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _have := false

func setup(w: World, f: SnailField, seed_v: int, is_buck: bool) -> void:
	world = w
	field = f
	rng.seed = seed_v
	buck = is_buck
	_cd = rng.randf_range(FIRST_REST.x, FIRST_REST.y)
	_build()

# --- the model -----------------------------------------------------------------------------------
# A roe deer at life size: about 0.75 m at the shoulder, the haunches a little higher than the
# withers. Red-brown summer coat over a buff belly, the cream rump patch, a grey-brown face with a
# black nose and a white chin, big cupped ears with dark rims, long slim legs on black hooves.

const COAT := Color(0.44, 0.29, 0.2)
const BELLY := Color(0.66, 0.56, 0.45)
const RUMP := Color(0.9, 0.86, 0.76)
const FACE := Color(0.4, 0.31, 0.24)
const SHANK := Color(0.38, 0.29, 0.21)
const HOOF := Color(0.07, 0.06, 0.055)

func _coat_mat(down := false, ear := false) -> ShaderMaterial:
	var m := MeshLib.shader_mat("res://shaders/deer.gdshader")
	m.set_shader_parameter("down", 1.0 if down else 0.0)
	m.set_shader_parameter("ear", 1.0 if ear else 0.0)
	return m

func _build() -> void:
	_body = Node3D.new()
	add_child(_body)
	var coat := _coat_mat()
	# the trunk, lofted from the rump to the chest
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [  # z, y, half width, half height
		[0.545, 0.665, 0.02, 0.025], [0.525, 0.655, 0.085, 0.1], [0.48, 0.64, 0.13, 0.15], [0.39, 0.625, 0.152, 0.172],
		[0.27, 0.61, 0.148, 0.168], [0.13, 0.6, 0.133, 0.152], [-0.01, 0.603, 0.138, 0.162], [-0.15, 0.607, 0.148, 0.178],
		[-0.27, 0.612, 0.14, 0.188], [-0.36, 0.628, 0.115, 0.168], [-0.425, 0.652, 0.075, 0.115], [-0.452, 0.67, 0.025, 0.04]]
	var path: Array = []
	var hw: Array = []
	var hh: Array = []
	for r in rings:
		path.append(Vector3(0, r[1], r[0]))
		hw.append(r[2])
		hh.append(r[3])
	_loft(st, path, hw, hh, 22, Vector3.ZERO, _body_col)
	# haunches and shoulders under the skin
	for sx in [-1.0, 1.0]:
		_ell(st, Vector3(sx * 0.085, 0.585, 0.36), Vector3(0.075, 0.17, 0.125), 16)
		_ell(st, Vector3(sx * 0.08, 0.6, -0.26), Vector3(0.062, 0.155, 0.1), 14)
	st.generate_normals()
	_body.add_child(MeshLib.mi(st.commit(), coat))
	# a stub of a tail in the middle of the rump patch
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.7, 0.525)
	_body.add_child(_tail)
	var ts := SurfaceTool.new()
	ts.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshLib.ellipsoid_into(ts, Vector3(0, -0.03, 0.012), Vector3(0.022, 0.045, 0.016), RUMP, 10)
	ts.generate_normals()
	_tail.add_child(MeshLib.mi(ts.commit(), coat))
	# the neck, its own joint so the head can go down to graze
	_neck = Node3D.new()
	_neck.position = Vector3(0, 0.6, -0.36)
	_body.add_child(_neck)
	var ns := SurfaceTool.new()
	ns.begin(Mesh.PRIMITIVE_TRIANGLES)
	var npath := [Vector3(0, 0.63, -0.3), Vector3(0, 0.71, -0.39), Vector3(0, 0.79, -0.465), Vector3(0, 0.87, -0.525), Vector3(0, 0.935, -0.565), Vector3(0, 0.975, -0.585)]
	_loft(ns, npath, [0.09, 0.078, 0.066, 0.058, 0.053, 0.036], [0.135, 0.115, 0.094, 0.078, 0.066, 0.04], 16, _neck.position, _neck_col)
	ns.generate_normals()
	_neck.add_child(MeshLib.mi(ns.commit(), coat))
	_head = Node3D.new()
	_head.position = Vector3(0, 0.95, -0.57) - _neck.position
	_neck.add_child(_head)
	_build_head()
	# legs
	var leg := _coat_mat(true)
	var hoof := MeshLib.std(HOOF, 0.35)
	for front in [true, false]:
		for sx in [-1.0, 1.0]:
			_legs.append(_build_leg(front, sx, leg, hoof))

func _body_col(p: Vector3, c: Vector3, hh: float) -> Color:
	var col := COAT
	# buff underneath, blended in across the lower flank
	col = col.lerp(BELLY, smoothstep(-0.3, -0.75, (p.y - c.y) / maxf(hh, 0.01)))
	# a darker line along the spine
	col = col.darkened(0.12 * smoothstep(0.75, 0.97, (p.y - c.y) / maxf(hh, 0.01)))
	# the cream rump patch round the tail: a kidney shape on the back of the haunches, no more
	var rump := smoothstep(0.43, 0.515, p.z) * (1.0 - smoothstep(0.075, 0.125, absf(p.x)))
	rump *= smoothstep(0.47, 0.55, p.y) * (1.0 - smoothstep(0.74, 0.8, p.y))
	return col.lerp(RUMP, rump)

func _neck_col(p: Vector3, c: Vector3, hh: float) -> Color:
	# a paler throat patch under the jaw
	var throat := smoothstep(0.88, 0.98, p.y) * smoothstep(0.0, -0.6, (p.z - c.z) / maxf(hh, 0.01))
	return COAT.lerp(FACE, smoothstep(0.85, 1.02, p.y)).lerp(BELLY, throat * 0.8)

## Head: pivot behind the ears, nose towards -z.
func _build_head() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [
		[0.04, 0.0, 0.028, 0.032], [0.025, 0.002, 0.048, 0.054], [-0.015, 0.0, 0.057, 0.06], [-0.055, -0.008, 0.054, 0.056],
		[-0.095, -0.02, 0.044, 0.048], [-0.135, -0.032, 0.035, 0.041], [-0.17, -0.04, 0.03, 0.035], [-0.196, -0.045, 0.027, 0.03],
		[-0.21, -0.047, 0.02, 0.022], [-0.216, -0.048, 0.008, 0.01]]
	var path: Array = []
	var hw: Array = []
	var hh: Array = []
	for r in rings:
		path.append(Vector3(0, r[1], r[0]))
		hw.append(r[2])
		hh.append(r[3])
	_loft(st, path, hw, hh, 18, Vector3.ZERO, _head_col)
	# jaw and cheeks
	_ell(st, Vector3(0, -0.04, -0.07), Vector3(0.042, 0.03, 0.075), 12, _head_col)
	st.generate_normals()
	_head.add_child(MeshLib.mi(st.commit(), _coat_mat()))
	# the wet black nose
	var wet := MeshLib.std(Color(0.03, 0.028, 0.026), 0.14)
	wet.metallic_specular = 0.75
	var nose := MeshLib.sphere(0.024, wet, Vector3(0, -0.043, -0.203), 14)
	nose.scale = Vector3(1.05, 0.78, 0.55)
	_head.add_child(nose)
	# big dark eyes, and the glow the lamp brings out of them
	var eye := MeshLib.std(Color(0.02, 0.016, 0.014), 0.12)
	eye.metallic_specular = 1.0
	eye.clearcoat_enabled = true
	eye.clearcoat = 1.0
	eye.clearcoat_roughness = 0.12
	_shine_mat = StandardMaterial3D.new()
	_shine_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shine_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shine_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_shine_mat.albedo_color = Color(0.85, 1.0, 0.72, 0.0)
	for sx in [-1.0, 1.0]:
		var e := MeshLib.sphere(0.017, eye, Vector3(sx * 0.047, 0.006, -0.058), 14)
		e.scale = Vector3(0.62, 0.9, 1.0)
		_head.add_child(e)
		var g := MeshLib.sphere(0.0115, _shine_mat, Vector3(sx * 0.054, 0.006, -0.06), 10)
		g.scale = Vector3(0.5, 0.85, 1.0)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_head.add_child(g)
		# a pale ring round the eye
		var rs := SurfaceTool.new()
		rs.begin(Mesh.PRIMITIVE_TRIANGLES)
		MeshLib.ellipsoid_into(rs, Vector3(sx * 0.043, 0.006, -0.058), Vector3(0.012, 0.022, 0.026), BELLY.lightened(0.1), 12)
		rs.generate_normals()
		_head.add_child(MeshLib.mi(rs.commit(), _coat_mat()))
	# ears
	var ear_m := _coat_mat(false, true)
	for sx in [-1.0, 1.0]:
		var e := Node3D.new()
		e.position = Vector3(sx * 0.036, 0.04, 0.012)
		e.rotation = Vector3(-0.25, sx * -0.35, sx * -0.62)
		e.add_child(MeshLib.mi(_ear_mesh(), ear_m))
		_head.add_child(e)
		_ears.append(e)
	if buck:
		_build_antlers()

func _head_col(p: Vector3, _c: Vector3, _hh: float) -> Color:
	var col := FACE
	# darker brow, greyer muzzle
	col = col.darkened(0.15 * smoothstep(0.0, 0.05, p.y) * smoothstep(-0.12, -0.03, p.z))
	# the black band behind the nose and the white chin below it
	var band := smoothstep(-0.165, -0.185, p.z) * smoothstep(-0.06, -0.035, p.y)
	col = col.lerp(Color(0.07, 0.06, 0.055), band * 0.85)
	var chin := smoothstep(-0.13, -0.17, p.z) * smoothstep(-0.05, -0.07, p.y)
	return col.lerp(Color(0.88, 0.86, 0.82), chin)

## A cupped ear about 13 cm long along +y, hollow facing -z: pale and hairy inside, a dark rim
## and tip outside.
func _ear_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 10
	var nv := 8
	var front: Array = []
	var back: Array = []
	for i in nu + 1:
		var u := float(i) / nu
		var w := 0.034 * pow(sin(PI * clampf(u * 0.84 + 0.1, 0.0, 1.0)), 0.6)
		var rf: Array = []
		var rb: Array = []
		for j in nv + 1:
			var v := float(j) / nv * 2.0 - 1.0
			var cup := (1.0 - v * v) * w * 0.6
			var pf := Vector3(v * w, u * 0.108, -cup)
			rf.append(pf)
			rb.append(pf + Vector3(0, 0, 0.004 + 0.003 * (1.0 - u)))
		front.append(rf)
		back.append(rb)
	for i in nu:
		for j in nv:
			var u := (float(i) + 0.5) / nu
			var v := (float(j) + 0.5) / nv * 2.0 - 1.0
			var rim := smoothstep(0.7, 0.95, absf(v)) + smoothstep(0.82, 0.98, u)
			var inner := Color(0.8, 0.72, 0.64).lerp(Color(0.55, 0.42, 0.36), smoothstep(0.6, 0.0, absf(v)) * 0.5)
			var outer := COAT.darkened(0.25).lerp(Color(0.12, 0.09, 0.07), clampf(rim, 0.0, 1.0))
			inner = inner.lerp(Color(0.12, 0.09, 0.07), clampf(rim, 0.0, 1.0) * 0.8)
			# the hollow faces -z (clockwise seen from the front), the back +z
			for q in [[i, j], [i + 1, j + 1], [i + 1, j], [i, j], [i, j + 1], [i + 1, j + 1]]:
				_cv(st, inner, front[q[0]][q[1]])
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				_cv(st, outer, back[q[0]][q[1]])
	st.generate_normals()
	return st.commit()

## A roe buck's short antlers: a beam with a front tine and a back tine, pearled near the base,
## pale at the tips, on a knobbly ring (the coronet).
func _build_antlers() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# (a plain vertex-colour material: these are linear values)
	var dark := Color(0.12, 0.08, 0.05)
	var tip := Color(0.68, 0.6, 0.47)
	for sx in [-1.0, 1.0]:
		var b := Vector3(sx * 0.03, 0.05, 0.002)
		MeshLib.ellipsoid_into(st, b + Vector3(0, 0.008, 0), Vector3(0.017, 0.008, 0.017), dark.darkened(0.2), 10)
		var beam := [b, b + Vector3(sx * 0.008, 0.06, 0.006), b + Vector3(sx * 0.014, 0.12, 0.0), b + Vector3(sx * 0.012, 0.17, -0.014)]
		MeshLib.tube_into(st, beam, 0.0115, 0.006, dark, 8)
		MeshLib.tube_into(st, [beam[3], beam[3] + Vector3(0, 0.035, -0.012)], 0.006, 0.0025, tip, 6)
		var f0: Vector3 = beam[1] + Vector3(0, 0.012, 0)
		MeshLib.tube_into(st, [f0, f0 + Vector3(sx * 0.004, 0.022, -0.03), f0 + Vector3(sx * 0.004, 0.04, -0.045)], 0.007, 0.0025, dark.lerp(tip, 0.5), 6)
		var r0: Vector3 = beam[2] + Vector3(0, 0.01, 0)
		MeshLib.tube_into(st, [r0, r0 + Vector3(0, 0.02, 0.025), r0 + Vector3(0, 0.04, 0.035)], 0.0065, 0.0025, dark.lerp(tip, 0.6), 6)
		# pearling: little knobs up the lower beam
		for k in 9:
			var h := rng.randf_range(0.0, 0.08)
			var a := rng.randf() * TAU
			var at := b + Vector3(sx * 0.008 * h / 0.06 + cos(a) * 0.011, 0.012 + h, sin(a) * 0.011)
			MeshLib.ellipsoid_into(st, at, Vector3(0.0035, 0.004, 0.0035), dark.darkened(0.15), 6)
	st.generate_normals()
	_head.add_child(MeshLib.mi(st.commit(), MeshLib.vc(0.75)))

## One leg: a joint at the shoulder (or stifle) and one at the knee (or hock), slim shanks, a
## fetlock, two black toes and the dew claws behind.
func _build_leg(front: bool, sx: float, coat: ShaderMaterial, hoof: StandardMaterial3D) -> Array:
	var hip := Node3D.new()
	hip.position = Vector3(sx * 0.078, 0.54, -0.27) if front else Vector3(sx * 0.088, 0.6, 0.37)
	_body.add_child(hip)
	var up := SurfaceTool.new()
	up.begin(Mesh.PRIMITIVE_TRIANGLES)
	var knee_at := Vector3(0, -0.27, 0.012) if front else Vector3(0, -0.29, 0.085)
	if front:
		MeshLib.tube_into(up, [Vector3(0, 0.02, 0), Vector3(0, -0.12, 0.012), knee_at], 0.042, 0.021, COAT, 10)
	else:
		MeshLib.tube_into(up, [Vector3(0, 0.04, -0.03), Vector3(0, -0.12, 0.035), knee_at], 0.055, 0.022, COAT, 10)
		# the point of the hock
		MeshLib.ellipsoid_into(up, knee_at + Vector3(0, 0.012, 0.014), Vector3(0.014, 0.024, 0.016), SHANK, 8)
	up.generate_normals()
	hip.add_child(MeshLib.mi(up.commit(), coat))
	var knee := Node3D.new()
	knee.position = knee_at
	hip.add_child(knee)
	var lo := SurfaceTool.new()
	lo.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fet := Vector3(0, -0.205, 0.0) if front else Vector3(0, -0.245, -0.035)
	MeshLib.tube_into(lo, [Vector3(0, 0.01, 0), fet * 0.5, fet], 0.019, 0.0135, SHANK, 8)
	var past := fet + Vector3(0, -0.05, -0.02)
	MeshLib.tube_into(lo, [fet, past], 0.0135, 0.012, SHANK.darkened(0.15), 8)
	# dew claws
	for dx in [-0.008, 0.008]:
		MeshLib.ellipsoid_into(lo, fet + Vector3(dx, -0.015, 0.014), Vector3(0.004, 0.006, 0.004), HOOF, 6)
	lo.generate_normals()
	knee.add_child(MeshLib.mi(lo.commit(), coat))
	# two toes, split down the middle
	for dx in [-0.0085, 0.0085]:
		var t := MeshLib.sphere(0.014, hoof, past + Vector3(dx, -0.012, -0.012), 10)
		t.scale = Vector3(0.62, 0.9, 1.35)
		t.rotation.x = 0.3
		knee.add_child(t)
	return [hip, knee, front]

# --- mesh helpers ---------------------------------------------------------------------------------

## A smooth tube through elliptical rings along a path in the yz plane (half width along x, half
## height across the path), both ends capped. Vertices go in relative to `origin`; `colf(p, c, hh)`
## paints each vertex from where it sits.
func _loft(st: SurfaceTool, path: Array, hw: Array, hh: Array, seg: int, origin: Vector3, colf: Callable) -> void:
	var n := path.size()
	var rings: Array = []
	for i in n:
		var t := ((path[mini(i + 1, n - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := Vector3.RIGHT
		var upv := side.cross(t).normalized()
		var row: Array = []
		for k in seg + 1:
			var a := TAU * k / seg
			row.append((path[i] as Vector3) + side * cos(a) * float(hw[i]) + upv * sin(a) * float(hh[i]))
		rings.append(row)
	for j in n - 1:
		for k in seg:
			for q in [[j, k], [j + 1, k + 1], [j + 1, k], [j, k], [j, k + 1], [j + 1, k + 1]]:
				var p: Vector3 = rings[q[0]][q[1]]
				_cv(st, colf.call(p, path[q[0]], float(hh[q[0]])), p - origin)
	# caps: a fan to the first and last centre
	for k in seg:
		var a: Vector3 = rings[0][k]
		var b: Vector3 = rings[0][k + 1]
		var c0: Vector3 = path[0]
		for p in [a, c0, b]:
			_cv(st, colf.call(p, c0, float(hh[0])), p - origin)
		var a2: Vector3 = rings[n - 1][k]
		var b2: Vector3 = rings[n - 1][k + 1]
		var c1: Vector3 = path[n - 1]
		for p in [a2, b2, c1]:
			_cv(st, colf.call(p, c1, float(hh[n - 1])), p - origin)

func _ell(st: SurfaceTool, c: Vector3, r: Vector3, seg: int, colf := Callable()) -> void:
	var rows := seg / 2 + 1
	var grid: Array = []
	for j in rows:
		var phi := PI * float(j) / float(rows - 1)
		var row: Array = []
		for i in seg + 1:
			var th := TAU * float(i) / float(seg)
			row.append(c + Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th)) * r)
		grid.append(row)
	for j in rows - 1:
		for i in seg:
			for q in [grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i], grid[j + 1][i + 1], grid[j][i + 1]]:
				var p: Vector3 = q
				var col := _body_col(p, c, r.y) if not colf.is_valid() else colf.call(p, c, r.y) as Color
				_cv(st, col, p)

func _cv(st: SurfaceTool, col: Color, p: Vector3) -> void:
	st.set_color(col)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(p)

# --- host: what it does --------------------------------------------------------------------------

## pk: picker id -> {pos, eye, look, lamp, sprint, n (snails in the bucket), busy, lost, safe}.
## Returns what happened, for main to tell everyone: {"grab": id}, {"drop": [id, pos]},
## {"spot": id}, or {}.
func host_step(dt: float, pk: Dictionary) -> Dictionary:
	_t -= dt
	_cd -= dt
	_lit_cd -= dt
	match state:
		S.ROAM:
			if _lit_cd <= 0.0:
				var who := _lit_by(pk, 12.0)
				if who != 0:
					# caught grazing: it stares, then goes back to it, or trots off
					_lit_cd = 9.0
					_freeze(pk[who].pos, S.ROAM if rng.randf() < 0.5 else S.BOLT, 1.4)
					return {}
			if _graze > 0.0:
				_graze -= dt
				_speed = 0.0
			elif _t <= 0.0 or _flat(_target) < 0.3:
				if rng.randf() < 0.55:
					_graze = rng.randf_range(3.0, 7.0)
				_target = world.snail_spot_near(rng, position, 3.0, 9.0)
				_t = 12.0
			else:
				_go(_target, 0.85, dt)
			if _cd <= 0.0:
				var best := 0
				var best_n := MIN_SNAILS - 1
				for id in pk:
					var v: Dictionary = pk[id]
					if int(v.n) > best_n and not bool(v.lost) and not bool(v.safe):
						best_n = int(v.n)
						best = id
				if best != 0:
					victim = best
					_graze = 0.0
					_set_state(S.STALK, 50.0)
				else:
					_cd = 4.0
		S.STALK:
			var v: Dictionary = pk.get(victim, {})
			if v.is_empty() or bool(v.lost) or int(v.n) < 2 or bool(v.safe) or _t <= 0.0:
				_set_state(S.ROAM, 0.0)
				_cd = 12.0
				return {}
			var who := _lit_by(pk, SPOT_R)
			if who != 0:
				_freeze(pk[who].pos, S.BOLT, rng.randf_range(0.9, 1.5))
				_cd = rng.randf_range(30.0, 45.0)
				return {"spot": who}
			var vp: Vector3 = v.pos
			var lk: Vector3 = v.look
			var vf := Vector3(lk.x, 0, lk.z)
			vf = vf.normalized() if vf.length() > 0.01 else Vector3.FORWARD
			var d := _flat(vp)
			if d > 9.0:
				_go(vp - vf * 1.2, 1.7, dt)        # a quiet trot while it is far off
			elif d > 2.2:
				_go(vp - vf * 1.0, 0.72, dt)       # creeping in behind
			else:
				_go(vp - vf * 0.3, 0.95, dt)
			if d < GRAB_R and not bool(v.busy):
				carry = victim
				_target = _away_point(vp, (position - vp), 20.0, 28.0)
				_set_state(S.FLEE, 9.0)
				return {"grab": victim}
		S.FREEZE:
			_speed = 0.0
			_face(_look, dt)
			if _t <= 0.0:
				if _after_freeze == S.ROAM:
					_set_state(S.ROAM, 0.0)
				else:
					_target = _away_point(position, position - _look, 14.0, 22.0)
					_set_state(S.BOLT, 7.0)
		S.FLEE:
			_go(_target, 5.0, dt, 4.0)
			var chased := false
			for id in pk:
				var v2: Dictionary = pk[id]
				if bool(v2.sprint) and _flat(v2.pos) < 3.2:
					chased = true
			if chased or _flat(_target) < 0.7 or _t <= 0.0:
				var ev := {"drop": [carry, position]}
				carry = 0
				_cd = rng.randf_range(45.0, 70.0)
				_target = _away_point(position, position - _near_picker(pk), 12.0, 18.0)
				_set_state(S.BOLT, 6.0)
				return ev
		S.BOLT:
			_go(_target, 6.0, dt, 4.0)
			if _t <= 0.0 or _flat(_target) < 0.7:
				_set_state(S.ROAM, 0.0)
	return {}

## Host: it had to give up the grab (a handcart is too much for it): off it goes.
func let_go() -> void:
	carry = 0
	_cd = rng.randf_range(40.0, 60.0)
	_target = _away_point(position, Vector3(sin(rotation.y), 0, cos(rotation.y)), 12.0, 18.0)
	_set_state(S.BOLT, 6.0)

func _set_state(s: int, t: float) -> void:
	state = s
	_t = t

func _freeze(at: Vector3, then: int, secs: float) -> void:
	_look = at
	_after_freeze = then
	_set_state(S.FREEZE, secs)

## Who, if anyone, has it in their lamp's beam (eyes catch the light within `r` metres).
func _lit_by(pk: Dictionary, r: float) -> int:
	var head := position + Vector3(0, 0.95, 0) + Vector3(-sin(rotation.y), 0, -cos(rotation.y)) * 0.45
	for id in pk:
		var v: Dictionary = pk[id]
		if not bool(v.lamp):
			continue
		var to: Vector3 = head - (v.eye as Vector3)
		var d := to.length()
		if d < r and d > 0.1 and (v.look as Vector3).dot(to / d) > SPOT_COS:
			return id
	return 0

func _near_picker(pk: Dictionary) -> Vector3:
	var best := position + Vector3(1, 0, 0)
	var bd := INF
	for id in pk:
		var d := _flat(pk[id].pos)
		if d < bd:
			bd = d
			best = pk[id].pos
	return best

func _flat(p: Vector3) -> float:
	return Vector2(p.x - position.x, p.z - position.z).length()

## Somewhere open between rmin and rmax from `from`, roughly along `dir`.
func _away_point(from: Vector3, dir: Vector3, rmin: float, rmax: float) -> Vector3:
	var base := atan2(dir.z, dir.x) if Vector2(dir.x, dir.z).length() > 0.01 else rng.randf() * TAU
	for i in 16:
		var a := base + rng.randf_range(-0.6, 0.6) * (1.0 + i * 0.15)
		var r := rng.randf_range(rmin, rmax) * (1.0 - i * 0.03)
		var p := Vector3(from.x + cos(a) * r, 0, from.z + sin(a) * r)
		if world.snail_ok(p.x, p.z):
			p.y = world.ground_y(p.x, p.z)
			return p
	return _clamp_in(from + Vector3(cos(base), 0, sin(base)) * rmin)

func _clamp_in(p: Vector3) -> Vector3:
	p.x = clampf(p.x, world.play.position.x + 2.0, world.play.end.x - 2.0)
	p.z = clampf(p.z, world.play.position.y + 2.0, minf(world.play.end.y - 2.0, world.field_back + 1.5))
	p.y = world.ground_y(p.x, p.z)
	return p

func _face(at: Vector3, dt: float) -> void:
	var d := Vector3(at.x - position.x, 0, at.z - position.z)
	if d.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, dt * 4.0))

func _go(to: Vector3, speed: float, dt: float, turn := 2.5) -> void:
	var d := Vector3(to.x - position.x, 0, to.z - position.z)
	if d.length() < 0.05:
		_speed = 0.0
		return
	var want := atan2(-d.x, -d.z)
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, dt * turn))
	var fwd := Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	var k := clampf(fwd.dot(d.normalized()), 0.25, 1.0)
	_speed = move_toward(_speed, speed * k, dt * 6.0)
	var p := position + fwd * _speed * dt
	# round trees and props rather than through them
	if world.is_solid(p.x, p.z):
		for turn_a in [0.7, -0.7, 1.4, -1.4]:
			var f2 := fwd.rotated(Vector3.UP, turn_a)
			var p2 := position + f2 * _speed * dt
			if not world.is_solid(p2.x, p2.z):
				p = p2
				rotation.y += turn_a * minf(1.0, dt * 6.0)
				break
	p = _clamp_in(p)
	position = p

## Host: what everyone else needs.
func net_state() -> Array:
	return [snappedf(position.x, 0.001), snappedf(position.z, 0.001), snappedf(rotation.y, 0.001), state, carry, buck, snappedf(_look.x, 0.01), snappedf(_look.z, 0.01)]

# --- everyone: following the host, and the look of it --------------------------------------------

func apply_state(a: Array) -> void:
	if a.size() < 8:
		return
	_net_pos = Vector3(float(a[0]), 0, float(a[1]))
	_net_pos.y = world.ground_y(_net_pos.x, _net_pos.z)
	_net_yaw = float(a[2])
	if not _have:
		position = _net_pos
		rotation.y = _net_yaw
		_have = true
	state = int(a[3]) as S
	carry = int(a[4])
	_look = Vector3(float(a[6]), 0, float(a[7]))

func follow(dt: float) -> void:
	var before := position
	position = position.lerp(_net_pos, minf(1.0, dt * 8.0))
	rotation.y = lerp_angle(rotation.y, _net_yaw, minf(1.0, dt * 8.0))
	_speed = Vector2(position.x - before.x, position.z - before.z).length() / maxf(dt, 0.001)

## The eyes light up green-white when the viewer's own lamp is on them.
func eyeshine(eye: Vector3, look: Vector3, lamp: bool) -> void:
	if _shine_mat == null:
		return
	var k := 0.0
	if lamp:
		var h := _head.global_position + _head.global_basis * Vector3(0, 0.006, -0.06)
		var to := h - eye
		var d := to.length()
		if d > 0.3:
			var beam := clampf((look.dot(to / d) - 0.9) / 0.08, 0.0, 1.0)
			var facing := clampf((-(_head.global_basis.z).dot(-to / d) + 0.2) / 0.8, 0.0, 1.0)
			k = beam * facing * clampf(1.4 - d / 25.0, 0.0, 1.0)
	_shine_mat.albedo_color.a = lerpf(_shine_mat.albedo_color.a, k, 0.3)

func animate(dt: float) -> void:
	if state != _prev_state:
		if (state == S.BOLT or state == S.FLEE) and _prev_state != -1:
			# the alarm bark, a hoarse "bö" a roe deer gives as it runs
			Game.play_at("deer_bark", _head.global_position, get_parent(), 0.0, rng.randf_range(0.92, 1.06))
		_prev_state = state
	var run := clampf((_speed - 1.9) / 2.2, 0.0, 1.0)
	var mv := clampf(_speed / 0.35, 0.0, 1.0)
	var stride := lerpf(1.0, 2.7, run)
	_gait_prev = _gait
	_gait = fmod(_gait + dt * _speed / stride, 1.0)
	# hoof beats when it bounds: a thud as the hind feet hit
	if run > 0.5 and _gait < _gait_prev:
		Game.play_at("deer_thud", global_position, get_parent(), -3.0, rng.randf_range(0.9, 1.15))
	var walk_off := [0.25, 0.75, 0.0, 0.5]    # LF, RF, LH, RH: a diagonal walk
	var bound_off := [0.0, 0.06, 0.5, 0.56]   # front pair, then hind pair
	for i in _legs.size():
		var l: Array = _legs[i]
		var off := lerpf(walk_off[i], bound_off[i], run)
		var ph := TAU * (_gait + off)
		var amp := lerpf(0.32, 0.8, run) * mv
		var fold := maxf(0.0, cos(ph)) * lerpf(0.75, 1.5, run) * mv
		(l[0] as Node3D).rotation.x = sin(ph) * amp
		if bool(l[2]):
			(l[1] as Node3D).rotation.x = -fold
		else:
			(l[1] as Node3D).rotation.x = fold * 0.85
	# the body: a little bob at a walk, long leaps when it bounds
	var leap := maxf(0.0, sin(TAU * _gait)) * 0.24 * run
	var bob := absf(sin(TAU * _gait * 2.0)) * 0.012 * mv * (1.0 - run)
	_body.position.y = leap + bob
	_body.rotation.x = sin(TAU * _gait + 0.9) * 0.16 * run
	# neck and head: down to graze, low when sneaking, up and still when it stares
	var nx := 0.0
	var hx := 0.0
	var hy := 0.0
	var ear_k := 0.0              # -1 laid back, 1 pricked forward
	var graze_k := 0.0
	match state:
		S.ROAM:
			if _speed < 0.05 and _graze_on():
				# neck right down, nose to the grass
				nx = -1.75
				hx = 0.56
				graze_k = 1.0
			else:
				hy = sin(Time.get_ticks_msec() * 0.0007 + 1.3) * 0.35
		S.STALK:
			nx = -0.3
			hx = 0.15
			ear_k = 0.6
		S.FREEZE:
			nx = 0.18
			hx = -0.1
			ear_k = 1.0
			var to := Vector3(_look.x - global_position.x, 0, _look.z - global_position.z)
			if to.length() > 0.1:
				hy = clampf(wrapf(atan2(-to.x, -to.z) - rotation.y, -PI, PI), -0.9, 0.9)
		S.FLEE, S.BOLT:
			nx = -0.38 * run
			hx = 0.1
			ear_k = -1.0
	_neck_x = lerpf(_neck_x, nx, minf(1.0, dt * 3.0))
	_head_x = lerpf(_head_x, hx, minf(1.0, dt * 3.0))
	_head_y = lerpf(_head_y, hy, minf(1.0, dt * 4.0))
	_neck.rotation.x = _neck_x
	_head.rotation = Vector3(-0.38 + _head_x, _head_y, 0)
	# grazing, it leans a little onto the forelegs
	_dip = lerpf(_dip, graze_k, minf(1.0, dt * 3.0))
	_body.rotation.x -= 0.09 * _dip
	# ears: a flick now and then
	_flick_t -= dt
	if _flick_t <= 0.0:
		_flick_t = rng.randf_range(1.5, 4.0)
		_flick = 1.0
		_flick_ear = rng.randi() % 2
	_flick = maxf(0.0, _flick - dt * 6.0)
	for i in _ears.size():
		var e := _ears[i] as Node3D
		var sx := -1.0 if i == 0 else 1.0
		var f := sin(_flick * PI) * 0.35 if i == _flick_ear else 0.0
		e.rotation = Vector3(-0.25 - 0.2 * ear_k + maxf(0.0, -ear_k) * 0.95, sx * (-0.35 + ear_k * 0.2), sx * (-0.62 + f))
	# the tail goes up and the rump patch shows as it runs
	_tail_up = lerpf(_tail_up, 1.0 if (state == S.FLEE or state == S.BOLT or state == S.FREEZE) else 0.0, minf(1.0, dt * 5.0))
	_tail.rotation.x = -_tail_up * 1.1
	# a twig snapping behind you: the only warning
	if state == S.STALK:
		_twig_t -= dt
		if _twig_t <= 0.0:
			_twig_t = rng.randf_range(3.5, 7.0)
			Game.play_at("deer_twig", global_position + Vector3(0, 0.05, 0), get_parent(), -1.0, rng.randf_range(0.85, 1.2))
	_update_carried(dt, run)

func _graze_on() -> bool:
	return _graze > 0.0 or not Net.is_host()

## The bucket hanging from its mouth by the handle.
func _update_carried(dt: float, run: float) -> void:
	if carry == 0:
		if _carried:
			_carried.queue_free()
			_carried = null
		return
	if _carried == null or _carried_tier != Gear.container_tier():
		if _carried:
			_carried.queue_free()
		_carried_tier = Gear.container_tier()
		_carried = Gear.container_model(_carried_tier)
		_carried.scale = Vector3.ONE * 0.78
		_carried_grip = float(_carried.get_meta("grip", 0.4)) * 0.78
		var sh := Gear.add_shells(_carried, 12, 5)
		Gear.set_fill(_carried, 0.5, 6, sh)
		_carried.top_level = true
		add_child(_carried)
		Gear.no_shadows(_carried, 0)
	var mouth := _head.global_position + _head.global_basis * Vector3(0, -0.07, -0.16)
	# a pendulum on the handle, kicked by every leap
	var acc := -sin(TAU * _gait) * 9.0 * run
	_swing_v += (-_swing * 30.0 + acc) * dt
	_swing_v *= exp(-dt * 2.5)
	_swing += _swing_v * dt
	var b := Basis(Vector3.UP, rotation.y + PI / 2) * Basis(Vector3.RIGHT, clampf(_swing, -0.7, 0.7))
	_carried.global_basis = b.scaled(Vector3.ONE * 0.78)
	_carried.global_position = mouth - b * Vector3(0, _carried_grip, 0)
