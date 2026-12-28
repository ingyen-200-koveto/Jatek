class_name Bird
extends Node3D
## An American woodcock: the plump bird of the night that rocks to and fro as it walks. The host tells
## each bird what to do next (birds.gd) and every machine acts that out for itself, so nothing has to be
## sent in between. The node stands on the ground under the bird (in the air it hangs there with it),
## turned the way it faces; everything else goes on inside.
##
## What it can be told, [kind, ...]:
##   in     from, to, yaw, seconds            comes flying and lands (the settling comes on top)
##   stand  at, yaw, yaw it turns to, seconds, whether it calls
##   walk   at, yaw, to, metres a second
##   peck   at, yaw, point, times, snail, [mm, species, seed, yaw] if it takes it (else [])
##   out    at, yaw, to, seconds, what it has in its bill ([] = nothing)      off it goes

const GLB := "res://assets/animals/szalonka.glb"
# (measured in tools/blender/szalonka.py)
const HIP := Vector3(0, 0.105, 0.0)            # on the ground its trunk tips round this...
const MID := Vector3(0, 0.140, -0.010)         # ...and in the air round this
const NECK := Vector3(0, 0.176, -0.070)
const HEAD := Vector3(0, 0.222, -0.106)
const TIP := Vector3(0, 0.1613, -0.2598)       # the point of its bill
const BILL_DOWN := 0.471                       # how far that points down (radians)
const KNEE := Vector3(0.035, 0.096, -0.014)
const ANKLE := Vector3(0.037, 0.050, 0.017)
const BALL := Vector3(0.037, 0.0075, -0.006)

const STEP := 0.062                            # from one footprint to the next (m)
const REACH := 0.300                           # from here it can peck something (m, from its feet)
const SETTLE := 0.45                           # after touching down: the wings fold (s)
const LOOKS := 0.55                            # before the first peck it has a good look at it (s)
const PECK := 0.46                             # one peck (s)
const GRAB := 0.30                             # then it takes hold (s)...
const LIFT := 0.95                             # ...lifts it and shakes it (s)

var world: World
var field: SnailField
var order: Array = []
var t := 0.0                                   # since when it has been at it (s; below 0: it has not begun)
var prey: Node3D                               # what it has in its bill
var prey_of: Array = []
var rng := RandomNumberGenerator.new()

var _body: Node3D
var rig: AnimalRig
var _neck: Node3D
var _head: Node3D
var _jaw: Node3D
var _tail: Node3D
var _wing: Array = []                          # [folded, arm, fore, hand] on the left and on the right
var _leg: Array = []                           # [thigh, shin, foot]
var _eyes: ShaderMaterial
var _open_wings: MeshInstance3D
var _shut_wings: MeshInstance3D
static var _scene: PackedScene

# what its body does just now; the orders steer these
var pitch := 0.0                               # nose up (radians)
var roll := 0.0
var shift := Vector3.ZERO                      # the trunk out of its place
var head_at := Vector3.ZERO                    # the head out of its place (seen from the feet, not from the trunk)
var look := Vector3.ZERO                       # the head's nod, turn and tilt
var jaw := 0.0
var open := 0.0                                # the wings: 0 folded, 1 spread
var stroke := 0.0                              # their beat (radians)
var strong := 0.0                              # and how far they swing (radians)
var air := 0.0                                 # 0 on its feet, 1 flying
var feet: Array[Vector3] = [Vector3(-BALL.x, BALL.y, BALL.z), BALL]
var toes := PackedFloat32Array([0.0, 0.0])     # how far they hang down

var _gaze := Vector3.ZERO
var _gaze_t := 0.0
var _wink := 1.0
var _said := -1                                # sounds already made in this order
var _shine := 0.0
var _swing := 0.0
var _prey_yaw := 0.0                           # which way the snail lay when it took it: that turns with it only slowly

func setup(w: World, f: SnailField, seed_v: int) -> void:
	world = w
	field = f
	rng.seed = seed_v
	_build()

