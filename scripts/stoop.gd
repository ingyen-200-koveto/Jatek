class_name Stoop
extends RefCounted
## Somebody else picks something up, seen from outside: they step up to it, the knees give, the back bends, the hand
## goes down to the very spot and takes it, and it goes into what the other hand brings round; then they straighten up
## again. With something long in the hand they need not go down so far. (What our own eyes see of it is Lean's and
## FpView's.) ArmRig asks: body() puts the trunk and the legs where they are now, holds() says where the fist with the
## bucket goes, hand() and tool() where the other one does, and carry() takes the snails along.

# How they use what they have, in seconds at a pace of 1: when they are down there, when they start up again, when it is
# over the bucket, when it drops in and when they are done; how deep they go at least for something on the ground, and
# how far down they still are over the bucket
const PLAN := {
	"hand": {"down": 0.30, "up": 0.38, "over": 0.60, "let": 0.61, "end": 0.67, "deep": 0.0, "rise": 0.50},
	"pinch": {"down": 0.28, "up": 0.37, "over": 0.60, "let": 0.61, "end": 0.67, "deep": 0.40, "rise": 0.26},
	"scoop": {"down": 0.17, "up": 0.34, "over": 0.55, "let": 0.62, "end": 0.80, "deep": 0.55, "rise": 0.28},
	"rake": {"down": 0.18, "up": 0.72, "over": 0.86, "let": 0.76, "end": 0.96, "deep": 0.42, "rise": 0.24},
	"net": {"down": 0.20, "up": 0.50, "over": 0.76, "let": 0.86, "end": 1.06, "deep": 0.36, "rise": 0.16},
	"roll": {"down": 0.20, "up": 1e9, "over": 1e9, "let": 1e9, "end": 1e9, "deep": 0.34, "rise": 0.16},
	"empty": {"down": 0.01, "up": 0.0, "over": 0.30, "let": 0.32, "end": 0.80, "deep": 0.34, "rise": 0.16},
	"bow": {"down": 0.30, "up": 0.36, "over": 0.62, "let": 0.62, "end": 0.62, "deep": 0.0, "rise": 0.0},
}
const BACK := 0.36                     # and to stand straight again (s)
const FALL := 0.11                     # from the fingers into the bucket (s)
const ARM := 0.465                     # from the shoulder to what the fingers hold, the arm not quite straight
const LEAD := 0.85                     # nobody goes farther than this for one snail; the rest of the way it hops
const TURN := 1.0                      # nor do they turn farther to the side (radians)
# the trunk: how high the hips are, how far behind the middle of the feet, how far it tips forwards there and how far it
# bends at the waist (degrees): straight, down on bent knees, and reaching far out
const STAND := [0.36, 0.0, 0.0, 0.0]
const SQUAT := [0.190, 0.045, 30.0, 28.0]
const LUNGE := [0.205, -0.010, 43.0, 30.0]
const HUNKER := [0.120, 0.050, 18.0, 16.0]      # right down on their heels, the bag on the chest between the knees
const LEG := 0.2885                    # from the hip to the ankle at the most
const SHELL := 0.070                   # how wide a shell is in the fingers (it is drawn bigger than life in the grass)
const MOST := 12

class Foot:
	var at := Vector3.ZERO             # where it stands (world)
	var was := Vector3.ZERO            # the step it takes: from here
	var u := 1.0                       # .. so far (1: it stands)
	var long := 0.16                   # .. in so many seconds

class Caught:
	var n: Node3D
	var x := Transform3D()             # as it was found
	var mid := Vector3.ZERO            # the middle of its shell in its own space
	var when := 0.0                    # taken then
	var slot := Vector3.ZERO           # its place in the scoop, the net ...
	var k := 0.0                       # 0 in the grass .. 1 in the hand
	var turn := Basis()                # how it lies in there
	var fall := -1.0
	var long := 0.11                   # .. for so long
	var from := Vector3.ZERO

var rig: CharRig
var arms: ArmRig
var ground: Callable                   # (x, z) -> how high the ground is there; not set: level
var cart: Cart                         # the handcart they pull, their bucket hangs in front of it
var pace := 0.0                        # how fast they are on their way (m/s)
var on := false
var kind := "hand"
var c := 0.0                           # where in it they are, in seconds at a pace of 1
var to := Vector3.ZERO                 # what they reach for (world)

var _goal := Vector3.ZERO              # .. and where that is going: the exact place may come in a little late
var _known := false                    # it has come in
var _since := 9.0                      # so long ago it began
var _ended := -1.0                     # straightening up for so long
var _heard := 0.0                      # so long they still go on rolling
var _from: Array = []                  # the trunk when it began, if it was not up straight
var _now: Array = []                   # the trunk now (hips, waist, head; in the figure's space)
var _hand := Transform3D()             # the right hand when it began, or the tool
var _feet := [Foot.new(), Foot.new()]
var _fresh := true                     # the feet have not been asked yet where they stand
var _w := 0.0                          # 0..1: back in the animation
var _way := Vector3.FORWARD            # which way they reach (the figure's space, level)
var _yaw := 0.0
var _deep := 0.0
var _far := 0.0
var _spot := Vector3.ZERO              # and where the hips go for it
var _lead := 0.0
var _catch: Array = []
var _off := false                      # they have let go of the handcart's bar for it
var _left := false                     # it is the left hand that goes down to it
var _puts := false                     # what they hold up they lay down there
var _spin := 0.0                       # the cage
var _tip := Vector3.ZERO

static var _half := Basis(Vector3.UP, PI)

func setup(a: ArmRig) -> void:
	arms = a
	rig = a.rig

# --- what they are told ----------------------------------------------------------------------------------

## They pick something up; `at`: there (world), else a step ahead of them. `how`: "bow" = the hands have something of
## their own to do, "bow_left" = and it is the left one that goes down.
func begin(at := Vector3.INF, how := "") -> void:
	if not _may():
		return
	if at == Vector3.INF:
		if on and _since < 0.30:
			return                             # (we know of this one already)
		if on and kind == "roll":
			_heard = 0.30
			return
	_start("bow" if how == "bow_left" else how if how != "" else _how())
	_left = how == "bow_left"
	_known = at != Vector3.INF
	var r := rig.global_transform.orthonormalized()
	_goal = at if _known else _on_ground(r * Vector3(0.04, 0.0, -_reach_at_ease()))
	to = _goal

