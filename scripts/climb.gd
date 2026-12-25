class_name Climb
extends RefCounted
## A leg up, and over the wall. One squats beside the wall and laces their fingers; the other puts a boot into
## those hands and leans on the friend's shoulder. Down they go together, "and up": the one straightens the
## knees and pushes, the other hops off the ground, gets both hands on top, hauls the belly over the edge with
## the legs kicking, brings up one knee, then a foot, and there they are on one knee on top of the wall. On the
## other side (or back on this one) they sit down on the edge, hop off and take the landing with their knees.
## Where the whole of both bodies is at every moment, the same on every machine; arm_rig.gd puts it onto the
## bones, and our own eyes hang on the same head. Everything is in "wall space": the foot of the wall below
## whoever goes up, x along it to their right, z out of it towards them.

const THICK := 0.80                    # how deep such a wall is
const HOLD_AT := Vector3(0.66, 0.0, 0.42)       # where the friend squats, looking along the wall
const START := Vector3(0.0, 0.0, 0.66)          # and where the other one stands before the first step
const OFF := 1.46                      # the boot leaves the hands
const FREE := 2.05                     # and from here on the friend's hands are their own again
const UP := 2.90                       # on top, on one knee
const MID := Vector3(0.0, 1.50, -0.40) # there: the middle of the top
const HOP := 0.80                      # going down: from here on they fly ...
const LAND := 0.50                     # ... and so long it takes them to stand up straight afterwards
const WALK := 2.3                      # how fast they walk up to each other (m/s)
const SQUAT := 0.40                    # how long it takes to squat down and lace the fingers

const LEG := Fall.THIGH + Fall.SHIN

## One body at one moment.
class Body:
	var hips := Transform3D()          # the trunk in three pieces, each with its joint at the origin (see fall.gd)
	var waist := Transform3D()
	var head := Transform3D()
	var ankle: Array = [Vector3.ZERO, Vector3.ZERO]
	var knee: Array = [Vector3.FORWARD, Vector3.FORWARD]       # where the knees point
	var foot: Array = [Basis(), Basis()]
	var hand: Array = [null, null]     # [the glove, its pose, where the elbow points, 0..1 how much of it is not the animation's]
	var k := 1.0                       # and how much of the rest
	var back := Vector3.ZERO           # our own camera is so far from our eyes: one step back, we see what we do

	func trunk(at: Vector3, tip: float, bend: float, roll: float, nod: float, look := 0.0) -> void:
		var h := Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, -tip)
		hips = Transform3D(h, at)
		var w := h * Basis(Vector3.UP, look) * Basis(Vector3.RIGHT, -bend)
		waist = Transform3D(w, hips * Vector3(0, Fall.WAIST, 0))
		head = Transform3D(w * Basis(Vector3.UP, look) * Basis(Vector3.RIGHT, nod), waist * Vector3(0, Fall.NECK, 0))

	func shoulder(i: int) -> Vector3:
		return waist * Vector3(ArmRig.OUT[i] * Fall.SHOULDER.x, Fall.SHOULDER.y, Fall.SHOULDER.z)

	func hip(i: int) -> Vector3:
		return hips * Vector3(ArmRig.OUT[i] * Fall.LEG_X, 0, 0)

	## Where the character stands that has this body, and the way it faces.
	func root() -> Transform3D:
		var x := hips.basis.x
		return Transform3D(Basis(Vector3.UP, atan2(-x.z, x.x)), hips.origin - Vector3(0, Fall.HIP_Y, 0))

	## The same body somewhere else.
	func moved(x: Transform3D) -> void:
		hips = x * hips
		waist = x * waist
		head = x * head
		for i in 2:
			ankle[i] = x * (ankle[i] as Vector3)
			knee[i] = x.basis * (knee[i] as Vector3)
			foot[i] = x.basis * (foot[i] as Basis)
			if hand[i] != null:
				hand[i] = [x * (hand[i][0] as Transform3D), hand[i][1], x.basis * (hand[i][2] as Vector3), hand[i][3]]

	## Our own eyes: just before the face, so that we do not look out through it.
	func eyes() -> Vector3:
		return head * Vector3(0, 1.10 - Fall.HIP_Y - Fall.WAIST - Fall.NECK, -0.20)

# --- the tables ----------------------------------------------------------------------------------------
# Read across: a moment and the whole pose at it. Angles are degrees.