func _build() -> void:
	if _scene == null:
		_scene = load(GLB)
	_body = Node3D.new()
	add_child(_body)
	rig = AnimalRig.new(_body, _scene)
	var toll := MeshLib.shader_mat("res://shaders/toll.gdshader")
	for k: String in ["sz_toll", "sz_csukva", "sz_szarny"]:
		(rig.parts[k] as MeshInstance3D).material_override = toll
	(rig.parts["sz_bor"] as MeshInstance3D).material_override = MeshLib.vc(0.85)
	(rig.parts["sz_csor"] as MeshInstance3D).material_override = MeshLib.vc(0.42)
	_eyes = MeshLib.own_shader_mat("res://shaders/szem.gdshader")
	_eyes.set_shader_parameter("iris", Color(0.16, 0.08, 0.04))
	_eyes.set_shader_parameter("pupil", 0.70)
	_eyes.set_shader_parameter("lid", Color(0.45, 0.33, 0.24))
	(rig.parts["sz_szem"] as MeshInstance3D).material_override = _eyes
	for k: String in rig.parts:
		var mi := rig.parts[k] as MeshInstance3D
		# every feather from close by; from further off the painted skin does
		mi.visibility_range_end = 16.0 * Game.view_k() if k == "sz_toll" else 70.0
		mi.extra_cull_margin = 0.5
		if k == "sz_szem" or k == "sz_toll":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_open_wings = rig.parts["sz_szarny"]
	_shut_wings = rig.parts["sz_csukva"]
	_neck = rig.pivot("neck", _body)
	_head = rig.pivot("head", _neck)
	rig.slides(_head)
	_jaw = rig.pivot("jaw", _head)
	_tail = rig.pivot("tail", _body)
	for s: String in ["L", "R"]:
		var arm := rig.pivot("arm." + s, _body)
		var fore := rig.pivot("fore." + s, arm)
		_wing.append([rig.pivot("wing." + s, _body), arm, fore, rig.pivot("hand." + s, fore)])
		var th := rig.pivot("thigh." + s, _body)
		var sh := rig.pivot("shin." + s, th)
		_leg.append([th, sh, rig.pivot("foot." + s, sh)])
	_pose()

# --- orders ---------------------------------------------------------------------------------------------

func obey(o: Array, late := 0.0) -> void:
	if doing() == "peck" and field:
		# it had just taken it here, and nowhere else: there it is again
		var s := field.get_snail(int(order[5]))
		if s and s.state == Snail.State.CRAWL:
			s.visible = true
	var has: Array = o[5] if String(o[0]) == "out" else []
	if has.is_empty() != prey_of.is_empty():
		hold(has)
	order = o
	t = late
	_said = -1
	_gaze_t = 0.0
	if String(o[0]) != "in":
		position = o[1]
		rotation.y = float(o[2])
	visible = String(o[0]) != "in" or t >= 0.0

func doing() -> String:
	return String(order[0]) if not order.is_empty() else ""

## How long it takes (s).
func secs() -> float:
	match doing():
		"in", "out":
			return float(order[4]) + (SETTLE if doing() == "in" else 0.0)
		"stand":
			return float(order[4])
		"walk":
			return _turning() + (order[3] as Vector3).distance_to(order[1]) / float(order[4]) + 0.12
		"peck":
			return LOOKS + PECK * int(order[4]) + (GRAB + LIFT if not (order[6] as Array).is_empty() else 0.35)
	return 0.0

func done() -> bool:
	return t >= secs()

func flying() -> bool:
	return doing() == "out" or (doing() == "in" and t < float(order[4]))

## The moment it has the snail in its bill.
func grabs_at() -> float:
	return LOOKS + PECK * int(order[4]) + GRAB * 0.55 if doing() == "peck" and not (order[6] as Array).is_empty() else INF

func _turning() -> float:
	var d: Vector3 = (order[3] as Vector3) - (order[1] as Vector3)
	return absf(angle_difference(float(order[2]), atan2(-d.x, -d.z))) / 6.0

