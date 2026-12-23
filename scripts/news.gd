class_name News
extends Control
## News on the right, big news along the top and the night's name at its start. These are seen on
## every screen where something can happen: out picking, on foot at home and over the team's book.

var ui: UI
var _box: Control
var _notes: Array = []
var _holder: CenterContainer
var _banner: PanelContainer
var _icon: HudIcon
var _title: Label
var _sub: Label
var _queue: Array = []
var _busy := false
var _intro: VBoxContainer
var _intro_title: Label
var _intro_sub: Label

func build(u: UI) -> void:
	ui = u
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = Control.new()
	_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_box.offset_left = -28 - 360
	_box.offset_right = -28
	_box.offset_top = 98
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_holder = CenterContainer.new()
	_holder.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_holder.offset_top = 122
	_holder.offset_bottom = 230
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	_banner = Flat.pane(18, 26, 14, Color(Flat.GLASS, 0.82))
	_holder.add_child(_banner)
	var h := Flat.row(18)
	_banner.add_child(h)
	_icon = HudIcon.make("star", 54, ui.title_font)
	h.add_child(_icon)
	var v := Flat.col(0)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	_title = ui._label("", 34, ui.title_font, UI.GOLD)
	v.add_child(_title)
	_sub = ui._label("", 20, ui.bold_font)
	v.add_child(_sub)
	_banner.modulate.a = 0.0
	_intro = Flat.col(4)
	_intro.set_anchors_preset(Control.PRESET_CENTER)
	_intro.offset_left = -700
	_intro.offset_right = 700
	_intro.offset_top = -210
	_intro.alignment = BoxContainer.ALIGNMENT_CENTER
	_intro_title = Flat.edged(ui._label("", 92, ui.title_font), 14)
	_intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_sub = Flat.edged(ui._label("", 28, ui.bold_font), 8)
	_intro_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro.add_child(_intro_title)
	_intro.add_child(_intro_sub)
	_intro.modulate.a = 0.0
	add_child(_intro)

## Where the news goes on this screen: beside the book in the lobby, in the middle elsewhere.
func place(screen: String) -> void:
	visible = screen in ["play", "roam", "lobby", "menu", "join", "end", "pause"]
	_holder.anchor_left = 0.45 if screen in ["lobby", "menu", "join"] else 0.0
	_holder.offset_left = 0
	_holder.offset_right = 0
	_holder.offset_top = 122 if screen == "play" else 60
	_holder.offset_bottom = _holder.offset_top + 108
	_intro.visible = screen == "play"

func notify(kind: String, title: String, text := "") -> void:
	var col: Color = UI.NOTE_COLORS.get(kind, UI.INK)
	var p := Flat.pane(14, 14, 10, Color(Flat.GLASS, 0.72))
	p.custom_minimum_size.x = 360
	var h := Flat.row(12)
	p.add_child(h)
	h.add_child(HudIcon.make(kind, 34, ui.bold_font))
	var v := Flat.col(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	var t := ui._label(title, 19, ui.bold_font, col.lightened(0.12))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 280
	v.add_child(t)
	if text != "":
		var b := ui._label(text, 16, ui.body_font, Color(0.86, 0.85, 0.79))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.x = 280
		v.add_child(b)
	_box.add_child(p)
	p.position = Vector2(70, 0)
	p.modulate.a = 0.0
	_notes.push_front({"p": p, "t": 0.0, "new": true})
	while _notes.size() > 3:
		var old: Dictionary = _notes.pop_back()
		(old.p as Control).queue_free()

func _step_notes(dt: float) -> void:
	var y := 0.0
	for n in _notes.duplicate():
		var p: Control = n.p
		if not is_instance_valid(p):
			_notes.erase(n)
			continue
		n.t += dt
		p.reset_size()
		if n.new:
			n.new = false
			p.position.y = y
		p.position.y = lerpf(p.position.y, y, 1.0 - exp(-12.0 * dt))
		p.position.x = lerpf(p.position.x, 0.0, 1.0 - exp(-14.0 * dt))
		var out := clampf((float(n.t) - 4.5) / 0.5, 0.0, 1.0)
		p.modulate.a = minf(1.0, float(n.t) / 0.2) * (1.0 - out)
		if out >= 1.0:
			p.queue_free()
			_notes.erase(n)
			continue
		y += p.size.y + 8.0

func banner(kind: String, title: String, sub: String) -> void:
	_queue.append([kind, title, sub])
	if not _busy:
		_next()

func _next() -> void:
	if _queue.is_empty() or not is_inside_tree():
		_busy = false
		return
	_busy = true
	var b: Array = _queue.pop_front()
	_icon.set_kind(b[0])
	_title.text = b[1]
	_sub.text = b[2]
	_sub.visible = String(b[2]) != ""
	_title.add_theme_color_override("font_color", UI.NOTE_COLORS.get(b[0], UI.GOLD))
	_banner.scale = Vector2(0.86, 0.86)
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.18)
	tw.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.6)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.4)
	tw.tween_callback(_next)

func show_intro(title: String, sub: String) -> void:
	_intro_title.text = title
	_intro_sub.text = sub
	var tw := create_tween()
	_intro.modulate.a = 0.0
	tw.tween_property(_intro, "modulate:a", 1.0, 0.6)
	tw.tween_interval(2.4)
	tw.tween_property(_intro, "modulate:a", 0.0, 0.8)

func _process(dt: float) -> void:
	_step_notes(dt)
	if _banner.modulate.a > 0.0:
		_banner.pivot_offset = _banner.size * 0.5
