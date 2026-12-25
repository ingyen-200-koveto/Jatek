class_name Pair
extends RefCounted
## Two pickers doing something together, worked out the same way on every machine. One takes the bucket out
## of the other's hand (or it goes back); one makes a step of their hands and the other goes up on it to the
## top of a wall. Everything here is in "wall space" for the second: the foot of the wall below whoever goes
## up, x along it to their right, z out of it towards them.

# --- the bucket: out for it, a tug, and home with it ------------------------------------------------
const REACH := 0.30
const TUG := 0.18
const HOME := 0.46
const TAKE := REACH + TUG + HOME

# --- the leg up ---------------------------------------------------------------------------------------
const HOLD_AT := Vector3(0.51, 0.0, 0.37)       # where the one with the hands stands, looking along the wall
const CLIMB_AT := Vector3(0.0, 0.0, 0.31)
const AHEAD := 0.265                            # the hands before the body
const LOW := 0.31                               # and how high: ready, and all the way up
const HIGH := 0.63
const STEP := 0.40                              # up there: to the wall ...
const FOOT := 0.80                              # ... a foot in the hands ...
const UP := 1.45                                # ... and up
const DOWN := 0.42                              # the jump down
const LAND := 0.75
const TOP := 1.50                               # how high the tops of such walls are

static func ease_(k: float) -> float:
	return smoothstep(0.0, 1.0, k)

## How far it has gone up: 0..1. t: seconds since they set off, d: since they jumped off (below 0: not yet).
static func lift(t: float, d := -1.0) -> float:
	var k := ease_((t - FOOT) / (UP - FOOT))
	# (a last little push at the end)
	k += 0.03 * sin(clampf((t - FOOT) / (UP - FOOT), 0.0, 1.0) * PI) if t < UP else 0.0
	if d >= 0.0:
		k *= 1.0 - ease_(d / 0.30)
	return k

## How high the soles of the one going up are.
static func rise(t: float, d := -1.0) -> float:
	if d >= 0.0:
		var from := (HIGH + 0.03) * smoothstep(FOOT, UP, t)
		return maxf(0.0, from * (1.0 - pow(clampf(d / DOWN, 0.0, 1.0), 2.0)))
	return (HIGH + 0.03) * ease_((t - FOOT) / (UP - FOOT))

## Where the step of hands is (wall space).
static func cup(t: float, d := -1.0) -> Vector3:
	return Vector3(HOLD_AT.x - AHEAD, lerpf(LOW, HIGH, clampf(lift(t, d), 0.0, 1.04)), HOLD_AT.z)

## The one with the hands stands here (world), looking along the wall.
static func holder(w: Transform3D) -> Transform3D:
	return w * Transform3D(Basis(Vector3.UP, PI / 2), HOLD_AT)

## And the one going up here; from: where they were when they set off (wall space).
static func climber(w: Transform3D, t: float, d: float, from: Vector3) -> Transform3D:
	var at := CLIMB_AT + Vector3(0, rise(t, d), 0)
	if t < STEP:
		at = from.lerp(CLIMB_AT, ease_(t / STEP))
	if d >= 0.0:
		at.z += 0.16 * ease_(d / DOWN)
	return w * Transform3D(Basis(), at)

## The hands of the one who holds: fingers through each other, palms up. t below 0: nobody is on them yet.
static func pose_holder(r: CharRig, w: Transform3D, t: float, d := -1.0) -> void:
	var a := r.arms
	var k := clampf(lift(t, d), 0.0, 1.04) if t >= 0.0 else 0.0
	# a dip as the weight comes onto them
	var dip := 0.035 * exp(-pow((t - FOOT) / 0.09, 2.0)) if t >= 0.0 and d < 0.0 else 0.0
	var sway := 0.006 * sin(Time.get_ticks_msec() * 0.0023) * k
	a.bow = lerpf(0.34, 0.06, k) + dip
	var at := holder(w)
	for i in 2:
		var o := float(ArmRig.OUT[i])
		var x := Vector3(o * 0.098, lerpf(LOW, HIGH, k) - dip - 0.020 + sway, -AHEAD + 0.03 + 0.012 * o)
		a.task[i] = [ArmRig.glove(at.basis * Vector3(-o * 0.92, 0.06, -0.38), at.basis * Vector3(-o * 0.10, -1.0, 0.05), at * x), "palm", Vector3(o * 0.9, -0.6, 0.5), 1.0]
	r.play("crouch" if k < 0.10 or (d >= 0.0 and d < 0.2) else "idle", 0.55)

## The one who goes up. grab: a snail their right hand is after (world), with how far it is there (0..1).
static func pose_climber(r: CharRig, w: Transform3D, t: float, d := -1.0, grab := Vector3.INF, grab_k := 0.0) -> void:
	var a := r.arms
	if d > DOWN:
		clear(r)
		r.play("crouch" if d < DOWN + 0.22 else "idle", 0.12)
		return
	var c := cup(t, d) + Vector3(0, 0.03, 0)
	var foot := ease_((t - STEP) / (FOOT - STEP - 0.06)) * (1.0 - ease_(d / 0.10) if d >= 0.0 else 1.0)
	var up := clampf(lift(t, -1.0), 0.0, 1.0)
	a.step[1] = [w * c, foot] if foot > 0.0 else null
	# the other foot pushes off the ground, then against the wall
	var push := ease_((t - UP + 0.25) / 0.35) * (1.0 - ease_(d / 0.10) if d >= 0.0 else 1.0)
	a.step[0] = [w * Vector3(-0.12, rise(t, d) + 0.10, 0.17), push] if push > 0.0 else null
	a.bow = 0.10 * foot + 0.12 * up + 0.16 * grab_k
	var let := ease_(d / 0.12) if d >= 0.0 else 0.0
	for i in 2:
		var o := float(ArmRig.OUT[i])
		# first one hand on the wall and one on the shoulder of the friend, then both on top of the wall
		var early := Vector3(-0.21, 0.80, 0.075) if i == 0 else Vector3(HOLD_AT.x - 0.13, 0.56 + 0.20 * up, HOLD_AT.z + 0.02)
		var e := ArmRig.glove(w.basis * (Vector3(0.05, 0.85, -0.52) if i == 0 else Vector3(0.75, -0.1, -0.5)), w.basis * (Vector3(-0.1, 0.45, 0.9) if i == 0 else Vector3.UP), w * early)
		var over := ArmRig.glove(w.basis * Vector3(-o * 0.12, -0.08, -1.0), w.basis * Vector3(o * 0.06, 1.0, -0.10), w * Vector3(o * 0.235, TOP + 0.030, 0.015))
		var k := ease_((t - FOOT - 0.18 - 0.10 * i) / 0.34)
		var x := e.interpolate_with(over, k)
		var pose := "rest"
		if i == 1 and grab_k > 0.0 and grab != Vector3.INF:
			var to := grab + Vector3(0, 0.05, 0)
			x = x.interpolate_with(ArmRig.glove((to - (w * Vector3(0.235, TOP + 0.16, 0.10))).normalized(), Vector3.UP, to - (to - w * Vector3(0.235, TOP + 0.16, 0.10)).normalized() * 0.10), ease_(grab_k))
			pose = "pinch" if grab_k > 0.9 else "reach"
		a.task[i] = [x, pose, Vector3(o * 0.8, -1.0, 0.4), ease_((t - 0.15) / 0.30) * (1.0 - let)]
	r.play("idle", 0.25)

## Hands and feet belong to the animation again.
static func clear(r: CharRig) -> void:
	r.arms.task = [null, null]
	r.arms.step = [null, null]
	r.arms.bow = 0.0
