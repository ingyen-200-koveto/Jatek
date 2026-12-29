class_name Errands
extends Node
## What the people in the houses ask for, and what they give for it. Everybody first has something of their
## own: a thing they lost far away, or one to be taken to somebody else. Later on they order snails, every
## night something new. The team has its errands together (Game.errands, which is saved); the host decides,
## everybody follows. What is on its way hangs tied on the back of whoever has it, for all to see.

## The first errand of each house. fetch: `thing` lies at _spot(); carry: it goes from here to `to`; count: so
## many of these species picked, whoever picks them; order: so many out of one's own bucket.
const FIRST := {
	"haz1": {"kind": "fetch", "thing": "t_fustolo", "pay": 2200, "xp": 25, "lettuce": 4},
	"haz2": {"kind": "count", "sp": [Snail.Species.GLOW], "n": 3, "pay": 4200, "xp": 40},
	"haz3": {"kind": "fetch", "thing": "t_antenna", "pay": 2600, "xp": 30},
	"haz4": {"kind": "carry", "thing": "t_csomag", "to": "allomas", "pay": 1600, "xp": 20, "lettuce": 3},
	"haz5": {"kind": "fetch", "thing": "t_konyv", "pay": 2800, "xp": 30},
	"haz6": {"kind": "fetch", "thing": "t_harang", "pay": 3800, "xp": 40},
	"haz7": {"kind": "fetch", "thing": "t_magnes", "pay": 2800, "xp": 30},
	"haz8": {"kind": "carry", "thing": "t_ing", "to": "halaszhaz", "pay": 1800, "xp": 20},
	"haz9": {"kind": "order", "sp": [Snail.Species.ROMAN], "n": 12, "pay": 2400, "xp": 30, "paprika": 1},
	"haz10": {"kind": "fetch", "thing": "t_agancs", "pay": 3000, "xp": 30},
	"allomas": {"kind": "fetch", "thing": "t_posta", "pay": 3200, "xp": 35},
	"halaszhaz": {"kind": "fetch", "thing": "t_varsa", "pay": 3000, "xp": 30},
	"malom": {"kind": "carry", "thing": "t_liszt", "to": "haz9", "pay": 1800, "xp": 20},
}
const EACH := [130, 60]                # what one Roman or one grove snail is worth to them afterwards
const NEAR := 32.0                     # so near a lost thing the display says where it is

var m: Node                            # main.gd
var has := {}                          # house -> who has the thing of its errand on their back
var _things := {}                      # house -> [the thing lying there, its entry among the things to use]
var _in: Node                          # whose _things those are
var _t := 0.0

static func state(house: String) -> Dictionary:
	var e: Dictionary = Game.errands.get(house, {})
	return {"on": int(e.get("on", 0)), "c": int(e.get("c", 0)), "n": int(e.get("n", 0)), "d": int(e.get("d", -1))}

static func on(house: String) -> bool:
	return int(state(house).on) == 1

## What a house wants the n-th time (now, if n is left out).
static func task(house: String, n := -1) -> Dictionary:
	if n < 0:
		n = int(state(house).n)
	if n == 0:
		return FIRST[house]
	var h := absi(hash("%s %d" % [house, n]))
	var sp := h % 2
	var much := 6 + h / 2 % 4 * 2 + mini(n, 4)
	return {"kind": "order", "sp": [sp], "n": much, "pay": int(roundf(much * float(EACH[sp]) * sqrt(Game.team_k()) / 50.0) * 50.0), "xp": 8 + much}

## Is there somebody here with something to ask?
static func wants(house: String) -> bool:
	var e := state(house)
	return e.on == 0 and (e.n == 0 or int(Game.story.nights) > e.d)

## The errand in one line, for the list.
static func words(house: String) -> String:
	var q := task(house)
	if int(state(house).n) == 0:
		return Game.t("er_%s_job" % house)
	return Game.t("er_job_%d" % int(q.sp[0])) % [int(q.n), Errands.name_of(house)]

static func name_of(house: String) -> String:
	return Game.t("who_" + String(ValleyHomes.HOMES[house][4]))

func _homes() -> ValleyHomes:
	var w := m.world as WorldValley
	return w.things.homes if w and w.things else null

func _places() -> ValleyPlaces:
	var w := m.world as WorldValley
	return w.things.places if w and w.things else null

## What this picker has on their back: the house whose errand it is ("": nothing).
func load_of(id: int) -> String:
	for h: String in has:
		if int(has[h]) == id:
			return h
	return ""

## They have on their back what this house is waiting for.
func brings(house: String) -> bool:
	var mine := load_of(Net.me())
	return mine != "" and String(task(mine).get("to", mine)) == house

## What they ask us for.
func asks(house: String) -> String:
	var q := task(house)
	return Game.t("er_%s_ask" % house) if int(state(house).n) == 0 else Game.t("er_ask_%d" % int(q.sp[0])) % int(q.n)

