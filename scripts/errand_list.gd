class_name ErrandList
extends PanelContainer
## The errands under way, on the left of the display: a line for each, three at most, and what is to be done
## next under it (errands.gd says which).

const ROWS := 3
var ui: UI
var _box: VBoxContainer
var _shown := ""

static func make(u: UI) -> ErrandList:
	var l := ErrandList.new()
	l.ui = u
	l.add_theme_stylebox_override("panel", Flat.glass(14, 18, 12))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.visible = false
	l._box = Flat.col(7)
	l.add_child(l._box)
	return l

func show_lines(all: Array) -> void:
	var key := str(all)
	if key == _shown:
		return
	_shown = key
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	visible = not all.is_empty()
	if all.is_empty():
		return
	_box.add_child(ui._label(Game.t("er_list").to_upper(), 13, ui.caps_font, UI.ACCENT.lightened(0.28)))
	for q: Array in all.slice(0, ROWS):
		var v := Flat.col(0)
		_box.add_child(v)
		var a := ui._label(String(q[0]), 17, ui.bold_font)
		a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		a.custom_minimum_size.x = 336
		v.add_child(a)
		if String(q[1]) != "":
			var b := ui._label(String(q[1]), 15, ui.body_font, UI.GOLD if q[2] else UI.MUTED)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size.x = 336
			v.add_child(b)
	if all.size() > ROWS:
		_box.add_child(ui._label(Game.t("er_more") % (all.size() - ROWS), 15, ui.body_font, UI.MUTED))
	reset_size()
