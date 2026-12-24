class_name Fall
extends SkeletonModifier3D
## Going flat on one's back in the mud the way people do. One boot shoots out and the other follows, the
## arms go up and round, the seat lands first, then the back and the head, and the boots are left up in
## the air until they too remember that there is such a thing as down. A moment on the back looking at
## the rain; then the knees come up, the legs swing down, and with that swing up onto the feet: these
## arms are too short to push anybody up off the ground.
## Works on the skeleton after the animation, before the arms (arm_rig.gd asks `hand` where they go).
## The first-person view hangs on the same head (`eyes`), so everybody sees the same fall.
## All of it is in the character's own space: it faces -Z and stands at its origin. In the tables below
## angles are degrees and the way ahead is counted forwards.

signal knock(kind: String)             # "slip", "seat", "back", "boot", "up": what is heard, and when

const LEN := 2.5
const FREE := 2.22                     # from here on the legs do as they are told again
const SEAT := 0.35                     # when the seat hits the mud
const BACK := 0.51                     # and the back
const BOOTS := [0.83, 0.93]            # and the boots
const UP := 1.74                       # and when the mud lets go of the seat
const IN := 0.05                       # how soon it takes over from the animation
const OUT := 0.26                      # and lets go again

# the body (characters.py): the joints up the middle, the legs
const HIP_Y := 0.36
const WAIST := 0.16                    # from the hips to the waist
const NECK := 0.28                     # from the waist to where the head begins
const LEG_X := 0.11
const THIGH := 0.16
const SHIN := 0.135
const ANKLE := 0.065                   # over the sole
const SHOULDER := Vector3(0.225, 0.22, 0.0)     # from the waist

# --- the tables: [when, how much], a third number makes it a knock: it arrives at full speed ------------

# the trunk: tipped back, + is backwards
const TIP := [[0.0, -6.0], [0.10, 3.0], [0.22, 26.0], [0.35, 54.0, 1], [0.51, 89.0, 1], [0.60, 83.0], [0.72, 88.0], [1.06, 88.0],
	[1.24, 95.0], [1.40, 74.0], [1.56, 30.0], [1.72, -8.0], [1.90, -36.0], [2.06, -30.0], [2.24, -5.0], [2.36, 3.5], [2.5, 0.0]]
# turned about its own length: the boot that goes first takes its hip with it
const TURN := [[0.0, 0.0], [0.12, 9.0], [0.24, 15.0], [0.36, 10.0], [0.52, -7.0], [0.70, 6.0], [0.90, -3.0], [1.10, 0.0], [1.30, 4.0], [1.6, 0.0], [2.5, 0.0]]
# the seat, from where they stood: ahead, and how high while it is off the ground
const AHEAD := [[0.0, 0.0], [0.10, 0.04], [0.22, 0.17], [0.35, 0.31, 1], [0.51, 0.26], [0.72, 0.10], [0.95, -0.10], [1.15, -0.20], [1.40, -0.235],
	[1.62, -0.215], [1.78, -0.185], [1.92, -0.10], [2.08, -0.03], [2.24, 0.0], [2.5, 0.0]]
const HIGH := [[0.0, 0.36], [0.09, 0.355], [0.20, 0.33], [0.35, 0.05, 1], [0.36, 0.0], [1.68, 0.0], [1.76, 0.07], [1.92, 0.165], [2.08, 0.275], [2.24, 0.355], [2.34, 0.366], [2.5, 0.36]]
# a hop after each knock
const HOP := [[0.0, 0.0], [0.35, 0.0, 1], [0.41, 0.016], [0.47, 0.006], [0.51, 0.0, 1], [0.58, 0.030], [0.66, 0.0, 1], [0.71, 0.006], [0.76, 0.0], [2.5, 0.0]]
# the waist and the neck, + is backwards
const BEND := [[0.0, 0.0], [0.12, -8.0], [0.26, -24.0], [0.38, -30.0], [0.51, 4.0, 1], [0.60, -3.0], [0.75, 2.0], [1.05, 1.0], [1.24, -12.0], [1.44, -30.0],
	[1.62, -24.0], [1.85, -14.0], [2.1, -3.0], [2.3, 2.0], [2.5, 0.0]]
