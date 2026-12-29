class_name Cart
extends Node3D
## The team's hand wagon, with room for five of its containers. Somebody pulls it: the front axle turns
## after the drawbar, the back axle trails after the front one, every wheel rolls as far as it really
## went, and the lantern swings on its hook. Their left hand holds the cross grip: behind the hip while
## walking, in front of them when they turn round to face the wagon; their own bucket hangs in front.
## Or it stands where it was left, the drawbar on the ground, solid enough to bump into.

const AXLES := 0.56                    # from the front axle to the back one
const BOLT := 0.105                    # the drawbar's bolt sits this far ahead of the front axle
const BOLT_Y := 0.132
const SLACK := 0.06                    # the arm gives this much before the wagon moves
const TRACK := 0.324                   # half the distance between a pair of wheels
const ROOM := 0.33                     # how close it gets to a tree or a wall
const USE_R := 2.7                     # how near one has to stand to do anything with it

var world: World
var puller: Node3D                     # Player or RemotePlayer; null while it stands
var model: Node3D
var tier := 1                          # 2: the air tyres
var grip: Node3D                       # the middle of the cross grip, for the hand that holds it
var held := false                      # false too while the picker lies in the mud: the drawbar drops
var load_: Array = []                  # the places as last told: null (no bucket there) or [snails, kg]
var _front: Node3D
var _bar: Node3D
var _bar_len := 0.86
var _wheels: Array = []
var _lamp: Node3D
var _hook: Node3D
var _hung: Node3D                      # the puller's own container
var _boxes: Array = [null, null, null, null, null]
var _kind := ""                        # which container they were made for
var _f := Vector3.ZERO                 # where the front and the back axle stand
var _r := Vector3.ZERO
var _to_f := Vector3.INF               # and where they are to stand, once it has been put down
var _to_r := Vector3.INF
var _have := false
var _speed := 0.0
var _go := 0.0                         # metres rolled, for the rattle
var _swing := Vector2.ZERO
var _swing_v := Vector2.ZERO
var _vel := Vector3.ZERO
var _snd: AudioStreamPlayer3D
var _probe: PhysicsShapeQueryParameters3D
var _wall: CollisionShape3D            # what one bumps into while it stands
var _stuck := 0.0
var _down := 1.0                       # 0..1: how far the grip has dropped to the ground
var _left := Vector3.ZERO              # where the hand is that pulls, or where it let go
var _fresh := 0.0                      # just taken: it is drawn over to us, it does not jump

func _exit_tree() -> void:
	_let(puller)

func _let(who: Variant) -> void:            # (whoever pulled it may have left the game in this very frame)
	if is_instance_valid(who) and who.has_method("hold_cart"):
		who.call("hold_cart", null)

func setup(w: World) -> void:
	world = w
	_build()
	_snd = AudioStreamPlayer3D.new()
	_snd.stream = load("res://assets/sounds/cart_loop.wav")
	_snd.unit_size = 3.0
	_snd.max_distance = 22.0
	_snd.volume_db = -60.0
	add_child(_snd)
	var body := StaticBody3D.new()
	_wall = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.68, 0.62, 1.02)
	_wall.shape = box
	_wall.position = Vector3(0, 0.45, 0.02)
	body.add_child(_wall)
	add_child(body)
	var ball := SphereShape3D.new()
	ball.radius = ROOM
	_probe = PhysicsShapeQueryParameters3D.new()
	_probe.shape = ball
	_probe.collision_mask = 1
	_probe.exclude = [body.get_rid()]

## The wagon itself, on the wheels the team has paid for.
func _build() -> void:
	tier = Game.gear_lv("cart")
	model = Gear.cart_model(tier)
	add_child(model)
	_front = model.get_meta("front")
	_bar = model.get_meta("handle")
	_bar_len = model.get_meta("handle_len")
	_wheels = model.get_meta("wheels")
	_lamp = model.get_meta("lamp")
	_hook = model.get_meta("hook")
	grip = Node3D.new()
	grip.position = Vector3(0, 0, -_bar_len)
	_bar.add_child(grip)

