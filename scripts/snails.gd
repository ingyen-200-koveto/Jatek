class_name SnailField
extends Node3D
## All snails of the night. The host decides where and when snails come out and who gets which;
## every machine moves them the same way, and the host nudges the positions back in line now and then.

const MAX_SNAILS := 560
const LOCAL_R := 7.0           # each picker should always have a few snails around them
const GROVE_SHARE := 0.12

var world: World
var snails := {}               # id -> Snail
var time := 0.0                # seconds into the night, kept in step by main
var rng := RandomNumberGenerator.new()
var _next_id := 1
var _spawn_acc := 0.0
var _local_acc := 0.0
var _rain := 0.5
var _players := 1
var _time_k := 0.0
var near: Array = []           # host: where the pickers are, so some snails come out close by
var near_fwd: Array = []       # host: which way each of them is looking (flat unit vectors)
var gear_k := 1.0              # host: bigger containers and better tools need more snails to fill them
var lure_pts: Array = []       # where someone ate a Csalogató that still works
var _sensed := {}              # id -> Snail glowing for the Csigaszem
const CLUSTER := 0.4           # chance that a new snail comes out with a neighbour or two

func setup(w: World) -> void:
	world = w

func clear() -> void:
	for s in snails.values():
		(s as Node).queue_free()
	snails.clear()
	_next_id = 1
	_spawn_acc = 0.0
	_local_acc = 0.0

## Host: how many snails should be out right now. Rain brings them out; so do more pickers.
## 1 while a snail rush is on: far more snails come out, and close to the pickers.
var rush := 0.0

func target_count() -> int:
	var dark := 0.55 + 0.45 * clampf(_time_k * 2.0, 0.0, 1.0)
	var n := (130.0 + 260.0 * _rain) * dark * gear_k * (1.0 + 0.7 * rush)
	if world.snail_reach <= 0.0:
		return mini(MAX_SNAILS, int(n * (0.8 + 0.2 * _players) * world.snail_k))
	# a crowd of their own for every group of pickers
	var groups := 0.0
	var k := 0.0
	for i in near.size():
		var together := 1
		for j in near.size():
			if i != j and (near[i] as Vector3).distance_to(near[j]) < world.snail_reach * 0.8:
				together += 1
		groups += 1.0 / together
		k += world.snail_k_at(near[i]) / together
	return mini(MAX_SNAILS, int(n * k * (0.8 + 0.2 * _players / maxf(groups, 1.0))))

func set_conditions(rain: float, players: int, time_k: float) -> void:
	_rain = rain
	_players = players
	_time_k = time_k

## Host: a new snail somewhere it likes. Returns its data for everyone.
func make_snail(at := Vector3.INF) -> Dictionary:
	if at == Vector3.INF:
		at = _where()
	var grove := rng.randf() < GROVE_SHARE
	var sp: int = Snail.Species.GROVE if grove else Snail.Species.ROMAN
	var mm: float
	if grove:
		mm = clampf(rng.randfn(20.5, 2.2), 15.0, 25.0)
	else:
		mm = clampf(rng.randfn(31.0, 5.0), 18.0, 47.0)
	if Village.has("malom"):
		mm *= Village.FAT_K
	# now and then one that a collector would pay for (the more of us look, the seldomer)
	var luck := (Village.LUCK_K if Village.perk(Snail.Species.LEFTY) else 1.0) * Game.team_k(_players)
	for r in world.rare_at(at):
		if rng.randf() < float(r[1]) * luck:
			if Snail.lives_in_water(int(r[0])):
				var wet := world.water_spot(rng, at)
				if wet == Vector3.INF:
					continue
				at = wet
			sp = int(r[0])
			var rr: Array = Snail.RARE[sp]
			mm = rng.randf_range(float(rr[3]), float(rr[4]))
			break
	var d := {
		"id": _next_id, "mm": snappedf(mm, 0.1), "sp": sp,
		"seed": snappedf(rng.randf() * 100.0, 0.001), "speed": snappedf(rng.randf_range(0.012, 0.02), 0.0001),
		"born": snappedf(time, 0.01), "yaw": snappedf(rng.randf() * TAU, 0.001),
		"pos": at,
	}
	_next_id += 1
	return d

## Host: one that a collector would pay for, of the kinds that live around `at`. {} if only the pond
## kinds do and there is no water about.
func make_rare(at: Vector3) -> Dictionary:
	var kinds: Array = []
	var all := 0.0
	for r in world.rare_at(at):
		if not Snail.lives_in_water(int(r[0])) and int(r[0]) != Snail.Species.GOLDEN:
			kinds.append(r)
			all += float(r[1])
	if kinds.is_empty():
		kinds = [[Snail.Species.ALBINO, 1.0]]
		all = 1.0
	var u := rng.randf() * all
	var sp := int(kinds[0][0])
	for r in kinds:
		sp = int(r[0])
		u -= float(r[1])
		if u <= 0.0:
			break
	var d := make_snail(at)
	var rr: Array = Snail.RARE[sp]
	d["sp"] = sp
	d["mm"] = snappedf(rng.randf_range(float(rr[3]), float(rr[4])), 0.1)
	return d

