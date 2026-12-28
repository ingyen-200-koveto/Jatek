class_name Rides
extends Node
## The boat on the lake and the handcar on the old railway, in the game's rules: who sits where, how they go,
## and how everybody aboard moves (the arms are arm_rig.gd's and fp_ride.gd's). Whoever rows drives the boat and
## the others see it; the handcar goes on the host's machine, and it takes two: each pushes their end of the
## beam down when it is up. main.gd owns this and hands it the messages; the vehicles stand in ValleyPlaces.

## Where one sits or stands (in the vehicle's space), which way one looks, and what one does there.
const SEATS := {
	"boat": [[Vector3(0, 0.229, 0.12), 0.0, "row"], [Vector3(-0.21, 0.285, 1.27), 0.0, "sit"], [Vector3(0.21, 0.285, 1.27), 0.0, "sit"], [Vector3(-0.175, 0.229, -1.02), 0.0, "sit"], [Vector3(0.175, 0.229, -0.90), 0.0, "sit"]],
	"car": [[Vector3(0, 0.46, 0.96), 0.0, "pump"], [Vector3(0, 0.46, -0.96), PI, "pump"], [Vector3(-0.46, 0.46, 0.40), PI / 2, "sit"], [Vector3(0.46, 0.46, -0.40), -PI / 2, "sit"], [Vector3(-0.46, 0.46, -0.36), PI / 2, "sit"]],
}
## And where their bucket stands meanwhile: both hands are needed.
const PAILS := {
	"boat": [Vector3(-0.20, 0.022, -0.52), Vector3(-0.22, 0.022, 0.66), Vector3(0.20, 0.022, 0.66), Vector3(0.20, 0.022, -0.56), Vector3(0, 0.022, 0.42)],
	"car": [Vector3(0.44, 0.462, 0.98), Vector3(-0.44, 0.462, -0.98), Vector3(-0.42, 0.462, 0.02), Vector3(0.42, 0.462, 0.36), Vector3(0.42, 0.462, 0.02)],
}
const STROKE := 1.5                    # one pull at the oars (s), and how much of it the blades are in the water
const POWER := 0.44
const SWEEP := [-0.13, 0.50]           # how far an oar swings: from a little ahead of straight out to well astern (rad)
const HULL := [Vector2(0, -1.75), Vector2(0, 1.5), Vector2(-0.55, 0.2), Vector2(0.55, 0.2), Vector2(-0.4, -1.1), Vector2(0.4, -1.1)]
const ROCK := 0.42                     # how far the handcar's beam rocks (rad)
const PUSH_T := 0.46                   # how long one push takes
const FAST := 5.2                      # as fast as two can make it (m/s)
const ALONE := 25.0                    # so long after everybody has left it a vehicle finds its way back (s)

var m: Node                            # main.gd
var who := {"boat": [0, 0, 0, 0, 0], "car": [0, 0, 0, 0, 0]}
var _pails := {}                       # who -> their bucket, standing in the vehicle

var at := Vector2.ZERO                 # the boat
var yaw := 0.0
var v := 0.0
var turn := 0.0
var stroke := 0.0
var pull := [0.0, 0.0]                 # what each oar is doing: 1 ahead, -1 astern
var _pull := [0.0, 0.0]
var _boat_net: Array = []
var _dipped := [false, false]          # is each oar's blade in the water?
var _waked := Vector2.INF              # where the boat last left a ring
var _wake_n := 0
var _splash := false

var s := 0.0                           # the handcar: how far along the track, how fast, which way
var fast := 0.0
var way := 1
var phase := 0.0                       # half a turn of its crank for every push
var phase_to := 0.0
var _car_net: Array = []
var _brake := 0                        # who is braking the handcar
var _held := 0.0

var _send := [0.0, 0.0]
var _still := [9.0, 9.0]               # how long each has been standing: the others are told of that too, for a second
var _idle := [0.0, 0.0]
var _shown: ValleyPlaces
var _was_yaw := 0.0
var _snd: AudioStreamPlayer3D
var _lake := PackedVector2Array()
var _isle := PackedVector2Array()
var _told := false

func places() -> ValleyPlaces:
	var w := m.world as WorldValley
	return w.things.places if w and w.things else null

func _rig(id: int) -> CharRig:
	if id == Net.me():
		return m.player.rig
	return (m.remotes[id] as RemotePlayer).rig if m.remotes.has(id) else null

