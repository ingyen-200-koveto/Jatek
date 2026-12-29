class_name ArmRig
extends SkeletonModifier3D
## What a character does with its arms, on top of the animations. The hands are garden gloves whose
## fingers close round things (fp_hand.gd). The left arm hangs down with the bucket: the handle runs
## through the fist, the bucket hangs plumb from it and swings as they walk. The right arm holds the
## tool the way a person holds a rake: the shaft in line with the thumb, its head just off the ground.
## Runs after the animation each frame, so what is held never lags behind the hand.

const SIZE := 1.02                     # the gloves on these short, sturdy arms
const BONES := [["upper_arm.L", "forearm.L", "hand.L"], ["upper_arm.R", "forearm.R", "hand.R"]]
const OUT := [-1.0, 1.0]               # which way is outwards (the character faces -Z)
const OVER := 0.72                     # so far along it is behind the shoulder, on its way onto the back (_sling)
const SNAIL_K := 0.080                 # the snail held up: its shell this wide (m), big enough to be seen
const SNAIL_AT := Vector3(0.012, -0.018, -0.088)   # where in the palm a picked snail sits (hand space)

var rig: Node3D                        # the character: faces -Z, stands at its origin
var fall: Fall                         # going down in the mud: then it says where the hands are
var _fk := 0.0                         # and how much of them is its
var hands: Array = [null, null]        # left and right glove
var action := ""                       # the animation being played ("pick", "wave" ...)
var action_t := 0.0                    # and for how long
var showing := false                   # holding up a picked snail to look at it
var pull: Node3D                       # the grip of a handcart to pull behind (or null)
var reading := false                   # both hands on grandpa's map, the gear put aside
var sheet: Node3D                      # the map itself (see CharRig.read_map)
var can: Node3D                        # the watering can (see CharRig.pour)
var can_t := -1.0                      # how long they have had it out (below 0: put away)
var gone := false                      # the container is not with them: a deer has it
var hooked := false                    # or it hangs from the handcart they pull
var counter: Array = []                # somebody behind a counter: where the two hands lie on it (in the rig's space)
var _cnt := [1.0, 1.0]
var sit := false                       # on a bench: the thighs level, the feet dangling (the rig is moved up to it)
var lounge := 0.0                      # or in an armchair: leaning back so far, the feet on the floor, the hands on its arms (counter)
var clap := 0.0                        # seconds of applause left
var clap_pace := 3.6                   # claps a second, and where in the clap they are
var _clap_k := 0.0
var _clap_t := 0.0
var _legs := [[-1, -1], [-1, -1]]
var _feet := [-1, -1]

# two of them together (pair.gd says what)
var task: Array = [null, null]         # per hand: [where the glove goes (world), its pose, where the elbow points (rig space), how much: 0..1]
var step: Array = [null, null]         # per foot: [where its sole goes (world), how much: 0..1]
var bars: Array = [null, null]         # per hand: a bar to hold (an oar, a handcar's beam): [where (world), which way it goes outwards, how the hand closes, where the elbow points (rig space), 0..1]
var bow := 0.0                         # bent forward at the waist, on top of the animation (radians)
var tug := Vector3.ZERO                # somebody pulls at the bucket in the left hand (world)
var came: Array = [null, null]         # per hand: [where the bucket in it comes from (world), 1 there .. 0 here]
var second: Node3D                     # somebody else's bucket, in the right hand
var give: Variant = null               # and it is held out: [where to (world), 0..1]
var tool_back := 0.0                   # 0..1: the tool is on the back, both hands are needed
var whole: Climb.Body                  # the whole body does something of its own (climb.gd): where all of it is (world)
var letting := false                   # and it is on its way back to the animation
var jumping := false                   # it is a jump (jump.gd): what is in the hands stays in them,
var fly := 0.0                         # and goes up with the arms so far (0..1)
var sling := false                     # both hands are needed for climbing: the container goes on the back too
var _sling := 0.0
var _hang2 := Swing.new()
var _face2 := 0.0

var cont: Node3D                       # the container in the left hand (or null)
var cont_scale := 0.7
var cont_bar := "wire"
var cont_yaw := PI / 2                 # the handle runs fore and aft
var cont_out := 0.115                  # how far beside the shoulder it is carried
var cont_full := 0.0
var cont_deep := 0.11                  # half its depth: how far off the back it hangs there
var tool: Node3D                       # the tool in the right hand (or null)
var tool_bar := "tool"
var tool_len := 0.5
var tool_sweeps := false
var tool_move := ""                    # how it is used: "pull" (scoop, rake), "swing" (net), "roll" (cage), or it picks one by one
var tool_low := 0.0                    # how far its working end hangs under its shaft
var _bag := Swing.new()                # the net's bag
var stoop := Stoop.new()               # they pick something up
var dip := 0.0                         # our own knees give so far (m), see Player._bend
var snail: Node3D                      # what is held up when `showing`
var gold := false                      # it is the golden one: on the bare palm, whatever tool there is

var _b := [[-1, -1, -1], [-1, -1, -1]]
var _spine := -1
var _head := -1
var _hips := -1
var _l1 := 0.2
var _l2 := 0.15
var _hold := [0.0, 0.0]                # 0..1 per hand: the arm follows the animation .. what it holds
var _show_k := 0.0
var _read_k := 0.0
var _off := [Vector3.ZERO, Vector3.ZERO]   # the held things' own place, eased
var _hang := Swing.new()               # how the bucket hangs from the fist
var _face := 0.0                       # the way the bucket's handle points, a little behind the body's turn
var _handle := 0.0                     # .. and how far it is turned out of it
var _fore_way := Vector3.DOWN          # from the left elbow to the fist (turned like the figure)

func setup(r: Node3D) -> void:
	rig = r
	var sk := get_skeleton()
	for i in 2:
		for j in 3:
			_b[i][j] = sk.find_bone(BONES[i][j])
		var h := FpHand.make_light(i == 0)
		h.size = SIZE
		h.quick = 14.0
		h.top_level = true
		rig.add_child(h)
		hands[i] = h
	_spine = sk.find_bone("spine")
	_head = sk.find_bone("head")
	_hips = sk.find_bone("hips")
	for i in 2:
		_legs[i][0] = sk.find_bone(["thigh.L", "thigh.R"][i])
		_legs[i][1] = sk.find_bone(["shin.L", "shin.R"][i])
		_feet[i] = sk.find_bone(["foot.L", "foot.R"][i])
	var u := sk.get_bone_global_rest(_b[0][0]).origin
	var f := sk.get_bone_global_rest(_b[0][1]).origin
	var w := sk.get_bone_global_rest(_b[0][2]).origin
	_l1 = u.distance_to(f)
	_l2 = f.distance_to(w)
	stoop.setup(self)

