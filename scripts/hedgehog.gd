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
# A European hedgehog a little over life size, modelled in tools/blender/sun_shape.py and sun.py: one
# smooth skin over a small skeleton, a coat of short fur (Fur), some 6000 spines that each know their
# place on the back and in the ball (SpineCoat), eyes between lids, a wet nose, claws and whiskers.

const GLB := "res://assets/animals/sun.glb"
const SPINES := "res://assets/animals/sun_tuskek.res"
const BALL := Vector4(0.0, 0.0880, 0.0060, 0.0740)     # rolled up: the middle and the size of the skin
const NECK := Vector3(0.0, 0.0930, -0.0900)
static var _scene: PackedScene

var rig: AnimalRig
var _fur: Fur
var _spines: ShaderMaterial
var _fringe: ShaderMaterial
var _fore: MultiMeshInstance3D       # the spines on the forehead turn with the head
var _small: Array[MeshInstance3D] = []  # eyes, nose, claws: tucked away in the ball
var _eyes: ShaderMaterial
var _legs: Array = []                # [hip, knee, heel, front, right]
var _ears: Array = []

func _build() -> void:
	if _scene == null:
		_scene = load(GLB)
	_body = Node3D.new()
	add_child(_body)
	rig = AnimalRig.new(_body, _scene)
	_fur = Fur.new(rig.parts["sun_bor"], {"hair_len": 0.0135, "cell": 0.00082, "lay": 0.80, "ball": BALL})
	_eyes = MeshLib.own_shader_mat("res://shaders/szem.gdshader")
	_eyes.set_shader_parameter("iris", Color(0.13, 0.065, 0.03))
	_eyes.set_shader_parameter("pupil", 0.66)
	_eyes.set_shader_parameter("lid", Color(0.17, 0.12, 0.09))
	(rig.parts["sun_szem"] as MeshInstance3D).material_override = _eyes
	var wet := MeshLib.own_shader_mat("res://shaders/szor.gdshader")
	wet.set_shader_parameter("cell", 0.0011)
	wet.set_shader_parameter("fade", 0.0)
	(rig.parts["sun_orr"] as MeshInstance3D).material_override = wet
	(rig.parts["sun_karom"] as MeshInstance3D).material_override = MeshLib.vc(0.45)
	for k in ["sun_szem", "sun_orr", "sun_karom"]:
		_small.append(rig.parts[k])
	_head = rig.pivot("head", _body)
	for s in ["L", "R"]:
		_ears.append(rig.pivot("ear." + s, _head))
	for pre in ["fl", "hl"]:
		for s in ["L", "R"]:
			var hip := rig.pivot(pre + "_up." + s, _body)
			var knee := rig.pivot(pre + "_lo." + s, hip)
			_legs.append([hip, knee, rig.pivot(pre + "_ft." + s, knee), pre == "fl", s == "R"])
	var coat := load(SPINES) as SpineCoat
	_spines = MeshLib.own_shader_mat("res://shaders/tuske.gdshader")
	_fringe = MeshLib.own_shader_mat("res://shaders/tuske.gdshader")
	_fringe.set_shader_parameter("hair", 1.0)
	_grow(coat.grown("back"), _spines)
	_grow(coat.grown("fringe"), _fringe)
	_fore = _grow(coat.grown("fore"), _spines)

func _grow(mm: MultiMesh, m: ShaderMaterial) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	_body.add_child(n)
	return n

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
		if sn.state != Snail.State.CRAWL or sn.perch >= 0 or not Snail.is_rare(sn.species) or Snail.lives_in_water(sn.species):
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
		if sn.state != Snail.State.CRAWL or sn.perch >= 0 or sn.species == Snail.Species.GOLDEN:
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
var _nosy := 1.0
var _peek := 0.0
var _wink := 1.0

## 0 walking about, 1 a tight ball.
func _shut(c: float) -> void:
	_fur.put("curl", c)
	_spines.set_shader_parameter("curl", c)
	_spines.set_shader_parameter("bristle", smoothstep(0.0, 0.3, c))
	_fringe.set_shader_parameter("curl", c)
	for m in _small:
		m.visible = c < 0.34

