extends SceneTree
## Test: the code (from the environment, KOD) is put into the address box of the "Join" screen, first a wrong one; the
## second start (KOD empty) has to know it from the first. Never prints the code.
var n := 0
var main: Node

func _process(_d: float) -> bool:
	n += 1
	if n == 1:
		main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(main)
	if n == 20:
		var A: Script = load("res://scripts/admin.gd")
		var ui: Node = main.ui
		var net: Node = root.get_node("Net")
		var game: Node = root.get_node("Game")
		var kod := OS.get_environment("KOD")
		print("[kod] at the start: ok=%s, menu there=%s" % [str(A.ok), str(main.admin != null)])
		if kod != "":
			var was := String(game.settings.get("last_ip", ""))
			for k: String in ["csiga-aaaa-bbbb-cccc", kod]:
				var t0 := Time.get_ticks_msec()
				ui.show_screen("join")
				ui._ip_edit.text = k
				ui._do_join()
				print("[kod] %s: ok=%s, menu there=%s, box \"%s\", says \"%s\", kept as address: %s, net mode %d, %d ms" % ["wrong" if k != kod else "right", str(A.ok), str(main.admin != null), ui._ip_edit.text, ui._join_status.text,
					str(String(game.settings.get("last_ip", "")) != was), net.mode, Time.get_ticks_msec() - t0])
		var e := InputEventKey.new()
		e.physical_keycode = KEY_F10
		e.keycode = KEY_F10
		e.pressed = true
		Input.parse_input_event(e)
	if n == 24:
		print("[kod] F10: open=%s" % str(main.admin != null and main.admin.is_open()))
		quit()
	return false