func set_action(n: String) -> void:
	if n != action:
		action = n
		action_t = 0.0

## Nothing in that hand, and nothing else for it to do.
func empty_hand(i: int) -> bool:
	if i == 0:
		return pull == null and (cont == null or not cont.visible)
	return tool == null and second == null and not showing and _show_k <= 0.0 and can_t < 0.0

## Forget where things were (after a jump to somewhere else).
func reset() -> void:
	_hang.reset()
	_hang2.reset()
	_bag.reset()
	_bag.limit = 2.4
	_bag.damp = 4.0

## What has just been put into the hands is held already.
func at_once() -> void:
	_hold = [1.0 if (cont and cont.visible) or pull else 0.0, 1.0 if tool else 0.0]

var own: OwnBody                       # it is our own body, seen from above by ourselves

func _process_modification_with_delta(dt: float) -> void:
	if rig == null or not rig.is_visible_in_tree():
		return
	_move(dt)
	stoop.carry(dt)
	if own and own.k > 0.0:
		own.pose(get_skeleton())

func _move(dt: float) -> void:
	action_t += dt
	for i in 2:
		if came[i] != null:
			came[i][1] = float(came[i][1]) - dt / Pair.HOME
			if float(came[i][1]) <= 0.0:
				came[i] = null
	_fk = fall.weight() if fall else 0.0
	if can_t >= 0.0:
		can_t += dt
		if can_t > FpGarden.POUR:
			can_t = -1.0
	if letting and whole:
		whole.k -= dt / 0.28
		for i in 2:
			if task[i] != null:
				task[i][3] = minf(float(task[i][3]), whole.k)
		if whole.k <= 0.0:
			whole = null
			letting = false
			task = [null, null]
	var sk := get_skeleton()
	var gx := sk.global_transform.orthonormalized()
	var rb := rig.global_basis.orthonormalized()
	if _fk < 1.0:
		_lean(sk, dt)
	if absf(bow - lounge) > 0.001 and _spine >= 0:
		var sp := sk.get_bone_global_pose(_spine)
		sk.set_bone_global_pose(_spine, Transform3D(Basis((gx.basis.inverse() * rb.x).normalized(), lounge - bow) * sp.basis, sp.origin))
	if (rig.nod > 0.001 or absf(rig.turn) > 0.001 or lounge > 0.0) and _fk <= 0.0:
		var hd := sk.get_bone_global_pose(_head)
		var way := gx.basis.inverse()
		hd.basis = Basis((way * rb.y).normalized(), rig.turn) * Basis((way * rb.x).normalized(), rig.nod - lounge) * hd.basis
		sk.set_bone_global_pose(_head, hd)
		rig.mouth_wide(hd)
	for i in 2:
		if step[i] != null and _fk <= 0.0:
			_leg(sk, gx, rb, i)
	if stoop.on and (whole or sit or _fk > 0.0):
		stoop.stop()
	if whole and _fk <= 0.0:
		_whole(sk)
	elif stoop.on:
		stoop.body(sk, dt)
	elif dip > 0.002 and _fk <= 0.0:
		_dip(sk)
	if sit:
		_sit(sk, gx.basis.inverse() * rb)
	clap = maxf(0.0, clap - dt)
	_clap_k = move_toward(_clap_k, 1.0 if clap > 0.0 and action != "wave" else 0.0, dt * 3.5)
	_hold[0] = move_toward(_hold[0], 1.0 if (cont and cont.visible) or pull else 0.0, dt * 4.0)
	_hold[1] = move_toward(_hold[1], 1.0 if tool and action != "wave" else 0.0, dt * 4.0)
	_show_k = move_toward(_show_k, 1.0 if showing and not stoop.holds_back() else 0.0, dt * 5.0)
	var was := _read_k
	_read_k = move_toward(_read_k, 1.0 if reading and sheet else 0.0, dt * 3.4)
	if (was > 0.4) != (_read_k > 0.4):
		for n: Node3D in [cont, tool]:
			if n:
				n.visible = _read_k <= 0.4 and not (n == cont and (gone or hooked))
	if counter.size() == 2:
		_at_counter(sk, gx, rb, dt)
		return
	if _clap_k > 0.0 and cont == null and tool == null:
		_applaud(sk, gx, rb, dt)
		return
	if sheet:
		sheet.visible = _read_k > 0.4
	if _read_k > 0.4:
		_read(sk, gx, rb)
		return
	var held := cont != null and cont.visible and not pull
	_sling = move_toward(_sling, 1.0 if sling and held else 0.0, dt * 2.6)
	(rig as CharRig).straps(_sling > OVER + 0.1)
	if bars[0] != null and not pull:
		_bar(sk, gx, rb, 0)
	elif held and _sling > OVER:
		_on_shoulder(sk, gx, rb)
	elif task[0] != null and not pull and not held:
		_do(sk, gx, rb, 0)
	elif pull:
		_pull(sk, gx, rb)
	else:
		_carry(sk, gx, rb, dt)
	var palm := gold and tool and (showing or _show_k > 0.0 or (stoop.on and stoop.kind == "hand"))
	if gold and not palm:
		gold = false
	var away := 1.0 if (task[1] != null or bars[1] != null or second or palm) and _fk <= 0.0 else 0.0
	tool_back = move_toward(tool_back, away, dt * 5.0)
	if away > 0.0 or (tool and tool_back > 0.45):
		if tool:
			tool.visible = _read_k <= 0.4
			_on_back(sk, gx)
		if second:
			_second(sk, gx, rb, dt)
		elif bars[1] != null:
			_bar(sk, gx, rb, 1)
		elif task[1] != null:
			_do(sk, gx, rb, 1)
		elif palm:
			_tool(sk, gx, rb, dt)
		else:
			(hands[1] as FpHand).pose("rest")
			_place(sk, gx, 1, Transform3D.IDENTITY, 0.0, Vector3.ZERO)
		return
	_tool(sk, gx, rb, dt)

# --- two together ---------------------------------------------------------------------------------

