class_name Ahead
extends RefCounted
## Reads what a place needs from the disk before it is put together, one file after the other, a little in every
## frame, so that the card on the screen keeps moving. Which files those are stands in assets/elore.json
## (place -> files), written by tools/elore.sh. A file missing from the list does no harm: it is read later, while
## the place is put together.
##
## All of it on the main thread. Read by other threads (as version 0.12.1 did it) it is no faster, since every model
## and picture needs the drawing thread's help, and on some machines the two ended up waiting for each other for ever.

const LIST := "res://assets/elore.json"

static var _lists := {}

var held: Array = []             # what has been read: kept until the place stands
var _left: PackedStringArray = []
var _all := 1

func _init(place: String, more: Array = []) -> void:
	if _lists.is_empty() and FileAccess.file_exists(LIST):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIST))
		if d is Dictionary:
			_lists = d
	var all: Array = more + (_lists.get(place, []) as Array)
	if place == Maps.VALLEY and Maps.unlocked("pince"):
		all += _lists.get("pince", []) as Array          # (the cellar is put together along with the valley)
	_left = PackedStringArray(all)
	_all = maxi(1, _left.size())
	_left.reverse()

## Reads on for about `ms`; true when there is nothing left to read. To be called every frame.
func here(ms := 14) -> bool:
	var t0 := Time.get_ticks_msec()
	while not _left.is_empty():
		var f := _left[_left.size() - 1]
		_left.remove_at(_left.size() - 1)
		var t := Time.get_ticks_msec()
		if ResourceLoader.exists(f):
			held.append(load(f))
		t = Time.get_ticks_msec() - t
		if t > 60:
			Game.trace_slow(f.get_file(), t)
		if Time.get_ticks_msec() - t0 >= ms:
			return _left.is_empty()
	return true

## 0..1: how much of it is here.
func share() -> float:
	return 1.0 - float(_left.size()) / _all