## New wheels have been bought: the same wagon on those.
func refit() -> void:
	if tier == Game.gear_lv("cart"):
		return
	var old := model
	_build()
	old.queue_free()
	_boxes = [null, null, null, null, null]
	_hung = null
	set_load(load_)

# --- who has it -------------------------------------------------------------------------------------

## Somebody takes the handle.
func take(who: Node3D) -> void:
	if puller == who:
		return
	_let(puller)
	puller = who
	_to_f = Vector3.INF
	_fresh = 1.0
	_wall.set_deferred("disabled", true)
	var body := _wall.get_parent() as StaticBody3D
	_probe.exclude = [body.get_rid()] + ([(who as CollisionObject3D).get_rid()] if who is CollisionObject3D else [])

## It is left standing, its middle at `at`, looking along `yaw`. It rolls the last bit there if it is close.
func stand(at: Vector3, yaw: float) -> void:
	_let(puller)
	puller = null
	held = false
	_wall.set_deferred("disabled", false)
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw)) * AXLES * 0.5
	_to_f = Vector3(at.x, 0, at.z) + fwd
	_to_r = Vector3(at.x, 0, at.z) - fwd
	if not _have or Vector2(_to_f.x - _f.x, _to_f.z - _f.z).length() > 2.0:
		_f = Vector3(_to_f.x, _ground(_to_f), _to_f.z)
		_r = Vector3(_to_r.x, _ground(_to_r), _to_r.z)
		_down = 1.0
		_have = true
		global_transform = Transform3D(Basis(Vector3.UP, yaw), (_f + _r) * 0.5)
	_left = _to_f + fwd.normalized() * (BOLT + _bar_len * 0.985)

## Does it know yet where it is?
func placed() -> bool:
	return _have

func yaw() -> float:
	var d := _f - _r
	return atan2(-d.x, -d.z)

func full() -> int:
	var n := 0
	for p in load_:
		if p != null and int(p[0]) > 0:
			n += 1
	return n

## Is there an empty bucket on it to change for a full one?
func spare() -> bool:
	for p in load_:
		if p != null and int(p[0]) == 0:
			return true
	return false

func kg() -> float:
	var s := 0.0
	for p in load_:
		if p != null:
			s += float(p[1])
	return s

## How far somebody at p stands from it: the bed or the end of its drawbar, whichever is nearer.
func gap(p: Vector3) -> float:
	var m := Vector2(p.x - global_position.x, p.z - global_position.z).length() - 0.35
	var g := grip.global_position
	return minf(maxf(0.0, m), Vector2(p.x - g.x, p.z - g.z).length())

# --- what stands in it ------------------------------------------------------------------------------

## The five places: null (no bucket there) or [how many snails, how much they weigh].
func set_load(list: Array) -> void:
	var kind := "%s %s" % [Gear.container_tier(), Game.kit.has("kolomp")]
	if kind != _kind:
		_kind = kind
		for i in _boxes.size():
			if _boxes[i]:
				(_boxes[i] as Node).queue_free()
				_boxes[i] = null
		if _hung:
			_hung.queue_free()
			_hung = null
	var was := load_
	load_ = list
	for i in Gear.PLACES.size():
		var p: Variant = list[i] if i < list.size() else null
		if p == null:
			if _boxes[i]:
				(_boxes[i] as Node).queue_free()
				_boxes[i] = null
			continue
		if _boxes[i] == null:
			var h := Gear.in_cart(Gear.container_tier())
			h.position = Vector3(Gear.PLACES[i].x, Gear.BED_Y, Gear.PLACES[i].y)
			h.rotation.y = 0.35 * sin(i * 2.4 + 0.7) if Gear.container_tier() < 2 else 0.06 * sin(i * 2.4)
			model.add_child(h)
			_boxes[i] = h
		var c: Node3D = (_boxes[i] as Node3D).get_meta("box")
		Gear.set_fill(c, clampf(float(p[1]) / Gear.capacity(), 0.0, 1.0), int(p[0]))
		if int(p[0]) > 0 and i < was.size() and was[i] != null and int(was[i][0]) == 0 and is_inside_tree():
			# set down in its place
			c.position.y = 0.26
			create_tween().tween_property(c, "position:y", 0.0, 0.32).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