## A hand that has something of its own to do.
func _do(sk: Skeleton3D, gx: Transform3D, rb: Basis, i: int) -> void:
	var q: Array = task[i]
	(hands[i] as FpHand).pose(String(q[1]))
	var t: Transform3D = q[0]
	t.basis = t.basis.orthonormalized().scaled(Vector3.ONE * SIZE)
	_place(sk, gx, i, t, float(q[3]), (q[2] as Vector3) if whole else rb * (q[2] as Vector3))

## Bends a leg so that its sole stands on step[i].
func _leg(sk: Skeleton3D, gx: Transform3D, rb: Basis, i: int) -> void:
	var th: int = _legs[i][0]
	var sh: int = _legs[i][1]
	var ft: int = _feet[i]
	if th < 0 or sh < 0 or ft < 0:
		return
	var o := float(OUT[i])
	var hip := gx * sk.get_bone_global_pose(th).origin
	var foot := sk.get_bone_global_pose(ft)
	var to: Vector3 = (gx * foot.origin).lerp((step[i][0] as Vector3) + Vector3(0, Fall.ANKLE, 0), float(step[i][1]))
	var d := to - hip
	var l := clampf(d.length(), 0.07, Fall.THIGH + Fall.SHIN - 0.002)
	d = d.normalized()
	to = hip + d * l
	var c := clampf((Fall.THIGH * Fall.THIGH + l * l - Fall.SHIN * Fall.SHIN) / (2.0 * Fall.THIGH * l), -1.0, 1.0)
	var pole := rb * Vector3(o * 0.35, 0.25, -1.0)
	pole = (pole - d * pole.dot(d)).normalized()
	var knee := hip + (d * c + pole * sqrt(1.0 - c * c)) * Fall.THIGH
	_joint(sk, gx, th, sh, ft, knee, to)
	sk.set_bone_global_pose(ft, Transform3D(foot.basis, gx.affine_inverse() * to))

## The trunk, the legs and the boots where climb.gd has them.
func _whole(sk: Skeleton3D) -> void:
	var inv := rig.global_transform.orthonormalized().affine_inverse()
	var h := inv * whole.hips
	var w := inv * whole.waist
	var e := inv * whole.head
	var k := smoothstep(0.0, 1.0, whole.k)
	fall._put(sk, "hips", h.basis, h.origin, k)
	fall._put(sk, "spine", w.basis, w.origin, k)
	fall._put(sk, "head", e.basis, e.origin, k)
	for i in 2:
		_leg_to(sk, h, i, inv * (whole.ankle[i] as Vector3), inv.basis * (whole.knee[i] as Vector3), inv.basis * (whole.foot[i] as Basis), k)

## A leg from those hips to that ankle, its knee out towards `pole`, the boot turned like that (the character's own space).
func _leg_to(sk: Skeleton3D, hips: Transform3D, i: int, ankle: Vector3, pole: Vector3, boot: Basis, k: float) -> void:
	var hip := hips * Vector3(float(OUT[i]) * Fall.LEG_X, 0, 0)
	var d := ankle - hip
	var l := clampf(d.length(), 0.07, Fall.THIGH + Fall.SHIN - 0.0015)
	d = d.normalized()
	var c := clampf((Fall.THIGH * Fall.THIGH + l * l - Fall.SHIN * Fall.SHIN) / (2.0 * Fall.THIGH * l), -1.0, 1.0)
	pole = (pole - d * pole.dot(d)).normalized()
	var knee := hip + (d * c + pole * sqrt(1.0 - c * c)) * Fall.THIGH
	var a := hip + d * l
	var s := ".L" if i == 0 else ".R"
	fall._put(sk, "thigh" + s, Fall._limb(hip, knee, pole), hip, k)
	fall._put(sk, "shin" + s, Fall._limb(knee, a, pole), knee, k)
	fall._put(sk, "foot" + s, boot, a, k)

## The trunk in its three pieces, the ankles, which way the knees point and the boots, as Stoop has them (the
## character's own space).
func stands(sk: Skeleton3D, trunk: Array, ankles: Array, knees: Array, boots: Array) -> void:
	for i in 3:
		var t: Transform3D = trunk[i]
		fall._put(sk, ["hips", "spine", "head"][i], t.basis, t.origin, 1.0)
	for i in 2:
		_leg_to(sk, trunk[0], i, ankles[i], knees[i], boots[i], 1.0)

## Our own knees give when our eyes go down to something (see Lean); the boots stay where they are.
func _dip(sk: Skeleton3D) -> void:
	var trunk := [stoop.bone(sk, "hips"), stoop.bone(sk, "spine"), stoop.bone(sk, "head")]
	var soles := [stoop.bone(sk, "foot.L"), stoop.bone(sk, "foot.R")]
	for i in 3:
		trunk[i].origin.y -= dip
	stands(sk, trunk, [soles[0].origin, soles[1].origin], [Vector3(-0.25, 0.15, -1.0), Vector3(0.25, 0.15, -1.0)], [soles[0].basis, soles[1].basis])

## Closes a hand round a bar and lets the arm follow.
func _bar(sk: Skeleton3D, gx: Transform3D, rb: Basis, i: int) -> void:
	var q: Array = bars[i]
	var h := hands[i] as FpHand
	var how := String(q[2])
	h.pose(how)
	var s := _shoulder(sk, gx, i)
	var pole := rb * (q[3] as Vector3)
	var e := s + rb * Vector3(0.05 * float(OUT[i]), -0.2, 0.05)
	for n in 3:
		h.hold(q[0], q[1], e, how)
		e = _elbow(s, h.global_position, pole)
	h.hold(q[0], q[1], e, how)
	_place(sk, gx, i, h.global_transform, float(q[4]), pole)

## The glove for a hand with its fingers that way and its back that way (world), the wrist at `at`.
static func glove(fingers: Vector3, back: Vector3, at: Vector3) -> Transform3D:
	return _facing(fingers, back, at)

## From the character's own space, standing straight, to where its trunk is now (world).
func _trunk(sk: Skeleton3D, gx: Transform3D) -> Transform3D:
	return gx * sk.get_bone_global_pose(_spine) * sk.get_bone_global_rest(_spine).affine_inverse() * _to_rig(gx)

func _to_rig(gx: Transform3D) -> Transform3D:
	return gx.affine_inverse() * rig.global_transform.orthonormalized()

