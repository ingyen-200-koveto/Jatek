class_name Pairs
extends Node
## Everything two of us can do together, in the game's rules: one takes the bucket out of the other's hand,
## carries it about, gives it back or puts it down; one makes a step of their hands and the other goes up on
## it to the top of a wall, where the rare snails sit, and climbs down on whichever side they look. The host
## decides, every machine plays it the same way (the movements are in pair.gd and climb.gd). main.gd owns this
## and hands it the messages.

const NEAR := 2.7                      # how near the two have to be, as the host sees it

var m: Node                            # main.gd
var held := {}                         # who -> whose bucket hangs in their right hand
var bak := {}                          # who makes a step of their hands -> {spot, by, from, turn, walk, t}
var ups := {}                          # who goes up a wall, kneels on it or comes down -> {spot, from, turn, s, t, d, ...} (see _up)
var _takes: Array = []                 # buckets on their way from hand to hand: {who, of, t, fill, n, back}
var _stands := {}                      # who makes a step -> their own bucket, standing beside them on the ground
var _hint_t := 0.0

func _rig(id: int) -> CharRig:
	if id == Net.me():
		return m.player.rig
	return (m.remotes[id] as RemotePlayer).rig if m.remotes.has(id) else null

func _at(id: int) -> Vector3:
	return m._picker_pos(id)

## Where a hand would take hold of that picker's own bucket (world).
func _grip(id: int) -> Vector3:
	if id == Net.me():
		return m.player.view.grip_at()
	var r := _rig(id)
	return r.grip_at() if r else Vector3.ZERO

## Everything back in its place: the night is over, or we have gone home.
func clear() -> void:
	for id: int in held.keys():
		var r := _rig(id)
		if r:
			r.hold_second(false)
	held.clear()
	_takes.clear()
	for id: int in ups.keys():
		_end_up(id)
	for id: int in bak.keys():
		_end_bak(id)
	for n: Node in _stands.values():
		n.queue_free()
	_stands.clear()
	m.player.second = 0
	m.player.pair_lock = ""
	m.player.view.pair.stop()
	m.field.perch_at = -1

func left(id: int) -> void:
	if held.has(id):
		var of := int(held[id])
		held.erase(id)
		if Net.is_host() and m._lost.has(of):
			_home(of)
	for who: int in held.keys():
		if int(held[who]) == id:
			_gone(who)
	if ups.has(id):
		_end_up(id)
	if bak.has(id):
		_end_bak(id)
	for who: int in bak.keys():
		if int(bak[who].by) == id:
			_end_bak(who)
	_takes = _takes.filter(func(q): return int(q.who) != id and int(q.of) != id)

# --- what the player does ------------------------------------------------------------------------------

func said(kind: String, data: Variant) -> bool:
	match kind:
		"mate_take", "mate_back", "mate_give", "mate_up", "second_down", "bak_off", "bak_down", "bak_grab":
			Net.to_host(kind, data)
			return true
	return false

func use(id: String) -> bool:
	if not id.begins_with("bak:"):
		return false
	if Net.players.size() < 2:
		m._show_hint("hint_bak_solo", 6.0, true)
		Game.play("click", -8.0, 0.7)
	else:
		Net.to_host("bak_on", int(id.get_slice(":", 1)))
	return true

# --- the host decides ------------------------------------------------------------------------------------

