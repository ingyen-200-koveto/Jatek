class_name FpView
extends Node3D
## What you see of yourself. The bucket hangs from the left fist and swings with every step; the
## right hand holds the tool upright at our side, thumb on top. A snail goes into the bucket in one
## move: out to it, the fingers close, over the bucket, and it drops in. The scoop digs under the
## snails and is tipped out over the bucket, the rake drags them to your feet in two pulls, the net takes
## a whole patch with one swing, and the wire cage is pushed over them for as long as the key is down.
## Child of the camera. Positions called "camera space" are this node's own space.

const LAYER := 4                       # what we carry: lit by the headlamp's spill only
const HELD_LAYER := 8                  # the snail held up to the face has a light of its own
const HAND_K := 1.04                   # the hands on the gear, a little bigger than life
const PALM_K := 1.14                   # the bare right hand
const SNAIL_AT := Vector3(0.012, -0.016, -0.088)   # where in the palm the snail sits (hand space)
const PINCH_AT := Vector3(-0.024, -0.060, -0.143)  # between thumb and fingers (hand space)
const PALM_POS := Vector3(0.03, -0.135, -0.30)     # the palm held up with the snail on it
const HIP_POS := Vector3(0.26, -0.50, -0.22)       # where the empty right hand comes from, out of view
const ELBOW_L := Vector3(-0.34, -0.56, 0.02)       # the elbows, from the eyes
const ELBOW_R := Vector3(0.34, -0.52, 0.04)
const ELBOW_SACK := Vector3(-0.42, -0.42, -0.02)    # a sack is held up by its neck, thumb on top: the forearm nearly level
const POUR_ELBOW := Vector3(0.52, -0.34, -0.06)     # out to the side to turn the scoop over
const SHOULDER_R := Vector3(0.23, -0.30, 0.06)
const ELBOW_POLE := Vector3(0.30, -1.0, 0.25)
static var shoulder := SHOULDER_R      # it goes to our body's own when we look down on that (see update)
const PALM_ZOOM := 2.7                 # the snail on the palm is drawn this much bigger
const BUCKET_ZOOM := 1.7               # and this big when it drops in with the others
## The tool at rest: where the fist is, and which way it points. Upright, like a walking stick, so the wrist
## is straight and nothing hangs in front of what we look at.
const REST := {
	"csipesz": [Vector3(0.31, -0.255, -0.45), Vector3(0.02, 0.66, -0.75)],
	"kanal": [Vector3(0.355, -0.265, -0.47), Vector3(0.15, 0.82, -0.55)],
	"gereblye": [Vector3(0.365, -0.265, -0.48), Vector3(0.22, 0.90, -0.38)],
	"fogo": [Vector3(0.325, -0.262, -0.46), Vector3(0.05, 0.72, -0.69)],
	"halo": [Vector3(0.385, -0.270, -0.49), Vector3(0.27, 0.84, -0.47)],
	"gurito": [Vector3(0.375, -0.268, -0.48), Vector3(0.22, 0.80, -0.56)],
}
# one pick, in seconds at Gear.pace() 1: out to it, the fingers close, over the bucket, let go
const OUT := 0.15
const SHUT := 0.07
const OVER := 0.27
const OPEN := 0.05
const FALL := 0.11                     # from the fingers into the bucket
const BACK := 0.24
const POUR_ROLL := -1.75               # the scoop turned over: as far as a wrist and an elbow go
# the net: back to the right, across to the left low over the grass, up, over the bucket, turned out
const NET_BACK := 0.20
const NET_CUT := 0.52
const NET_OVER := 0.76
const NET_OUT := 1.06
const NET_WIDE := 1.25                 # how far to either side of the snail it goes
const NET_SPAN := 1.72                 # (not so far to the left that the arms would cross)
const NET_ROLL := -PI * 0.5            # its opening towards the left ...
const NET_POUR := -2.55                # ... and down
# the wire cage
const CAGE_FAR := 1.16                 # how far off the eye it is drawn
const CAGE_MOST := 7                   # snails in it before it is emptied
const CAGE_EMPTY := 0.78               # and how long that takes
const CHEST := Vector3(0.0, -0.865, -0.215)        # where the bottom of a bag on the chest is, from the eyes
const CHEST_OWN := -0.06               # how far back, once we look down on ourselves
var player: Player
var cam: Camera3D

# the left hand
var cont: Node3D                       # the container in view (none for the back basket and the wagon)
var lhand: FpHand
var _base := Vector3.ZERO              # the left fist, from the eyes (turns with us, half follows the pitch)
var _scale := 0.72
var _yaw := 0.12                       # the handle runs across, under the four fingers
var _bar := "wood"
var _worn := false                     # it is a bag on the chest: no hand has to hold it
var _hang := 0.3                       # from the fist to the container's bottom
var _mouth := Vector3(0, 0.26, 0)      # the middle of its opening
var _swing := Swing.new()
var _face := 0.0                       # the way the handle points, a little behind our turns
var _walked := Vector3.ZERO            # where we were
var _drift := Vector3.ZERO             # how far we have come, slowed down for the swinging
var _dip := 0.0                        # the bucket is held out lower for the rake
var _open := 0.0                       # the sack's mouth: 0 shut in the fist .. 1 open for what goes in

# the right hand
var hand: FpHand                       # the bare hand
var tool: Node3D
var tool_hand: FpHand
var _tool_id := ""
var _act := ""                         # pick, scoop, rake, net, roll, empty, back, or nothing
var _t := 0.0
var _at := Transform3D()               # where the tool or the bare hand is now (camera space)
var _from := Transform3D()             # and where it was when this move began
var _elbow := ELBOW_R
var _aim := Vector3.ZERO               # the snail we reach for (world)
var _squeeze := 0.0                    # the tongs: 0 open .. 1 shut
var _fidget := 8.0                     # nobody can hold tongs without clicking them now and then

