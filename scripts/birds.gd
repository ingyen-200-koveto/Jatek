class_name Birds
extends Node
## The woodcocks of the valley. Every now and then two or three of them come down where snails are out,
## dance about, peck at one, and now and then fly off with it. Whoever walks up to them puts them up: a bird
## that has a snail in its bill then lets it drop. The host makes up what they do and sends each bird its
## orders; what those look like is Bird's business, on every machine for itself.
##   bird      [number, order, how late it is]
##   bird_off  number: it is gone

const N := 3
const FIRST := Vector2(0.09, 0.15)             # when the first of them come (parts of the night)
const EVERY := Vector2(65.0, 105.0)            # and when others do after the last has left (s)
const STAY := Vector2(24.0, 38.0)              # so long they stay if nobody disturbs them (s)
const TAKE := 2                                # so many snails they carry off in one visit, at most
const SHY := 1.75                              # coming nearer than this puts one up (m)...
const SHY_LOW := 0.95                          # ...crouching...
const SHY_FAST := 0.46                         # ...and so much more for every metre a second
const SEES := 3.6                              # how far it looks for a snail (m)

var m                                          # main
var list: Array = []                           # Bird or null
var at := -1.0                                 # host: when the next ones come (seconds into the night)
var _plan: Array = []                          # host: what each bird is up to
var _last := {}                                # host: where everybody was a moment ago
var _fast := {}
var _taken := 0
var _told := false
var _rng := RandomNumberGenerator.new()

func clear() -> void:
	for b in list:
		if b:
			(b as Bird).queue_free()
	list = []
	_plan = []
	_last.clear()
	_fast.clear()
	_taken = 0
	at = -1.0
	_told = false

## Host: a new night begins.
func begin(length: float) -> void:
	_rng.randomize()
	at = length * _rng.randf_range(FIRST.x, FIRST.y)

func any() -> bool:
	for b in list:
		if b:
			return true
	return false

func step(dt: float) -> void:
	if m.world == null:
		return
	if Net.is_host() and m.running:
		_host(dt)
	if m._args.has("birds") and int(m.t * 0.5) != int((m.t - dt) * 0.5) and any():
		print("[birds] t=%.1f " % m.t, list.map(func(b): return [b.doing(), snappedf(b.t, 0.01), b.position.snapped(Vector3.ONE * 0.01), not b.prey_of.is_empty()] if b else null))
	var eye: Vector3 = m._eyes()
	var look: Vector3 = -m.player.camera.global_basis.z
	for i in list.size():
		var b := list[i] as Bird
		if b == null:
			continue
		b.step(dt)
		b.eyeshine(eye, look, m.player.lamp_on)
		if b.doing() == "out" and b.done():
			b.queue_free()
			list[i] = null
		elif b.visible and not b.flying():
			m.world.step_at(b.get_instance_id(), b.global_position, 0.10, 0.14)

# --- host ------------------------------------------------------------------------------------------------

func _pickers() -> Dictionary:
	var out := {}
	if not m.world.is_under(m.player.global_position):
		out[Net.me()] = [m.player.global_position, m.player.crouching]
	for id in m.remotes:
		var rp := m.remotes[id] as RemotePlayer
		if rp.visible and not m.world.is_under(rp.global_position):
			out[id] = [rp.global_position, rp.crouching]
	return out

func _host(dt: float) -> void:
	var who := _pickers()
	for id in who:
		var p: Vector3 = who[id][0]
		var v := 0.0
		if _last.has(id):
			var d: Vector3 = p - (_last[id] as Vector3)
			v = Vector2(d.x, d.z).length() / maxf(dt, 0.001)
		_last[id] = p
		_fast[id] = lerpf(float(_fast.get(id, 0.0)), minf(v, 9.0), minf(1.0, dt * 8.0))
	if not any():
		if at < 0.0:
			at = m.t + _rng.randf_range(EVERY.x, EVERY.y)
		elif m.t >= at and (m.beasts_now or not m.tut.holds_back_trouble()):
			if not _come(who):
				at = m.t + 4.0
		return
	at = -1.0
	for i in list.size():
		var b := list[i] as Bird
		if b == null or b.t < 0.0:
			continue
		var plan: Dictionary = _plan[i]
		plan.stay -= dt
		if b.doing() == "in":
			if b.done():
				_next(i)
			continue
		if b.doing() == "out":
			continue
		if plan.fear > 0.0:
			plan.fear -= dt
			if plan.fear <= 0.0:
				_flush(i, who)
				continue
		elif _scared(b, who):
			_flush(i, who)
			# the others start up a moment later
			for j in list.size():
				if j != i and list[j] and (list[j] as Bird).position.distance_to(b.position) < 5.0:
					_plan[j].fear = _rng.randf_range(0.12, 0.55)
			continue
		if b.doing() == "peck":
			var s: Snail = m.field.get_snail(int(b.order[5]))
			if not plan.has("got") and b.t >= b.grabs_at():
				plan["got"] = true
				_taken += 1
				Net.to_all("gone", [int(b.order[5]), "bird", 0])
			elif not plan.has("got") and (s == null or s.state != Snail.State.CRAWL):
				_say(i, ["stand", b.position, b.rotation.y, b.rotation.y + _rng.randf_range(-0.8, 0.8), 1.2, false])
				continue
		if b.done():
			if plan.has("got"):
				_flush(i, who)
			else:
				_next(i)