func step(dt: float) -> void:
	var before := t
	t += dt
	if t < 0.0 or order.is_empty():
		return
	visible = true
	match doing():
		"in":
			_come(dt)
		"stand":
			_stand(dt)
		"walk":
			_walk(dt)
		"peck":
			_peck(dt, before)
		"out":
			_go(dt)
	_blink(dt)
	_pose()

func _once(n: int) -> bool:
	if _said >= n:
		return false
	_said = n
	return true

func _ease(dt: float, rate: float) -> float:
	return 1.0 - exp(-dt * rate)

## It turns its head in jerks and holds it still in between, as birds do.
func _look_about(dt: float, wide := 1.0) -> void:
	_gaze_t -= dt
	if _gaze_t <= 0.0:
		_gaze_t = rng.randf_range(0.45, 1.9)
		_gaze = Vector3(rng.randf_range(-0.12, 0.22), rng.randf_range(-0.95, 0.95) * wide, rng.randf_range(-0.22, 0.22) * wide)
	look = look.lerp(_gaze, _ease(dt, 17.0))

func _down(p: Vector3) -> float:
	return world.ground_y(p.x, p.z) if world else 0.0

## Both feet where they belong, on the ground there.
func _on_feet(dt: float) -> void:
	for i in 2:
		var home := Vector3(-BALL.x if i == 0 else BALL.x, 0, BALL.z)
		home.y = clampf(_down(to_global(home)) - position.y, -0.03, 0.03) + BALL.y
		feet[i] = feet[i].lerp(home, _ease(dt, 16.0))
		toes[i] = lerpf(toes[i], 0.0, _ease(dt, 16.0))

func _stand(dt: float) -> void:
	position.y = _down(position)
	rotation.y = lerp_angle(rotation.y, float(order[3]), _ease(dt, 5.0))
	_folded(dt)
	_on_feet(dt)
	# it goes on rocking a little even when it stands
	var r := sin(t * 5.2)
	pitch = lerpf(pitch, 0.03 * r, _ease(dt, 9.0))
	roll = lerpf(roll, 0.0, _ease(dt, 9.0))
	shift = shift.lerp(Vector3(0, -0.0025 * absf(r), 0.0055 * r), _ease(dt, 9.0))
	head_at = head_at.lerp(Vector3.ZERO, _ease(dt, 9.0))
	_look_about(dt)
	# "peent!"
	var c := t - 0.55
	if bool(order[5]) and c > 0.0:
		if _once(0):
			NightAid.far_sound("peent", global_position + Vector3(0, 0.2, 0), get_parent(), 1.0, 5.0, 55.0, rng.randf_range(0.95, 1.06))
		var k := sin(clampf(c / 0.34, 0.0, 1.0) * PI)
		jaw = 0.16 * k
		head_at = head_at + Vector3(0, 0.010, -0.012) * k
		pitch += 0.05 * k
	else:
		jaw = lerpf(jaw, 0.0, _ease(dt, 12.0))

