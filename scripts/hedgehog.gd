class_name Hedgehog
extends Node3D
## A hedgehog out for the same snails as the pickers. It snuffles about, trots to a snail and eats
## it, and rolls into a ball when someone comes too close (or runs at it), then hurries off.
## The host runs it and sends [x, z, yaw, state] about ten times a second; everyone else follows.

enum S { WANDER, SEEK, EAT, CURL, LEAVE, POINT }

const EAT_TIME := 3.2
const SCARE_R := 2.0            # walking up to it this close makes it curl up
const SCARE_RUN_R := 3.4        # running, it hears you from further away
const BODY_R := 0.24            # pickers cannot walk through it

var world: World
var field: SnailField
var state := S.WANDER
var curl := 0.0                 # 0 walking about, 1 a tight ball
var friend := false             # it lives on the worms of our compost heap (see _friend_step)
var _sniff := 0.0
var rng := RandomNumberGenerator.new()

var _body: Node3D
var _head: Node3D
var _feet: Array = []
var _target := Vector3.ZERO
var _snail_id := 0
var _t := 0.0                   # time left in the current state
var _look_t := 0.0
var _hungry_t := 0.0            # after a meal it wanders a while before looking again
var _walk := 0.0                # walk cycle
var _speed := 0.0
var _sniff_t := 2.0
var _munch_t := 0.0
var _last_pick: Array = []      # host: picker positions last step, to tell who is running
# clients
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _have := false

func setup(w: World, f: SnailField, seed_v: int) -> void:
	world = w
	field = f
	rng.seed = seed_v
	_build()

# --- the model -----------------------------------------------------------------------------------
# A European hedgehog at about life size: some 2800 banded spines (pale root, dark brown middle,
# cream band, brownish tip) lying back over the body, a skirt of coarse brown fur round the sides,
# a furry pointed face with a wet black nose and small shiny eyes, short legs with clawed feet.

var _spine_mat: ShaderMaterial