## Where the left hand lets go of a container that goes on the back: behind the shoulder, the elbow up.
func _behind(s: Vector3, rb: Basis) -> Vector3:
	return s + rb * Vector3(-0.055, 0.170, 0.215)

## On the back: the handle over the shoulder strap, the bottom against the back. It leans on it when they bend forwards.
func _on_shoulder(sk: Skeleton3D, gx: Transform3D, rb: Basis) -> void:
	var k := smoothstep(OVER, 1.0, _sling)
	var x := _trunk(sk, gx)
	var hang := float(cont.get_meta("grip", 0.4)) * cont_scale
	var b := x.basis.orthonormalized()
	var y := Vector3.UP
	var off := y.dot(b.z)
	if off > 0.0:
		y = (y - b.z * off).normalized()
	y = y.lerp(b.y, 0.35).normalized()
	var ax := (b.x - y * b.x.dot(y)).normalized()
	var on := Transform3D(Basis(ax, y, ax.cross(y)).scaled(Vector3.ONE * cont_scale), x * Vector3(0.0, 0.76 - 0.6 * fall.pack, 0.243 + fall.pack + cont_deep + (0.03 if tool and tool_back > 0.5 else 0.0)) - y * hang)
	var s := _shoulder(sk, gx, 0)
	var g := _behind(s, b)
	var from := Transform3D(Basis(b.x, Vector3.UP, b.x.cross(Vector3.UP)).orthonormalized().scaled(Vector3.ONE * cont_scale), g - Vector3(0, hang, 0))
	cont.global_transform = from.interpolate_with(on, k)
	(rig as CharRig).pull_straps(x, gx * sk.get_bone_global_pose(_hips) * sk.get_bone_global_rest(_hips).affine_inverse() * _to_rig(gx), cont.global_transform * Vector3(0, float(cont.get_meta("grip", 0.4)), 0), cont.global_basis.x.normalized())
	# and the hand comes back from there to what it has to do
	var h := hands[0] as FpHand
	var pole := b * Vector3(-0.9, 0.5, -0.35)
	h.pose(cont_bar if k < 0.35 else (String(task[0][1]) if task[0] != null else "rest"))
	var to := _free_hand(sk, gx, 0)
	if task[0] != null:
		var t: Transform3D = task[0][0]
		t.basis = t.basis.orthonormalized().scaled(Vector3.ONE * SIZE)
		var tk := smoothstep(0.0, 1.0, float(task[0][3]))
		to = to.interpolate_with(t, tk)
		pole = pole.lerp((task[0][2] as Vector3) if whole else rb * (task[0][2] as Vector3), k * tk)
	h.hold(g, (-b.x if cont_bar != "neck" else Vector3.DOWN), _elbow(s, g, pole), cont_bar)
	_place(sk, gx, 0, h.global_transform.interpolate_with(to, k), 1.0 if k < 1.0 or task[0] != null else 0.0, pole)

## The tool slung across the back.
func _on_back(sk: Skeleton3D, gx: Transform3D) -> void:
	var k := smoothstep(0.0, 1.0, tool_back)
	var bend := _trunk(sk, gx)
	var u := Vector3(0.42, 0.90, 0.0).normalized()
	var on := Transform3D(Basis(Vector3.BACK.cross(-u).normalized(), Vector3.BACK, -u), Vector3(-0.16, 0.44, 0.275 + 0.03 * (1.0 - k)))
	var t := bend * on
	tool.global_transform = Transform3D(t.basis.orthonormalized().scaled(tool.scale), t.origin)

## Somebody else's bucket: it hangs from the right fist the way our own does from the left one.
func _second(sk: Skeleton3D, gx: Transform3D, rb: Basis, dt: float) -> void:
	var h := hands[1] as FpHand
	h.pose(cont_bar)
	var s := _shoulder(sk, gx, 1)
	var hang := float(second.get_meta("grip", 0.4)) * cont_scale
	var arm := rb.inverse() * (gx * sk.get_bone_global_pose(_b[1][2]).origin - s)
	var sack := cont_bar == "neck"
	var g := s + rb * (Vector3(cont_out, -0.405, clampf(arm.z * 0.42, -0.09, 0.09) - 0.012) if not sack else _held_up(1.0, arm.z))
	var floor_y := rig.global_position.y + 0.006
	g.y = maxf(g.y, floor_y + hang)
	g = _coming(1, g)
	if give != null:
		g = g.lerp(give[0], float(give[1]))
	var t := _swing(g, hang, rb, dt, floor_y if came[1] == null else -INF, true)
	_fist(sk, gx, rb, 1, g, t, hang, second, rb * (Vector3(0.45, 0.0, 1.0) if not sack else Vector3(0.55, -0.75, 0.8)))

## On its way from another hand into this one.
func _coming(i: int, g: Vector3) -> Vector3:
	if came[i] == null:
		return g
	var k := smoothstep(0.0, 1.0, float(came[i][1]))
	return g.lerp(came[i][0], k) + Vector3(0, 0.05 * sin(k * PI), 0)

## Closes fist i round the handle at g and hangs the container from it.
func _fist(sk: Skeleton3D, gx: Transform3D, rb: Basis, i: int, g: Vector3, t: Transform3D, hang: float, what: Node3D, pole: Vector3) -> void:
	var h := hands[i] as FpHand
	var s := _shoulder(sk, gx, i)
	var axis := -t.basis.x.normalized() if cont_bar != "neck" else -t.basis.y.normalized()
	var e := s + rb * Vector3(0.04 * float(OUT[i]), -0.2, 0.05)
	for n in 3:
		h.hold(g, axis, e, cont_bar)
		var far := h.global_position.distance_to(s) - (_l1 + _l2 - 0.004)
		if far > 0.0:
			g += (s - h.global_position).normalized() * far
		e = _elbow(s, h.global_position, pole)
	h.hold(g, axis, e, cont_bar)
	t.origin = g - t.basis.y.normalized() * hang
	what.global_transform = t
	_place(sk, gx, i, h.global_transform, 1.0, pole)

# --- the body ------------------------------------------------------------------------------------

## A full bucket pulls the shoulder down: the body leans the other way.
func _lean(sk: Skeleton3D, _dt: float) -> void:
	if _spine < 0:
		return
	var q := sk.get_bone_pose_rotation(_spine)
	var side: float = (0.03 + 0.05 * cont_full) * float(_hold[0]) if cont and not pull else 0.0
	sk.set_bone_pose_rotation(_spine, q * Quaternion(Vector3.BACK, side))