## The puller's own container on the hook in front: how full it is (below 0: it is not there).
func set_hung(k: float, n: int) -> void:
	var on := puller != null and k >= 0.0 and float(Gear.IN_CART[String(Gear.container().id)][2]) > 0.0
	if on and _hung == null:
		_hung = Gear.in_cart(Gear.container_tier(), true)
		_hook.add_child(_hung)
		Gear.bell_on(_hung.get_meta("box"))
	if _hung:
		_hung.visible = on
		if on:
			Gear.set_fill(_hung.get_meta("box"), k, n)

## The middle of the opening of the bucket that hangs in front, for whoever pulls it (or over the bed). World.
func mouth() -> Vector3:
	if _hung and _hung.visible:
		return Gear.mouth_of(_hung.get_meta("box"))
	return model.global_transform * Vector3(0, Gear.BED_Y + 0.40, -0.30)

## What somebody looking from `from` along `dir` could use: "bar" (take the handle), "bed", or "".
## Returns [what, how far away].
func aimed(from: Vector3, dir: Vector3) -> Array:
	if gap(from) > USE_R:
		return ["", INF]
	var inv := model.global_transform.affine_inverse()
	var o := inv * from
	var d := (inv.basis * dir).normalized()
	var best := ["", INF]
	var bed := _hit_box(o, d, Vector3(-0.36, 0.22, -0.52), Vector3(0.36, 0.86, 0.56))
	if bed < INF:
		best = ["bed", bed]
	if puller == null:
		var g := grip.global_position
		var a := (g - from).dot(dir)
		if a > 0.0 and a < 3.2:
			var off := (from + dir * a).distance_to(g)
			if off < 0.34 and a < float(best[1]):
				best = ["bar", a]
	return best

static func _hit_box(o: Vector3, d: Vector3, lo: Vector3, hi: Vector3) -> float:
	var near := 0.0
	var far := INF
	for i in 3:
		if absf(d[i]) < 0.0001:
			if o[i] < lo[i] or o[i] > hi[i]:
				return INF
			continue
		var a := (lo[i] - o[i]) / d[i]
		var b := (hi[i] - o[i]) / d[i]
		near = maxf(near, minf(a, b))
		far = minf(far, maxf(a, b))
	return near if near <= far else INF

# --- rolling ----------------------------------------------------------------------------------------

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
	_f.y = _ground(_f)
	_r.y = _ground(_r)
	_vel = Vector3.ZERO
	_fresh = 0.0
	_have = true

func _ground(p: Vector3) -> float:
	return world.floor_y(p.x, p.z)