# the snail on its way
var snail: Node3D
var _snail_from := Transform3D()       # where it sat in the grass (world)
var _snail_mm := 30.0
var _snail_shape := "roman"
var _snail_s0 := 1.0                   # its size at the fingertips, to look as big as it did down there
var _snail_x := Transform3D()          # where it was when it left the fingers (camera space)
var _held := false                     # the fingers have closed on it
var _fall := -1.0                      # >= 0 while it drops
var _dropped := false
var _bag := Swing.new()                # the net's bag, hanging from its hoop
var _roll_on := false                  # the key is down: the cage goes over the grass
var _roll_to := Vector3.INF            # where (world), a little behind the look
var _roll_was := Vector3.INF
var _turned := 0.0                     # how far the cage has gone round
var _caged := 0                        # and how many are in it
var _swept: Array = []                 # snails on their way with the scoop, the rake, the net or the cage
var _gone_ids: Array = []              # the ones we have hidden in the grass, should the host say no

var _fill := [0.0, 0]
var _fill_waits := false               # the last snail is still in the air
var _wall_k := 0.0                     # 0..1: how close a wall is in front (the gear is pulled in)
var _key := ""
var stow := 0.0                        # 0..1: the gear put aside while we read the map (player.gd)
var fling := 0.0                       # 0..1: both arms on their way up and out of view: the boots have just gone
var pulling := false                   # our left hand is on the handcart, the bucket hangs in front of it
var _stowed := false
var garden: FpGarden                   # the right hand with lettuce or the watering can
var carry: FpCarry                     # and with the golden snail
var pair: FpPair                       # both of them, when two of us do something together
var ride: FpRide                       # and at the oars or the handcar's beam
var _tugged: Callable                  # somebody has hold of our bucket: -> where they pull it (world)
var _tug_t := -1.0
var _came: Array = []                  # our bucket on its way back to us: [from where (world), 1 there .. 0 here]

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
	pair = FpPair.new()
	pair.v = self
	add_child(pair)
	ride = FpRide.new()
	ride.v = self
	add_child(ride)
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
	pair.refresh_look()
	ride.refresh_look()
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
	_roll_on = false
	_caged = 0
	_bag.reset()
	_bag.limit = 2.4
	_bag.damp = 5.0
	_drop_all()
	hand.visible = false
	var c := Gear.container()
	var kind := String(c.kind)
	_worn = kind == "front"
	if _worn:
		cont = Gear.container_model(Gear.container_tier(), true)
		Gear.bell_on(cont)
		_bar = "wood"
		_scale = 0.86
		_mouth = Vector3(0.0, 0.36, 0.035)
		cont.top_level = true
		add_child(cont)
	if kind == "hand" or kind == "sack":
		cont = Gear.held_model(Gear.container_tier(), true)
		Gear.bell_on(cont)
		_bar = String(cont.get_meta("bar"))
		_yaw = 0.12
		_open = 0.0
		match String(c.id):
			"kosar":
				_scale = 0.62
				_base = Vector3(-0.25, -0.15, -0.55)
				_mouth = Vector3(0, 0.2, 0)
			"zsak":
				# by its gathered neck, hanging; the mouth falls open towards the other hand and a little towards us
				_scale = 0.62
				_base = Vector3(-0.23, -0.17, -0.50)
				_mouth = Vector3(0.15, float(cont.get_meta("grip")) + 0.04, 0)
				_yaw = -0.40
			_:
				_scale = 0.72
				_base = Vector3(-0.23, -0.16, -0.5)
				_mouth = Vector3(0, 0.26, 0)
		_hang = float(cont.get_meta("grip")) * _scale
		cont.top_level = true
		add_child(cont)
		_swing.reset()
		_swing.damp = 1.5 if _bar != "neck" else 2.6
		_swing.limit = 0.42 if _bar != "neck" else 0.26
	# with a basket on the back the left hand is empty, until it takes the handcart
	lhand = FpHand.make(true, _look())
	lhand.size = HAND_K
	lhand.top_level = true
	add_child(lhand)
	lhand.pose(_bar if cont else "wood", true)
	lhand.visible = cont != null and not _worn
	if Gear.tool_tier() > 0:
		tool = Gear.tool_model(Gear.tool_tier())
		_tool_id = String(Gear.tool().id)
		add_child(tool)
		_at = _tool_rest(Vector3.ZERO)
		tool.transform = _at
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
	if not on and lhand and cont:
		lhand.pose(_bar)
	if cont:
		cont.visible = not on and (_worn or not (_stowed or pulling))
		_swing.reset()
	if lhand:
		lhand.visible = not on and cont != null and not _worn and not _stowed and not pulling

## Where the handle of our own bucket is (world), for a hand that is after it.
func grip_at() -> Vector3:
	return lhand.global_position if lhand and cont and cont.visible and not _worn else cam.global_transform * Vector3(-0.22, -0.55, -0.35)

## Somebody takes the bucket out of our hand: a tug towards them, then the fist is empty and opens.
func robbed(towards: Callable) -> void:
	_tugged = towards
	_tug_t = 0.0

## It is ours again: from there (world) into our hand.
func got_back(from: Vector3) -> void:
	_tug_t = -1.0
	_came = [from, 1.0]
	set_lost(false)

