class_name FpView
extends Node3D
## What you see of yourself. The bucket hangs from the left fist and swings with every step; the
## right hand holds the tool. A snail goes the way a person would do it: reach for it, close on it,
## lift it to the eyes, carry it over the bucket and let go. The scoop digs under the snails and is
## tipped out over the bucket, the rake drags them to your feet in two pulls.
## Child of the camera. Positions called "camera space" are this node's own space.

const LAYER := 4                       # what we carry: lit by the headlamp's spill only
const HELD_LAYER := 8                  # the snail held up to the face has a light of its own
const HAND_K := 0.9                    # the hands on the gear, a little smaller like the gear itself
const PALM_K := 1.2                    # the bare right hand, held close to the face
const SNAIL_AT := Vector3(0.012, -0.016, -0.088)   # where in the palm the snail sits (hand space)
const PINCH_AT := Vector3(-0.022, -0.052, -0.135)  # between thumb and forefinger (hand space)
const PALM_POS := Vector3(0.03, -0.135, -0.30)     # the palm held up with the snail on it
const HIP_POS := Vector3(0.26, -0.50, -0.22)       # where the empty right hand comes from, out of view
const ELBOW_L := Vector3(-0.34, -0.56, 0.02)       # the elbows, from the eyes
const ELBOW_R := Vector3(0.27, -0.52, 0.12)
const REACH_ELBOW := Vector3(0.33, -0.50, -0.06)
const SHOULDER_R := Vector3(0.23, -0.27, 0.06)
const PALM_ZOOM := 2.7                 # the snail in the palm is drawn this much bigger
const TONGS_ZOOM := 2.0
const REACH := 0.15                    # how long the moves take (s)
const LIFT := 0.26
const OVER := 0.2
const BACK := 0.26

var player: Player
var cam: Camera3D

# the left hand
var cont: Node3D                       # the container in view (none for the back basket and the wagon)
var lhand: FpHand
var _base := Vector3.ZERO              # the left fist, from the eyes (turns with us, half follows the pitch)
var _scale := 0.72
var _yaw := 0.12                       # the handle runs across, under the four fingers
var _bar := "wood"
var _hang := 0.3                       # from the fist to the container's bottom
var _mouth := Vector3(0, 0.26, 0)      # the middle of its opening
var _swing := Swing.new()
var _face := 0.0                       # the way the handle points, a little behind our turns
var _walked := Vector3.ZERO            # where we were
var _drift := Vector3.ZERO             # how far we have come, slowed down for the swinging
var _dip := 0.0                        # the bucket is held out lower for the rake
var _cart_seen := false

# the right hand
var hand: FpHand                       # the bare hand
var tool: Node3D
var tool_hand: FpHand
var _tool_id := ""
var _act := ""                         # reach, show, away, back, scoop, rake, or nothing
var _t := 0.0
var _from := Transform3D()             # where the hand or the tool was when this act began
var _aim := Vector3.ZERO               # the snail we reach for (world)
var _squeeze := 0.0                    # the tongs: 0 open .. 1 shut
var _fidget := 8.0                     # nobody can hold tongs without clicking them now and then

# the snail in hand
var snail: Node3D
var _snail_from := Transform3D()       # where it sat in the grass (world)
var _snail_mm := 30.0
var _snail_shape := "roman"
var _snail_s0 := 1.0                   # its size at the fingertips, to look as big as it did down there
var _snail_t := 0.0
var _taken := false                    # the host has given it to us
var _to_cont := false
var _dropped := false
var _swept: Array = []                 # snails on their way with the scoop or the rake
var _swept_ids: Array = []

var _fill := [0.0, 0]
var _fill_waits := false               # the last snail is still in the air
var _wall_k := 0.0                     # 0..1: how close a wall is in front (the gear is pulled in)
var _key := ""
var stow := 0.0                        # 0..1: the gear put aside while we read the map (player.gd)
var _stowed := false
var garden: FpGarden                   # the right hand with lettuce or the watering can
var carry: FpCarry                     # and with the golden snail

func setup(p: Player, c: Camera3D) -> void:
	player = p
	cam = c
	c.add_child(self)
	garden = FpGarden.new()
	garden.v = self
	add_child(garden)
	carry = FpCarry.new()
	carry.v = self
	add_child(carry)
	_make_hand()
	refresh_gear()