## The dance: at every step the trunk rocks forward and back over the feet, and the head stays where it is.
func _walk(dt: float) -> void:
	var from: Vector3 = order[1]
	var to: Vector3 = order[3]
	var d := to - from
	d.y = 0.0
	var far := d.length()
	var v := float(order[4])
	var turn := _turning()
	var yaw := atan2(-d.x, -d.z) if far > 0.01 else float(order[2])
	rotation.y = lerp_angle(float(order[2]), yaw, smoothstep(0.0, 1.0, clampf(t / maxf(turn, 0.01), 0.0, 1.0)))
	var gone := clampf((t - turn) * v, 0.0, far)
	var p := from + d.normalized() * gone
	p.y = _down(p)
	position = p
	_folded(dt)
	jaw = lerpf(jaw, 0.0, _ease(dt, 12.0))
	var moves := clampf(minf(gone, far - gone) / STEP * 1.6, 0.0, 1.0)
	var hurry := clampf((v - 0.3) / 0.5, 0.0, 1.0)
	var long := STEP * (1.0 + 0.9 * hurry)
	var u := gone / long
	var rock := sin(u * TAU) * moves * (1.0 - 0.6 * hurry)
	shift = shift.lerp(Vector3(0, -0.006 - 0.0100 * absf(cos(u * PI)) * moves, -0.0290 * rock), _ease(dt, 22.0))
	pitch = lerpf(pitch, -0.105 * rock + 0.02, _ease(dt, 22.0))
	roll = lerpf(roll, 0.055 * sin(u * PI) * moves, _ease(dt, 14.0))
	# (what the trunk does the head takes back again)
	head_at = head_at.lerp(Vector3(0, -0.004, 0.002 * rock), _ease(dt, 22.0))
	_look_about(dt, 0.45)
	var share := 0.62
	var reach := share * 2.0 * long
	for i in 2:
		var ph := fposmod(u * 0.5 + 0.5 * i, 1.0)
		var z := 0.0
		var up := 0.0
		if ph < share:
			z = -reach * (0.5 - ph / share)
		else:
			var q := (ph - share) / (1.0 - share)
			z = -reach * (smoothstep(0.0, 0.86, q) - 0.5)
			up = sin(minf(q / 0.9, 1.0) * PI) * 0.026
		var f := Vector3(-BALL.x if i == 0 else BALL.x, 0, BALL.z + z * moves)
		f.y = clampf(_down(to_global(f)) - position.y, -0.03, 0.03) + BALL.y + up * moves
		feet[i] = feet[i].lerp(f, _ease(dt, 34.0))
		toes[i] = lerpf(toes[i], up / 0.026 * 0.75, _ease(dt, 30.0))
	if turn > 0.0 and t < turn:
		# turning on the spot it lifts one foot after the other
		for i in 2:
			feet[i].y += maxf(0.0, sin(t * 26.0 + PI * i)) * 0.012

## `k` 0: head up, 1: the bill's point on `at` (seen from its feet), leaning over for it.
func _stab(at: Vector3, k: float, dt: float) -> void:
	var low := clampf(at.y / 0.10, 0.0, 1.4)
	pitch = lerpf(pitch, lerpf(0.0, lerpf(-0.62, -0.20, low), clampf(k, -0.3, 1.0)), _ease(dt, 30.0))
	shift = shift.lerp(Vector3(0, -0.012, -0.022) * clampf(k, 0.0, 1.0), _ease(dt, 30.0))
	var nod := lerpf(-0.12, lerpf(-0.74, -0.22, low), clampf(k, 0.0, 1.0))
	look = look.lerp(Vector3(nod, atan2(-at.x, -at.z) * 0.8, 0.0), _ease(dt, 40.0))
	var hb := Basis(Vector3.UP, look.y) * Basis(Vector3.RIGHT, look.x) * Basis(Vector3.BACK, look.z)
	var there := at - hb * (TIP - HEAD) - HEAD
	head_at = there * clampf(k, 0.0, 1.0) + Vector3(0, 0.014, 0.016) * clampf(-k * 4.0, 0.0, 1.0) + Vector3(0, -0.010, -0.004) * (1.0 - clampf(absf(k), 0.0, 1.0))