func on_msg(kind: String, from: int, data: Variant) -> bool:
	var host := Net.is_host()
	var on: bool = m.mode == m.Mode.PLAY
	match kind:
		"mate_take":
			if host and on:
				_host_take(from, int(data))
		"mate_give":
			if host and on and held.has(from):
				_host_home(from)
		"mate_back":
			if host and on and int(held.get(int(data), 0)) == from:
				_host_home(int(data))
		"second_down":
			if host and on and held.has(from):
				_host_down(from)
		"bak_on":
			var i := int(data)
			if host and on and i >= 0 and i < m.world.walls.size() and not _busy(from) and not _taken_spot(i) and before(i, _at(from)):
				_leave_cart(from)
				Net.to_all("bak", [from, i])
		"bak_off":
			if host and bak.has(from) and int(bak[from].by) == 0:
				Net.to_all("bak", [from, -1])
		"mate_up":
			var who := int(data)
			if host and on and bak.has(who) and int(bak[who].by) == 0 and not _busy(from) and _at(from).distance_to(_at(who)) < NEAR and before(int(bak[who].spot), _at(from)):
				_leave_cart(from)
				Net.to_all("wall_up", [from, int(bak[who].spot), who])
		"bak_down":
			if host and ups.has(from) and int(ups[from].s) < 2 and float(ups[from].t) > Climb.UP - 0.5:
				Net.to_all("wall_down", [from, bool(data)])
		"bak_grab":
			if host and ups.has(from) and int(ups[from].s) == 1:
				Net.to_all("bak_snail", [from, int(data)])
		"second":
			if typeof(data) == TYPE_ARRAY:
				_taken(int(data[0]), int(data[1]), float(data[2]), int(data[3]))
		"second_home":
			if typeof(data) == TYPE_ARRAY:
				_going_home(int(data[0]), int(data[1]))
		"second_gone":
			_gone(int(data))
		"bak":
			if typeof(data) == TYPE_ARRAY:
				if int(data[1]) >= 0:
					_bak(int(data[0]), int(data[1]))
				else:
					_end_bak(int(data[0]))
		"wall_up":
			if typeof(data) == TYPE_ARRAY:
				_up(int(data[0]), int(data[1]), int(data[2]))
		"wall_down":
			if typeof(data) == TYPE_ARRAY and ups.has(int(data[0])):
				ups[int(data[0])].way = 0 if bool(data[1]) else 1
		"bak_snail":
			if typeof(data) == TYPE_ARRAY and ups.has(int(data[0])):
				var s: Snail = m.field.get_snail(int(data[1]))
				var at: Vector3 = s.global_position if s else (m.errands.on_wall() if int(data[1]) < 0 else Vector3.INF)
				if at != Vector3.INF:
					ups[int(data[0])].grab = at
					ups[int(data[0])].gt = 0.0
		_:
			return false
	return true

func _busy(id: int) -> bool:
	return held.has(id) or held.values().has(id) or at_wall(id) or aboard(id)

## They sit in the boat, on the handcar or on a bicycle.
func aboard(id: int) -> bool:
	return m.bikes.on(id) >= 0 or not (m.rides.on(id) as Array).is_empty()

## They hold their hands for somebody, or are on their way over a wall.
func at_wall(id: int) -> bool:
	return bak.has(id) or ups.has(id)

## Both hands are needed: the handcart they pull stays where it is.
func _leave_cart(id: int) -> void:
	if m.cart_by == id:
		m._host_cart("cart_let", id, null)

## Somebody holds their hands there, or is up on that wall.
func _taken_spot(i: int) -> bool:
	return bak.values().any(func(b): return int(b.spot) == i) or ups.values().any(func(u): return int(u.spot) == i)

## On the side of wall i where one can be helped up?
func before(i: int, at: Vector3) -> bool:
	return ((m.world.walls[i].x as Transform3D).affine_inverse() * at).z > 0.0

func _host_take(who: int, of: int) -> void:
	if who == of or not Net.players.has(of) or held.has(who) or held.values().has(of) or m._lost.has(of) or m.cart_by == of:
		return
	if _at(who).distance_to(_at(of)) > NEAR or _busy(of) or _busy(who):
		return
	var b: Array = m.buckets.get(of, [])
	m._lost[of] = b
	m.buckets[of] = []
	Net.to_all("second", [who, of, clampf(m._kg(b) / Net.capacity(of), 0.0, 1.0), b.size()])

## Back into its owner's hand.
func _host_home(who: int) -> void:
	var of := int(held[who])
	if not Net.players.has(of) or m._stray.has(of) or _at(who).distance_to(_at(of)) > NEAR + 0.6:
		_host_down(who)
		return
	_home(of)
	Net.to_all("second_home", [who, of])

func _home(of: int) -> void:
	var b: Array = m._lost.get(of, [])
	m._lost.erase(of)
	b.append_array(m.buckets.get(of, []))
	m.buckets[of] = b
	Net.to_peer(of, "bucket", b)
	if not held.values().has(of):
		Net.to_all("deer_back", of)

## Onto the ground beside whoever carries it; its owner picks it up by walking up to it.
func _host_down(who: int) -> void:
	var of := int(held[who])
	var p := _at(who)
	var r := _rig(who)
	if r:
		p += r.global_basis.orthonormalized() * Vector3(0.34, 0, -0.22)
	Net.to_all("second_gone", who)
	Net.to_all("bucket_down", [of, p.x, p.z, who])

## What is in the bucket in that picker's right hand is sold along with their own.
func sold(who: int) -> Array:
	if not held.has(who):
		return []
	var of := int(held[who])
	var b: Array = (m._lost.get(of, []) as Array).duplicate()
	m._lost[of] = []
	return b

## It has been sold: both buckets are empty.
func emptied(who: int) -> void:
	if not held.has(who):
		return
	var r := _rig(who)
	if r and r.arms.second:
		Gear.set_fill(r.arms.second, 0.0, 0)
	if who == Net.me():
		m.player.second_kg = 0.0
		m.player.view.pair.empty()

