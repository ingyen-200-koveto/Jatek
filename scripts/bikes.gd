class_name Bikes
extends Node
## The team's bicycles, one for each of them: they stand by the path where the night begins, and stay where they are left.
## Whoever sits on one steers it and tells the others where it goes. Every machine works out the same body for the rider
## (body() below): the feet go round with the pedals, the hips rock on the saddle, a foot comes down when it stands. To
## get on, the bucket goes into the basket, a kick sends the stand up, a leg goes over the low frame. main.gd owns this
## and hands it the messages.

const N := 5
const ROW := Vector3(-4.95, 0.0, -2.55)            # where the first one stands at home, the others beside it
const GAP := 0.84
const ROW_YAW := 1.32

# how fast one gets on what (m/s), and how quickly it rolls out there without pedalling
const TOP := {"road": 7.0, "dirt": 6.2, "wood": 5.8, "grass": 5.2, "leaves": 4.8, "mud": 2.6}
const DRAG := {"road": 0.22, "dirt": 0.30, "wood": 0.30, "grass": 0.55, "leaves": 0.65, "mud": 2.0}
const PUSH := 2.5                      # what the legs give (m/s2)
const HARD := Vector2(1.55, 1.22)      # and with the sprint key: so much harder, so much faster
const BRAKE := 5.2
const BACK := 0.75                     # pushed backwards with a foot (m/s)
const GEAR := 0.74                     # so far it goes for every radian of the cranks (m)
const TURN := 0.66                     # how far the bars turn, standing (rad); at speed only as far as
const SIDE := 4.6                      # this much pull to the side allows (m/s2)
const FRONT_R := 0.20                  # the front wheel and the basket, for what they bump into
const STEP := 0.14                     # a kerb higher than this stops it

const READY := 1.05                    # the cranks for setting off: the right pedal ahead and up (rad)
const STOP_LEAN := 0.26                # standing, it leans over to the foot on the ground (rad)
const PAILED := -0.55                  # getting on begins here for who has a bucket in the hand (see MOUNT),
const EMPTY := 0.28                    # here for the others,
const ON := 1.36                       # and is over here
const ON_K := 1.1                      # how fast that clock goes, and getting off again
const OFF_K := 1.3
const BALL := 0.085                    # from the ankle to the ball of the foot, which is on the pedal
const SEAT := Vector3(0, 0.434, 0.014) # the hip joints, sitting
const OWN_BACK := Vector3(0, -0.09, 0.35)           # our own camera is so far behind our eyes: we see the bars and our hands on them
const ALONE := 240.0                   # so long after everybody has gone away it is back home (s)

## One bicycle.
class One:
	var node: Bike
	var at := Vector3.ZERO             # on the ground under its saddle
	var yaw := 0.0
	var v := 0.0
	var steer := 0.0
	var crank := READY
	var drive := 0.0                   # how hard the legs push, 0..1.5
	var rolled := 0.0
	var lean := Bike.REST
	var down := 1.0                    # the stand
	var slope := 0.0
	var foot := 1.0                    # 0..1: the left foot is on the ground
	var who := 0
	var side := -1                     # the foot that comes down, and the side one gets on from: -1 the left one, 1
	var way := PackedVector2Array()    # the few steps to where getting on begins (in its own space),
	var near := 0.0                    # how long they have been at it,
	var walk := 0.0                    # and how long it takes (s)
	var begin := EMPTY
	var t := ON                        # getting on: begin .. ON
	var off := false                   # getting off: t runs back
	var k := 0.0                       # 0..1: how much of their pose is ours by now
	var from_yaw := 0.0
	var net: Array = []                # what the rider's machine said last: [at, yaw]
	var idle := 0.0
	var pail: Node3D                   # the bucket in the basket
	var snd: AudioStreamPlayer3D
	var trod := 0.0
	var stuck := 0.0                   # how long it has not got anywhere (s)
	var rests := 0.0                   # and how long nobody has touched it

	func frame() -> Transform3D:
		return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, slope), at)

var m: Node                            # main.gd
var list: Array[One] = []
var _most := 1                         # so many of them have been wanted tonight
var least := 1                         # tests: so many in any case
var _world: World
var _send := 0.0
var _still := 9.0
var _was_yaw := 0.0
var _leave_it := false                 # we want to get off as soon as it stands
var _probe: PhysicsShapeQueryParameters3D
var _ai := Vector3.INF                 # tests: steer, go, sprint
var _bump_cd := 0.0
var _told := 0                         # how often we have been told the keys

func _rig(id: int) -> CharRig:
	if id == Net.me():
		return m.player.rig
	return (m.remotes[id] as RemotePlayer).rig if m.remotes.has(id) else null

## Which one this picker is on (-1: none).
func on(id: int) -> int:
	for i in list.size():
		if list[i].who == id:
			return i
	return -1

## How many there are: one for everybody.
func _count() -> int:
	_most = clampi(maxi(maxi(_most, least), Net.players.size()), 1, N)
	return _most

func snapshot() -> Array:
	var out: Array = []
	for o in list:
		out.append([o.at.x, o.at.z, o.yaw, o.who, o.side])
	return out

func load_state(l: Array) -> void:
	_setup()
	for i in mini(l.size(), list.size()):
		var q: Array = l[i]
		if q.size() < 4:
			continue
		var o := list[i]
		_put(o, Vector2(float(q[0]), float(q[1])), float(q[2]))
		if int(q[3]) != 0:
			_mount(i, int(q[3]), signi(int(q[4])) if q.size() > 4 else -1)
			o.near = o.walk
			o.t = ON
			o.k = 1.0
			_load(o)

func _put(o: One, p: Vector2, yaw: float) -> void:
	o.at = Vector3(p.x, _world.floor_y(p.x, p.y), p.y)
	o.yaw = yaw
	o.rests = 0.0
	o.v = 0.0
	o.net = []

## A new valley, or back to the start of the evening: all of them stand at home.
func clear() -> void:
	for i in list.size():
		if list[i].who != 0:
			_dismount(i, false)
	_leave_it = false
	_most = maxi(1, Net.players.size())
	_setup()
	for i in list.size():
		_home(list[i], i)

func _home(o: One, i: int) -> void:
	_put(o, Vector2(ROW.x, ROW.z - GAP * i), ROW_YAW)
	o.steer = [0.10, -0.06, 0.22, 0.04, 0.16][i]
	o.crank = [1.0, 2.6, 4.4, 0.4, 5.5][i]
	o.lean = Bike.REST
	o.down = 1.0
	o.foot = 1.0
	o.drive = 0.0
	o.idle = 0.0