## What there is for it.
static func reward(q: Dictionary, plus := "") -> String:
	var got := "%s%s · %s%d XP" % [plus, Game.fmt_money(int(q.pay)), plus, int(q.xp)]
	for k: String in ["lettuce", "paprika"]:
		if q.has(k):
			got += " · %s%d %s" % [plus, int(q[k]), Game.t("er_" + k)]
	return got

## Everything under way, for the list: [words, how far, finished?].
func lines() -> Array:
	return lines_of().map(func(q: Array) -> Array: return q.slice(1))

func _line(h: String) -> Array:
	var q := task(h)
	var full := false
	var more := ""
	if has.has(h):
		full = true
		var who := int(has[h])
		var to := String(q.get("to", h))
		more = Game.t("er_take" if q.kind == "carry" else "er_back") % name_of(to) if who == Net.me() else Game.t("er_has") % Net.player_name(who)
	elif q.kind == "count":
		full = int(state(h).c) >= int(q.n)
		more = Game.t("er_tell") % name_of(h) if full else "%d / %d" % [int(state(h).c), int(q.n)]
	elif q.kind == "order":
		var got := _mine(q)
		full = got >= int(q.n)
		more = "%d / %d" % [mini(got, int(q.n)), int(q.n)]
	return [words(h), more, full]

## Where to go next with each of them, for grandpa's map (PaperMap.scribble): "?" where something is to be found,
## a star where somebody waits for it. The one on our own back first; `most` at the most.
func marks(most: int) -> Array:
	var out: Array = []
	var seen := {}
	for l: Array in lines_of():
		var h: String = l[0]
		var q := task(h)
		var to := ""
		if has.has(h):
			if int(has[h]) != Net.me():
				continue
			to = String(q.get("to", h))
		elif q.kind == "fetch":
			if out.size() < most and _homes() != null:
				var p := _spot(h).origin
				out.append([p.x, p.z, 0.0, PaperMap.ASK, Color(0.70, 0.30, 0.02), _cap(Game.t("th_" + String(q.thing)))])
			continue
		else:
			to = h
		if out.size() < most and not seen.has(to) and _homes() != null:
			seen[to] = 1
			var at: Array = _homes().w.J.houses[to]
			out.append([at[0], at[2], 0.0, PaperMap.GOAL, Color(0.10, 0.42, 0.16), name_of(to).get_slice(",", 0)])
	return out

## [house, words, how far, finished?] of everything under way, the nearest to done first.
func lines_of() -> Array:
	var out: Array = []
	for h: String in FIRST:
		if on(h):
			var q := _line(h)
			out.append([h] + q)
	out.sort_custom(func(a, b): return a[3] and not b[3])
	return out

## How many of those one has in one's own bucket.
func _mine(q: Dictionary) -> int:
	var n := 0
	for b in m.player.bucket:
		n += int((q.sp as Array).has(int(b[1])))
	return n

# --- the host decides ----------------------------------------------------------------------------------

func use(id: String, from: int) -> bool:
	var what := id.get_slice(":", 0)
	var house := id.get_slice(":", 1)
	if not FIRST.has(house) or what != "res" and what != "thing":
		return false
	if what == "res":
		_talk(house, from)
	elif on(house) and String(task(house).kind) == "fetch" and not has.has(house):
		_take(house, from, "take")
	return true

func _take(house: String, from: int, what: String) -> void:
	if load_of(from) != "":
		Net.to_peer(from, "errand", [house, "full", from, has, house, 0])
		return
	has[house] = from
	_tell(house, what, from)

func _talk(house: String, from: int) -> void:
	var mine := load_of(from)
	if mine != "" and String(task(mine).get("to", mine)) == house:
		_done(mine, from, house)
		return
	var e := state(house)
	var q := task(house)
	if e.on == 0:
		if not wants(house):
			_tell(house, "later", from)
			return
		e.on = 1
		e.c = 0
		Game.errands[house] = e
		_save()
		if q.kind == "carry" and mine == "":
			has[house] = from
		_tell(house, "ask", from)
		return
	match String(q.kind):
		"carry":
			if not has.has(house):
				_take(house, from, "again")
				return
		"count":
			if int(e.c) >= int(q.n):
				_done(house, from, house)
				return
		"order":
			var b: Array = m.buckets.get(from, [])
			var keep: Array = []
			var n := 0
			for s in b:
				if n < int(q.n) and (q.sp as Array).has(int(s[1])):
					n += 1
				else:
					keep.append(s)
			if n >= int(q.n):
				m.buckets[from] = keep
				Net.to_peer(from, "bucket", keep)
				_done(house, from, house)
				return
	_tell(house, "rem", from)