func host_over() -> void:
	for who: int in held.keys():
		var of := int(held[who])
		if m._lost.has(of):
			var b: Array = m._lost[of]
			b.append_array(m.buckets.get(of, []))
			m.buckets[of] = b
			m._lost.erase(of)

# --- and everybody sees it ---------------------------------------------------------------------------------

func _taken(who: int, of: int, fill: float, n: int) -> void:
	held[who] = of
	_takes.append({"who": who, "of": of, "t": 0.0, "fill": fill, "n": n, "back": false})
	if who == Net.me():
		m.player.second = of
		m.player.second_kg = fill * Net.capacity(of)
		m.player.view.pair.take(_grip.bind(of), fill, n)
		m.player.paper.open(false)
	elif of == Net.me():
		m.player.view.robbed(func(): return _rig(who).global_transform * Vector3(0, 0.62, 0) if _rig(who) else Vector3.ZERO)
	if of == Net.me():
		m.tell(Game.t("n_took_me") % Net.player_name(who), 7.0)

func _going_home(who: int, of: int) -> void:
	held.erase(who)
	_takes = _takes.filter(func(q): return int(q.who) != who)
	_takes.append({"who": who, "of": of, "t": 0.0, "fill": 0.0, "n": 0, "back": true})
	if who == Net.me():
		m.player.second = 0
		m.player.view.pair.give(func(): return _rig(of).global_transform * Vector3(-0.30, 0.46, -0.16) if _rig(of) else Vector3.ZERO)

## It is not in their hand any more.
func _gone(who: int) -> void:
	held.erase(who)
	_takes = _takes.filter(func(q): return int(q.who) != who)
	var r := _rig(who)
	if r:
		r.hold_second(false)
		Pair.clear(r)
		r.arms.tug = Vector3.ZERO
	if who == Net.me():
		m.player.second = 0
		m.player.view.pair.let_go()

func step(dt: float) -> void:
	_mates()
	for it: Dictionary in m.world.interactables:
		if String(it.id).begins_with("bak:"):
			var i := int(String(it.id).get_slice(":", 1))
			it["off"] = m.mode != m.Mode.PLAY or m.player.second != 0 or _taken_spot(i) or not before(i, m.player.position)
	for q: Dictionary in _takes.duplicate():
		q.t = float(q.t) + dt
		_hand_over(q, dt)
	for who: int in bak.keys():
		_leg_up(who, dt)
	for who: int in ups.keys():
		_on_the_wall(who, dt)
	if _hint_t >= 0.0 and Net.players.size() > 1 and m.mode == m.Mode.PLAY:
		_hint_t += dt
		if _hint_t > 0.5:
			_hint_t = 0.0
			for w: Dictionary in m.world.walls:
				if (w.x as Transform3D).origin.distance_to(m.player.position) < 7.0:
					_hint_t = -1.0
					m._show_hint("hint_bak", 9.0)
					break

func _mates() -> void:
	var p: Player = m.player
	p.mates.clear()
	if m.mode != m.Mode.PLAY:
		return
	for id: int in m.remotes:
		var rp := m.remotes[id] as RemotePlayer
		if rp.visible and not rp.is_down() and not aboard(id):
			p.mates[id] = {"at": rp.global_position, "lost": rp.lost or held.values().has(id), "second": int(held.get(id, 0)), "pull": m.cart_by == id,
				"holds": bak.has(id) and int(bak[id].by) == 0 and not _taken_up(int(bak[id].spot)) and before(int(bak[id].spot), p.position)}