## The left hand takes the handcart's grip or lets go of it.
func set_pulling(on: bool) -> void:
	if pulling != on:
		pulling = on
		set_lost(player.bucket_lost)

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
	shoulder = SHOULDER_R
	if player.own.k > 0.0:
		shoulder = SHOULDER_R.lerp(cam.global_transform.affine_inverse() * player.own.shoulder(1), player.own.k)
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
	var away := stow > 0.97 or fling > 0.99
	if away != _stowed:
		_stowed = away
		set_lost(player.bucket_lost)
		for n in [tool, tool_hand]:
			if n:
				(n as Node3D).visible = not away
	if player.crouching:
		off.y -= 0.06
	if _tug_t >= 0.0:
		_tug_t += dt
	if cont and _bar == "neck":
		_mouth_opens(dt)
	if cont and _worn:
		_wear(dt)
	elif cont and not pulling:
		_carry(dt, off + player.jump.hand(0) + Vector3(-0.20, 0.46, 0.06) * fling)
		_let_go_of_it()
	var out := maxf(maxf(garden.aside(), carry.aside()), pair.aside())
	if tool and not _stowed:
		tool.visible = out < 0.97
		tool_hand.visible = tool.visible
	_right(dt, off + player.jump.hand(1) + Vector3(0.10, -0.62, 0.14) * out + Vector3(0.24, 0.52, 0.08) * fling)
	_drop(dt)
	garden.update(dt, off)
	carry.update(dt, off)
	pair.update(dt, off)
	ride.update(dt)
	_move_swept()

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
	var sack := _bar == "neck"
	if sack:
		# held up a little to what goes in
		arm += Vector3(0.03, 0.03, 0.0) * _ease(_open)
	var g := eye + yb * (Basis(Vector3.RIGHT, player.pitch * 0.55) * _base + off + arm)
	var ground := player.global_position.y
	g.y = maxf(g.y, ground + _hang + 0.004)
	if _tug_t >= 0.0 and _tugged.is_valid():
		# a hand has closed on the handle and pulls
		var pull := (_tugged.call() as Vector3) - g
		g += pull.normalized() * 0.075 * _ease((_tug_t - Pair.REACH) / Pair.TUG)
	if not _came.is_empty():
		_came[1] = float(_came[1]) - dt / Pair.HOME
		if float(_came[1]) <= 0.0:
			_came = []
		else:
			g = g.lerp(cam.global_transform * _sight(_came[0], 0.70), _ease(float(_came[1])))
	# setting off and stopping would throw the bucket about, this close: half of it is plenty
	if _swing.resting():
		_walked = eye
		_drift = Vector3.ZERO
		_face = player.yaw
	var way := eye - _walked
	_walked = eye
	if way.length() < 1.0:
		_drift += Vector3(way.x * 0.6, way.y * 0.8, way.z * 0.6)
	var dir := _swing.step(g - _drift, _hang, dt, ground - _drift.y)
	_face = lerp_angle(_face, player.yaw, 1.0 - exp(-10.0 * dt))
	_face = player.yaw + clampf(angle_difference(player.yaw, _face), -0.45, 0.45)
	var y := -dir
	var x := Basis(Vector3.UP, _face + _yaw) * Vector3.RIGHT
	x = (x - y * x.dot(y)).normalized()
	cont.global_transform = Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * _scale), g + dir * _hang)
	if sack:
		# all of them round the gathered neck, the thumb on top
		lhand.hold(g, -y, eye + yb * (Basis(Vector3.RIGHT, player.pitch * 0.45) * ELBOW_SACK + off * 0.5), _bar)
		return
	# four fingers under the handle, the thumb over it, the little finger outwards
	lhand.hold(g, -x if x.dot(yb.x) > 0.0 else x, eye + yb * (Basis(Vector3.RIGHT, player.pitch * 0.35) * ELBOW_L + off * 0.5), _bar)

## The orchard bag on the chest: it goes where we go, rides on the steps, and is seen when we look down.
func _wear(_dt: float) -> void:
	var yb := Basis(Vector3.UP, player.yaw)
	var step := player._bob
	var m := player.moving * (1.6 if player.sprinting else 1.0)
	var down := clampf(-player.pitch, 0.0, 1.2)
	# bending over what is at our feet, the chest comes forward and the bag hangs away from it
	var at := CHEST + Vector3(sin(step) * 0.006 * m, -absf(cos(step)) * 0.010 * m, -0.06 * down)
	at.z = lerpf(at.z, CHEST_OWN, player.own.k)
	var lean := Basis(Vector3.RIGHT, 0.10 + 0.012 * sin(step * 2.0) * m)
	cont.global_transform = Transform3D((yb * Basis(Vector3.UP, PI) * lean.inverse()).scaled(Vector3.ONE * _scale), cam.global_position + yb * at)

## The fist lets half of the sack's neck go for whatever is on its way in, and gathers it again.
func _mouth_opens(dt: float) -> void:
	var on := false
	match _act:
		"pick":
			on = _t > OUT * 0.6
		"scoop":
			on = _t > 0.24
		"rake":
			on = _t > 0.52
		"net":
			on = _t > NET_CUT
		"empty":
			on = true
	on = on or (snail != null and _fall >= 0.0)
	_open = move_toward(_open, 1.0 if on else 0.0, dt / (0.20 if on else 0.28) * (Gear.pace() if _act == "pick" else 1.0))
	Gear.open_mouth(cont, _ease(_open))

## The bucket is gone out of the left fist: it opens, and sinks out of view.
func _let_go_of_it() -> void:
	if _tug_t < 0.0 or lhand == null or not player.bucket_lost:
		return
	var u := (_tug_t - Pair.REACH - Pair.TUG) / 0.42
	if u >= 1.0 or _stowed:
		_tug_t = -1.0
		lhand.visible = false
		return
	lhand.visible = visible
	lhand.pose("reach")
	lhand.global_position += cam.global_basis * Vector3(-0.05, -0.42, 0.10) * _ease(u)