func _setup() -> void:
	if m.world == _world and is_instance_valid(_world):
		return
	list.clear()
	_world = m.world
	if not _world is WorldValley:
		return
	for i in N:
		var o := One.new()
		o.node = Bike.new()
		o.node.build(i)
		_world.add_child(o.node)
		o.snd = AudioStreamPlayer3D.new()
		o.snd.stream = load("res://assets/sounds/bike_loop.wav")
		o.snd.unit_size = 3.0
		o.snd.max_distance = 32.0
		o.node.add_child(o.snd)
		list.append(o)
		_home(o, i)
		_world.interactables.append({"id": "bike:%d" % i, "pos": Vector3.ZERO, "r": 1.0, "prompt": "use_bike", "off": true})
	var ball := SphereShape3D.new()
	ball.radius = FRONT_R
	_probe = PhysicsShapeQueryParameters3D.new()
	_probe.shape = ball
	_probe.collision_mask = 1

# --- what the player does ---------------------------------------------------------------------------

func use(id: String) -> bool:
	if not id.begins_with("bike:"):
		return false
	var i := int(id.get_slice(":", 1))
	if i >= 0 and i < list.size():
		Net.to_host("bike_on", [i, _side(list[i], -1)])
	return true

func said(kind: String, _data: Variant) -> bool:
	if kind != "ride_off" or on(Net.me()) < 0:
		return false
	_leave_it = true
	return true

## Off at once, wherever it is: the walk is over.
func bail() -> void:
	var i := on(Net.me())
	if i >= 0:
		Net.to_host("bike_off", _where(list[i]))
		_dismount(i, false)

func left(id: int) -> void:
	var i := on(id)
	if i >= 0:
		_dismount(i, false)

func _where(o: One) -> Array:
	return [o.at.x, o.at.z, o.yaw, o.side]

## The side to get on or off: the one they think of first, if there is room for them (the left one, usually).
func _side(o: One, first: int) -> int:
	return first if _room(o, first) or not _room(o, -first) else -first

func _room(o: One, side: int) -> bool:
	for z: float in [-0.10, -0.42]:
		var q := o.at + Basis(Vector3.UP, o.yaw) * Vector3(0.40 * side, 0, z)
		var y := _world.floor_y(q.x, q.z)
		if absf(y - o.at.y) > 0.35 or _wet(q) > 0.35:
			return false
		_probe.transform.origin = Vector3(q.x, y + 0.52, q.z)
		_probe.exclude = [m.player.get_rid()]
		if not (m.player as Player).get_world_3d().direct_space_state.intersect_shape(_probe, 1).is_empty():
			return false
		for b in list:
			if b != o and b.node.visible and _from_bike(b, q) < 0.30:
				return false
	return true

## How far a spot is from the middle line of a bicycle.
func _from_bike(b: One, q: Vector3) -> float:
	var f := Vector2(-sin(b.yaw), -cos(b.yaw))
	var c := Vector2(b.at.x, b.at.z)
	return Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.z), c - f * 0.30, c + f * 0.62).distance_to(Vector2(q.x, q.z))

# --- the host decides, everybody follows ----------------------------------------------------------------

func on_msg(kind: String, from: int, data: Variant) -> bool:
	var host := Net.is_host()
	match kind:
		"bike_on":
			if host and typeof(data) == TYPE_ARRAY and (data as Array).size() >= 2 and int(data[0]) >= 0 and int(data[0]) < list.size() \
					and list[int(data[0])].who == 0 and not m.pairs._busy(from) and m.cart_by != from:
				Net.to_all("bike", [int(data[0]), from, 0.0, 0.0, 0.0, 1 if int(data[1]) > 0 else -1])
		"bike_off":
			var i := on(from)
			if host and i >= 0 and typeof(data) == TYPE_ARRAY and (data as Array).size() >= 4:
				Net.to_all("bike", [i, 0, float(data[0]), float(data[1]), float(data[2]), 1 if int(data[3]) > 0 else -1])
		"bike":
			if typeof(data) == TYPE_ARRAY and (data as Array).size() >= 6 and int(data[0]) >= 0 and int(data[0]) < list.size():
				var i := int(data[0])
				if int(data[1]) != 0:
					_mount(i, int(data[1]), int(data[5]))
				elif list[i].who != 0 and not list[i].off:
					if list[i].who != Net.me():
						_put(list[i], Vector2(float(data[2]), float(data[3])), float(data[4]))
						list[i].side = int(data[5])
					_get_down(i)
		"bike_home":
			if typeof(data) == TYPE_INT and data >= 0 and data < list.size() and list[data].who == 0:
				_home(list[data], data)
		"bike_at":
			if typeof(data) == TYPE_ARRAY and (data as Array).size() >= 8:
				var i := on(from)
				if i >= 0 and from != Net.me():
					var o := list[i]
					o.net = [Vector2(float(data[0]), float(data[1])), float(data[2])]
					o.v = clampf(float(data[3]), -2.0, 14.0)
					o.steer = clampf(float(data[4]), -TURN, TURN)
					if absf(angle_difference(o.crank, float(data[5]))) > 0.5:
						o.crank = float(data[5])
					o.drive = clampf(float(data[6]), 0.0, 1.5)
					o.side = 1 if int(data[7]) > 0 else -1
		_:
			return false
	return true

func _mount(i: int, id: int, side: int) -> void:
	_setup()
	var o := list[i]
	o.who = id
	o.side = side
	o.off = false
	o.k = 0.0
	o.foot = 1.0
	o.v = 0.0
	o.drive = 0.0
	o.idle = 0.0
	o.net = []
	o.begin = PAILED if side < 0 and _in_hand(id) else EMPTY
	o.t = o.begin
	var r := _rig(id)
	o.from_yaw = r.global_rotation.y if r else o.yaw
	_steps(o, m._picker_pos(id))
	if r:
		Pair.clear(r)
		r.play("idle", 0.2)
	if id != Net.me():
		return
	_leave_it = false
	_still = 0.0
	var p: Player = m.player
	p.pair_lock = "bike"
	p.pair_eye = Player.EYE
	p.paper.open(false)
	p.moving = 0.0
	p.wade = 0.0
	p.deep = 0.0
	_was_yaw = o.yaw
	p.view.ride.begin("bike", _hands.bind(o))
	if _told < 2:
		_told += 1
		m._show_hint("hint_bike", 9.0)

## The few steps to where getting on begins: straight there, or round the nearer end of the bicycle.
func _steps(o: One, from: Vector3) -> void:
	var a := o.frame().affine_inverse() * from if from != Vector3.INF else Vector3(o.side * 0.6, 0, 0)
	var p := Vector2(a.x, a.z)
	var r := Climb.row(MOUNT, o.begin)
	var to := Vector2(-o.side * r[1], r[3])
	o.way = PackedVector2Array([p, to])
	var box := Rect2(-0.30, -0.82, 0.60, 1.30)
	if _through(box, p, to):
		var best := INF
		for z: float in [-0.98, 0.66]:
			var w := PackedVector2Array([p])
			if p.x * o.side < 0.30:
				w.append(Vector2(-0.42 * o.side, z))
			w.append(Vector2(0.42 * o.side, z))
			w.append(to)
			if _long(w) < best:
				best = _long(w)
				o.way = w
	o.near = 0.0
	o.walk = clampf(_long(o.way) / 2.5, 0.10, 0.95)

