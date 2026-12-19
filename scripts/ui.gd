class_name UI
extends CanvasLayer
## Every screen: main menu, HUD, pause, settings and the end-of-day shop.

signal new_game
signal continue_game
signal next_day
signal resume
signal main_menu
signal quit_game

const GREEN := Color(0.06, 0.14, 0.11, 0.93)
const INK := Color(0.96, 0.97, 0.95)
const MUTED := Color(0.72, 0.8, 0.75)
const ACCENT := Color(0.9, 0.22, 0.27)
const GOLD := Color(1.0, 0.82, 0.4)

const NOTE_COLORS := {
	"ok": Color(0.36, 0.88, 0.5), "warn": Color(1.0, 0.72, 0.25), "info": Color(0.45, 0.7, 1.0),
	"danger": Color(1.0, 0.4, 0.42), "star": Color(1.0, 0.82, 0.4), "trophy": Color(1.0, 0.82, 0.4),
	"gift": Color(1.0, 0.5, 0.45), "cat": Color(0.8, 0.82, 0.92),
}
const UPGRADE_ICONS := {"cap": "sled", "boot": "boot", "glove": "glove", "chip": "chip", "lamp": "lamp", "kid": "kid"}

var cam: Camera3D
var main_ref: Node
var screen := "menu"
var _prev_screen := "menu"
var root: Control
var theme_res: Theme
var title_font: FontVariation
var body_font: FontVariation
var bold_font: FontVariation
var caps_font: FontVariation

var hud: Control
var day_lbl: Label
var money_lbl: Label
var trees_lbl: Label
var time_bar: ProgressBar
var clock_icon: HudIcon
var day_pill: PanelContainer
var goal_card: PanelContainer
var goal_icon: HudIcon
var goal_lbl: Label
var goal_bar: ProgressBar
var goal_count: Label
var goal_reward: Label
var lvl_badge: HudIcon
var lvl_name: Label
var lvl_bar: ProgressBar
var lvl_xp: Label
var minimap: MiniMap
var map_caption: Label
var notes_layer: Control
var _notes: Array = []
var banner_holder: CenterContainer
var banner_box: PanelContainer
var banner_icon: HudIcon
var banner_title: Label
var banner_sub: Label
var _banner_queue: Array = []
var _banner_busy := false
var _goal := {}
var _low_time := false
var hint_lbl: Label
var prompt_lbl: Label
var ring: Ring
var cross: Panel
var toast_lbl: Label
var intro_box: VBoxContainer
var intro_title: Label
var intro_sub: Label
var popups_layer: Control
var _popups: Array = []
var fade: ColorRect

var menu_box: Control
var pause_box: Control
var settings_box: Control
var shop_box: Control
var shop_title: Label
var shop_sum: Label
var shop_cash: Label
var shop_list: VBoxContainer
var shop_next: Button
var _continue_btn: Button
var _new_btn: Button
var _confirm_new := false

class Ring extends Control:
	var value := 0.0
	func _draw() -> void:
		if value <= 0.0:
			return
		var c := size / 2
		draw_arc(c, 26, 0, TAU, 48, Color(0, 0, 0, 0.35), 7, true)
		draw_arc(c, 26, -PI / 2, -PI / 2 + TAU * clampf(value, 0, 1), 48, Color(1.0, 0.82, 0.4), 7, true)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_fonts()
	_build()
	Game.money_changed.connect(func(_v): _refresh_hud_money())
	Game.xp_changed.connect(_refresh_level)