func _peck(dt: float, before: float) -> void:
	rotation.y = float(order[2])
	position.y = _down(position)
	_folded(dt)
	_on_feet(dt)
	roll = lerpf(roll, 0.0, _ease(dt, 9.0))
	var at := to_local(order[3])
	var n := int(order[4])
	var takes := not (order[6] as Array).is_empty()
	if t < LOOKS:
		# first with the one eye, then with the other
		var side := -1.0 if t < LOOKS * 0.55 else 1.0
		pitch = lerpf(pitch, -0.08, _ease(dt, 9.0))
		shift = shift.lerp(Vector3.ZERO, _ease(dt, 9.0))
		head_at = head_at.lerp(Vector3(0, -0.012, -0.014), _ease(dt, 12.0))
		look = look.lerp(Vector3(-0.12, 0.42 * side, 0.45 * side), _ease(dt, 20.0))
		jaw = lerpf(jaw, 0.0, _ease(dt, 12.0))
		return
	var u := (t - LOOKS) / PECK
	if u < n:
		var q := fmod(u, 1.0)
		var k := 0.0
		if q < 0.26:
			k = lerpf(0.30 if u >= 1.0 else 0.0, -0.22, smoothstep(0.0, 1.0, q / 0.26))
		elif q < 0.40:
			k = lerpf(-0.22, 1.0, pow((q - 0.26) / 0.14, 1.6))
		elif q < 0.50:
			k = 1.0
		else:
			k = lerpf(1.0, 0.30, smoothstep(0.0, 1.0, (q - 0.50) / 0.50))
		_stab(at, k, dt)
		jaw = 0.02
		if q >= 0.40 and _once(int(u)):
			Game.play_at("peck", order[3], get_parent(), -3.0, rng.randf_range(0.9, 1.15))
			var s := field.get_snail(int(order[5])) if field else null
			if s:
				s.scare(2.2)
		return
	var c := t - LOOKS - PECK * n
	if not takes:
		_stab(at, lerpf(0.30, 0.0, clampf(c / 0.30, 0.0, 1.0)), dt)
		return
	if c < GRAB:
		# it opens its bill, reaches over the shell and closes it again
		_stab(at, lerpf(0.30, 1.0, smoothstep(0.0, 0.55, c / GRAB)), dt)
		jaw = 0.30 * sin(clampf(c / GRAB, 0.0, 1.0) * PI * 0.82)
	else:
		# up with it; it is heavy, and it gets a shake
		var q := (c - GRAB) / LIFT
		_stab(at, lerpf(1.0, 0.0, smoothstep(0.0, 0.42, q)), dt)
		var shake := sin((q - 0.42) / 0.58 * TAU * 2.5) * smoothstep(0.40, 0.50, q) * smoothstep(1.0, 0.86, q)
		look.y += shake * 0.42
		pitch += 0.16 * smoothstep(0.25, 0.6, q)
		head_at += Vector3(0, 0.006, 0.010) * smoothstep(0.3, 0.6, q)
		jaw = 0.10
		_swing = shake * 0.7
	if prey == null and before < grabs_at() and t >= grabs_at():
		var s := field.get_snail(int(order[5])) if field else null
		if s == null or s.state == Snail.State.CRAWL:
			hold(order[6])
			if s:
				s.visible = false

## This snail is in its bill now ([] = nothing any more).
func hold(d: Array) -> void:
	if prey:
		prey.queue_free()
		prey = null
	prey_of = d
	if d.is_empty():
		return
	prey = Node3D.new()
	var s := Snail.make_model(float(d[0]) * Snail.VIS_K, int(d[1]), float(d[2]))
	(s.get_node("Body") as MeshInstance3D).set_instance_shader_parameter("retract", 0.75)
	(s.get_node("Body") as MeshInstance3D).set_instance_shader_parameter("crawl", 0.0)
	# by the top of its shell, on its side
	var size := float(d[0]) * Snail.VIS_K / 1000.0
	s.position = Vector3(0, -0.80 * size, 0)
	prey.add_child(s)
	_head.add_child(prey)
	prey.position = TIP - HEAD + Vector3(0, 0.006, 0.010)
	_prey_yaw = angle_difference(rotation.y, float(d[3])) if d.size() > 3 else 0.0

func _folded(dt: float) -> void:
	open = move_toward(open, 0.0, dt * 4.5)
	strong = move_toward(strong, 0.0, dt * 4.0)
	stroke += dt * 40.0 * open
	air = move_toward(air, 0.0, dt * 5.0)

## The ways it flies: four points of a curve. Down in a long glide and the last bit steeply; up and away,
## not so steeply when it has something to carry.
static func way_in(from: Vector3, to: Vector3) -> Array:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	return [from, from.lerp(to, 0.45) + Vector3(0, -0.5, 0), to - flat * 1.5 + Vector3(0, 1.35, 0), to]

