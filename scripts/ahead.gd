class_name Ahead
extends RefCounted
## Reads what a place needs from the disk on another thread, so that the picture on the screen keeps moving
## meanwhile. Which files those are stands in assets/elore.json (place -> files), written by tools/elore.sh.
## A file missing from the list does no harm: it is read later, while the place is put together.
##
## One file at a time: a material waits for the drawing thread and for other jobs of its own, and with several of
## them under way they can take up every worker there is and wait for each other for ever.

const LIST := "res://assets/elore.json"

static var _lists := {}

var held: Array = []             # what has arrived: kept until the place stands
var _left: PackedStringArray = []
var _all := 1
var _now := ""                   # being read

func _init(place: String, more: Array = []) -> void:
	if _lists.is_empty() and FileAccess.file_exists(LIST):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIST))
		if d is Dictionary:
			_lists = d
	if not Game.safe_mode:           # (after a start that never got anywhere everything is read the plain way)
		_left = PackedStringArray(more + (_lists.get(place, []) as Array))
	_all = maxi(1, _left.size())
	_left.reverse()

## Has everything arrived? To be asked every frame. What is being read needs the drawing thread's help many times
## over, so for a part of the frame that does nothing else than help.
func here(ms := 9) -> bool:
	var until := Time.get_ticks_msec() + ms
	while not _next():
		if Time.get_ticks_msec() >= until:
			return false
		RenderingServer.force_sync()
		OS.delay_usec(100)
	return true

func _next() -> bool:
	if _now != "":
		var st := ResourceLoader.load_threaded_get_status(_now)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			held.append(ResourceLoader.load_threaded_get(_now))
		_now = ""
	while not _left.is_empty():
		var f := _left[_left.size() - 1]
		_left.remove_at(_left.size() - 1)
		if ResourceLoader.has_cached(f):
			held.append(load(f))
		elif ResourceLoader.exists(f) and ResourceLoader.load_threaded_request(f) == OK:
			_now = f
			return false
	return true

## 0..1: how much of it is here.
func share() -> float:
	return 1.0 - float(_left.size()) / _all
