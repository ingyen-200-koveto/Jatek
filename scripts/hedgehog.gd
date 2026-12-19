class_name Hedgehog
extends Node3D
## A hedgehog out for the same snails as the pickers. It snuffles about, trots to a snail and eats
## it, and rolls into a ball when someone comes too close (or runs at it), then hurries off.
## The host runs it and sends [x, z, yaw, state] about ten times a second; everyone else follows.

enum S { WANDER, SEEK, EAT, CURL, LEAVE }

const EAT_TIME := 3.2
const SCARE_R := 2.0            # walking up to it this close makes it curl up
const SCARE_RUN_R := 3.4        # running, it hears you from further away
const BODY_R := 0.24            # pickers cannot walk through it

var world: World
var field: SnailField
var state := S.WANDER
var curl := 0.0                 # 0 walking about, 1 a tight ball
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

func _build() -> void:
	_body = Node3D.new()
	_body.position = Vector3(0, 0.085, 0)
	add_child(_body)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the soft underside and the coat the spines grow out of
	MeshLib.ellipsoid_into(st, Vector3(0, -0.012, 0.0), Vector3(0.088, 0.062, 0.135), Color(0.58, 0.45, 0.33), 14)
	MeshLib.ellipsoid_into(st, Vector3(0, 0.008, 0.012), Vector3(0.098, 0.078, 0.148), Color(0.24, 0.17, 0.11), 16)
	# banded spines: dark at the root, a pale band, a dark tip; they lie back towards the tail
	var n := 0
	var tries := 0
	while n < 420 and tries < 4000:
		tries += 1
		var u := rng.randf_range(-1.0, 1.0)
		var a := rng.randf() * TAU
		var d := Vector3(sqrt(1.0 - u * u) * cos(a), u, sqrt(1.0 - u * u) * sin(a))
		if d.y < -0.15:
			continue
		if d.z < -0.62 and d.y < 0.55:
			continue          # leave the face clear
		var base := Vector3(d.x * 0.094, 0.008 + d.y * 0.074, 0.012 + d.z * 0.142)
		var dir := (d + Vector3(0, 0.15, 0.9)).normalized()
		var L := rng.randf_range(0.045, 0.062) * (0.75 if d.z < -0.3 else 1.0)
		_spine(st, base, dir, L, 0.0042)
		n += 1
	st.generate_normals()
	_body.add_child(MeshLib.mi(st.commit(), MeshLib.vc(0.62)))
	# the head with its pointed snout
	_head = Node3D.new()
	_head.position = Vector3(0, -0.005, -0.125)
	_body.add_child(_head)
	var hs := SurfaceTool.new()
	hs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face := Color(0.66, 0.53, 0.4)
	MeshLib.ellipsoid_into(hs, Vector3(0, 0.0, 0.0), Vector3(0.055, 0.05, 0.06), face, 12)
	MeshLib.tube_into(hs, [Vector3(0, -0.006, -0.035), Vector3(0, -0.016, -0.075), Vector3(0, -0.022, -0.098)], 0.03, 0.011, face.darkened(0.05), 10)
	MeshLib.ellipsoid_into(hs, Vector3(0, -0.022, -0.103), Vector3(0.012, 0.01, 0.01), Color(0.05, 0.04, 0.04), 8)
	for sx in [-1.0, 1.0]:
		MeshLib.ellipsoid_into(hs, Vector3(sx * 0.044, 0.04, 0.012), Vector3(0.014, 0.016, 0.007), Color(0.5, 0.36, 0.26), 8,
			Basis(Vector3.UP, sx * 0.5))
	hs.generate_normals()
	_head.add_child(MeshLib.mi(hs.commit(), MeshLib.vc(0.7)))
	var eye := MeshLib.std(Color(0.02, 0.02, 0.025), 0.12)
	for sx in [-1.0, 1.0]:
		_head.add_child(MeshLib.sphere(0.0085, eye, Vector3(sx * 0.03, 0.014, -0.042), 10))
	var foot := MeshLib.std(Color(0.42, 0.3, 0.22), 0.8)
	for fz in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			var f := MeshLib.sphere(0.018, foot, Vector3(sx * 0.055, 0.014, fz * 0.07), 8)
			f.scale = Vector3(1.0, 0.7, 1.4)
			add_child(f)
			_feet.append(f)