## Is this picker aboard something? Then what, and which seat.
func on(id: int) -> Array:
	for what: String in who:
		var i: int = (who[what] as Array).find(id)
		if i >= 0:
			return [what, i]
	return []

func snapshot() -> Dictionary:
	return {"who": who.duplicate(true), "boat": [at.x, at.y, yaw, v, turn, stroke, pull[0], pull[1]], "car": [s, fast, way, phase, phase_to]}

func load_state(d: Dictionary) -> void:
	_setup()
	if typeof(d.get("boat")) == TYPE_ARRAY and (d.boat as Array).size() >= 8:
		_on_boat(d.boat)
		at = Vector2(d.boat[0], d.boat[1])
		yaw = float(d.boat[2])
	if typeof(d.get("car")) == TYPE_ARRAY and (d.car as Array).size() >= 5:
		_on_car(d.car)
		s = float(d.car[0])
		phase = float(d.car[3])
	if typeof(d.get("who")) == TYPE_DICTIONARY:
		for what: String in SEATS:
			var l: Array = d.who.get(what, [])
			for i in mini((SEATS[what] as Array).size(), l.size()):
				if int(l[i]) != 0:
					_board(what, i, int(l[i]))

## A new valley, or back to the start of the evening: everything where it belongs, nobody aboard.
func clear() -> void:
	for what: String in who:
		for i in (SEATS[what] as Array).size():
			if int(who[what][i]) != 0:
				_leave(what, i, Vector3.INF)
	_shown = null
	_setup()

func _setup() -> void:
	var p := places()
	if p == null or p == _shown:
		return
	_shown = p
	at = Vector2(p.moor.origin.x, p.moor.origin.z)
	yaw = p.moor.basis.get_euler().y
	v = 0.0
	turn = 0.0
	pull = [0.0, 0.0]
	_boat_net = []
	s = p.station_s
	fast = 0.0
	way = 1
	phase = 0.0
	phase_to = 0.0
	_car_net = []
	_lake.clear()
	_isle.clear()
	for q: Array in p.w.J.lake.shore:
		_lake.append(Vector2(q[0], q[1]))
	for q: Array in p.w.J.lake.isle:
		_isle.append(Vector2(q[0], q[1]))
	_snd = p.car_sound
	for id: String in ["ride:boat", "ride:car"]:
		p.w.interactables = p.w.interactables.filter(func(it): return it.id != id)
		p.w.interactables.append({"id": id, "pos": Vector3.ZERO, "r": 1.0, "prompt": "use_boat" if id == "ride:boat" else "use_car"})

## Out at once, wherever it is: the walk is over.
func bail() -> void:
	var q := on(Net.me())
	if q.is_empty():
		return
	var to := _beside(q[1]) if q[0] == "car" else _ashore()
	if to == Vector3.INF:
		to = _shown.stage_end - Vector3(ValleyPlaces.STAGE_TO.x, 0, ValleyPlaces.STAGE_TO.y)
	Net.to_host("ride_off", [to.x, to.z])
	_leave(q[0], q[1], to)

func left(id: int) -> void:
	var q := on(id)
	if not q.is_empty():
		_leave(q[0], q[1], Vector3.INF)

# --- what the player does ---------------------------------------------------------------------------

func use(id: String) -> bool:
	if not id.begins_with("ride:"):
		return false
	Net.to_host("ride_on", id.get_slice(":", 1))
	return true

func said(kind: String, _data: Variant) -> bool:
	if kind != "ride_off":
		return false
	var p: Player = m.player
	var q := on(Net.me())
	if q.is_empty():
		p.pair_lock = ""
		return true
	var to := _ashore() if q[0] == "boat" else _beside(q[1])
	if to == Vector3.INF:
		m._show_hint("hint_ashore", 5.0, true)
		Game.play("click", -8.0, 0.7)
	else:
		Net.to_host("ride_off", [to.x, to.z])
	return true

# --- the host decides, everybody follows ----------------------------------------------------------------