## They go on with it (the wire cage is pushed about for as long as they like).
func hear() -> void:
	if on and kind == "roll":
		_heard = 0.30

## This snail is theirs now (what Snail.data() said about it).
func take(d: Dictionary) -> void:
	if not _may() or d.is_empty():
		return
	var at: Vector3 = d.pos
	if int(d.sp) == Snail.Species.GOLDEN:
		arms.gold = true                       # (into the bare hand, whatever else they have)
	var how := _how()
	if how == "roll":
		if not on or kind != "roll":
			_start("roll")
		_heard = maxf(_heard, 0.30)
		_add(d)
		return
	if on and kind == how and _since < 0.06 and _known and how != "hand" and how != "pinch":
		_add(d)                                # (one of those the same stroke takes)
		return
	if not (on and kind == how and not _known and _since < 0.28):
		_start(how)
		to = at
	_known = true
	_goal = at
	_add(d)

## They need both hands and a step ahead: the bar of the handcart lies on the ground meanwhile.
func lets_go() -> bool:
	return on and _off and _ended < 0.05

## Nothing more of it: they fall, jump, sit down ...
func stop() -> void:
	on = false
	_from = []
	_now = []
	_fresh = true
	_ended = -1.0
	_w = 0.0
	_heard = 0.0
	_drop_all()
	if rig:
		rig.tag.position = CharRig.TAG_AT

func _may() -> bool:
	return rig != null and rig.is_visible_in_tree() and not arms.sit and arms.whole == null and not (arms.fall and arms.fall.down()) and arms.counter.is_empty()

func _how() -> String:
	if arms.tool == null or arms.showing or arms.gold:
		return "hand"
	match arms.tool_move:
		"pull":
			return "scoop" if arms.tool.has_meta("bowl") else "rake"
		"swing":
			return "net"
		"roll":
			return "roll"
	return "pinch"

func _start(how: String) -> void:
	# what was still in the hand is in the bucket already
	for q: Caught in _catch.duplicate():
		if q.fall < 0.0:
			_free(q)
	_from = _now.duplicate() if on and _w < 0.6 and not _now.is_empty() else []
	if not on:
		_fresh = true
	on = true
	kind = how
	c = 0.0
	_since = 0.0
	_ended = -1.0
	_w = 0.0
	_known = false
	_off = false
	_left = false
	_puts = arms.showing and how == "hand"
	_heard = 0.30 if how == "roll" else 0.0
	var inv := rig.global_transform.orthonormalized().affine_inverse()
	_hand = inv * (arms.tool.global_transform if arms.tool and how != "hand" else (arms.hands[1] as Node3D).global_transform)

func _add(d: Dictionary) -> void:
	if _catch.size() >= MOST:
		return
	var cam := rig.get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(d.pos) > 32.0:
		return
	var q := Caught.new()
	q.n = Snail.make_model(float(d.mm) * Snail.VIS_K, int(d.sp), float(d.seed))
	q.mid = MeshLib.shell_pos(Snail.shape_of(int(d.sp)))
	q.n.top_level = true
	rig.add_child(q.n)
	Gear.no_shadows(q.n, 1)
	(q.n.get_node("Body") as GeometryInstance3D).set_instance_shader_parameter("crawl", 0.0)
	q.x = Transform3D(Basis(Vector3.UP, float(d.get("yaw", 0.0))).scaled(q.n.scale), d.pos)
	q.n.global_transform = q.x
	q.turn = Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, 0.5)
	var i := _catch.size()
	var a := float(i) * 2.4
	q.slot = Vector3(cos(a) * 0.030, 0.012 * float(i / 3), sin(a) * 0.030) * (0.4 if i == 0 else 1.0)
	_catch.append(q)

func _free(q: Caught) -> void:
	if is_instance_valid(q.n):
		q.n.queue_free()
	_catch.erase(q)

func _drop_all() -> void:
	for q: Caught in _catch.duplicate():
		_free(q)

# --- how it goes -----------------------------------------------------------------------------------------