## The left hand on the handcart's grip, once the cart has moved: we see it when we look down or turn round.
func hold_cart(grip: Node3D) -> void:
	if lhand == null or not pulling:
		return
	if grip == null:
		lhand.visible = false              # down in the mud: the drawbar has dropped
		return
	var at := grip.global_position
	var to := cam.global_transform.affine_inverse() * at
	lhand.visible = visible and to.z < 0.1 and not _stowed
	if not lhand.visible:
		return
	lhand.pose("wood")
	var yb := Basis(Vector3.UP, player.yaw)
	var ax := grip.global_basis.x.normalized()
	if ax.dot(yb.x) > 0.0:
		ax = -ax
	var sh := cam.global_position + yb * Vector3(-0.2, -0.32, 0.05)
	lhand.hold(at, ax, sh.lerp(at, 0.45) + yb * Vector3(-0.12, -0.04, 0.1), "wood")

## The middle of the container's opening in camera space, or where a snail goes when the container
## is behind us: over the shoulder into the back basket, back past the hip onto the handcart.
func _mouth_at() -> Vector3:
	if cont and cont.visible:
		return cam.global_transform.affine_inverse() * (cont.global_transform * _mouth)
	if String(Gear.container().kind) == "back":
		return Vector3(0.30, 0.03, 0.02)
	if _worn:
		return Vector3(0.0, -0.52, -0.20)
	return Vector3(0.36, -0.40, 0.08)

## The part of the opening we can see, on our right hand's side: the left fist hangs over its middle.
func _rim_at() -> Vector3:
	if cont and cont.visible and _bar == "neck":
		return _mouth_at()                 # beside the fist already
	return _mouth_at() + (Vector3(0.055, 0.0, 0.05) if cont and cont.visible and not _worn else Vector3.ZERO)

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

## The palm held up to the eyes with something on it (the golden snail, see FpCarry).
func _palm_up(age: float) -> Transform3D:
	var b := Basis(Vector3.UP, 0.46) * Basis(Vector3.RIGHT, 0.44) * Basis(Vector3.BACK, PI - 0.12)
	b = b.scaled(Vector3.ONE * PALM_K)
	return Transform3D(b, PALM_POS + Vector3(0, sin(age * 1.3) * 0.0025, 0) - b * Vector3(-0.002, -0.014, -0.072))

## Where the right elbow is for a wrist at w: the arm hangs from the shoulder, the elbow as low as it can,
## so the sleeve always comes up from below, never across the view.
static func _elbow_at(w: Vector3) -> Vector3:
	var d := w - shoulder
	var l := maxf(d.length(), 0.12)
	d /= l
	var a := maxf(0.30, l * 0.505)                    # an arm that is too short stretches a little
	var c := l * 0.5
	var p := ELBOW_POLE - d * ELBOW_POLE.dot(d)
	return shoulder + d * c + p.normalized() * sqrt(maxf(0.0, a * a - c * c))

## The bare hand at the end of that arm with thumb and forefinger (or `own`) at p, thumb on top, the fingers
## bent in from the forearm by `flex`: the wrist never twists.
static func _arm_to(p: Vector3, flex: float, back := Vector3(0.70, 0.62, 0.35), own := PINCH_AT) -> Transform3D:
	var x := Transform3D(Basis(), p)
	for i in 3:
		var a := (x.origin - _elbow_at(x.origin)).normalized()
		var up := (back - a * back.dot(a)).normalized()
		x = _hand_at(a.rotated(a.cross(up).normalized(), -flex), up, p, own)
	return x

func _hip() -> Transform3D:
	var x := _arm_to(HIP_POS, 0.1, Vector3(0.3, 1.0, 0.1), SNAIL_AT)
	if player.own.k > 0.0:
		# from where it hangs at our side
		x = x.interpolate_with(cam.global_transform.affine_inverse() * player.own.hand(1), player.own.k)
	return x

## The tool with its grip at g, pointing along u (camera space); roll turns it about its shaft.
static func _tool_along(g: Vector3, u: Vector3, roll := 0.0) -> Transform3D:
	u = u.normalized()
	var x := u.cross(Vector3.UP).normalized() if absf(u.y) < 0.995 else Vector3.RIGHT
	var b := Basis(x, x.cross(u), -u)
	if roll != 0.0:
		b = Basis(u, roll) * b
	return Transform3D(b, g)

## How the tool rests in the right fist, rocking a little with the steps.
func _tool_rest(off: Vector3) -> Transform3D:
	var s := player._bob
	var m := player.moving * (1.5 if player.sprinting else 1.0)
	var r: Array = REST[_tool_id]
	var p: Vector3 = r[0]
	var u: Vector3 = r[1]
	u += Vector3(-cos(s) * 0.012, 0.0, sin(s) * 0.05) * m
	return _tool_along(p + off + Vector3(-cos(s) * 0.004, -absf(sin(s)) * 0.010, -sin(s) * 0.012) * m, u)

## The tool with its working end at p (camera space), the shaft coming from around `from`.
func _tool_to(p: Vector3, from: Vector3, roll := 0.0) -> Transform3D:
	var tip: Vector3 = tool.get_meta("tip")
	var x := _tool_along(Vector3.ZERO, p - from)
	x.basis = x.basis * Basis(Vector3.RIGHT, -atan2(tip.y, -tip.z))
	if roll != 0.0:
		x.basis = Basis((p - from).normalized(), roll) * x.basis
	x.origin = p - x.basis * tip
	return x

## The right hand has something to do already.
func busy() -> bool:
	return not _act in ["", "back"] or garden.busy() or carry.busy() or pair.busy()

func _begin(act: String) -> void:
	_act = act
	_t = 0.0
	if tool == null and not hand.visible:
		_at = _hip()
	_from = _at

