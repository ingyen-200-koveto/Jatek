class_name Folk
extends Node3D
## The people one deals with at home. The master stands in the workshop part of the shed: whoever wants
## better gear buys it from him, and he walks over to whatever is being looked at and says what it is good
## for. The bailiff waits in the yard when grandpa's debt is due. The mayor stands on the square: what is
## mended in the village is paid to her. Once the shop is open again, Nell stands at its door.

## Where the master stands in the shed's own space for each view of the shop's camera, and which way he
## faces (0 looks to the back wall, PI out into the yard).
const BENCH := {
	"shed": [Vector3(1.12, 0.0, -0.42), PI - 0.15],
	"shed_bucket": [Vector3(0.54, 0.0, -0.58), 2.45],
	"shed_tool": [Vector3(-2.05, 0.0, -0.05), -PI / 2 + 0.25],
	"shed_lamp": [Vector3(2.42, 0.0, 0.42), 0.85],
	"shed_boots": [Vector3(2.45, 0.0, 1.10), 0.95],
	"shed_coat": [Vector3(2.35, 0.0, -0.30), 2.05],
	"shed_cart": [Vector3(0.10, 0.0, -0.58), 2.50],
}
const FIRE := [Vector3(-7.85, 0.0, 5.75), -PI / 2 - 0.42]        # and by the kettle in the yard
## The mayor goes along to what is being looked at in the village (elsewhere she stands on the square).
const SQUARE := {
	"village_lampak": [Vector3(-12.9, 0.0, -20.9), PI + 0.75],
	"village_ora": [Vector3(-13.3, 0.0, -20.3), PI - 0.70],
	"village_bolt": [Vector3(-13.05, 0.0, -25.1), PI + 0.75],
	"village_viztorony": [Vector3(-18.9, 0.0, -53.6), PI + 0.20],
	"village_radio": [Vector3(-43.4, 0.0, -25.6), PI - 0.08],
	"village_szinpad": [Vector3(-0.85, 0.0, -17.0), PI - 0.35],
	"village_malom": [Vector3(-19.5, 0.0, 134.4), PI - 1.2],
}
signal spoke(who: String, words: String, secs: float)      # for the menu's card

const VEGH_AT := Vector3(3.35, 0.0, 0.35)          # the bailiff, a step in front of the team
const VEGH_YAW := PI - 0.62

var world: WorldBase
var mester: Villager
var vegh: Villager
var polgi: Villager
var boltos: Villager
var _uses := {}                      # who -> their entry among the things to use with E
var _view := "team"
var _said := {}                      # what kind of thing was said last (the next one is another)
var _soon: Array = []                # [who, words, seconds until they say it]
var _look_t := 0.0
var card := true                     # the menu shows their words on a card, not over their heads
var _card_of: Villager               # whose words are on it

func setup(w: WorldBase) -> void:
	world = w
	mester = _new("mester", "shop")
	var at := _in_shed("shed")
	mester.stand(at[0], at[1])
	vegh = _new("vegh", "team")
	vegh.stand(_on(VEGH_AT), VEGH_YAW)
	var v: Dictionary = w.village_spots()
	if v.is_empty():
		return
	polgi = _new("polgi", "village")
	polgi.stand(_on(v.polgi[0]), v.polgi[1])
	boltos = _new("boltos", "village")
	boltos.stand(_on(v.boltos[0]), v.boltos[1])

func _new(id: String, tab: String) -> Villager:
	var v := Villager.make(id)
	v.ground = func(x: float, z: float) -> float: return world.floor_y(x, z)
	add_child(v)
	var it := {"id": id, "pos": Vector3.ZERO, "r": 0.8, "prompt": "use_" + id, "tab": tab}
	world.interactables.append(it)
	_uses[id] = [v, it]
	return v

func _on(p: Vector3) -> Vector3:
	return Vector3(p.x, world.floor_y(p.x, p.z), p.z)

func _in_shed(view: String) -> Array:
	var b: Array = BENCH.get(view, BENCH.shed)
	var p: Vector3 = b[0] + Vector3(0, 0, WorldBase.SHED_Z)
	return [Vector3(p.x, world.shed.position.y + Shed.FLOOR, p.z), float(b[1])]

## The next line of a kind: nobody repeats themselves until they have said everything.
func line(kind: String, n: int) -> String:
	return Game.t(line_key(kind, n))

func line_key(kind: String, n: int) -> String:
	var i := int(_said.get(kind, randi() % maxi(1, n)))
	_said[kind] = i + 1
	return "%s_%d" % [kind, i % n + 1]

## Somebody has a word with one of them (talk.gd): what they were about to say can wait.
func quiet() -> void:
	_soon.clear()
	for v: Villager in [mester, vegh, polgi, boltos]:
		if v:
			v.speech.hush()

func _tell(who: Villager, words: String, wait := 0.0) -> void:
	if who == null:
		return
	_soon = _soon.filter(func(s): return s[0] != who)
	if wait <= 0.0:
		_speak(who, words)
	else:
		_soon.append([who, words, wait])

func _speak(who: Villager, words: String) -> void:
	if not who.is_visible_in_tree():
		return
	# one at a time
	for v: Villager in [mester, vegh, polgi, boltos]:
		if v and v != who:
			v.speech.hush()
	who.speech.bare_voice = card
	who.say(words)
	if card:
		_card_of = who
		spoke.emit(who.who, words, who.speech.lasts())

## The camera looks elsewhere: they stop talking, and so does the menu's card.
func _silence(v: Villager) -> void:
	_soon = _soon.filter(func(s): return s[0] != v)
	v.speech.hush()
	if card and _card_of == v:
		_card_of = null
		spoke.emit("", "", 0.0)

