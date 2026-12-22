class_name Tutorial
extends RefCounted
## The first night, one step at a time, on a slip of paper under the night's job: walk, the
## headlamp, grandad's map, the first snail (a ring points at the nearest one), the bucket, careful steps and the
## buyer's van. Each step ticks off by itself when it is done, in any order the player finds,
## and the whole thing can be skipped from the pause menu. It runs on every machine for its own
## player, so a new friend joining an old hand's team gets it too.

const STEPS := ["move", "lamp", "map", "find", "pick", "keep", "more", "sell", "done"]
const MORE := 5                 # snails in the bucket by the end of "more"
const WALK := 4.0               # metres to walk for "move"
const MARK_R := 35.0            # how far the ring looks for a snail
const HOLD := 1.1               # seconds the tick stays before the next step shows
const DONE_SECS := 14.0

var active := false
var step := 0
var _walked := 0.0
var _last := Vector3.INF
var _lamp := false
var _map := false
var _saw := false
var _held := false
var _kept := 0
var _prev_n := -1
var _sold := false
var _hold := 0.0
var _done_t := 0.0

static func wanted() -> bool:
	return not bool(Game.settings.get("tutorial_done", false))

func start() -> void:
	active = true
	step = 0
	_walked = 0.0
	_last = Vector3.INF
	_lamp = false
	_map = false
	_saw = false
	_held = false
	_kept = 0
	_prev_n = -1
	_sold = false
	_hold = 0.0
	_done_t = 0.0

## Done or skipped: it does not come back unless asked for in the settings.
func finish() -> void:
	active = false
	if Game.no_save:
		return          # test runs leave the player's settings alone
	Game.settings.tutorial_done = true
	Game.save_settings()

func id() -> String:
	return STEPS[step]

## Hedgehog and deer wait until the new picker has the hang of it.
func holds_back_trouble() -> bool:
	return active and step < STEPS.find("done")

## One frame. Returns true when a step was just ticked off.
func update(dt: float, p: Player) -> bool:
	if not active:
		return false
	# what has happened so far, whatever the step on show
	var here := Vector3(p.global_position.x, 0, p.global_position.z)
	if _last != Vector3.INF and p.slip_t < 0.0:
		_walked += minf(here.distance_to(_last), 1.0)
	_last = here
	_lamp = _lamp or p.lamp_on
	_map = _map or p.paper.used or not p.world.has_paper
	_saw = _saw or p.candidate != null
	_held = _held or p.inspecting()
	var n := p.bucket.size()
	if _prev_n >= 0 and not p.bucket_lost:
		if n > _prev_n:
			_kept += n - _prev_n
		elif n == 0 and _prev_n > 0 and p.near_van:
			_sold = true
	_prev_n = n
	if id() == "done":
		_done_t += dt
		if _done_t > DONE_SECS:
			finish()
		return false
	if _hold > 0.0:
		_hold -= dt
		if _hold <= 0.0:
			step += 1
		return false
	if _met(id()):
		_hold = HOLD
		return true
	return false

func _met(s: String) -> bool:
	match s:
		"move":
			return _walked >= WALK
		"lamp":
			return _lamp
		"map":
			return _map
		"find":
			return _saw or _held or _kept > 0
		"pick":
			return _held or _kept > 0
		"keep":
			return _kept > 0
		"more":
			return _kept >= MORE
		"sell":
			return _sold
	return false

## What the slip says now: {text, n, of, count, ticked}.
func card() -> Dictionary:
	if not active:
		return {}
	var s := id()
	var count := ""
	if s == "more":
		count = "%d / %d" % [mini(_kept, MORE), MORE]
	return {"text": Game.t("tut_" + s), "n": mini(step + 1, STEPS.size() - 1), "of": STEPS.size() - 1,
		"count": count, "ticked": _hold > 0.0, "last": s == "done"}

## Where the ring goes: the nearest snail on the ground while the first one is being found.
func mark(p: Player, field: SnailField) -> Vector3:
	if not active or _hold > 0.0 or not (id() == "find" or id() == "pick" or id() == "more") or p.inspecting():
		return Vector3.INF
	var more := id() == "more"
	if p.candidate:
		return Vector3.INF if more else p.candidate.global_position
	var best := Vector3.INF
	var bd := MARK_R
	for sn in field.snails.values():
		var s := sn as Snail
		if s.state != Snail.State.CRAWL or not s.visible:
			continue
		var d := s.global_position.distance_to(p.global_position)
		if d < bd:
			bd = d
			best = s.global_position
	# filling the bucket: only when there is none about, to show where to go on
	return Vector3.INF if more and bd < 5.0 else best