static func _swift(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * k * k * (k * (k * 6.0 - 15.0) + 10.0)

## Somewhere between a and b, and up over `by` in the middle.
static func _bow(a: Vector3, by: Vector3, b: Vector3, k: float) -> Vector3:
	return a.lerp(by, k).lerp(by.lerp(b, k), k)

func _tick(dt: float) -> void:
	_since += dt
	to = to.lerp(_goal, 1.0 - exp(-22.0 * dt))
	var p: Dictionary = PLAN[kind]
	if _ended >= 0.0:
		_ended += dt
		_w = smoothstep(0.0, BACK, _ended)
		if _ended >= BACK:
			on = false
			_from = []
			_now = []
			rig.tag.position = CharRig.TAG_AT
		return
	c += dt * (Gear.pace() if kind == "hand" or kind == "pinch" else 1.0)
	if kind == "roll":
		_heard -= dt
		if _heard <= 0.0:
			_from = _now.duplicate()
			var tool_was := rig.global_transform.orthonormalized().affine_inverse() * arms.tool.global_transform
			kind = "empty" if not _catch.is_empty() else "roll"
			c = 0.0
			_hand = tool_was
			if kind == "roll":
				_ended = 0.0
		return
	if c >= float(p.end) or ((arms.showing or _puts) and c >= float(p.up)):
		_ended = 0.0

func _on_ground(p: Vector3) -> Vector3:
	var y := rig.global_position.y
	if ground.is_valid():
		var g := float(ground.call(p.x, p.z))
		if absf(g - y) < 0.55:
			y = g
	return Vector3(p.x, y, p.z)

## How long what they hold is (0: the bare hand).
func _long() -> float:
	return arms.tool_len * arms.tool.scale.x if arms.tool and kind != "hand" and kind != "bow" else 0.0

## So far ahead of them something lies that they can reach without a step.
func _reach_at_ease() -> float:
	return 0.62 if kind == "hand" or kind == "bow" else 0.45 + 0.75 * _long()

func _shape(deep: float, far: float) -> Array:
	var out := []
	for i in 4:
		out.append(lerpf(STAND[i], HUNKER[i] if rig.carry_front else lerpf(SQUAT[i], LUNGE[i], far), deep))
	return out

## Where the shoulders are with the trunk like that: so far ahead of the middle of the feet, so high.
static func _shoulders(s: Array) -> Vector2:
	var tip := deg_to_rad(s[2])
	var all := tip + deg_to_rad(s[3])
	return Vector2(-float(s[1]) + Fall.WAIST * sin(tip) + Fall.SHOULDER.y * sin(all), float(s[0]) + Fall.WAIST * cos(tip) + Fall.SHOULDER.y * cos(all))

## How deep they have to go for it, which way, and where they have to stand.
func _plan(root: Transform3D) -> void:
	var t := root.affine_inverse() * to
	if kind == "roll" or kind == "empty":
		# they push it along ahead of them
		t = Vector3(0.02, 0.0, -(0.36 + 0.86 * _long()))
	var flat := Vector3(t.x, 0, t.z)
	var d := flat.length()
	var a := clampf(atan2(-flat.x, -flat.z), -TURN, TURN) if d > 0.08 else 0.0
	_yaw = a
	_way = Vector3(-sin(a), 0, -cos(a))
	var p: Dictionary = PLAN[kind]
	var l := _long()
	var r := l + 0.33 if l > 0.0 else ARM if kind == "hand" else 0.41      # (a fist does not reach as far as fingers)
	_far = clampf((d - 0.70) / 0.45, 0.0, 1.0) if l <= 0.0 else 0.25
	# down until the arm hangs to it at a comfortable angle
	var over := 0.355 if l <= 0.0 else 0.20 + l * 0.66
	var lo := 0.0
	var hi := 1.0
	for i in 7:
		var m := (lo + hi) * 0.5
		if _shoulders(_shape(m, _far)).y > t.y + 0.05 + over:
			lo = m
		else:
			hi = m
	_deep = maxf(hi if hi > 0.02 else 0.0, float(p.deep) * clampf((0.55 - t.y) / 0.35, 0.0, 1.0))
	if arms.pull:
		_deep = minf(_deep, 0.85)
	var s := _shoulders(_shape(_deep, _far))
	var drop := s.y - t.y - 0.05
	var want := s.x + sqrt(maxf(0.03, r * r - drop * drop))
	var side := Vector3(-_way.z, 0, _way.x)            # to their right
	var h := flat - _way * want - side * (0.10 if l > 0.0 else -0.12 if _left else 0.07)
	if kind == "roll" or kind == "empty":
		h = Vector3.ZERO
	var ahead := h.dot(_way)
	if arms.pull and pace < 0.5 and _since < 0.12 and ahead > 0.20 and kind != "bow":
		_off = true
	var most := LEAD if arms.pull == null or _off else 0.20
	if ahead < -0.14:
		h += _way * (-0.14 - ahead)
	h = h.limit_length(most)
	if h.length() > 0.12 and _since < 0.05:
		_room = 1.0
		var from := root * Vector3(0, 0.38, 0)
		var way := root.basis * h
		var q := PhysicsRayQueryParameters3D.create(from, from + way + way.normalized() * 0.26, 1)
		var hit := rig.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			_room = clampf((from.distance_to(hit.position) - 0.26) / way.length(), 0.0, 1.0)
	_spot = h * _room
	_lead = _spot.dot(_way)

var _room := 1.0

static func _trunk(at: Vector3, yaw: float, s: Array, twist: float, roll: float, nod: float, look := -0.6) -> Array:
	var h := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, -deg_to_rad(s[2]))
	var hips := Transform3D(h, at + Basis(Vector3.UP, yaw) * Vector3(0, s[0], s[1]))
	var w := h * Basis(Vector3.UP, twist) * Basis(Vector3.RIGHT, -deg_to_rad(s[3]))
	var waist := Transform3D(w, hips * Vector3(0, Fall.WAIST, 0))
	return [hips, waist, Transform3D(w * Basis(Vector3.UP, twist * look) * Basis(Vector3.RIGHT, nod), waist * Vector3(0, Fall.NECK, 0))]

static func _mix(a: Array, b: Array, k: float) -> Array:
	var out := []
	for i in 3:
		var x := (a[i] as Transform3D).basis.get_rotation_quaternion().slerp((b[i] as Transform3D).basis.get_rotation_quaternion(), k)
		var at: Vector3
		if i == 0:
			at = (a[0] as Transform3D).origin.lerp((b[0] as Transform3D).origin, k)
		else:
			at = (out[i - 1] as Transform3D) * Vector3(0, Fall.WAIST if i == 1 else Fall.NECK, 0)
		out.append(Transform3D(Basis(x), at))
	return out

## How a bone stands now, turned from its rest, in the figure's space (the other way round: Fall._put).
func bone(sk: Skeleton3D, n: String) -> Transform3D:
	var i := sk.find_bone(n)
	var g := sk.get_bone_global_pose(i)
	return Transform3D((_half * g.basis * sk.get_bone_global_rest(i).basis.inverse() * _half).orthonormalized(), _half * g.origin)

## Looking at `at` (in the figure's space) with the trunk like that: how far the head tips up out of it.
static func _nod(t: Array, at: Vector3) -> float:
	var n: Vector3 = (t[2] as Transform3D).origin
	var d := at - n - Vector3(0, 0.20, 0)
	var down := atan2(-d.y, Vector2(d.x, d.z).length())
	var lies := asin(clampf(-(t[1] as Transform3D).basis.z.y * -1.0, -1.0, 1.0))
	return clampf(lies - down * 0.9, -0.42, 0.75)