static func _through(box: Rect2, a: Vector2, b: Vector2) -> bool:
	for n in 21:
		if box.has_point(a.lerp(b, n / 20.0)):
			return true
	return false

static func _long(w: PackedVector2Array) -> float:
	var l := 0.0
	for i in w.size() - 1:
		l += w[i].distance_to(w[i + 1])
	return l

## The rider gets off: over the low frame again, the stand goes down, the bucket comes out of the basket.
func _get_down(i: int) -> void:
	var o := list[i]
	o.off = true
	o.near = o.walk
	o.t = ON
	o.begin = PAILED if o.pail and o.side < 0 else EMPTY
	o.v = 0.0
	o.drive = 0.0

## And that is that: they stand beside it (or, `gently` false, it all happens at once).
func _dismount(i: int, gently: bool) -> void:
	var o := list[i]
	var id := o.who
	o.who = 0
	o.off = false
	o.t = ON
	o.v = 0.0
	o.drive = 0.0
	o.net = []
	_unload(o, id)
	var r := _rig(id)
	if r:
		if gently:
			Climb.let_go(r)
		else:
			r.arms.whole = null
			r.arms.letting = false
			Pair.clear(r)
		r.arms.bars = [null, null]
	if id != Net.me():
		if m.remotes.has(id):
			(m.remotes[id] as RemotePlayer).fixed = false
		return
	_leave_it = false
	var p: Player = m.player
	if p.pair_lock == "bike":
		p.pair_lock = ""
	p.pair_body = null
	p.pair_head = 1.0
	p.pair_eye = -1.0
	p.rig.rotation.y = 0.0
	p.view.ride.stop()
	p.velocity = Vector3.ZERO

## Whether they carry a bucket in the hand (what hangs on the back or in front does not go into the basket).
func _in_hand(id: int) -> bool:
	if m.mode != m.Mode.PLAY or String(Gear.container().kind) in ["back", "front"]:
		return false
	return not m.player.bucket_lost if id == Net.me() else m.remotes.has(id) and not (m.remotes[id] as RemotePlayer).lost

## It goes into the basket, and out again.
func _load(o: One) -> void:
	var id := o.who
	if o.pail or not _in_hand(id):
		return
	var b := Gear.tied_model(Gear.container_tier())
	var fill: float = m.player.bucket_kg / m.player.capacity() if id == Net.me() else (m.remotes[id] as RemotePlayer).fill_k
	Gear.set_fill(b, fill, int(fill * 60.0))
	o.pail = b
	o.node.load_basket(b)
	_carry_over(o)
	if id != Net.me():
		(m.remotes[id] as RemotePlayer).set_aside(true)

func _unload(o: One, id: int) -> void:
	if o.pail == null:
		return
	o.node.load_basket(null)
	o.pail = null
	if m.remotes.has(id):
		(m.remotes[id] as RemotePlayer).set_aside(false)

## Where the bucket is on its way from the hand into the basket.
func _carry_over(o: One) -> void:
	place(o, String(Gear.container().id) == "kosar")

static func place(o: One, long: bool) -> void:
	var b := o.pail
	var end := PI if long else PI / 2
	var rest := Transform3D(Basis(Vector3.UP, end), Bike.BASKET - Bike.HEAD)
	if o.begin == PAILED and o.t < -0.10:
		var q := Climb.row(PAIL, o.t)
		var hang := float(b.get_meta("grip", 0.4)) * 0.67
		var x := o.frame() * Transform3D(Basis(Vector3.UP, lerpf(PI, end, smoothstep(-0.42, -0.24, o.t))), Vector3(q[1], q[2] - hang, q[3]))
		rest = (o.node.bars.transform.affine_inverse() * o.node.transform.affine_inverse() * x).interpolate_with(rest, smoothstep(-0.24, -0.10, o.t))
	b.transform = rest.scaled_local(Vector3.ONE * 0.67)
	if b.has_meta("handle"):
		(b.get_meta("handle") as Node3D).rotation.x = 1.62 * (smoothstep(-0.07, 0.10, o.t) if o.begin == PAILED else 1.0)

# --- every frame ---------------------------------------------------------------------------------------

func step(dt: float) -> void:
	_setup()
	if list.is_empty() or dt <= 0.0:
		return
	var me := Net.me()
	_bump_cd -= dt
	var n := _count()
	for i in list.size():
		var o := list[i]
		o.node.visible = i < n or o.who != 0
		if o.who != 0:
			_getting_on(o, i, dt)
			if o.who == 0:
				_stands(o, dt)
			elif o.who == me:
				_drive(o, dt)
			else:
				_follow(o, dt)
			_legs(o, dt)
			o.rests = 0.0
		else:
			_stands(o, dt)
			if Net.is_host():
				_forgotten(o, i, dt)
			o.rests += dt
		if o.rests < 1.5:
			_place(o)
		if o.who != 0:
			_rider(o, i, dt)
		_sound(o, dt)
	_offers(n)
	_not_through(n)

## Both wheels on the ground, and it leans the way it leans just now.
func _place(o: One) -> void:
	var f := Vector3(-sin(o.yaw), 0, -cos(o.yaw))
	var a := o.at - f * Bike.REAR
	var b := o.at - f * Bike.FRONT
	var ya := _world.floor_y(a.x, a.z)
	var yb := _world.floor_y(b.x, b.z)
	if absf(yb - ya) > 0.42:
		ya = _world.floor_y(o.at.x, o.at.z)      # (one of them would be up on something: not really)
		yb = ya
	var deep := 0.05 * _world.deep_mud(o.at.x, o.at.z)
	o.slope = atan2(yb - ya, Bike.BASE)
	o.at.y = lerpf(ya, yb, Bike.REAR / Bike.BASE) - deep
	# setting off, the first strokes go a little this way and that
	var wob := 0.10 * sin(o.rolled * 4.2) * (1.0 - smoothstep(0.6, 2.6, absf(o.v))) * minf(1.0, o.drive) * (1.0 - o.foot)
	o.node.pose(o.frame(), o.lean + wob * 0.35, o.steer + wob, o.rolled, o.crank, o.down)
	var lit := clampf(absf(o.v) / 2.2, 0.0, 1.0) * _world.night_factor() if o.who != 0 else 0.0
	o.node.shine(lit)

func _stands(o: One, dt: float) -> void:
	o.v = 0.0
	o.drive = 0.0
	o.foot = 1.0
	o.down = move_toward(o.down, 1.0, dt * 5.0)
	o.lean = lerpf(o.lean, Bike.REST, 1.0 - exp(-9.0 * dt))