## A bucket goes from one hand into another.
func _hand_over(q: Dictionary, _dt: float) -> void:
	var who := int(q.who)
	var of := int(q.of)
	var t := float(q.t)
	var r := _rig(who)
	var o := _rig(of)
	if r == null or o == null:
		_takes.erase(q)
		return
	var grip := _grip(of)
	var sack := r.arms.cont_bar == "neck"
	if sack:
		grip.y -= 0.05                     # round the sack's neck, under their fist
	var me := who == Net.me()
	# out to it and back, a step nearer if it is too far for these arms
	var out := Pair.ease_(t / Pair.REACH) * (1.0 - Pair.ease_((t - Pair.REACH - Pair.TUG) / Pair.HOME))
	var base := (r.get_parent() as Node3D).global_transform
	var way := grip - base.origin
	way.y = 0.0
	if bool(q.back):
		grip = o.global_transform * Vector3(-0.30, 0.46, -0.16) if of != Net.me() else m.player.camera.global_transform * Vector3(-0.22, -0.50, -0.45)
		way = grip - base.origin
		way.y = 0.0
	if not me and not (r.get_parent() is RemotePlayer and (r.get_parent() as RemotePlayer).fixed):
		r.position = base.basis.inverse() * (way.normalized() * clampf(way.length() - 0.50, 0.0, 0.9) * out)
	r.arms.bow = 0.26 * out
	var s := r.global_transform * Vector3(0.225, 0.70, 0.0)
	var dir := (grip - s).normalized()
	if bool(q.back):
		var given := t >= Pair.REACH
		r.arms.give = [grip, Pair.ease_(t / Pair.REACH)] if not given else null
		if given and r.arms.second:
			var from := r.grip2_at() if not me else grip
			r.hold_second(false)
			if of == Net.me():
				m.player.view.got_back(from)
				m._deer_back(of)
			else:
				o.arms.came[0] = [from, 1.0]
				m._deer_back(of)
			Game.play_at("clink", from, self, -6.0, 1.15)
	else:
		if t < Pair.REACH + Pair.TUG:
			r.arms.task[1] = [ArmRig.glove(dir, Vector3.UP, grip - dir * 0.10), "reach" if t < Pair.REACH * 0.7 else ("neck" if sack else "wire"), Vector3(0.6, -0.8, 0.5), Pair.ease_(t / Pair.REACH)]
			o.arms.tug = (s - grip).normalized() * 0.07 * Pair.ease_((t - Pair.REACH) / Pair.TUG)
		elif not bool(q.get("got", false)):
			q["got"] = true
			r.arms.task[1] = null
			o.arms.tug = Vector3.ZERO
			r.hold_second(true, grip, float(q.fill))
			if me:
				r._own_first()
			if of == Net.me():
				m.player.set_bucket([])
				m.player.set_lost(true)
			else:
				(m.remotes[of] as RemotePlayer).set_lost(true)
			Game.play_at("clink", grip, self, -3.0, 0.95)
	if t >= Pair.TAKE:
		_takes.erase(q)
		r.position = Vector3.ZERO
		r.arms.bow = 0.0
		r.arms.give = null

# --- up the wall ------------------------------------------------------------------------------------------

func _taken_up(i: int) -> bool:
	return ups.values().any(func(u): return int(u.spot) == i)

func _wall(q: Dictionary) -> Transform3D:
	return m.world.walls[int(q.spot)].x

## How that one is turned now, seen from the wall.
func _turned(id: int, w: Transform3D) -> float:
	var yaw: float = m.player.yaw if id == Net.me() else (m.remotes[id] as RemotePlayer).rotation.y if m.remotes.has(id) else 0.0
	return wrapf(yaw - w.basis.get_euler().y, -PI, PI)

## Somebody goes to that wall and will make a step of their hands.
func _bak(who: int, spot: int) -> void:
	var w: Transform3D = m.world.walls[spot].x
	var from := w.affine_inverse() * _at(who)
	from.y = 0.0
	bak[who] = {"spot": spot, "by": 0, "from": from, "turn": _turned(who, w), "walk": Climb.walk_time(from, Climb.HOLD_AT), "t": 0.0}
	if who == Net.me():
		var p: Player = m.player
		p.pair_lock = "hold"
		p.pair_dress(true)
		p.view.pair.spot = w
		p.view.pair.on_wall = "body"
		p.view.pair.t = -1.0
		p.paper.open(false)

## And somebody goes up on them. s: 0 on the way up (t below 0: walking up to it), 1 on top, 2 on the way down (d).
## way: which side they want to get down on, once they can: 0 back where they came from, 1 the other one (-1: not yet).
func _up(id: int, spot: int, who: int) -> void:
	var w: Transform3D = m.world.walls[spot].x
	var from := w.affine_inverse() * _at(id)
	from.y = 0.0
	var walk := Climb.walk_time(from, Climb.START)
	ups[id] = {"spot": spot, "from": from, "turn": _turned(id, w), "walk": walk, "s": 0, "t": -walk, "d": 0.0, "way": -1, "face": 0.0, "shift": 0.0,
		"grab": Vector3.INF, "gt": -1.0, "over": _can_land(w, false), "deep": Pair.TOP}
	if bak.has(who):
		bak[who].by = id
	if id == Net.me():
		var p: Player = m.player
		p.pair_lock = "up"
		p.pair_dress(true)
		p.view.pair.on_wall = "body"
		p.paper.open(false)
	var r := _rig(id)
	if r:
		r.arms.sling = true

## How deep it is on that side of the wall, from its top.
func _deep(w: Transform3D, near: bool) -> float:
	var deep := Pair.TOP
	for n in 2:
		var p := w * Climb.edge(near) * Climb.landing(deep)
		deep = clampf(w.origin.y + Pair.TOP - m.world.floor_y(p.x, p.z), 0.5, 3.2)
	return deep