## Out for this snail and into the bucket with it, all in one go. Its double flies; the real one is hidden
## until the host has said whether it is ours.
func pick(sn: Snail) -> void:
	_drop_all()
	_aim = sn.global_position
	_snail_mm = sn.mm
	_snail_shape = Snail.shape_of(sn.species)
	snail = Snail.make_model(sn.mm, sn.species, sn.seed_v, true)
	snail.top_level = true
	add_child(snail)
	Gear.no_shadows(snail, 1)
	_snail_from = sn.global_transform
	snail.global_transform = _snail_from
	sn.visible = false
	_gone_ids = [sn.id]
	_fill_waits = true
	_dropped = false
	_held = false
	_begin("pick")

## The host gave us the golden one: it stays in the hand.
func take(d: Dictionary) -> void:
	carry.take(d)

func let_go() -> void:
	if carry.busy():
		carry.let_go()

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
		_gone_ids.append(sn.id)
		sn.visible = false
	_begin(String({"gereblye": "rake", "halo": "net"}.get(_tool_id, "scoop")))

## The wire cage goes down onto the grass (on), or is lifted off it to be emptied.
func roll(on: bool) -> void:
	if on == _roll_on:
		return
	_roll_on = on
	if on:
		_drop_all()
		_caged = 0
		_dropped = true
		_roll_was = Vector3.INF
		_begin("roll")
	elif _act == "roll":
		_begin("empty" if _caged > 0 else "back")

## Where the cage is on the ground now (world), INF while it is not down.
func rolls_at() -> Vector3:
	return _roll_was if _act == "roll" and _t > 0.17 and _roll_on else Vector3.INF

func cage_full() -> bool:
	return _caged >= CAGE_MOST

## The cage has gone over this one: the wires spring apart, and it is inside.
func roll_in(sn: Snail) -> void:
	var m := Snail.make_model(sn.mm, sn.species, sn.seed_v)
	m.top_level = true
	add_child(m)
	Gear.no_shadows(m, 1)
	m.global_transform = sn.global_transform
	_swept.append({"n": m, "p": sn.global_position, "b": sn.global_basis, "r": randf() * TAU, "in": 0.0, "id": sn.id})
	_gone_ids.append(sn.id)
	sn.visible = false
	_dropped = false
	_fill_waits = true
	_caged += 1

## That one was not ours after all (somebody else had it, or it does not fit).
func roll_out(id: int, field: SnailField) -> void:
	var s := field.get_snail(id)
	if s and s.state == Snail.State.CRAWL:
		s.visible = true
	_gone_ids.erase(id)
	for q in _swept:
		if int(q.get("id", 0)) == id:
			(q.n as Node).queue_free()
			_swept.erase(q)
			_caged = maxi(0, _caged - 1)
			break

## The host said no: somebody was quicker, or it does not fit. What is still there lies in the grass again.
func failed(field: SnailField) -> void:
	for id in _gone_ids:
		var s := field.get_snail(id)
		if s and s.state == Snail.State.CRAWL:
			s.visible = true
	_drop_all()
	_apply_fill()
	if _act != "":
		_begin("back")

func _drop_snail() -> void:
	_fall = -1.0
	if snail:
		snail.queue_free()
		snail = null

func _drop_all() -> void:
	if snail and _fall >= 0.0:
		_land()
	_drop_snail()
	for s in _swept:
		(s.n as Node).queue_free()
	_swept = []
	_gone_ids = []

## It has fallen in: now it shows in the heap, and the bucket feels it.
func _land() -> void:
	if _dropped:
		return
	_dropped = true
	_apply_fill()
	if cont and cont.visible:
		_swing.push(Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.12, 0.12)))
	player.landed()

func _right(dt: float, off: Vector3) -> void:
	_t += dt * (Gear.pace() if _act == "pick" else 1.0)
	var x := _at
	var elbow := ELBOW_R
	match _act:
		"pick":
			x = _pick()
			if tool:
				elbow = shoulder + (Vector3(0.09, -0.10, -0.02) if _t < OUT + SHUT else Vector3(0.36, -0.16, -0.06))
			else:
				elbow = _elbow_at(x.origin)
			if _t >= OUT + SHUT + OVER + OPEN:
				_at = x
				_begin("back")
		"back":
			var k := _ease(_t / BACK)
			x = _from.interpolate_with(_tool_rest(off) if tool else _hip(), k)
			_squeeze = move_toward(_squeeze, 0.0, dt * 6.0)
			if k >= 1.0:
				_act = ""
		"scoop":
			x = _scoop()
			elbow = POUR_ELBOW if _t > 0.46 else shoulder + Vector3(0.09, -0.10, -0.02)
		"rake":
			x = _rake()
			elbow = shoulder + Vector3(0.09, -0.10, -0.02)
		"net":
			x = _net()
			elbow = POUR_ELBOW if _t > NET_CUT + 0.1 else shoulder + Vector3(0.12, -0.10, -0.02)
		"roll":
			x = _roll(dt)
			elbow = shoulder + Vector3(0.09, -0.10, -0.02)
		"empty":
			x = _empty()
			elbow = shoulder + Vector3(0.30, -0.14, -0.06)
		_:
			if tool:
				var r := _tool_rest(off)
				x = Transform3D(x.basis.orthonormalized().slerp(r.basis, minf(1.0, dt * 16.0)), x.origin.lerp(r.origin, minf(1.0, dt * 18.0)))
				_click(dt)
	_at = x
	_elbow = _elbow.lerp(elbow, 1.0 - exp(-16.0 * dt))
	if tool:
		tool.transform = x
		Gear.squeeze(tool, _squeeze)
		if tool.has_meta("net"):
			_hang_bag(dt)
		var gx := cam.global_transform * x
		tool_hand.hold(gx.origin, -gx.basis.z, cam.global_transform * _elbow, Gear.tool_bar(Gear.tool_tier()), gx.basis.y)
		if _tool_id == "csipesz":
			# the tongs open the way the thumb and the fingers do
			var ax := -gx.basis.z.normalized()
			var side := tool_hand.palm_side("tongs")
			tool.global_basis = Basis(side, ax.cross(side).normalized() * -1.0, -ax).orthonormalized()
	elif not carry.busy() and not garden.busy():
		hand.visible = _act != ""
		if _act != "":
			hand.transform = x
			if _act == "pick" and _t < OUT + SHUT + OVER:
				hand.pose("reach" if _t < OUT * 0.75 else "grab")
			else:
				hand.pose("reach" if _t < BACK * 0.5 else "rest")
			hand.aim(cam.global_transform * _elbow_at(x.origin))
	_place_snail()