## Nobody has been near it for a long time: it is back home for whoever wants one.
func _forgotten(o: One, i: int, dt: float) -> void:
	var home := Vector3(ROW.x, 0, ROW.z - GAP * i)
	if Vector2(o.at.x - home.x, o.at.z - home.z).length() < 6.0:
		o.idle = 0.0
		return
	o.idle += dt
	if o.idle < ALONE:
		return
	for id: int in Net.players:
		var a := m._picker_pos(id) as Vector3
		if a.distance_to(o.at) < 60.0 or a.distance_to(home) < 30.0:
			return
	o.idle = 0.0
	Net.to_all("bike_home", i)

# --- riding --------------------------------------------------------------------------------------------

## Getting on, and off again.
func _getting_on(o: One, i: int, dt: float) -> void:
	if o.near < o.walk:
		o.near = minf(o.walk, o.near + dt)
		return
	var was := o.t
	if o.off:
		o.t = maxf(o.begin, o.t - dt * OFF_K)
	else:
		o.t = minf(ON, o.t + dt * ON_K)
	if was == ON and not o.off:
		return
	if not o.off and (o.begin == PAILED or o.t > 0.30):
		_load(o)
	if o.pail:
		_carry_over(o)
		if (was < -0.10) != (o.t < -0.10):
			Game.play_at("clink", o.node.global_transform * Vector3(0, 0.45, -0.58), self, -13.0, 0.72)
	# the stand: a kick, and it is up (or down)
	o.down = 1.0 - smoothstep(0.52, 0.60, o.t)
	if (was < 0.57) != (o.t < 0.57):
		Game.play_at("bike_stand", o.at + Vector3(0, 0.15, 0), self, -8.0, randf_range(0.95, 1.05))
	o.lean = _leaning(o)
	o.foot = 1.0
	for at: float in [0.08, 0.27, 1.02]:
		if (was < at) != (o.t < at):
			Game.play_at("step_%s%d" % ["grass" if _soft(o.at) else "road", randi_range(1, 6)], o.at, self, -10.0, randf_range(0.95, 1.05))
	if o.off and o.t <= o.begin:
		_dismount(i, true)

## How far over it leans while somebody gets on: from its stand to the foot on the ground.
static func _leaning(o: One) -> float:
	return lerpf(Bike.REST, -float(o.side) * Climb.row(MOUNT, o.t)[9], smoothstep(0.42, 0.60, o.t))

func _soft(p: Vector3) -> bool:
	return not _world.surface(p.x, p.z) in ["road", "dirt", "wood"]

## The one we ride ourselves: the keys, the ground, and whatever stands in the way.
func _drive(o: One, dt: float) -> void:
	var p: Player = m.player
	var go := Vector2.ZERO
	var hard := false
	if p.enabled and not p.hands_off and not get_tree().paused:
		go = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		hard = Input.is_action_pressed("sprint")
	if _ai != Vector3.INF:
		go = Vector2(_ai.x, _ai.y)
		hard = _ai.z > 0.5
	if o.t < ON or o.off:
		go = Vector2.ZERO
	if _leave_it and not o.off and o.t >= ON:
		if absf(o.v) > 0.35:
			go.y = 0.0
			o.v = move_toward(o.v, 0.0, BRAKE * dt)
		else:
			o.v = 0.0
			go = Vector2.ZERO
			var s := _side(o, o.side)
			if s != o.side:
				o.side = s                 # no room on this side: over to the other foot
				o.foot = 0.0
			elif o.foot > 0.96:
				_leave_it = false
				Net.to_host("bike_off", _where(o))
				_get_down(on(Net.me()))    # (we do not wait for the answer)
				go = Vector2.ZERO
	var surf := _world.surface(o.at.x, o.at.z)
	var deep := _world.deep_mud(o.at.x, o.at.z)
	var wet := _wet(o.at)
	var top: float = TOP.get(surf, 5.2)
	var drag: float = DRAG.get(surf, 0.5)
	if deep > 0.02:
		top = lerpf(top, 1.3, deep)
		drag = lerpf(drag, 4.0, deep)
	if wet > 0.03:
		top = lerpf(top, 1.6, clampf(wet / 0.25, 0.0, 1.0))
		drag += 6.0 * clampf(wet / 0.3, 0.0, 1.0)
	top *= (1.0 + Game.FAST_K * Game.skill_lv("fast")) * p.adm_speed
	var want := clampf(-go.y, 0.0, 1.0)
	if hard:
		top *= HARD.y
	o.drive = move_toward(o.drive, want * (HARD.x if hard else 1.0), dt * 5.0)
	var a := 0.0
	if go.y > 0.15:
		# the brake; standing, a foot pushes it back
		if o.v > 0.1:
			a = -minf(BRAKE * go.y, o.v / dt)
		else:
			a = clampf((-BACK * go.y - o.v) / dt, -2.2, 2.2)
	elif want > 0.05 and o.v < top:
		a = PUSH * o.drive * p.adm_speed * minf(1.0, 1.6 * (1.0 - maxf(o.v, 0.0) / top))
	if o.v > top:
		a -= minf((o.v - top) * 2.4, 7.0)
	if o.v != 0.0 and go.y <= 0.15:
		a -= signf(o.v) * minf(drag * (0.6 + 0.12 * absf(o.v)), absf(o.v) / dt)
	if o.foot < 0.5 or absf(o.v) > 0.3:
		a -= 9.8 * sin(o.slope) * 0.55
	o.v = clampf(o.v + a * dt, -1.6, 16.0)
	if want <= 0.05 and absf(o.v) < 0.12 and go.y <= 0.15:
		o.v = 0.0
	# the bars: slower and less the faster it goes
	var most := minf(TURN, atan(Bike.BASE * SIDE / maxf(0.01, o.v * o.v)))
	var to := -go.x * most
	var quick := lerpf(3.4, 1.0, clampf(absf(o.v) / 6.0, 0.0, 1.0))
	o.steer = move_toward(clampf(o.steer, -most, most), to, dt * quick)
	var left_ := absf(o.v) * dt
	var parts := clampi(ceili(left_ / 0.12), 1, 10)
	for n in parts:
		if o.v != 0.0 and not _roll(o, dt / parts):
			break
	_wheels(o, dt)
	_send += dt
	_still = 0.0 if o.v != 0.0 or o.steer != 0.0 else _still + dt
	if _send > 1.0 / 15.0 and _still < 1.0:
		_send = 0.0
		Net.stream("bike_at", [o.at.x, o.at.z, o.yaw, o.v, o.steer, o.crank, o.drive, o.side])

## How deep the water is there (a bridge or a boardwalk is dry).
func _wet(p: Vector3) -> float:
	return _world.water_depth(p.x, p.z) if _world.floor_y(p.x, p.z) <= _world.ground_y(p.x, p.z) + 0.01 else 0.0