func on_msg(kind: String, from: int, data: Variant) -> bool:
	var host := Net.is_host()
	match kind:
		"ride_on":
			if host and typeof(data) == TYPE_STRING and SEATS.has(data) and on(from).is_empty() and not m.pairs._busy(from) and m.cart_by != from:
				var i := (who[data] as Array).find(0)
				if data == "car" and i == 0 and _at(from) != Vector3.INF:
					# whichever end of the beam is nearer to them
					var c := places().car.global_transform.affine_inverse() * _at(from)
					if c.z < 0.0 and int(who.car[1]) == 0:
						i = 1
				if i >= 0:
					Net.to_all("ride", [data, i, from, 0.0, 0.0])
		"ride_off":
			if host and typeof(data) == TYPE_ARRAY and (data as Array).size() >= 2:
				var q := on(from)
				if not q.is_empty():
					Net.to_all("ride", [q[0], q[1], 0, float(data[0]), float(data[1])])
		"ride":
			if typeof(data) == TYPE_ARRAY and (data as Array).size() >= 5 and SEATS.has(String(data[0])):
				var i := clampi(int(data[1]), 0, (SEATS[String(data[0])] as Array).size() - 1)
				if int(data[2]) != 0:
					_board(String(data[0]), i, int(data[2]))
				else:
					_leave(String(data[0]), i, Vector3(float(data[3]), 0, float(data[4])))
		"pump":
			if host:
				_pushed(from)
		"brake":
			var q := on(from)
			if host and not q.is_empty() and q[0] == "car" and int(q[1]) < 2:
				if not bool(data):
					_brake = 0 if _brake == from else _brake
					return true
				_brake = from
				if fast < 0.15:
					way = -way
					fast = 0.0
					_tell_car()
		"boat":
			if typeof(data) == TYPE_ARRAY and (data as Array).size() >= 8 and (int(who.boat[0]) == from or (int(who.boat[0]) == 0 and from != Net.me())):
				_on_boat(data)
		"car":
			if typeof(data) == TYPE_ARRAY and (data as Array).size() >= 5 and not host:
				_on_car(data)
		_:
			return false
	return true

func _at(id: int) -> Vector3:
	return m._picker_pos(id)

func _board(what: String, i: int, id: int) -> void:
	_setup()
	who[what][i] = id
	_idle[0 if what == "boat" else 1] = 0.0
	var r := _rig(id)
	if r:
		Pair.clear(r)
		r.play("idle", 0.2)
		r.arms.sit = String(SEATS[what][i][2]) != "pump"
	if m.mode == m.Mode.PLAY:
		_pail(id, what, i)
	if id != Net.me():
		return
	var p: Player = m.player
	p.pair_lock = SEATS[what][i][2]
	p.paper.open(false)
	p.moving = 0.0
	p.wade = 0.0
	p.deep = 0.0
	var x := _seat(what, i)
	p.yaw = x.basis.get_euler().y
	p.pitch = -0.34 if i == 0 and what == "boat" else -0.16
	_was_yaw = _node(what).global_basis.get_euler().y
	p.view.ride.begin(SEATS[what][i][2], grips.bind(what, i))
	if what == "boat" and i == 0:
		m._show_hint("hint_row", 8.0)
	elif what == "car" and i < 2:
		m._show_hint("hint_pump", 9.0)
	Game.play_at("step_wood1", x.origin, self, 3.0, 0.92)

func _leave(what: String, i: int, to: Vector3) -> void:
	var id := int(who[what][i])
	who[what][i] = 0
	if id == 0:
		return
	if _brake == id:
		_brake = 0
	if _pails.has(id):
		(_pails[id] as Node).queue_free()
		_pails.erase(id)
	if m.remotes.has(id):
		(m.remotes[id] as RemotePlayer).set_aside(false)
	var r := _rig(id)
	if r:
		Pair.clear(r)
		r.arms.bars = [null, null]
		r.arms.sit = false
	if what == "boat" and i == 0:
		pull = [0.0, 0.0]
	if id != Net.me():
		if m.remotes.has(id):
			(m.remotes[id] as RemotePlayer).fixed = false
		return
	var p: Player = m.player
	if p.pair_lock in ["row", "sit", "pump"]:
		p.pair_lock = ""
	p.rig.rotation.y = 0.0
	p.view.ride.stop()
	if to != Vector3.INF:
		p.position = Vector3(to.x, m.world.floor_y(to.x, to.z), to.z)
		p.velocity = Vector3.ZERO
		Game.play_at("step_grass1", p.position, self, 3.0, 0.95)