## The trunk, the legs and the boots.
func body(sk: Skeleton3D, dt: float) -> void:
	_tick(dt)
	if not on:
		return
	var root := rig.global_transform.orthonormalized()
	var p: Dictionary = PLAN[kind]
	if c < float(p.up) or kind == "roll":
		_plan(root)
	var anim := [bone(sk, "hips"), bone(sk, "spine"), bone(sk, "head")]
	var soles := [bone(sk, "foot.L"), bone(sk, "foot.R")]
	var start: Array = anim if _from.is_empty() else _from
	var sway := _sway()
	var there := _lifted(root, _spot)
	var s := _shape(_deep, _far)
	s[2] += sway.x
	s[1] += sway.y
	var low := _trunk(there, _yaw, s, sway.z, 0.0, 0.0)
	low[2] = (low[2] as Transform3D) * Transform3D(Basis(Vector3.RIGHT, _nod(low, root.affine_inverse() * to if kind != "roll" else there + _way * 1.1)), Vector3.ZERO)
	var out := _mix(start, low, _swift(c / float(p.down)))
	var u := _swift((c - float(p.up)) / (float(p.over) - float(p.up)))
	var stand := _spot
	if u > 0.0:
		stand = _spot * lerpf(1.0, 0.72, u)
		var m: Array
		if _with() == "cart":
			# they look round at the bucket behind them, the one hand on the bar
			stand = _spot.lerp(Vector3(0, 0, 0.06), u * (1.0 if not _off else 0.7))
			m = _trunk(_lifted(root, stand), -0.24, _shape(0.24, 0.0), -0.50, 0.0, 0.0, 0.9)
		else:
			m = _trunk(_lifted(root, stand), _yaw * 0.6, _shape(maxf(_deep, 0.35) * float(p.rise) if kind == "hand" else float(p.rise), 0.0), _turned_over(), 0.0, 0.0)
		m[2] = (m[2] as Transform3D) * Transform3D(Basis(Vector3.RIGHT, _nod(m, root.affine_inverse() * mouth())), Vector3.ZERO)
		out = _mix(out, m, u)
	if _w > 0.0:
		out = _mix(out, anim, _w)
	if arms.pull and not _off:
		# the arm that has the bar is only so long
		var d := root.affine_inverse() * arms.pull.global_position - (out[1] as Transform3D) * Vector3(-Fall.SHOULDER.x, Fall.SHOULDER.y, Fall.SHOULDER.z)
		if d.length() > 0.405:
			for i in 3:
				out[i].origin += d.normalized() * (d.length() - 0.405)
	_steps(root, stand, soles, dt, u)
	var a := _ankles(root, out, soles)
	# a leg that is still too short lets the hips down
	var most := 0.0
	var pull := Vector3.ZERO
	for i in 2:
		var d: Vector3 = a[i] - (out[0] as Transform3D) * Vector3(float(ArmRig.OUT[i]) * Fall.LEG_X, 0, 0)
		if d.length() - LEG > most:
			most = d.length() - LEG
			pull = d.normalized() * most
	if most > 0.0:
		for i in 3:
			out[i].origin += pull
	_now = out
	arms.stands(sk, out, a, _knees, _boots)
	rig.tag.position = CharRig.TAG_AT + (out[2] as Transform3D).origin - (anim[2] as Transform3D).origin

func _lifted(root: Transform3D, at: Vector3) -> Vector3:
	return Vector3(at.x, _on_ground(root * at).y - root.origin.y, at.z)

## What the trunk does with the stroke: tips forwards (degrees), goes back (m), turns to the left (radians).
func _sway() -> Vector3:
	match kind:
		"hand":
			return Vector3(0, 0, 0.24)
		"bow":
			return Vector3(0, 0, -0.30 if _left else 0.24)
		"pinch":
			return Vector3(0, 0, 0.18)
		"scoop":
			var k := _swift((c - 0.15) / 0.18)
			return Vector3(4.0 * k, -0.03 * k, 0.22)
		"rake":
			# out with it, and back with every pull
			var h := _rake_h()
			return Vector3(lerpf(-10.0, 12.0, h), lerpf(0.07, -0.05, h), lerpf(-0.24, 0.30, h))
		"net":
			var h := _swift((c - 0.12) / 0.40)
			return Vector3(4.0, 0.0, lerpf(-0.62, 0.62, h) * _swift(c / 0.16))
		"roll", "empty":
			var h := sin(maxf(0.0, c - 0.16) * 6.4)
			return Vector3(6.0 * h, -0.03 * h, 0.12 + 0.10 * h)
	return Vector3.ZERO

## Over the bucket the trunk turns to whatever side it is on.
func _turned_over() -> float:
	match kind:
		"hand":
			return 0.12
		"pinch", "scoop", "net", "empty", "rake":
			return -0.10
	return 0.0

# --- their feet ------------------------------------------------------------------------------------------

var _knees := [Vector3.FORWARD, Vector3.FORWARD]
var _boots := [Basis(), Basis()]

## Which foot stands where: the left one ahead, the right one behind; none of them slides.
func _steps(root: Transform3D, stand: Vector3, soles: Array, dt: float, up: float) -> void:
	if _fresh:
		_fresh = false
		for i in 2:
			var f: Foot = _feet[i]
			var q := root * (soles[i] as Transform3D).origin
			f.at = _on_ground(q)
			f.u = 1.0
	var ahead := _way
	var side := Vector3(-_way.z, 0, _way.x)
	var long := lerpf(lerpf(0.02, 0.15 + 0.07 * _far, _deep), 0.055, up)      # (straightening up they draw them in)
	var wide := 0.115
	if rig.carry_front:
		long *= 0.3
		wide = lerpf(0.115, 0.180, _deep * (1.0 - up))
	var order := [1, 0] if _lead > 0.34 and c < 0.2 else [0, 1]
	var each := clampf(float(PLAN[kind].down) / (Gear.pace() if kind in ["hand", "pinch"] else 1.0) * 0.52, 0.12, 0.20)
	for i: int in order:
		var f: Foot = _feet[i]
		var o: Foot = _feet[1 - i]
		var home := _on_ground(root * (stand + ahead * (long + 0.02 if i == 0 else -long * 0.85) + side * (wide * float(ArmRig.OUT[i]))))
		if f.u < 1.0:
			f.u = minf(1.0, f.u + dt / f.long)
			var k := smoothstep(0.0, 1.0, f.u)
			f.at = f.was.lerp(home, k)
		elif o.u > 0.55 and _w < 0.05 and f.at.distance_to(home) > (0.08 if i == 0 else 0.13):
			f.was = f.at
			f.u = 0.0
			f.long = each