const NOD := [[0.0, -2.0], [0.10, -8.0], [0.24, -24.0], [0.40, -28.0], [0.535, 13.0, 1], [0.62, 1.0], [0.72, 7.0], [1.00, 5.0], [1.16, -14.0], [1.36, -30.0],
	[1.58, -20.0], [1.76, 8.0], [1.95, 20.0], [2.12, 12.0], [2.3, 0.0], [2.5, 0.0]]
# the head looks round (+ left) and lolls over (+ left): "what was that?"
const LOOK := [[0.0, 0.0], [0.5, 0.0], [0.70, 16.0], [0.86, 12.0], [1.02, -13.0], [1.18, 0.0], [1.9, 0.0], [2.12, 9.0], [2.22, -12.0], [2.32, 9.0], [2.41, -4.0], [2.5, 0.0]]
const LOLL := [[0.0, 0.0], [0.24, 7.0], [0.5, 0.0], [0.72, 11.0], [0.98, -8.0], [1.2, 0.0], [2.5, 0.0]]

# the legs: [the one that goes first, the other]. In the air: forwards and out from the trunk, the knee, the toes up
const FLEX := [[[0.0, 26.0], [0.07, 58.0], [0.14, 84.0], [0.22, 94.0], [0.35, 82.0], [0.50, 72.0], [0.62, 84.0], [0.74, 58.0], [0.93, 14.0, 1], [1.08, 14.0], [1.24, 92.0], [1.38, 88.0], [1.55, 60.0], [2.5, 0.0]],
	[[0.0, -12.0], [0.10, 4.0], [0.24, 52.0], [0.35, 68.0], [0.52, 60.0], [0.64, 62.0], [0.83, 8.0, 1], [1.08, 10.0], [1.22, 86.0], [1.36, 84.0], [1.55, 60.0], [2.5, 0.0]]]
const WIDE := [[[0.0, 2.0], [0.24, 8.0], [0.5, 14.0], [0.65, 18.0], [0.93, 26.0], [1.2, 16.0], [1.5, 12.0], [2.5, 0.0]],
	[[0.0, 2.0], [0.24, 13.0], [0.5, 22.0], [0.65, 24.0], [0.83, 26.0], [1.2, 18.0], [1.5, 12.0], [2.5, 0.0]]]
const KNEE := [[[0.0, 14.0], [0.08, 4.0], [0.22, 8.0], [0.37, 46.0], [0.50, 20.0], [0.62, 34.0], [0.78, 60.0], [0.93, 82.0], [1.08, 80.0], [1.24, 104.0], [1.40, 62.0], [1.55, 60.0], [2.5, 0.0]],
	[[0.0, 30.0], [0.12, 52.0], [0.24, 58.0], [0.37, 74.0], [0.52, 40.0], [0.66, 56.0], [0.83, 86.0], [1.08, 84.0], [1.22, 108.0], [1.40, 66.0], [1.55, 60.0], [2.5, 0.0]]]
const TOES := [[[0.0, 10.0], [0.12, 24.0], [0.3, 18.0], [0.5, -16.0], [0.62, 10.0], [0.93, 0.0], [1.24, -14.0], [1.45, 18.0], [2.5, 0.0]],
	[[0.0, -24.0], [0.12, -30.0], [0.3, 4.0], [0.5, -20.0], [0.66, 12.0], [0.83, 0.0], [1.24, -10.0], [1.45, 18.0], [2.5, 0.0]]]
# on the ground: how much of it, how far ahead, how far out
const STAND := [[[0.0, 1.0], [0.03, 1.0], [0.12, 0.0], [0.84, 0.0], [0.93, 1.0], [1.08, 1.0], [1.18, 0.0], [1.42, 0.0], [1.57, 1.0, 1], [2.5, 1.0]],
	[[0.0, 1.0], [0.06, 1.0], [0.19, 0.0], [0.74, 0.0], [0.83, 1.0], [1.06, 1.0], [1.16, 0.0], [1.44, 0.0], [1.60, 1.0, 1], [2.5, 1.0]]]