static func way_out(from: Vector3, to: Vector3, heavy: bool) -> Array:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	return [from, from + flat * 1.2 + Vector3(0, 1.6 if heavy else 3.0, 0), from.lerp(to, 0.45) + Vector3(0, 0.4 if heavy else 2.6, 0), to]

## Where it is on its way and which way that goes; it swings from side to side as it flies.
func _way(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: float, weave: float) -> Array:
	var p := a.bezier_interpolate(b, c, d, u)
	var v := a.bezier_derivative(b, c, d, u)
	var side := Vector3(-v.z, 0, v.x).normalized()
	return [p + side * weave, v]

func _beat(dt: float, hz: float, wide: float) -> void:
	stroke += dt * TAU * hz
	strong = move_toward(strong, wide, dt * 9.0)

func _come(dt: float) -> void:
	var from: Vector3 = order[1]
	var to: Vector3 = order[2]
	var secs_ := float(order[4])
	var u := clampf(t / secs_, 0.0, 1.0)
	if t < secs_:
		var e := 1.0 - pow(1.0 - u, 1.55)
		var w := way_in(from, to)
		var q := _way(w[0], w[1], w[2], w[3], e, sin(t * 5.3) * 0.28 * smoothstep(1.0, 0.72, u))
		position = q[0]
		var v: Vector3 = q[1]
		var last := smoothstep(0.62, 0.92, u)
		var yaw := atan2(-v.x, -v.z) if Vector2(v.x, v.z).length() > 0.05 else rotation.y
		rotation.y = lerp_angle(yaw, float(order[3]), smoothstep(0.86, 1.0, u))
		visible = true
		air = 1.0
		open = 1.0
		_beat(dt, lerpf(6.5, 9.5, last), lerpf(0.66, 1.0, last))
		pitch = lerpf(pitch, lerpf(0.10, 0.80, last) * smoothstep(1.0, 0.94, u) + 0.20, _ease(dt, 10.0))
		roll = lerpf(roll, -cos(t * 5.3) * 0.32 * (1.0 - last), _ease(dt, 8.0))
		shift = Vector3(0, 0.02 * -cos(stroke) * strong, 0)
		look = look.lerp(Vector3(-pitch * 0.55 - 0.15, 0, 0), _ease(dt, 10.0))
		head_at = _with_trunk().lerp(Vector3.ZERO, 0.25)
		_dangle(dt, last)
		if last > 0.02 and _once(0):
			Game.play_at("bird_down", to + Vector3(0, 0.4, 0), get_parent(), -3.0, rng.randf_range(0.95, 1.06))
		return
	# down: it takes the last of the way up in its knees and folds its wings
	var c := t - secs_
	position = to
	position.y = _down(to)
	rotation.y = float(order[3])
	var dip := sin(clampf(c / 0.24, 0.0, 1.0) * PI)
	open = move_toward(open, 0.0, dt * 3.6)
	strong = move_toward(strong, 0.25, dt * 5.0)
	stroke += dt * TAU * 6.0 * open
	air = move_toward(air, 0.0, dt * 7.0)
	pitch = lerpf(pitch, -0.10 * dip, _ease(dt, 14.0))
	roll = lerpf(roll, 0.0, _ease(dt, 12.0))
	shift = shift.lerp(Vector3(0, -0.022 * dip, -0.006 * dip), _ease(dt, 26.0))
	head_at = head_at.lerp(Vector3(0, -0.010 * dip, 0), _ease(dt, 16.0))
	look = look.lerp(Vector3.ZERO, _ease(dt, 12.0))
	for i in 2:
		var home := Vector3(-BALL.x if i == 0 else BALL.x, BALL.y, BALL.z)
		feet[i] = feet[i].lerp(home, _ease(dt, 30.0))
		toes[i] = lerpf(toes[i], 0.0, _ease(dt, 26.0))

