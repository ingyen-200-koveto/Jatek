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
const LETTUCE_R := 30.0         # a head of lettuce it can smell is better than any bucket
const MEAL := 6.5               # how long it takes over one (s)
const NECK_LOW := 0.72          # how much of a bend of the neck happens at its base

var world: World
var field: SnailField
var state := S.ROAM
var buck := false               # a buck has antlers; a doe has none
var carry := 0                  # whose bucket it has in its mouth (0: none)
var victim := 0                 # host: whose bucket it is after
var baits: Array = []           # host: the heads of lettuce lying about: [{"id", "p"}]
var jumpy := false              # host: a cowbell on the bucket frightens it into dropping that sooner
var rng := RandomNumberGenerator.new()
var _meal := 0.0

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
# A roe deer at life size, modelled in Blender (tools/blender/deer_shape.py and deer.py): about
# 0.75 m at the shoulder, the haunches a little higher than the withers, one skinned coat over a
# small skeleton, cupped ears, split hooves, and on a buck short pearled antlers. Invisible pivots
# here sit on the joints in the same tree as the bones: the gait, the grazing and the ears turn
# the pivots, and _pose_bones() hands those turns on to the skeleton.

const GLB := "res://assets/animals/deer.glb"
const HEAD_PITCH := 0.55                  # the head at rest: the nose this far below level
const EYE := Vector3(0.033, 0.016, 0.085)  # an eye from the head joint: across, up, along the nose
const MOUTH := Vector2(-0.034, 0.165)      # the lips, up and along the nose: the bucket handle
static var _scene: PackedScene

var _skel: Skeleton3D
var _rig: Array = []           # [pivot, bone, the bone's rest basis in the model, its rest rotation]
var _rest := {}                # pivot -> where its joint is in the model at rest
var _neck2: Node3D
var _hf := Vector3(0, -sin(HEAD_PITCH), -cos(HEAD_PITCH))   # the head's forward and up at rest
var _hu := Vector3(0, cos(HEAD_PITCH), -sin(HEAD_PITCH))

func _build() -> void:
	if _scene == null:
		_scene = load(GLB)
	_body = Node3D.new()
	add_child(_body)
	_rest[_body] = Vector3.ZERO
	var inst := _scene.instantiate() as Node3D
	_body.add_child(inst)
	_skel = inst.find_children("*", "Skeleton3D", true, false)[0]
	# where the skeleton sits in the model (the import wraps it in a node or two)
	var to_model := Transform3D.IDENTITY
	var n: Node = _skel
	while n != _body:
		to_model = (n as Node3D).transform * to_model
		n = n.get_parent()
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var nm := String(mi.name)
		if nm.contains("antler"):
			mi.visible = buck
			mi.material_override = MeshLib.vc(0.7)
		elif nm.contains("eye"):
			mi.material_override = _eye_mat()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.material_override = MeshLib.shader_mat("res://shaders/deer.gdshader")
	_neck = _pivot("neck1", _body, to_model)
	_neck2 = _pivot("neck2", _neck, to_model)
	_head = _pivot("head", _neck2, to_model)
	_tail = _pivot("tail", _body, to_model)
	for s in ["L", "R"]:
		_ears.append(_pivot("ear." + s, _head, to_model))
	# legs: LF, RF, LH, RH
	for pre in ["fl", "hl"]:
		for s in ["L", "R"]:
			var hip := _pivot(pre + "_up." + s, _body, to_model)
			var knee := _pivot(pre + "_lo." + s, hip, to_model)
			_legs.append([hip, knee, pre == "fl"])
	_build_shine()

## A pivot on a bone's joint, under the pivot of the bone's parent.
func _pivot(bone: String, parent: Node3D, to_model: Transform3D) -> Node3D:
	var i := _skel.find_bone(bone)
	var g := to_model * _skel.get_bone_global_rest(i)
	var p := Node3D.new()
	parent.add_child(p)
	p.position = g.origin - (_rest[parent] as Vector3)
	_rest[p] = g.origin
	_rig.append([p, i, g.basis.orthonormalized(), _skel.get_bone_rest(i).basis.get_rotation_quaternion()])
	return p

## Each pivot's turn, made in the model's frame at the joint, becomes the bone's own turn.
func _pose_bones() -> void:
	for r in _rig:
		var g: Basis = r[2]
		var x := (g.inverse() * (r[0] as Node3D).basis * g).get_rotation_quaternion()
		_skel.set_bone_pose_rotation(r[1], (r[3] as Quaternion) * x)

## The tip of the nose, in the world.
func nose_pos() -> Vector3:
	return _head.global_position + _head.global_basis * _head_off(0, -0.014, 0.185)

## From the head joint to a point given across, up and along the nose (at rest).
func _head_off(x: float, up: float, along: float) -> Vector3:
	return Vector3(x, 0, 0) + _hu * up + _hf * along

func _eye_mat() -> StandardMaterial3D:
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color(0.035, 0.022, 0.016)
	eye.roughness = 0.08
	eye.metallic_specular = 0.9
	eye.clearcoat_enabled = true
	eye.clearcoat = 1.0
	eye.clearcoat_roughness = 0.1
	return eye