## What our arms are in: the raincoat, once there is one.
func _look() -> Dictionary:
	var l := CharRig.sanitize(Game.settings.look)
	l.top = CharRig.worn_top(l, Game.gear_all())
	return l

func _make_hand() -> void:
	if hand:
		hand.queue_free()
	hand = FpHand.make(false, _look())
	hand.size = PALM_K
	hand.visible = false
	add_child(hand)

## New clothes: the sleeves are part of the hands.
func refresh_look() -> void:
	_make_hand()
	garden.refresh_look()
	_key = ""
	refresh_gear()

## Builds the container and tool we hold, from what the team has bought.
func refresh_gear() -> void:
	var key := "%d/%d/%d/%d" % [Gear.container_tier(), Gear.tool_tier(), Game.gear_lv("coat"), int(Game.kit.has("kolomp"))]
	if key == _key:
		return
	if _key != "" and _key.get_slice("/", 2) != key.get_slice("/", 2):
		_make_hand()
		garden.refresh_look()
	garden.stop()
	_key = key
	for n in [cont, lhand, tool, tool_hand]:
		if n:
			(n as Node).queue_free()
	cont = null
	lhand = null
	tool = null
	tool_hand = null
	_act = ""
	_drop_all()
	hand.visible = false
	var c := Gear.container()
	var kind := String(c.kind)
	if kind == "hand" or kind == "sack":
		cont = Gear.container_model(Gear.container_tier(), true)
		Gear.bell_on(cont)
		_bar = String(cont.get_meta("bar"))
		_yaw = 0.12
		match String(c.id):
			"kosar":
				_scale = 0.62
				_base = Vector3(-0.25, -0.15, -0.55)
				_mouth = Vector3(0, 0.2, 0)
			"zsak":
				_scale = 0.62
				_base = Vector3(-0.24, -0.15, -0.5)
				_mouth = Vector3(0, 0.38, -0.11)
				_yaw = PI + 0.3            # held by the far rim, so we look down into it
			_:
				_scale = 0.72
				_base = Vector3(-0.23, -0.16, -0.5)
				_mouth = Vector3(0, 0.26, 0)
		_hang = float(cont.get_meta("grip")) * _scale
		cont.top_level = true
		add_child(cont)
		_swing.reset()
		_swing.damp = 1.5
		_swing.limit = 0.42
	if cont or kind == "cart":
		# the wagon's grip is held too: we only see that hand when we turn round to it
		if kind == "cart":
			_bar = "wood"
		lhand = FpHand.make(true, _look())
		lhand.size = HAND_K
		lhand.top_level = true
		add_child(lhand)
		lhand.pose(_bar, true)
		lhand.visible = cont != null
	if Gear.tool_tier() > 0:
		tool = Gear.tool_model(Gear.tool_tier())
		_tool_id = String(Gear.tool().id)
		add_child(tool)
		tool.transform = _tool_rest(Vector3.ZERO)
		tool_hand = FpHand.make(false, _look())
		tool_hand.size = HAND_K
		tool_hand.top_level = true
		add_child(tool_hand)
		tool_hand.pose(Gear.tool_bar(Gear.tool_tier()), true)
	Gear.no_shadows(self, LAYER)
	_apply_fill()
	set_lost(player.bucket_lost)

## The deer ran off with it.
func set_lost(on: bool) -> void:
	if cont:
		cont.visible = not on and not _stowed
		_swing.reset()
	if lhand:
		lhand.visible = not on and cont != null and not _stowed

## How full the container is. A snail that is still on its way counts once it has dropped in.
func set_fill(k: float, count: int) -> void:
	_fill = [k, count]
	if not _fill_waits:
		_apply_fill()

func _apply_fill() -> void:
	_fill_waits = false
	if cont:
		Gear.set_fill(cont, _fill[0], _fill[1])