func _go(dt: float) -> void:
	const CROUCH := 0.13
	var from: Vector3 = order[1]
	var to: Vector3 = order[3]
	var secs_ := float(order[4])
	var flat := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	var yaw := atan2(-flat.x, -flat.z)
	if _once(0):
		Game.play_at("bird_up", from + Vector3(0, 0.3, 0), get_parent(), 0.0, rng.randf_range(0.94, 1.07))
	jaw = 0.10 if prey else lerpf(jaw, 0.0, _ease(dt, 10.0))
	open = move_toward(open, 1.0, dt * 8.5)
	if t < CROUCH:
		var k := t / CROUCH
		shift = shift.lerp(Vector3(0, -0.030, 0.0) * sin(k * PI * 0.8), _ease(dt, 40.0))
		pitch = lerpf(pitch, 0.25, _ease(dt, 14.0))
		_beat(dt, 6.0, 0.9)
		rotation.y = lerp_angle(float(order[2]), yaw, k * 0.35)
		head_at = head_at.lerp(Vector3.ZERO, _ease(dt, 14.0))
		look = look.lerp(Vector3(0.05, 0, 0), _ease(dt, 14.0))
		return
	var u := clampf((t - CROUCH) / (secs_ - CROUCH), 0.0, 1.0)
	var e := pow(u, 1.32)
	var w := way_out(from, to, prey != null)
	var q := _way(w[0], w[1], w[2], w[3], e, sin((t - CROUCH) * 6.1) * 0.42 * smoothstep(0.02, 0.2, u))
	position = q[0]
	rotation.y = lerp_angle(lerp_angle(float(order[2]), yaw, 0.35), yaw, smoothstep(0.0, 0.10, u))
	var up := 1.0 - smoothstep(0.03, 0.34, u)
	air = move_toward(air, 1.0, dt * 9.0)
	_beat(dt, lerpf(7.0, 9.8, up), lerpf(0.72, 1.12, up))
	pitch = lerpf(pitch, lerpf(0.20, 0.78, up), _ease(dt, 9.0))
	roll = lerpf(roll, -cos((t - CROUCH) * 6.1) * 0.40 * smoothstep(0.03, 0.2, u), _ease(dt, 8.0))
	shift = Vector3(0, 0.02 * -cos(stroke) * strong, 0)
	look = look.lerp(Vector3(-pitch * 0.55, 0, 0), _ease(dt, 10.0))
	head_at = _with_trunk().lerp(Vector3.ZERO, 0.25)
	_dangle(dt, up * 0.6)
	_swing = sin(t * 13.0) * 0.35

## Where the head goes when it stays in its place on the trunk, however that is turned.
func _with_trunk() -> Vector3:
	return _trunk() * HEAD - HEAD

## The legs in the air: `out` 0 drawn up under the tail, 1 stretched out to land.
func _dangle(dt: float, out: float) -> void:
	var trunk := _trunk()
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var f := Vector3(s * 0.034, lerpf(0.050, 0.012, out), lerpf(0.066, -0.020, out))
		feet[i] = feet[i].lerp(trunk * f, _ease(dt, 18.0))
		toes[i] = lerpf(toes[i], lerpf(1.35, 0.1, out), _ease(dt, 14.0))

func _trunk() -> Transform3D:
	var b := Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	var pv := HIP.lerp(MID, air)
	return Transform3D(b, pv + shift - b * pv)

# --- the body follows -------------------------------------------------------------------------------------

func _pose() -> void:
	var tr := _trunk()
	_body.transform = tr
	var inv := tr.affine_inverse()
	# the neck reaches for wherever the head is
	var hb := Basis(Vector3.UP, look.y) * Basis(Vector3.RIGHT, look.x) * Basis(Vector3.BACK, look.z)
	var d := inv * (HEAD + head_at) - NECK
	var nb := Basis(Quaternion((HEAD - NECK).normalized(), d.normalized()))
	_neck.basis = nb
	_head.position = nb.inverse() * d
	_head.basis = nb.inverse() * inv.basis * hb
	_jaw.rotation.x = -jaw
	_tail.rotation = Vector3(-0.30 * air * clampf(pitch, 0.0, 1.0) + 0.5 * shift.z * 4.0, 0, 0)
	_wings()
	for i in 2:
		_legs(i, inv)
	if prey:
		prey.basis = hb.inverse() * Basis(Vector3.BACK, _swing) * Basis(Vector3.RIGHT, 0.25) * Basis(Vector3.UP, _prey_yaw)
		_swing *= 0.9
		_prey_yaw *= 0.94
	rig.pose()