## Where the hand (or the tool) is on its way out to the snail and over to the bucket.
func _pick() -> Transform3D:
	var spot := _sight(_aim, 1.0 if tool else 0.66)
	var there := _tool_to(spot, shoulder) if tool else _arm_to(spot, 0.10)
	if tool and _t < OUT + SHUT + OVER * 0.9:
		_squeeze = move_toward(_squeeze, _grip_k(_snail_s0 if _held else Snail.VIS_K * 0.6) if _t > OUT * 0.7 else 0.0, get_process_delta_time() * 14.0)
	if _t < OUT + SHUT:
		return _from.interpolate_with(there, _ease(_t / OUT))
	if not _held:
		_hold_it()
		_from = there
	var k := _ease((_t - OUT - SHUT) / OVER)
	var x := _from.interpolate_with(_over_bucket(), k)
	x.origin.y += 0.045 * sin(k * PI)
	if _t > OUT + SHUT + OVER * 0.9:
		_squeeze = move_toward(_squeeze, 0.0, get_process_delta_time() * 12.0)
		if snail and _fall < 0.0:
			_fall = 0.0
	return x

## Just over the opening, about to let go.
func _over_bucket() -> Transform3D:
	var m := _rim_at()
	var seen := cont != null and cont.visible
	var back := String(Gear.container().kind) == "back"
	if tool:
		if seen:
			# in from the right, at arm's length
			return _tool_to(m + Vector3(0.0, 0.06, 0.0), Vector3(0.53, -0.16, -0.22))
		# over the shoulder, or down past the hip
		return _tool_along(Vector3(0.30, -0.16, -0.30), Vector3(0.05, 0.72, 0.62)) if back else _tool_along(Vector3(0.35, -0.30, -0.24), Vector3(0.12, -0.62, 0.72))
	if seen:
		# over the rim, the palm down
		return _arm_to(m + Vector3(0.02, 0.05, 0.01), 0.55, Vector3(0.45, 0.85, 0.25))
	if back:
		return _hand_at(Vector3(0.05, 0.72, 0.66), Vector3(0.12, 0.55, -0.80), m, PINCH_AT)
	return _hand_at(Vector3(0.10, -0.66, 0.74), Vector3(0.95, 0.10, 0.20), m, PINCH_AT)

## How far the tongs (or the grabber's jaws) close on the snail at this size.
func _grip_k(zoom: float) -> float:
	if _tool_id == "fogo":
		return clampf(1.0 - _snail_mm / 1000.0 * zoom * 0.8 / (sin(Gear.JAW_OPEN) * 0.19), 0.0, 1.0)
	return clampf(1.0 - _snail_mm / 1000.0 * zoom * 0.8 / (Gear.TONGS_OPEN * 2.0 * 0.535), 0.0, 1.0)

## The fingers have closed on it: from here on it travels with the hand.
func _hold_it() -> void:
	_held = true
	if snail == null:
		return
	Gear.no_shadows(snail, LAYER)
	Game.play("pick", -3.0, randf_range(0.95, 1.08))
	var inv := cam.global_transform.affine_inverse()
	var far := maxf(0.3, (inv * _snail_from.origin).length())
	_snail_s0 = _sight(_snail_from.origin, 1.0 if tool else 0.66).length() / far * Snail.VIS_K

func _place_snail() -> void:
	if snail == null or _fall >= 0.0:
		return
	var body := snail.get_node("Body") as GeometryInstance3D
	body.set_instance_shader_parameter("crawl", 0.0)
	if not _held:
		snail.global_transform = _snail_from
		body.set_instance_shader_parameter("retract", clampf(_t / OUT, 0.0, 1.0))
		return
	body.set_instance_shader_parameter("retract", 1.0)
	var gx := cam.global_transform
	var k := _ease((_t - OUT - SHUT) / OVER)
	# the shell between the fingers, turning a little on the way
	var was := (gx.affine_inverse().basis * _snail_from.basis).orthonormalized()
	var look := Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.UP, PI * 0.5)
	var b := Basis(was.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), k))
	var zoom := lerpf(_snail_s0, BUCKET_ZOOM * 1.35, k)
	var at: Vector3
	if tool:
		at = _at * (tool.get_meta("tip") as Vector3) - b * (MeshLib.shell_pos(_snail_shape) * 0.8 * _snail_mm / 1000.0 * zoom)
	else:
		at = _at * PINCH_AT
	_snail_x = Transform3D(b.scaled(Vector3.ONE * _snail_mm / 1000.0 * zoom), at)
	snail.global_transform = gx * _snail_x