func _blink(dt: float) -> void:
	_wink -= dt
	if _wink < -0.14:
		_wink = rng.randf_range(1.6, 5.0)
	_eyes.set_shader_parameter("blink", sin(clampf(-_wink / 0.14, 0.0, 1.0) * PI))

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
	# (opening up again it stops for a while and looks whether they have gone)
	if want_curl < curl and curl < 0.16 and _peek > 0.0:
		_peek -= dt
	else:
		curl = move_toward(curl, want_curl, dt * (5.0 if want_curl > curl else 0.9))
	if want_curl > 0.5:
		_peek = 1.1
	var c := curl * curl * (3.0 - 2.0 * curl)
	_walk += dt * minf(_speed, 1.1) * 38.0
	if state == S.POINT:
		# "here! here!"
		_sniff -= dt
		if _sniff <= 0.0:
			_sniff = rng.randf_range(2.0, 3.2)
			NightAid.far_sound("szuszog", global_position + Vector3(0, 0.1, 0), get_parent(), 2.0, 6.0, 60.0, rng.randf_range(0.94, 1.1))
	var now := Time.get_ticks_msec() * 0.001
	var mv := clampf(_speed * 4.0, 0.0, 1.0) * (1.0 - c)
	var run := clampf((_speed - 0.5) / 1.2, 0.0, 1.0)
	# it trots on its short legs, a little higher off the ground when it is in a hurry
	_body.position = Vector3(0, absf(sin(_walk)) * 0.004 * mv + 0.007 * run * mv, 0)
	_body.rotation = Vector3(sin(_walk * 2.0) * 0.012 * mv, sin(_walk) * 0.035 * mv, sin(_walk) * 0.05 * mv)
	# rolling up: the head goes down between the forefeet, and the coat is drawn over it all
	var duck := smoothstep(0.0, 0.45, curl)
	_shut(c)
	var busy := state != S.CURL and state != S.EAT
	var sniff := (sin(now * 27.0) * 0.5 + sin(now * 41.0) * 0.5) * 0.030 * _nosy if busy else 0.0
	var look := sin(now * 0.9 + 1.0) * 0.16 * (1.0 - mv * 0.6) if busy else 0.0
	var dip := 0.0
	if state == S.EAT:
		dip = -0.30 + sin(now * 17.0) * 0.07
	elif state == S.POINT:
		dip = -0.16 + sin(now * 9.0) * 0.10
	else:
		dip = sin(now * 1.3) * 0.05 - 0.05 * mv
	_nosy = lerpf(_nosy, 1.0 if fmod(now, 5.3) < 3.4 else 0.15, minf(1.0, dt * 4.0))
	_head.rotation = Vector3(lerpf(dip + sniff, -0.95, duck), (look + sniff * 0.6) * (1.0 - duck), 0)
	# the ears twitch
	for i in _ears.size():
		var tw := maxf(0.0, sin(now * 2.1 + i * 2.6) - 0.93) * 6.0
		(_ears[i] as Node3D).rotation = Vector3(tw * sin(now * 60.0) * 0.3 + 0.5 * duck, 0, 0)
	for i in _legs.size():
		var l: Array = _legs[i]
		var ph := _walk + (PI if (i == 1 or i == 2) else 0.0)
		var front: bool = l[3]
		var swing := sin(ph) * lerpf(0.42, 0.62, run) * mv
		var lift := maxf(0.0, cos(ph)) * lerpf(0.55, 0.8, run) * mv
		(l[0] as Node3D).rotation.x = swing + (0.7 if front else -0.5) * duck
		(l[1] as Node3D).rotation.x = -lift if front else lift * 0.7
		# the sole stays level, whatever the leg does over it
		(l[2] as Node3D).rotation.x = -(l[0] as Node3D).rotation.x - (l[1] as Node3D).rotation.x - lift * 0.35
	_blink(dt)
	rig.pose()
	# what grows on the forehead goes with the head, until it has its place in the ball
	var turn := Transform3D(Basis.IDENTITY, NECK) * Transform3D(_head.basis, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -NECK)
	_fore.transform = turn.interpolate_with(Transform3D.IDENTITY, c)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:
		_fur.seen_from(cam.global_position.distance_to(global_position))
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