func update(dt: float) -> void:
	# up against a wall, what we carry comes in close and drops a little instead of going through it
	var want_k := 0.0
	if player.is_inside_tree():
		var eye := cam.global_position + Vector3(0, -0.15, 0)
		var fwd := Vector3(-sin(player.yaw), 0, -cos(player.yaw))
		var q := PhysicsRayQueryParameters3D.create(eye, eye + fwd * 0.95, 1)
		q.exclude = [player.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			want_k = clampf((0.9 - (hit.position as Vector3).distance_to(eye)) / 0.55, 0.0, 1.0)
	_wall_k = move_toward(_wall_k, want_k, dt * 4.0)
	var off := Vector3(0, -0.2, 0.3) * smoothstep(0.0, 1.0, _wall_k)
	# reading the map takes both hands: the bucket slides up on the arm, the tool goes under it
	if stow > 0.0:
		off += Vector3(0, -0.62, 0.12) * smoothstep(0.0, 1.0, stow)
	var away := stow > 0.97
	if away != _stowed:
		_stowed = away
		set_lost(player.bucket_lost)
		for n in [tool, tool_hand]:
			if n:
				(n as Node3D).visible = not away
	if player.crouching:
		off.y -= 0.06
	if cont:
		_carry(dt, off)
	var out := maxf(garden.aside(), carry.aside())
	if tool and not _stowed:
		tool.visible = out < 0.97
		tool_hand.visible = tool.visible
	_right(dt, off + Vector3(0.10, -0.62, 0.14) * out)
	garden.update(dt, off)
	carry.update(dt, off)
	_move_swept(dt)

# --- the left hand ---------------------------------------------------------------------------------

## The container hangs from the left fist like a weight on a string. The fist goes back and forth
## with the steps, turns with us and follows half of the look up or down, so the container stays in
## view while we look at the ground in front of our feet.
func _carry(dt: float, off: Vector3) -> void:
	var yb := Basis(Vector3.UP, player.yaw)
	var eye := cam.global_position
	var m := player.moving
	var fast := 1.6 if player.sprinting else 1.0
	var step := player._bob
	var arm := Vector3(cos(step) * 0.006, -absf(sin(step)) * 0.012, sin(step) * 0.017) * m * fast
	_dip = move_toward(_dip, 1.0 if _act == "rake" and _t > 0.4 and _t < 0.86 else 0.0, dt * 6.0)
	arm += Vector3(0.05, -0.12, -0.04) * smoothstep(0.0, 1.0, _dip)
	var g := eye + yb * (Basis(Vector3.RIGHT, player.pitch * 0.55) * _base + off + arm)
	var ground := player.global_position.y
	g.y = maxf(g.y, ground + _hang + 0.004)
	# setting off and stopping would throw the bucket about, this close: half of it is plenty
	if _swing.resting():
		_walked = eye
		_drift = Vector3.ZERO
		_face = player.yaw
	var way := eye - _walked
	_walked = eye
	if way.length() < 1.0:
		_drift += Vector3(way.x, 0, way.z) * 0.6
	var dir := _swing.step(g - _drift, _hang, dt, ground)
	_face = lerp_angle(_face, player.yaw, 1.0 - exp(-10.0 * dt))
	_face = player.yaw + clampf(angle_difference(player.yaw, _face), -0.45, 0.45)
	var y := -dir
	var x := Basis(Vector3.UP, _face + _yaw) * Vector3.RIGHT
	x = (x - y * x.dot(y)).normalized()
	cont.global_transform = Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * _scale), g + dir * _hang)
	# four fingers under the handle, the thumb over it, the little finger outwards
	lhand.hold(g, -x if x.dot(yb.x) > 0.0 else x, eye + yb * (Basis(Vector3.RIGHT, player.pitch * 0.35) * ELBOW_L + off * 0.5), _bar)

## The left hand on the wagon's grip, once the wagon has moved (null: nothing to hold).
func hold_cart(grip: Node3D) -> void:
	if lhand == null or cont:
		return
	if grip == null:
		lhand.visible = false
		return
	var at := grip.global_position
	var to := cam.global_transform.affine_inverse() * at
	lhand.visible = visible and not player.bucket_lost and to.z < 0.1
	if not lhand.visible:
		return
	var yb := Basis(Vector3.UP, player.yaw)
	var ax := grip.global_basis.x.normalized()
	if ax.dot(yb.x) > 0.0:
		ax = -ax
	var sh := cam.global_position + yb * Vector3(-0.2, -0.32, 0.05)
	lhand.hold(at, ax, sh.lerp(at, 0.45) + yb * Vector3(-0.12, -0.04, 0.1), _bar)

## The middle of the container's opening in camera space, or where a snail goes when the container
## is behind us: over the shoulder into the back basket, back past the hip into the wagon.
func _mouth_at() -> Vector3:
	if cont and cont.visible:
		return cam.global_transform.affine_inverse() * (cont.global_transform * _mouth)
	if String(Gear.container().kind) == "back":
		return Vector3(0.30, 0.03, 0.02)
	return Vector3(0.36, -0.36, 0.05)