## Is there room to land on that side, and is it not too deep?
func _can_land(w: Transform3D, near: bool) -> bool:
	var deep := _deep(w, near)
	if deep > 2.6:
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.28
	c.height = 1.2
	q.shape = c
	q.collision_mask = 1
	for out: float in [0.0, 0.25]:
		var p := w * Climb.edge(near) * (Climb.landing(deep) + Vector3(0, 0, out))
		q.transform = Transform3D(Basis(), p + Vector3(0, 0.80, 0))
		if not (m.player as Player).get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return false
	return true

## Their bucket waits on the ground just below their hand (one on the back stays where it is).
func _stand_down(id: int) -> void:
	var r := _rig(id)
	if _stands.has(id) or r == null or r.arms.cont == null or not r.container.visible:
		return
	if id == Net.me() and m.player.bucket_lost:
		return
	var b := Gear.tied_model(Gear.container_tier())
	var fill: float = m.player.bucket_kg / m.player.capacity() if id == Net.me() else (m.remotes[id] as RemotePlayer).fill_k
	Gear.set_fill(b, fill, int(fill * 60.0))
	Gear.lay_handle(b)
	b.scale = Vector3.ONE * r.arms.cont_scale
	add_child(b)
	var p := r.container.global_position
	p.y = m.world.floor_y(p.x, p.z)
	b.global_position = p
	b.rotation.y = r.container.global_rotation.y
	_stands[id] = b
	if id == Net.me():
		r.container.visible = false
	else:
		(m.remotes[id] as RemotePlayer).set_aside(true)
	Game.play_at("clink", p, self, -12.0, 0.8)

## And they bend down and take it up again.
func _take_up(id: int) -> void:
	if not _stands.has(id):
		return
	var b := _stands[id] as Node3D
	var at := b.global_transform * Vector3(0, float(b.get_meta("grip", 0.4)) * 0.8, 0)
	b.queue_free()
	_stands.erase(id)
	var r := _rig(id)
	if r and r.container:
		# (it stands there until the hand is down)
		r.arms.came[0] = [at, 1.0 + r.bend_to(at, m.world.floor_y, true) / Pair.HOME]
	if id == Net.me():
		m.player.view.got_back(at)
	elif m.remotes.has(id):
		(m.remotes[id] as RemotePlayer).set_aside(false)

func _end_bak(who: int) -> void:
	if not bak.has(who):
		return
	bak.erase(who)
	_take_up(who)
	var r := _rig(who)
	if r:
		Climb.let_go(r)
	_free(who)

func _end_up(id: int) -> void:
	if not ups.has(id):
		return
	var u: Dictionary = ups[id]
	ups.erase(id)
	for who: int in bak:
		if int(bak[who].by) == id:
			bak[who].by = 0
	var r := _rig(id)
	if r:
		Climb.let_go(r)
	if id == Net.me():
		# (never inside the wall, whatever broke it off)
		var p: Player = m.player
		var w := _wall(u)
		var at := w.affine_inverse() * p.position
		if absf(at.x) < 2.0 and at.z < 0.32 and at.z > -Climb.THICK - 0.32:
			at.z = 0.45 if int(u.s) < 2 or int(u.way) == 0 else -Climb.THICK - 0.45
			p.position = w * at
		p.position.y = m.world.floor_y(p.position.x, p.position.z)
		m.field.perch_at = -1
	_free(id)

## They stand and look where they like again.
func _free(id: int) -> void:
	if id == Net.me():
		var p: Player = m.player
		p.pair_lock = ""
		p.pair_say = ""
		p.pair_body = null
		p.pair_own(false)
		p.pair_dress(false)
		p.view.pair.on_wall = ""
		p.rig.rotation.y = 0.0
	elif m.remotes.has(id):
		(m.remotes[id] as RemotePlayer).fixed = false

func _place(id: int, x: Transform3D, eye := -1.0) -> void:
	if id == Net.me():
		var p: Player = m.player
		p.position = x.origin
		p.rig.rotation.y = x.basis.get_euler().y - p.yaw
		p.pair_eye = eye
	elif m.remotes.has(id):
		var rp := m.remotes[id] as RemotePlayer
		rp.fixed = true
		rp.fix = x

## Our own eyes are led where one looks while doing this; the mouse can still pull them away.
func _look(w: Transform3D, turn: float, up: float, how_fast: float, dt: float) -> void:
	var p: Player = m.player
	var k := 1.0 - exp(-how_fast * dt)
	p.yaw = lerp_angle(p.yaw, w.basis.get_euler().y + turn, k)
	p.pitch = lerpf(p.pitch, up, k)

