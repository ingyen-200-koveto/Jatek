class_name FpPair
extends Node3D
## What we see of our own hands when two of us do something together: the right one goes out for a friend's
## bucket and carries it beside our own; both make a step for somebody going up a wall, or haul ourselves up it
## and keep our balance on the way down (climb.gd).
## The tool is on our back meanwhile. Owned by FpView, which runs it every frame.

const AWAY := 0.30                     # the hand comes back empty (s)
const REACH := 0.64                    # how far out an arm goes: any farther, and we would see where it ends
const DOWN_T := 0.34                   # it is put down on the ground

var v: FpView
var act := ""                          # reach, tug, home, have, give, away, or nothing: the friend's bucket
var on_wall := ""                      # "cup": our hands are the step; "up", "down": climbing; "body": busy, but not here
var spot := Transform3D()              # that wall (climb.gd)
var t := 0.0                           # and how far along it is
var air := 0.0                         # "down": how long we fly
var _t := 0.0
var _c := 0.0                          # 0..1: how much the hands are the step
var _k := 0.0                          # 0..1: how much the hands are at the wall
var _grip: Callable                    # -> where the handle is that we are after (world)
var _hand: FpHand
var _left: FpHand
var _pail: Node3D
var _swing := Swing.new()
var _face := 0.0
var _drift := Vector3.ZERO
var _walked := Vector3.ZERO
var _was := Transform3D()              # where the hand was when this move began (camera space)
var _s0 := 1.0
var _fill := [0.0, 0]

func busy() -> bool:
	return act in ["reach", "tug", "home", "give"] or on_wall == "cup"

## 0..1: how far the tool has to be out of the way.
func aside() -> float:
	var k := _k
	match act:
		"reach":
			k = maxf(k, smoothstep(0.0, 0.16, _t))
		"away":
			k = maxf(k, 1.0 - smoothstep(AWAY * 0.3, AWAY, _t))
		"":
			pass
		_:
			k = 1.0
	return k

## And our own bucket: only the wall needs the left hand too.
func both() -> float:
	return _k

func _need(left: bool) -> FpHand:
	var h := _left if left else _hand
	if h == null:
		h = FpHand.make(left, v._look())
		h.size = FpView.HAND_K
		h.top_level = true
		add_child(h)
		h.pose("rest", true)
		Gear.no_shadows(h, FpView.LAYER)
		h.visible = false
		if left:
			_left = h
		else:
			_hand = h
	return h

func refresh_look() -> void:
	for h: Node in [_hand, _left]:
		if h:
			h.queue_free()
	_hand = null
	_left = null

func _begin(what: String) -> void:
	act = what
	_t = 0.0

## Out for the bucket: grip tells where its handle is.
func take(grip: Callable, fill: float, count: int) -> void:
	_grip = grip
	_fill = [fill, count]
	_clear_pail()
	_begin("reach")

func _make_pail() -> void:
	_clear_pail()
	_pail = Gear.held_model(Gear.container_tier(), true)
	Gear.bell_on(_pail)
	Gear.set_fill(_pail, _fill[0], _fill[1])
	_pail.top_level = true
	add_child(_pail)
	Gear.no_shadows(_pail, FpView.LAYER)
	_swing.reset()
	_swing.damp = 1.5
	_swing.limit = 0.42

func empty() -> void:
	_fill = [0.0, 0]
	if _pail:
		Gear.set_fill(_pail, 0.0, 0)

func _clear_pail() -> void:
	if _pail:
		_pail.queue_free()
		_pail = null

## It goes back to its owner: over to where their hand is, and ours comes home empty.
func give(grip: Callable) -> void:
	if _pail == null:
		return
	_grip = grip
	_begin("give")

## It stands on the ground now, or somebody else has it.
func let_go() -> void:
	_clear_pail()
	if act != "":
		_begin("away")

func stop() -> void:
	act = ""
	on_wall = ""
	_k = 0.0
	_c = 0.0
	_clear_pail()
	for h: FpHand in [_hand, _left]:
		if h:
			h.visible = false

## The middle of the grip in the world: where our own hangs from the left hand, on the other side.
func _home(off: Vector3) -> Vector3:
	var p := v.player
	var yb := Basis(Vector3.UP, p.yaw)
	var step := p._bob
	var arm := Vector3(-cos(step) * 0.006, -absf(sin(step)) * 0.012, -sin(step) * 0.017) * p.moving * (1.6 if p.sprinting else 1.0)
	var b := v._base
	return v.cam.global_position + yb * (Basis(Vector3.RIGHT, p.pitch * 0.55) * Vector3(-b.x + 0.045, b.y - 0.01, b.z) + off + arm)