func _wings() -> void:
	_open_wings.visible = open > 0.03
	_shut_wings.visible = open < 0.5
	if open <= 0.03:
		return
	var o := smoothstep(0.0, 1.0, open)
	var shut := 1.0 - o
	var beat := sin(stroke)
	# on the way up the hand folds back and lets the air past
	var give := maxf(0.0, cos(stroke)) * clampf(strong, 0.0, 1.0) * o
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var w: Array = _wing[i]
		var up := (0.16 + strong * beat) * o + 0.20 * shut
		(w[1] as Node3D).basis = Basis(Vector3.BACK, s * up * 0.72) * Basis(Vector3.UP, -s * (0.85 * shut + 0.20 * give)) * Basis(Vector3.RIGHT, -0.22 * cos(stroke) * strong * o)
		(w[2] as Node3D).basis = Basis(Vector3.BACK, s * (up * 0.30 - 0.16 * give)) * Basis(Vector3.UP, s * (1.25 * shut + 0.30 * give))
		(w[3] as Node3D).basis = Basis(Vector3.BACK, s * (0.34 * strong * sin(stroke - 0.9) * o)) * Basis(Vector3.UP, -s * (2.2 * shut + 0.75 * give))

func _legs(i: int, inv: Transform3D) -> void:
	var m := Vector3(-1.0 if i == 0 else 1.0, 1, 1)
	var k := KNEE * m
	var f := inv * feet[i]
	var l1 := KNEE.distance_to(ANKLE)
	var l2 := ANKLE.distance_to(BALL)
	var d := f - k
	var l := clampf(d.length(), absf(l1 - l2) + 0.004, (l1 + l2) * 0.998)
	var dir := d.normalized()
	f = k + dir * l
	var a := (l1 * l1 - l2 * l2 + l * l) / (2.0 * l)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var back := inv.basis * Vector3(0, 0.25, 1)
	back = (back - dir * back.dot(dir)).normalized()
	var knee := k + dir * a + back * h
	var g: Array = _leg[i]
	var tb := Basis(Quaternion(((ANKLE - KNEE) * m).normalized(), (knee - k).normalized()))
	var sb := Basis(Quaternion(((BALL - ANKLE) * m).normalized(), (f - knee).normalized()))
	(g[0] as Node3D).basis = tb
	(g[1] as Node3D).basis = tb.inverse() * sb
	(g[2] as Node3D).basis = sb.inverse() * inv.basis * Basis(Vector3.RIGHT, -toes[i])

func _blink(dt: float) -> void:
	_wink -= dt
	if _wink < -0.12:
		_wink = rng.randf_range(1.2, 4.5)
	_eyes.set_shader_parameter("blink", sin(clampf(-_wink / 0.12, 0.0, 1.0) * PI))

## Its big eyes give a lamp back, whichever way it faces: they sit on the sides of its head.
func eyeshine(eye: Vector3, dir: Vector3, lamp: bool) -> void:
	var k := 0.0
	if lamp:
		var to := _head.global_position + Vector3(0, 0.03, 0) - eye
		var d := to.length()
		if d > 0.3:
			var beam := clampf((dir.dot(to / d) - 0.9) / 0.08, 0.0, 1.0)
			k = beam * clampf(1.4 - d / 22.0, 0.0, 1.0) * clampf((d - 1.5) / 3.0, 0.0, 1.0) * 0.6
	_shine = lerpf(_shine, k, 0.3)
	_eyes.set_shader_parameter("shine", _shine)