func _fonts() -> void:
	var tag_w := TextServerManager.get_primary_interface().name_to_tag("wght")
	var fredoka: FontFile = load("res://assets/fonts/Fredoka.ttf")
	var nunito: FontFile = load("res://assets/fonts/Nunito.ttf")
	title_font = FontVariation.new()
	title_font.base_font = fredoka
	title_font.variation_opentype = {tag_w: 600}
	body_font = FontVariation.new()
	body_font.base_font = nunito
	body_font.variation_opentype = {tag_w: 500}
	bold_font = FontVariation.new()
	bold_font.base_font = nunito
	bold_font.variation_opentype = {tag_w: 800}
	caps_font = FontVariation.new()
	caps_font.base_font = nunito
	caps_font.variation_opentype = {tag_w: 900}
	caps_font.spacing_glyph = 2
	theme_res = Theme.new()
	theme_res.default_font = body_font
	theme_res.default_font_size = 24
	theme_res.set_color("font_color", "Label", INK)
	theme_res.set_color("font_color", "Button", INK)
	theme_res.set_color("font_hover_color", "Button", Color.WHITE)
	theme_res.set_color("font_pressed_color", "Button", Color.WHITE)
	theme_res.set_color("font_focus_color", "Button", Color.WHITE)
	theme_res.set_color("font_disabled_color", "Button", Color(0.6, 0.66, 0.63))
	theme_res.set_font("font", "Button", bold_font)
	theme_res.set_font_size("font_size", "Button", 24)
	theme_res.set_stylebox("normal", "Button", _sb(Color(1, 1, 1, 0.08), 12))
	theme_res.set_stylebox("hover", "Button", _sb(Color(1, 1, 1, 0.16), 12))
	theme_res.set_stylebox("pressed", "Button", _sb(Color(1, 1, 1, 0.22), 12))
	theme_res.set_stylebox("disabled", "Button", _sb(Color(1, 1, 1, 0.04), 12))
	var focus := _sb(Color(0, 0, 0, 0), 12)
	focus.border_color = GOLD
	focus.set_border_width_all(3)
	focus.draw_center = false
	theme_res.set_stylebox("focus", "Button", focus)
	theme_res.set_stylebox("panel", "PanelContainer", _sb(GREEN, 18, 28))
	theme_res.set_color("font_color", "CheckButton", INK)
	theme_res.set_color("font_color", "OptionButton", INK)
	theme_res.set_stylebox("normal", "OptionButton", _sb(Color(1, 1, 1, 0.08), 12))
	theme_res.set_stylebox("hover", "OptionButton", _sb(Color(1, 1, 1, 0.16), 12))
	theme_res.set_stylebox("focus", "OptionButton", focus)
	var slider := _sb(Color(1, 1, 1, 0.15), 6)
	slider.content_margin_top = 4
	slider.content_margin_bottom = 4
	theme_res.set_stylebox("slider", "HSlider", slider)
	theme_res.set_stylebox("grabber_area", "HSlider", _sb(ACCENT, 6, 0, 4))
	theme_res.set_stylebox("grabber_area_highlight", "HSlider", _sb(ACCENT.lightened(0.15), 6, 0, 4))

func _sb(c: Color, r := 12, pad := 14, vpad := -1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6 if vpad < 0 else vpad
	s.content_margin_bottom = pad * 0.6 if vpad < 0 else vpad
	return s

func _label(text: String, size := 24, font: Font = null, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if font:
		l.add_theme_font_override("font", font)
	l.add_theme_color_override("font_color", color)
	return l

func _button(text: String, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 60)
	if primary:
		b.add_theme_stylebox_override("normal", _sb(ACCENT, 12))
		b.add_theme_stylebox_override("hover", _sb(ACCENT.lightened(0.12), 12))
		b.add_theme_stylebox_override("pressed", _sb(ACCENT.darkened(0.15), 12))
	b.pressed.connect(func(): Game.play("click", -8.0))
	return b

func _pill(text: String, icon := "") -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.12, 0.09, 0.82), 999, 18))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var ic: HudIcon = null
	if icon != "":
		ic = HudIcon.make(icon, 28, bold_font)
		h.add_child(ic)
	var l := _label(text, 24, bold_font)
	h.add_child(l)
	return [p, l, ic]

