class_name Jump
extends RefCounted
## A jump the way people do it. The knees bend and the arms go back, the legs push off and the heels are the
## last to leave the ground; up there the knees come up, on the way down the legs reach for the ground, and the
## knees take the landing. On the run one leg pushes off and the other goes ahead, and nobody stops for it.
## One clock moves all of it: us, our own eyes and hands, and the figure everybody else sees.

const G := 9.8
const V := 2.85                        # how fast one leaves the ground (m/s): a good 40 cm up
const DIP := 0.10                      # how long the knees bend first (s)
const LAND := 0.42                     # and how long they take the landing
const REACH := 0.34                    # coming down, the boots get up onto something so much higher than themselves
const TUCK := 0.12                     # and so much less of the body is in the way down there while the knees are up
const HELD := 0.30                     # the key counts for so long after it was pressed (the hands may be busy)

var code := -1.0                       # below 0: on the ground; 0..1 the knees bend; 1..2 in the air; 2..3 the landing
var v := 0.0                           # upwards (m/s)
var v0 := V
var run := 0.0                         # 0 on the spot .. 1 at a run
var lead := 0                          # the leg that goes ahead: 0 the left one, 1 the right one
var hard := 1.0                        # how hard they come down
var _want := 0.0
var _said := -1.0                      # somebody else's: what their game said last,
var _since := 0.0                      # and how long ago

# --- the clock -------------------------------------------------------------------------------------------

func ask() -> void:
	_want = HELD

func up() -> bool:
	return code >= 1.0 and code < 2.0

func busy() -> bool:
	return code >= 0.0

func stop() -> void:
	code = -1.0
	_want = 0.0
	v = 0.0

## Moves on by dt; can: whether we may leave the ground now; force: how much of a jump the ground, the water or the
## cart let us have; moving: how fast we go. Returns true at the moment we push off.
func step(dt: float, can: bool, force: float, moving: float) -> bool:
	_want -= dt
	if _want > 0.0 and can and (code < 0.0 or code > 2.35):
		_want = 0.0
		code = 0.0
		run = clampf((moving - 0.25) / 0.6, 0.0, 1.0)
		lead = 1 - lead
		v0 = V * force
	elif code >= 0.0 and code < 1.0:
		code += dt / DIP
		if code >= 1.0:
			code = 1.0
			v = v0
			return true
	elif code >= 2.0:
		code += dt / LAND
		if code >= 3.0:
			code = -1.0
	return false

## In the air: how far up (or down) it goes in the next dt.
func rise(dt: float) -> float:
	var was := v
	v = maxf(v - G * dt, -9.0)
	code = 1.0 + clampf((v0 - v) / (2.0 * v0), 0.0, 0.999)
	return (was + v) * 0.5 * dt

## The ground has gone from under us without a jump.
func drop() -> void:
	code = 1.5
	v = 0.0
	v0 = V
	run = 1.0

func land() -> void:
	hard = clampf(-v / V, 0.35, 1.25)
	code = 2.0
	v = 0.0

## 0..1: how far the knees are up.
func tuck() -> float:
	return smoothstep(1.0, 1.2, code) * (1.0 - smoothstep(1.86, 2.0, code)) if up() else 0.0

## For the others: where in it we are, and how (see `hear`).
func news() -> Array:
	return [snappedf(code, 0.01), (run + 1.0) * (1.0 if lead == 1 else -1.0) if code >= 0.0 else 0.0]

## Somebody else's jump: what their game says ...
func hear(c: float, how: float) -> void:
	if c >= 0.0:
		run = clampf(absf(how) - 1.0, 0.0, 1.0)
		lead = 1 if how > 0.0 else 0
		if code < 0.0 and c < 2.6:
			code = minf(c, 1.0)
	elif _said >= 0.0 and code >= 0.0 and code < 2.0:
		c = 2.0                            # (the landing got lost on the way)
	_said = c
	_since = 0.0

## ... and the clock goes on by itself in between.
func follow(dt: float) -> void:
	if code < 0.0:
		return
	_since += dt
	var pace := 1.0 / DIP if code < 1.0 else (G / (2.0 * V) if code < 2.0 else 1.0 / LAND)
	var there := _said + _since * pace if _said >= 0.0 else 3.0
	code += dt * pace * clampf(1.0 + (there - code) * 4.0, 0.25, 2.5)
	if code >= 3.0:
		code = -1.0

# --- what we see of it ourselves ----------------------------------------------------------------------------
# Read across: the code and everything at it.