# --- the right hand --------------------------------------------------------------------------------

static func _ease(k: float) -> float:
	return smoothstep(0.0, 1.0, k)

## A point d metres away on the line of sight to `at` (world), in camera space.
func _sight(at: Vector3, d: float) -> Vector3:
	var v := cam.global_transform.affine_inverse() * at
	if v.z > -0.15:
		v = Vector3(0.0, -0.45, -1.0)
	return v.normalized() * minf(d, v.length())

## The bare hand with its fingers along f, its back towards `back`, and the spot `own` (hand space)
## at p. Camera space.
static func _hand_at(f: Vector3, back: Vector3, p: Vector3, own: Vector3) -> Transform3D:
	var z := -f.normalized()
	var y := (back - z * back.dot(z)).normalized()
	var b := Basis(y.cross(z), y, z).scaled(Vector3.ONE * PALM_K)
	return Transform3D(b, p - b * own)

func _palm_up() -> Transform3D:
	var b := Basis(Vector3.UP, 0.46) * Basis(Vector3.RIGHT, 0.44) * Basis(Vector3.BACK, PI - 0.12)
	b = b.scaled(Vector3.ONE * PALM_K)
	return Transform3D(b, PALM_POS + Vector3(0, sin(_snail_t * 1.3) * 0.0025, 0) - b * Vector3(-0.002, -0.014, -0.072))

## The arm stretched out, the wrist nearly straight, thumb and forefinger at p.
func _reach_hand(p: Vector3) -> Transform3D:
	var f := (p - REACH_ELBOW).normalized() + Vector3(-0.06, -0.42, 0.0)
	return _hand_at(f, Vector3(0.22, 1.0, 0.2), p, PINCH_AT)

func _hip() -> Transform3D:
	return _hand_at(Vector3(-0.3, 0.1, -0.95), Vector3(0.3, 1.0, 0.0), HIP_POS, SNAIL_AT)

## How the tool rests in the right fist: low on the right, reaching in towards the middle.
func _tool_rest(off: Vector3) -> Transform3D:
	var s := player._bob
	var m := player.moving * (1.5 if player.sprinting else 1.0)
	var p := Vector3(0.2, -0.2, -0.38) + off + Vector3(-cos(s) * 0.004, -absf(sin(s)) * 0.010, -sin(s) * 0.012) * m
	return Transform3D(Basis(Vector3.UP, 0.26) * Basis(Vector3.RIGHT, -0.16 + sin(s) * 0.012 * m), p)

## The tool with its working end at p (camera space), the shaft coming from around `from`.
func _tool_to(p: Vector3, from: Vector3, roll := 0.0) -> Transform3D:
	var tip: Vector3 = tool.get_meta("tip")
	var u := (p - from).normalized()
	var x := u.cross(Vector3.UP).normalized()
	var b := Basis(x, x.cross(u), -u) * Basis(Vector3.RIGHT, -atan2(tip.y, -tip.z))
	if roll != 0.0:
		b = Basis(u, roll) * b
	return Transform3D(b, p - b * tip)

## The right hand has something to do already.
func busy() -> bool:
	return _act != "" or garden.busy() or carry.busy()

func _begin(act: String) -> void:
	_act = act
	_t = 0.0
	_from = tool.transform if tool else (hand.transform if hand.visible else _hip())

## Reach for the snail at `at` (world): the tongs' tips or the fingers go to where we see it.
func reach(at: Vector3) -> void:
	_aim = at
	_taken = false
	_begin("reach")

## The host gave us the snail. If the hand is not there yet (or was already on its way back), it
## first reaches for it; until then the snail sits where it was.
func take(d: Dictionary) -> void:
	if int(d.get("sp", 0)) == Snail.Species.GOLDEN:
		carry.take(d)
		return
	_drop_snail()
	_snail_mm = float(d.get("mm", 30.0))
	_snail_t = 0.0
	_snail_shape = Snail.shape_of(int(d.get("sp", 0)))
	snail = Snail.make_model(_snail_mm, int(d.get("sp", 0)), float(d.get("seed", 0.0)), true)
	snail.top_level = true
	add_child(snail)
	Gear.no_shadows(snail, 1)
	var fwd := Vector3(-sin(player.yaw), 0, -cos(player.yaw))
	var at: Vector3 = d.get("pos", player.global_position + fwd * 1.1)
	var s := _snail_mm / 1000.0 * Snail.VIS_K
	_snail_from = Transform3D(Basis(Vector3.UP, float(d.get("yaw", 0.0))).scaled(Vector3.ONE * s), at)
	snail.global_transform = _snail_from
	_aim = at
	if _act != "reach" or _t > 0.4:
		_begin("reach")
	_taken = true