func _scared(b: Bird, who: Dictionary) -> bool:
	for id in who:
		var p: Vector3 = who[id][0]
		var d := Vector2(p.x - b.position.x, p.z - b.position.z).length()
		if d > 9.0 or absf(p.y - b.position.y) > 3.0:
			continue
		var r := (SHY_LOW if who[id][1] else SHY) + float(_fast.get(id, 0.0)) * SHY_FAST * (0.6 if who[id][1] else 1.0)
		if d < r * (1.0 - Game.QUIET_K * Net.skill(id, "quiet")):
			return true
	return false

func _say(i: int, order: Array, late := 0.0) -> void:
	if m._args.has("birds"):
		print("[bird] %.2f  %d %s" % [m.t, i, order])
	Net.to_all("bird", [i, order, late])

## Off, away from whoever is nearest. What it has in its bill it drops if it is still on the ground with it.
func _flush(i: int, who: Dictionary) -> void:
	var b := list[i] as Bird
	var from := Vector3.INF
	for id in who:
		if from == Vector3.INF or (who[id][0] as Vector3).distance_to(b.position) < from.distance_to(b.position):
			from = who[id][0]
	var dir := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y)) * -1.0
	if from != Vector3.INF:
		dir = b.position - from
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.05 else Vector3.FORWARD
	var plan: Dictionary = _plan[i]
	var has: Array = []
	if plan.has("got"):
		has = b.prey_of if not b.prey_of.is_empty() else (b.order[6] as Array)
		if not b.done():
			# startled before it had it safely: it falls down again
			plan.erase("got")
			_taken -= 1
			var back: Array = m.field.spill([[float(has[0]), int(has[1])]], b.position + Basis(Vector3.UP, b.rotation.y) * Vector3(0, -0.40, -0.26))
			back[0]["seed"] = has[2]
			Net.to_all("snail_add", back)
			has = []
	var to := Vector3.ZERO
	var far := 0.0
	for k in 9:
		# not into a wall or a tree
		var way := dir.rotated(Vector3.UP, _rng.randf_range(-0.4, 0.4) * (1.0 + 0.5 * k))
		far = _rng.randf_range(30.0, 38.0)
		to = b.position + way * far
		to.y = maxf(b.position.y, m.world.ground_y(to.x, to.z)) + _rng.randf_range(10.0, 14.0)
		if _open(Bird.way_out(b.position + Vector3(0, 0.25, 0), to, not has.is_empty())):
			break
	_say(i, ["out", b.position, b.rotation.y, to, far / (8.0 if not has.is_empty() else 9.0), has])

## Nothing solid in the way along this curve?
func _open(w: Array) -> bool:
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var a: Vector3 = w[0]
	for k in 7:
		var b := (w[0] as Vector3).bezier_interpolate(w[1], w[2], w[3], (k + 1) / 7.0)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty():
			return false
		a = b
	return true

## Can it walk straight from here to there?
func _walkable(a: Vector3, b: Vector3) -> bool:
	for k in 5:
		var p := a.lerp(b, (k + 1) / 5.0)
		if not m.world.snail_ok(p.x, p.z) or m.world.water_depth(p.x, p.z) > 0.04 or absf(m.world.ground_y(p.x, p.z) - a.y) > 0.8:
			return false
	return true

