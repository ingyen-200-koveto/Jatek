extends SceneTree
# waits a frame so the autoloads are there, then runs the stage script given after --stage=
var n := 0
func _process(_dt: float) -> bool:
	n += 1
	if n == 2:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--stage="):
				var sc = load(a.substr(8))
				if sc == null or not (sc as GDScript).can_instantiate():
					print("[stage] ERROR: the stage script does not load")
					quit(1)
					return true
				var node = sc.new()
				root.add_child(node)
	return false