# the one going up: when; the hips' x, y, z; tipped forwards, bent at the waist, leaning over to the left, looking up
const BODY := [
	[0.00, 0.00, 0.360, 0.660, 0.0, 0.0, 0.0, 0.0],
	[0.30, -0.03, 0.352, 0.650, 9.0, 5.0, 3.0, -8.0],
	[0.50, -0.03, 0.350, 0.645, 10.0, 5.0, 3.0, 2.0],
	[0.66, -0.03, 0.285, 0.640, 18.0, 9.0, 2.0, 8.0],
	[0.80, -0.02, 0.385, 0.595, 14.0, 6.0, 1.0, 18.0],
	[0.95, 0.02, 0.580, 0.500, 7.0, 2.0, -3.0, 24.0],
	[1.20, 0.07, 0.900, 0.345, 2.0, 0.0, -5.0, 24.0],
	[1.42, 0.07, 1.070, 0.300, 7.0, 3.0, -2.0, 14.0],
	[1.62, 0.02, 1.345, 0.400, 36.0, 10.0, 0.0, 10.0],
	[1.95, 0.00, 1.605, 0.300, 62.0, 8.0, 0.0, 26.0],
	[2.25, -0.02, 1.700, 0.040, 73.0, 4.0, 6.0, 32.0],
	[2.52, -0.02, 1.702, -0.215, 60.0, 6.0, 3.0, 28.0],
	[2.90, 0.00, 1.710, -0.360, 8.0, 4.0, 0.0, 0.0]]
# their boots: when; the ankle's x, y, z; how far the toes point down. (The right one stands in the hands meanwhile.)
const BOOT_R := [
	[0.00, 0.115, 0.065, 0.660, 0.0],
	[0.16, 0.190, 0.300, 0.560, 14.0],
	[0.32, 0.270, 0.420, 0.470, 0.0],
	[1.42, 0.310, 0.850, 0.410, 8.0],
	[1.54, 0.250, 0.965, 0.460, 30.0],
	[1.64, 0.200, 1.090, 0.530, 44.0],
	[1.78, 0.150, 1.300, 0.580, 60.0],
	[1.95, 0.240, 1.450, 0.490, 50.0],
	[2.10, 0.350, 1.600, 0.270, 40.0],
	[2.25, 0.230, 1.605, 0.120, 66.0],
	[2.42, 0.190, 1.610, 0.010, 72.0],
	[2.62, 0.150, 1.625, -0.150, 72.0],
	[2.90, 0.125, 1.605, -0.275, 72.0]]
const BOOT_L := [
	[0.00, -0.115, 0.065, 0.660, 0.0],
	[0.68, -0.115, 0.065, 0.660, 0.0],
	[0.79, -0.115, 0.095, 0.655, 32.0],
	[0.89, -0.120, 0.235, 0.625, 44.0],
	[1.01, -0.115, 0.440, 0.510, 30.0],
	[1.20, -0.090, 0.700, 0.200, -50.0],
	[1.44, -0.090, 0.880, 0.185, -46.0],
	[1.62, -0.130, 1.130, 0.500, 30.0],
	[1.80, -0.140, 1.400, 0.610, 66.0],
	[1.95, -0.140, 1.420, 0.510, 50.0],
	[2.25, -0.150, 1.620, 0.300, 66.0],
	[2.42, -0.300, 1.690, 0.070, 40.0],
	[2.60, -0.150, 1.575, -0.420, 0.0],
	[2.90, -0.125, 1.565, -0.540, 0.0]]
# and their hands: when; the wrist's x, y, z; where the fingers point; where the back of the hand looks
const HAND_R := [
	[0.00, 0.300, 0.400, 0.640, 0.0, -1.0, -0.1, 1.0, 0.0, -0.2],
	[0.95, 0.440, 0.900, 0.560, 0.6, 0.2, -0.6, -0.2, 1.0, 0.3],
	[1.12, 0.360, 1.360, 0.290, -0.1, 0.8, -0.6, 0.1, 0.5, 0.9],
	[1.32, 0.245, 1.545, 0.020, 0.0, -0.10, -1.0, 0.05, 1.0, -0.1],
	[1.98, 0.225, 1.545, -0.040, 0.0, -0.10, -1.0, 0.05, 1.0, -0.1],
	[2.08, 0.230, 1.610, -0.210, 0.0, -0.20, -1.0, 0.05, 1.0, -0.2],
	[2.19, 0.215, 1.545, -0.380, 0.0, -0.10, -1.0, 0.05, 1.0, -0.1],
	[2.46, 0.215, 1.548, -0.430, 0.0, -0.10, -1.0, 0.05, 1.0, -0.1],
	[2.62, 0.220, 1.660, -0.460, -0.1, -0.30, -1.0, 0.3, 0.9, -0.2],
	[2.90, 0.190, 1.790, -0.440, -0.3, -0.45, -0.85, 0.5, 0.8, -0.3]]
