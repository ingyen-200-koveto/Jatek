class_name Pairs
extends Node
## Everything two of us can do together, in the game's rules: one takes the bucket out of the other's hand,
## carries it about, gives it back or puts it down; one makes a step of their hands and the other goes up on
## it to the top of a wall, where the rare snails sit. The host decides, every machine plays it the same way
## (the movements are in pair.gd). main.gd owns this and hands it the messages.

const NEAR := 2.7                      # how near the two have to be, as the host sees it

var m: Node                            # main.gd
var held := {}                         # who -> whose bucket hangs in their right hand
var bak := {}                          # who makes a step -> {spot, by, t, d, from, grab, gt}
var _takes: Array = []                 # buckets on their way from hand to hand: {who, of, t, fill, n, back}
var _stands := {}                      # who is up on a wall -> their own bucket, standing on the ground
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
	for id: int in bak.keys():
		_end_bak(id)
	bak.clear()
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
	for who: int in bak.keys():
		if who == id or int(bak[who].by) == id:
			_end_bak(who)
			bak.erase(who)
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
			if host and on and i >= 0 and i < m.world.walls.size() and not bak.has(from) and not _busy(from) and not bak.values().any(func(b): return int(b.spot) == i):
				Net.to_all("bak", [from, i, 0])
		"bak_off":
			if host and bak.has(from):
				Net.to_all("bak", [from, -1, 0] if int(bak[from].by) == 0 else [from, -2, 0])
		"mate_up":
			var who := int(data)
			if host and on and bak.has(who) and int(bak[who].by) == 0 and not _busy(from) and _at(from).distance_to(_at(who)) < NEAR:
				Net.to_all("bak", [who, int(bak[who].spot), from])
		"bak_down":
			for who: int in bak:
				if host and int(bak[who].by) == from and float(bak[who].d) < 0.0:
					Net.to_all("bak", [who, -3, from])
					break
		"bak_grab":
			for who: int in bak:
				if host and int(bak[who].by) == from:
					Net.to_all("bak_snail", [who, int(data)])
					break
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
				_bak(int(data[0]), int(data[1]), int(data[2]))
		"bak_snail":
			if typeof(data) == TYPE_ARRAY and bak.has(int(data[0])):
				var s: Snail = m.field.get_snail(int(data[1]))
				var at: Vector3 = s.global_position if s else (m.errands.on_wall() if int(data[1]) < 0 else Vector3.INF)
				if at != Vector3.INF:
					bak[int(data[0])].grab = at
					bak[int(data[0])].gt = 0.0
		_:
			return false
	return true

func _busy(id: int) -> bool:
	if held.has(id) or held.values().has(id):
		return true
	for who: int in bak:
		if who == id or int(bak[who].by) == id:
			return true
	return false

func _host_take(who: int, of: int) -> void:
	if who == of or not Net.players.has(of) or held.has(who) or held.values().has(of) or m._lost.has(of) or m.cart_by == of:
		return
	if _at(who).distance_to(_at(of)) > NEAR or bak.has(of) or bak.has(who):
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
		m.ui.notify("bucket", Game.t("n_took_t"), Game.t("n_took_me") % Net.player_name(who))
	elif who != Net.me():
		m.ui.notify("bucket", Game.t("n_took_t"), Game.t("n_took") % [Net.player_name(who), Net.player_name(of)])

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
		r.play("pick", 0.12)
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
			it["off"] = m.mode != m.Mode.PLAY or m.player.second != 0 or bak.values().any(func(b): return int(b.spot) == i)
	for q: Dictionary in _takes.duplicate():
		q.t = float(q.t) + dt
		_hand_over(q, dt)
	for who: int in bak.keys():
		_leg_up(who, dt)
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
		if rp.visible and not rp.is_down():
			p.mates[id] = {"at": rp.global_position, "lost": rp.lost or held.values().has(id), "second": int(held.get(id, 0)), "pull": m.cart_by == id,
				"holds": bak.has(id) and int(bak[id].by) == 0}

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

## spot: which wall; -1: they have stopped, -2: they stop as soon as whoever is up there is down, -3: that one jumps down.
func _bak(who: int, spot: int, by: int) -> void:
	if spot == -1:
		_end_bak(who)
		bak.erase(who)
		return
	if spot < -1:
		if bak.has(who):
			if float(bak[who].d) < 0.0:
				bak[who].d = 0.0
				Game.play_at("step_grass1", _at(int(bak[who].by)), self, -6.0, 0.8)
			if spot == -2:
				bak[who]["stop"] = true
		return
	var w: Transform3D = m.world.walls[spot].x
	if not bak.has(who):
		bak[who] = {"spot": spot, "by": 0, "t": -1.0, "d": -1.0, "from": Vector3.ZERO, "grab": Vector3.INF, "gt": -1.0}
		_stand_down(who, w, Vector3(0.95, 0, 0.62))
		if who == Net.me():
			var p: Player = m.player
			p.pair_lock = "hold"
			p.yaw = Pair.holder(w).basis.get_euler().y
			p.pitch = -0.62
			p.view.pair.on_wall = "cup"
			p.view.pair.spot = w
			p.view.pair.t = -1.0
			p.view.pair.d = -1.0
			p.paper.open(false)
	if by != 0:
		var b: Dictionary = bak[who]
		b.by = by
		b.t = 0.0
		b.d = -1.0
		b.grab = Vector3.INF
		b.gt = -1.0
		b.from = w.affine_inverse() * _at(by)
		b.from.y = 0.0
		if by == Net.me():
			var p: Player = m.player
			p.pair_lock = "up"
			p.view.pair.spot = w
			p.paper.open(false)
		_stand_down(by, w, Vector3(-0.52, 0, 0.62))