## Walks somebody up to the place where it begins; true when they are there.
func _walks(id: int, q: Dictionary, w: Transform3D, to: Vector3, turn: float, t: float, around: bool, dt: float) -> bool:
	var u := clampf(t / float(q.walk), 0.0, 1.0)
	var at := Climb.path(q.from, to, u, around)
	var next := Climb.path(q.from, to, minf(1.0, u + 0.04), around)
	var way := next - at
	var face := float(q.turn)
	if way.length() > 0.002:
		face = lerp_angle(face, atan2(-way.x, -way.z), smoothstep(0.0, 0.3, u))
	face = lerp_angle(face, turn, smoothstep(0.55, 1.0, u))
	var p := w * at
	p.y = lerpf(m.world.floor_y(p.x, p.z), w.origin.y, smoothstep(0.7, 1.0, u))
	_place(id, Transform3D(w.basis * Basis(Vector3.UP, face), p), Player.EYE)
	var r := _rig(id)
	if r and u < 1.0:
		r.play("walk", 0.15)
	if id == Net.me():
		# (whoever goes up looks at the hands they are going to step into)
		_look(w, turn - (0.60 if around else 0.0), -0.55 if around else -0.32, 6.0, dt)
	return u >= 1.0

## The one with the hands: over there, down on their haunches, up with the friend, and they are free again.
func _leg_up(who: int, dt: float) -> void:
	var b: Dictionary = bak[who]
	var w := _wall(b)
	var r := _rig(who)
	if r == null:
		return
	b.t = float(b.t) + dt
	if float(b.t) < float(b.walk):
		_walks(who, b, w, Climb.HOLD_AT, PI / 2, b.t, false, dt)
		return
	var down := clampf((float(b.t) - float(b.walk)) / Climb.SQUAT, 0.0, 1.0)
	var u: Dictionary = ups.get(int(b.by), {})
	var t := float(u.t) if not u.is_empty() else -1.0
	var x := Climb.friend(t, down)
	x.moved(w)
	Climb.put(r, x)
	if down > 0.55:
		_stand_down(who)
	_place(who, w * Climb.friend_at(), lerpf(Player.EYE, x.eyes().y - w.origin.y, x.k * down))
	if who == Net.me():
		var fp: FpPair = m.player.view.pair
		fp.on_wall = "cup" if t < Climb.OFF + 0.2 else "body"
		fp.t = t
		m.player.pair_say = "prompt_bak_off" if int(b.by) == 0 else ""
		if down < 1.0:
			_look(w, PI / 2, -0.62, 6.0, dt)
		elif t > 0.0:
			# at the boot in our hands, and up after the friend when it leaves them
			_look(w, PI / 2 - 0.35 * smoothstep(0.9, 1.5, t), lerpf(-0.66 + 0.20 * smoothstep(0.8, 1.2, t), 0.42, smoothstep(1.15, 1.75, t)), 5.0, dt)
	if t >= Climb.FREE:
		_end_bak(who)

## The one who climbs.
func _on_the_wall(id: int, dt: float) -> void:
	var u: Dictionary = ups[id]
	var w := _wall(u)
	var r := _rig(id)
	if r == null:
		return
	var me := id == Net.me()
	var p: Player = m.player
	var b: Climb.Body
	match int(u.s):
		0:
			u.t = float(u.t) + dt
			var t := float(u.t)
			if t < 0.0:
				_walks(id, u, w, Climb.START, 0.0, t + float(u.walk), true, dt)
				return
			b = Climb.going_up(t, Climb.friend(t))
			if me:
				b.back = w.basis * Climb.own_back(t, b.eyes())
				var g := Climb.row(Climb.SIGHT, t)
				_look(w, deg_to_rad(g[1]), deg_to_rad(g[2]), 7.0 * (1.0 - 0.8 * smoothstep(Climb.UP - 0.5, Climb.UP, t)), dt)
				if t > Climb.UP - 0.25:
					m.field.perch_at = int(u.spot)
			for k: Array in STEPS:
				if t >= float(k[0]) and t - dt < float(k[0]):
					Game.play_at(k[1], (w * (b.ankle[1] as Vector3)), self, k[2], k[3])
			if t >= Climb.UP:
				u.s = 1
				u.t = Climb.UP
		1:
			b = _kneels(id, u, w, dt)
		2:
			u.d = float(u.d) + dt
			var d := float(u.d)
			var deep := float(u.deep)
			var near := int(u.way) == 0
			b = Climb.going_down(d, deep)
			b.moved(Climb.edge(near))
			var land := Climb.HOP + Climb.fall_time(deep)
			if d >= land and d - dt < land:
				var at := w * Climb.edge(near) * Climb.landing(deep)
				Game.play_at("step_grass1", at, self, 4.0, 0.8)
				Game.play_at("step_leaf2", at, self, 1.0, 0.85)
			if d > land + 0.16:
				r.arms.sling = false
			if me:
				var g := Climb.row(Climb.SIGHT_DOWN, d if d < land else 1.3 + (d - land))
				_look(w, (PI if near else 0.0) + deg_to_rad(g[1]), deg_to_rad(g[2]), 7.0, dt)
			if d >= Climb.down_len(deep):
				b.moved(w)
				_place(id, _grounded(b.root(), w, deep), Player.EYE)
				_end_up(id)
				return
	b.moved(w)
	Climb.put(r, b)
	_place(id, _grounded(b.root(), w, float(u.deep) if int(u.s) == 2 else Pair.TOP), Player.EYE)
	if me:
		var fp: FpPair = p.view.pair
		fp.spot = w
		fp.on_wall = ["up", "body", "down"][int(u.s)]
		fp.t = float(u.d) if int(u.s) == 2 else float(u.t)
		fp.air = Climb.fall_time(u.deep)
		p.pair_body = b
		p.pair_head = 1.0 - smoothstep(0.08, Climb.LAND, float(u.d) - Climb.HOP - Climb.fall_time(u.deep)) if int(u.s) == 2 else 1.0
		p.pair_own(int(u.s) != 1 and float(u.t) > 0.05)