## Their ankles now (the figure's space), and with them which way the knees point and how the boots lie.
func _ankles(root: Transform3D, trunk: Array, soles: Array) -> Array:
	var inv := root.affine_inverse()
	var out := []
	for i in 2:
		var o := float(ArmRig.OUT[i])
		var f: Foot = _feet[i]
		var hip := (trunk[0] as Transform3D) * Vector3(o * Fall.LEG_X, 0, 0)
		var turn := _yaw * 0.7 - o * 0.12
		var b := Basis(Vector3.UP, turn)
		var fore := b * Vector3.FORWARD
		var at := inv * f.at
		var step := sin(PI * clampf(f.u, 0.0, 1.0))
		var far := (f.at - f.was).length() if f.u < 1.0 else 0.0
		var lift := step * (0.022 + 0.05 * minf(1.0, far / 0.4))
		var heel := 0.55 * step * (1.0 - f.u)
		if rig.carry_front:
			heel = maxf(heel, 1.6 * clampf(0.36 - (trunk[0] as Transform3D).origin.y + at.y, 0.0, 0.24) * (1.0 - _w))
		# a leg that is not long enough any more: the one behind goes up on its toes, the one in front on its heel
		var up := Vector3(0, lift, 0)
		var a := _ankle(at + up, fore, heel)
		if a.distance_to(hip) > LEG:
			var front := (a - hip).dot(fore) > 0.03 and f.u >= 1.0
			var lo := heel
			var hi := -0.42 if front else 0.95
			for n in 6:
				var m := (lo + hi) * 0.5
				if _ankle(at + up, fore, m).distance_to(hip) > LEG:
					lo = m
				else:
					hi = m
			heel = hi
			a = _ankle(at + up, fore, heel)
		var boot := b * Basis(Vector3.RIGHT, -heel)
		if _w > 0.0:
			# one after the other they go back under them
			var k := smoothstep(0.0, 0.62, _w) if i == 1 else smoothstep(0.34, 1.0, _w)
			var home: Transform3D = soles[i]
			a = a.lerp(home.origin, k) + Vector3(0, minf(0.05, 0.5 * a.distance_to(home.origin)) * sin(PI * k), 0)
			boot = Basis(boot.get_rotation_quaternion().slerp(home.basis.get_rotation_quaternion(), k))
		_knees[i] = Basis(Vector3.UP, _yaw * 0.8) * Vector3(o * (0.80 if rig.carry_front else lerpf(0.34, 0.16, _far)), 0.15, -1.0)
		_boots[i] = boot
		out.append(a)
	return out

## The ankle over the sole at `at`, the heel raised by that angle (below 0: the toes).
static func _ankle(at: Vector3, fore: Vector3, heel: float) -> Vector3:
	var b := 0.11 if heel >= 0.0 else -0.085
	return at + fore * (b - b * cos(heel) + Fall.ANKLE * sin(heel)) + Vector3(0, Fall.ANKLE * cos(heel) + b * sin(heel), 0)

# --- what their hands do ---------------------------------------------------------------------------------

## 0..1: the hand with the bucket has it where the other one wants it.
func meets() -> float:
	var p: Dictionary = PLAN[kind]
	if kind == "bow" or kind == "roll" or arms.showing:
		return 0.0
	return smoothstep(float(p.up) - 0.03, float(p.over) - 0.03, c) * (1.0 - _w)

## The snail in their hand is not there yet to be looked at.
func holds_back() -> bool:
	return on and kind == "hand" and _ended < 0.0 and not _puts

## They are laying down what they had in their hand.
func puts_down() -> bool:
	return on and _puts

## How much of it is the hand in front of the chest already (or still), not the one down in the grass.
func shows(k: float) -> float:
	if _puts:
		return maxf(1.0 - _swift(c / float(PLAN[kind].down)), _w)
	return smoothstep(0.0, 1.0, k)

## 1 while they are at it, less when they straighten up again.
func goes_down() -> float:
	return 1.0 if _ended < 0.0 else 0.3

## Where its fist holds the bucket then, from the left shoulder (turned like the figure).
func holds(sack: bool) -> Vector3:
	var b := Basis(Vector3.UP, _yaw * 0.6)
	if sack:
		return b * (Vector3(0.050, -0.190, -0.255) if kind == "hand" else Vector3(-0.05, -0.26, -0.22))
	if kind == "hand":
		return b * Vector3(0.115, -0.205, -0.200)
	if _long() < 0.75:
		return b * Vector3(0.060, -0.240, -0.215)
	return b * Vector3(-0.130, -0.205, -0.320)

## The middle of the opening they drop it into (world).
func mouth() -> Vector3:
	var n := rig.container
	if n and n.is_visible_in_tree():
		var m := Gear.mouth_of(n)
		if arms.cont == n and not n.has_meta("open"):
			m += rig.global_basis.orthonormalized().x * 0.045      # (beside the handle)
		return m
	if is_instance_valid(cart):
		return cart.mouth()
	return rig.global_transform.orthonormalized() * Vector3(0.24, 0.42, 0.14)

## What they have with them for the snails: "hand", "sack", "front" (the bag on the chest), "back", "cart" (it hangs
## in front of the handcart they pull) or "" (nothing).
func _with() -> String:
	var n := rig.container
	if n == null or not n.is_visible_in_tree():
		return "cart" if is_instance_valid(cart) else ""
	if n.get_parent() == rig.back_slot:
		return "front" if rig.carry_front else "back"
	return "sack" if n.has_meta("open") else "hand"