const FOOT := [[[0.0, 0.12], [0.05, 0.26], [0.12, 0.42], [0.8, 0.24], [0.93, 0.14], [1.15, 0.035], [1.5, 0.05], [2.0, 0.02], [2.5, 0.0]],
	[[0.0, -0.10], [0.06, -0.07], [0.17, 0.12], [0.8, 0.16], [0.93, 0.08], [1.15, -0.01], [1.5, 0.0], [2.0, 0.0], [2.5, 0.0]]]
const OUTER := [[[0.0, 0.115], [0.3, 0.12], [0.93, 0.21], [1.5, 0.155], [2.05, 0.15], [2.25, 0.12], [2.5, 0.115]],
	[[0.0, 0.115], [0.3, 0.12], [0.93, 0.19], [1.5, 0.15], [2.05, 0.145], [2.28, 0.12], [2.5, 0.115]]]

# the hands from their shoulders, in arm's lengths: out, up, ahead; then how much they lie on the ground
const HAND := [
	# the side of the boot that goes first
	[[[0.0, 0.25], [0.09, 0.70], [0.17, 0.78], [0.25, 0.55], [0.34, 0.80], [0.43, 0.86], [0.55, 0.95], [1.05, 0.95], [1.2, 0.70], [1.36, 0.55], [1.56, 0.42], [1.8, 0.62], [2.05, 0.60], [2.25, 0.35], [2.5, 0.27]],
	[[0.0, -0.95], [0.09, -0.35], [0.17, 0.42], [0.25, 0.82], [0.34, 0.52], [0.43, -0.12], [0.55, -0.40, 1], [1.05, -0.40], [1.2, 0.35], [1.36, 0.55], [1.56, 0.05], [1.8, -0.25], [2.05, -0.40], [2.25, -0.90], [2.5, -0.95]],
	[[0.0, 0.05], [0.09, 0.62], [0.17, 0.50], [0.25, 0.10], [0.34, -0.42], [0.43, -0.50], [0.55, -0.15], [1.05, -0.10], [1.2, 0.35], [1.36, 0.66], [1.56, 0.90], [1.8, 0.72], [2.05, 0.60], [2.25, 0.15], [2.5, 0.05]]],
	# the other side
	[[[0.0, 0.25], [0.10, 0.88], [0.20, 0.72], [0.31, 0.74], [0.42, 0.92], [0.57, 0.95], [1.05, 0.95], [1.2, 0.72], [1.36, 0.58], [1.56, 0.44], [1.8, 0.64], [2.05, 0.62], [2.25, 0.35], [2.5, 0.27]],
	[[0.0, -0.95], [0.10, -0.12], [0.20, 0.70], [0.31, 0.66], [0.42, 0.05], [0.57, -0.40, 1], [1.05, -0.40], [1.2, 0.30], [1.36, 0.50], [1.56, 0.00], [1.8, -0.28], [2.05, -0.42], [2.25, -0.90], [2.5, -0.95]],
	[[0.0, 0.05], [0.10, 0.25], [0.20, 0.12], [0.31, -0.22], [0.42, -0.42], [0.57, 0.10], [1.05, 0.05], [1.2, 0.35], [1.36, 0.66], [1.56, 0.90], [1.8, 0.70], [2.05, 0.58], [2.25, 0.15], [2.5, 0.05]]]]
const ARM := 0.345

## Which way we look ourselves while it happens (degrees above the horizon): at the boots flying up, past
## them at the rain, and down again to where the feet should go.
const SIGHT := [[0.0, -10.0], [0.10, -30.0], [0.21, -38.0], [0.35, -19.0, 1], [0.41, -24.0], [0.53, 27.0, 1], [0.61, 15.0], [0.72, 19.0], [0.86, 21.0], [1.02, 45.0], [1.16, 42.0],
	[1.38, 10.0], [1.58, -6.0], [1.78, -18.0], [1.98, -27.0], [2.2, -16.0], [2.5, -8.0]]

