extends Node
## Notes every file the game reads while a place is built: tools/elore.sh makes assets/elore.json out of these
## lists (see scripts/ahead.gd). Run as the main scene; --elore_to=FILE, the rest of the arguments go to the game.

class Ear extends ResourceFormatLoader:
	var heard := {}
	var lock := Mutex.new()
	func _recognize_path(path: String, _type: StringName) -> bool:
		lock.lock()
		if not heard.has(path):
			heard[path] = heard.size()
		lock.unlock()
		return false

var _ear := Ear.new()
var _to := ""
var _frames := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--elore_to="):
			_to = a.trim_prefix("--elore_to=")
	ResourceLoader.add_resource_format_loader(_ear, true)
	_go.call_deferred()

func _go() -> void:
	get_tree().root.add_child((load("res://scenes/main.tscn") as PackedScene).instantiate())

func _process(_dt: float) -> void:
	_frames += 1
	if _frames == 90:
		var f := FileAccess.open(_to, FileAccess.WRITE)
		f.store_string("\n".join(_ear.heard.keys()))
		f.close()
		print("[elore] ", _ear.heard.size(), " files")
		get_tree().quit()