## One little bit of the way: the back wheel follows the front one, the front one goes where it points. False: it stands.
func _roll(o: One, dt: float) -> bool:
	var p: Player = m.player
	var f := Vector3(-sin(o.yaw), 0, -cos(o.yaw))
	var rear := o.at - f * Bike.REAR
	var turn := o.v * tan(o.steer) / Bike.BASE * dt
	var yaw := o.yaw + turn
	var g := Vector3(-sin(yaw), 0, -cos(yaw))
	rear += (f + g).normalized() * o.v * dt
	var front := rear + g * Bike.BASE
	# what the front wheel or the basket runs into pushes it aside
	var hit := Vector3.ZERO
	for n in 3:
		var push := _clear(front, o)
		if push == Vector3.ZERO:
			break
		hit += push
		front += push
	if hit != Vector3.ZERO:
		var h := hit.normalized()
		var head := -h.dot(g) * signf(o.v)
		if head > 0.72:
			return _bump(o, h)
		o.v *= 1.0 - clampf(head, 0.0, 1.0) * 0.5
		g = (front - rear)
		g.y = 0.0
		g = g.normalized()
		if absf(angle_difference(yaw, atan2(-g.x, -g.z))) > 0.5:
			return _bump(o, h)
		yaw = atan2(-g.x, -g.z)
		front = rear + g * Bike.BASE
		if _clear(front, o).length() > 0.05:
			return _bump(o, h)
	var y := _world.floor_y(o.at.x + f.x * -Bike.FRONT, o.at.z + f.z * -Bike.FRONT)
	var up := _world.floor_y(front.x, front.z) - y
	if (up > STEP + absf(o.v) * dt * 0.6 or up < -0.32) and o.v > 0.0 or _wet(front) > 0.42 and o.v > 0.0:
		return _bump(o, -g)
	# and the rider's own way has to be free too
	var to := rear + g * Bike.REAR
	p.position = Vector3(o.at.x, _world.floor_y(o.at.x, o.at.z), o.at.z)
	var go := Vector3(to.x - o.at.x, 0, to.z - o.at.z)
	var c := p.move_and_collide(go)
	if c:
		var n := c.get_normal()
		n.y = 0.0
		n = n.normalized()
		if go.normalized().dot(-n) > 0.72:
			return _bump(o, n)
		p.move_and_collide(c.get_remainder().slide(n))
		o.v *= 0.96
	var went := Vector2(p.position.x - o.at.x, p.position.z - o.at.z).length()
	o.at = Vector3(p.position.x, o.at.y, p.position.z)
	o.yaw = yaw
	o.rolled += went * signf(o.v)
	return true

## Runs into something: a jolt, and it stands (it rolls back a hand's breadth when it was fast).
func _bump(o: One, _away: Vector3) -> bool:
	var hard := absf(o.v)
	o.v = -0.18 * o.v if hard > 1.2 else 0.0
	if hard > 1.0 and _bump_cd <= 0.0:
		_bump_cd = 0.5
		Game.play_at("bike_stand", o.at + Vector3(0, 0.3, 0), self, lerpf(-14.0, -6.0, clampf(hard / 6.0, 0.0, 1.0)), 0.72)
		Game.play_at("deer_thud", o.at, self, lerpf(-22.0, -12.0, clampf(hard / 6.0, 0.0, 1.0)), 1.1)
	return false

## How far something pushes the front wheel aside there (level; nothing: ZERO).
func _clear(front: Vector3, o: One) -> Vector3:
	var y := _world.floor_y(front.x, front.z)
	var c := Vector3(front.x, y + 0.44, front.z)
	_probe.transform.origin = c
	_probe.exclude = [m.player.get_rid()]
	var r: Dictionary = (m.player as Player).get_world_3d().direct_space_state.get_rest_info(_probe)
	if not r.is_empty():
		var body: Object = instance_from_id(int(r.collider_id))
		if not (body is Node and (body as Node).is_in_group("ground")):
			var n: Vector3 = r.normal
			var in_ := FRONT_R - (c - (r.point as Vector3)).dot(n)
			n.y = 0.0
			if n.length() > 0.2:
				return n.normalized() * (maxf(in_, 0.0) + 0.004)
	# people, the other bicycles, and a hedgehog on its way
	for q: Array in _soft_ones(o):
		var d := Vector2(front.x - (q[0] as Vector3).x, front.z - (q[0] as Vector3).z)
		var l := d.length()
		if l < float(q[1]) + FRONT_R and l > 0.01:
			d *= (float(q[1]) + FRONT_R - l + 0.004) / l
			return Vector3(d.x, 0, d.y)
	return Vector3.ZERO

## What is in nobody's way but ours: [where, how big].
func _soft_ones(o: One) -> Array:
	var out: Array = []
	for rp in m.remotes.values():
		var n := rp as RemotePlayer
		if n.visible and on(n.peer) < 0 and n.position.distance_to(o.at) < 4.0:
			out.append([n.position, 0.24])
	for i in list.size():
		var b := list[i]
		if b == o or not b.node.visible or b.at.distance_to(o.at) > 4.0:
			continue
		var f := Vector3(-sin(b.yaw), 0, -cos(b.yaw))
		for k: float in [-0.25, 0.10, 0.45]:
			out.append([b.at + f * k, 0.16])
	if m.hog and (m.hog as Node3D).position.distance_to(o.at) < 4.0:
		out.append([(m.hog as Node3D).position, 0.16])
	return out

## What is under the tyres, and who hears them coming.
func _wheels(o: One, dt: float) -> void:
	if absf(o.v) < 0.3 or m.mode != m.Mode.PLAY:
		return
	var p: Player = m.player
	var f := Vector3(-sin(o.yaw), 0, -cos(o.yaw))
	if not p.fx.has("feather"):
		p._tread(o.at - f * Bike.REAR, 0.075)
		p._tread(o.at - f * Bike.FRONT, 0.075)
	o.trod -= dt
	if o.trod <= 0.0:
		o.trod = 0.3
		p._scare(1.3)
		if _wet(o.at) > 0.02:
			_world.ring(o.at - f * Bike.FRONT, 0.5)
	p._zap_cd -= dt
	var away := _world.live_wire(o.at)
	if away != Vector3.ZERO and p._zap_cd <= 0.0:
		p.zap(away)
		o.v = -1.4

## Somebody else's: where they say it is, evenly.
func _follow(o: One, dt: float) -> void:
	if o.t < ON or o.off:
		return
	var f := Vector2(-sin(o.yaw), -cos(o.yaw))
	var at := Vector2(o.at.x, o.at.z) + f * o.v * dt
	var turn := o.v * tan(o.steer) / Bike.BASE * dt
	o.yaw += turn
	if not o.net.is_empty():
		o.net[1] += turn
		o.net[0] += Vector2(-sin(o.net[1]), -cos(o.net[1])) * o.v * dt
		var k := 1.0 - exp(-8.0 * dt)
		at = at.lerp(o.net[0], k) if at.distance_to(o.net[0]) < 4.0 else o.net[0]
		o.yaw = lerp_angle(o.yaw, o.net[1], k)
	o.rolled += Vector2(at.x - o.at.x, at.y - o.at.z).length() * signf(o.v)
	o.at = Vector3(at.x, o.at.y, at.y)