const STEPS := [[0.30, "step_grass1", -10.0, 1.1], [0.84, "step_grass2", -8.0, 1.0], [1.24, "slide", -14.0, 1.2], [1.60, "slide", -10.0, 0.85], [2.24, "slide", -13.0, 1.0], [2.58, "step_grass1", -10.0, 0.85]]

## Nobody's place is under the ground, however deep they squat.
func _grounded(x: Transform3D, w: Transform3D, deep: float) -> Transform3D:
	x.origin.y = maxf(x.origin.y, w.origin.y + Pair.TOP - deep)
	return x

## On top: they turn where they look, reach for what sits there, and get down when they want to.
func _kneels(id: int, u: Dictionary, w: Transform3D, dt: float) -> Climb.Body:
	var me := id == Net.me()
	var p: Player = m.player
	var way := int(u.way)
	if me and way < 0 and float(u.t) < Climb.UP + 0.5:
		# there they are: the first look is for what they came for
		u.t = float(u.t) + dt
		var what := _prize(int(u.spot))
		if what != Vector3.INF:
			var to := w.affine_inverse() * what - Climb.MID
			_look(w, atan2(-to.x, -to.z), -1.12, 8.0, dt)
	var look := wrapf(_look_of(id) - w.basis.get_euler().y, -PI, PI)
	if way >= 0:
		look = PI if way == 0 else 0.0
		m.field.perch_at = -1 if me else m.field.perch_at
		if me:
			_look(w, look, -0.30, 6.0, dt)
	var off := angle_difference(float(u.face), look)
	# the eyes and the trunk go first, the knees follow with a little shuffle
	if way >= 0 or absf(off) > 0.8 or float(u.shift) > 0.0 and absf(off) > 0.12:
		u.shift = minf(1.0, float(u.shift) + dt * 8.0)
		u.face = rotate_toward(float(u.face), look, (6.5 if way >= 0 else 4.0) * dt)
	else:
		u.shift = maxf(0.0, float(u.shift) - dt * 5.0)
	if float(u.gt) >= 0.0:
		u.gt = float(u.gt) + dt
	var gt := float(u.gt)
	if me and way < 0 and gt >= 0.0 and gt < 0.42 and u.grab != Vector3.INF:
		# bending over it: the eyes stay on it
		var to := (u.grab as Vector3) - p.camera.global_position
		p.pitch = lerpf(p.pitch, clampf(atan2(to.y, Vector2(to.x, to.z).length()) + 0.20, -1.15, -0.6), 1.0 - exp(-9.0 * dt))
	var there := Pair.ease_(gt / 0.22) * (1.0 - Pair.ease_((gt - 0.72) / 0.28)) if gt >= 0.0 else 0.0
	var back := Pair.ease_((gt - 0.34) / 0.28) if gt >= 0.0 else 0.0
	if me:
		var over: bool = u.over and absf(look) < PI / 2
		p.pair_near = not over
		p.pair_say = "prompt_bak_over" if over else "prompt_bak_down"
	if way >= 0 and absf(angle_difference(float(u.face), look)) < 0.02:
		u.s = 2
		u.d = 0.0
		u.deep = _deep(w, way == 0)
		if me:
			p.pair_say = ""
	var b := Climb.on_top(float(u.face), angle_difference(float(u.face), look), float(u.shift), w.affine_inverse() * (u.grab as Vector3) if u.grab != Vector3.INF else Vector3.INF, there, back)
	if me:
		# (our own camera does not dive over what the hand is after)
		b.back = w.basis * Basis(Vector3.UP, float(u.face)) * Vector3(0, 0.10, 0.30) * there * (1.0 - back)
	return b