var t := -1.0                          # seconds into it (below 0: on their feet)
var first := 1                         # which boot goes first: 1 the right one, 0 the left
var pack := 0.0                        # how far something on the back sticks out of it (m)
var over := 0.0                        # how much of the lying down that something keeps them from (radians)
var rig: Node3D

var _b := {}
var hips := Transform3D()              # the trunk in three pieces, each with its joint at the origin
var waist := Transform3D()
var head := Transform3D()

static var _girth: Array = []          # rings round the pill: [height, half its width]

func setup(r: Node3D) -> void:
	rig = r
	var sk := get_skeleton()
	for n in ["hips", "spine", "head", "thigh.L", "thigh.R", "shin.L", "shin.R", "foot.L", "foot.R"]:
		_b[n] = sk.find_bone(n)

func down() -> bool:
	return t >= 0.0

## How much of what we see is the fall: 0..1.
func weight() -> float:
	return 0.0 if t < 0.0 else smoothstep(0.0, IN, t) * (1.0 - smoothstep(LEN - OUT, LEN, t))

func begin(lead := 1) -> void:
	t = 0.0
	first = lead
	knock.emit("slip")

## On to this moment; whatever hits the ground on the way there is told.
func move(to: float) -> void:
	var was := t
	t = to
	for q: Array in [[SEAT, "seat"], [BACK, "back"], [BOOTS[0], "boot"], [BOOTS[1], "boot"], [UP, "up"]]:
		if was < float(q[0]) and to >= float(q[0]):
			knock.emit(String(q[1]))

## Back on their feet, whatever they were doing.
func stop() -> void:
	t = -1.0

## Where the last knock was: on the ground, in the character's own space.
func touch(kind: String) -> Vector3:
	var p := hips.origin
	match kind:
		"slip":
			p = Vector3(0, 0, -0.25)
		"back":
			p = waist * Vector3(0, 0.25, 0)
		"boot":
			p = Vector3(0, 0, -read(FOOT[0], t) - 0.05)
	return Vector3(p.x, 0.0, p.z)

## The eyes screw up for the knock, and blink when it is over.
func shut() -> float:
	if t < 0.0:
		return 0.0
	return maxf(smoothstep(SEAT - 0.10, SEAT - 0.02, t) * (1.0 - smoothstep(BACK + 0.16, BACK + 0.34, t)), CharRig.blink_amount(t - 1.0) if t > 1.0 and t < 1.3 else 0.0)

## The mouth opens as the ground comes nearer.
func gape() -> float:
	return smoothstep(0.03, 0.14, t) * (1.0 - 0.55 * smoothstep(BACK, BACK + 0.2, t)) * (1.0 - smoothstep(1.15, 1.45, t))

# --- reading the tables ------------------------------------------------------------------------------

static func read(keys: Array, at: float) -> float:
	var n := keys.size()
	if at <= float(keys[0][0]):
		return keys[0][1]
	if at >= float(keys[n - 1][0]):
		return keys[n - 1][1]
	var i := 0
	while at >= float(keys[i + 1][0]):
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var h := float(b[0]) - float(a[0])
	var s := (float(b[1]) - float(a[1])) / h
	var u := (at - float(a[0])) / h
	var ma := s * 1.7 if a.size() > 2 else _slope(keys, i, s)
	var mb := s * 1.7 if b.size() > 2 else _slope(keys, i + 1, s)
	return a[1] + h * u * (ma + u * ((3.0 * s - 2.0 * ma - mb) + u * (ma + mb - 2.0 * s)))

## How steep it is at a key: level where it turns round, else between its two neighbours.
static func _slope(keys: Array, i: int, other: float) -> float:
	if i == 0 or i == keys.size() - 1:
		return 0.0 if i == keys.size() - 1 else other * 0.5
	var l := (float(keys[i][1]) - float(keys[i - 1][1])) / (float(keys[i][0]) - float(keys[i - 1][0]))
	var r := (float(keys[i + 1][1]) - float(keys[i][1])) / (float(keys[i + 1][0]) - float(keys[i][0]))
	if l * r <= 0.0:
		return 0.0
	return 2.0 * l * r / (l + r)