## The cranks go with the wheel as long as the legs push; rolling, the feet wait level, and standing ready.
func _legs(o: One, dt: float) -> void:
	var ready := READY if o.side < 0 else READY + PI
	if o.t < ON or o.off:
		if o.t > 0.45:
			o.crank = lerp_angle(o.crank, ready, 1.0 - exp(-12.0 * dt))
		return
	o.stuck = o.stuck + dt if absf(o.v) < 0.15 else 0.0
	var stop := absf(o.v) < 0.5 and o.drive < 0.05 or o.v < -0.02 or o.stuck > 0.45
	o.foot = move_toward(o.foot, 1.0 if stop else 0.0, dt * (4.0 if stop else 3.4))
	if o.drive > 0.05 and o.v >= 0.0:
		o.crank += o.v / GEAR * dt
	else:
		var want := ready if stop else PI / 2
		var turn := TAU if stop else PI
		var rest := fposmod(want - o.crank, turn)
		if rest > 0.02 and rest < turn - 0.10:
			o.crank += minf(rest, dt * clampf(rest * 6.0, 0.6, maxf(3.6, absf(o.v) / GEAR)))
	o.crank = fposmod(o.crank, TAU)
	var pull := o.v * o.v * tan(o.steer) / Bike.BASE
	var lean := atan(pull / 9.8) * 0.92 + 0.030 * sin(o.crank + PI) * maxf(0.0, o.drive - 0.7) * (1.0 - o.foot)
	o.lean = lerpf(o.lean, lerpf(lean, -STOP_LEAN * o.side, smoothstep(0.0, 1.0, o.foot)), 1.0 - exp(-11.0 * dt))

func _sound(o: One, dt: float) -> void:
	if o.snd == null:
		return
	var v := absf(o.v)
	if v > 0.25 and not o.snd.playing:
		o.snd.volume_db = -60.0
		o.snd.play(randf() * 2.0)
	elif v <= 0.05 and o.snd.playing and o.snd.volume_db < -50.0:
		o.snd.stop()
	if o.snd.playing:
		o.snd.pitch_scale = move_toward(o.snd.pitch_scale, clampf(0.62 + v * 0.075, 0.6, 1.3), dt * 1.5)
		o.snd.volume_db = move_toward(o.snd.volume_db, clampf(-22.0 + v * 2.1, -22.0, -9.0) if v > 0.1 else -60.0, dt * 90.0)

## Our own feet do not go through one that stands about.
func _not_through(n: int) -> void:
	var p: Player = m.player
	if p.pair_lock != "" or p.loft != "" or not p.visible:
		return
	for i in n:
		var o := list[i]
		if o.who != 0 or absf(o.at.y - p.position.y) > 0.9 or o.at.distance_squared_to(p.position) > 2.0:
			continue
		if _from_bike(o, p.position) >= 0.33:
			continue
		var f := Vector2(-sin(o.yaw), -cos(o.yaw))
		var c := Vector2(o.at.x, o.at.z)
		var q := Geometry2D.get_closest_point_to_segment(Vector2(p.position.x, p.position.z), c - f * 0.30, c + f * 0.62)
		var d := Vector2(p.position.x, p.position.z) - q
		var l := d.length()
		if l < 0.33 and l > 0.001:
			d *= (0.33 - l) / l
			p.move_and_collide(Vector3(d.x, 0, d.y))

## What E does where we stand, and what it says while we ride.
func _offers(n: int) -> void:
	var pl: Player = m.player
	var mine := on(Net.me())
	var free: bool = mine < 0 and pl.pair_lock == "" and pl.second == 0 and m.cart_by != Net.me() and not pl.inspecting() and pl.loft == ""
	for it: Dictionary in _world.interactables:
		if not String(it.id).begins_with("bike:"):
			continue
		var i := int(String(it.id).get_slice(":", 1))
		var o := list[i]
		it["off"] = not free or o.who != 0 or i >= n
		it.pos = o.node.global_transform * Vector3(0, 0.50, -0.20)
	if mine >= 0:
		pl.ride_prompt = Game.t("bike_off") if list[mine].t >= ON and not list[mine].off else ""

# --- the rider -------------------------------------------------------------------------------------------

## What the two hands hold, left first: [where, which way it goes out, how, 0..1 how much of it is so by now] (world).
static func _hands(o: One) -> Array:
	var out: Array = []
	var there := smoothstep(0.28, 0.42, o.t) if o.near >= o.walk else 0.0
	for h in 2:
		var g := o.node.grip(h)
		out.append([g[0], g[1], "wood", there])
	if o.pail and o.begin == PAILED and o.t < 0.06:
		var x := o.pail.global_transform
		out[0] = [x * Vector3(0, float(o.pail.get_meta("grip", 0.4)), 0), x.basis.x.normalized(), "wire", 1.0 - smoothstep(-0.08, 0.06, o.t)]
	return out

func _rider(o: One, i: int, dt: float) -> void:
	var r := _rig(o.who)
	if r == null:
		return
	var me := o.who == Net.me()
	var root: Transform3D
	if o.near < o.walk:
		# on foot, to its side
		root = _on_foot(o)
		r.arms.whole = null
		r.arms.bars = [null, null]
		if me and o.walk > 0.2:
			r.play("walk", 0.12)
	else:
		if me:
			r.play("idle", 0.2)
		o.k = minf(1.0, o.k + dt / 0.18)
		var look := 0.0
		if not me and m.remotes.has(o.who):
			look = angle_difference(o.yaw, (m.remotes[o.who] as RemotePlayer).look_yaw())
		var b := body(o, look, 1.0 if not me or Game.settings.bob else 0.25)
		b.k = o.k
		root = b.root()
		root.origin.y = o.at.y
		r.arms.whole = b
		r.arms.letting = false
		var hands := _hands(o)
		for h in 2:
			var q: Array = hands[h]
			r.arms.bars[h] = [q[0], q[1], q[2], Vector3(float(ArmRig.OUT[h]) * 0.85, -0.45, 0.40), q[3]] if float(q[3]) > 0.0 else null
		if me:
			var p := m.player as Player
			b.back = Basis(Vector3.UP, o.yaw) * OWN_BACK * smoothstep(0.2, 1.1, o.t) + root.basis * Vector3(0, 0.02, 0.10) * (1.0 - smoothstep(0.2, 1.1, o.t))
			p.pair_body = b
	if not me:
		var rp := m.remotes[o.who] as RemotePlayer
		rp.fixed = true
		rp.fix = root
		return
	var p: Player = m.player
	# the way we look goes round with it; getting on, we look at what we do
	p.yaw += angle_difference(_was_yaw, o.yaw)
	_was_yaw = o.yaw
	if not o.off and o.t < 1.2:
		var at := Vector3(0, 0.62, -0.60) if o.t < -0.02 else Vector3(0, 0.30, lerpf(-1.4, -3.2, smoothstep(0.3, 1.0, o.t)))
		var d := o.frame() * at - p.camera.global_position
		var q := 1.0 - exp(-7.0 * dt)
		p.yaw = lerp_angle(p.yaw, atan2(-d.x, -d.z), q)
		p.pitch = lerpf(p.pitch, atan2(d.y, Vector2(d.x, d.z).length()), q)
	p.position = o.at if o.t >= ON and not o.off else root.origin
	p.rig.rotation.y = root.basis.get_euler().y - p.yaw