## Their bucket stands beside them (what hangs on the back or in front stays there).
func _pail(id: int, what: String, i: int) -> void:
	if String(Gear.container().kind) in ["back", "front"] or _pails.has(id):
		return
	var gone: bool = m.player.bucket_lost if id == Net.me() else (not m.remotes.has(id) or (m.remotes[id] as RemotePlayer).lost)
	if gone:
		return
	var b := Gear.tied_model(Gear.container_tier())
	var fill: float = m.player.bucket_kg / m.player.capacity() if id == Net.me() else (m.remotes[id] as RemotePlayer).fill_k
	Gear.set_fill(b, fill, int(fill * 60.0))
	Gear.lay_handle(b)
	b.scale = Vector3.ONE * 0.67
	b.position = PAILS[what][i]
	b.rotation.y = 0.5 + i
	_node(what).add_child(b)
	_pails[id] = b
	if id != Net.me():
		(m.remotes[id] as RemotePlayer).set_aside(true)

# --- every frame ---------------------------------------------------------------------------------------

func _node(what: String) -> Node3D:
	return places().boat if what == "boat" else places().car

func step(dt: float) -> void:
	var p := places()
	if p == null:
		return
	_setup()
	_boat(dt)
	_car(dt)
	p.boat.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, float(p.w.J.lake.y) + 0.012 * sin(m._real_t * 1.3), at.y)) \
		* Transform3D(Basis(Vector3.BACK, 0.014 * sin(m._real_t * 0.9 + 1.0) - turn * 0.03) * Basis(Vector3.RIGHT, 0.008 * sin(m._real_t * 1.1)), Vector3.ZERO)
	WorldValley.afloat(p.w.lake, p.boat.transform, float(p.w.J.lake.y))
	for i in 2:
		_pull[i] = move_toward(_pull[i], pull[i], dt * 3.0)
		var q := _oar(i)
		p.set_oar(i, q.x, q.y)
		_blade(i, q.y > 0.30 and absf(_pull[i]) > 0.2)
	_wake()
	p.set_car(s, phase, way)
	_riders(dt)
	_offers()

## An oar's blade sends out rings where it goes into the water, and where it comes out again.
func _blade(i: int, down: bool) -> void:
	if down == _dipped[i]:
		return
	_dipped[i] = down
	var tip := (_shown.oars[i] as Node3D).global_transform * Vector3(1.32, 0, 0)
	m.world.ring(tip, 0.60 if down else 0.42)

## And the boat itself, by its bow and its stern, as long as it goes.
func _wake() -> void:
	if _waked == Vector2.INF or at.distance_to(_waked) > 1.5:
		_waked = at
	if at.distance_to(_waked) < 0.42:
		return
	_waked = at
	var fast_k := clampf(absf(v) / 1.6, 0.0, 1.0)
	var ahead := Vector2(-sin(yaw), -cos(yaw)) * signf(v)
	_wake_n += 1
	var by := at + ahead * (1.45 if _wake_n % 2 == 0 else -1.25)
	m.world.ring(Vector3(by.x, 0, by.y), (0.75 if _wake_n % 2 == 0 else 0.5) * (0.3 + 0.7 * fast_k))

## How oar i stands just now: its swing (blade aft is more) and how deep it dips.
func _oar(i: int) -> Vector2:
	var k := absf(_pull[i])
	var u := stroke / POWER if stroke < POWER else 1.0 - (stroke - POWER) / (1.0 - POWER)
	if _pull[i] < 0.0:
		u = 1.0 - u
	var a := lerpf(SWEEP[0], SWEEP[1], smoothstep(0.0, 1.0, u))
	var wet := smoothstep(0.0, 0.10, stroke) * (1.0 - smoothstep(POWER - 0.08, POWER, stroke))
	return Vector2(lerpf(0.12, a, k), lerpf(0.285, lerpf(0.13, 0.325, wet), k))