func update(dt: float, off: Vector3) -> void:
	_k = move_toward(_k, 1.0 if on_wall != "" else 0.0, dt * 4.0)
	_c = move_toward(_c, 1.0 if on_wall == "cup" else 0.0, dt * 3.4)
	if act != "":
		_bucket(dt, off)
	elif _hand and _k <= 0.0:
		_hand.visible = false
	if _k > 0.0:
		_at_wall()
	elif _left:
		_left.visible = false

func _bucket(dt: float, off: Vector3) -> void:
	_t += dt
	var h := _need(false)
	h.visible = true
	var gx := v.cam.global_transform
	var yb := Basis(Vector3.UP, v.player.yaw)
	var ex: Vector3 = v.cam.global_position + yb * (Basis(Vector3.RIGHT, v.player.pitch * 0.35) * FpView.ELBOW_R + off * 0.5)
	var hip := gx * Vector3(0.30, -0.52, -0.24)
	var far: Vector3 = hip
	if act in ["reach", "tug", "home", "give"] and _grip.is_valid():
		far = gx * v._sight(_grip.call(), REACH)
	var home := _home(off)
	var g := home
	match act:
		"reach":
			g = hip.lerp(far, FpView._ease(_t / Pair.REACH))
			h.pose("reach" if _t < Pair.REACH * 0.7 else v._bar)
			if _t >= Pair.REACH:
				_begin("tug")
		"tug":
			h.pose(v._bar)
			g = far + (home - far) * 0.16 * sin(clampf(_t / Pair.TUG, 0.0, 1.0) * PI * 0.5)
			if _t >= Pair.TUG:
				_make_pail()
				var real := (gx.affine_inverse() * (_grip.call() as Vector3)).length() if _grip.is_valid() else REACH
				_s0 = clampf(REACH / maxf(0.35, real), 0.45, 1.0)
				_was = Transform3D(Basis(), gx.affine_inverse() * g)
				_begin("home")
		"home":
			var k := FpView._ease(_t / Pair.HOME)
			g = (gx * _was.origin).lerp(home, k) + Vector3(0, 0.05 * sin(k * PI), 0)
			if _t >= Pair.HOME:
				_begin("have")
		"give":
			var k := FpView._ease(_t / Pair.REACH)
			g = home.lerp(far, k)
			if _t >= Pair.REACH + 0.06:
				let_go()
				_was = Transform3D(Basis(), gx.affine_inverse() * g)
		"away":
			g = (gx * _was.origin if _was.origin != Vector3.ZERO else home).lerp(hip, FpView._ease(_t / AWAY))
			h.pose("reach")
			if _t >= AWAY:
				act = ""
				_was = Transform3D()
				h.visible = false
				return
	var hang := v._hang
	var turn := PI + 0.40 if v._bar == "neck" else -0.12       # the sack's own side of the mouth lies in this palm too
	var x := yb * Basis(Vector3.UP, turn) * Vector3.RIGHT
	if _pail:
		var eye := v.cam.global_position
		if _swing.resting():
			_walked = eye
			_drift = Vector3.ZERO
			_face = v.player.yaw
		var way := eye - _walked
		_walked = eye
		if way.length() < 1.0:
			_drift += Vector3(way.x, 0, way.z) * 0.6
		var ground := v.player.global_position.y
		if act == "have":
			g.y = maxf(g.y, ground + hang + 0.004)
		var dir := _swing.step(g - _drift, hang, dt, ground if act == "have" else -INF)
		_face = lerp_angle(_face, v.player.yaw, 1.0 - exp(-10.0 * dt))
		_face = v.player.yaw + clampf(angle_difference(v.player.yaw, _face), -0.45, 0.45)
		var y := -dir
		x = Basis(Vector3.UP, _face + turn) * Vector3.RIGHT
		x = (x - y * x.dot(y)).normalized()
		var s := v._scale * (lerpf(_s0, 1.0, FpView._ease(_t / Pair.HOME)) if act == "home" else 1.0)
		_pail.global_transform = Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * s), g + dir * hang * s / v._scale)
	if v._bar == "neck":
		# a sack: round its gathered neck, the thumb on top
		var down := -_pail.global_basis.y.normalized() if _pail else Vector3.DOWN
		var es: Vector3 = v.cam.global_position + yb * (Basis(Vector3.RIGHT, v.player.pitch * 0.45) * (FpView.ELBOW_SACK * Vector3(-1, 1, 1)) + off * 0.5)
		var near := 1.0
		match act:
			"reach", "tug":
				near = 0.0                 # the arm is out straight
			"home":
				near = FpView._ease(_t / Pair.HOME)
			"give":
				near = 1.0 - FpView._ease(_t / Pair.REACH)
		h.hold(g, down, (ex + Vector3(0, -0.14, 0)).lerp(es, near), v._bar)
		return
	h.hold(g, x if x.dot(yb.x) > 0.0 else -x, ex, v._bar)