const HAND_L := [
	[0.00, -0.300, 0.400, 0.640, 0.0, -1.0, -0.1, -1.0, 0.0, -0.2],
	[0.34, -0.440, 0.560, 0.600, -0.8, -0.6, -0.3, -0.5, 0.8, 0.1],
	[0.66, -0.450, 0.500, 0.570, -0.8, -0.7, -0.2, -0.6, 0.8, 0.1],
	[0.97, -0.330, 1.020, 0.330, 0.0, 0.8, -0.6, -0.2, 0.5, 0.9],
	[1.27, -0.200, 1.545, 0.020, 0.0, -0.10, -1.0, -0.05, 1.0, -0.1],
	[1.90, -0.215, 1.545, -0.040, 0.0, -0.10, -1.0, -0.05, 1.0, -0.1],
	[2.00, -0.220, 1.610, -0.200, 0.0, -0.20, -1.0, -0.05, 1.0, -0.2],
	[2.10, -0.205, 1.545, -0.350, 0.0, -0.10, -1.0, -0.05, 1.0, -0.1],
	[2.32, -0.205, 1.545, -0.370, 0.0, -0.10, -1.0, -0.05, 1.0, -0.1],
	[2.42, -0.215, 1.605, -0.450, 0.0, -0.20, -1.0, -0.05, 1.0, -0.2],
	[2.50, -0.205, 1.555, -0.520, 0.0, -0.20, -1.0, -0.05, 1.0, -0.2],
	[2.57, -0.200, 1.575, -0.530, 0.0, -0.40, -1.0, -0.05, 1.0, -0.4],
	[2.90, -0.170, 1.815, -0.490, 0.3, -0.45, -0.85, -0.5, 0.8, -0.3]]

# the friend: when; how high the hips are and how far back; tipped forwards, bent, looking up; the step of hands: how high, how far ahead; on tiptoe (m)
const HELP := [
	[0.00, 0.232, 0.030, 20.0, 9.0, 18.0, 0.345, 0.335, 0.0],
	[0.32, 0.232, 0.030, 20.0, 9.0, 16.0, 0.347, 0.335, 0.0],
	[0.42, 0.224, 0.035, 21.0, 10.0, 14.0, 0.326, 0.335, 0.0],
	[0.52, 0.231, 0.030, 20.0, 9.0, 16.0, 0.341, 0.335, 0.0],
	[0.66, 0.200, 0.040, 24.0, 11.0, 12.0, 0.305, 0.335, 0.0],
	[0.80, 0.232, 0.025, 19.0, 9.0, 20.0, 0.358, 0.335, 0.0],
	[0.95, 0.290, 0.010, 11.0, 5.0, 26.0, 0.470, 0.330, 0.0],
	[1.20, 0.352, 0.000, 2.0, 1.0, 32.0, 0.650, 0.315, 0.0],
	[1.44, 0.380, -0.010, -4.0, -3.0, 36.0, 0.785, 0.300, 0.030],
	[1.58, 0.372, -0.005, -3.0, -2.0, 38.0, 0.800, 0.300, 0.020],
	[1.80, 0.356, 0.000, 0.0, 0.0, 30.0, 0.620, 0.290, 0.0],
	[2.05, 0.356, 0.000, 0.0, 0.0, 22.0, 0.450, 0.260, 0.0]]

# down again, in the space of the edge they go over: its top at the origin, z out of the wall behind them, looking out
const DOWN := [
	[0.00, 0.0, 0.210, 0.440, 8.0, 4.0, 0.0, 0.0],
	[0.20, 0.02, 0.205, 0.330, 14.0, 4.0, -33.0, -4.0],
	[0.34, 0.02, 0.160, 0.180, 10.0, 4.0, -26.0, -12.0],
	[0.50, 0.0, 0.112, 0.070, 16.0, 8.0, 0.0, -20.0],
	[0.70, 0.0, 0.108, 0.030, 42.0, 12.0, 0.0, -10.0],
	[0.80, 0.0, 0.135, -0.070, 34.0, 10.0, 0.0, -10.0]]
const DOWN_R := [
	[0.00, 0.125, 0.105, 0.525, 72.0],
	[0.16, 0.130, 0.160, 0.400, 40.0],
	[0.33, 0.110, 0.110, 0.030, 0.0],
	[0.48, 0.130, -0.020, -0.090, 6.0],
	[0.70, 0.130, -0.045, -0.090, 0.0],
	[0.80, 0.130, -0.080, -0.150, 25.0]]
