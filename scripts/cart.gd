class_name Cart
extends Node3D
## The hand wagon rolling along behind a picker. The front axle turns after the drawbar, the back
## axle trails after the front one, every wheel rolls as far as it really went, and the lantern
## swings on its hook. The picker's left hand holds the cross grip: behind the hip while walking,
## in front of them when they turn round to face the wagon.
## Used for the local player and for everyone else on the team alike.

const AXLES := 0.50                    # from the front axle to the back one
const BOLT := 0.105                    # the drawbar's bolt sits this far ahead of the front axle
const BOLT_Y := 0.132
const SLACK := 0.06                    # the arm gives this much before the wagon moves
const TRACK := 0.267                   # half the distance between a pair of wheels

var world: World
var puller: Node3D                     # Player or RemotePlayer
var model: Node3D
var grip: Node3D                       # the middle of the cross grip, for the hand that holds it
var held := true                       # false while the picker lies in the mud: the drawbar drops
var _front: Node3D
var _bar: Node3D
var _bar_len := 0.86
var _wheels: Array = []
var _lamp: Node3D
var _f := Vector3.ZERO                 # where the front and the back axle stand
var _r := Vector3.ZERO
var _have := false
var _speed := 0.0
var _go := 0.0                         # metres rolled, for the rattle
var _swing := Vector2.ZERO
var _swing_v := Vector2.ZERO
var _vel := Vector3.ZERO
var _snd: AudioStreamPlayer3D
var _probe: PhysicsShapeQueryParameters3D
var _stuck := 0.0
var _down := 0.0                       # 0..1: how far the grip has dropped to the ground
var _left := Vector3.ZERO              # where the hand is that pulls, or where it let go

func _exit_tree() -> void:
	if is_instance_valid(puller) and puller.has_method("hold_cart"):
		puller.call("hold_cart", null)

func setup(w: World, who: Node3D) -> void:
	world = w
	puller = who
	model = Gear.container_model(Gear.CONTAINERS.size() - 1)
	add_child(model)
	_front = model.get_meta("front")
	_bar = model.get_meta("handle")
	_bar_len = model.get_meta("handle_len")
	_wheels = model.get_meta("wheels")
	_lamp = model.get_meta("lamp")
	grip = Node3D.new()
	grip.position = Vector3(0, 0, -_bar_len)
	_bar.add_child(grip)
	Gear.set_fill(model, 0.0, 0)
	_snd = AudioStreamPlayer3D.new()
	_snd.stream = load("res://assets/sounds/cart_loop.wav")
	_snd.unit_size = 3.0
	_snd.max_distance = 22.0
	_snd.volume_db = -60.0
	add_child(_snd)
	var ball := SphereShape3D.new()
	ball.radius = 0.27
	_probe = PhysicsShapeQueryParameters3D.new()
	_probe.shape = ball
	_probe.collision_mask = 1
	if puller is CollisionObject3D:
		_probe.exclude = [(puller as CollisionObject3D).get_rid()]

func set_fill(k: float, count: int) -> void:
	Gear.set_fill(model, k, count)

## Where the left hand holds the grip: it goes round the body to the side the wagon is on.
func _hand_point() -> Vector3:
	var b := Basis(Vector3.UP, puller.rotation.y)
	var p := puller.global_position
	var l := b.inverse() * Vector3(_f.x - p.x, 0, _f.z - p.z)
	l = l.normalized() if l.length() > 0.05 else Vector3(0, 0, 1)
	var ahead := clampf(-l.z, 0.0, 1.0)
	var behind := clampf(l.z, 0.0, 1.0)
	var h := Vector3(-0.32 + 0.10 * ahead, 0.39 + 0.05 * ahead, 0.16 * behind - 0.33 * ahead)
	h = h.lerp(Vector3(-0.05, 0.45, -0.35), smoothstep(0.1, 0.9, l.x))
	if puller.get("crouching"):
		h.y -= 0.1
	return p + b * h

func _place_behind() -> void:
	var y := puller.rotation.y
	var back := Vector3(sin(y), 0, cos(y))
	_f = puller.global_position + back
	_f = _hand_point() + back * (BOLT + _bar_len * 0.95)
	_r = _f + back * AXLES
	_vel = Vector3.ZERO
	_have = true

