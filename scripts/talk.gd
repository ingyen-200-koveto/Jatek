class_name Talk
extends Node
## A word with somebody. They ask, we choose what to answer, and they have something to say to that, too. What
## they talk about is in assets/talk/<language>.json: three subjects for each of them, each a question, three
## answers and what they say to each of those; the first subject has a second question after it. With the people
## in the houses the errand (errands.gd) comes first, with those at home what they are there for. Everybody
## near hears it: over the wire only goes which line it was, so that each of us reads it in their own language.

const PEOPLE := {"mester": "mester", "vegh": "vegh", "polgi": "polgi", "boltos": "boltos", "buyer": "dezso"}   # what we use -> who that is
## What each of them is there for at home: what we say, and the tab of the team's book it opens.
const WAY := {"mester": ["tk_shop", "shop"], "polgi": ["tk_village", "village"], "boltos": ["tk_kit", "village"], "vegh": ["tk_debt", "team"]}
const SAYS := ["tk_", "q_empty_", "er_later_", "mester_hi_", "polgi_hi_", "boltos_hi_", "vegh_wait"]      # which lines may come over the wire
const FAR := 3.6                      # metres: whoever is further away than this has left
const SHUT := 3                       # frames after the end in which the same key does nothing else yet
const HOST := 3.0                     # seconds: so long we wait for the host's word

var m: Node                           # main.gd
var box: TalkBox
var who := ""                         # whom we are talking with ("": nobody)
var house := ""                       # and the house they live in ("": out of doors)
var _npc: Node3D                      # them: a Villager, or the Buyer
var _answers: Array = []              # [words, which line that is, what it does]
var _mine := ""                       # what we have just said
var _asked := 0                       # how many of their questions we have had this time
var _wait := 0.0                      # seconds until the host's word must be here
var _lost := false                    # the bucket was gone already when we began
var _over := -10                      # the frame in which it ended
var _others := {}                     # who of the others -> [whom they talk with, seconds until we no longer believe it]

static var _book := {}
static var _book_of := ""

## What somebody has to talk about: [[question, three answers, three replies(, question, two answers, two replies)], …].
static func subjects(w: String) -> Array:
	var lang := String(Game.settings.lang)
	if lang != _book_of:
		_book_of = lang
		_book = _read(lang)
		if _book.is_empty():
			_book = _read("en")
	return _book.get(w, [])

static func _read(lang: String) -> Dictionary:
	var f := FileAccess.open("res://assets/talk/%s.json" % lang, FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text()) if f else null
	return d if d is Dictionary else {}

static func name_of(w: String) -> String:
	return Errands._cap(Game.t("who_" + w).get_slice(",", 0))

## Something we can use is somebody to talk to.
static func takes(id: String) -> bool:
	return PEOPLE.has(id) or id.begins_with("res:")

func busy() -> bool:
	return who != "" or Engine.get_process_frames() - _over < SHUT

# --- we talk ----------------------------------------------------------------------------------------------