func _card(accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := _sb(Color(0.04, 0.11, 0.08, 0.84), 16, 16)
	sb.border_width_left = 5
	sb.border_color = accent
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _bar(fill: Color, h := 10) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("background", _sb(Color(1, 1, 1, 0.1), 6, 0, 0))
	b.add_theme_stylebox_override("fill", _sb(fill, 6, 0, 0))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

# --- construction -------------------------------------------------------------------

func _build() -> void:
	root = Control.new()
	root.theme = theme_res
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_hud()
	_build_menu()
	_build_pause()
	_build_settings()
	_build_shop()
	fade = ColorRect.new()
	fade.color = Color(0.01, 0.02, 0.03, 0.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	show_screen(screen)

func rebuild() -> void:
	for c in get_children():
		c.queue_free()
	_popups.clear()
	_notes.clear()
	_banner_queue.clear()
	_banner_busy = false
	_low_time = false
	await get_tree().process_frame
	_build()

func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	popups_layer = Control.new()
	popups_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	popups_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(popups_layer)
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 28
	top.offset_right = -28
	top.offset_top = 24
	top.add_theme_constant_override("separation", 14)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(top)
	var d := _pill(Game.day_name(Game.day), "clock")
	day_pill = d[0]
	day_lbl = d[1]
	clock_icon = d[2]
	clock_icon.value = 16.0
	top.add_child(d[0])
	time_bar = ProgressBar.new()
	time_bar.show_percentage = false
	time_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	time_bar.custom_minimum_size = Vector2(200, 14)
	time_bar.add_theme_stylebox_override("background", _sb(Color(0.05, 0.12, 0.09, 0.7), 8, 0, 0))
	time_bar.add_theme_stylebox_override("fill", _sb(Color(1.0, 0.74, 0.32), 8, 0, 0))
	time_bar.max_value = 1.0
	time_bar.value = 1.0
	top.add_child(time_bar)
	var m := _pill(Game.fmt_money(Game.money), "coin")
	money_lbl = m[1]
	top.add_child(m[0])
	var t := _pill("", "tree")
	trees_lbl = t[1]
	top.add_child(t[0])
	_build_cards()
	_build_map()
	hint_lbl = _label("", 24, bold_font)
	hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint_lbl.offset_left = 30
	hint_lbl.offset_top = -64
	hint_lbl.offset_bottom = -26
	hint_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	hint_lbl.add_theme_constant_override("shadow_offset_y", 2)
	hint_lbl.add_theme_constant_override("shadow_outline_size", 6)
	hud.add_child(hint_lbl)
	cross = Panel.new()
	var cs := _sb(Color(1, 1, 1, 0.85), 4, 0, 0)
	cross.add_theme_stylebox_override("panel", cs)
	cross.size = Vector2(7, 7)
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.position -= Vector2(3.5, 3.5)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(cross)
	ring = Ring.new()
	ring.size = Vector2(70, 70)
	ring.set_anchors_preset(Control.PRESET_CENTER)
	ring.position -= Vector2(35, 35)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(ring)
	prompt_lbl = _label("", 24, bold_font)
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_lbl.set_anchors_preset(Control.PRESET_CENTER)
	prompt_lbl.offset_left = -400
	prompt_lbl.offset_right = 400
	prompt_lbl.offset_top = 44
	prompt_lbl.offset_bottom = 84
	prompt_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.04))
	prompt_lbl.add_theme_constant_override("outline_size", 8)
	hud.add_child(prompt_lbl)
	toast_lbl = _label("", 34, title_font, GOLD)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_lbl.offset_left = -600
	toast_lbl.offset_right = 600
	toast_lbl.offset_top = 110
	toast_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.04))
	toast_lbl.add_theme_constant_override("outline_size", 10)
	toast_lbl.modulate.a = 0.0
	hud.add_child(toast_lbl)
	intro_box = VBoxContainer.new()
	intro_box.set_anchors_preset(Control.PRESET_CENTER)
	intro_box.offset_left = -600
	intro_box.offset_right = 600
	intro_box.offset_top = -170
	intro_box.alignment = BoxContainer.ALIGNMENT_CENTER
	intro_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_title = _label("", 96, title_font)
	intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_title.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.04, 0.8))
	intro_title.add_theme_constant_override("outline_size", 16)
	intro_sub = _label("", 30, bold_font)
	intro_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_sub.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.04, 0.8))
	intro_sub.add_theme_constant_override("outline_size", 10)
	intro_box.add_child(intro_title)
	intro_box.add_child(intro_sub)
	intro_box.modulate.a = 0.0
	hud.add_child(intro_box)
	_build_banner()