func _process(dt: float) -> void:
	if puller == null or not is_instance_valid(puller) or world == null or dt <= 0.0:
		return
	var p := puller.global_position
	# whoever pulls it has climbed the lookout: it waits below, its bar on the ground
	var aloft := _have and p.y > world.floor_y(p.x, p.z) + 1.2
	if not aloft and (not _have or Vector2(_f.x - p.x, _f.z - p.z).length() > 4.0):
		_place_behind()
	var was_f := _f
	var was_r := _r
	held = not aloft and not (puller.has_method("is_down") and bool(puller.call("is_down")))
	_down = move_toward(_down, 0.0 if held else 1.0, dt * (2.5 if held else 5.0))
	if not aloft:
		_left = _hand_point()
	var hand := _left
	hand.y = lerpf(hand.y, world.ground_y(hand.x, hand.z) + 0.035, _down * _down)
	var flat := Vector3(hand.x - _f.x, 0, hand.z - _f.z)
	var rise := hand.y - _f.y - BOLT_Y
	var reach := BOLT + sqrt(maxf(0.05, _bar_len * _bar_len - rise * rise))
	var d := flat.length()
	var dir := flat / d if d > 0.02 else Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	if d > reach + SLACK:
		_f += dir * (d - reach - SLACK)
	elif d < reach - SLACK * 1.6:
		_f -= dir * (reach - SLACK * 1.6 - d)
	_f = _keep_out(_f, dt)
	var tail := Vector3(_r.x - _f.x, 0, _r.z - _f.z)
	if tail.length() < 0.01:
		tail = -dir
	_r = _f + tail.normalized() * AXLES
	_r = _keep_out(_r, dt)
	tail = Vector3(_r.x - _f.x, 0, _r.z - _f.z).normalized()
	_r = _f + tail * AXLES
	_f.y = world.ground_y(_f.x, _f.z)
	_r.y = world.ground_y(_r.x, _r.z)
	# the body lies on its axles; one wheel in a dip leans it over
	var side := Vector3(-tail.z, 0, tail.x)
	side = -side if side.dot(tail.cross(Vector3.UP)) > 0.0 else side
	var fwd := (_f - _r).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var hr := world.ground_y(_r.x + right.x * TRACK, _r.z + right.z * TRACK)
	var hl := world.ground_y(_r.x - right.x * TRACK, _r.z - right.z * TRACK)
	right = (right * TRACK * 2.0 + Vector3.UP * (hr - hl) * 0.8).normalized()
	var up := right.cross(fwd).normalized()
	var want := Basis(right, up, -fwd)
	var mid := (_f + _r) * 0.5 + Vector3(0, minf(0.0, (hr + hl) * 0.5 - _r.y) * 0.5, 0)
	var moved := _f - was_f
	moved.y = 0.0
	_speed = lerpf(_speed, moved.length() / dt, 1.0 - exp(-10.0 * dt))
	_go += moved.length()
	# wooden wheels on rough ground: it never stands quite still while it rolls
	var shake := clampf(_speed / 2.5, 0.0, 1.0)
	mid.y += (absf(sin(_go * 9.0)) * 0.006 + sin(_go * 23.0) * 0.003) * shake
	want = want * Basis(Vector3.BACK, sin(_go * 14.0) * 0.012 * shake) * Basis(Vector3.RIGHT, sin(_go * 17.0 + 1.0) * 0.008 * shake)
	global_transform = Transform3D(want, mid)
	# the front axle turns after the drawbar
	var loc := want.inverse() * dir
	_front.rotation.y = clampf(atan2(-loc.x, -loc.z), -1.35, 1.35)
	var bolt := _bar.global_position
	var to := hand - bolt
	if to.length() > 0.1:
		var l := _front.global_basis.inverse() * to
		_bar.rotation.x = clampf(atan2(l.y, Vector2(l.x, l.z).length()), -0.35, 1.2)
	_roll(was_f, was_r, dir, fwd)
	_dangle(dt, moved / dt)
	_sound(dt)
	if puller.has_method("hold_cart"):
		puller.call("hold_cart", self)

func _roll(was_f: Vector3, was_r: Vector3, dir: Vector3, fwd: Vector3) -> void:
	var df := (_f - was_f).dot(dir)
	var dr := (_r - was_r).dot(Vector3(fwd.x, 0, fwd.z).normalized())
	for i in _wheels.size():
		var w: Array = _wheels[i]
		# back and front wheels take turns in the list
		(w[0] as Node3D).rotation.x -= (dr if i % 2 == 0 else df) / float(w[1])

## The lantern on its hook.
func _dangle(dt: float, v: Vector3) -> void:
	var a := ((v - _vel) / dt).limit_length(12.0)
	_vel = v
	var l := global_basis.inverse() * a
	var push := Vector2(l.z, -l.x) * 2.2 + Vector2(sin(_go * 11.0), cos(_go * 13.0)) * 3.0 * clampf(_speed / 2.5, 0.0, 1.0)
	var h := minf(dt, 0.05)
	_swing_v += (push - _swing * 60.0 - _swing_v * 1.8) * h
	_swing = (_swing + _swing_v * h).limit_length(0.5)
	_lamp.rotation = Vector3(_swing.x - rotation.x, 0, _swing.y - rotation.z)

func _sound(dt: float) -> void:
	var k := clampf(_speed / 2.6, 0.0, 1.3)
	var db := linear_to_db(maxf(0.0008, k * 0.55))
	_snd.volume_db = lerpf(_snd.volume_db, db, 1.0 - exp(-9.0 * dt))
	_snd.pitch_scale = lerpf(0.78, 1.12, clampf(k, 0.0, 1.0))
	if k > 0.03 and not _snd.playing:
		_snd.play(randf() * 2.0)
	elif k <= 0.03 and _snd.playing and _snd.volume_db < -50.0:
		_snd.stop()

## Trees and walls push the wagon aside. If it is really caught it is let through, so nobody is
## ever tied to a tree.
func _keep_out(at: Vector3, dt: float) -> Vector3:
	if not is_inside_tree():
		return at
	if _stuck > 1.2:
		_stuck = maxf(0.0, _stuck - dt * 0.5)
		if _stuck > 1.0:
			return at
		_stuck = 0.0
	var sp := get_world_3d().direct_space_state
	for n in 2:
		_probe.transform = Transform3D(Basis(), at + Vector3(0, 0.42, 0))
		var hit := sp.get_rest_info(_probe)
		if hit.is_empty():
			break
		var nn := hit.normal as Vector3
		nn.y = 0.0
		if nn.length() < 0.2:
			break
		nn = nn.normalized()
		var gap := (at - (hit.point as Vector3))
		gap.y = 0.0
		at += nn * clampf(0.275 - gap.dot(nn), 0.0, 0.2)
		_stuck += dt * 0.5
	return at