func _done(house: String, from: int, at: String) -> void:
	var e := state(house)
	var q := task(house)
	has.erase(house)
	Game.errands[house] = {"on": 0, "c": 0, "n": int(e.n) + 1, "d": int(Game.story.nights)}
	Game.add_money(int(q.pay))
	Game.add_xp(int(q.xp))
	Game.lettuce += int(q.get("lettuce", 0))
	Game.paprika += int(q.get("paprika", 0))
	print("[res] done %s by %d at %s: +%d" % [house, from, at, int(q.pay)])
	_tell(house, "done", from, at, int(e.n))
	Game.check_story()
	_save()

## Somebody has picked a snail that somebody is waiting for.
func picked(sp: int) -> void:
	for h: String in FIRST:
		if not on(h):
			continue
		var q := task(h)
		var e := state(h)
		if q.kind == "count" and (q.sp as Array).has(sp) and int(e.c) < int(q.n):
			e.c = int(e.c) + 1
			Game.errands[h] = e
			_save()
			_tell(h, "count", 0)

func _save() -> void:
	Game.save_game()
	var d := Game.progress_state()
	d["hush"] = true                   # (what there is to hear of it, on_msg plays)
	Net.to_all("progress", d)

func _tell(house: String, what: String, who: int, at := "", n := -1) -> void:
	Net.to_all("errand", [house, what, who, has, at if at != "" else house, n if n >= 0 else int(state(house).n)])

## Somebody has gone home with a thing on their back: it is where it was.
func left(id: int) -> void:
	var h := load_of(id)
	if h != "":
		has.erase(h)
		_refresh()

func clear() -> void:
	has = {}

# --- everybody follows ----------------------------------------------------------------------------------

func on_msg(kind: String, _from: int, data: Variant) -> bool:
	if kind != "errand":
		return false
	if typeof(data) != TYPE_ARRAY or (data as Array).size() < 6 or typeof(data[3]) != TYPE_DICTIONARY:
		return true
	var house := String(data[0])
	var what := String(data[1])
	var who := int(data[2])
	if not Net.is_host():
		has = (data[3] as Dictionary).duplicate()
	if what == "sync" or not FIRST.has(house):
		_refresh()
		return true
	var at := String(data[4])
	var n := int(data[5])
	var q := task(house, n)
	var first := n == 0
	match what:
		"ask":
			# (what they would like they have told us already, see talk.gd: now we have said yes)
			_speak(house, Game.t("tk_thx") % Game.t("er_%s_rem" % house) if first else Game.t("tk_thx_n"), who)
			Game.play("paper_open", -8.0)
			if int(has.get(house, 0)) == who:
				_shoulder(who)
		"rem", "again":
			_speak(house, Game.t("er_%s_rem" % house) if first else Game.t("er_rem"), who)
			if what == "again":
				_shoulder(who)
		"later":
			_speak(house, Game.t("er_later_%d" % (1 + hash(house) % 2)), who)
		"take":
			_shoulder(who, (_things[house][1].pos as Vector3) if _things.has(house) else Vector3.INF)
		"full":
			m.tell(Game.t("er_one"))
			Game.play("click", -8.0, 0.7)
		"count":
			var c := int(state(house).c)
			if c >= int(q.n):
				m.tell(Game.t("er_tell") % name_of(house))
			Game.play("chime", -8.0, 1.3)
		"done":
			var got := "%s  %s" % [Game.t("er_done"), reward(q, "+")]
			if not _speak(at, Game.t("er_%s_thx" % house) if first else Game.t("er_thx_%d" % (1 + absi(hash(house) + n) % 2)), who, got):
				m.tell(got)
			Game.play("coin", -12.0)
	_refresh()
	return true

static func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)

## Whoever lives there says this to `who`. True: that is us, and we are talking with them (talk.gd), so that it is
## all in the box: the words, and in gold what we have got.
func _speak(house: String, said: String, who: int, note := "") -> bool:
	if who == Net.me() and m.talk.hear(house, said, note):
		return true
	var hs := _homes()
	var v := hs.villager(house) if hs else null
	if v == null or not v.is_visible_in_tree() or m.talk.house == house:
		return false
	for h: String in hs.homes:
		var o := hs.villager(h)
		if o and o != v and o.speech:
			o.speech.hush()
	v.say(said)
	return false

## They swing it onto their back (from there on the ground, or out of somebody's hands).
func _shoulder(who: int, at := Vector3.INF) -> void:
	if who == Net.me():
		Game.play("pick", -4.0, 0.9)
	elif m.remotes.has(who):
		var r := m.remotes[who] as RemotePlayer
		r.rig.bend_to(at if at != Vector3.INF else r.global_transform.orthonormalized() * Vector3(0, 0.62, -0.56), m.world.floor_y)
		Game.play_at("pick", r.global_position + Vector3(0, 0.6, 0), self, -6.0, 0.9)