## Left column: the daily job and the player's rank.
func _build_cards() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_TOP_LEFT)
	col.position = Vector2(28, 92)
	col.custom_minimum_size.x = 400
	col.add_theme_constant_override("separation", 12)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(col)
	goal_card = _card(GOLD)
	col.add_child(goal_card)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 4)
	goal_card.add_child(gv)
	var gh := HBoxContainer.new()
	gh.add_theme_constant_override("separation", 10)
	goal_icon = HudIcon.make("target", 26)
	gh.add_child(goal_icon)
	gh.add_child(_label(Game.t("goal_title"), 16, caps_font, GOLD))
	gv.add_child(gh)
	goal_lbl = _label("", 24, bold_font)
	goal_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_lbl.custom_minimum_size.x = 360
	gv.add_child(goal_lbl)
	var gr := HBoxContainer.new()
	gr.add_theme_constant_override("separation", 12)
	goal_bar = _bar(GOLD, 12)
	gr.add_child(goal_bar)
	goal_count = _label("", 18, bold_font, INK)
	gr.add_child(goal_count)
	gv.add_child(gr)
	goal_reward = _label("", 18, body_font, MUTED)
	gv.add_child(goal_reward)
	var lc := _card(Color(0.45, 0.7, 1.0))
	col.add_child(lc)
	var lh := HBoxContainer.new()
	lh.add_theme_constant_override("separation", 14)
	lc.add_child(lh)
	lvl_badge = HudIcon.make("badge", 52, title_font)
	lh.add_child(lvl_badge)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 3)
	lh.add_child(lv)
	lvl_name = _label("", 22, bold_font)
	lv.add_child(lvl_name)
	lvl_bar = _bar(Color(0.45, 0.7, 1.0), 8)
	lv.add_child(lvl_bar)
	lvl_xp = _label("", 16, body_font, MUTED)
	lv.add_child(lvl_xp)
	_refresh_level()
	if not _goal.is_empty():
		set_goal(_goal)

## Right column: the minimap, how many trees are left, and the notification feed.
func _build_map() -> void:
	minimap = MiniMap.new()
	minimap.main = main_ref
	minimap.font = bold_font
	minimap.north = "É" if Game.settings.lang == "hu" else "N"
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -28 - 340
	minimap.offset_right = -28
	minimap.offset_top = 92
	minimap.offset_bottom = 92 + 246
	hud.add_child(minimap)
	map_caption = _label("", 18, bold_font, INK)
	map_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	map_caption.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	map_caption.offset_left = -28 - 340
	map_caption.offset_right = -32
	map_caption.offset_top = 92 + 250
	map_caption.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	map_caption.add_theme_constant_override("shadow_outline_size", 6)
	hud.add_child(map_caption)
	notes_layer = Control.new()
	notes_layer.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	notes_layer.offset_left = -28 - 380
	notes_layer.offset_right = -28
	notes_layer.offset_top = 92 + 290
	notes_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(notes_layer)

func _build_banner() -> void:
	banner_holder = CenterContainer.new()
	banner_holder.set_anchors_preset(Control.PRESET_TOP_WIDE)
	banner_holder.offset_top = 150
	banner_holder.offset_bottom = 330
	banner_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(banner_holder)
	banner_box = PanelContainer.new()
	var sb := _sb(Color(0.04, 0.11, 0.08, 0.95), 20, 30, 18)
	sb.border_color = GOLD
	sb.set_border_width_all(3)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 22
	banner_box.add_theme_stylebox_override("panel", sb)
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_holder.add_child(banner_box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	banner_box.add_child(h)
	banner_icon = HudIcon.make("star", 72)
	h.add_child(banner_icon)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	banner_title = _label("", 52, title_font, GOLD)
	v.add_child(banner_title)
	banner_sub = _label("", 24, bold_font, INK)
	v.add_child(banner_sub)
	banner_box.modulate.a = 0.0

func _side_panel() -> Array:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(holder)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 760
	shade.color = Color(0.02, 0.06, 0.05, 0.0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.07, 0.05, 0.92))
	g.set_color(1, Color(0.02, 0.07, 0.05, 0.0))
	gt.gradient = g
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	tr.offset_right = 900
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(tr)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	v.offset_left = 90
	v.offset_right = 760
	v.offset_top = 0
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 16)
	holder.add_child(v)
	return [holder, v]