## The bare hand: [the glove (world), how much of it is this, where the elbow points]. Its fingers are told as well.
func hand(s: Vector3) -> Array:
	var h := arms.hands[1] as FpHand
	var p: Dictionary = PLAN[kind]
	var root := rig.global_transform.orthonormalized()
	var yb := root.basis * Basis(Vector3.UP, _yaw)
	var own := _own()
	# round it from above, the fingers a little ahead of the wrist
	var spot := _shell_at()
	var f := (spot - s).normalized().lerp(yb * Vector3(-0.10, -0.90, -0.42), 0.55)
	var grip := ArmRig.glove(f, yb * Vector3(0.10, 0.52, -0.85), Vector3.ZERO)
	var start := root * _hand
	var k := _swift(c / float(p.down))
	var at := _bow(start * own, spot + Vector3(0, 0.17, 0) + (start * own - spot) * 0.16, spot, k)
	var b := start.basis.orthonormalized().slerp(grip.basis.orthonormalized(), _swift(c / (float(p.down) * 0.85)))
	var pole := yb * Vector3(0.80, 0.25, 0.60)
	# it holds on with its foot: a little tug
	at += Vector3(0, 0.022 * smoothstep(float(p.up) - 0.045, float(p.up), c), 0)
	var u := _swift((c - float(p.up)) / (float(p.over) - float(p.up)))
	if u > 0.0:
		var m := mouth()
		var q: Vector3
		var over: Transform3D
		match _with():
			"back":
				var tb := (root.basis * (_now[1] as Transform3D).basis).orthonormalized()
				q = m.lerp(s + tb * Vector3(-0.05, 0.20, 0.10), 0.55)
				over = ArmRig.glove(tb * Vector3(-0.20, 0.10, 1.0), tb * Vector3(0.10, 1.0, -0.10), Vector3.ZERO)
				pole = pole.lerp(tb * Vector3(0.55, 0.45, -0.75), u)
			"cart":
				# back past the hip, as far as the arm goes: from there it drops in
				var tb := (root.basis * (_now[1] as Transform3D).basis).orthonormalized()
				q = s + (m + Vector3(0, 0.10, 0) - s).limit_length(0.47)
				over = ArmRig.glove((q - s).normalized() + Vector3(0, -0.35, 0), tb * Vector3(0.75, 0.65, 0.0), Vector3.ZERO)
				pole = pole.lerp(tb * Vector3(0.90, 0.35, -0.30), u)
			"":
				q = m
				over = ArmRig.glove(yb * Vector3(-0.2, -0.8, 0.5), yb * Vector3(0.8, 0.0, 0.3), Vector3.ZERO)
			_:
				q = m + Vector3(0, 0.052, 0)
				if rig.carry_front:
					over = ArmRig.glove(yb * Vector3(-0.62, -0.72, 0.22), yb * Vector3(0.45, 0.10, -0.85), Vector3.ZERO)
				else:
					over = ArmRig.glove(yb * Vector3(-0.34, -0.92, -0.12), yb * Vector3(0.74, -0.12, -0.60), Vector3.ZERO)
				pole = pole.lerp(yb * Vector3(0.95, -0.20, 0.40), u)
		var by := at.lerp(q, 0.5) + Vector3(0, 0.12, 0)
		if _with() == "cart":
			by = s + yb * Vector3(0.30, -0.30, -0.08)          # (round the body, not through it)
		at = _bow(at, by, q, u)
		b = b.slerp(over.basis.orthonormalized(), u)
	# and the fingers
	h.quick = 26.0
	if c < 0.04 or _w > 0.25:
		h.pose("rest")
	elif c < float(p.down) * 0.93:
		h.pose("wide")
	elif c < float(p.let):
		h.pose("claw", false, "wide", 0.28)
	else:
		h.pose("wide", false, "loose", 0.4)
	b = b.scaled(Vector3.ONE * ArmRig.SIZE)
	return [Transform3D(b, at - b * own), 1.0 - _w, pole]

## Where in the hand the shell sits.
func _own() -> Vector3:
	return FpPoses.BALL + Vector3(0, -0.006, 0)

## The middle of the shell they reach for (world), or of a thing on the ground there.
func _shell_at() -> Vector3:
	if not _catch.is_empty():
		var q: Caught = _catch[0]
		if q.fall < 0.0:
			return q.x.origin + Vector3(0, SHELL * 0.45, 0) + (to - _goal)
	return to + Vector3(0, SHELL * 0.5, 0)

## The tool: {g: where the fist is (world), dir: which way it points from there, pole: where the elbow goes, roll,
## shut: its jaws, slide: so far up the handle they hold it, k: how much of it is this}.
func tool(s: Vector3) -> Dictionary:
	var root := rig.global_transform.orthonormalized()
	var yb := root.basis * Basis(Vector3.UP, _yaw)
	var was := root * _hand
	var tip: Vector3 = arms.tool.get_meta("tip")
	var p := _tip_at(root, yb, was * tip)
	_tip = p
	var plan: Dictionary = PLAN[kind]
	var over := _swift((c - float(plan.up)) / (float(plan.over) - float(plan.up))) if kind != "roll" else 0.0
	var worn := _with()
	var turn := over if worn == "back" or worn == "cart" else 0.0
	var out := yb * Vector3(0.75, 0.40, 0.55)
	var low := -tip.y * arms.tool.scale.x
	var end := p + Vector3(0, low, 0)
	var g := _fist(s, end, _long(), out)
	var pole := out - yb * Vector3(0, 0.55, 0)
	over = maxf(over, smoothstep(_long() + 0.34, _long() + 0.20, end.distance_to(s))) if turn <= 0.0 else 0.0
	var up_it := 0.0                       # so far up the handle the fist has slipped
	if over > 0.0:
		# its end is near, or the bucket is held out on the left: the fist in front of the right side of the chest
		var before := s + yb * Vector3(0.04 + 0.09 * smoothstep(0.55, 0.85, _long()), -0.13 + 0.12 * smoothstep(0.55, 0.85, _long()), -0.25)
		if rig.carry_front:
			# the bag on the chest is nearer than the handle is long
			up_it = maxf(0.0, _long() - before.distance_to(end)) * _swift((c - float(plan.up)) / (float(plan.over) - float(plan.up))) if kind != "roll" else 0.0
		g = end + (g - end).normalized().slerp((before - end).normalized(), over) * (_long() - up_it)
		var far := g - s
		if far.length() > 0.385:
			g = s + far.normalized() * 0.385
		pole = pole.lerp(yb * Vector3(0.85, -0.40, 0.35), over)
	var dir := (end - g).normalized()
	turn *= 1.0 - smoothstep(0.0, 0.65, _w)
	if turn > 0.0 and worn == "cart":
		# round on the right, low, and back over the bucket on the handcart
		var tb := (root.basis * (_now[1] as Transform3D).basis).orthonormalized()
		var there := s + tb * Vector3(0.13, -0.17, -0.16)
		var m := mouth() + Vector3(0, 0.06 if kind != "empty" else 0.16, 0)
		var wide := yb * Vector3(0.97, 0.10, 0.10).normalized()
		dir = dir.slerp(wide, turn).slerp(wide.slerp((m - there).normalized(), turn), turn).normalized()
		g = _bow(g, s + yb * Vector3(0.24, -0.16, -0.22), there, turn)
		up_it = maxf(0.0, _long() - there.distance_to(m)) * smoothstep(0.3, 0.9, turn)
		pole = pole.lerp(tb * Vector3(0.80, -0.30, -0.20), turn)
	elif turn > 0.0:
		# up on the right and over the shoulder, down into the basket on the back
		var tb := (root.basis * (_now[1] as Transform3D).basis).orthonormalized()
		var there := s + tb * Vector3(0.11, 0.27, -0.22)
		var m := mouth() + Vector3(0, 0.0 if kind != "empty" else 0.11, 0)      # (the cage is wider than any basket)
		var high := tb * Vector3(0.50, 0.80, -0.25).normalized()
		dir = dir.slerp(high, turn).slerp(high.slerp((m - there).normalized(), turn), turn).normalized()
		g = _bow(g, s + tb * Vector3(0.20, 0.12, -0.28), there, turn)
		up_it = maxf(0.0, _long() - there.distance_to(m)) * smoothstep(0.3, 0.9, turn)
		pole = pole.lerp(tb * Vector3(0.75, 0.10, -0.55), turn)
	var k := _swift(c / minf(0.16, float(PLAN[kind].down)))
	if k < 1.0:
		g = was.origin.lerp(g, k)
		dir = (-was.basis.z.normalized()).slerp(dir, k).normalized()
	return {"g": g, "dir": dir, "pole": pole, "roll": _rolled(), "shut": _shut(), "slide": up_it, "k": 1.0 - (smoothstep(0.35, 1.0, _w) if worn == "back" or worn == "cart" else _w)}