## Let go of, it drops into the bucket on its own, whatever the hand does next.
func _drop(dt: float) -> void:
	if snail == null or _fall < 0.0:
		return
	_fall += dt
	var q := clampf(_fall / FALL, 0.0, 1.0)
	var m := _rim_at() + Vector3(0, -0.06, 0)
	var at := _snail_x.origin.lerp(m, q)
	at.y = lerpf(_snail_x.origin.y, m.y, q * q)
	var s := lerpf(1.0, 1.0 / 1.35, q)
	snail.global_transform = cam.global_transform * Transform3D(_snail_x.basis.rotated(Vector3.RIGHT, q * 1.4).scaled(Vector3.ONE * s), at)
	if q >= 1.0:
		_land()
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
func _scoop() -> Transform3D:
	var near := _sight(_aim.move_toward(_ground_ahead(0.0), 0.16) + Vector3(0, 0.02, 0), 1.2)
	var under := _sight(_aim + Vector3(0, 0.015, 0), 1.26)
	var m := _rim_at() + Vector3(0.0, 0.065, 0.0)
	var from := shoulder + Vector3(0.05, 0.0, 0.1)
	if _t < 0.17:
		return _from.interpolate_with(_tool_to(near, shoulder), _ease(_t / 0.17))
	if _t < 0.28:
		return _tool_to(near.lerp(under, _ease((_t - 0.17) / 0.11)), shoulder)
	if _t < 0.50:
		var k := _ease((_t - 0.28) / 0.22)
		var p := under.lerp(m, k) + Vector3(0, 0.12 * sin(k * PI), 0)
		return _tool_to(p, shoulder.lerp(from, k))
	if _t < 0.66:
		if _t > 0.56:
			_land()
		return _tool_to(m, from, POUR_ROLL * _ease((_t - 0.50) / 0.1))
	_land()
	_at = _tool_to(m, from, POUR_ROLL)
	_begin("back")
	return _at

## Right out over them, then two pulls to your feet; a last flick sends them into the bucket.
func _rake() -> Transform3D:
	var h := _rake_h()
	var p := _sight(_rake_at(h) + Vector3(0, 0.02, 0), 1.32)
	if _t > 0.44 and _t < 0.54:
		p.y += 0.05 * sin((_t - 0.44) / 0.1 * PI)
	var to := _tool_to(p, shoulder, 0.07 * sin(_t * 26.0) * float(_t > 0.2 and _t < 0.8))
	if _t < 0.18:
		return _from.interpolate_with(to, _ease(_t / 0.18))
	if _t > 0.84:
		_land()
	if _t > 0.92:
		_at = to
		_begin("back")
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

# --- the net and the cage ------------------------------------------------------------------------------

## The net's bag hangs from its hoop and trails behind it.
func _hang_bag(dt: float) -> void:
	var g := cam.global_transform * _at
	var hoop := g * Vector3(0, 0, -0.80)
	var way := _bag.step(hoop, 0.30, dt)
	Gear.net_hang(tool, g.basis.orthonormalized().inverse() * way * (1.0 if _swept.is_empty() else 1.06))

## The end of the bag (world), where what is in it lies.
func _bag_end() -> Vector3:
	var g := tool.global_transform
	var b := tool.get_meta("net") as MeshInstance3D
	return g * (Vector3(0, 0, -0.80) + Vector3(b.get_blend_shape_value(0), b.get_blend_shape_value(1), b.get_blend_shape_value(2)) * Gear.NET_BAG * 0.80)

## 0 = out on the right .. 1 = all the way over on the left.
func _net_k() -> float:
	return _ease((_t - NET_BACK) / (NET_CUT - NET_BACK))

## Where the hoop is over the grass then (world).
func _net_at(k: float) -> Vector3:
	var yb := Basis(Vector3.UP, player.yaw)
	var side := 1.0 - NET_SPAN * k
	return _aim + yb * Vector3(NET_WIDE * side, 0.05 + 0.25 * side * side, 0.45 * side * side)

## From in front of us up past the right shoulder and down behind it, into what is carried there.
func _behind(first: Transform3D, q: float, roll_ := 0.0) -> Transform3D:
	var up := _tool_along(Vector3(0.44, -0.25, -0.44), Vector3(0.42, 0.88, -0.22), roll_)
	var back := _tool_along(Vector3(0.40, -0.12, -0.26), Vector3(0.24, 0.52, 0.82), roll_)
	if q < 0.55:
		return first.interpolate_with(up, _ease(q / 0.55))
	return up.interpolate_with(back, _ease((q - 0.55) / 0.45))

func _net() -> Transform3D:
	var from := shoulder + Vector3(0.10, 0.02, 0.06)
	var first := _tool_to(_sight(_net_at(0.0), 1.28), from, NET_ROLL)
	if _t < NET_BACK:
		return _from.interpolate_with(first, _ease(_t / NET_BACK))
	var k := _net_k()
	if _t < NET_CUT:
		return _tool_to(_sight(_net_at(k), 1.28), from, NET_ROLL)
	var last := _tool_to(_sight(_net_at(1.0), 1.28), from, NET_ROLL)
	if not (cont and cont.visible):
		var y := _behind(last, (_t - NET_CUT) / 0.42, NET_ROLL)
		if _t > NET_CUT + 0.46:
			_land()
		if _t > NET_CUT + 0.62:
			_at = y
			_begin("back")
		return y
	var m := _rim_at() + Vector3(0.02, 0.21, -0.02)
	var over := Vector3(0.50, -0.02, -0.18)
	if _t < NET_OVER:
		var q := _ease((_t - NET_CUT) / (NET_OVER - NET_CUT))
		var x := last.interpolate_with(_tool_to(m, over, NET_ROLL), q)
		x.origin.y += 0.05 * sin(q * PI)
		return x
	var u := _ease((_t - NET_OVER) / 0.14)
	var shake := Vector3(0, 0.022 * sin((_t - NET_OVER) * 42.0), 0) * u * (1.0 - _ease((_t - NET_OUT + 0.08) / 0.08))
	var out := _tool_to(m + shake, over, lerpf(NET_ROLL, NET_POUR, u))
	if _t > NET_OVER + 0.20:
		_land()
	if _t > NET_OUT:
		_at = out
		_begin("back")
	return out