## Lets go of the snail: into the container, or back down.
func let_go(to_cont: bool) -> void:
	if carry.busy():
		carry.let_go()
	if snail == null:
		_taken = false
		return
	_taken = false
	_to_cont = to_cont
	_dropped = false
	_fill_waits = to_cont
	if _act == "reach":
		_hold_it()
	_begin("away")

## The rake or the scoop goes in; `list` are the Snails it will bring along.
func sweep(at: Vector3, list: Array) -> void:
	_drop_all()
	_aim = at
	_dropped = false
	_fill_waits = true
	for s in list:
		var sn := s as Snail
		var m := Snail.make_model(sn.mm, sn.species, sn.seed_v)
		m.top_level = true
		add_child(m)
		Gear.no_shadows(m, 1)
		m.global_transform = sn.global_transform
		_swept.append({"n": m, "p": sn.global_position, "b": sn.global_basis, "r": randf() * TAU, "in": 0.0})
		_swept_ids.append(sn.id)
		sn.visible = false
	_begin("rake" if _tool_id == "gereblye" else "scoop")

## The host said no: whatever we swept up is still lying there.
func sweep_failed(field: SnailField) -> void:
	for id in _swept_ids:
		var s := field.get_snail(id)
		if s and s.state == Snail.State.CRAWL:
			s.visible = true
	_drop_all()
	_apply_fill()

func _drop_snail() -> void:
	if snail:
		snail.queue_free()
		snail = null

func _drop_all() -> void:
	_drop_snail()
	for s in _swept:
		(s.n as Node).queue_free()
	_swept = []
	_swept_ids = []

## It fell in: now it shows in the heap, and the bucket feels it.
func _plop() -> void:
	_dropped = true
	if _to_cont:
		Game.play("plop", -4.0, randf_range(0.9, 1.1))
		_apply_fill()
		if cont:
			_swing.push(Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.12, 0.12)))