const DOWN_L := [
	[0.00, -0.125, 0.065, 0.260, 0.0],
	[0.12, -0.130, 0.090, 0.190, 0.0],
	[0.26, -0.140, 0.110, 0.030, 0.0],
	[0.40, -0.130, -0.010, -0.090, 6.0],
	[0.70, -0.130, -0.045, -0.090, 0.0],
	[0.80, -0.130, -0.080, -0.150, 25.0]]
const DOWN_HAND_R := [                 # it takes the weight while the legs swing over, then both lie on the knees
	[0.00, 0.190, 0.290, 0.360, -0.3, -0.45, -0.85, 0.5, 0.8, -0.3],
	[0.13, 0.440, 0.060, 0.270, 0.6, -0.20, -0.7, 0.1, 1.0, -0.1],
	[0.33, 0.440, 0.050, 0.220, 0.6, -0.10, -0.7, 0.1, 1.0, -0.1],
	[0.50, 0.180, 0.215, 0.000, -0.2, -0.45, -0.85, 0.3, 0.8, -0.4],
	[0.72, 0.165, 0.185, -0.040, -0.2, -0.55, -0.80, 0.3, 0.8, -0.5],
	[0.80, 0.240, 0.220, -0.150, 0.1, -0.50, -0.80, 0.3, 0.8, -0.4]]
const DOWN_HAND_L := [
	[0.00, -0.170, 0.315, 0.310, 0.3, -0.45, -0.85, -0.5, 0.8, -0.3],
	[0.20, -0.330, 0.560, 0.240, -0.6, 0.10, -0.80, -0.2, 0.9, 0.3],
	[0.34, -0.300, 0.440, 0.080, -0.4, -0.20, -0.85, -0.2, 0.9, 0.1],
	[0.52, -0.180, 0.215, 0.000, 0.2, -0.45, -0.85, -0.3, 0.8, -0.4],
	[0.72, -0.165, 0.185, -0.040, 0.2, -0.55, -0.80, -0.3, 0.8, -0.5],
	[0.80, -0.240, 0.220, -0.150, -0.1, -0.50, -0.80, -0.3, 0.8, -0.4]]
# the landing: when; how high the hips are, how much farther out; tipped forwards, bent, looking up
const DROP := [
	[0.00, 0.345, 0.000, 4.0, 0.0, -18.0],
	[0.07, 0.262, 0.015, 14.0, 5.0, -10.0],
	[0.14, 0.208, 0.030, 25.0, 9.0, 2.0],
	[0.22, 0.214, 0.035, 26.0, 9.0, 8.0],
	[0.36, 0.305, 0.040, 13.0, 5.0, 6.0],
	[0.50, 0.360, 0.040, 0.0, 0.0, 0.0]]
const JUMP := Vector2(0.45, 1.15)      # how they leave the edge: upwards and outwards (m/s)
const G := 9.8

## All columns of a table at a moment, as smoothly as fall.gd reads its own.
static func row(keys: Array, at: float) -> PackedFloat32Array:
	var n := keys.size()
	var out := PackedFloat32Array()
	var c: int = (keys[0] as Array).size()
	out.resize(c)
	out[0] = at
	if at <= float(keys[0][0]) or at >= float(keys[n - 1][0]):
		var r: Array = keys[0] if at <= float(keys[0][0]) else keys[n - 1]
		for j in range(1, c):
			out[j] = r[j]
		return out
	var i := 0
	while at >= float(keys[i + 1][0]):
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var h := float(b[0]) - float(a[0])
	var u := (at - float(a[0])) / h
	for j in range(1, c):
		var s := (float(b[j]) - float(a[j])) / h
		var ma := _slope(keys, i, j)
		var mb := _slope(keys, i + 1, j)
		out[j] = float(a[j]) + h * u * (ma + u * ((3.0 * s - 2.0 * ma - mb) + u * (ma + mb - 2.0 * s)))
	return out

## How steep a column is at a key: level at the ends and where it turns round, else between its two neighbours.
static func _slope(keys: Array, i: int, j: int) -> float:
	if i == 0 or i == keys.size() - 1:
		return 0.0
	var l := (float(keys[i][j]) - float(keys[i - 1][j])) / (float(keys[i][0]) - float(keys[i - 1][0]))
	var r := (float(keys[i + 1][j]) - float(keys[i][j])) / (float(keys[i + 1][0]) - float(keys[i][0]))
	return 0.0 if l * r <= 0.0 else 2.0 * l * r / (l + r)

static func _toes(down: float, turn := 0.0) -> Basis:
	return Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -deg_to_rad(down))

static func _glove(r: PackedFloat32Array) -> Transform3D:
	return ArmRig.glove(Vector3(r[4], r[5], r[6]), Vector3(r[7], r[8], r[9]), Vector3(r[1], r[2], r[3]))