func _spine(st: SurfaceTool, base: Vector3, dir: Vector3, length: float, r: float) -> void:
	# a thin four-sided cone, coloured in bands along its length
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := side.cross(dir).normalized()
	var dark := Color(0.16, 0.11, 0.07)
	var pale := Color(0.86, 0.8, 0.66)
	var mid := base + dir * length * 0.55
	var tip := base + dir * length
	var ring0: Array = []
	var ring1: Array = []
	for k in 4:
		var a := TAU * k / 4.0
		var o := side * cos(a) + up * sin(a)
		ring0.append(base + o * r)
		ring1.append(mid + o * r * 0.55)
	for k in 4:
		var k2 := (k + 1) % 4
		_tri(st, ring0[k], ring0[k2], ring1[k2], dark, dark, pale)
		_tri(st, ring0[k], ring1[k2], ring1[k], dark, pale, pale)
		_tri(st, ring1[k], ring1[k2], tip, pale, pale, dark)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)

# --- host: what it does --------------------------------------------------------------------------

func host_step(dt: float, pickers: Array) -> void:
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
		return
	if scared:
		_set_state(S.CURL, rng.randf_range(6.0, 10.0))
		_speed = 0.0
		return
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
				return
			if _flat(s.position) < 0.15:
				_set_state(S.EAT, EAT_TIME)
				_speed = 0.0
				return
			_go(s.position, 0.4, dt)
		S.EAT:
			_speed = 0.0
			var s := field.get_snail(_snail_id)
			if s == null or s.state != Snail.State.CRAWL:
				_set_state(S.WANDER, 0.0)     # someone took it from under its nose
				return
			if _t <= 0.0:
				Net.to_all("gone", [_snail_id, "hog", 0])
				_hungry_t = rng.randf_range(5.0, 9.0)
				_set_state(S.WANDER, 0.0)
		S.LEAVE:
			_go(_target, 0.55, dt)
			if _t <= 0.0 or _flat(_target) < 0.2:
				_set_state(S.WANDER, 0.0)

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
		if sn.state != Snail.State.CRAWL:
			continue
		var d := _flat(sn.position)
		if d < bd:
			bd = d
			best = sn
	return best

func _clamp_in(p: Vector3) -> Vector3:
	p.x = clampf(p.x, World.PLAY.position.x + 1.5, World.PLAY.end.x - 1.5)
	p.z = clampf(p.z, World.PLAY.position.y + 1.5, World.DITCH_Z + 1.0)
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
	if state != _prev_state:
		if state == S.CURL:
			Game.play_at("hog_huff", global_position + Vector3(0, 0.1, 0), get_parent(), -2.0, rng.randf_range(0.92, 1.08))
		elif state == S.EAT:
			_munch_t = 0.0
		_prev_state = state
	var want_curl := 1.0 if state == S.CURL else 0.0
	curl = move_toward(curl, want_curl, dt * (5.0 if want_curl > curl else 0.9))
	var c := curl * curl * (3.0 - 2.0 * curl)
	_walk += dt * _speed * 38.0
	var bob := absf(sin(_walk)) * 0.006 * minf(1.0, _speed * 4.0)
	_body.position = Vector3(0, lerpf(0.085, 0.092, c) + bob, lerpf(0.0, 0.01, c))
	_body.scale = Vector3(1.0, 1.0, 1.0).lerp(Vector3(1.1, 1.22, 0.84), c)
	_body.rotation.x = lerpf(0.0, -0.12, c)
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