func _right(dt: float, off: Vector3) -> void:
	_t += dt
	_snail_t += dt
	var node: Node3D = tool if tool else hand
	var x := node.transform
	match _act:
		"reach":
			var to := _tool_to(_sight(_aim, 1.0), SHOULDER_R) if tool else _reach_hand(_sight(_aim, 0.66))
			x = _from.interpolate_with(to, _ease(_t / REACH))
			_squeeze = move_toward(_squeeze, _grip_k(Snail.VIS_K * 0.6) if _t > REACH * 0.7 else 0.0, dt * 14.0)
			if _taken and _t >= REACH:
				_hold_it()
				_begin("show")
				_from = x
			elif not _taken and _t > 0.45:
				_begin("back")
		"show":
			var k := _ease(_t / LIFT)
			x = _from.interpolate_with(_tool_to(Vector3(-0.005, -0.075 + sin(_snail_t * 1.3) * 0.002, -0.37), Vector3(0.27, -0.33, -0.1)) if tool else _palm_up(), k)
			_squeeze = _grip_k(lerpf(_snail_s0, TONGS_ZOOM, k))
		"away":
			# over the opening, turn the hand (or open the tongs), and it drops
			var m := _mouth_at()
			var to: Transform3D
			if tool:
				to = _tool_to(m + (Vector3(0.0, 0.075, 0.0) if _to_cont else Vector3(0.05, -0.1, 0.0)), SHOULDER_R + Vector3(0.05, 0.02, 0.0))
			elif _to_cont and cont:
				# in from the right, over the rim, the palm turned down
				to = _hand_at(Vector3(-0.86, -0.18, -0.42), Vector3(-0.25, 1.0, 0.35), m + Vector3(0.075, 0.062, 0.03), SNAIL_AT)
			else:
				to = _hand_at(Vector3(-0.3, 0.1, -0.9), Vector3(0.2, -1.0, 0.1), m if _to_cont else HIP_POS, SNAIL_AT)
			x = _from.interpolate_with(to, _ease(_t / OVER))
			if _t > OVER * 0.85:
				_squeeze = move_toward(_squeeze, 0.0, dt * 9.0)
				if not _dropped and _t > OVER * 0.85 + (0.09 if _to_cont and cont else 0.0):
					_plop()
			if _t > OVER + 0.1:
				_begin("back")
				_from = x
		"back":
			var k := _ease(_t / BACK)
			x = _from.interpolate_with(_tool_rest(off) if tool else _hip(), k)
			_squeeze = move_toward(_squeeze, 0.0, dt * 6.0)
			if k >= 1.0:
				_act = ""
		"scoop":
			x = _scoop(off)
		"rake":
			x = _rake(off)
		_:
			if _fill_waits:
				_apply_fill()
			if tool:
				var r := _tool_rest(off)
				x = Transform3D(x.basis.orthonormalized().slerp(r.basis, minf(1.0, dt * 16.0)), x.origin.lerp(r.origin, minf(1.0, dt * 18.0)))
				_click(dt)
	node.transform = x
	if tool:
		Gear.squeeze(tool, _squeeze)
		var gx := tool.global_transform
		tool_hand.hold(gx.origin, -gx.basis.z, cam.global_transform * ELBOW_R, Gear.tool_bar(Gear.tool_tier()))
		if _tool_id == "csipesz":
			# the tongs open the way the thumb and the fingers do
			var ax := -gx.basis.z.normalized()
			var side := tool_hand.palm_side("tongs")
			tool.global_basis = Basis(side, ax.cross(side).normalized() * -1.0, -ax).orthonormalized()
	else:
		hand.visible = _act != ""
		if _act != "":
			match _act:
				"reach":
					hand.pose("reach" if _t < REACH * 0.6 else "pinch")
				"show":
					hand.pose("palm", false, "pinch", 1.0 - _ease(_t / LIFT))
				_:
					hand.pose("rest")
			var elbow := ELBOW_R
			if _act == "reach":
				elbow = REACH_ELBOW
			elif _act == "show":
				elbow = REACH_ELBOW.lerp(ELBOW_R, _ease(_t / LIFT))
			elif _act == "away" and _to_cont and cont:
				elbow = ELBOW_R.lerp(Vector3(0.46, -0.40, -0.10), _ease(_t / OVER))
			elif _act == "back" and _to_cont and cont:
				elbow = Vector3(0.46, -0.40, -0.10).lerp(ELBOW_R, _ease(_t / BACK))
			hand.aim(cam.global_transform * elbow)
	_place_snail()

## How far the tongs close on the snail at this size.
func _grip_k(zoom: float) -> float:
	return clampf(1.0 - _snail_mm / 1000.0 * zoom * 0.8 / (Gear.TONGS_OPEN * 2.0 * 0.535), 0.0, 1.0)

## The fingers have closed on it: from here on it travels with the hand.
func _hold_it() -> void:
	if snail == null:
		return
	Gear.no_shadows(snail, HELD_LAYER)
	Game.play("pick", -3.0, randf_range(0.95, 1.08))
	var inv := cam.global_transform.affine_inverse()
	var far := maxf(0.3, (inv * _snail_from.origin).length())
	var near := _sight(_snail_from.origin, 1.0 if tool else 0.66).length()
	_snail_s0 = near / far * Snail.VIS_K

