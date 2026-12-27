class_name News
extends Control
## Big news along the top, the night's name at its start, and a line at the bottom for the rest.
## These are seen on every screen where something can happen: out picking, on foot at home and over
## the team's book. Nothing pops up in the corners.

var ui: UI
var _line: PanelContainer
var _words: Label
var _line_t := 0.0
var hushed := false                  # we are talking with somebody: the bottom is for that (talk_box.gd)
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
	_holder = CenterContainer.new()
	_holder.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_holder.offset_top = 122
	_holder.offset_bottom = 180
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	_banner = Flat.pane(12, 16, 7, Color(Flat.GLASS, 0.78))
	_holder.add_child(_banner)
	var h := Flat.row(11)
	_banner.add_child(h)
	_icon = HudIcon.make("star", 28, ui.title_font)
	h.add_child(_icon)
	var v := Flat.col(0)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	_title = ui._label("", 20, ui.title_font, UI.GOLD)
	v.add_child(_title)
	_sub = ui._label("", 15, ui.bold_font)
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
	_line = Flat.pane(12, 20, 9)
	_line.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_line.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_line.offset_top = -92
	_line.offset_bottom = -92
	_line.modulate.a = 0.0
	add_child(_line)
	_words = ui._label("", 19, ui.bold_font)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.add_child(_words)

## Where the news goes on this screen: beside the book in the lobby, in the middle elsewhere.
func place(screen: String) -> void:
	visible = screen in ["play", "roam", "lobby", "menu", "join", "end", "pause"]
	_holder.anchor_left = 0.45 if screen in ["lobby", "menu", "join"] else 0.0
	_holder.offset_left = 0
	_holder.offset_right = 0
	_holder.offset_top = 122 if screen == "play" else 60
	_holder.offset_bottom = _holder.offset_top + 58
	_intro.visible = screen == "play"
	_line.offset_left = 0
	_line.offset_right = 0
	_line.anchor_left = 0.5
	_line.anchor_right = 0.5
	if screen == "play":
		_line_t = 0.0

## A line at the bottom, for a few seconds; the next one takes its place.
func tell(text: String, secs := 5.0) -> void:
	_words.text = text
	_words.autowrap_mode = TextServer.AUTOWRAP_OFF
	_words.custom_minimum_size.x = 0
	var w := ui.bold_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	if w > 860.0:
		_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_words.custom_minimum_size.x = minf(860.0, w * 0.58)
	_line.reset_size()
	_line_t = secs

func _step_line(dt: float) -> void:
	_line_t = maxf(0.0, _line_t - dt)
	_line.modulate.a = move_toward(_line.modulate.a, 1.0 if _line_t > 0.0 else 0.0, dt * 5.0)
	_line.visible = _line.modulate.a > 0.0 and not hushed
	_line.offset_top = _line.offset_bottom - _line.get_combined_minimum_size().y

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
	_step_line(dt)
	if _banner.modulate.a > 0.0:
		_banner.pivot_offset = _banner.size * 0.5