## E on somebody. hello: what they greet us with, if it is not up to them.
func open(id: String, hello := "") -> void:
	if busy():
		return
	var h := id.get_slice(":", 1) if id.begins_with("res:") else ""
	var w := ""
	if h == "":
		w = String(PEOPLE.get(id, ""))
	elif ValleyHomes.HOMES.has(h):
		w = String(ValleyHomes.HOMES[h][4])
	var n := _figure(w, h)
	if n == null or not n.is_visible_in_tree() or subjects(w).is_empty():
		return
	who = w
	house = h
	_npc = n
	_asked = 0
	_mine = ""
	var p: Player = m.player
	_lost = p.bucket_lost
	p.paper.open(false)
	p.talk_to = _rig(n)
	if m.folk():
		m.folk().quiet()
	if box == null:
		box = TalkBox.new()
		m.ui.root.add_child(box)
		m.ui.root.move_child(box, m.ui.home.get_index() + 1)
		box.build(m.ui)
		box.chosen.connect(choose)
		box.gone.connect(leave)
	box.open(name_of(w))
	m.ui.talk_on(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_heed(n, p.camera)
	Net.to_all("talk", ["in", who, house, ""])
	print("[talk] with ", who, " ", house)
	if house != "":
		if m.errands.brings(house) or Errands.on(house):
			_to_host()
		elif Errands.wants(house):
			_turn(m.errands.asks(house), "e:ask", _offer(true))
		else:
			_greet("er_later_%d" % (1 + hash(house) % 2))
	elif hello != "":
		_greet(hello)
	elif who == "vegh":
		_greet("vegh_wait", true)
	else:
		_greet(m.folk().line_key(who + "_hi", 2 if who == "boltos" else 4), true)

## They say this, and these are our answers. quick: the key answers at once, whether they have finished or not.
func _turn(words: String, line: String, answers: Array, quick := false) -> void:
	_wait = 0.0
	_answers = answers
	var s := _speech(_npc)
	if s:
		s.bare_voice = true
		s.say(words)
	if line != "":
		Net.to_all("talk", ["say", who, house, line])
	box.put(words, _answers.map(func(a: Array) -> String: return a[0]), _mine, quick)

func _greet(key: String, quick := false) -> void:
	var out: Array = []
	if WAY.has(who) and house == "" and m.mode == m.Mode.LOBBY:
		out.append(_way())
	out.append(_say("tk_chat", _ask))
	out.append(_say("tk_bye", leave))
	_turn(Game.t(key), "k:" + key, out, quick)

func _say(key: String, does: Callable) -> Array:
	return [Game.t(key), "k:" + key, does]

func _way() -> Array:
	var tab := String(WAY[who][1])
	return _say(String(WAY[who][0]), func():
		close()
		m._stop_roam(tab))

## We have chosen.
func choose(i: int) -> void:
	if who == "" or i < 0 or i >= _answers.size():
		return
	var a: Array = _answers[i]
	_answers = []
	_mine = a[0]
	Game.play("click", -10.0)
	Net.to_all("talk", ["ans", who, house, a[1]])
	(a[2] as Callable).call()

# what they would like us to do

func _offer(first: bool) -> Array:
	var out := [_say("tk_yes_n" if Errands.task(house).kind in ["order", "count"] else "tk_yes", _to_host)]
	if first:
		out.append(_say("tk_pay", func(): _turn(Game.t("tk_pay_r") % Errands.reward(Errands.task(house)), "e:pay", _offer(false))))
	out.append(_say("tk_no", func():
		var key := "tk_no_%d" % randi_range(1, 2)
		_turn(Game.t(key), "k:" + key, [_say("tk_chat", _ask), _say("tk_bye", leave)])))
	return out

## Yes to the errand, or what we bring for it: the host has to know, and says what comes of it (hear).
func _to_host() -> void:
	_wait = HOST
	box.wait()
	Net.to_host("use", "res:" + house)

## The host's word for us, from errands.gd. False: this is not for whoever we are talking with.
func hear(h: String, words: String, note := "") -> bool:
	if who == "" or h != house:
		return false
	var out: Array = []
	if Errands.on(house):
		out.append(_say("tk_go", close))
	out.append(_say("tk_chat", _ask))
	if not Errands.on(house):
		out.append(_say("tk_bye", leave))
	_turn(words, "", out)                  # (the others have it from the host as well)
	if note != "":
		box.note(note)
	return true

# what they like to talk about

func _ask() -> void:
	var all := subjects(who)
	var n := int(Game.tally.get("chat_" + who, 0))
	Game.tally["chat_" + who] = n + 1
	Game.save_awards()
	_asked += 1
	var k := n % all.size()
	var s: Array = all[k]
	var out: Array = []
	for i in 3:
		out.append([s[1 + i], "c:%d:%d" % [k, 1 + i], _reply.bind(k, i)])
	_turn(s[0], "c:%d:0" % k, out)

func _reply(k: int, i: int) -> void:
	var s: Array = subjects(who)[k]
	if s.size() < 12:
		_turn(s[4 + i], "c:%d:%d" % [k, 4 + i], _more())
		return
	var out: Array = []
	for j in 2:
		out.append([s[8 + j], "c:%d:%d" % [k, 8 + j], func(): _turn(s[10 + j], "c:%d:%d" % [k, 10 + j], _more())])
	_turn("%s %s" % [s[4 + i], s[7]], "c:%d:%d:7" % [k, 4 + i], out)

func _more() -> Array:
	var out: Array = []
	if _asked < subjects(who).size():
		out.append(_say("tk_more", _ask))
	if WAY.has(who) and house == "" and m.mode == m.Mode.LOBBY:
		out.append(_way())
	out.append(_say("tk_bye", leave))
	return out

# the end of it

## We say goodbye, and so do they.
func leave() -> void:
	if who == "":
		return
	var key := "tk_bye_" + (who if who in ["vegh", "dezso"] else str(randi_range(1, 4)))
	Net.to_all("talk", ["say", who, house, "k:" + key])
	var n := _npc
	close()
	_over_head(n, Game.t(key), true)

## It is over: we can look about and walk again.
func close() -> void:
	if who == "":
		return
	print("[talk] over with ", who)
	Net.to_all("talk", ["out", who, house, ""])
	if is_instance_valid(_npc):
		_heed(_npc, null)
		var s := _speech(_npc)
		if s:
			s.hush()
			s.bare_voice = false
	who = ""
	house = ""
	_npc = null
	_answers = []
	_wait = 0.0
	_over = Engine.get_process_frames()
	box.shut()
	m.ui.talk_on(false)
	if m.player.enabled and m.ui.screen in ["play", "roam"]:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Nothing has come between us: neither of us has gone, fallen over or been robbed.
func _here() -> bool:
	var p: Player = m.player
	return p.enabled and m.ui.screen in ["play", "roam"] and is_instance_valid(_npc) and _npc.is_visible_in_tree() \
			and p.slip_t < 0.0 and p.zap_t < 0.0 and p.pair_lock == "" and p.bucket_lost == _lost \
			and _rig(_npc).global_position.distance_to(p.global_position) < FAR

func _process(dt: float) -> void:
	for id: int in _others.keys():
		_others[id][1] -= dt
		if _others[id][1] <= 0.0:
			left(id)
	if who == "":
		if m.player.talk_to and Engine.get_process_frames() - _over >= SHUT:
			m.player.talk_to = null
		return
	if not _here():
		close()
	elif _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_ask()                     # (no word from the host: never mind the errand)

# --- them ------------------------------------------------------------------------------------------------

func _figure(w: String, h: String) -> Node3D:
	if h != "":
		var hs: ValleyHomes = m.errands._homes()
		return hs.villager(h) if hs else null
	if w == "dezso":
		return m.buyer if m.buyer and m.buyer.npc else null
	var f: Folk = m.folk()
	return f.get(w) as Villager if f and w in ["mester", "vegh", "polgi", "boltos"] else null

func _rig(n: Node3D) -> CharRig:
	return (n as Buyer).npc if n is Buyer else (n as Villager).rig

func _speech(n: Node3D) -> Speech:
	return (n as Buyer).speech() if n is Buyer else (n as Villager).speech

func _heed(n: Node3D, whom: Node3D) -> void:
	if n is Buyer:
		(n as Buyer).heed = whom
	elif n is Villager:
		(n as Villager).heed = whom

func _over_head(n: Node3D, words: String, wave := false) -> void:
	if n == null or not is_instance_valid(n) or not n.is_visible_in_tree():
		return
	var s := _speech(n)
	if s == null:
		return
	s.bare_voice = m.mode == m.Mode.LOBBY and not m._roam          # (over the team's book there are no words in the air)
	s.say(words)
	if wave and n is Villager and not _rig(n).arms.sit:
		_rig(n).play("wave", 0.2)

# --- what the others say to each other ---------------------------------------------------------------------

func on_msg(kind: String, from: int, data: Variant) -> bool:
	if kind != "talk":
		return false
	if from == Net.me() or typeof(data) != TYPE_ARRAY or (data as Array).size() != 4:
		return true
	for q: Variant in data:
		if typeof(q) != TYPE_STRING or (q as String).length() > 40:
			return true
	var w: String = data[1]
	var h: String = data[2]
	if (h == "" and not w in PEOPLE.values()) or (h != "" and (not ValleyHomes.HOMES.has(h) or String(ValleyHomes.HOMES[h][4]) != w)):
		return true
	var n := _figure(w, h)
	var r: RemotePlayer = m.remotes.get(from)
	match String(data[0]):
		"out":
			left(from)
		"ans":
			var words := _line(w, h, data[3])
			if r and words != "":
				r.say(words)
				_seen(from, w, "we said", words)
		"in", "say":
			if n == null or n == _npc:
				return true
			if data[0] == "in" or _others.has(from):
				_others[from] = [n, 60.0]
				if r:
					_heed(n, r)
			var words := _line(w, h, data[3])
			if words != "":
				_over_head(n, words, String(data[3]).begins_with("k:tk_bye"))
				_seen(from, w, "they said", words)
	return true

func _seen(from: int, w: String, who_said: String, words: String) -> void:
	if m._args.has("chat_seen"):          # test runs: what we see and hear of the others' talks
		print("[talk] %d with %s, %s: %s" % [from, w, who_said, words])

## Somebody of the others has finished (or gone home).
func left(id: int) -> void:
	if not _others.has(id):
		return
	var n: Variant = _others[id][0]
	_others.erase(id)
	if is_instance_valid(n) and n != _npc:
		_heed(n, null)

## The words of a line that has come over the wire ("": there is no such line).
func _line(w: String, h: String, line: String) -> String:
	var q := line.split(":")
	match q[0]:
		"k":
			var key := line.substr(2)
			for s: String in SAYS:
				if key.begins_with(s) and Game.TXT.has(key) and not Game.t(key).contains("%"):
					return Game.t(key)
		"c":
			var all := subjects(w)
			var k := int(q[1]) if q.size() > 1 else -1
			if k < 0 or k >= all.size():
				return ""
			var out := PackedStringArray()
			for i in range(2, q.size()):
				if int(q[i]) >= 0 and int(q[i]) < (all[k] as Array).size():
					out.append(all[k][int(q[i])])
			return " ".join(out)
		"e":
			if h != "" and line == "e:ask":
				return m.errands.asks(h)
			if h != "" and line == "e:pay":
				return Game.t("tk_pay_r") % Errands.reward(Errands.task(h))
	return ""