func _place_snail() -> void:
	if snail == null:
		return
	var body := snail.get_node("Body") as GeometryInstance3D
	# picked-up snails pull in, then peek out after a while
	var r := 1.0 if _snail_t < 2.2 else clampf(1.0 - (_snail_t - 2.2) * 0.35, 0.55, 1.0)
	if _act == "reach":
		snail.global_transform = _snail_from
		body.set_instance_shader_parameter("retract", clampf(_t / REACH, 0.0, 1.0))
		return
	body.set_instance_shader_parameter("retract", r)
	body.set_instance_shader_parameter("crawl", (1.0 - r) * 0.6)
	var gx := cam.global_transform
	var k := _ease(_t / LIFT) if _act == "show" else 1.0
	# its head to the left, the spiral turned up towards your eyes, turning slowly
	var look := Basis(Vector3.RIGHT, 0.85 + sin(_snail_t * 0.45) * 0.1) * Basis(Vector3.UP, PI * 0.5 + sin(_snail_t * 0.6) * 0.45)
	var was := (gx.affine_inverse().basis * _snail_from.basis).orthonormalized()
	var b := Basis(was.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), k))
	var zoom := lerpf(_snail_s0, minf(TONGS_ZOOM, 0.074 / (_snail_mm / 1000.0)) if tool else PALM_ZOOM, k * k)
	var at: Vector3
	if tool:
		var mid := MeshLib.shell_pos(_snail_shape) * 0.8 * _snail_mm / 1000.0 * zoom
		at = tool.transform * (tool.get_meta("tip") as Vector3) - b * mid
	else:
		at = hand.transform * PINCH_AT.lerp(SNAIL_AT, k) + Vector3(0, 0.012 * k, 0)
	if _act == "away" and _t > OVER * 0.85 and _to_cont:
		# falling
		var f := _t - OVER * 0.85
		at.y -= 4.9 * f * f * 2.2 + 0.15 * f
		if cont:
			var m := _mouth_at()
			var q := clampf(f / 0.09, 0.0, 1.0)
			at.x = lerpf(at.x, m.x, q)
			at.z = lerpf(at.z, m.z, q)
		zoom = lerpf(zoom, 1.2, clampf(f / 0.1, 0.0, 1.0))
	snail.global_transform = gx * Transform3D(b.scaled(Vector3.ONE * _snail_mm / 1000.0 * zoom), at)
	if (_act == "away" and _dropped) or _act == "back" or _act == "":
		_drop_snail()

## Click-click.
func _click(dt: float) -> void:
	if _tool_id != "csipesz":
		return
	_fidget -= dt
	if _fidget < 0.0:
		var u := -_fidget
		_squeeze = maxf(0.0, sin(u * 21.0)) if u < 0.45 else 0.0
		if (u - dt < 0.075 and u >= 0.075) or (u - dt < 0.374 and u >= 0.374):
			Game.play("clink", -24.0, 1.9)
		if u >= 0.45:
			_fidget = randf_range(9.0, 24.0)
	else:
		_squeeze = move_toward(_squeeze, 0.0, dt * 8.0)

# --- the scoop and the rake ---------------------------------------------------------------------------

func _ground_ahead(d: float) -> Vector3:
	var p := player.global_position + Vector3(-sin(player.yaw), 0, -cos(player.yaw)) * d
	return p

## In under the snails, up, over the bucket, and tipped out.
func _scoop(off: Vector3) -> Transform3D:
	var near := _sight(_aim.move_toward(_ground_ahead(0.0), 0.16) + Vector3(0, 0.02, 0), 1.2)
	var under := _sight(_aim + Vector3(0, 0.015, 0), 1.26)
	var m := _mouth_at() + Vector3(0.0, 0.085, 0.0)
	var from := SHOULDER_R + Vector3(0.05, 0.0, 0.1)
	if _t < 0.17:
		return _from.interpolate_with(_tool_to(near, SHOULDER_R), _ease(_t / 0.17))
	if _t < 0.28:
		return _tool_to(near.lerp(under, _ease((_t - 0.17) / 0.11)), SHOULDER_R)
	if _t < 0.50:
		var k := _ease((_t - 0.28) / 0.22)
		var p := under.lerp(m, k) + Vector3(0, 0.12 * sin(k * PI), 0)
		return _tool_to(p, SHOULDER_R.lerp(from, k))
	if _t < 0.66:
		if _t > 0.56 and not _dropped:
			_dropped = true
			_apply_fill()
		return _tool_to(m, from, -2.0 * _ease((_t - 0.50) / 0.1))
	_begin("back")
	_from = _tool_to(m, from, -2.0)
	if not _dropped:
		_dropped = true
		_apply_fill()
	return _from

## Right out over them, then two pulls to your feet; a last flick sends them into the bucket.
func _rake(off: Vector3) -> Transform3D:
	var h := _rake_h()
	var p := _sight(_rake_at(h) + Vector3(0, 0.02, 0), 1.32)
	if _t > 0.44 and _t < 0.54:
		p.y += 0.05 * sin((_t - 0.44) / 0.1 * PI)
	var to := _tool_to(p, SHOULDER_R, 0.07 * sin(_t * 26.0) * float(_t > 0.2 and _t < 0.8))
	if _t < 0.18:
		return _from.interpolate_with(to, _ease(_t / 0.18))
	if _t > 0.92:
		_begin("back")
		_from = to
		if not _dropped:
			_dropped = true
			_apply_fill()
	elif _t > 0.84 and not _dropped:
		_dropped = true
		_apply_fill()
	return to