func _build() -> void:
	_body = Node3D.new()
	_body.position = Vector3(0, 0.085, 0)
	add_child(_body)
	var coat_r := Vector3(0.096, 0.076, 0.146)
	var coat_c := Vector3(0, 0.008, 0.012)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the belly and the skin the spines grow out of (seen between them as a grizzled brown)
	MeshLib.ellipsoid_into(st, Vector3(0, -0.014, 0.0), Vector3(0.086, 0.06, 0.132), Color(0.4, 0.31, 0.23), 18)
	MeshLib.ellipsoid_into(st, coat_c, coat_r, Color(0.3, 0.23, 0.16, 1.0), 22)
	st.generate_normals()
	_body.add_child(MeshLib.mi(st.commit(), _fur_mat()))
	_spine_mat = MeshLib.shader_mat("res://shaders/spine.gdshader")
	_body.add_child(_quills(coat_c, coat_r, 15000, false))
	var hair_mat := MeshLib.shader_mat("res://shaders/spine.gdshader")
	hair_mat.set_shader_parameter("hair", 1.0)
	var skirt := _quills(coat_c, coat_r * Vector3(1.02, 1.0, 1.0), 6500, true)
	skirt.material_override = hair_mat
	_body.add_child(skirt)
	# the head: a furry cone of a face ending in the nose
	_head = Node3D.new()
	_head.position = Vector3(0, -0.008, -0.118)
	_body.add_child(_head)
	var hs := SurfaceTool.new()
	hs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := [  # z, y, half width, half height
		[0.03, 0.006, 0.04, 0.038], [0.008, 0.004, 0.044, 0.042], [-0.016, 0.0, 0.043, 0.04], [-0.038, -0.005, 0.036, 0.033],
		[-0.058, -0.011, 0.027, 0.025], [-0.075, -0.016, 0.018, 0.017], [-0.088, -0.02, 0.012, 0.012], [-0.097, -0.022, 0.009, 0.009]]
	_loft(hs, prof, 16)
	# ears: small and round, half hidden in the fur
	for sx in [-1.0, 1.0]:
		MeshLib.ellipsoid_into(hs, Vector3(sx * 0.029, 0.04, -0.008), Vector3(0.008, 0.009, 0.0035), Color(0.22, 0.16, 0.11), 10,
			Basis(Vector3.UP, sx * 0.7) * Basis(Vector3.FORWARD, sx * 0.3))
	hs.generate_normals()
	_head.add_child(MeshLib.mi(hs.commit(), _fur_mat(true)))
	var face_hair := _face_fur(prof)
	face_hair.material_override = hair_mat
	_head.add_child(face_hair)
	var wet := MeshLib.std(Color(0.035, 0.03, 0.03), 0.12)
	wet.metallic_specular = 0.8
	var nose := MeshLib.sphere(0.0105, wet, Vector3(0, -0.021, -0.1), 14)
	nose.scale = Vector3(1.0, 0.85, 0.9)
	_head.add_child(nose)
	var eye := MeshLib.std(Color(0.015, 0.012, 0.012), 0.04)
	eye.metallic_specular = 1.0
	eye.clearcoat_enabled = true
	eye.clearcoat = 1.0
	eye.clearcoat_roughness = 0.12
	for sx in [-1.0, 1.0]:
		_head.add_child(MeshLib.sphere(0.0062, eye, Vector3(sx * 0.0265, 0.011, -0.046), 12))
		# whiskers
		var ws := SurfaceTool.new()
		ws.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 5:
			var root := Vector3(sx * 0.012, -0.016 + k * 0.003, -0.082 + k * 0.004)
			var out := Vector3(sx * 1.0, rng.randf_range(-0.25, 0.2), rng.randf_range(0.1, 0.5)).normalized()
			MeshLib.tube_into(ws, [root, root + out * 0.014, root + out * 0.03 + Vector3(0, -0.004, 0)], 0.0005, 0.0002, Color(0.1, 0.08, 0.07), 3)
		_head.add_child(MeshLib.mi(ws.commit(), MeshLib.vc(0.5)))
	# legs and clawed feet
	var foot_m := _fur_mat()
	var toe_m := MeshLib.std(Color(0.3, 0.23, 0.2), 0.6)
	var claw_m := MeshLib.std(Color(0.06, 0.05, 0.045), 0.35)
	for fz in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			var f := Node3D.new()
			f.position = Vector3(sx * 0.042, 0.0, fz * 0.066)
			var fs := SurfaceTool.new()
			fs.begin(Mesh.PRIMITIVE_TRIANGLES)
			MeshLib.tube_into(fs, [Vector3(0, 0.05, 0.006 * fz), Vector3(0, 0.026, 0), Vector3(0, 0.008, -0.004)], 0.013, 0.006, Color(0.15, 0.1, 0.08), 8)
			fs.generate_normals()
			f.add_child(MeshLib.mi(fs.commit(), foot_m))
			# a small narrow foot, not a disc: the toes spread a little at the front
			var pad := MeshLib.sphere(0.01, toe_m, Vector3(0, 0.005, -0.008), 10)
			pad.scale = Vector3(0.8, 0.45, 1.15)
			f.add_child(pad)
			for k in 5:
				var ang := (float(k) - 2.0) * 0.32
				var c := MeshLib.cyl(0.0, 0.0018, 0.007, claw_m, Vector3(sin(ang) * 0.011, 0.004, -0.018 - cos(ang) * 0.004),
					Vector3(-PI / 2 - 0.25, ang, 0), 5)
				f.add_child(c)
			add_child(f)
			_feet.append(f)

func _fur_mat(face := false) -> ShaderMaterial:
	var m := MeshLib.shader_mat("res://shaders/fur.gdshader")
	m.set_shader_parameter("face", 1.0 if face else 0.0)
	return m