## The thighs level, the shins hanging, swinging a little: these legs do not reach the ground from a bench. (From a low
## armchair they do: the knees a little lower than the hips, the shins upright.) `way`: from the rig's axes to the
## skeleton's, which looks the other way.
func _sit(sk: Skeleton3D, way: Basis) -> void:
	for i in 2:
		var o := float(OUT[i])
		var th: int = _legs[i][0]
		var sh: int = _legs[i][1]
		if th < 0 or sh < 0:
			return
		var rt := sk.get_bone_global_rest(th)
		var rs := sk.get_bone_global_rest(sh)
		var at := sk.get_bone_global_pose(th).origin
		var turn := way * Basis(Vector3.UP, -o * 0.16) * Basis(Vector3.RIGHT, 1.07 if lounge > 0.0 else 1.38) * way.inverse()
		sk.set_bone_global_pose(th, Transform3D(turn * rt.basis, at))
		var knee := at + turn * (rs.origin - rt.origin)
		var swing := 0.10 * sin(Time.get_ticks_msec() * 0.0011 * (1.0 + 0.2 * i) + float(get_instance_id() % 97) + i * 1.9)
		sk.set_bone_global_pose(sh, Transform3D(way * Basis(Vector3.UP, -o * 0.10) * Basis(Vector3.RIGHT, 0.0 if lounge > 0.0 else 0.10 + swing) * way.inverse() * rs.basis, knee))

# --- arms ----------------------------------------------------------------------------------------

func _shoulder(sk: Skeleton3D, gx: Transform3D, i: int) -> Vector3:
	return gx * sk.get_bone_global_pose(_b[i][0]).origin

## Where the elbow goes for a wrist at w: out of the way, towards `pole`.
func _elbow(s: Vector3, w: Vector3, pole: Vector3) -> Vector3:
	var d := w - s
	var l := clampf(d.length(), absf(_l1 - _l2) + 0.01, _l1 + _l2 - 0.001)
	d = d.normalized()
	var c := clampf((_l1 * _l1 + l * l - _l2 * _l2) / (2.0 * _l1 * l), -1.0, 1.0)
	var p := (pole - d * pole.dot(d)).normalized()
	return s + (d * c + p * sqrt(1.0 - c * c)) * _l1

## Turns the arm's bones so the wrist sits at w with the elbow at e (world space).
func _bend(sk: Skeleton3D, gx: Transform3D, i: int, e: Vector3, w: Vector3) -> void:
	_joint(sk, gx, _b[i][0], _b[i][1], _b[i][2], e, w)

## Three bones in a row, u, f and h: the second one starts at e, the third at w (world space).
func _joint(sk: Skeleton3D, gx: Transform3D, u: int, f: int, h: int, e: Vector3, w: Vector3) -> void:
	var inv := gx.affine_inverse()
	var pu := sk.get_bone_global_pose(u)
	var pf := sk.get_bone_global_pose(f)
	var ph := sk.get_bone_global_pose(h)
	var el := inv * e
	var wr := inv * w
	var bu := Basis(Quaternion((pf.origin - pu.origin).normalized(), (el - pu.origin).normalized())) * pu.basis
	sk.set_bone_global_pose(u, Transform3D(bu, pu.origin))
	var bf := Basis(Quaternion((ph.origin - pf.origin).normalized(), (wr - el).normalized())) * pf.basis
	sk.set_bone_global_pose(f, Transform3D(bf, el))
	sk.set_bone_global_pose(h, Transform3D(bf * pf.basis.inverse() * ph.basis, wr))

## The empty hand at the end of an animated arm: fingers along the forearm, thumb ahead, the palm
## towards the thigh; turned to face forward for a wave.
func _free_hand(sk: Skeleton3D, gx: Transform3D, i: int) -> Transform3D:
	var hp := gx * sk.get_bone_global_pose(_b[i][2])
	var f := hp.basis.y.normalized()
	var out: Vector3 = hp.basis.x.normalized() * -float(OUT[i])
	var ahead := -hp.basis.z.normalized()
	var turn := 0.5
	if action == "wave" and i == 1:
		turn = lerpf(0.5, -PI / 2, smoothstep(0.0, 0.25, action_t) * (1.0 - smoothstep(1.25, 1.6, action_t)))
	var back: Vector3 = out * cos(turn) + ahead * sin(turn)
	return _facing(f, back, hp.origin)

static func _facing(fingers: Vector3, back: Vector3, at: Vector3) -> Transform3D:
	var z := -fingers.normalized()
	var y := (back - z * back.dot(z)).normalized()
	return Transform3D(Basis(y.cross(z), y, z).scaled(Vector3.ONE * SIZE), at)

## Puts hand i at t (blended from where the animation has it) and bends the arm to it.
func _place(sk: Skeleton3D, gx: Transform3D, i: int, t: Transform3D, k: float, pole: Vector3) -> void:
	var h := hands[i] as FpHand
	var s := _shoulder(sk, gx, i)
	if k < 0.999:
		t = _free_hand(sk, gx, i).interpolate_with(t, smoothstep(0.0, 1.0, k))
	var over := t.origin.distance_to(s) - (_l1 + _l2 - 0.002)
	if over > 0.0:
		t.origin += (s - t.origin).normalized() * over
	var e := gx * sk.get_bone_global_pose(_b[i][1]).origin
	if k > 0.001:
		var pe := (e - s).lerp(pole, k)
		e = _elbow(s, t.origin, pe)
		_bend(sk, gx, i, e, t.origin)
	h.global_transform = t
	h.aim(e)
	h.settle()

# --- the left hand: a bucket, a basket, a sack ---------------------------------------------------