## How far out the rake is: 1 = beyond the farthest snail, 0 = at your feet.
func _rake_h() -> float:
	if _t < 0.18:
		return 1.0
	if _t < 0.44:
		return lerpf(1.0, 0.42, _ease((_t - 0.18) / 0.26))
	if _t < 0.54:
		return lerpf(0.42, 0.55, _ease((_t - 0.44) / 0.1))
	return lerpf(0.55, 0.0, _ease((_t - 0.54) / 0.28))

func _rake_at(h: float) -> Vector3:
	var feet := _ground_ahead(0.8)
	var out := _aim - feet
	out.y = 0.0
	if out.length() < 0.5:
		out = _ground_ahead(1.3) - feet
	var far := _aim + out.normalized() * 0.35
	return feet.lerp(far, h)

func _move_swept(dt: float) -> void:
	if _swept.is_empty():
		return
	var gx := cam.global_transform
	var mouth := gx * _mouth_at()
	var i := 0
	for s in _swept:
		var n := s.n as Node3D
		(n.get_node("Body") as GeometryInstance3D).set_instance_shader_parameter("retract", clampf(_t * 6.0, 0.0, 1.0))
		(n.get_node("Body") as GeometryInstance3D).set_instance_shader_parameter("crawl", 0.0)
		var p: Vector3 = s.p
		var b: Basis = s.b
		var fly := -1.0
		var sz := 1.0                      # in the grass they are drawn big; small enough for the bucket later
		if _act == "scoop":
			# into the bowl one after the other, then along with it
			var a := float(i) * 2.4
			var slot := Vector3(cos(a) * 0.026, 0.006 + 0.011 * float(i / 3), sin(a) * 0.026 + 0.012) * (0.4 if i == 0 else 1.0)
			var bowl := tool.global_transform * ((tool.get_meta("tip") as Vector3) + Vector3(0, 0.0, 0.055) + slot)
			var k := _ease((_t - 0.17 - 0.015 * i) / 0.1)
			p = p.lerp(bowl, k)
			b = b.rotated(Vector3.UP, k * float(s.r) * 0.3)
			sz = lerpf(1.0, 0.5, k)
			if _t > 0.54:
				fly = (_t - 0.54 - 0.012 * i) / 0.13
		elif _act == "rake":
			# dragged along once the tines have reached it, closer together with every pull
			var feet := _ground_ahead(0.8)
			var out := _rake_at(1.0) - feet
			var l := maxf(0.3, out.length())
			var d := out / l
			var side := Vector3(-d.z, 0, d.x)
			var v := p - feet
			var al := v.dot(d)
			var ac := v.dot(side)
			s["min"] = minf(float(s.get("min", al)), minf(al, _rake_h() * l - 0.05 + 0.05 * sin(float(s.r))))
			var gone := clampf((al - float(s.min)) / maxf(al, 0.2), 0.0, 1.0)
			ac = lerpf(ac, clampf(ac, -1.0, 1.0) * 0.16 + 0.05 * cos(float(s.r)), gone)
			var y := p.y
			p = feet + d * float(s.min) + side * ac
			p.y = lerpf(y, player.global_position.y + 0.012, gone) + absf(sin(gone * 9.0 + float(s.r))) * 0.012 * sin(gone * PI)
			b = b.rotated(Vector3.UP, gone * 3.0 * sin(float(s.r))).rotated(gx.basis.x, gone * 1.2 * cos(float(s.r)))
			if _t > 0.72:
				fly = (_t - 0.72 - 0.014 * i) / 0.14
		else:
			fly = 2.0
		if fly > 0.0:
			var from: Vector3 = s.get("up", p)
			s["up"] = from
			var k := clampf(fly, 0.0, 1.0)
			p = from.lerp(mouth + Vector3(0, -0.05, 0), k) + Vector3(0, 0.16 * sin(k * PI) * (1.0 if _act == "rake" else 0.15), 0)
			b = b.rotated(gx.basis.x, k * 4.0)
			sz = lerpf(sz, 0.42, k)
			if k >= 1.0:
				n.visible = false
		n.global_transform = Transform3D(b.scaled(Vector3.ONE * sz), p)
		i += 1
	if _act != "scoop" and _act != "rake":
		for s in _swept:
			(s.n as Node).queue_free()
		_swept = []
		_swept_ids = []