# --- the friend ----------------------------------------------------------------------------------------

## Where the friend stands: looking along the wall, at whoever goes up.
static func friend_at() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2), HOLD_AT)

## The friend at t (seconds since the other one began; below 0: waiting for them with the hands ready). s: how far
## they have squatted down for it.
static func friend(t: float, s := 1.0) -> Body:
	var b := Body.new()
	var r := row(HELP, maxf(t, 0.0))
	var breath := 0.004 * sin(Time.get_ticks_msec() * 0.0021) if t < 0.0 else 0.0
	b.trunk(Vector3(0, r[1] + breath, r[2]), deg_to_rad(r[3]), deg_to_rad(r[4]), 0.0, deg_to_rad(r[5]))
	var tip: float = r[8]
	for i in 2:
		var o := float(ArmRig.OUT[i])
		b.ankle[i] = Vector3(o * 0.150, Fall.ANKLE + tip, -0.015 - tip * 0.3)
		b.foot[i] = _toes(rad_to_deg(tip / 0.09), -o * 0.30)
		b.knee[i] = Vector3(o * 0.55, 0.30, -1.0)
		# the fingers through each other, the palms up
		var apart := smoothstep(OFF + 0.10, OFF + 0.45, t)
		var at := Vector3(o * lerpf(0.098, 0.25, apart), r[6] + breath - 0.022, -r[7] + 0.03 + 0.012 * o)
		var x := ArmRig.glove(Vector3(-o * lerpf(0.92, 0.3, apart), 0.06, -0.38), Vector3(-o * 0.10, -1.0, 0.05), at)
		b.hand[i] = [x, "palm" if apart < 0.5 else "rest", Vector3(o * 0.9, -0.6, 0.5), 1.0 - smoothstep(OFF + 0.16, FREE - 0.06, t)]
	b.k = s * (1.0 - smoothstep(FREE - 0.22, FREE, t))
	b.moved(friend_at())
	return b

## The palms of their hands: what the boot stands on.
static func cup(t: float) -> Vector3:
	var r := row(HELP, maxf(t, 0.0))
	return friend_at() * Vector3(0, r[6], -r[7])

# --- the one who goes up ---------------------------------------------------------------------------------

## At t (0 .. UP).
static func going_up(t: float, f: Body) -> Body:
	var b := Body.new()
	var r := row(BODY, t)
	b.trunk(Vector3(r[1], r[2], r[3]), deg_to_rad(r[4]), deg_to_rad(r[5]), deg_to_rad(r[6]), deg_to_rad(r[7]))
	for i in 2:
		var o := float(ArmRig.OUT[i])
		var q := row(BOOT_L if i == 0 else BOOT_R, t)
		var at := Vector3(q[1], q[2], q[3])
		var toes: float = q[4]
		if i == 1:
			# it stands in the hands as long as they carry it
			var on := smoothstep(0.06, 0.30, t) * (1.0 - smoothstep(OFF - 0.05, OFF + 0.05, t))
			at = at.lerp(cup(t) + Vector3(-0.015, 0.012 + Fall.ANKLE, 0.045), on)
			toes = lerpf(toes, 0.0, on)
		b.ankle[i] = at
		b.foot[i] = _toes(toes, -o * 0.10)
		b.knee[i] = b.hips.basis * Vector3(o * (0.30 if t < OFF or t > 2.3 else 0.12), 0.15, -1.0)
		var h := row(HAND_L if i == 0 else HAND_R, t)
		var x := _glove(h)
		var pose := "rest"
		if i == 1 and f != null:
			# leaning on the friend's shoulder until they are too far below
			var on := smoothstep(0.06, 0.30, t) * (1.0 - smoothstep(0.86, 1.02, t))
			var sh := f.waist * Vector3(-0.232, 0.295, -0.01)
			x = x.interpolate_with(ArmRig.glove(Vector3(0.82, -0.28, -0.40), Vector3(0.15, 1.0, 0.10), sh + Vector3(-0.085, 0.040, 0.030)), on)
		if t > 0.9 and t < 1.3:
			pose = "reach"
		var over := smoothstep(1.45, 1.75, t) * (1.0 - smoothstep(2.6, 2.85, t))       # the elbows come up over the hands
		b.hand[i] = [x, pose, Vector3(o * 0.8, lerpf(-1.0, 0.25, over), lerpf(0.35, 0.9, over)), smoothstep(0.0, 0.22, t)]
	b.k = smoothstep(0.0, 0.16, t)
	return b