func _riders(_dt: float) -> void:
	var me := Net.me()
	for what: String in who:
		for i in (SEATS[what] as Array).size():
			var id := int(who[what][i])
			if id == 0:
				continue
			var r := _rig(id)
			if r == null:
				continue
			var x := _seat(what, i)
			var job := String(SEATS[what][i][2])
			var eye := Player.EYE - (0.06 if job != "pump" else 0.0)
			if job == "sit":
				for h in 2:
					var o := float(ArmRig.OUT[h])
					# hands on the knees
					r.arms.task[h] = [ArmRig.glove(x.basis * Vector3(-o * 0.22, -0.30, -1.0), x.basis * Vector3(o * 0.12, 1.0, -0.25), x * Vector3(o * 0.125, 0.452, -0.262)), "rest", Vector3(o * 1.0, -0.35, 0.35), 1.0]
			else:
				var g := grips(what, i)
				for h in 2:
					r.arms.bars[h] = [g[h][0], g[h][1], "wood", Vector3(float(ArmRig.OUT[h]) * 0.8, -0.5, 0.45), 1.0]
				if job == "row":
					var k := inverse_lerp(SWEEP[0], SWEEP[1], _oar(1).x if absf(_pull[1]) > absf(_pull[0]) else _oar(0).x)
					r.arms.bow = lerpf(-0.08, 0.32, k)
				else:
					# down with the beam: the back bends, the knees give, the boots stay where they are
					var down := 0.5 - 0.5 * cos(phase) * (1.0 if i == 0 else -1.0)
					r.arms.bow = lerpf(0.02, 0.52, down)
					for f in 2:
						var o := float(ArmRig.OUT[f])
						r.arms.step[f] = [x * Vector3(o * 0.105, 0.0, 0.05 * o), 1.0]
					x.origin.y -= 0.055 * down
					eye -= 0.10 * down
			if id == me:
				var p: Player = m.player
				var y := _node(what).global_basis.get_euler().y
				p.yaw += angle_difference(_was_yaw, y)
				_was_yaw = y
				p.position = x.origin
				p.rig.rotation.y = x.basis.get_euler().y - p.yaw
				p.pair_eye = eye
			elif m.remotes.has(id):
				var rp := m.remotes[id] as RemotePlayer
				rp.fixed = true
				rp.fix = x

## Where a picker's boots are (world, level) when they have this seat: for somebody sitting that is under it.
func _seat(what: String, i: int) -> Transform3D:
	var q: Array = SEATS[what][i]
	var n := _node(what).global_transform
	var y := n.basis.get_euler().y + float(q[1])
	var b := Basis(Vector3.UP, y)
	var p := n * (q[0] as Vector3)
	if String(q[2]) != "pump":
		p += Vector3(0, Villager.SEAT, 0) + b * Vector3(0, 0, -0.07)
	return Transform3D(b, p)

## What the two hands of whoever has this seat hold: [[the point, the way the bar goes out from it], ...] (world), left first.
func grips(what: String, i: int) -> Array:
	var p := places()
	var out: Array = []
	if what == "boat":
		for h in 2:
			var o := p.oars[h] as Node3D
			out.append([o.global_transform * Vector3(-0.50, 0, 0), o.global_basis.x.normalized()])
		return out
	var x := _seat(what, i)
	for h in 2:
		var o := float(ArmRig.OUT[h])
		var side := 1.0 if i == 0 else -1.0
		out.append([p.beam.global_transform * Vector3(o * side * 0.18, 0, side * 0.60), x.basis.x * o])
	return out

## What E does where we stand, and what it says while we are aboard.
func _offers() -> void:
	var p := places()
	var pl: Player = m.player
	var mine := on(Net.me())
	var free: bool = mine.is_empty() and pl.second == 0 and m.cart_by != Net.me() and not pl.inspecting()
	for it: Dictionary in p.w.interactables:
		if it.id == "ride:boat":
			it["off"] = not free or (who.boat as Array).find(0) < 0
			var q := p.boat.global_transform.affine_inverse() * pl.position
			it.pos = p.boat.global_transform * Vector3(clampf(q.x, -0.4, 0.4), 0.30, clampf(q.z, -1.4, 1.3))
		elif it.id == "ride:car":
			it["off"] = not free or (who.car as Array).find(0) < 0
			var q := p.car.global_transform.affine_inverse() * pl.position
			it.pos = p.car.global_transform * Vector3(clampf(q.x, -0.4, 0.4), 0.62, clampf(q.z, -1.0, 1.0))
	if mine.is_empty():
		return
	var say := "ride_off"
	if mine[0] == "boat":
		var shore := _ashore() != Vector3.INF
		say = "ride_off" if shore else ("ride_row" if mine[1] == 0 else "")
	elif int(mine[1]) < 2:
		var i := int(mine[1])
		if int(who.car[1 - i]) == 0:
			say = "ride_alone"
		else:
			say = "ride_push" if _up(i) else "ride_wait"
	pl.ride_prompt = Game.t(say) if say != "" else ""