## What waits on top of that wall (world; INF: nothing).
func _prize(spot: int) -> Vector3:
	for c: Snail in m.field.snails.values():
		if c.perch == spot and c.state == Snail.State.CRAWL:
			return c.global_position
	return m.errands.on_wall(spot)

func _look_of(id: int) -> float:
	return m.player.yaw if id == Net.me() else (m.remotes[id] as RemotePlayer).look_yaw() if m.remotes.has(id) else 0.0

## Test runs: how it is on both sides of that wall, and whether one can walk back from the other side of it.
func wall_report(i: int) -> String:
	var w: Transform3D = m.world.walls[i].x
	var space := (m.player as Player).get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.26
	c.height = 1.1
	q.shape = c
	q.collision_mask = 1
	var out := "at %s, over %s near %s, deep %.2f / %.2f" % [w.origin.snapped(Vector3.ONE * 0.1), _can_land(w, false), _can_land(w, true), _deep(w, false), _deep(w, true)]
	for near: bool in [false, true]:
		var p := w * Climb.edge(near) * Climb.landing(_deep(w, near))
		q.transform = Transform3D(Basis(), Vector3(p.x, m.world.floor_y(p.x, p.z) + 0.80, p.z))
		for h: Dictionary in space.intersect_shape(q, 4):
			out += "; %s side: %s of %s" % ["near" if near else "far", (h.collider as Node).name, (h.collider as Node).get_parent().name]
	var a := w * Climb.edge(false) * Climb.landing(_deep(w, false))
	var b := w * Climb.START
	var step := 0.4
	var seen := {Vector2i.ZERO: true}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	var n := 0
	while n < open.size() and n < 12000:
		var at := open[n]
		n += 1
		var x := a.x + at.x * step
		var z := a.z + at.y * step
		if Vector2(x - b.x, z - b.z).length() < 0.5:
			return out + "; back on foot: yes (%d)" % n
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var to := at + d
			if seen.has(to):
				continue
			seen[to] = true
			var tx := a.x + to.x * step
			var tz := a.z + to.y * step
			if absf(m.world.floor_y(tx, tz) - m.world.floor_y(x, z)) > 0.45:
				continue
			q.transform = Transform3D(Basis(), Vector3(tx, m.world.floor_y(tx, tz) + 0.80, tz))
			if space.intersect_shape(q, 1).is_empty():
				open.append(to)
	return out + "; back on foot: NO (%d)" % n

## Test runs: places round (x, z) where such a wall would stand free, with room on both sides of it.
func wall_room(x: float, z: float, r: float) -> void:
	var space := (m.player as Player).get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var c := BoxShape3D.new()
	c.size = Vector3(4.6, 1.9, 4.6)
	q.shape = c
	q.collision_mask = 1
	var found: Array = []
	var px := x - r
	while px <= x + r:
		var pz := z - r
		while pz <= z + r:
			for a in 6:
				var yaw := a * PI / 6.0
				var b := Basis(Vector3.UP, yaw)
				var lo := INF
				var hi := -INF
				var grass := true
				for d: Vector3 in [Vector3(-2, 0, 0), Vector3(2, 0, 0), Vector3(0, 0, 2.2), Vector3(0, 0, -2.2), Vector3(-1.7, 0, 0.4), Vector3(1.7, 0, 0.4), Vector3.ZERO]:
					var p := Vector3(px, 0, pz) + b * d
					var y: float = m.world.floor_y(p.x, p.z)
					lo = minf(lo, y)
					hi = maxf(hi, y)
					grass = grass and String(m.world.surface(p.x, p.z)) == "grass"
				if not grass or hi - lo > 0.35:
					continue
				q.transform = Transform3D(b, Vector3(px, hi + 1.05, pz))
				if space.intersect_shape(q, 1).is_empty():
					found.append([snappedf(hi - lo, 0.01), snappedf(px, 0.1), snappedf(pz, 0.1), snappedf(yaw, 0.01)])
			pz += 1.0
		px += 1.0
	found.sort_custom(func(f, g): return f[0] < g[0])
	print("[pairs] room for a wall at %d places: %s" % [found.size(), str(found.slice(0, 40))])