## On top, on one knee, turned that way (radians; 0: away from where they came up) and looking `look` farther round.
## grab: something their right hand is after (wall space), and how far it is there; back: how far it is on its way
## over the shoulder with it. shift: they are turning on the spot.
static func on_top(face: float, look := 0.0, shift := 0.0, grab := Vector3.INF, there := 0.0, back := 0.0) -> Body:
	var b := Body.new()
	var breath := 0.004 * sin(Time.get_ticks_msec() * 0.0019)
	var lean := there * (1.0 - back)
	var r: Array = BODY[-1]
	b.trunk(Vector3(0, float(r[2]) - MID.y + breath, float(r[3]) - MID.z), deg_to_rad(float(r[4]) + 20.0 * lean), deg_to_rad(float(r[5]) + 12.0 * lean), 0.0, deg_to_rad(-10.0 * lean), clampf(look, -0.9, 0.9) * 0.5)
	var end := [BOOT_L[-1], BOOT_R[-1]]
	for i in 2:
		var o := float(ArmRig.OUT[i])
		b.ankle[i] = Vector3(end[i][1], end[i][2], end[i][3]) - MID + Vector3(0, 0.035 * shift * maxf(0.0, sin(Time.get_ticks_msec() * 0.016 + i * PI)), 0)
		b.foot[i] = _toes(end[i][4], -o * 0.10)
		b.knee[i] = b.hips.basis * Vector3(o * 0.30, 0.15, -1.0)
		var h: Array = (HAND_L if i == 0 else HAND_R)[-1]
		var x := _glove(PackedFloat32Array(h))
		x.origin -= MID
		b.hand[i] = [x, "rest", Vector3(o * 0.8, -1.0, 0.35), 1.0]
	b.moved(Transform3D(Basis(Vector3.UP, face), MID))
	b.head.basis = b.head.basis * Basis(Vector3.UP, clampf(look, -0.9, 0.9) * 0.5)
	if there > 0.0 and grab != Vector3.INF:
		var x: Transform3D = b.hand[1][0]
		var s := b.shoulder(1)
		var way := (grab + Vector3(0, 0.05, 0) - s).normalized()
		x = x.interpolate_with(ArmRig.glove(way, Vector3.UP, grab + Vector3(0, 0.05, 0) - way * 0.10), there)
		if back > 0.0:
			# over the right shoulder, into what hangs there
			var tb := b.waist.basis
			x = x.interpolate_with(ArmRig.glove(tb * Vector3(-0.25, 0.35, 0.9), tb * Vector3(0.2, 0.9, -0.35), b.waist * Vector3(0.235, 0.46, -0.02)), back)
		b.hand[1] = [x, "pinch" if there > 0.9 or back > 0.0 else "reach", b.hips.basis * Vector3(0.9, lerpf(-0.7, 0.4, back), lerpf(0.4, -0.5, back)), 1.0]
	return b

# --- and down again --------------------------------------------------------------------------------------

## The edge they go down over: near, the side they came up, or the other one.
static func edge(near: bool) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), Vector3(0, MID.y, 0)) if near else Transform3D(Basis(), Vector3(0, MID.y, -THICK))

## How long they fly when the ground there is so deep below the edge (m).
static func fall_time(deep: float) -> float:
	var h := float(DOWN[-1][2]) + deep - float(DROP[0][1])
	return (JUMP.x + sqrt(JUMP.x * JUMP.x + 2.0 * G * maxf(0.05, h))) / G

## How long all of it takes, and where they stand then (edge space, its y the ground's).
static func down_len(deep: float) -> float:
	return HOP + fall_time(deep) + LAND

static func landing(deep: float) -> Vector3:
	return Vector3(0, -deep, float(DOWN[-1][3]) - JUMP.y * fall_time(deep) - float(DROP[-1][2]))