func _here(v: Villager, on: bool) -> void:
	if v == null:
		return
	if v.visible and not on:
		v.speech.hush()
	v.visible = on

## Who is here, and what have they come for? Whenever the team is home, sets out, or buys something.
func refresh() -> void:
	var home := not world.night_on
	var was := vegh.visible
	_here(vegh, home and bool(Game.debt.due))
	if vegh.visible and not was:
		vegh.stand(_on(VEGH_AT), VEGH_YAW)
	_here(polgi, home)
	_here(boltos, home and Village.has("bolt"))
	_here(mester, not world.feast)
	if world.night_on:
		_soon.clear()
		look("team", true)

## Which part of the base the lobby's camera is looking at.
func look(view: String, at_once := false) -> void:
	if view == _view and not at_once:
		return
	var was := _view
	_view = view
	var in_shed := view.begins_with("shed")
	var at := [_on(FIRE[0]), FIRE[1]] if view == "kettle" else _in_shed(view if in_shed else "shed")
	if at_once or mester.position.distance_to(at[0]) > 6.0:
		mester.stand(at[0], at[1])
	else:
		mester.go(at[0], at[1])
	if world.night_on:
		return
	if in_shed:
		if view == "shed":
			if not was.begins_with("shed"):
				_tell(mester, line("mester_hi", 4), 0.7)
		else:
			var id := view.trim_prefix("shed_")
			# not a word while the mouse only runs along the list
			_tell(mester, line("mester_max", 2) if Game.upgrade_cost(id) < 0 else Game.t("mester_%s_%d" % [id, int(Game.lv[id]) + 1]), 0.45)
	elif was.begins_with("shed"):
		_silence(mester)
	if view == "kettle":
		_tell(mester, Game.t("mester_ust_%d" % (3 if Game.kit.has("paprikas") else (2 if Game.paprika > 0 else 1))), 0.45)
	elif was == "kettle":
		_silence(mester)
	if view == "team" and vegh.visible and was != "team":
		_tell(vegh, Game.t("vegh_wait"), 0.8)
	elif was == "team" and view != "team":
		_silence(vegh)
	if view.begins_with("village") and polgi:
		var spot: Array = SQUARE.get(view, world.village_spots().polgi)
		var there := _on(spot[0])
		if polgi.position.distance_to(there) > 3.0:
			polgi.stand(there, spot[1])        # nobody saw her hurry over
		else:
			polgi.go(there, spot[1])
		if view != "village":
			var id := view.trim_prefix("village_")
			_tell(polgi, Game.t("polgi_ok") if Village.has(id) else Game.t("polgi_" + id), 0.45)
		elif not was.begins_with("village"):
			_tell(polgi, line("polgi_hi", 4), 0.8)
	elif was.begins_with("village") and polgi:
		var home_spot: Array = world.village_spots().polgi
		polgi.stand(_on(home_spot[0]), home_spot[1])
		_silence(polgi)
		_silence(boltos)

## Somebody on foot has stopped in front of this in the shed: what it is good for. False while he is talking.
func tell_of(id: String, step: int) -> bool:
	if mester == null or not mester.visible or mester.speech.talking() or not _soon.is_empty():
		return false
	_tell(mester, Game.t("mester_%s_%d" % [id, step]))
	return true

## They have not got the money for it.
func too_dear() -> void:
	if mester and not mester.speech.talking():
		_tell(mester, line("mester_poor", 3))

## The team has just come home.
func welcome() -> void:
	_view = "team"
	refresh()
	if not vegh.visible:
		return
	if String(Game.debt.seized) != "":
		_tell(vegh, Game.t("vegh_took_%d" % (1 + randi() % 2)) % Village.thing(String(Game.debt.seized)), 1.4)
	else:
		_tell(vegh, Game.t("vegh_due_%d" % (int(Game.debt.paid) % 7 + 1)) % Game.fmt_money(Village.instalment()), 1.4)

## Something was paid for: whoever got the money says thank you, in their own way.
func paid(id: String) -> void:
	var parts := id.split(":")
	match parts[0]:
		"pay":
			# he puts the receipt down and stays for a word
			vegh.visible = true
			_tell(vegh, Game.t("vegh_done") if Village.debt_settled() else line("vegh_paid", 3))
			vegh.rig.play("wave", 0.2)
			get_tree().create_timer(7.0).timeout.connect(func():
				if is_instance_valid(self) and not bool(Game.debt.due):
					_here(vegh, false))
		"village":
			_tell(polgi, Game.t("polgi_got_" + parts[1]), 1.2)
			if polgi:
				polgi.rig.play("wave", 0.2)
			if parts[1] == "bolt" and boltos:
				boltos.visible = true
				boltos.rig.play("wave", 0.2)
				_tell(boltos, line("boltos_hi", 2), 6.0)
		"kit":
			_tell(boltos, line("boltos_buy", 2))
		_:
			for u in Game.UPGRADES:
				if u.id == id:
					_tell(mester, line("mester_buy", 5))
					mester.rig.play("wave", 0.2)

func _process(dt: float) -> void:
	for s in _soon.duplicate():
		s[2] -= dt
		if s[2] <= 0.0:
			_soon.erase(s)
			_speak(s[0], s[1])
	_look_t -= dt
	if _look_t > 0.0:
		return
	_look_t = 0.3
	var cam := get_viewport().get_camera_3d()
	for id: String in _uses:
		var v: Villager = _uses[id][0]
		var it: Dictionary = _uses[id][1]
		it.pos = v.global_position + Vector3(0, 0.95, 0)
		it.off = not v.visible
		if cam:
			# from afar nobody needs their buttons drawn
			v.rig.visible = cam.global_position.distance_to(v.global_position) < 60.0