## Snails that tumbled out of someone's container round c: they fly out of it (after `wait` seconds), land
## in the grass and crawl off.
func spill(entries: Array, c: Vector3, wait := 0.0) -> Array:
	var out := []
	for e in entries:
		var d := make_snail(world.snail_spot_near(rng, c, 0.35, 1.4))
		d["mm"] = float(e[0])
		d["sp"] = int(e[1])
		d["from"] = Vector3(c.x, c.y + 0.62, c.z)
		d["wait"] = snappedf(wait + rng.randf() * 0.16, 0.01)
		out.append(d)
	return out

func _where() -> Vector3:
	if world.snail_reach > 0.0 and near.size() > 0:
		var i := rng.randi() % near.size()
		var fwd: Vector3 = near_fwd[i] if i < near_fwd.size() else Vector3.ZERO
		# far enough not to be seen coming, or close by but behind their back
		if rng.randf() < 0.6:
			return world.snail_spot_near(rng, near[i], 17.0, world.snail_reach)
		return world.snail_spot_near(rng, near[i], 4.0, 20.0, fwd, 0.45)
	if near.size() > 0 and rng.randf() < 0.45:
		return world.snail_spot_near(rng, near[rng.randi() % near.size()], 5.0, 22.0)
	return world.snail_spot(rng)

## Host: how many crawling snails each picker should have within LOCAL_R.
func local_want(at := Vector3.INF) -> int:
	var dark := 0.6 + 0.4 * clampf(_time_k * 2.0, 0.0, 1.0)
	var here := world.snail_k_at(at) if world.snail_reach > 0.0 and at != Vector3.INF else 1.0
	return int((16.0 + 24.0 * _rain) * dark * gear_k * (1.0 + 0.9 * rush) * here)

## Host: in a wide world, the ones everybody has walked away from.
func host_left_behind() -> Array:
	var out: Array = []
	if world.snail_reach <= 0.0 or near.is_empty():
		return out
	var far := pow(world.snail_reach + 16.0, 2.0)
	for s in snails.values():
		var sn := s as Snail
		if sn.state != Snail.State.CRAWL or sn.species == Snail.Species.GOLDEN or sn.perch >= 0:
			continue                   # (those are waited for wherever they are)
		var lone := true
		for p in near:
			if sn.position.distance_squared_to(p) < far:
				lone = false
				break
		if lone:
			out.append(sn.id)
	return out

## Host: the snails to add this frame (an empty array most frames).
func host_spawn(dt: float, initial := false) -> Array:
	var out: Array = []
	var want := target_count()
	if initial:
		for i in int(want * 0.7):
			_push(out, make_snail())
		for c in near:
			for i in local_want(c):
				_push(out, _make_near(c, 1.5, LOCAL_R))
		return out
	# Top up around each picker, out of the lamp's reach so nothing pops in under their nose.
	_local_acc += dt * (0.8 + 1.6 * _rain)
	while _local_acc >= 1.0:
		_local_acc -= 1.0
		if snails.size() + out.size() >= MAX_SNAILS:
			break
		for i in near.size():
			var c: Vector3 = near[i]
			var lw := local_want(c)
			if count_near(c, LOCAL_R) + _count_in(out, c, LOCAL_R) < (lw * 2 if _lured(c) else lw):
				# anywhere around them except where they are looking, so nothing pops in under the lamp
				var fwd: Vector3 = near_fwd[i] if i < near_fwd.size() else Vector3.ZERO
				_push(out, _make_near(c, 1.5, LOCAL_R, fwd, 0.3))
	if snails.size() + out.size() >= want:
		return out
	# walking on into new land, they have to be there before the picker is
	var lack := 1.0 - (snails.size() + out.size()) / maxf(float(want), 1.0)
	_spawn_acc += dt * (1.2 + 3.0 * _rain) * (1.0 + (7.0 * lack if world.snail_reach > 0.0 else 0.0))
	while _spawn_acc >= 1.0 and snails.size() + out.size() < want:
		_spawn_acc -= 1.0
		_push(out, make_snail())
	return out

var storm := 0.0               # host: how much of a thunderstorm there is, and how much fog (0..1)
var fog := 0.0
var perch_at := -1             # we stand on somebody's hands at this wall: only what sits on it is in reach
var _wall_acc := 0.0
const ON_WALL := Vector3(0.50, Pair.TOP, -0.17)       # there on top (climb.gd's wall space): beside whoever climbs up
const WALL_OUT := 4            # so many walls have a snail on top
const WALL_EVERY := 55.0       # and once taken, another one comes out this much later (s)