## The others keep clear of where one stands or is going.
func _room(p: Vector3, i: int) -> bool:
	for j in list.size():
		var o := list[j] as Bird
		if j == i or o == null or o.order.is_empty() or o.doing() == "out":
			continue
		var there: Vector3 = o.order[3] if o.doing() == "walk" else o.order[2] if o.doing() == "in" else o.position
		if Vector2(there.x - p.x, there.z - p.z).length() < 0.42 or Vector2(o.position.x - p.x, o.position.z - p.z).length() < 0.36:
			return false
	return true

func _free_snail(b: Bird, i: int) -> Snail:
	var best: Snail = null
	var bd := SEES
	for x in m.field.snails.values():
		var s := x as Snail
		if s.state != Snail.State.CRAWL or s.perch >= 0 or s.flying() or not (s.species == Snail.Species.ROMAN or s.species == Snail.Species.GROVE):
			continue
		var d := Vector2(s.position.x - b.position.x, s.position.z - b.position.z).length()
		if d >= bd or (_plan[i].left as Array).has(s.id):
			continue
		var other := false
		for j in _plan.size():
			other = other or (j != i and list[j] and int(_plan[j].snail) == s.id)
		if other or not _walkable(b.position, s.position) or not _room(_beside(b, s), i):
			continue
		bd = d
		best = s
	return best

## Where it stands to peck at that one.
func _beside(b: Bird, s: Snail) -> Vector3:
	var to := s.position - b.position
	to.y = 0.0
	var p := s.position - (to.normalized() if to.length() > 0.05 else Vector3.FORWARD) * Bird.REACH
	p.y = m.world.ground_y(p.x, p.z)
	return p

## What it does next.
func _next(i: int) -> void:
	var b := list[i] as Bird
	var plan: Dictionary = _plan[i]
	var yaw := b.rotation.y
	if plan.stay <= 0.0:
		_flush(i, _pickers())
		return
	var was := b.doing()
	if was != "stand" or (_rng.randf() < 0.22 and int(plan.snail) == 0):
		# first it has a look round, and now and then it calls
		if was != "walk" or int(plan.snail) == 0:
			_say(i, ["stand", b.position, yaw, yaw + _rng.randf_range(-0.9, 0.9), _rng.randf_range(0.7, 1.7), _rng.randf() < (0.6 if was == "in" else 0.22)])
			return
	var s: Snail = m.field.get_snail(int(plan.snail)) if int(plan.snail) != 0 else null
	if s == null or s.state != Snail.State.CRAWL:
		s = _free_snail(b, i)
		plan.snail = s.id if s else 0
	if s == null:
		for k in 6:
			var p: Vector3 = m.world.snail_spot_near(_rng, b.position, 0.4, 1.4)
			if p.distance_to(b.position) < 1.6 and _walkable(b.position, p) and _room(p, i):
				_say(i, ["walk", b.position, yaw, p, _rng.randf_range(0.15, 0.20)])
				return
		_say(i, ["stand", b.position, yaw, yaw + _rng.randf_range(-0.9, 0.9), 1.0, false])
		return
	var to := s.position - b.position
	to.y = 0.0
	var d := to.length()
	var turn := atan2(-to.x, -to.z)
	if absf(d - Bird.REACH) > 0.05 or absf(angle_difference(yaw, turn)) > 0.35:
		var goal := _beside(b, s)
		if d < Bird.REACH - 0.05:
			# too near for that long bill: past it, and then it turns round
			goal = s.position + to.normalized().rotated(Vector3.UP, 0.7) * (Bird.REACH + 0.02)
			goal.y = m.world.ground_y(goal.x, goal.z)
		if goal.distance_to(b.position) > 0.03 and _room(goal, i):
			_say(i, ["walk", b.position, yaw, goal, 0.34 if d > 1.6 else _rng.randf_range(0.17, 0.21)])
			return
	var size := s.mm * Snail.VIS_K / 1000.0
	var point := s.position + Vector3(0, size * 0.70, 0) - to.normalized() * size * 0.10
	var takes := _taken + _holding() < TAKE and _rng.randf() < 0.62
	if not takes:
		(plan.left as Array).append(s.id)
	plan.snail = 0 if not takes else s.id
	_say(i, ["peck", b.position, turn, point, _rng.randi_range(2, 4), s.id, [s.mm, s.species, s.seed_v, s.yaw] if takes else []])

## So many are just about to take one.
func _holding() -> int:
	var n := 0
	for i in list.size():
		var b := list[i] as Bird
		if b and b.doing() == "peck" and not (b.order[6] as Array).is_empty() and not _plan[i].has("got"):
			n += 1
	return n