## The cage on the grass where we look, pushed out and pulled back as one does.
func _roll(dt: float) -> Transform3D:
	var to := _look_down()
	_roll_to = to if _roll_to == Vector3.INF or _t < 0.02 else _roll_to.lerp(to, 1.0 - exp(-16.0 * dt))
	var ahead := Vector3(-sin(player.yaw), 0, -cos(player.yaw))
	var p := _roll_to + ahead * 0.30 * sin(maxf(0.0, _t - 0.16) * 6.4)
	p.y = player.world.floor_y(p.x, p.z)
	if _roll_was != Vector3.INF:
		var far := maxf(1.0, cam.global_position.distance_to(p))
		var gone := (p - _roll_was).dot(ahead)
		_turned -= gone * CAGE_FAR / far / Gear.CAGE_R
		if absf(gone) > 0.0004 and _t > 0.16:
			_rattle += absf(gone)
			if _rattle > 0.42:
				_rattle = 0.0
				Game.play("slide", -17.0, randf_range(1.25, 1.5))
	_roll_was = p
	Gear.cage_turn(tool, _turned, _caged_in())
	var x := _tool_to(_sight(p, CAGE_FAR), shoulder)
	return _from.interpolate_with(x, _ease(_t / 0.16)) if _t < 0.16 else x

var _rattle := 0.0

## So many have gone in between the wires already.
func _caged_in() -> int:
	var n := 0
	for s in _swept:
		if float(s["in"]) >= 1.0:
			n += 1
	return n

## The spot of grass we look at, near enough to roll over (world).
func _look_down() -> Vector3:
	var o := cam.global_position
	var d := -cam.global_basis.z
	var feet := player.global_position
	var l := 3.0
	if d.y < -0.05:
		l = (o.y - feet.y) / -d.y * Vector2(d.x, d.z).length()
	var p := feet + Vector3(-sin(player.yaw), 0, -cos(player.yaw)) * clampf(l, 1.05, 2.9)
	p.y = player.world.floor_y(p.x, p.z)
	return p

## Up over the bucket with it, and shaken until they have all dropped out.
func _empty() -> Transform3D:
	var m := _rim_at() + Vector3(0.0 if _worn else 0.085, 0.03, -0.02)
	var over := _tool_to(m, Vector3(0.46, -0.10, -0.20))
	var q := _ease(_t / 0.26)
	var x := _from.interpolate_with(over, q)
	x.origin.y += 0.06 * sin(q * PI)
	if not (cont and cont.visible):
		x = _behind(_from, _t / 0.40)
	if _t > 0.24:
		x.origin.y += 0.016 * sin((_t - 0.24) * 38.0) * (1.0 - _ease((_t - 0.60) / 0.12))
	var left := int(ceil(float(_caged) * (1.0 - clampf((_t - 0.28) / 0.30, 0.0, 1.0))))
	Gear.cage_turn(tool, _turned, mini(left, CAGE_MOST))
	if _t > 0.42:
		_land()
	if _t > CAGE_EMPTY:
		_caged = 0
		_at = x
		_begin("back")
	return x

func _move_swept() -> void:
	if _swept.is_empty():
		return
	var gx := cam.global_transform
	var mouth := gx * _rim_at()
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
			sz = lerpf(1.0, 0.40, k)
			if _t > 0.54:
				fly = (_t - 0.54 - 0.012 * i) / 0.13
		elif _act == "net":
			# in at the opening when the hoop comes by, and down into the end of the bag
			var side := (p - _aim).dot(Basis(Vector3.UP, player.yaw).x)
			if float(s["in"]) <= 0.0 and _t > NET_BACK and _net_k() >= clampf((1.0 - side / NET_WIDE) / NET_SPAN, 0.0, 0.94):
				s["in"] = 0.001
				s["up0"] = p
			if float(s["in"]) > 0.0:
				s["in"] = minf(1.0, float(s["in"]) + get_process_delta_time() / 0.07)
				var a := float(i) * 2.4
				var slot := _bag_end() + gx.basis * Vector3(cos(a) * 0.034, 0.012 * float(i / 3), sin(a) * 0.034) * (0.4 if i == 0 else 1.0)
				var k := _ease(float(s["in"]))
				p = p.lerp(slot, k)
				b = b.rotated(Vector3.UP, k * float(s.r))
				sz = lerpf(1.0, 0.40, k)
			if _t > NET_OVER + 0.09:
				fly = (_t - NET_OVER - 0.09 - 0.012 * i) / 0.13
		elif _act == "roll" or _act == "empty":
			# between the wires, then it is one of those that tumble in there
			s["in"] = minf(1.0, float(s["in"]) + get_process_delta_time() / 0.09)
			var k := _ease(float(s["in"]))
			p = p.lerp(tool.global_transform * (Gear.CAGE_AT + Vector3(0.05 * sin(float(s.r)), -0.06, 0.0)), k)
			b = b.rotated(gx.basis.x, -k * 1.5)
			sz = lerpf(1.0, 0.42, k)
			n.visible = k < 0.98
			if _act == "empty" and _t > 0.28:
				n.visible = true
				fly = (_t - 0.28 - 0.30 * float(i) / maxf(1.0, _swept.size())) / 0.12
				if fly < 0.0:
					n.visible = false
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
	if not _act in ["scoop", "rake", "net", "roll", "empty"]:
		for s in _swept:
			(s.n as Node).queue_free()
		_swept = []