# --- the boat ---------------------------------------------------------------------------------------------

func _on_boat(d: Array) -> void:
	_boat_net = [Vector2(float(d[0]), float(d[1])), float(d[2])]
	v = clampf(float(d[3]), -4.0, 4.0)
	turn = clampf(float(d[4]), -2.0, 2.0)
	var st := clampf(float(d[5]), 0.0, 1.0)
	if absf(st - stroke) > 0.2 and absf(st - stroke) < 0.8:
		stroke = st
	pull = [clampf(float(d[6]), -1.0, 1.0), clampf(float(d[7]), -1.0, 1.0)]

func _boat(dt: float) -> void:
	var rower := int(who.boat[0])
	var mine := rower == Net.me() or (rower == 0 and Net.is_host())
	if rower == Net.me():
		var i := Vector2.ZERO
		if m.player.enabled and not get_tree().paused:
			i = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if _ai != Vector2.INF:
			i = _ai
		pull = [clampf(-i.y + i.x, -1.0, 1.0), clampf(-i.y - i.x, -1.0, 1.0)]
	elif rower == 0:
		pull = [0.0, 0.0]
	var busy := absf(pull[0]) + absf(pull[1]) > 0.08
	if busy or stroke > 0.03:
		var was := stroke
		stroke = fposmod(stroke + dt / STROKE, 1.0)
		if not busy and stroke < was:
			stroke = 0.0
	var wet := stroke < POWER and busy
	if wet and not _splash:
		Game.play_at("plop", places().boat.global_position, self, -13.0, randf_range(0.62, 0.78))
	_splash = wet
	if mine:
		if wet:
			v += (pull[0] + pull[1]) * 0.5 * 2.6 * dt
			turn -= (pull[0] - pull[1]) * 0.5 * 2.2 * dt
		v -= (0.30 * v + 0.07 * v * absf(v)) * dt
		turn -= 1.25 * turn * dt
		var y := yaw + turn * dt
		if _free(at, y):
			yaw = y
		else:
			turn *= -0.3
		var to := at + Vector2(-sin(yaw), -cos(yaw)) * v * dt
		if _free(to, yaw):
			at = to
		else:
			if absf(v) > 0.5:
				Game.play_at("deer_thud", Vector3(at.x, 0, at.y), self, -14.0, 0.8)
			v *= -0.2
		if rower == 0:
			_drift(dt)
		_send[0] += dt
		if rower == 0 and absf(v) < 0.01 and absf(turn) < 0.01:
			v = 0.0
			turn = 0.0
		_still[0] = 0.0 if rower != 0 or v != 0.0 or turn != 0.0 or _adrift else _still[0] + dt
		if _send[0] > 1.0 / 15.0 and _still[0] < 1.0:
			_send[0] = 0.0
			Net.stream("boat", [at.x, at.y, yaw, v, turn, stroke, pull[0], pull[1]])
	else:
		at += Vector2(-sin(yaw), -cos(yaw)) * v * dt
		yaw += turn * dt
		if not _boat_net.is_empty():
			_boat_net[0] += Vector2(-sin(yaw), -cos(yaw)) * v * dt
			_boat_net[1] += turn * dt
			var k := 1.0 - exp(-7.0 * dt)
			at = at.lerp(_boat_net[0], k) if at.distance_to(_boat_net[0]) < 4.0 else _boat_net[0]
			yaw = lerp_angle(yaw, _boat_net[1], k)

## Is there water under the whole boat, and no island and no landing stage?
func _free(p: Vector2, y: float) -> bool:
	var ax := Vector2(cos(y), -sin(y))
	var az := Vector2(sin(y), cos(y))
	for h: Vector2 in HULL:
		var q := p + ax * h.x + az * h.y
		if not Geometry2D.is_point_in_polygon(q, _lake) or Geometry2D.is_point_in_polygon(q, _isle):
			return false
		var e := Vector2(_shown.stage_end.x, _shown.stage_end.z)
		if Geometry2D.get_closest_point_to_segment(q, ValleyPlaces.STAGE_AT, e).distance_to(q) < 0.68:
			return false
	return true