## The glow the headlamp brings out of its eyes: a small additive bead on each eye.
func _build_shine() -> void:
	_shine_mat = StandardMaterial3D.new()
	_shine_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shine_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shine_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_shine_mat.albedo_color = Color(0.85, 1.0, 0.72, 0.0)
	for sx in [-1.0, 1.0]:
		# on the front of the eye, where the pupil looks out sideways and forward
		var g := MeshLib.sphere(0.0075, _shine_mat, _head_off(sx * (EYE.x + 0.0085), EYE.y, EYE.z + 0.006), 10)
		g.scale = Vector3(0.45, 0.8, 1.0)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_head.add_child(g)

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
			var l := _lettuce(dt)
			if not l.is_empty():
				return {} if l.has("busy") else l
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
			if v.is_empty() or bool(v.lost) or int(v.n) < 2 or bool(v.safe) or _t <= 0.0 or not _nearest_bait().is_empty():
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
				_target = _away_point(vp, (position - vp), 8.0 if jumpy else 20.0, 12.0 if jumpy else 28.0)
				_set_state(S.FLEE, 4.0 if jumpy else 9.0)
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

func _nearest_bait() -> Dictionary:
	var b := {}
	var bd := LETTUCE_R
	for x in baits:
		var d := _flat(x.p)
		if d < bd:
			bd = d
			b = x
	return b

## Off to the lettuce, head down, munch; after that it is content for a while.
func _lettuce(dt: float) -> Dictionary:
	var b := _nearest_bait()
	if b.is_empty():
		_meal = 0.0
		return {}
	var d := _flat(b.p)
	if d > 0.78:
		_meal = 0.0
		_graze = 0.0
		_go(b.p, 1.7 if d > 4.0 else 0.8, dt)
		return {"busy": true}
	_speed = 0.0
	_face(b.p, dt)
	_graze = 0.6
	_meal += dt
	if _meal < MEAL:
		return {"busy": true}
	_meal = 0.0
	_graze = 2.0
	_target = position
	_cd = maxf(_cd, rng.randf_range(28.0, 42.0))
	return {"ate": int(b.id)}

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
		var h := _head.global_position + _head.global_basis * _head_off(0, EYE.y, EYE.z)
		var to := h - eye
		var d := to.length()
		if d > 0.3:
			var beam := clampf((look.dot(to / d) - 0.9) / 0.08, 0.0, 1.0)
			var facing := clampf((-(_head.global_basis.z).dot(-to / d) + 0.2) / 0.8, 0.0, 1.0)
			k = beam * facing * clampf(1.4 - d / 25.0, 0.0, 1.0)
	_shine_mat.albedo_color.a = lerpf(_shine_mat.albedo_color.a, k, 0.3)

func animate(dt: float) -> void:
	# its trail stays in the grass: follow it to the bucket
	if world:
		world.step_at(get_instance_id(), global_position, 0.24, 0.22)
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
				nx = -2.2
				hx = 0.95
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
	# the neck bends along its length, most of it low down; a look round is shared along it too
	_neck.rotation = Vector3(_neck_x * NECK_LOW, _head_y * 0.3, 0.0)
	_neck2.rotation = Vector3(_neck_x * (1.0 - NECK_LOW), _head_y * 0.3, 0.0)
	_head.basis = Basis(Vector3.UP, _head_y * 0.4) * Basis(Vector3.RIGHT, _head_x)
	# grazing, it leans a little onto the forelegs
	_dip = lerpf(_dip, graze_k, minf(1.0, dt * 3.0))
	_body.rotation.x -= 0.13 * _dip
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
		var f := sin(_flick * PI) if i == _flick_ear else 0.0
		# laid back flat when it runs, tipped forward and turned to the front when it listens,
		# and a quick twist on its own axis now and then
		var along := Vector3(sx * 0.55, 0.8, 0.22).normalized()
		e.basis = Basis(Vector3.RIGHT, 0.95 * maxf(0.0, -ear_k) - 0.2 * maxf(0.0, ear_k)) \
			* Basis(Vector3.UP, sx * 0.3 * ear_k) * Basis(along, sx * 0.55 * f)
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
	_pose_bones()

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
		Gear.bell_on(_carried)
		_carried.scale = Vector3.ONE * 0.78
		_carried_grip = float(_carried.get_meta("grip", 0.4)) * 0.78
		Gear.set_fill(_carried, 0.5, 20)
		_carried.top_level = true
		add_child(_carried)
		Gear.no_shadows(_carried, 0)
	var mouth := _head.global_position + _head.global_basis * _head_off(0, MOUTH.x, MOUTH.y)
	# a pendulum on the handle, kicked by every leap
	var acc := -sin(TAU * _gait) * 9.0 * run
	_swing_v += (-_swing * 30.0 + acc) * dt
	_swing_v *= exp(-dt * 2.5)
	_swing += _swing_v * dt
	var b := Basis(Vector3.UP, rotation.y + PI / 2) * Basis(Vector3.RIGHT, clampf(_swing, -0.7, 0.7))
	_carried.global_basis = b.scaled(Vector3.ONE * 0.78)
	_carried.global_position = mouth - b * Vector3(0, _carried_grip, 0)