## Both hands where the friend's foot goes; or, up on the wall, the bare right one that picks what sits there.
func _at_wall() -> void:
	var gx := v.cam.global_transform
	var k := FpView._ease(_c)
	for i in 2:
		var o := float(ArmRig.OUT[i])
		var h := _need(i == 0)
		if on_wall in ["up", "down"]:
			_climbs(i, h, gx)
			continue
		var picks := i == 1 and _c <= 0.0 and v._act != ""
		h.visible = v.visible and (_c > 0.0 or picks) and not (i == 1 and act != "")
		if not h.visible:
			continue
		var at := spot * Climb.friend_at()
		var r := Climb.row(Climb.HELP, maxf(t, 0.0))
		var p := Vector3(o * 0.105, r[6] - 0.030, -r[7] + 0.030 + 0.014 * o)
		var x := ArmRig.glove(at.basis * Vector3(-o * 0.90, 0.10, -0.42), at.basis * Vector3(-o * 0.12, -1.0, 0.05), at * p)
		var elbow := at * Vector3(o * 0.30, p.y - 0.10, 0.02)
		h.pose("palm")
		x.basis = x.basis.orthonormalized().scaled(Vector3.ONE * FpView.HAND_K)
		var away := Transform3D(x.basis, gx * Vector3(o * 0.30, -0.62, -0.10))
		x = away.interpolate_with(x, k)
		if picks:
			away.basis = gx.basis.orthonormalized().scaled(Vector3.ONE * FpView.HAND_K)
			x = _picks(h, away, gx)
			elbow = gx * v._elbow_at(gx.affine_inverse() * x.origin)
		h.global_transform = x
		h.aim(elbow)

## Our own hands climbing: on the stone, or out to the sides in the air.
func _climbs(i: int, h: FpHand, gx: Transform3D) -> void:
	var o := float(ArmRig.OUT[i])
	h.visible = false
	if on_wall == "up":
		var q: Variant = Climb.own_hand(i, t)
		if q == null:
			return
		var x: Transform3D = spot * (q[0] as Transform3D)
		h.pose("palm")
		h.global_transform = Transform3D(x.basis.orthonormalized().scaled(Vector3.ONE * FpView.HAND_K), x.origin)
		h.aim(spot * (q[1] as Vector3))
	else:
		var u := t - Climb.HOP
		var k := smoothstep(-0.10, 0.16, u) * (1.0 - smoothstep(air + 0.06, air + 0.34, u))
		if k <= 0.0:
			return
		var yb := Transform3D(Basis(Vector3.UP, v.player.yaw) * Basis(Vector3.RIGHT, v.player.pitch * 0.6), gx.origin)
		var land := smoothstep(air - 0.05, air + 0.12, u)
		var p := Vector3(o * 0.36, -0.66, -0.20).lerp(Vector3(o * (0.40 - 0.07 * land), -0.25 - 0.17 * land + 0.012 * sin(u * 17.0 + i * 1.7), -0.47), k)
		h.pose("reach")
		var x := ArmRig.glove(yb.basis * Vector3(o * (0.55 - 0.5 * land), 0.20 - 0.35 * land, -0.80), yb.basis * Vector3(-o * 0.25, 0.95, 0.15), yb * p)
		h.global_transform = Transform3D(x.basis.orthonormalized().scaled(Vector3.ONE * FpView.HAND_K), x.origin)
		h.aim(yb * Vector3(o * 0.42, -0.52, 0.02))
	h.visible = v.visible

var _seen := Vector3.ZERO              # where the snail in the fingers was last
## The bare right hand leaves the wall for the snail, takes it down to the bucket and comes back.
func _picks(h: FpHand, rest: Transform3D, gx: Transform3D) -> Transform3D:
	if v._act == "pick":
		if v.snail:
			_seen = gx.affine_inverse() * v.snail.global_position
		var at := gx * v._arm_to(_seen, 0.10)
		var u := v._t / FpView.OUT
		h.pose("reach" if u < 0.75 or v._fall >= 0.0 else "pinch")
		return rest.interpolate_with(at, FpView._ease(u))
	h.pose("reach" if v._t < FpView.BACK * 0.5 else "rest")
	return (gx * v._arm_to(_seen, 0.10)).interpolate_with(rest, FpView._ease(v._t / FpView.BACK))
