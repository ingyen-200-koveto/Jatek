class_name Flat
extends RefCounted
## The few plain pieces the displays are put together from: a dark see-through pane, words with a thin
## dark edge, a key on its cap, and the pill with the money and the level.

const GLASS := Color(0.030, 0.040, 0.046, 0.62)
const EDGE := Color(0.02, 0.03, 0.03, 0.85)
const KEY_INK := Color(0.09, 0.09, 0.08)

static func glass(r := 14, pad := 18, vpad := 12, col := GLASS) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(r)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = vpad
	s.content_margin_bottom = vpad
	return s

static func pane(r := 14, pad := 18, vpad := 12, col := GLASS) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", glass(r, pad, vpad, col))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## Words for a label on a pane: one line, or two if it would get too long. The label has to know its width at once,
## or for a frame the pane would stand there as tall as if every word had a line of its own.
static func write(lbl: Label, text: String, font: Font, px: int, most := 860.0) -> void:
	lbl.text = text
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var wide := w > most
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wide else TextServer.AUTOWRAP_OFF
	lbl.custom_minimum_size.x = minf(most, w * 0.58) if wide else 0.0
	lbl.size = Vector2(lbl.custom_minimum_size.x if wide else w, 0.0)
	lbl.update_minimum_size()

static func row(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h

static func col(sep := 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

## Words straight on the picture, without a pane under them: a thin dark edge keeps them readable.
static func edged(l: Label, px := 5) -> Label:
	l.add_theme_color_override("font_outline_color", EDGE)
	l.add_theme_constant_override("outline_size", px)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Words drawn by hand in a _draw, with the same edge.
static func words(c: CanvasItem, f: Font, at: Vector2, t: String, px: int, ink: Color, edge := 6) -> void:
	c.draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, edge, EDGE)
	c.draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)

static func box(c: CanvasItem, r: Rect2, color: Color, radius := 4) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	c.draw_style_box(s, r)

## "[E] Pick it up" -> ["E", "Pick it up"].
static func split_key(t: String) -> Array:
	var close := t.find("]")
	if t.begins_with("[") and close > 1 and close < 14:
		return [t.substr(1, close - 1), t.substr(close + 1).strip_edges()]
	return ["", t]

## "Your turn…  [S] Brake  [E] Get off" -> [["", "Your turn…"], ["S", "Brake"], ["E", "Get off"]]
static func split_keys(t: String) -> Array:
	var out := []
	var rest := t
	while rest != "":
		var q := split_key(rest)
		var after := String(q[1])
		var next := after.find("[")
		while next >= 0 and String(split_key(after.substr(next))[0]) == "":
			next = after.find("[", next + 1)
		out.append([q[0], (after if next < 0 else after.left(next)).strip_edges()])
		rest = "" if next < 0 else after.substr(next)
	return out

## A sign for something far away: its picture, what it is and how far, on a small pane. put() says whether it
## shows, and `spot` where on a display of that size: over the thing, or at the edge if it is behind us.
class FarMark extends PanelContainer:
	var spot := Vector2.ZERO
	var _l: Label

	func _init(ui: UI, icon: String, col: Color) -> void:
		add_theme_stylebox_override("panel", Flat.glass(999, 11, 4, Color(Flat.GLASS, 0.5)))
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		var r := Flat.row(6)
		add_child(r)
		r.add_child(HudIcon.make(icon, 22))
		_l = ui._label("", 16, ui.bold_font, col)
		r.add_child(_l)

	func put(cam: Camera3D, p: Vector3, text: String, on: Vector2) -> bool:
		visible = cam != null and is_instance_valid(cam) and p != Vector3.INF
		if not visible:
			return false
		if _l.text != text:
			_l.text = text
			reset_size()
		var vp := get_viewport().get_visible_rect().size
		var k := on.x / vp.x if vp.x > 0.0 else 1.0
		var at: Vector2
		if cam.is_position_behind(p):
			at = Vector2(vp.x * (0.85 if (p - cam.global_position).dot(cam.global_basis.x) > 0.0 else 0.15), vp.y)
		else:
			at = cam.unproject_position(p)
		spot = at * k - size * 0.5
		return true

## A key on its cap, for a row.
class KeyCap extends PanelContainer:
	var lbl: Label

	func _init(ui: UI, px := 18, text := "") -> void:
		add_theme_stylebox_override("panel", Flat.glass(6, 9, 1, Color(UI.INK, 0.94)))
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl = ui._label(text, px, ui.bold_font, Flat.KEY_INK)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.custom_minimum_size.x = px * 0.72
		add_child(lbl)