func _process(dt: float) -> void:
	if world == null or dt <= 0.0:
		return
	if puller != null and not is_instance_valid(puller):
		puller = null                    # whoever pulled it has left us
	var was_f := _f
	var was_r := _r
	var aloft := false
	var pulled := puller != null
	if pulled:
		var p := puller.global_position
		# whoever pulls it has climbed the lookout: it waits below, its bar on the ground
		aloft = _have and p.y > _ground(p) + 1.2
		if not aloft and (not _have or Vector2(_f.x - p.x, _f.z - p.z).length() > 5.0):
			_place_behind()
			was_f = _f
			was_r = _r
		held = not aloft and not (puller.has_method("is_down") and bool(puller.call("is_down"))) and not (puller.has_method("lets_go") and bool(puller.call("lets_go")))
		if not aloft:
			_left = _hand_point()
	elif not _have:
		return
	else:
		held = false
	_down = move_toward(_down, 0.0 if held else 1.0, dt * (2.5 if held else 5.0))
	var hand := _left
	hand.y = lerpf(hand.y if pulled else _ground(hand) + 0.4, _ground(hand) + 0.035, _down * _down)
	var flat := Vector3(hand.x - _f.x, 0, hand.z - _f.z)
	var d := flat.length()
	var dir := flat / d if d > 0.02 else Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	if pulled:
		var rise := hand.y - _f.y - BOLT_Y
		var reach := BOLT + sqrt(maxf(0.05, _bar_len * _bar_len - rise * rise))
		var by := 0.0
		if d > reach + SLACK:
			by = d - reach - SLACK
		elif d < reach - SLACK * 1.6:
			by = -(reach - SLACK * 1.6 - d)
		if _fresh > 0.0:
			_fresh -= dt
			var most := dt * lerpf(9.0, 1.6, clampf(_fresh, 0.0, 1.0))
			by = clampf(by, -most, most)
		_f = _keep_out(_f + dir * by, dt)
	elif _to_f != Vector3.INF:
		var k := 1.0 - exp(-7.0 * dt)
		_f = _f.lerp(Vector3(_to_f.x, _f.y, _to_f.z), k)
		_r = _r.lerp(Vector3(_to_r.x, _r.y, _to_r.z), k)
	var tail := Vector3(_r.x - _f.x, 0, _r.z - _f.z)
	if tail.length() < 0.01:
		tail = -dir
	_r = _f + tail.normalized() * AXLES
	if pulled:
		_r = _keep_out(_r, dt)
	tail = Vector3(_r.x - _f.x, 0, _r.z - _f.z).normalized()
	_r = _f + tail * AXLES
	# a kerb or a plank is taken in a short bump
	var soft := 1.0 - exp(-22.0 * dt)
	_f.y = lerpf(was_f.y, _ground(_f), soft)
	_r.y = lerpf(was_r.y, _ground(_r), soft)
	# the body lies on its axles; one wheel in a dip leans it over
	var fwd := (_f - _r).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var hr := _ground(_r + right * TRACK)
	var hl := _ground(_r - right * TRACK)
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
	if pulled and puller.has_method("hold_cart"):
		puller.call("hold_cart", self)

func _roll(was_f: Vector3, was_r: Vector3, dir: Vector3, fwd: Vector3) -> void:
	var df := (_f - was_f).dot(dir)
	var dr := (_r - was_r).dot(Vector3(fwd.x, 0, fwd.z).normalized())
	for i in _wheels.size():
		var w: Array = _wheels[i]
		# back and front wheels take turns in the list
		(w[0] as Node3D).rotation.x -= (dr if i % 2 == 0 else df) / float(w[1])

## The lantern on its hook, and the bucket in front.
func _dangle(dt: float, v: Vector3) -> void:
	var a := ((v - _vel) / dt).limit_length(12.0)
	_vel = v
	var l := global_basis.inverse() * a
	var push := Vector2(l.z, -l.x) * 2.2 + Vector2(sin(_go * 11.0), cos(_go * 13.0)) * 3.0 * clampf(_speed / 2.5, 0.0, 1.0)
	var h := minf(dt, 0.05)
	_swing_v += (push - _swing * 60.0 - _swing_v * 1.8) * h
	_swing = (_swing + _swing_v * h).limit_length(0.5)
	_lamp.rotation = Vector3(_swing.x - rotation.x, 0, _swing.y - rotation.z)
	# the bucket cannot swing back through the boards
	_hook.rotation = Vector3(maxf(-0.02, _swing.x * 0.5) - rotation.x, 0, _swing.y * 0.5 - rotation.z)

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
		_probe.transform = Transform3D(Basis(), at + Vector3(0, ROOM + 0.13, 0))
		var hit := sp.get_rest_info(_probe)
		if hit.is_empty():
			break
		var nn := hit.normal as Vector3
		nn.y = 0.0
		if nn.length() < 0.2:
			break
		nn = nn.normalized()
		var away := (at - (hit.point as Vector3))
		away.y = 0.0
		at += nn * clampf(ROOM + 0.005 - away.dot(nn), 0.0, 0.2)
		_stuck += dt * 0.5
	return at