# how far the eyes go down (m) and the head nods (degrees), on top of the jump itself
const EYES := [
	[0.00, 0.0, 0.0], [0.65, -0.055, -1.6], [1.00, -0.012, 0.9], [1.25, 0.004, 0.5], [1.60, 0.0, -0.4], [1.95, 0.004, -1.2],
	[2.00, 0.0, -1.2], [2.20, -0.100, -3.0], [2.34, -0.092, -2.2], [2.62, -0.022, -0.2], [2.80, 0.006, 0.4], [3.00, 0.0, 0.0]]
# our hands, away from where they usually are: the left one's x, y, z, the right one's
const HANDS := [
	[0.00, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	[0.65, -0.004, -0.030, 0.022, 0.006, -0.034, 0.030],
	[1.00, -0.002, -0.052, 0.012, 0.004, -0.046, 0.012],
	[1.22, -0.012, 0.004, -0.006, 0.014, 0.012, -0.012],
	[1.55, -0.024, 0.046, -0.004, 0.028, 0.052, -0.014],
	[1.96, -0.028, 0.058, 0.002, 0.030, 0.060, -0.006],
	[2.10, -0.010, -0.012, 0.006, 0.012, -0.022, 0.004],
	[2.24, 0.004, -0.060, 0.012, -0.002, -0.056, 0.010],
	[2.50, 0.002, -0.016, 0.004, 0.0, -0.012, 0.002],
	[2.74, 0.0, 0.008, 0.0, 0.0, 0.007, 0.0],
	[3.00, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]]

func eyes() -> Vector2:
	if code < 0.0:
		return Vector2.ZERO
	var r := Climb.row(EYES, code)
	var k := (hard if code >= 2.0 else v0 / V) * lerpf(1.0, 0.72, run)
	return Vector2(r[1], deg_to_rad(r[2])) * k

func hand(i: int) -> Vector3:
	if code < 0.0:
		return Vector3.ZERO
	var r := Climb.row(HANDS, code)
	return Vector3(r[1 + i * 3], r[2 + i * 3], r[3 + i * 3]) * (hard if code >= 2.0 else v0 / V)

# --- what the others see ---------------------------------------------------------------------------------------
# In the character's own space: it faces -Z, and 0 is where its soles would be with the legs straight. The code; the
# hips' height, how far back they are; tipped forwards, bent at the waist, looking up; then two boots, first the one
# that goes ahead: the ankle's height, how far back it is, and how far the toes point down.

const SPOT := [
	[0.00, 0.360, 0.000, 0.0, 0.0, 0.0, 0.065, 0.000, 0.0, 0.065, 0.000, 0.0],
	[0.65, 0.258, 0.036, 25.0, 11.0, 26.0, 0.065, 0.000, 0.0, 0.065, 0.005, 0.0],
	[1.00, 0.392, -0.012, 3.0, -3.0, 8.0, 0.112, 0.018, 44.0, 0.114, 0.022, 46.0],
	[1.22, 0.386, -0.005, 5.0, 0.0, 5.0, 0.140, 0.052, 42.0, 0.148, 0.066, 46.0],
	[1.50, 0.372, 0.000, 11.0, 6.0, 8.0, 0.212, 0.030, 26.0, 0.226, 0.058, 32.0],
	[1.76, 0.370, 0.000, 7.0, 4.0, 2.0, 0.146, -0.028, 10.0, 0.168, 0.004, 18.0],
	[2.00, 0.352, 0.004, 6.0, 3.0, -4.0, 0.065, -0.040, 0.0, 0.070, -0.014, 6.0],
	[2.18, 0.250, 0.036, 24.0, 11.0, 14.0, 0.065, -0.040, 0.0, 0.065, -0.014, 0.0],
	[2.34, 0.246, 0.036, 25.0, 11.0, 20.0, 0.065, -0.040, 0.0, 0.065, -0.014, 0.0],
	[2.64, 0.338, 0.010, 8.0, 4.0, 8.0, 0.065, -0.030, 0.0, 0.065, -0.012, 0.0],
	[2.82, 0.366, -0.002, -1.0, 0.0, 1.0, 0.065, -0.012, 0.0, 0.065, -0.006, 0.0],
	[3.00, 0.360, 0.000, 0.0, 0.0, 0.0, 0.065, 0.000, 0.0, 0.065, 0.000, 0.0]]
const RUN := [
	[0.00, 0.340, 0.000, 12.0, 4.0, 10.0, 0.130, 0.090, 30.0, 0.065, -0.060, 0.0],
	[0.60, 0.304, 0.010, 14.0, 6.0, 14.0, 0.165, 0.050, 26.0, 0.065, 0.020, 0.0],
	[1.00, 0.394, -0.010, 9.0, 0.0, 8.0, 0.236, -0.060, 14.0, 0.118, 0.078, 54.0],
	[1.24, 0.384, -0.004, 8.0, 1.0, 6.0, 0.204, -0.142, 6.0, 0.160, 0.158, 62.0],
	[1.52, 0.372, 0.000, 11.0, 4.0, 6.0, 0.172, -0.160, 0.0, 0.214, 0.150, 60.0],
	[1.80, 0.366, 0.000, 11.0, 4.0, 2.0, 0.112, -0.132, -10.0, 0.222, 0.090, 46.0],
	[2.00, 0.346, 0.004, 11.0, 4.0, 0.0, 0.065, -0.082, 0.0, 0.206, 0.052, 36.0],
	[2.20, 0.292, 0.016, 17.0, 8.0, 10.0, 0.065, 0.010, 0.0, 0.172, -0.010, 24.0],
	[2.50, 0.330, 0.004, 13.0, 5.0, 10.0, 0.085, 0.110, 30.0, 0.090, -0.080, 0.0],
	[3.00, 0.340, 0.000, 12.0, 4.0, 10.0, 0.130, 0.090, 30.0, 0.065, -0.060, 0.0]]
# hands with nothing in them, from their shoulders: outwards, up, ahead
const ARMS := [
	[0.00, 0.045, -0.330, 0.020],
	[0.65, 0.085, -0.250, -0.205],
	[1.00, 0.080, -0.060, 0.265],
	[1.18, 0.125, 0.075, 0.225],
	[1.50, 0.225, -0.060, 0.085],
	[1.90, 0.245, 0.010, 0.055],
	[2.16, 0.170, -0.170, 0.130],
	[2.36, 0.110, -0.245, 0.130],
	[2.70, 0.055, -0.320, 0.050],
	[3.00, 0.045, -0.330, 0.020]]
# hands that carry something go up a little too: how far
const FLY := [[0.0, 0.0], [0.65, -0.30], [1.0, 0.10], [1.26, 0.85], [1.6, 1.0], [1.96, 0.95], [2.18, -0.35], [2.5, -0.05], [3.0, 0.0]]

## The whole body at this moment, standing at the origin.
func body() -> Climb.Body:
	var a := Climb.row(SPOT, code)
	var r := Climb.row(RUN, code)
	for j in a.size():
		a[j] = lerpf(a[j], r[j], run)
	var deep := hard if code > 2.0 else 1.0
	var b := Climb.Body.new()
	b.trunk(Vector3(0, lerpf(0.36, a[1], deep), a[2]), deg_to_rad(a[3]) * deep, deg_to_rad(a[4]) * deep, 0.0, deg_to_rad(a[5]) * deep)
	var h := Climb.row(ARMS, code)
	for i in 2:
		var o := float(ArmRig.OUT[i])
		var q := 6 if i == lead else 9
		b.ankle[i] = Vector3(o * lerpf(0.118, 0.105, run), a[q], a[q + 1])
		b.foot[i] = Climb._toes(a[q + 2], -o * 0.10)
		b.knee[i] = b.hips.basis * Vector3(o * lerpf(0.30, 0.10, run), 0.2, -1.0)
		# (the arm goes ahead with the other leg)
		var cross := run * (0.16 if i != lead else -0.16) * smoothstep(0.8, 1.1, code) * (1.0 - smoothstep(2.0, 2.6, code))
		var way := Vector3(o * h[1], h[2], -h[3] - cross)
		way = way.limit_length(0.335)
		var s := b.shoulder(i)
		var f := way.normalized()
		b.hand[i] = [ArmRig.glove(f, Vector3(o * 0.75, 0.55, 0.35), s + way - f * 0.02), "rest", Vector3(o * 0.6, -0.5, 0.8), 1.0]
	b.k = smoothstep(0.0, 0.6, code) * (1.0 - smoothstep(lerpf(2.75, 2.10, run), lerpf(3.0, 2.55, run), code))
	return b

## Puts it onto a character, wherever that stands, or takes it off again when it is over.
func dress(r: CharRig) -> void:
	var arms := r.arms
	if code < 0.0:
		if arms.jumping:
			arms.jumping = false
			arms.whole = null
			arms.task = [null, null]
			arms.fly = 0.0
		return
	var b := body()
	b.moved(r.global_transform.orthonormalized())
	arms.jumping = true
	arms.letting = false
	arms.whole = b
	arms.fly = Climb.row(FLY, code)[1] * b.k
	for i in 2:
		var q: Array = b.hand[i]
		q[3] = b.k
		arms.task[i] = q if arms.empty_hand(i) else null