## The fist with a tool of that length whose end is to be at p: near enough to the shoulder, the elbow out to that side.
static func _fist(s: Vector3, p: Vector3, l: float, out: Vector3) -> Vector3:
	var d := maxf(0.05, p.distance_to(s))
	var u := (p - s) / d
	var a := clampf(d - l, 0.30, 0.365)
	var co := clampf((a * a + d * d - l * l) / (2.0 * a * d), -1.0, 1.0)
	var v := (out - u * out.dot(u)).normalized()
	return s + (u * co + v * sqrt(1.0 - co * co)) * a

## Where the end of the tool is now (world); `was`: where it was when they began.
func _tip_at(root: Transform3D, yb: Basis, was: Vector3) -> Vector3:
	var p: Dictionary = PLAN[kind]
	var up := Vector3.UP
	var ahead := yb * Vector3.FORWARD
	var right := yb.x
	var spot := to
	var m := mouth()
	# (their fist is over the middle of the bucket, their chest is behind the bag)
	var before := float({"hand": 1.0, "front": 0.65}.get(_with(), 0.0))
	var far := _with() in ["back", "cart"]             # (tool() takes it there)
	var u := _swift((c - float(p.up)) / (float(p.over) - float(p.up))) if not far else 0.0
	match kind:
		"pinch":
			spot = _shell_at() + up * 0.012
			var at := _bow(was, spot + up * 0.24 + (was - spot) * 0.10, spot, _swift(c / float(p.down)))
			at += up * 0.03 * smoothstep(float(p.up) - 0.045, float(p.up), c)
			return _bow(at, at.lerp(m, 0.5) + up * 0.30, m + up * 0.045, u) if u > 0.0 else at
		"scoop":
			var near := spot - ahead * 0.17 + up * 0.035
			var under := spot + ahead * 0.05 + up * 0.035
			var at := _bow(was, near + up * 0.22, near, _swift(c / float(p.down))).lerp(under, _swift((c - 0.15) / 0.19))
			if u <= 0.0:
				return at
			var o := m + ahead * 0.04 * before + up * (0.10 - 0.035 * _swift((c - 0.55) / 0.10) + 0.012 * absf(sin((c - 0.55) * 34.0)) * smoothstep(0.63, 0.67, c))
			return _bow(at, at.lerp(o, 0.5) + up * 0.26, o, u)
		"rake":
			var h := _rake_h()
			var near := spot - ahead * 0.34
			var at := near.lerp(spot + ahead * 0.30, h) + up * (0.012 + 0.10 * sin(clampf((c - 0.44) / 0.10, 0.0, 1.0) * PI))
			at = _on_grass(at)
			if c < float(p.down):
				at = _bow(was, at + up * 0.26, at, _swift(c / float(p.down)))
			var fl := _swift((c - 0.70) / 0.15) if not far else 0.0
			return at.lerp(m + ahead * 0.17 * before + up * 0.05, fl) + up * 0.12 * sin(PI * fl)
		"net":
			var side := _net_side()
			var at := _on_grass(spot) + right * 0.88 * side + up * (0.05 + 0.34 * side * side * (1.0 if side > 0.0 else 0.45)) - ahead * 0.34 * side * side
			if c < float(p.down):
				at = _bow(was, at + up * 0.12, at, _swift(c / float(p.down)))
			if u <= 0.0:
				return at
			return _bow(at, at.lerp(m, 0.5) + up * 0.30, m + ahead * 0.17 * before + up * (0.10 + 0.02 * sin((c - 0.76) * 42.0) * smoothstep(0.80, 0.86, c)), u)
		"roll", "empty":
			var h := sin(maxf(0.0, c - 0.16) * 6.4) if kind == "roll" else 0.0
			var flat := root.origin + yb * Vector3(0.05, 0, -(0.40 + 0.80 * _long() + 0.17 * h))
			var at := _on_grass(flat)
			if kind == "roll":
				_spin = -((at - root.origin).dot(ahead) + _rolled_on) / Gear.CAGE_R
				if c < float(p.down):
					at = _bow(was, at + up * 0.10, at, _swift(c / float(p.down)))
				return at
			if far:
				return was
			u = _swift(c / 0.30)
			return _bow(was, was.lerp(m, 0.5) + up * 0.25, m + ahead * 0.19 * before + up * (0.26 - 0.18 * before + 0.018 * sin((c - 0.28) * 38.0) * smoothstep(0.28, 0.34, c) * (1.0 - smoothstep(0.62, 0.74, c))), u)
	return spot

var _rolled_on := 0.0                  # how far they have walked behind it

func _on_grass(p: Vector3) -> Vector3:
	var g := _on_ground(p)
	return Vector3(p.x, maxf(p.y, g.y) if absf(p.y - g.y) > 0.6 else g.y + (p.y - to.y), p.z)

## How far out the rake is: 1 = beyond the farthest snail, 0 = at their feet. Two pulls.
func _rake_h() -> float:
	if c < 0.18:
		return 1.0
	if c < 0.44:
		return lerpf(1.0, 0.36, smoothstep(0.18, 0.44, c))
	if c < 0.54:
		return lerpf(0.36, 0.62, smoothstep(0.44, 0.54, c))
	return lerpf(0.62, 0.0, smoothstep(0.54, 0.80, c))