func _build_menu() -> void:
	var sp := _side_panel()
	menu_box = sp[0]
	var v: VBoxContainer = sp[1]
	var t := _label(Game.t("title"), 92, title_font)
	v.add_child(t)
	var s := _label(Game.t("subtitle"), 26, body_font, MUTED)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.custom_minimum_size.x = 560
	v.add_child(s)
	var gap := Control.new()
	gap.custom_minimum_size.y = 24
	v.add_child(gap)
	_continue_btn = _button(Game.t("continue") + "  ·  " + Game.day_name(Game.day), true)
	_continue_btn.pressed.connect(func(): continue_game.emit())
	v.add_child(_continue_btn)
	_new_btn = _button(Game.t("new_game"), not Game.has_save())
	_new_btn.pressed.connect(_on_new)
	v.add_child(_new_btn)
	var sb := _button(Game.t("settings"))
	sb.pressed.connect(func(): _open_settings("menu"))
	v.add_child(sb)
	var q := _button(Game.t("quit"))
	q.pressed.connect(func(): quit_game.emit())
	v.add_child(q)
	for b in [_continue_btn, _new_btn, sb, q]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var c := _label(Game.t("controls"), 18, body_font, MUTED)
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.custom_minimum_size.x = 560
	v.add_child(gap.duplicate())
	v.add_child(c)

func _on_new() -> void:
	if Game.has_save() and not _confirm_new:
		_confirm_new = true
		_new_btn.text = Game.t("new_confirm")
		get_tree().create_timer(3.0).timeout.connect(func():
			_confirm_new = false
			if is_instance_valid(_new_btn):
				_new_btn.text = Game.t("new_game"))
		return
	_confirm_new = false
	new_game.emit()

func _build_pause() -> void:
	var sp := _side_panel()
	pause_box = sp[0]
	var v: VBoxContainer = sp[1]
	v.add_child(_label(Game.t("paused"), 80, title_font))
	var r := _button(Game.t("resume"), true)
	r.pressed.connect(func(): resume.emit())
	v.add_child(r)
	var s := _button(Game.t("settings"))
	s.pressed.connect(func(): _open_settings("pause"))
	v.add_child(s)
	var m := _button(Game.t("main_menu"))
	m.pressed.connect(func(): main_menu.emit())
	v.add_child(m)
	for b in [r, s, m]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func _build_settings() -> void:
	var sp := _side_panel()
	settings_box = sp[0]
	var v: VBoxContainer = sp[1]
	v.add_child(_label(Game.t("settings"), 80, title_font))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 18)
	v.add_child(grid)
	grid.add_child(_label(Game.t("language"), 24))
	var lang := OptionButton.new()
	lang.add_item("Magyar")
	lang.add_item("English")
	lang.selected = 1 if Game.settings.lang == "en" else 0
	lang.custom_minimum_size = Vector2(260, 52)
	lang.item_selected.connect(func(i):
		Game.settings.lang = "en" if i == 1 else "hu"
		Game.save_settings()
		Game.apply_settings()
		rebuild())
	grid.add_child(lang)
	grid.add_child(_label(Game.t("sensitivity"), 24))
	var sens := HSlider.new()
	sens.min_value = 0.2
	sens.max_value = 2.5
	sens.step = 0.05
	sens.value = float(Game.settings.sens)
	sens.custom_minimum_size = Vector2(260, 40)
	sens.value_changed.connect(func(x):
		Game.settings.sens = x
		Game.save_settings())
	grid.add_child(sens)
	grid.add_child(_label(Game.t("volume"), 24))
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.01
	vol.value = float(Game.settings.volume)
	vol.custom_minimum_size = Vector2(260, 40)
	vol.value_changed.connect(func(x):
		Game.settings.volume = x
		Game.save_settings()
		Game.apply_settings())
	grid.add_child(vol)
	grid.add_child(_label(Game.t("music"), 24))
	var mus := HSlider.new()
	mus.min_value = 0.0
	mus.max_value = 1.0
	mus.step = 0.01
	mus.value = float(Game.settings.music)
	mus.custom_minimum_size = Vector2(260, 40)
	mus.value_changed.connect(func(x):
		Game.settings.music = x
		Game.save_settings()
		Game.apply_settings())
	grid.add_child(mus)
	grid.add_child(_label(Game.t("fullscreen"), 24))
	var fs := CheckButton.new()
	fs.button_pressed = bool(Game.settings.fullscreen)
	fs.toggled.connect(func(on):
		Game.settings.fullscreen = on
		Game.save_settings()
		Game.apply_settings())
	grid.add_child(fs)
	var back := _button(Game.t("back"), true)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(func(): show_screen(_prev_screen))
	v.add_child(back)