func _carry(sk: Skeleton3D, gx: Transform3D, rb: Basis, dt: float) -> void:
	var h := hands[0] as FpHand
	var k: float = _hold[0]
	if cont == null or not cont.visible or k <= 0.0:
		_hang.reset()
		if _fk > 0.0:
			_flung(sk, gx, rb, 0)
			return
		h.pose("rest")
		_place(sk, gx, 0, Transform3D.IDENTITY, 0.0, Vector3.ZERO)
		return
	h.pose(cont_bar)
	var s := _shoulder(sk, gx, 0)
	var hang := float(cont.get_meta("grip", 0.4)) * cont_scale
	# the arm hangs nearly straight; with a weight in the hand it swings much less than an empty one
	var arm := rb.inverse() * (gx * sk.get_bone_global_pose(_b[0][2]).origin - s)
	var want := Vector3(-cont_out, -0.405, clampf(arm.z * 0.42, -0.09, 0.09) - 0.012)
	var sack := cont_bar == "neck"
	# it comes round to the other hand when something goes in
	var meet := stoop.meets() if stoop.on else 0.0
	if sack:
		# a sack: by its neck, the elbow bent
		want = _held_up(-1.0, arm.z)
		Gear.open_mouth(cont, smoothstep(0.35, 1.0, meet))
	if meet > 0.0:
		# (round the knee in front and over it, not through it)
		want = want.lerp(stoop.holds(sack), meet) + Vector3(-1.0, 0.75, -0.20) * (0.14 if cont_out > 0.13 else 0.075) * sin(PI * meet) * stoop.goes_down()
	want += Vector3(-0.075, 0.105, -0.030) * fly
	_off[0] = want if _hang.resting() else (_off[0] as Vector3).lerp(want, 1.0 - exp(-18.0 * dt))
	var g: Vector3 = s + rb * (_off[0] as Vector3)
	var up := smoothstep(0.0, OVER, _sling)
	if up > 0.0:
		# out to the side and up over the shoulder
		var mid := s + rb * Vector3(-0.40, 0.02, -0.10)
		g = g.lerp(mid, up).lerp(mid.lerp(_behind(s, rb), up), up)
	var floor_y := rig.global_position.y + 0.006
	var pole := rb * (Vector3(-0.45, 0.0, 1.0) if not sack else Vector3(-0.55, -0.75, 0.8)).lerp(Vector3(-0.9, 0.5, -0.35), up)
	if _fk > 0.0:
		# it goes up with the arm, swings right over and comes down on its bottom beside them
		var f := fall.hand(0, fall.t)
		g = g.lerp(rig.global_transform * (f[0] as Vector3), _fk)
		pole = pole.lerp(rb * (f[1] as Vector3), _fk)
	# (somebody bending down for something does not let it swing)
	_hang.limit = lerpf(0.30 if stoop.on else 0.62, 2.2, _fk)
	_hang.damp = 6.0 if stoop.on else 1.9
	g.y = maxf(g.y, floor_y + hang)
	g = _coming(0, g + tug)
	var t := _swing(g, hang, rb, dt, floor_y, false, _across(rb, dt))
	var axis := -t.basis.x.normalized() if not sack else -t.basis.y.normalized()
	var e := s + rb * Vector3(-0.04, -0.2, 0.05)
	for n in 3:
		h.hold(g, axis, e, cont_bar)
		var far := h.global_position.distance_to(s) - (_l1 + _l2 - 0.004)
		if far > 0.0:
			g += (s - h.global_position).normalized() * far
		e = _elbow(s, h.global_position, pole)
	h.hold(g, axis, e, cont_bar)
	_fore_way = rb.inverse() * (g - e)
	t.origin = g - t.basis.y.normalized() * hang
	cont.global_transform = t
	_place(sk, gx, 0, h.global_transform, k, pole)

## Bringing the bucket round to the other hand they turn it as they go, so that its handle always lies across the
## forearm: nobody bends the wrist sideways for it.
func _across(rb: Basis, dt: float) -> float:
	var want := 0.0
	if stoop.on:
		var flat := Vector2(_fore_way.x, -_fore_way.z)
		want = clampf(PI * 0.5 - atan2(flat.x, flat.y), 0.0, 1.5) * smoothstep(0.30, 0.75, flat.length() / maxf(0.01, _fore_way.length()))
	_handle = lerpf(_handle, want, 1.0 - exp(-16.0 * dt))
	return _handle

## Where a fist holds a sack up beside the belly, from its shoulder (o: which side; swing: how far the arm swings fore and aft).
func _held_up(o: float, swing: float) -> Vector3:
	return Vector3(o * cont_out, -0.170, -0.165 + clampf(swing * 0.22, -0.04, 0.04))

## How the container hangs from the fist now.
func _swing(g: Vector3, hang: float, rb: Basis, dt: float, floor_y: float, other := false, more := 0.0) -> Transform3D:
	var sw := _hang2 if other else _hang
	var face := _face2 if other else _face
	if sw.resting():
		face = atan2(-rb.z.x, -rb.z.z)
	var dir := sw.step(g, hang, dt, floor_y)
	face = lerp_angle(face, atan2(-rb.z.x, -rb.z.z), 1.0 - exp(-9.0 * dt))
	if other:
		_face2 = face
	else:
		_face = face
	var y := -dir
	var turn := cont_yaw + more            # (the fist lies across the forearm, wherever that comes from)
	if cont_bar == "neck":
		turn = PI - 0.5 if other else 0.5      # the side of the mouth that opens: towards the other hand
	var f := Vector3(sin(face), 0, cos(face)).rotated(Vector3.UP, turn - PI / 2)
	var x := (f - y * f.dot(y)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * cont_scale), g + dir * hang)

## A handcart's grip, held behind the back.
func _pull(sk: Skeleton3D, gx: Transform3D, rb: Basis) -> void:
	var h := hands[0] as FpHand
	h.pose("wood")
	var s := _shoulder(sk, gx, 0)
	var g := pull.global_position
	var axis := pull.global_basis.x.normalized()
	if axis.dot(rb.x) > 0.0:
		axis = -axis                       # the little finger outwards
	var pole := rb * Vector3(-0.8, -0.2, 0.6)
	var e := s + rb * Vector3(-0.06, -0.2, 0.06)
	for n in 3:
		h.hold(g, axis, e, "wood")
		e = _elbow(s, h.global_position, pole)
	h.hold(g, axis, e, "wood")
	_place(sk, gx, 0, h.global_transform, _hold[0], pole)

## Leaning on a counter, a hand comes off it only to wave.
func _at_counter(sk: Skeleton3D, gx: Transform3D, rb: Basis, dt: float) -> void:
	for i in 2:
		var o := float(OUT[i])
		_cnt[i] = move_toward(_cnt[i], 0.0 if i == 1 and action == "wave" and action_t < 1.7 else 1.0, dt * 3.5)
		(hands[i] as FpHand).pose("rest")
		var at := rig.global_transform * (counter[i] as Vector3)
		if lounge > 0.0:
			_place(sk, gx, i, _facing(rb * Vector3(-o * 0.05, -0.16, -1.0), rb * Vector3(o * 0.06, 1.0, -0.16), at), _cnt[i], rb * Vector3(o * 0.35, -0.6, 0.8))
			continue
		var t := _facing(rb * Vector3(-o * 0.42, -0.10, -1.0), rb * Vector3(o * 0.30, 1.0, -0.05), at)
		_place(sk, gx, i, t, _cnt[i], rb * Vector3(o * 1.0, -0.35, 0.55))