## Host: the rare ones that sit on top of the walls, where nobody gets to alone.
func host_walls(dt: float, pickers: int) -> Array:
	_wall_acc -= dt
	if world.walls.is_empty() or pickers < 2 or _wall_acc > 0.0:
		return []
	var free: Array = range(world.walls.size())
	for s in snails.values():
		free.erase((s as Snail).perch)
	if free.size() <= world.walls.size() - mini(WALL_OUT, world.walls.size()):
		_wall_acc = 4.0
		return []
	var i: int = free[rng.randi() % free.size()]
	var w: Transform3D = world.walls[i].x
	for p in near:
		if time > 5.0 and (p as Vector3).distance_to(w.origin) < 9.0:
			_wall_acc = 2.0
			return []
	var d := make_rare(w.origin)
	d["pos"] = w * ON_WALL
	d["perch"] = i
	_wall_acc = 0.0 if time < 5.0 else WALL_EVERY
	return [d]

var _sky_acc := 0.7
const SKY_EVERY := 42.0        # one glowing or ghost snail so often (seconds), while it lasts
const SKY_OUT := 3             # and no more than so many waiting to be found

## Host: the snails that only come out in a thunderstorm or in the fog. They are there some way off, where
## nobody is looking, and shine: whoever looks round finds them.
func host_sky(dt: float) -> Array:
	if maxf(storm, fog) < 0.5 or near.is_empty():
		_sky_acc = 0.7
		return []
	_sky_acc += dt / SKY_EVERY * (0.8 + 0.2 * near.size()) * (Village.LUCK_K if Village.perk(Snail.Species.LEFTY) else 1.0)
	if _sky_acc < 1.0:
		return []
	_sky_acc -= 1.0
	var sp: int = Snail.Species.GLOW if storm >= fog else Snail.Species.GHOST
	var n := 0
	for s in snails.values():
		n += 1 if (s as Snail).species == sp else 0
	if n >= SKY_OUT:
		return []
	var out: Array = range(near.size()).filter(func(j: int): return not world.is_under(near[j]))
	if out.is_empty():
		return []                      # (nobody is out under the sky)
	var i: int = out[rng.randi() % out.size()]
	var fwd: Vector3 = near_fwd[i] if i < near_fwd.size() else Vector3.ZERO
	var d := make_snail(world.snail_spot_near(rng, near[i], 9.0, 20.0 if sp == Snail.Species.GHOST else 30.0, fwd, 0.55))
	var r: Array = Snail.RARE[sp]
	d["sp"] = sp
	d["mm"] = snappedf(rng.randf_range(float(r[3]), float(r[4])), 0.1)
	d["up"] = true
	return [d]

## Host: once it is over they are gone again, as soon as nobody is near enough to see them go.
func host_sky_over() -> Array:
	var out: Array = []
	for s in snails.values():
		var sn := s as Snail
		if sn.state != Snail.State.CRAWL or (storm if sn.species == Snail.Species.GLOW else fog if sn.species == Snail.Species.GHOST else 1.0) > 0.05:
			continue
		var lone := true
		for p in near:
			lone = lone and sn.position.distance_squared_to(p) > 200.0
		if lone:
			out.append(sn.id)
	return out

## Adds a snail, and sometimes a neighbour or two on the same damp patch.
func _push(out: Array, d: Dictionary) -> void:
	out.append(d)
	if rng.randf() >= CLUSTER:
		return
	for i in rng.randi_range(1, 2):
		out.append(make_snail(world.snail_spot_beside(rng, d.pos, 0.12, 0.4)))

func _make_near(c: Vector3, rmin: float, rmax: float, avoid := Vector3.ZERO, avoid_cos := 2.0) -> Dictionary:
	return make_snail(world.snail_spot_near(rng, c, rmin, rmax, avoid, avoid_cos))

func _count_in(arr: Array, c: Vector3, r: float) -> int:
	var n := 0
	for d in arr:
		if (d.pos as Vector3).distance_squared_to(c) < r * r:
			n += 1
	return n

func add(d: Dictionary) -> Snail:
	var id := int(d.id)
	if snails.has(id):
		return snails[id]
	var s := Snail.new()
	add_child(s)
	s.setup(d)
	snails[id] = s
	_next_id = maxi(_next_id, id + 1)
	return s

func remove(id: int) -> Dictionary:
	var s: Snail = snails.get(id)
	if s == null:
		return {}
	var d := s.data()
	snails.erase(id)
	s.queue_free()
	return d

func get_snail(id: int) -> Snail:
	return snails.get(id)

func snapshot() -> Array:
	var out: Array = []
	for s in snails.values():
		var sn := s as Snail
		var d := sn.data()
		d["st"] = sn.state
		d["holder"] = sn.holder
		out.append(d)
	return out