# --- the body ----------------------------------------------------------------------------------------

static func _rings() -> Array:
	if _girth.is_empty():
		for i in 14:
			var k := (i + 0.35) / 13.7
			var s := absf(2.0 * k - 1.0)
			var r := 0.264 - 0.044 * k + 0.014 * exp(-pow((k - 0.22) / 0.16, 2.0))
			_girth.append([0.30 + 1.04 * k, r * pow(1.0 - pow(s, 2.4), 1.0 / 2.4) + 0.016])
	return _girth

## Where the trunk is at t with the seat at height y.
func _trunk(at: float, y: float) -> void:
	var o := 1.0 if first == 1 else -1.0
	# something on the back is in the way: they lie propped up on it, the head hanging over the top
	var prop := atan2(pack, 0.42) * 0.95
	var tip := deg_to_rad(read(TIP, at))
	over = maxf(0.0, tip - (PI / 2 - prop))
	tip -= over
	var b := Basis(Vector3.RIGHT, tip) * Basis(Vector3.UP, o * deg_to_rad(read(TURN, at)))
	hips = Transform3D(b, Vector3(0, y, -read(AHEAD, at)))
	var w := b * Basis(Vector3.RIGHT, deg_to_rad(read(BEND, at)))
	waist = Transform3D(w, hips * Vector3(0, WAIST, 0))
	var h := w * Basis(Vector3.UP, o * deg_to_rad(read(LOOK, at))) * Basis(Vector3.RIGHT, deg_to_rad(read(NOD, at)) + over * 0.55) * Basis(Vector3.BACK, o * deg_to_rad(read(LOLL, at)))
	head = Transform3D(h, waist * Vector3(0, NECK, 0))

## How far the lowest point of the trunk is below y = 0.
func _under() -> float:
	var low := 0.0
	for r: Array in _rings():
		var z: float = r[0]
		var w: float = r[1]
		var g := hips
		var up := z - HIP_Y
		if z > HIP_Y + WAIST + NECK:
			g = head
			up = z - HIP_Y - WAIST - NECK
		elif z > HIP_Y + WAIST:
			g = waist
			up = z - HIP_Y - WAIST
		var c := g * Vector3(0, up, 0)
		var reach := sqrt(pow(w * g.basis.x.y, 2.0) + pow(w * 0.92 * g.basis.z.y, 2.0))
		low = minf(low, c.y - reach)
		if pack > 0.0 and z > 0.50 and z < 0.90:
			low = minf(low, (g * Vector3(0, up, w * 0.92 + pack)).y)
	return -low

## Works out the whole body for a moment of the fall.
func work_out(at: float) -> void:
	_trunk(at, 0.0)
	var y := maxf(read(HIGH, at), _under() - 0.012) + read(HOP, at)
	for x: String in ["hips", "waist", "head"]:
		var g: Transform3D = get(x)
		g.origin.y += y
		set(x, g)

## How far we look up from down there ourselves (radians).
func sight() -> float:
	return deg_to_rad(read(SIGHT, t)) - over * 0.8

## The eyes, for the first-person view: just outside the face, and well over our own chin while we lie.
func eyes() -> Vector3:
	return head * Vector3(0, 1.07 - HIP_Y - WAIST - NECK, -0.27 - 0.11 * smoothstep(0.3, 0.9, -head.basis.z.y))