## What E would do, under the aim: the key on its cap and the words after it. Several keys at once stand side by side.
class Prompt extends HBoxContainer:
	const MOST := 3                      # so many keys may share their words ("[A] [D] Turn")
	var last := "~"
	var _ui: UI
	var _groups: Array = []              # [the box, its caps, its words] each

	func _init(ui: UI) -> void:
		_ui = ui
		add_theme_constant_override("separation", 26)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		alignment = BoxContainer.ALIGNMENT_CENTER
		set_anchors_preset(Control.PRESET_CENTER)
		offset_left = -500
		offset_right = 500
		offset_top = 26
		offset_bottom = 62

	## Riding there is nothing to aim at: the words go down, out of the face of whoever sits opposite.
	func low(yes: bool) -> void:
		offset_top = 176 if yes else 26
		offset_bottom = offset_top + 36

	func put(t: String) -> void:
		if t == last:
			return
		last = t
		var want: Array = []             # [the keys, what they do] each
		var keys: Array = []
		for q: Array in Flat.split_keys(t):
			if String(q[0]) != "" and keys.size() < MOST:
				keys.append(String(q[0]))
			if String(q[1]) != "":
				want.append([keys, String(q[1])])
				keys = []
		if not keys.is_empty():
			want.append([keys, ""])
		while _groups.size() < want.size():
			_groups.append(_group())
		for i in _groups.size():
			(_groups[i][0] as Control).visible = i < want.size()
			if i < want.size():
				for j in MOST:
					var cap: KeyCap = _groups[i][1][j]
					cap.visible = j < (want[i][0] as Array).size()
					if cap.visible:
						cap.lbl.text = want[i][0][j]
				(_groups[i][2] as Label).text = want[i][1]
				(_groups[i][2] as Label).visible = want[i][1] != ""

	func _group() -> Array:
		var row := Flat.row(9)
		add_child(row)
		var caps := []
		for j in MOST:
			var cap := KeyCap.new(_ui)
			row.add_child(cap)
			caps.append(cap)
		var lbl := Flat.edged(_ui._label("", 20, _ui.bold_font), 7)
		row.add_child(lbl)
		return [row, caps, lbl]

## The aim: a dot, or a ring when there is something to use under it.
class Aim extends Control:
	var hot := false:
		set(v):
			if v != hot:
				hot = v
				queue_redraw()

	func _init() -> void:
		set_anchors_preset(Control.PRESET_CENTER)
		offset_left = -20
		offset_right = 20
		offset_top = -20
		offset_bottom = 20
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(20, 20)
		if hot:
			draw_arc(c, 8.0, 0, TAU, 28, Color(0, 0, 0, 0.4), 4.5, true)
			draw_arc(c, 8.0, 0, TAU, 28, UI.ACCENT.lightened(0.15), 2.5, true)
		else:
			draw_circle(c, 3.2, Color(0, 0, 0, 0.4))
			draw_circle(c, 2.0, Color(1, 1, 1, 0.9))

## The money, running up or down to the new sum, and our level in a ring that fills as we learn.
## A dot for every step there is, the ones we have are filled.
class Dots extends Control:
	var have := 0
	var of := 0

	func _init(h := 0, o := 0) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		put(h, o)

	func put(h: int, o: int) -> void:
		have = h
		of = o
		custom_minimum_size = Vector2(17.0 * o, 10)
		queue_redraw()

	func _draw() -> void:
		for i in of:
			var x := 5.0 + i * 17.0
			if i < have:
				draw_circle(Vector2(x, 5), 5.0, UI.GOLD, true, -1.0, true)
			else:
				draw_arc(Vector2(x, 5), 4.2, 0, TAU, 20, Color(1, 1, 1, 0.42), 1.6, true)

## The little arrow between how it is and how it would be.
class To extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(14, 14)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_polyline(PackedVector2Array([Vector2(3, 2), Vector2(10, 7), Vector2(3, 12)]), UI.MUTED, 2.2, true)

class Purse extends PanelContainer:
	var ring: Control
	var lbl: Label
	var now := 0.0
	var lv := [1, 0, 1]

	func _init(ui: UI) -> void:
		var sb := Flat.glass(999, 8, 6)
		sb.content_margin_right = 22
		add_theme_stylebox_override("panel", sb)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_TOP_RIGHT)
		offset_left = -40
		offset_right = -28
		offset_top = 26
		grow_horizontal = Control.GROW_DIRECTION_BEGIN
		var h := Flat.row(12)
		add_child(h)
		ring = Control.new()
		ring.custom_minimum_size = Vector2(44, 44)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.draw.connect(func():
			var c := Vector2(22, 22)
			ring.draw_arc(c, 18.5, 0, TAU, 48, Color(1, 1, 1, 0.16), 4.0, true)
			var k := float(lv[1]) / maxf(1.0, float(lv[2]))
			if k > 0.01:
				ring.draw_arc(c, 18.5, -PI / 2, -PI / 2 + TAU * clampf(k, 0.0, 1.0), 48, UI.ACCENT.lightened(0.12), 4.0, true)
			ring.draw_string(ui.title_font, Vector2(0, 29), str(lv[0]), HORIZONTAL_ALIGNMENT_CENTER, 44, 20, UI.INK))
		h.add_child(ring)
		now = float(Game.money)
		lbl = ui._label(Game.fmt_money(now), 28, ui.title_font, UI.GOLD)
		h.add_child(lbl)
		refresh()
		# out of sight it doesn't count: it comes back with what there is
		visibility_changed.connect(func() -> void:
			if is_visible_in_tree():
				now = float(Game.money)
				lbl.text = Game.fmt_money(now))

	func refresh() -> void:
		lv = Game.level_info()
		ring.queue_redraw()

	func _process(dt: float) -> void:
		var want := float(Game.money)
		if absf(want - now) < 0.01 or not is_visible_in_tree():
			return
		now = lerpf(now, want, 1.0 - exp(-7.0 * dt))
		if absf(want - now) < 2.0:
			now = want
		lbl.text = Game.fmt_money(now)