## At d (0 .. down_len), in the edge's space.
static func going_down(d: float, deep: float) -> Body:
	var b := Body.new()
	var r := row(DOWN, d)
	var at := Vector3(r[1], r[2], r[3])
	var ang := [r[4], r[5], r[6], r[7]]
	var fly := fall_time(deep)
	var u := d - HOP                                   # in the air
	var l := u - fly                                   # and since they touched the ground
	var end := landing(deep)
	if u > 0.0:
		var g := row(DROP, l)
		var v := minf(u, fly)
		at = Vector3(0, float(DOWN[-1][2]) + JUMP.x * v - 0.5 * G * v * v, float(DOWN[-1][3]) - JUMP.y * v)
		var k := smoothstep(0.0, 1.0, u / fly)
		ang = [lerpf(ang[0], g[3], k), lerpf(ang[1], g[4], k), 0.0, lerpf(ang[3], g[5], k)]
		if l > 0.0:
			at = Vector3(0, -deep + g[1], at.z - g[2])
	b.trunk(at, deg_to_rad(ang[0]), deg_to_rad(ang[1]), deg_to_rad(ang[2]), deg_to_rad(ang[3]))
	for i in 2:
		var o := float(ArmRig.OUT[i])
		var q := row(DOWN_L if i == 0 else DOWN_R, d)
		var a := Vector3(q[1], q[2], q[3])
		var toes: float = q[4]
		var x := _glove(row(DOWN_HAND_L if i == 0 else DOWN_HAND_R, d))
		var pole := Vector3(o * 0.8, 0.1, 0.9)
		var mine := 1.0
		if u > 0.0:
			# the legs reach for the ground, the arms go out to keep the balance
			var k := smoothstep(0.0, 0.7, u / fly)
			var hang := at + Vector3(o * 0.130, -0.272, -0.045 + 0.02 * o)
			a = (at + (a - Vector3(float(DOWN[-1][1]), float(DOWN[-1][2]), float(DOWN[-1][3])))).lerp(hang, k)
			toes = lerpf(toes, 16.0, k) * (1.0 - smoothstep(-0.05, 0.02, l))
			var s := b.shoulder(i)
			var out := ArmRig.glove(Vector3(o * 0.85, 0.25, -0.45), Vector3(-o * 0.3, 0.9, 0.2), s + Vector3(o * 0.225, 0.075, -0.170))
			x = Transform3D(x.basis, x.origin + at - Vector3(0, float(DOWN[-1][2]), float(DOWN[-1][3]))).interpolate_with(out, smoothstep(0.0, 0.6, u / fly))
			pole = Vector3(o * 0.6, -0.8, 0.5)
			if l > -0.06:
				# the hands come down before the knees
				var c := smoothstep(-0.06, 0.13, l)
				x = x.interpolate_with(ArmRig.glove(Vector3(o * 0.10, -0.75, -0.65), Vector3(o * 0.35, 0.65, -0.65), s + Vector3(-o * 0.02, -0.215, -0.205)), c)
				mine = 1.0 - smoothstep(0.22, LAND - 0.04, l)
			if l > 0.0:
				a = Vector3(o * 0.130, -deep + Fall.ANKLE, end.z - 0.005 + 0.02 * o)
		b.ankle[i] = a
		b.foot[i] = _toes(toes, -o * 0.14)
		b.knee[i] = Vector3(o * 0.30, 0.25, -1.0)
		b.hand[i] = [x, "reach" if u > 0.0 and l < 0.3 else "rest", pole, mine]
	b.k = 1.0 - smoothstep(LAND - 0.14, LAND, l)
	return b

# --- on the way to it, and onto the characters --------------------------------------------------------------

## Walking up to the place, `u` of the way: round whoever squats there already.
static func path(from: Vector3, to: Vector3, u: float, round_friend: bool) -> Vector3:
	var p := from.lerp(to, u)
	if round_friend:
		var q := Vector2(p.x - HOLD_AT.x, absf(p.z - HOLD_AT.z) + 0.02)
		if q.length() < 0.62:
			q = q.normalized() * 0.62
			p = Vector3(HOLD_AT.x + q.x, p.y, HOLD_AT.z + q.y)
	p.z = maxf(p.z, 0.34)
	return p

## How long somebody walks to it.
static func walk_time(from: Vector3, to: Vector3) -> float:
	return clampf(Vector2(from.x - to.x, from.z - to.z).length() / WALK, 0.18, 1.5)

## Gives a character that body (in the world).
static func put(r: CharRig, b: Body) -> void:
	r.arms.whole = b
	r.arms.letting = false
	r.arms.task = [b.hand[0], b.hand[1]]
	r.play("idle", 0.2)

## And it goes back to its own animations.
static func let_go(r: CharRig) -> void:
	r.arms.sling = false
	if r.arms.whole:
		r.arms.letting = true
	else:
		Pair.clear(r)

# --- through our own eyes ---------------------------------------------------------------------------------

## Where we look ourselves on the way up: when; to the left, up (degrees). First at the hands we step into.
const SIGHT := [
	[0.00, -34.0, -30.0],
	[0.20, -46.0, -36.0],
	[0.52, -42.0, -34.0],
	[0.76, -8.0, 0.0],
	[0.95, 0.0, 16.0],
	[1.14, 0.0, 2.0],
	[1.34, 0.0, -26.0],
	[1.55, 0.0, -42.0],
	[2.10, 0.0, -42.0],
	[2.40, 0.0, -36.0],
	[2.90, 0.0, -12.0]]