func load_snapshot(arr: Array) -> void:
	clear()
	for d in arr:
		var s := add(d)
		s.state = int(d.get("st", Snail.State.CRAWL))
		s.holder = int(d.get("holder", 0))
		s.visible = s.state == Snail.State.CRAWL

## Host: compact positions for drift correction: [id, x, z, yaw, ...]
func corrections() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for s in snails.values():
		var sn := s as Snail
		if sn.state == Snail.State.CRAWL and not sn.flying() and sn.perch < 0:
			out.append_array([float(sn.id), sn.position.x, sn.position.z, sn.yaw])
	return out

func apply_corrections(arr: PackedFloat32Array) -> void:
	var i := 0
	while i + 3 < arr.size():
		var s: Snail = snails.get(int(arr[i]))
		if s and s.state == Snail.State.CRAWL:
			var p := Vector3(arr[i + 1], 0, arr[i + 2])
			p.y = world.ground_y(p.x, p.z)
			if s.position.distance_to(p) > 0.004:
				s.correct(p, arr[i + 3])
		i += 4

const LAZY := 14.0             # beyond this a snail is only moved on every fourth frame, a bit more at once
var _turn := 0
var _late := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])

func _process(dt: float) -> void:
	if world == null:
		return
	_turn = (_turn + 1) % 4
	for i in 4:
		_late[i] += dt
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO
	for s: Snail in snails.values():
		var d := s.position.distance_to(eye)
		if d > LAZY and not s.flying():
			if s.id % 4 != _turn:
				continue
			s.seen_from(d)
			s.step(_late[_turn], time, world, lure_pts)
		else:
			if s.id % 4 == _turn:
				s.seen_from(d)
			s.step(dt, time, world, lure_pts)
	_late[_turn] = 0.0

## Csigaszem: snails within r of p glow, the nearer the brighter. k = 0 puts every glow out.
func sense(p: Vector3, r: float, k: float) -> void:
	var now := {}
	if k > 0.0:
		for s in snails.values():
			var sn := s as Snail
			if sn.state != Snail.State.CRAWL:
				continue
			var d := sn.position.distance_to(p)
			if d < r:
				sn.set_sense(k * clampf(1.25 - d / r, 0.3, 1.0))
				now[sn.id] = sn
	for id in _sensed:
		if not now.has(id) and is_instance_valid(_sensed[id]):
			(_sensed[id] as Snail).set_sense(0.0)
	_sensed = now

func _lured(c: Vector3) -> bool:
	for lp in lure_pts:
		if (lp as Vector3).distance_to(c) < 1.5:
			return true
	return false

## The crawling snail the player is looking at, if it is within reach.
func pick_candidate(from: Vector3, dir: Vector3, reach: float) -> Snail:
	var best: Snail = null
	var best_score := INF
	for s in snails.values():
		var sn := s as Snail
		if sn.state != Snail.State.CRAWL or sn.perch != perch_at:
			continue
		var c := sn.global_position + Vector3(0, sn.mm * Snail.VIS_K * 0.0006, 0)
		var to := c - from
		var along := to.dot(dir)
		if along < 0.2 or along > reach:
			continue
		var off := (to - dir * along).length()
		var allow := 0.05 + along * 0.06 + sn.mm * Snail.VIS_K * 0.001
		if perch_at >= 0:
			allow = along * 0.8            # (up on the wall it is the only one, right at our knees)
		if off > allow:
			continue
		var score := off / allow + along * 0.08
		if score < best_score:
			best_score = score
			best = sn
	return best

## Crawling snails under a foot.
func under_foot(p: Vector3, radius: float) -> Array:
	var out: Array = []
	for s in snails.values():
		var sn := s as Snail
		if sn.state != Snail.State.CRAWL or sn.species == Snail.Species.GOLDEN:
			continue                   # (nobody could: it shines)
		var d := Vector2(sn.position.x - p.x, sn.position.z - p.z).length()
		if d < radius + sn.mm * Snail.VIS_K * 0.0005 and absf(sn.position.y - p.y) < 0.4:
			out.append(sn)
	return out

## Snails pull into their shells when someone stomps past.
func scare_near(p: Vector3, radius: float, amount: float) -> void:
	for s in snails.values():
		var sn := s as Snail
		if sn.state == Snail.State.CRAWL and sn.position.distance_squared_to(p) < radius * radius:
			sn.scare(amount)

## Snails within the headlamp cone, for the "look around" hint and the HUD.
func count_near(p: Vector3, radius: float) -> int:
	var n := 0
	for s in snails.values():
		var sn := s as Snail
		if sn.state == Snail.State.CRAWL and sn.position.distance_squared_to(p) < radius * radius:
			n += 1
	return n