func _open_settings(from: String) -> void:
	_prev_screen = from
	show_screen("settings")

func _build_shop() -> void:
	shop_box = Control.new()
	shop_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shop_box)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.04, 0.03, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop_box.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop_box.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(860, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	shop_title = _label("", 60, title_font)
	v.add_child(shop_title)
	shop_sum = _label("", 24, body_font, MUTED)
	shop_sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_sum.custom_minimum_size.x = 800
	v.add_child(shop_sum)
	shop_cash = _label("", 30, bold_font, GOLD)
	v.add_child(shop_cash)
	shop_list = VBoxContainer.new()
	shop_list.add_theme_constant_override("separation", 6)
	v.add_child(shop_list)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	shop_next = _button("", true)
	shop_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_next.pressed.connect(func(): next_day.emit())
	row.add_child(shop_next)
	var mm := _button(Game.t("main_menu"))
	mm.custom_minimum_size.x = 220
	mm.pressed.connect(func(): main_menu.emit())
	row.add_child(mm)

func open_shop(finished_day: int, n: int, earned: int, goal_line := "") -> void:
	shop_title.text = Game.t("day_end") % Game.day_name(finished_day)
	var s := Game.t("summary") % [n, Game.fmt_money(earned), Game.total]
	if goal_line != "":
		s += "\n" + goal_line
	var l := Game.level()
	s += "\n" + Game.t("rank_line") % [Game.rank_name(l), l]
	if l > 1:
		s += " · " + Game.t("bonus") % int(round((Game.bonus_mult() - 1.0) * 100.0))
	if finished_day == 31:
		s += "\n" + Game.t("jan_over")
	shop_sum.text = s
	shop_next.text = Game.t("start_day") % Game.day_name(Game.day)
	_fill_shop()
	show_screen("shop")
	shop_next.grab_focus()

func _fill_shop() -> void:
	shop_cash.text = Game.t("cash") % Game.fmt_money(Game.money)
	for c in shop_list.get_children():
		c.queue_free()
	for u in Game.UPGRADES:
		var id: String = u.id
		var l: int = Game.lv[id]
		var cost := Game.upgrade_cost(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		row.add_child(HudIcon.make(UPGRADE_ICONS.get(id, "star"), 46))
		var bg := PanelContainer.new()
		bg.add_theme_stylebox_override("panel", _sb(Color(1, 1, 1, 0.05), 12, 16))
		bg.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		var name_row := HBoxContainer.new()
		name_row.add_child(_label(Game.upgrade_name(id), 26, bold_font))
		var lvl_txt := Game.t("maxed") if cost < 0 else (Game.t("level") % l if l > 0 else Game.t("not_yet"))
		var lvl := _label("   " + lvl_txt, 20, body_font, MUTED)
		name_row.add_child(lvl)
		info.add_child(name_row)
		info.add_child(_label(Game.t("maxed") if cost < 0 else Game.upgrade_desc(id), 20, body_font, MUTED))
		row.add_child(info)
		var b := _button(Game.t("owned") if cost < 0 else Game.fmt_money(cost), cost >= 0 and Game.money >= cost)
		b.custom_minimum_size = Vector2(190, 56)
		b.disabled = cost < 0 or Game.money < cost
		b.pressed.connect(func():
			if Game.buy(id):
				Game.play("coin", -4.0)
				_fill_shop()
				shop_next.grab_focus())
		row.add_child(b)
		shop_list.add_child(bg)

func show_screen(s: String) -> void:
	screen = s
	if hud == null:
		return
	hud.visible = s == "play"
	menu_box.visible = s == "menu"
	pause_box.visible = s == "pause"
	settings_box.visible = s == "settings"
	shop_box.visible = s == "shop"
	if s == "menu":
		_continue_btn.visible = Game.has_save()
		_continue_btn.text = Game.t("continue") + "  ·  " + Game.day_name(Game.day)
		(_continue_btn if Game.has_save() else _new_btn).grab_focus()
	elif s == "pause":
		(pause_box.find_children("*", "Button", true, false)[0] as Button).grab_focus()

# --- HUD updates -----------------------------------------------------------------------

func _refresh_hud_money() -> void:
	if money_lbl:
		money_lbl.text = Game.fmt_money(Game.money)

func update_hud(time_left: float, total_time: float, chain_n: int, cap: int, hint: String, prompt: String, progress: float, free_n := -1) -> void:
	if hud == null:
		return
	var hours := 16.0 + 4.0 * clampf(1.0 - time_left / total_time, 0.0, 1.0)
	day_lbl.text = "%s  ·  %02d:%02d" % [Game.day_name(Game.day), int(hours), int(fmod(hours, 1.0) * 60.0)]
	clock_icon.value = hours
	clock_icon.queue_redraw()
	var low := time_left < 30.0
	if low != _low_time:
		_low_time = low
		time_bar.add_theme_stylebox_override("fill", _sb(ACCENT if low else Color(1.0, 0.74, 0.32), 8, 0, 0))
	day_lbl.add_theme_color_override("font_color", ACCENT.lightened(0.25) if low and fmod(time_left, 1.0) > 0.5 else INK)
	time_bar.value = time_left / total_time
	if free_n >= 0:
		map_caption.text = Game.t("map_trees") % free_n if free_n > 0 else Game.t("map_trees_none")
	trees_lbl.text = Game.t("trees") % [chain_n, cap]
	hint_lbl.text = hint
	prompt_lbl.text = prompt
	ring.value = progress
	ring.queue_redraw()

func set_goal(g: Dictionary) -> void:
	_goal = g
	if goal_lbl == null or g.is_empty():
		return
	goal_lbl.text = Game.goal_text(g)
	goal_reward.text = Game.t("goal_reward") % Game.fmt_money(g.reward)
	goal_icon.set_kind("target")
	goal_bar.add_theme_stylebox_override("fill", _sb(GOLD, 6, 0, 0))
	update_goal(0, false, false)

func update_goal(progress: float, done: bool, failed: bool) -> void:
	if goal_bar == null or _goal.is_empty():
		return
	var tgt := float(_goal.target)
	goal_bar.value = clampf(progress / tgt, 0.0, 1.0)
	if done:
		goal_count.text = Game.t("goal_done")
		goal_count.add_theme_color_override("font_color", NOTE_COLORS.ok)
		if goal_icon.kind != "check":
			goal_icon.set_kind("check")
			goal_bar.add_theme_stylebox_override("fill", _sb(NOTE_COLORS.ok, 6, 0, 0))
	elif failed:
		goal_count.text = Game.t("goal_failed")
		goal_count.add_theme_color_override("font_color", MUTED)
		goal_icon.set_kind("failed")
	else:
		goal_count.add_theme_color_override("font_color", INK)
		if _goal.kind == "orn":
			goal_count.text = "%d%%" % int(clampf(progress / tgt, 0.0, 1.0) * 100.0)
		else:
			goal_count.text = "%d / %d" % [int(progress), int(tgt)]

func _refresh_level() -> void:
	if lvl_badge == null or not is_instance_valid(lvl_badge):
		return
	var info := Game.level_info()
	lvl_badge.value = info[0]
	lvl_badge.queue_redraw()
	lvl_name.text = Game.rank_name(info[0])
	lvl_bar.value = float(info[1]) / float(info[2])
	var txt: String = Game.t("xp") % [info[1], info[2]]
	if info[0] > 1:
		txt += "  ·  " + Game.t("bonus") % int(round((Game.bonus_mult() - 1.0) * 100.0))
	lvl_xp.text = txt

## Side notification: kind is ok, warn, info, danger, star, trophy, gift or cat.
func notify(kind: String, title: String, text := "") -> void:
	if notes_layer == null:
		return
	var col: Color = NOTE_COLORS.get(kind, INK)
	var p := PanelContainer.new()
	var sb := _sb(Color(0.04, 0.1, 0.08, 0.9), 14, 14)
	sb.border_width_left = 6
	sb.border_color = col
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size.x = 380
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	h.add_child(HudIcon.make(kind, 38, bold_font))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(_label(title, 22, bold_font, col))
	if text != "":
		var b := _label(text, 18, body_font, MUTED)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.x = 290
		v.add_child(b)
	notes_layer.add_child(p)
	p.position = Vector2(90, 0)
	p.modulate.a = 0.0
	_notes.push_front({"p": p, "t": 0.0})
	while _notes.size() > 4:
		var old: Dictionary = _notes.pop_back()
		(old.p as Control).queue_free()

func _update_notes(dt: float) -> void:
	var y := 0.0
	for n in _notes.duplicate():
		var p: Control = n.p
		if not is_instance_valid(p):
			_notes.erase(n)
			continue
		n.t += dt
		var h := p.get_combined_minimum_size().y
		if n.t <= dt:
			p.position.y = y
		p.position.y = lerpf(p.position.y, y, minf(1.0, dt * 12.0))
		p.position.x = lerpf(p.position.x, 0.0, minf(1.0, dt * 14.0))
		var fade_out := clampf((n.t - 4.2) / 0.5, 0.0, 1.0)
		p.modulate.a = minf(1.0, n.t / 0.2) * (1.0 - fade_out)
		if fade_out >= 1.0:
			p.queue_free()
			_notes.erase(n)
			continue
		y += h + 10.0

## Big centred announcement (level up, job done). Queued so two never overlap.
func banner(kind: String, title: String, sub: String) -> void:
	_banner_queue.append([kind, title, sub])
	if not _banner_busy:
		_next_banner()

func _next_banner() -> void:
	if _banner_queue.is_empty() or banner_box == null or not is_instance_valid(banner_box):
		_banner_busy = false
		return
	_banner_busy = true
	var b: Array = _banner_queue.pop_front()
	banner_icon.set_kind(b[0])
	banner_title.text = b[1]
	banner_sub.text = b[2]
	var col: Color = NOTE_COLORS.get(b[0], GOLD)
	banner_title.add_theme_color_override("font_color", col)
	(banner_box.get_theme_stylebox("panel") as StyleBoxFlat).border_color = col
	banner_box.scale = Vector2(0.7, 0.7)
	var tw := create_tween()
	tw.tween_property(banner_box, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(banner_box, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.3)
	tw.tween_property(banner_box, "modulate:a", 0.0, 0.45)
	tw.tween_callback(_next_banner)

func show_intro(title: String, sub: String) -> void:
	intro_title.text = title
	intro_sub.text = sub
	var tw := create_tween()
	intro_box.modulate.a = 0.0
	tw.tween_property(intro_box, "modulate:a", 1.0, 0.6)
	tw.tween_interval(1.8)
	tw.tween_property(intro_box, "modulate:a", 0.0, 0.8)

func toast(text: String) -> void:
	toast_lbl.text = text
	var tw := create_tween()
	toast_lbl.modulate.a = 1.0
	tw.tween_interval(2.0)
	tw.tween_property(toast_lbl, "modulate:a", 0.0, 0.6)

func fade_to(a: float, d := 0.4) -> Tween:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", a, d)
	return tw

func popup(world_pos: Vector3, text: String, color: Color) -> void:
	if popups_layer == null:
		return
	var l := _label(text, 30, bold_font, color)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.04))
	l.add_theme_constant_override("outline_size", 9)
	popups_layer.add_child(l)
	var recent := 0
	for p in _popups:
		if p.t < 0.3:
			recent += 1
	_popups.append({"l": l, "p": world_pos, "t": 0.0, "dy": recent * 34.0})

func _process(dt: float) -> void:
	_update_notes(dt)
	if banner_box and banner_box.modulate.a > 0.0:
		banner_box.pivot_offset = banner_box.size / 2
	for p in _popups.duplicate():
		p.t += dt
		var l: Label = p.l
		if not is_instance_valid(l):
			_popups.erase(p)
			continue
		if p.t > 1.3 or cam == null:
			l.queue_free()
			_popups.erase(p)
			continue
		var wp: Vector3 = p.p
		if cam.is_position_behind(wp):
			l.visible = false
			continue
		l.visible = true
		var sp := cam.unproject_position(wp)
		var vp := get_viewport().get_visible_rect().size
		var scale_f := root.size.x / vp.x if vp.x > 0 else 1.0
		l.position = sp * scale_f - Vector2(l.size.x / 2, p.dy + p.t * 60.0)
		l.modulate.a = clampf((1.3 - p.t) * 2.5, 0.0, 1.0)