## Where they are on the few steps to its side, and which way they face.
func _on_foot(o: One) -> Transform3D:
	var u := o.near / o.walk
	var left_ := _long(o.way) * lerpf(u, smoothstep(0.0, 1.0, u), 0.6)
	var a := o.way[0]
	var d := Vector2.ZERO
	for n in o.way.size() - 1:
		var l := o.way[n].distance_to(o.way[n + 1])
		d = o.way[n + 1] - o.way[n]
		if left_ <= l or n == o.way.size() - 2:
			a = o.way[n].lerp(o.way[n + 1], minf(1.0, left_ / maxf(l, 0.001)))
			break
		left_ -= l
	var end := o.yaw + o.side * deg_to_rad(Climb.row(MOUNT, o.begin)[8])
	var go := o.yaw + atan2(-d.x, -d.y) if d.length() > 0.05 else end
	var y := lerp_angle(lerp_angle(o.from_yaw, go, smoothstep(0.0, 0.35, u)), end, smoothstep(0.55, 1.0, u))
	var p := o.at + Basis(Vector3.UP, o.yaw) * Vector3(a.x, 0, a.y)
	p.y = _world.floor_y(p.x, p.z)
	return Transform3D(Basis(Vector3.UP, y), p)

# Getting on from the left, seen from the bicycle standing straight (its own x and z, the ground's height); from the right
# it is the same in a mirror, and getting off the same the other way round. Angles in degrees, but for the last column.
# when; the hips' x, y, z; tipped forwards, bent, over to the left, looking up; turned to the bicycle; how far it leans to them (rad)
const MOUNT := [
	[-0.55, -0.460, 0.360, -0.440, 4.0, 0.0, 0.0, -6.0, 78.0, 0.103],
	[-0.36, -0.430, 0.356, -0.440, 8.0, 4.0, 0.0, -4.0, 80.0, 0.103],
	[-0.20, -0.405, 0.352, -0.450, 15.0, 9.0, 0.0, -14.0, 80.0, 0.103],
	[-0.06, -0.405, 0.350, -0.440, 17.0, 9.0, 0.0, -16.0, 76.0, 0.103],
	[0.08, -0.420, 0.356, -0.360, 8.0, 4.0, 0.0, -4.0, 58.0, 0.103],
	[0.28, -0.375, 0.354, -0.100, 5.0, 3.0, 0.0, 0.0, 22.0, 0.103],
	[0.42, -0.365, 0.350, -0.055, 7.0, 5.0, -3.0, -4.0, 10.0, 0.103],
	[0.51, -0.372, 0.349, -0.055, 7.0, 6.0, 3.0, -10.0, 6.0, 0.050],
	[0.60, -0.378, 0.352, -0.045, 5.0, 6.0, 6.0, -8.0, 4.0, 0.030],
	[0.71, -0.335, 0.372, -0.030, 2.0, 6.0, 10.0, -4.0, 3.0, 0.090],
	[0.82, -0.265, 0.385, -0.030, 4.0, 5.0, 8.0, -1.0, 2.0, 0.150],
	[0.96, -0.185, 0.405, -0.030, 7.0, 4.0, 3.0, 1.0, 0.0, 0.215],
	[1.10, -0.140, 0.414, -0.030, 7.0, 4.0, 1.0, 2.0, 0.0, 0.255],
	[1.36, -0.129, 0.407, -0.030, 5.0, 4.0, 5.7, 5.0, 0.0, 0.260]]
# the ankles: when; x, y, z; how far the toes point down; turned to the bicycle. First the foot next to it: back beside the
# saddle, kicks the stand up, goes over the low tubes and onto its pedal
const FOOT_NEAR := [
	[-0.55, -0.436, 0.065, -0.328, 0.0, 78.0],
	[-0.47, -0.420, 0.100, -0.330, 10.0, 80.0],
	[-0.39, -0.405, 0.065, -0.335, 0.0, 80.0],
	[-0.08, -0.405, 0.065, -0.335, 0.0, 80.0],
	[0.00, -0.360, 0.125, -0.220, 18.0, 55.0],
	[0.10, -0.265, 0.065, -0.085, 0.0, 18.0],
	[0.42, -0.250, 0.065, -0.085, 0.0, 8.0],
	[0.46, -0.240, 0.080, -0.095, 14.0, 8.0],
	[0.51, -0.205, 0.115, -0.165, -6.0, 10.0],
	[0.58, -0.195, 0.130, 0.010, -4.0, 6.0],
	[0.65, -0.155, 0.250, -0.060, 18.0, 10.0],
	[0.72, -0.055, 0.345, -0.165, -22.0, 35.0],
	[0.80, 0.085, 0.290, -0.175, -12.0, 25.0],
	[0.92, 0.100, 0.270, -0.080, 4.0, 6.0],
	[1.36, 0.058, 0.283, -0.074, 5.0, 6.0]]
const FOOT_FAR := [
	[-0.55, -0.484, 0.065, -0.552, 0.0, 78.0],
	[-0.36, -0.484, 0.065, -0.552, 0.0, 78.0],
	[-0.28, -0.450, 0.100, -0.555, 10.0, 80.0],
	[-0.20, -0.425, 0.065, -0.555, 0.0, 80.0],
	[0.06, -0.425, 0.068, -0.550, 4.0, 70.0],
	[0.16, -0.450, 0.125, -0.300, 20.0, 40.0],
	[0.27, -0.425, 0.065, -0.060, 0.0, 8.0],
	[0.80, -0.425, 0.068, -0.060, 4.0, 4.0],
	[0.87, -0.420, 0.095, -0.060, 30.0, 0.0],
	[0.95, -0.360, 0.150, -0.055, 36.0, -6.0],
	[1.04, -0.300, 0.110, -0.050, 44.0, -14.0],
	[1.36, -0.300, 0.110, -0.050, 44.0, -14.0]]
# the bucket's handle on its way from the hand into the basket
const PAIL := [
	[-0.55, -0.475, 0.400, -0.670],
	[-0.42, -0.460, 0.610, -0.680],
	[-0.31, -0.340, 0.905, -0.640],
	[-0.22, -0.130, 0.945, -0.585],
	[-0.10, -0.070, 0.684, -0.580]]

## The rider's whole body at this moment (world). look: which way they look, out to the left; rock: how much of the
## swaying there is.
static func body(o: One, look := 0.0, rock := 1.0) -> Climb.Body:
	if o.t <= 1.04:
		return _stepping(o, look)
	var b := _sitting(o, look, rock)
	if o.t < ON:
		return _between(_stepping(o, look), b, smoothstep(1.04, ON, o.t))
	return b