## A leg: [hip, knee, ankle, which way the knee points, the foot's turn].
func leg(i: int, at: float) -> Array:
	var k := 0 if i == first else 1
	var o := -1.0 if i == 0 else 1.0
	var h := hips * Vector3(o * LEG_X, 0, 0)
	var th := hips.basis * Basis(Vector3.BACK, o * deg_to_rad(read(WIDE[k], at))) * Basis(Vector3.RIGHT, deg_to_rad(read(FLEX[k], at)))
	var sh := th * Basis(Vector3.RIGHT, -deg_to_rad(read(KNEE[k], at)))
	var a := h - th.y * THIGH - sh.y * SHIN
	var foot := sh * Basis(Vector3.RIGHT, deg_to_rad(read(TOES[k], at)))
	var pole := -th.z
	var g := clampf(read(STAND[k], at), 0.0, 1.0)
	if g > 0.0:
		var on := Vector3(o * read(OUTER[k], at), ANKLE, -read(FOOT[k], at))
		a = a.lerp(on, g)
		foot = Basis(foot.get_rotation_quaternion().slerp(Quaternion(Vector3.UP, -o * 0.12), g))
		pole = pole.lerp((Vector3(o * 0.18, 0.55, -1.0)).normalized(), g)
	a.y = maxf(a.y, ANKLE - 0.012 if foot.y.y > 0.8 else 0.048)
	# the knee
	var d := a - h
	var l := clampf(d.length(), 0.05, THIGH + SHIN - 0.0015)
	d = d.normalized()
	a = h + d * l
	var c := clampf((THIGH * THIGH + l * l - SHIN * SHIN) / (2.0 * THIGH * l), -1.0, 1.0)
	var p := (pole - d * pole.dot(d)).normalized()
	return [h, h + (d * c + p * sqrt(1.0 - c * c)) * THIGH, a, p, foot]

## Where a hand goes: [the wrist, which way the elbow points, how much of it lies on the ground].
func hand(i: int, at: float) -> Array:
	var k := 0 if i == first else 1
	var o := -1.0 if i == 0 else 1.0
	var s := waist * Vector3(o * SHOULDER.x, SHOULDER.y, SHOULDER.z)
	var h: Array = HAND[k]
	var d := Vector3(o * read(h[0], at), read(h[1], at), -read(h[2], at))
	var p := s + d.limit_length(1.0) * ARM
	var lies := smoothstep(0.10, 0.04, p.y)
	p.y = maxf(p.y, 0.045)
	return [p, Vector3(o * 0.6, -0.35, 0.7) if at < 0.45 or at > 1.15 else Vector3(o * 0.4, 0.5, 0.6), lies]

func shoulder(i: int) -> Vector3:
	return waist * Vector3((-1.0 if i == 0 else 1.0) * SHOULDER.x, SHOULDER.y, SHOULDER.z)

# --- onto the bones ------------------------------------------------------------------------------------

func _process_modification_with_delta(_dt: float) -> void:
	if t < 0.0 or rig == null:
		return
	var k := weight()
	if k <= 0.0:
		return
	var sk := get_skeleton()
	work_out(t)
	_put(sk, "hips", hips.basis, hips.origin, k)
	_put(sk, "spine", waist.basis, waist.origin, k)
	_put(sk, "head", head.basis, head.origin, k)
	for i in 2:
		var l := leg(i, t)
		var e := ".L" if i == 0 else ".R"
		_put(sk, "thigh" + e, _limb(l[0], l[1], l[3]), l[0], k)
		_put(sk, "shin" + e, _limb(l[1], l[2], l[3]), l[1], k)
		_put(sk, "foot" + e, l[4], l[2], k)

## The turn of a bone that hung straight down and now goes from a to b, its front towards `ahead`.
static func _limb(a: Vector3, b: Vector3, ahead: Vector3) -> Basis:
	var y := (a - b).normalized()
	var z := (-ahead + y * ahead.dot(y)).normalized()
	return Basis(y.cross(z), y, z)

## Turns a bone from its rest by b and puts its joint at p; the skeleton looks the other way than the character.
func _put(sk: Skeleton3D, n: String, b: Basis, p: Vector3, k: float) -> void:
	var i: int = _b[n]
	if i < 0:
		return
	var f := Basis(Vector3.UP, PI)
	var g := Transform3D(f * b * f * sk.get_bone_global_rest(i).basis, f * p)
	sk.set_bone_global_pose(i, g if k >= 1.0 else sk.get_bone_global_pose(i).interpolate_with(g, k))