## Clapping in front of the chest: the right hand comes down on the left one.
func _applaud(sk: Skeleton3D, gx: Transform3D, rb: Basis, dt: float) -> void:
	_clap_t += dt * clap_pace
	var u := fposmod(_clap_t, 1.0)
	var open := pow(absf(sin(PI * u)), 0.8)           # 0 when they meet
	var mid := (_shoulder(sk, gx, 0) + _shoulder(sk, gx, 1)) * 0.5 + rb * Vector3(0, -0.055 + 0.012 * sin(_clap_t * 0.7), -0.235)
	for i in 2:
		var o := float(OUT[i])
		(hands[i] as FpHand).pose("reach")
		var gap := 0.016 + 0.075 * open
		var t := _facing(rb * Vector3(-o * 0.20, 0.72, -0.66), rb * Vector3(o, 0.10 * o, 0.0), mid + rb * Vector3(o * gap, -0.03 + 0.018 * open * o, 0.02))
		_place(sk, gx, i, t, _clap_k, rb * Vector3(o * 0.9, -1.0, 0.35))

# --- both hands: the map ---------------------------------------------------------------------------

## The map is held open in front of the chest, the head bent over it.
func _read(sk: Skeleton3D, gx: Transform3D, rb: Basis) -> void:
	if snail:
		snail.visible = false
	_hang.reset()
	_hold = [0.0, 0.0]
	var up := smoothstep(0.4, 1.0, _read_k)
	var mid := (_shoulder(sk, gx, 0) + _shoulder(sk, gx, 1)) * 0.5
	var at := mid + rb * Vector3(0.0, lerpf(-0.26, -0.09, up), lerpf(-0.17, -0.255, up))
	# its face towards the reader's: the sheet's +z looks back at them
	sheet.global_transform = Transform3D(rb * Basis(Vector3.RIGHT, -0.62), at)
	for i in 2:
		var left := i == 0
		var h := hands[i] as FpHand
		h.pose("sheet")
		var x: float = PaperMap.PROP_W * 0.5 * float(OUT[i])
		var edge := Vector3(x, -0.045, PaperMap.prop_z(0.0))
		var inward := Vector3(-float(OUT[i]), 0.0, -0.32).normalized()
		_place(sk, gx, i, PaperMap.grip_at(sheet.global_transform, edge, inward, left, SIZE), up, rb * Vector3(0.75 * float(OUT[i]), -1.0, 0.25))

# --- the right hand: the tool, or a picked snail held up to look at --------------------------------

func _tool(sk: Skeleton3D, gx: Transform3D, rb: Basis, dt: float) -> void:
	var h := hands[1] as FpHand
	var s := _shoulder(sk, gx, 1)
	var show := smoothstep(0.0, 1.0, _show_k)
	if snail:
		snail.visible = _show_k > 0.02 and (showing or not stoop.puts_down())
	if can:
		var out := smoothstep(0.0, 0.35, can_t) * (1.0 - smoothstep(FpGarden.POUR - 0.4, FpGarden.POUR, can_t)) if can_t >= 0.0 else 0.0
		can.visible = out > 0.35
		if tool:
			tool.visible = not can.visible and _read_k <= 0.4
		(can.get_meta("drops") as CPUParticles3D).emitting = can_t > FpGarden.POUR_FROM and can_t < FpGarden.POUR_TO
		if can.visible:
			_water(sk, gx, rb, s, out)
			return
	if tool == null or gold:
		var low := stoop.on and stoop.kind == "hand"
		if _show_k <= 0.0 and _fk > 0.0:
			_flung(sk, gx, rb, 1)
			return
		var q: Array = stoop.hand(s) if low else []
		if _show_k <= 0.0 and low:
			_place(sk, gx, 1, q[0], q[1], q[2])
			return
		if _show_k <= 0.0:
			h.pose("rest")
			_place(sk, gx, 1, Transform3D.IDENTITY, 0.0, Vector3.ZERO)
			return
		# the palm up in front of the chest, the snail on it
		h.pose("palm")
		var t := _facing(rb * Vector3(-0.62, 0.3, -0.72), rb * Vector3(0.1, -1.0, 0.1), Vector3.ZERO)
		var palm := s + rb * Vector3(-0.09, -0.075, -0.25)
		t.origin = palm - t.basis * SNAIL_AT
		var pole := rb * Vector3(0.5, -1.0, 0.25)
		if low:
			# up out of the grass with it, or down there to let it go
			var k := stoop.shows(_show_k)
			t = (q[0] as Transform3D).interpolate_with(t, k)
			pole = (q[2] as Vector3).lerp(pole, k)
		_place(sk, gx, 1, t, maxf(_show_k, float(q[1])) if low else _show_k, pole)
		if snail:
			var ht := h.global_transform
			_set_snail(rb, ht * SNAIL_AT)
		return
	h.pose(tool_bar)
	var arm := rb.inverse() * (gx * sk.get_bone_global_pose(_b[1][2]).origin - s)
	var reach := tool_len * tool.scale.x
	var ground := rig.global_position.y
	# the shaft runs ahead and down out of the fist, its head a finger above the grass
	var want := Vector3(0.095, -0.385, clampf(arm.z * 0.4, -0.08, 0.08) - 0.045)
	var turn := 0.1
	var roll := 0.0
	var steep := 0.95 if tool_bar == "tongs" else 0.0
	var lift := 0.06 + 0.05 * clampf(absf(arm.z) * 4.0, 0.0, 1.0)
	lift += tool_low
	want += Vector3(0.070, 0.110, -0.020) * fly
	lift += 0.16 * maxf(0.0, fly)
	if show > 0.0:
		want = want.lerp(Vector3(-0.02, -0.2, -0.17), show)
	_off[1] = (_off[1] as Vector3).lerp(want, 1.0 - exp(-14.0 * dt)) if _off[1] != Vector3.ZERO else want
	var g: Vector3 = s + rb * (_off[1] as Vector3)
	var down := asin(clampf((g.y - ground - lift) / reach, -0.15, 0.97))
	if steep > 0.0:
		down = minf(down, steep)
	# lifted up, the snail in the tongs comes level with the eyes
	down = lerpf(down, -0.62, show)
	turn = lerpf(turn, 0.75, show)
	var dir := rb * (Basis(Vector3.UP, turn) * Vector3(0, -sin(down), -cos(down)))
	var pole := rb * Vector3(0.5, -0.1, 1.0)
	var shut := 0.42 * show if tool_bar == "tongs" else 0.0
	var slide := 0.0
	if stoop.on and not stoop.kind in ["hand", "bow"] and show <= 0.0:
		var q := stoop.tool(s)
		var k: float = q.k
		g = g.lerp(q.g, k)
		dir = dir.slerp(q.dir, k).normalized()
		pole = pole.lerp(q.pole, k)
		roll = q.roll
		shut = q.shut
		slide = float(q.slide) * k
	if _fk > 0.0:
		var f := fall.hand(1, fall.t)
		g = g.lerp(rig.global_transform * (f[0] as Vector3), _fk)
		g.y = maxf(g.y, ground + 0.05)
		dir = dir.slerp(_flung_way(rb, g - s, g.y - ground, reach), _fk).normalized()
		pole = pole.lerp(rb * (f[1] as Vector3), _fk)
	var e := s + rb * Vector3(0.05, -0.2, 0.05)
	for n in 3:
		h.hold(g, dir, e, tool_bar)
		var far := h.global_position.distance_to(s) - (_l1 + _l2 - 0.004)
		if far > 0.0:
			g += (s - h.global_position).normalized() * far
		e = _elbow(s, h.global_position, pole)
	h.hold(g, dir, e, tool_bar)
	_place(sk, gx, 1, h.global_transform, _hold[1], pole)
	# the tool lies in the closed hand, whatever the arm does
	var bar := h.bar(tool_bar)
	var ax := bar[1] as Vector3
	var up := (Vector3.UP - ax * ax.y).normalized() if absf(ax.y) < 0.98 else rb.z
	var sc := tool.scale.x
	if tool_bar == "tongs":
		up = h.palm_side(tool_bar).cross(ax).normalized()
	Gear.squeeze(tool, shut)
	if roll != 0.0:
		up = up.rotated(ax, roll)
	tool.global_transform = Transform3D(Basis(ax.cross(up).normalized(), up, -ax).scaled(Vector3.ONE * sc), (bar[0] as Vector3) - ax * slide)
	if tool.has_meta("net"):
		var hoop := tool.global_transform * Vector3(0, 0, -0.80)
		Gear.net_hang(tool, tool.global_basis.orthonormalized().inverse() * _bag.step(hoop, 0.30, dt, ground))
	elif tool.has_meta("cage"):
		var in_it := stoop.cage()
		Gear.cage_turn(tool, in_it[0], in_it[1])
	if snail:
		_set_snail(rb, tool.global_transform * (tool.get_meta("tip", Vector3(0, 0, -0.4)) as Vector3) + Vector3(0, -0.012, 0))