## Two or three of them, down to where there are snails, in sight of somebody but not at their feet.
func _come(who: Dictionary) -> bool:
	if who.is_empty() or not m.world.hog_ok:
		return false
	var ids := who.keys()
	var id: int = ids[_rng.randi() % ids.size()]
	var c: Vector3 = who[id][0]
	var yaw: float = m.player.yaw if id == Net.me() else (m.remotes[id] as Node3D).rotation.y
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var best: Snail = null
	var top := -INF
	for x in m.field.snails.values():
		var s := x as Snail
		if s.state != Snail.State.CRAWL or s.perch >= 0 or not (s.species == Snail.Species.ROMAN or s.species == Snail.Species.GROVE):
			continue
		var d := s.position.distance_to(c)
		if d < 4.8 or d > 12.0 or m.world.water_depth(s.position.x, s.position.z) > 0.03:
			continue
		var free := true
		for q in ids:
			free = free and (who[q][0] as Vector3).distance_to(s.position) > 4.6
		if not free:
			continue
		var score := fwd.dot((s.position - c).normalized()) * 1.4 + _rng.randf() * 0.8 - absf(d - 6.0) * 0.12
		if m.world.surface(s.position.x, s.position.z) != "grass":
			score += 0.25                      # (there one sees their feet)
		if score > top:
			top = score
			best = s
	if best == null:
		return false
	var n := _rng.randi_range(2, N)
	var out := (best.position - c)
	out.y = 0.0
	out = out.normalized()
	var spots: Array[Vector3] = []
	for i in n:
		for k in 12:
			var p: Vector3 = m.world.snail_spot_near(_rng, best.position, 0.35, 1.0 + 0.5 * i)
			var ok: bool = p.distance_to(c) > 4.0 and p.distance_to(best.position) < 2.6 and m.world.water_depth(p.x, p.z) < 0.03
			for q in spots:
				ok = ok and q.distance_to(p) > 0.65
			if ok:
				spots.append(p)
				break
	if spots.is_empty():
		return false
	_taken = 0
	_plan = []
	list.resize(maxi(list.size(), spots.size()))
	var side := _rng.randf_range(-1.1, 1.1)
	for i in spots.size():
		var p := spots[i]
		var from := Vector3.ZERO
		for k in 9:
			from = p + out.rotated(Vector3.UP, side + _rng.randf_range(-0.2, 0.2) * (1.0 + k)) * _rng.randf_range(24.0, 28.0)
			from.y = maxf(p.y, m.world.ground_y(from.x, from.z)) + _rng.randf_range(8.0, 10.5)
			if _open(Bird.way_in(from, p + Vector3(0, 0.25, 0))):
				break
		_plan.append({"stay": _rng.randf_range(STAY.x, STAY.y), "fear": 0.0, "snail": 0, "left": []})
		_say(i, ["in", from, p, _rng.randf() * TAU, from.distance_to(p) / 8.2], -0.55 * i - 0.1)
	return true

# --- everybody -------------------------------------------------------------------------------------------

func on_msg(kind: String, _from: int, data: Variant) -> bool:
	if kind != "bird":
		return false
	if m.mode == m.Mode.PLAY and typeof(data) == TYPE_ARRAY and data.size() >= 3 and typeof(data[1]) == TYPE_ARRAY:
		_obey(int(data[0]), data[1], float(data[2]))
	return true

func _obey(i: int, order: Array, late: float) -> void:
	if i < 0 or i >= N or order.size() < 4:
		return
	while list.size() <= i:
		list.append(null)
	var b := list[i] as Bird
	if b == null:
		b = Bird.new()
		b.process_mode = Node.PROCESS_MODE_PAUSABLE
		m.add_child(b)
		b.setup(m.world, m.field, int(m.night.get("info", {}).get("seed", 7)) + 31 * i)
		list[i] = b
	b.obey(order, late)
	if String(order[0]) == "in" and not _told:
		_told = true
		m._show_hint("n_birds", 8.0)

func snapshot() -> Array:
	var out: Array = []
	for i in list.size():
		var b := list[i] as Bird
		if b and not b.order.is_empty():
			out.append([i, b.order, snappedf(b.t, 0.01), b.prey_of])
	return out

func load_state(a: Array) -> void:
	for x in a:
		if typeof(x) == TYPE_ARRAY and x.size() >= 4:
			_obey(int(x[0]), x[1], float(x[2]))
			var b := list[int(x[0])] as Bird
			if b and typeof(x[3]) == TYPE_ARRAY and not (x[3] as Array).is_empty():
				b.hold(x[3])