## Their bucket waits on the ground (one on the back stays where it is).
func _stand_down(id: int, w: Transform3D, at: Vector3) -> void:
	if String(Gear.container().kind) == "back":
		return
	var r := _rig(id)
	if r == null or (r.container and not r.container.visible and id != Net.me()):
		return
	var b := Gear.tied_model(Gear.container_tier())
	var fill: float = m.player.bucket_kg / m.player.capacity() if id == Net.me() else (m.remotes[id] as RemotePlayer).fill_k
	Gear.set_fill(b, fill, int(fill * 60.0))
	Gear.lay_handle(b)
	b.scale = Vector3.ONE * 0.67
	add_child(b)
	var p := w * at
	p.y = m.world.floor_y(p.x, p.z)
	b.global_position = p
	b.rotation.y = w.basis.get_euler().y + 0.4
	_stands[id] = b
	if id != Net.me():
		(m.remotes[id] as RemotePlayer).set_aside(true)

## And they take it up again.
func _take_up(id: int) -> void:
	if _stands.has(id):
		(_stands[id] as Node).queue_free()
		_stands.erase(id)
	if m.remotes.has(id):
		(m.remotes[id] as RemotePlayer).set_aside(false)

func _end_climb(b: Dictionary) -> void:
	var id := int(b.by)
	b.by = 0
	b.t = -1.0
	b.d = -1.0
	_take_up(id)
	var r := _rig(id)
	if r:
		Pair.clear(r)
	if id == Net.me():
		var p: Player = m.player
		p.pair_lock = ""
		p.view.pair.on_wall = ""
		p.position.y = m.world.floor_y(p.position.x, p.position.z)
		p.rig.rotation.y = 0.0
		m.field.perch_at = -1
	elif m.remotes.has(id):
		(m.remotes[id] as RemotePlayer).fixed = false

func _end_bak(who: int) -> void:
	if not bak.has(who):
		return
	if int(bak[who].by) != 0:
		_end_climb(bak[who])
	_take_up(who)
	var r := _rig(who)
	if r:
		Pair.clear(r)
	if who == Net.me():
		var p: Player = m.player
		p.pair_lock = ""
		p.view.pair.on_wall = ""
		p.rig.rotation.y = 0.0
	elif m.remotes.has(who):
		(m.remotes[who] as RemotePlayer).fixed = false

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

func _leg_up(who: int, dt: float) -> void:
	var b: Dictionary = bak[who]
	if int(b.spot) >= m.world.walls.size():
		return
	var w: Transform3D = m.world.walls[int(b.spot)].x
	var r := _rig(who)
	if r == null:
		return
	if int(b.by) != 0:
		b.t = float(b.t) + dt
		if float(b.d) >= 0.0:
			b.d = float(b.d) + dt
	var t := float(b.t)
	var d := float(b.d)
	Pair.pose_holder(r, w, t, d)
	_place(who, Pair.holder(w), lerpf(0.86, 1.10, clampf(Pair.lift(t, d), 0.0, 1.0) if t >= 0.0 else 0.0))
	var fp: FpPair = m.player.view.pair
	if who == Net.me():
		fp.t = t
		fp.d = d
	if int(b.by) == 0:
		return
	var by := int(b.by)
	var c := _rig(by)
	if c == null:
		return
	if float(b.gt) >= 0.0:
		b.gt = float(b.gt) + dt
	var gk := Pair.ease_(float(b.gt) / 0.22) * (1.0 - Pair.ease_((float(b.gt) - 0.30) / 0.35)) if float(b.gt) >= 0.0 else 0.0
	Pair.pose_climber(c, w, t, d, b.grab, gk)
	_place(by, Pair.climber(w, t, d, b.from), Player.EYE if d < Pair.DOWN else Player.EYE_CROUCH + 0.14)
	if by == Net.me():
		var p: Player = m.player
		if t < Pair.FOOT and d < 0.0:
			p.yaw = lerp_angle(p.yaw, w.basis.get_euler().y, 1.0 - exp(-7.0 * dt))
			p.pitch = lerpf(p.pitch, -0.12, 1.0 - exp(-4.0 * dt))
		elif t < Pair.UP and d < 0.0:
			p.pitch = lerpf(p.pitch, -0.66, 1.0 - exp(-3.0 * dt))
		fp.t = t
		fp.d = d
		fp.on_wall = "wall" if t > Pair.FOOT + 0.15 and d < 0.0 else ""
		m.field.perch_at = int(b.spot) if t > Pair.UP - 0.1 and d < 0.0 else -1
	if d >= Pair.LAND:
		var stop := bool(b.get("stop", false))
		_end_climb(b)
		if stop:
			_end_bak(who)
			bak.erase(who)