## An empty hand on the way down: flung out, then flat on the ground.
func _flung(sk: Skeleton3D, gx: Transform3D, rb: Basis, i: int) -> void:
	var h := hands[i] as FpHand
	h.pose("reach")
	var f := fall.hand(i, fall.t)
	var o := float(OUT[i])
	var s := fall.shoulder(i)
	var lies: float = f[2]
	var way := ((f[0] as Vector3) - s).normalized()
	way = way.lerp(Vector3(way.x, 0.0, way.z).normalized() + Vector3(0, 0.05, 0), lies).normalized()
	var back := Vector3(o * 0.25, 0.55, 0.8).lerp(Vector3.UP, lies)
	_place(sk, gx, i, _facing(rb * way, rb * back, rig.global_transform * (f[0] as Vector3)), _fk, rb * (f[1] as Vector3))

## Which way a tool points then: on along the arm, and never into the ground.
func _flung_way(rb: Basis, arm: Vector3, high: float, reach: float) -> Vector3:
	var d := arm.normalized()
	var flat := Vector3(d.x, 0, d.z)
	flat = (flat.normalized() if flat.length() > 0.05 else rb.x) - rb.z * 0.45
	var most := asin(clampf((high - 0.03) / reach, -0.2, 0.97))
	var y := maxf(d.y, -sin(most))
	return flat.normalized() * sqrt(maxf(0.0, 1.0 - y * y)) + Vector3(0, y, 0)

## The can held out in front at the hip, tipped until the water runs, swung a little from side to side.
func _water(sk: Skeleton3D, gx: Transform3D, rb: Basis, s: Vector3, out: float) -> void:
	var h := hands[1] as FpHand
	h.pose("wood")
	var tip := smoothstep(0.5, 0.95, can_t) * (1.0 - smoothstep(FpGarden.POUR_TO, FpGarden.POUR_TO + 0.35, can_t))
	var b := rb * Basis(Vector3.UP, 0.30 + 0.16 * sin(can_t * 1.9) * tip) * Basis(Vector3.RIGHT, -FpGarden.TILT * tip)
	var g := s + rb * Vector3(0.02 + 0.03 * sin(can_t * 2.4) * tip, -0.20 + 0.08 * tip, -0.20 - 0.03 * tip)
	var way := b * FpGarden.GRIP_WAY
	var pole := rb * Vector3(0.7, -0.5 + 0.6 * tip, 0.6)
	var e := s + rb * Vector3(0.08, -0.2, 0.05)
	for n in 3:
		h.hold(g, way, e, "wood")
		var far := h.global_position.distance_to(s) - (_l1 + _l2 - 0.004)
		if far > 0.0:
			g += (s - h.global_position).normalized() * far
		e = _elbow(s, h.global_position, pole)
	h.hold(g, way, e, "wood")
	_place(sk, gx, 1, h.global_transform, out, pole)
	can.global_transform = Transform3D(b.scaled(Vector3.ONE * 0.80), (h.bar("wood")[0] as Vector3) - b * FpGarden.GRIP * 0.80)

## The snail held up sits level with its side to the picker's face.
func _set_snail(rb: Basis, at: Vector3) -> void:
	snail.global_transform = Transform3D((rb * Basis(Vector3.UP, 1.3)).scaled(Vector3.ONE * SNAIL_K), at)