## On whose back, and what still lies where it was lost.
func _refresh() -> void:
	_t = 0.0

func step(dt: float) -> void:
	_t -= dt
	var pl: Player = m.player
	pl.perch_thing = ""
	if _t <= 0.0:
		_t = 0.4
		_all()
	var hs := _homes()
	if hs == null or not hs.is_inside_tree():
		m.ui.set_errand_mark(Vector3.INF, "", pl.global_position)
		return
	# the one nearest to us, if it is not far
	var best := Vector3.INF
	var what := ""
	for h: String in _things:
		var p: Vector3 = _things[h][1].pos
		var d := p.distance_to(pl.global_position)
		if d < NEAR and d > 2.4 and (best == Vector3.INF or d < best.distance_to(pl.global_position)):
			best = p
			what = _cap(Game.t("th_" + String(task(h).thing)))
	m.ui.set_errand_mark(best, what, pl.global_position)
	if pl.pair_lock == "up" and _things.has("haz6") and _places().bell_wall >= 0 and m.field.perch_at == _places().bell_wall:
		pl.perch_thing = "thing:haz6"

## Where the little bell lies on the castle's wall (INF: it is gone, or nobody has asked for it, or not on the
## wall that is asked about).
func on_wall(spot := -1) -> Vector3:
	if not _things.has("haz6") or spot >= 0 and (_places() == null or _places().bell_wall != spot):
		return Vector3.INF
	return (_things["haz6"][0] as Node3D).global_position

func _all() -> void:
	for id: int in Net.players:
		var r: CharRig = m.player.rig if id == Net.me() else ((m.remotes[id] as RemotePlayer).rig if m.remotes.has(id) else null)
		if r:
			var h := load_of(id)
			r.tie(String(task(h).thing) if h != "" else "")
	var hs := _homes()
	if hs == null:
		return
	if _in != hs:
		_in = hs
		_things = {}
	for h: String in FIRST:
		var q := task(h)
		var there: bool = on(h) and q.kind == "fetch" and not has.has(h)
		if there and not _things.has(h):
			_lay(h, String(q.thing))
		elif not there and _things.has(h):
			(_things[h][0] as Node).queue_free()
			hs.w.interactables.erase(_things[h][1])
			_things.erase(h)
	var full := load_of(Net.me())
	for h: String in hs.homes:
		if not hs.homes[h].has("res"):
			continue
		var it: Dictionary = hs.homes[h].res
		it.prompt = "use_talk"
		it["arg"] = "who_" + String(ValleyHomes.HOMES[h][4])
		if full != "" and String(task(full).get("to", full)) == h:
			it.prompt = "use_give"
			it["arg"] = "th_" + String(task(full).thing)
		elif on(h) and task(h).kind == "order" and _mine(task(h)) >= int(task(h).n):
			it.prompt = "use_give_n"
			it.erase("arg")

func _lay(house: String, thing: String) -> void:
	var hs := _homes()
	var xf := _spot(house)
	var n := Gear.part(thing, Vector3.ZERO, Gear.VIDEK)
	n.transform = xf
	hs.t.add_child(n)
	hs.t.far(n, 70.0)
	var it := {"id": "thing:" + house, "pos": xf.origin + Vector3(0, 0.12, 0), "prompt": "use_thing", "arg": "th_" + thing, "off": house == "haz6"}
	hs.w.interactables.append(it)
	_things[house] = [n, it]

## Where each thing was lost.
func _spot(house: String) -> Transform3D:
	var p := _places()
	var w := p.w
	var ground := func(x: float, z: float, yaw: float) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, w.floor_y(x, z), z))
	match house:
		"haz1":
			# on the roof of the middle hive
			var q: Array = w.J.things.kaptar[2]
			var x := p.t.spot(q[0], q[1], q[2])
			return x * Transform3D(Basis(Vector3.UP, 0.7), Vector3(0.02, Gear.part("kaptar_c", Vector3.ZERO, ValleyThings.MEZO).mesh.get_aabb().end.y, 0.0))
		"haz3":
			return (w.lofts.kilato.at as Transform3D) * Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.30, 0.0, -0.42))
		"haz5":
			return p.tower_at * Transform3D(Basis(Vector3.UP, 0.4), Vector3(-0.55, 0.02, -0.75))
		"haz6":
			var x: Transform3D = w.walls[p.bell_wall].x
			return x * Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.52, Pair.TOP, -0.30))
		"haz7":
			return ground.call(-124.3, 62.0, 0.9)
		"haz10":
			return ground.call(-67.52, -105.43, 1.1)
		"allomas":
			return ground.call(138.2, 122.9, -0.6)
		"halaszhaz":
			return ground.call(-110.6, 109.6, 0.5)
	return ground.call(w.spawn.x, w.spawn.z, 0.0)