var _adrift := false
## Nobody is in it and nobody is near: the wind takes it back to the landing stage, or over to whoever is stuck on the island.
func _drift(dt: float) -> void:
	_adrift = false
	if (who.boat as Array).any(func(id): return int(id) != 0):
		_idle[0] = 0.0
		return
	_idle[0] += dt
	if _idle[0] < ALONE:
		return
	var p := _shown
	var to := Vector2(p.moor.origin.x, p.moor.origin.z)
	var face := p.moor.basis.get_euler().y
	var near := INF
	for id: int in Net.players:
		var a := _at(id)
		if a == Vector3.INF:
			continue
		var q := Vector2(a.x, a.z)
		near = minf(near, q.distance_to(at))
		if Geometry2D.is_point_in_polygon(q, _isle):
			var e := _edge(_isle, q)
			var out := (e - q).normalized() if e.distance_to(q) > 0.05 else (e - Vector2(p.w.J.lake.isle_at[0], p.w.J.lake.isle_at[1])).normalized()
			to = e + out * 1.15
			face = atan2(-out.y, out.x)
			if at.distance_to(q) < 7.0:
				return
	if near < 7.0 or at.distance_to(to) < 0.25:
		return
	_adrift = true
	v = 0.0
	turn = 0.0
	if near > 45.0:
		at = to
		yaw = face
		return
	var d := (to - at).normalized()
	var c := Vector2(p.w.J.lake.isle_at[0], p.w.J.lake.isle_at[1])
	var off := at - c
	var keep := float(p.w.J.lake.isle_at[2]) + 3.0
	if off.length() < keep and d.dot(off) < 0.0 and at.distance_to(to) > 4.0:
		# round the island, not over it
		var side := off.orthogonal().normalized()
		d = (side if side.dot(d) > 0.0 else -side) + off.normalized() * 0.3
		d = d.normalized()
	at += d * minf(1.4 * dt, at.distance_to(to))
	yaw = lerp_angle(yaw, face if at.distance_to(to) < 5.0 else atan2(-d.x, -d.y), 1.0 - exp(-0.8 * dt))

static func _edge(ring: PackedVector2Array, p: Vector2) -> Vector2:
	var best := Vector2.INF
	for i in ring.size():
		var q := Geometry2D.get_closest_point_to_segment(p, ring[i], ring[(i + 1) % ring.size()])
		if best == Vector2.INF or q.distance_squared_to(p) < best.distance_squared_to(p):
			best = q
	return best

## Where one can step out of the boat (INF: too far from land).
func _ashore() -> Vector3:
	var e := Vector2(_shown.stage_end.x, _shown.stage_end.z)
	var j := Geometry2D.get_closest_point_to_segment(at, ValleyPlaces.STAGE_AT + ValleyPlaces.STAGE_TO, e - ValleyPlaces.STAGE_TO * 0.4)
	if j.distance_to(at) < 2.5:
		return Vector3(j.x, 0, j.y)
	var a := _edge(_lake, at)
	var b := _edge(_isle, at)
	var far := minf(a.distance_to(at), b.distance_to(at))
	if far > 2.5:
		return Vector3.INF
	var q := a if a.distance_to(at) < b.distance_to(at) else b
	q += (q - at).normalized() * 0.62
	return Vector3(q.x, 0, q.y)

# --- the handcar ---------------------------------------------------------------------------------------------

func _on_car(d: Array) -> void:
	_car_net = [float(d[0])]
	fast = clampf(float(d[1]), 0.0, 8.0)
	way = 1 if int(d[2]) >= 0 else -1
	if float(d[4]) > phase_to + 0.1:
		_creak()
	phase_to = float(d[4])
	if absf(phase - float(d[3])) > 1.2:
		phase = float(d[3])

func _tell_car() -> void:
	Net.stream("car", [s, fast, way, phase, phase_to])

## Is this end of the beam up, ready to be pushed down?
func _up(i: int) -> bool:
	return (int(roundf(phase_to / PI)) % 2 == 0) == (i == 0) and phase_to - phase < 0.35

func _pushed(from: int) -> void:
	var q := on(from)
	if q.is_empty() or q[0] != "car" or int(q[1]) > 1 or not _up(q[1]):
		return
	phase_to += PI
	var two := int(who.car[0]) != 0 and int(who.car[1]) != 0
	if _brake == 0:
		fast += (0.98 if two else 0.35) * clampf(1.0 - fast / FAST, 0.0, 1.0)
	_creak()
	_tell_car()