## Spines (or, with hair = true, the coarse fur of the skirt) spread evenly over the coat.
func _quills(c: Vector3, r: Vector3, n_dirs: int, hair: bool) -> MultiMeshInstance3D:
	var xf: Array = []
	var cd: Array = []
	var golden := PI * (3.0 - sqrt(5.0))
	for i in n_dirs:
		var y := 1.0 - 2.0 * (float(i) + 0.5) / n_dirs
		var rr := sqrt(1.0 - y * y)
		var th := golden * i
		var d := Vector3(cos(th) * rr, y, sin(th) * rr)
		d = (d + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.012).normalized()
		var face := d.z < -0.5 and d.y < 0.42 + (d.z + 0.5) * -0.6
		var keep := false
		if hair:
			# the skirt between the spines and the belly
			# and the cheeks and throat in front of the spines
			keep = (d.y > -0.55 and d.y < -0.1 + rng.randf_range(-0.06, 0.06) and not (d.z < -0.82)) or (face and d.y > -0.6)
		else:
			keep = d.y > -0.24 + rng.randf_range(-0.07, 0.07) and not face
		if not keep:
			continue
		var base := c + d * r * 0.985
		var nrm := Vector3(d.x / r.x, d.y / r.y, d.z / r.z).normalized()
		var back := Vector3(0, -0.15, 1.0) if not hair else Vector3(0, -1.0, 0.35)
		var t := back - nrm * back.dot(nrm)
		if t.length() < 0.15:
			t = Vector3(0, -1, 0.2) - nrm * Vector3(0, -1, 0.2).dot(nrm)
		t = t.normalized()
		var lift := rng.randf_range(0.22, 0.48) if not hair else rng.randf_range(0.15, 0.4)
		var dir := (t * cos(lift) + nrm * sin(lift) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.14).normalized()
		var L := rng.randf_range(0.021, 0.029)
		if hair:
			L = rng.randf_range(0.016, 0.028)
		elif d.z < -0.3:
			L *= lerpf(1.0, 0.62, clampf((-d.z - 0.3) / 0.5, 0.0, 1.0))   # short on the brow
		L *= lerpf(0.7, 1.0, smoothstep(-0.12, 0.2, d.y)) if not hair else 1.0
		var zb := dir
		var yb := (nrm - zb * nrm.dot(zb)).normalized()
		var xb := yb.cross(zb)
		xf.append(Transform3D(Basis(xb, yb, zb).scaled(Vector3.ONE * L), base))
		cd.append(Color(rng.randf(), rng.randf(), rng.randf(), 1.0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quill_mesh(0.05 if not hair else 0.035)
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_custom_data(i, cd[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _spine_mat
	return mmi

## A three-sided quill one unit long down +Z, thickest at the root.
static func _quill_mesh(r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[0.0, r], [0.45, r * 0.9], [0.8, r * 0.55]]
	var pts: Array = []
	for ring in rings:
		var row: Array = []
		for k in 3:
			var a := TAU * k / 3.0
			row.append([Vector3(cos(a) * float(ring[1]), sin(a) * float(ring[1]), float(ring[0])), Vector3(cos(a), sin(a), 0.0)])
		pts.append(row)
	for j in 2:
		for k in 3:
			var k2 := (k + 1) % 3
			for q in [pts[j][k], pts[j + 1][k], pts[j + 1][k2], pts[j][k], pts[j + 1][k2], pts[j][k2]]:
				st.set_normal(q[1])
				st.add_vertex(q[0])
	for k in 3:
		var k2 := (k + 1) % 3
		for q in [pts[2][k], [Vector3(0, 0, 1), (pts[2][k][1] + pts[2][k2][1]).normalized()], pts[2][k2]]:
			st.set_normal(q[1])
			st.add_vertex(q[0])
	return st.commit()

## Short hair round the face, lying back from the snout, with longer tufts on the cheeks.
func _face_fur(prof: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quill_mesh(0.03)
	var xf: Array = []
	for i in 1700:
		var k := rng.randf_range(0.0, 4.6)
		var j := int(k)
		var f := k - j
		var a: Array = prof[j]
		var b: Array = prof[j + 1]
		var z := lerpf(a[0], b[0], f)
		var y := lerpf(a[1], b[1], f)
		var hw := lerpf(a[2], b[2], f)
		var hh := lerpf(a[3], b[3], f)
		var ang := rng.randf() * TAU
		var nrm := Vector3(cos(ang) / hw, sin(ang) / hh, 0.0).normalized()
		var base := Vector3(cos(ang) * hw, y + sin(ang) * hh, z)
		# not over the eyes
		if base.y > 0.0 and absf(absf(base.x) - 0.0265) < 0.01 and absf(z + 0.046) < 0.012:
			continue
		var dir := (Vector3(0, 0, 1) * 0.8 + nrm * 0.45 + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * 0.15).normalized()
		var L := rng.randf_range(0.007, 0.013) * lerpf(1.9, 0.6, k / 4.6)
		var yb := (nrm - dir * nrm.dot(dir)).normalized()
		xf.append(Transform3D(Basis(yb.cross(dir), yb, dir).scaled(Vector3.ONE * L), base))
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 1.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi

## A smooth tube through elliptical rings [z, y, half width, half height] running towards -z (the
## nose), capped at the end; wound so the outside faces out.
func _loft(st: SurfaceTool, prof: Array, seg: int) -> void:
	var rings: Array = []
	for p in prof:
		var row: Array = []
		for k in seg + 1:
			var a := TAU * k / seg
			row.append(Vector3(cos(a) * float(p[2]), float(p[1]) + sin(a) * float(p[3]), float(p[0])))
		rings.append(row)
	var col := Color(0.34, 0.25, 0.18)
	for j in rings.size() - 1:
		for k in seg:
			for q in [rings[j][k], rings[j + 1][k + 1], rings[j + 1][k], rings[j][k], rings[j][k + 1], rings[j + 1][k + 1]]:
				_lv(st, col, q)
	var last: Array = rings[-1]
	var tip := Vector3(0, float(prof[-1][1]), float(prof[-1][0]) - 0.004)
	for k in seg:
		for q in [last[k], last[k + 1], tip]:
			_lv(st, col, q)


# The ears go into the same SurfaceTool with normals and UVs, so every vertex here carries them too;
# generate_normals() replaces the placeholder normal afterwards.
func _lv(st: SurfaceTool, col: Color, q: Vector3) -> void:
	st.set_color(col)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(q)

# --- host: what it does --------------------------------------------------------------------------

func host_step(dt: float, pickers: Array) -> Dictionary:
	_t -= dt
	_look_t -= dt
	_hungry_t -= dt
	# who is close, and are they running?
	var near_d := INF
	var near_p := Vector3.ZERO
	var running := false
	for i in pickers.size():
		var p: Vector3 = pickers[i]
		var d := Vector2(p.x - position.x, p.z - position.z).length()
		if i < _last_pick.size():
			var v := Vector2(p.x - (_last_pick[i] as Vector3).x, p.z - (_last_pick[i] as Vector3).z).length() / maxf(dt, 0.001)
			if v > 2.6 and d < SCARE_RUN_R:
				running = true
		if d < near_d:
			near_d = d
			near_p = p
	_last_pick = pickers.duplicate()
	if friend:
		return _friend_step(dt, near_d, near_p, running and near_d < 0.75)
	var scared := near_d < SCARE_R or running
	if state == S.CURL:
		if scared:
			_t = maxf(_t, 1.5)
		if _t <= 0.0:
			_set_state(S.LEAVE, 4.5)
			var away := Vector3(position.x - near_p.x, 0, position.z - near_p.z).normalized()
			if away == Vector3.ZERO:
				away = Vector3(1, 0, 0)
			_target = _clamp_in(position + away * 4.5)
		_speed = 0.0
		return {}
	if scared:
		_set_state(S.CURL, rng.randf_range(6.0, 10.0))
		_speed = 0.0
		return {}
	match state:
		S.WANDER:
			if _t <= 0.0 or _flat(_target) < 0.15:
				_target = world.snail_spot_near(rng, position, 1.2, 4.5)
				_t = rng.randf_range(4.0, 8.0)
			if _look_t <= 0.0 and _hungry_t <= 0.0:
				_look_t = 1.2
				var s := _find_snail(5.5)
				if s:
					_snail_id = s.id
					_set_state(S.SEEK, 20.0)
			_go(_target, 0.26, dt)
		S.SEEK:
			var s := field.get_snail(_snail_id)
			if s == null or s.state != Snail.State.CRAWL or _t <= 0.0:
				_set_state(S.WANDER, 0.0)
				return {}
			if _flat(s.position) < 0.15:
				_set_state(S.EAT, EAT_TIME)
				_speed = 0.0
				return {}
			_go(s.position, 0.4, dt)
		S.EAT:
			_speed = 0.0
			var s := field.get_snail(_snail_id)
			if s == null or s.state != Snail.State.CRAWL:
				_set_state(S.WANDER, 0.0)     # someone took it from under its nose
				return {}
			if _t <= 0.0:
				Net.to_all("gone", [_snail_id, "hog", 0])
				_hungry_t = rng.randf_range(5.0, 9.0)
				_set_state(S.WANDER, 0.0)
		S.LEAVE:
			_go(_target, 0.55, dt)
			if _t <= 0.0 or _flat(_target) < 0.2:
				_set_state(S.WANDER, 0.0)
	return {}

## Fed at home it leaves the snails alone. It keeps the pickers company, sniffs out the rare ones
## and waits beside them until somebody comes. Only being run over makes it roll up.
func _friend_step(dt: float, near_d: float, near_p: Vector3, bumped: bool) -> Dictionary:
	if state == S.CURL or bumped:
		if bumped and state != S.CURL:
			_set_state(S.CURL, 2.2)
		elif bumped:
			_t = maxf(_t, 1.0)
		_speed = 0.0
		if _t <= 0.0:
			_set_state(S.WANDER, 0.0)
		return {}
	if state != S.SEEK and state != S.POINT and _look_t <= 0.0:
		_look_t = 0.9
		var r := _find_rare(34.0)
		if r:
			_snail_id = r.id
			_set_state(S.SEEK, 90.0)
	if state == S.SEEK or state == S.POINT:
		var s := field.get_snail(_snail_id)
		if s == null or s.state != Snail.State.CRAWL:
			_set_state(S.WANDER, 0.0)
			return {}
		var d := _flat(s.position)
		if d > (0.62 if state == S.POINT else 0.36):
			_go(s.position, (1.5 if near_d < 9.0 else 0.8) if d > 1.2 else 0.5, dt)
			return {}
		_speed = 0.0
		var to := s.position - position
		if d > 0.05:
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(1.0, dt * 4.0))
		if state != S.POINT:
			_set_state(S.POINT, 1.0)
			return {"found": [_snail_id, s.position.x, s.position.z]}
		return {}
	if near_d > 3.6 and near_d < 80.0:
		_go(near_p, clampf(near_d * 0.32, 0.5, 3.2), dt)
	elif _t <= 0.0 or _flat(_target) < 0.15:
		_target = world.snail_spot_near(rng, near_p if near_d < 80.0 else position, 1.0, 3.0)
		_t = rng.randf_range(3.0, 7.0)
	else:
		_go(_target, 0.3, dt)
	return {}

func _find_rare(r: float) -> Snail:
	var best: Snail = null
	var bd := r
	for x in field.snails.values():
		var sn := x as Snail
		if sn.state != Snail.State.CRAWL or not Snail.is_rare(sn.species) or Snail.lives_in_water(sn.species):
			continue
		var d := _flat(sn.position)
		if d < bd:
			bd = d
			best = sn
	return best

func _set_state(s: int, t: float) -> void:
	state = s
	_t = t

func _flat(p: Vector3) -> float:
	return Vector2(p.x - position.x, p.z - position.z).length()

func _find_snail(r: float) -> Snail:
	var best: Snail = null
	var bd := r
	for x in field.snails.values():
		var sn := x as Snail
		if sn.state != Snail.State.CRAWL or sn.species == Snail.Species.GOLDEN:
			continue
		var d := _flat(sn.position)
		if d < bd:
			bd = d
			best = sn
	return best

func _clamp_in(p: Vector3) -> Vector3:
	p.x = clampf(p.x, world.play.position.x + 1.5, world.play.end.x - 1.5)
	p.z = clampf(p.z, world.play.position.y + 1.5, minf(world.play.end.y - 1.5, world.field_back + 1.0))
	return p

func _go(to: Vector3, speed: float, dt: float) -> void:
	var d := Vector3(to.x - position.x, 0, to.z - position.z)
	if d.length() < 0.02:
		_speed = 0.0
		return
	var want := atan2(-d.x, -d.z)
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, dt * 3.0))
	# it walks where its nose points, so it curves round instead of sliding sideways
	var fwd := Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	var k := clampf(fwd.dot(d.normalized()), 0.2, 1.0)
	_speed = speed * k
	var p := _clamp_in(position + fwd * _speed * dt)
	p.y = world.ground_y(p.x, p.z)
	position = p

## Host: what everyone else needs.
func net_state() -> Array:
	return [snappedf(position.x, 0.001), snappedf(position.z, 0.001), snappedf(rotation.y, 0.001), state]

# --- everyone: following the host, and the look of it --------------------------------------------

func apply_state(a: Array) -> void:
	if a.size() < 4:
		return
	_net_pos = Vector3(float(a[0]), 0, float(a[1]))
	_net_pos.y = world.ground_y(_net_pos.x, _net_pos.z)
	_net_yaw = float(a[2])
	if not _have:
		position = _net_pos
		rotation.y = _net_yaw
		_have = true
	if int(a[3]) != state:
		state = int(a[3]) as S

func follow(dt: float) -> void:
	# clients ease towards what the host sent
	var before := position
	position = position.lerp(_net_pos, minf(1.0, dt * 8.0))
	rotation.y = lerp_angle(rotation.y, _net_yaw, minf(1.0, dt * 8.0))
	_speed = Vector2(position.x - before.x, position.z - before.z).length() / maxf(dt, 0.001)

var _prev_state := -1

func animate(dt: float) -> void:
	# a faint line through the grass where it went
	if world:
		world.step_at(get_instance_id(), global_position, 0.12, 0.17)
	if state != _prev_state:
		if state == S.CURL:
			Game.play_at("hog_huff", global_position + Vector3(0, 0.1, 0), get_parent(), -2.0, rng.randf_range(0.92, 1.08))
		elif state == S.EAT:
			_munch_t = 0.0
		_prev_state = state
	var want_curl := 1.0 if state == S.CURL else 0.0
	curl = move_toward(curl, want_curl, dt * (5.0 if want_curl > curl else 0.9))
	var c := curl * curl * (3.0 - 2.0 * curl)
	_walk += dt * minf(_speed, 1.1) * 38.0
	if state == S.POINT:
		# "here! here!"
		_sniff -= dt
		if _sniff <= 0.0:
			_sniff = rng.randf_range(2.0, 3.2)
			NightAid.far_sound("szuszog", global_position + Vector3(0, 0.1, 0), get_parent(), 2.0, 6.0, 60.0, rng.randf_range(0.94, 1.1))
	var bob := absf(sin(_walk)) * 0.006 * minf(1.0, _speed * 4.0)
	# rolling up: the spiny back is pulled forward and down over the face and the belly
	_body.position = Vector3(0, lerpf(0.085, 0.108, c) + bob, lerpf(0.0, -0.012, c))
	_body.scale = Vector3(1.0, 1.0, 1.0).lerp(Vector3(1.06, 1.12, 0.8), c)
	_body.rotation.x = lerpf(0.0, -1.05, c)
	if _spine_mat:
		_spine_mat.set_shader_parameter("bristle", c)
	var sniff := sin(Time.get_ticks_msec() * 0.03) * 0.04 if state != S.CURL and state != S.EAT else 0.0
	var dip := 0.0
	if state == S.EAT:
		dip = 0.35 + sin(Time.get_ticks_msec() * 0.018) * 0.12
	_head.position = Vector3(0, lerpf(-0.005, -0.02, c), lerpf(-0.125, -0.07, c))
	_head.rotation = Vector3(lerpf(dip, 1.5, c) + sniff * 0.5, sniff, 0)
	_head.scale = Vector3.ONE * lerpf(1.0, 0.55, c)
	for i in _feet.size():
		var f := _feet[i] as Node3D
		f.visible = c < 0.5
		var ph := _walk + (PI if (i == 1 or i == 2) else 0.0)
		f.position.z = (-0.07 if i < 2 else 0.07) + sin(ph) * 0.018 * minf(1.0, _speed * 4.0)
	# sounds: snuffling about, crunching a snail
	_sniff_t -= dt
	if _sniff_t <= 0.0 and (state == S.WANDER or state == S.SEEK):
		_sniff_t = rng.randf_range(2.5, 5.0)
		Game.play_at("hog_sniff", global_position + Vector3(0, 0.1, -0.15), get_parent(), -6.0, rng.randf_range(0.9, 1.15))
	if state == S.EAT:
		_munch_t -= dt
		if _munch_t <= 0.0:
			_munch_t = 1.3
			Game.play_at("hog_munch", global_position + Vector3(0, 0.08, -0.2), get_parent(), -4.0, rng.randf_range(0.9, 1.1))