## And on the way down (the end of it: LAND after they have touched the ground).
const SIGHT_DOWN := [
	[0.00, 0.0, -14.0],
	[0.30, 0.0, -34.0],
	[0.60, 0.0, -40.0],
	[0.90, 0.0, -34.0],
	[1.30, 0.0, -30.0],
	[1.90, 0.0, -8.0]]
## These arms are too short to be seen by whoever they belong to, so our own hands do it a little farther ahead,
## where we look: up onto the edge, press, one after the other over to the far edge. As in HAND_R and HAND_L.
const EYES_R := [
	[0.94, 0.420, 1.160, 0.140, 0.0, 0.90, -0.40, 0.10, 0.4, 0.9],
	[1.13, 0.330, 1.575, -0.030, -0.05, 0.10, -1.0, 0.05, 1.0, 0.1],
	[1.21, 0.320, 1.540, -0.080, -0.08, -0.06, -1.0, 0.05, 1.0, -0.06],
	[1.46, 0.320, 1.540, -0.085, -0.08, -0.06, -1.0, 0.05, 1.0, -0.06],
	[1.55, 0.300, 1.625, -0.320, -0.05, -0.20, -1.0, 0.05, 1.0, -0.2],
	[1.64, 0.275, 1.540, -0.540, -0.06, -0.06, -1.0, 0.05, 1.0, -0.06],
	[1.92, 0.275, 1.540, -0.540, -0.06, -0.06, -1.0, 0.05, 1.0, -0.06],
	[2.01, 0.265, 1.620, -0.690, -0.05, -0.30, -1.0, 0.05, 1.0, -0.3],
	[2.10, 0.255, 1.530, -0.790, -0.05, -0.30, -0.95, 0.05, 0.95, -0.3]]
const EYES_L := [
	[0.88, -0.330, 1.160, 0.140, 0.0, 0.90, -0.40, -0.10, 0.4, 0.9],
	[1.07, -0.190, 1.575, -0.030, 0.05, 0.10, -1.0, -0.05, 1.0, 0.1],
	[1.15, -0.180, 1.540, -0.080, 0.08, -0.06, -1.0, -0.05, 1.0, -0.06],
	[1.61, -0.180, 1.540, -0.085, 0.08, -0.06, -1.0, -0.05, 1.0, -0.06],
	[1.70, -0.210, 1.625, -0.370, 0.05, -0.20, -1.0, -0.05, 1.0, -0.2],
	[1.79, -0.235, 1.540, -0.620, 0.06, -0.06, -1.0, -0.05, 1.0, -0.06],
	[2.06, -0.235, 1.540, -0.620, 0.06, -0.06, -1.0, -0.05, 1.0, -0.06],
	[2.14, -0.245, 1.610, -0.730, 0.05, -0.30, -1.0, -0.05, 1.0, -0.3],
	[2.22, -0.250, 1.530, -0.790, 0.05, -0.30, -0.95, -0.05, 0.95, -0.3]]

## One of our own hands on the way up (wall space): [the glove, where its elbow is], or null while it cannot be seen.
static func own_hand(i: int, t: float) -> Variant:
	var keys := EYES_L if i == 0 else EYES_R
	if t > 2.55 or i == 0 and t < float(keys[0][0]):
		return null
	var o := float(ArmRig.OUT[i])
	var x := _glove(row(keys, t))
	var e := x.origin + Vector3(o * 0.12, lerpf(-0.12, 0.20, smoothstep(1.25, 1.5, t)), 0.30)
	if i == 1 and t < 1.0:
		# first it lies on the friend's shoulder
		var f := friend(t)
		var sh := f.waist * Vector3(-0.232, 0.295, -0.01)
		var on := ArmRig.glove(Vector3(0.82, -0.28, -0.40), Vector3(0.15, 1.0, 0.10), sh + Vector3(-0.085, 0.046, 0.030))
		var k := smoothstep(0.84, 1.0, t)
		x = on.interpolate_with(x, k)
		x = ArmRig.glove(Vector3(0.5, 0.2, -0.8), Vector3(0.1, 1.0, 0.2), Vector3(0.30, 0.42, 0.72)).interpolate_with(x, smoothstep(0.02, 0.26, t))
		e = (x.origin + Vector3(-0.26, 0.02, 0.30)).lerp(e, k)
	return [x, e]

## Where our own camera is meanwhile, away from the eyes (wall space).
static func own_back(t: float, eyes: Vector3) -> Vector3:
	return Vector3(-0.02, 0.02, START.z + 0.04 - eyes.z) * (1.0 - smoothstep(0.58, 0.98, t))