func _creak() -> void:
	if _shown and _shown.car:
		Game.play_at("gate", _shown.car.global_position + Vector3(0, 1.1, 0), self, -19.0, randf_range(2.0, 2.3))

func _car(dt: float) -> void:
	var p := _shown
	var i := -1
	var mine := on(Net.me())
	if not mine.is_empty() and mine[0] == "car" and int(mine[1]) < 2:
		i = mine[1]
	if i >= 0:
		# our end is up: push. Whoever keeps the key down pushes a little late every time
		var pl: Player = m.player
		var press := pl.enabled and Input.is_action_just_pressed("move_forward") or _ai_pump
		_held = _held + dt if _up(i) and (pl.enabled and Input.is_action_pressed("move_forward")) else 0.0
		if (press or _held > 0.28) and _up(i) and _wait <= 0.0:
			_held = 0.0
			_wait = 0.25
			Net.to_host("pump", null)
		if pl.enabled and Input.is_action_just_pressed("move_back"):
			Net.to_host("brake", true)
		elif Input.is_action_just_released("move_back"):
			Net.to_host("brake", false)
	_wait -= dt
	phase = move_toward(phase, phase_to, dt * PI / PUSH_T)
	if Net.is_host():
		if _brake != 0:
			fast = move_toward(fast, 0.0, dt * 3.2)
		fast = move_toward(fast, 0.0, dt * (0.17 + 0.035 * fast))
		if fast > 0.05:
			for id: int in Net.players:
				# somebody on the rails in front of it
				var a := _at(id)
				if a == Vector3.INF or not on(id).is_empty():
					continue
				var q := p.car.global_transform.affine_inverse() * a
				if absf(q.x) < 0.75 and -q.z * way > 0.0 and absf(q.z) < 1.9 and absf(q.y) < 1.2:
					fast = 0.0
		s += way * fast * dt
		var ends := Vector2(3.1, p.line_len - 3.1)
		if s < ends.x or s > ends.y:
			s = clampf(s, ends.x, ends.y)
			way = 1 if s < p.line_len * 0.5 else -1
			fast = 0.0
			_tell_car()
		_send[1] += dt
		_still[1] = 0.0 if fast > 0.0 or phase != phase_to else _still[1] + dt
		if _send[1] > 1.0 / 15.0 and _still[1] < 1.0:
			_send[1] = 0.0
			_tell_car()
		# left at the far end: after a while it is back at the station
		if (who.car as Array).any(func(id): return int(id) != 0):
			_idle[1] = 0.0
		else:
			_idle[1] += dt
			if _idle[1] > ALONE * 2.0 and absf(s - p.station_s) > 2.0:
				var near := false
				for id: int in Net.players:
					near = near or _at(id).distance_to(p.car.global_position) < 45.0 or _at(id).distance_to(p.along(p.station_s).origin) < 30.0
				if not near:
					s = p.station_s
					fast = 0.0
					_tell_car()
	else:
		s += way * fast * dt
		if not _car_net.is_empty():
			_car_net[0] += way * fast * dt
			s = lerpf(s, _car_net[0], 1.0 - exp(-7.0 * dt)) if absf(s - _car_net[0]) < 4.0 else _car_net[0]
	if _snd:
		if fast > 0.12 and not _snd.playing:
			_snd.volume_db = -60.0
			_snd.play()
		elif fast <= 0.12 and _snd.playing:
			_snd.stop()
		_snd.pitch_scale = clampf(0.55 + fast * 0.16, 0.5, 1.5)
		_snd.volume_db = move_toward(_snd.volume_db, clampf(-16.0 + fast * 3.2, -16.0, -2.0), dt * 400.0)

var _wait := 0.0
var _ai := Vector2.INF                 # tests: rows and pumps by itself
var _ai_pump := false

## Down from the handcar, on the side we look at.
func _beside(i: int) -> Vector3:
	var x := _shown.car.global_transform
	var look: Vector3 = -m.player.camera.global_basis.z
	var side := 1.0 if look.dot(x.basis.x) >= 0.0 else -1.0
	if i == 2:
		side = -1.0
	elif i == 3:
		side = 1.0
	var p := x * Vector3(side * 1.12, 0, float((SEATS.car[i][0] as Vector3).z))
	return Vector3(p.x, 0, p.z)