## [the ankle, the foot] on a pedal, in the bicycle's own space.
static func _on_pedal(i: int, crank: float) -> Array:
	var s := float(ArmRig.OUT[i])
	var a := crank if i == 1 else crank + PI             # where this pedal is: 0 at the top, going ahead
	var toes := deg_to_rad(14.0 - 10.0 * cos(a) - 5.0 * sin(a))
	var foot := Basis(Vector3.UP, -s * 0.10) * Basis(Vector3.RIGHT, -toes)
	return [Bike.pedal_at(i, crank) + Vector3(s * 0.012, Bike.PEDAL_TOP, 0) + foot * Vector3(0, Fall.ANKLE, BALL), foot]

## On the saddle, both feet on the pedals or one of them on the ground.
static func _sitting(o: One, look: float, rock: float) -> Climb.Body:
	var b := Climb.Body.new()
	var x := o.node.transform
	var c := o.crank
	var f := smoothstep(0.0, 1.0, o.foot)
	var side := float(o.side)
	var work := minf(o.drive, 1.5) * (1.0 - f)
	# the hips go down with the foot that pushes, and over to its side a little
	var roll := deg_to_rad(1.6 + 2.6 * work) * cos(c) * rock * (1.0 - f)
	var hips := SEAT + Vector3(-0.008 * cos(c) * rock * (1.0 - f), 0.003 * cos(2.0 * c) * work, 0)
	hips = hips.lerp(Vector3(side * 0.020, 0.426, -0.030), f)
	var hard := smoothstep(1.0, 1.5, o.drive) * (1.0 - f)
	var climb := clampf(o.slope * 1.4, -0.1, 0.35)
	var upright := -o.lean * lerpf(0.30, 0.62, f)
	var tip := deg_to_rad(5.0 + 2.5 * work + 7.0 * hard) + climb
	b.trunk(hips, tip, deg_to_rad(4.0 + 2.5 * work + 6.0 * hard), roll + upright, deg_to_rad(5.0 + 4.0 * work + 11.0 * hard) + climb * 0.6)
	# the shoulders do not go along with the hips, the head stays level and looks where it wants to
	b.waist.basis = b.waist.basis * Basis(Vector3.BACK, -roll * 1.5 + deg_to_rad(2.2) * hard * sin(c) * rock)
	b.head.origin = b.waist * Vector3(0, Fall.NECK, 0)
	b.head.basis = Basis(Vector3.BACK, -o.lean * 0.30) * b.head.basis * Basis(Vector3.UP, clampf(look, -1.15, 1.15) * 0.85)
	var inv := x.affine_inverse() * o.frame()
	for i in 2:
		var s := float(ArmRig.OUT[i])
		var at := _on_pedal(i, c)
		var ankle: Vector3 = at[0]
		var foot: Basis = at[1]
		var knee := Vector3(s * 0.20, 0.25, -1.0)
		if s == side and f > 0.0:
			# down on the toes; pushing back, it walks
			var u := fposmod(-o.rolled / 0.24, 1.0) if o.v < -0.05 else -1.0
			var z := -0.050 if u < 0.0 else (lerpf(0.05, -0.15, u / 0.62) if u < 0.62 else lerpf(-0.15, 0.05, (u - 0.62) / 0.38))
			var up := 0.0 if u < 0.62 else 0.05 * sin(PI * (u - 0.62) / 0.38)
			var down := Climb._toes(44.0, -s * 0.25)
			ankle = ankle.lerp(inv * Vector3(s * 0.300, 0.110 + up, z), f) + inv.basis * Vector3(s * 0.045, 0.035, 0) * sin(PI * f)
			foot = Basis(foot.get_rotation_quaternion().slerp((inv.basis * down).get_rotation_quaternion(), f))
			knee = knee.lerp(Vector3(s * 0.35, 0.2, -1.0), f)
		b.ankle[i] = ankle
		b.foot[i] = foot
		b.knee[i] = knee
	b.moved(x)
	return b

## On their feet beside it, and one leg over it (see MOUNT).
static func _stepping(o: One, look: float) -> Climb.Body:
	var b := Climb.Body.new()
	var s := float(o.side)
	var r := Climb.row(MOUNT, o.t)
	b.trunk(Vector3(0, r[2], 0), deg_to_rad(r[4]), deg_to_rad(r[5]), deg_to_rad(-s * r[6]), deg_to_rad(r[7]))
	b.head.basis = b.head.basis * Basis(Vector3.UP, clampf(look, -1.0, 1.0) * 0.6 * smoothstep(0.3, 0.6, o.t))
	b.moved(Transform3D(Basis(Vector3.UP, s * deg_to_rad(r[8])), Vector3(-s * r[1], 0, r[3])))
	var over := smoothstep(0.60, 0.70, o.t) * (1.0 - smoothstep(0.78, 0.90, o.t))
	var lean := o.frame().affine_inverse() * o.node.transform
	for i in 2:
		var near := float(ArmRig.OUT[i]) != s
		var q := Climb.row(FOOT_NEAR if near else FOOT_FAR, o.t)
		var turn := s * deg_to_rad(q[5])
		b.ankle[i] = Vector3(-s * q[1], q[2], q[3])
		b.foot[i] = Climb._toes(q[4], turn)
		b.knee[i] = Basis(Vector3.UP, turn * 0.8) * Vector3(float(ArmRig.OUT[i]) * 0.22, 0.25 + (0.6 * over if near else 0.0), -1.0)
		if near and o.t > 0.80:
			var on := _on_pedal(i, o.crank)
			var k := smoothstep(0.80, 0.92, o.t)
			b.ankle[i] = (b.ankle[i] as Vector3).lerp(lean * (on[0] as Vector3), k)
			b.foot[i] = Basis((b.foot[i] as Basis).get_rotation_quaternion().slerp((lean.basis * (on[1] as Basis)).get_rotation_quaternion(), k))
	b.moved(o.frame())
	return b

static func _between(a: Climb.Body, b: Climb.Body, k: float) -> Climb.Body:
	var c := Climb.Body.new()
	c.hips = a.hips.interpolate_with(b.hips, k)
	c.waist = a.waist.interpolate_with(b.waist, k)
	c.waist.origin = c.hips * Vector3(0, Fall.WAIST, 0)
	c.head = a.head.interpolate_with(b.head, k)
	c.head.origin = c.waist * Vector3(0, Fall.NECK, 0)
	for i in 2:
		c.ankle[i] = (a.ankle[i] as Vector3).lerp(b.ankle[i], k)
		c.knee[i] = (a.knee[i] as Vector3).lerp(b.knee[i], k)
		c.foot[i] = Basis((a.foot[i] as Basis).get_rotation_quaternion().slerp((b.foot[i] as Basis).get_rotation_quaternion(), k))
	return c