## 1 = the net is out on the right .. -1 = over on the left.
func _net_side() -> float:
	return 1.0 - 1.85 * _swift((c - 0.18) / 0.34)

func _rolled() -> float:
	match kind:
		"scoop":
			return -2.2 * _swift((c - 0.55) / 0.10) * (1.0 - _w)
		"net":
			return (-PI * 0.5 * _swift(c / 0.18) + 0.8 * _swift((c - 0.50) / 0.16) - 1.7 * _swift((c - 0.74) / 0.15)) * (1.0 - _w)
	return 0.0

## How far the tongs or the jaws are shut.
func _shut() -> float:
	if kind != "pinch":
		return 0.0
	var p: Dictionary = PLAN[kind]
	if c < float(p.down) * 0.94:
		return 0.0
	if c < float(p.let):
		return 0.62 * smoothstep(float(p.down) * 0.94, float(p.down) + 0.05, c)
	return 0.0

## How far the wire cage has turned, and how many are in it.
func cage() -> Array:
	return [_spin, _catch.size() if kind != "empty" else int(ceil(_catch.size() * (1.0 - clampf((c - 0.30) / 0.30, 0.0, 1.0))))]

# --- and the snails --------------------------------------------------------------------------------------

## When the hands are where they are: what is in them goes along, and drops in.
func carry(dt: float) -> void:
	if _catch.is_empty():
		return
	var h := arms.hands[1] as Node3D
	var p: Dictionary = PLAN[kind]
	var i := 0
	for q: Caught in _catch.duplicate():
		if arms.gold and _ended >= 0.0 and q.fall < 0.0:
			_free(q)                               # (from now on it lies on the palm)
			continue
		var b := q.n.get_node("Body") as GeometryInstance3D
		b.set_instance_shader_parameter("retract", 1.0 if q.k > 0.0 or q.fall >= 0.0 else clampf(_since * 7.0, 0.0, 1.0))
		if q.fall >= 0.0:
			q.fall += dt
			var u := clampf(q.fall / q.long, 0.0, 1.0)
			var m := mouth() - Vector3(0, 0.05, 0)
			var at := q.from.lerp(m, u)
			at.y = lerpf(q.from.y, m.y, u * u)
			q.n.global_position = at - q.n.global_basis * q.mid
			if u >= 1.0:
				if arms.cont:
					arms._hang.push(Vector3(randf_range(-0.14, 0.14), 0, randf_range(-0.14, 0.14)))
				_free(q)
			i += 1
			continue
		if not on:
			_free(q)
			continue
		var s0 := q.x.basis.get_scale().x
		var s1 := SHELL if kind == "hand" or kind == "pinch" else SHELL * 0.86
		var taken := _taken(q, i)
		q.k = move_toward(q.k, 1.0 if taken else 0.0, dt / 0.07)
		var near := smoothstep(float(p.down) * 0.35, float(p.down), c) if kind == "hand" or kind == "pinch" else 0.0
		var size := lerpf(lerpf(s0, minf(s0, s1 * 1.05), near), minf(s0, s1), smoothstep(0.0, 1.0, q.k))
		var x := Transform3D(q.x.basis.orthonormalized().scaled(Vector3.ONE * size), q.x.origin)
		if q.k > 0.0:
			var held := _held(h, q)
			var k := smoothstep(0.0, 1.0, q.k)
			var mid := (x * q.mid).lerp(held[0], k)
			var r := x.basis.orthonormalized().slerp(held[1], k).scaled(Vector3.ONE * size)
			x = Transform3D(r, mid - r * q.mid)
		q.n.global_transform = x
		q.n.visible = kind != "roll" or q.k < 0.98
		if (_ended < 0.0 and c >= _let() + 0.012 * i) or (_ended >= 0.0 and kind != "roll"):
			q.n.visible = true
			q.fall = 0.0
			q.from = x * q.mid
			q.long = maxf(FALL, 0.42 * q.from.distance_to(mouth()))
		i += 1

## When it drops in. (What is raked up is dragged over the edge of the bucket; to one behind them it has to be carried.)
func _let() -> float:
	return 0.885 if kind == "rake" and _with() in ["back", "cart"] else float(PLAN[kind].let)

## Is this one in the hand (the scoop, the net ...) by now?
func _taken(q: Caught, i: int) -> bool:
	var p: Dictionary = PLAN[kind]
	match kind:
		"hand", "pinch":
			return c >= float(p.down) + 0.015
		"scoop":
			return c >= 0.20 + 0.012 * i
		"rake":
			# when the tines come by
			var a := (q.x.origin - to).dot(rig.global_basis.orthonormalized() * _way)
			return c >= 0.20 and lerpf(-0.34, 0.30, _rake_h()) <= clampf(a, -0.30, 0.26)
		"net":
			var a := (q.x.origin - to).dot((rig.global_basis.orthonormalized() * Basis(Vector3.UP, _yaw)).x)
			return c >= 0.20 and _net_side() <= clampf(a / 0.88, -0.80, 0.90)
		"roll":
			return true
		"empty":
			return true
	return true

## Where it lies in there: [the middle of its shell (world), how it is turned].
func _held(h: Node3D, q: Caught) -> Array:
	if kind == "hand":
		return [h.global_transform * _own(), h.global_basis.orthonormalized() * q.turn]
	var g := arms.tool.global_transform
	var tip: Vector3 = arms.tool.get_meta("tip")
	var b := g.basis.orthonormalized()
	match kind:
		"scoop":
			return [g * (tip + Vector3(0, -0.018, 0) + q.slot), b * q.turn]
		"rake":
			# in front of the tines, on the ground
			return [g * (tip + Vector3(q.slot.x * 3.0, 0.012, 0.045 + q.slot.z * 0.6)), b * q.turn]
		"net":
			var n := arms.tool.get_meta("net") as MeshInstance3D
			return [g * (Vector3(0, 0, -0.80) + Vector3(n.get_blend_shape_value(0), n.get_blend_shape_value(1), n.get_blend_shape_value(2)) * Gear.NET_BAG * 0.80 + q.slot), b * q.turn]
		"roll", "empty":
			return [g * (Gear.CAGE_AT + Vector3(q.slot.x * 3.0, -0.06, q.slot.z)), b * q.turn]
	return [g * (tip + Vector3(0, 0, 0.018)), b * q.turn]
