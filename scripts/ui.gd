class_name UI
extends CanvasLayer
## Every screen: main menu, joining, the team lobby, the character editor, settings, pause,
## the HUD out on the field, and the buyer's ticket with the gear shop after each night.

signal admin_given                    # the right code has been put into the address box (admin.gd)
signal solo
signal host_team
signal join_team(address: String)
signal go_home
signal start_night
signal invite
signal leave
signal resume
signal quit_game
signal next_night
signal buy(id: String)
signal look_changed
signal screen_changed(s: String)
signal go_base
signal base_view(v: String)
signal skip_tutorial

const PANEL := Color(0.075, 0.085, 0.08, 0.93)
const INK := Color(0.97, 0.95, 0.9)
const MUTED := Color(0.74, 0.73, 0.67)
const ACCENT := Color(0.9, 0.44, 0.12)
const GOLD := Color(1.0, 0.82, 0.4)
const OK := Color(0.45, 0.85, 0.45)
const BAD := Color(1.0, 0.42, 0.38)
const WORSE := Color(1.0, 0.72, 0.42)
const PAPER := Color(0.95, 0.92, 0.84)
const PAPER_INK := Color(0.16, 0.13, 0.11)
const PAPER_MUTED := Color(0.42, 0.37, 0.3)
const INK_BLUE := Color(0.13, 0.2, 0.45)      # grandpa's fountain pen
const INK_RED := Color(0.72, 0.16, 0.1)

const NOTE_COLORS := {
	"ok": Color(0.45, 0.85, 0.45), "warn": Color(1.0, 0.72, 0.25), "info": Color(0.5, 0.72, 1.0),
	"danger": Color(1.0, 0.42, 0.38), "star": Color(1.0, 0.82, 0.4), "trophy": Color(1.0, 0.82, 0.4),
	"snail": Color(0.95, 0.75, 0.5), "rain": Color(0.55, 0.75, 1.0), "people": Color(0.8, 0.85, 0.95),
	"coin": Color(1.0, 0.82, 0.4), "bucket": Color(1.0, 0.6, 0.3), "moon": Color(0.75, 0.8, 1.0),
	"hog": Color(0.85, 0.68, 0.48), "rake": Color(0.6, 0.85, 0.55), "deer": Color(0.95, 0.62, 0.38),
	"gold": Color(1.0, 0.80, 0.30), "map": Color(0.93, 0.83, 0.60), "stage": Color(1.0, 0.62, 0.36),
	"sh_eye": FX_COL, "sh_lure": FX_COL, "sh_feather": FX_COL, "sh_rain": FX_COL,
}
const FX_COL := Color(0.45, 0.9, 0.75)

var main_ref: Node
var voice: Voice                       # given by main: the microphone is tried out in the settings
var cam: Camera3D
var screen := "menu"
var _prev_screen := "menu"
var root: Control
var theme_res: Theme
var title_font: FontVariation
var body_font: FontVariation
var bold_font: FontVariation
var caps_font: FontVariation
var mono_font: FontVariation
var hand_font: FontVariation       # grandpa's hand: the body font leaning over
var _grain: ImageTexture           # paper grain, tiled over the notebook pages
var _menu_story: Label
var _story_queue: Array = []
var _story_open := false
var cards_held := false            # main holds the notebook cards while the bus is being built

# what is on the screen while we play: out picking, on foot at home, and the news over both
var hud: NightHud
var home: HomeHud
var news: News
var tut_mark: Control             # a pencil ring round the nearest snail while the first is found
var tut_mark_at := Vector3.INF
var _tut_skip_btn: Button
var _lobby_walk: HBoxContainer
var _lobby_walk_lbl: Label
var _on_foot := false
var fade: ColorRect
var _goal := {}

# screens
var menu_box: Control
var join_box: Control
var lobby_box: Control
var custom_box: Control
var settings_box: Control
var pause_box: Control
var end_box: Control
var _solo_btn: Button
var _new_btn: Button
var _confirm_new := false
var _ip_edit: LineEdit
var _join_status: Label
var _lobby_title: Label
var _lobby_info: Label
var _lobby_addr: VBoxContainer      # host: "address  [Copy]" rows (home network, internet)
var _lobby_list: VBoxContainer
var _lobby_start: Button
var _lobby_invite: Button
var _custom_rows: VBoxContainer
var _name_edit: LineEdit
var _ticket: VBoxContainer
var _ticket_title: Label
var _end_title: Label
var _end_sub: Label
var _shop_cash: Label
var _home_list: VBoxContainer           # on the ticket's screen: what is waiting at home
var _end_next: Button
var _end_base: Button
var _end_wait: Label
var _last_ticket := {}
var _base_tab := "team"
var _tab_btns := {}
var _tab_box: VBoxContainer
var _lobby_cash: Label
var _say_card: PanelContainer           # what the people at home say, beside the lobby's panel
var _say_name: Label
var _say_words: Label
var _say_left := 0.0
var _lobby_debt: VBoxContainer          # when the bailiff comes, or what he wants
var _loading: Control
var _loading_lbl: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	Game.breathe()
	_fonts()
	_build()
	Game.xp_changed.connect(func():
		if hud:
			hud.refresh_level()
			home._purse.refresh())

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
	mono_font = FontVariation.new()
	mono_font.base_font = nunito
	mono_font.variation_opentype = {tag_w: 700}
	mono_font.spacing_glyph = 1
	hand_font = FontVariation.new()
	hand_font.base_font = nunito
	hand_font.variation_opentype = {tag_w: 600}
	hand_font.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2.ZERO)
	hand_font.spacing_glyph = 0
	theme_res = Theme.new()
	theme_res.default_font = body_font
	theme_res.default_font_size = 24
	theme_res.set_color("font_color", "Label", INK)
	for t in ["Button", "OptionButton", "CheckButton"]:
		theme_res.set_color("font_color", t, INK)
		theme_res.set_color("font_hover_color", t, Color.WHITE)
		theme_res.set_color("font_pressed_color", t, Color.WHITE)
		theme_res.set_color("font_focus_color", t, Color.WHITE)
	theme_res.set_color("font_disabled_color", "Button", Color(0.55, 0.55, 0.5))
	theme_res.set_font("font", "Button", bold_font)
	theme_res.set_font_size("font_size", "Button", 24)
	var bs := _btn_styles(false)
	for k in bs:
		theme_res.set_stylebox(k, "Button", bs[k])
	var focus: StyleBoxFlat = bs.focus
	# panels are stitched oilcloth, like the cover of a field notebook
	theme_res.set_stylebox("panel", "PanelContainer", _stitched(PANEL, 28))
	for k in ["normal", "hover", "pressed", "disabled", "focus"]:
		theme_res.set_stylebox(k, "OptionButton", bs[k])
	theme_res.set_font("font", "OptionButton", bold_font)
	var pm := _stitched(Color(0.1, 0.11, 0.1, 0.98), 14, true)
	theme_res.set_stylebox("panel", "PopupMenu", pm)
	theme_res.set_stylebox("hover", "PopupMenu", _sb(Color(ACCENT, 0.85), 8, 10))
	theme_res.set_color("font_color", "PopupMenu", INK)
	theme_res.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	theme_res.set_font("font", "PopupMenu", bold_font)
	theme_res.set_font_size("font_size", "PopupMenu", 22)
	# typing goes on a cream label slip, in ink
	var slip := _sb(PAPER, 8, 16, 10)
	slip.border_width_bottom = 3
	slip.border_color = Color(0.68, 0.6, 0.46)
	theme_res.set_stylebox("normal", "LineEdit", slip)
	var slip_f: StyleBoxFlat = slip.duplicate()
	slip_f.border_color = ACCENT
	slip_f.border_width_bottom = 4
	theme_res.set_stylebox("focus", "LineEdit", slip_f)
	theme_res.set_color("font_color", "LineEdit", PAPER_INK)
	theme_res.set_color("font_placeholder_color", "LineEdit", Color(PAPER_MUTED, 0.75))
	theme_res.set_color("caret_color", "LineEdit", INK_BLUE)
	theme_res.set_color("selection_color", "LineEdit", Color(ACCENT, 0.35))
	theme_res.set_font("font", "LineEdit", bold_font)
	# tooltips are little paper tags
	var tip := _sb(PAPER, 6, 14, 8)
	tip.shadow_color = Color(0, 0, 0, 0.4)
	tip.shadow_size = 6
	tip.shadow_offset = Vector2(0, 3)
	theme_res.set_stylebox("panel", "TooltipPanel", tip)
	theme_res.set_color("font_color", "TooltipLabel", PAPER_INK)
	theme_res.set_font("font", "TooltipLabel", body_font)
	theme_res.set_font_size("font_size", "TooltipLabel", 19)
	# scroll bars: a thin cord with a cream bead
	for sbt in ["VScrollBar", "HScrollBar"]:
		var track := _sb(Color(1, 1, 1, 0.05), 6, 4, 4)
		theme_res.set_stylebox("scroll", sbt, track)
		theme_res.set_stylebox("grabber", sbt, _sb(Color(INK, 0.28), 6, 4, 4))
		theme_res.set_stylebox("grabber_highlight", sbt, _sb(Color(INK, 0.45), 6, 4, 4))
		theme_res.set_stylebox("grabber_pressed", sbt, _sb(Color(ACCENT, 0.8), 6, 4, 4))
	var slider := _sb(Color(0, 0, 0, 0.35), 6)
	slider.content_margin_top = 4
	slider.content_margin_bottom = 4
	slider.border_width_bottom = 1
	slider.border_color = Color(1, 1, 1, 0.1)
	theme_res.set_stylebox("slider", "HSlider", slider)
	theme_res.set_stylebox("grabber_area", "HSlider", _sb(ACCENT, 6, 0, 4))
	theme_res.set_stylebox("grabber_area_highlight", "HSlider", _sb(ACCENT.lightened(0.15), 6, 0, 4))
	theme_res.set_icon("grabber", "HSlider", _knob_tex(false))
	theme_res.set_icon("grabber_highlight", "HSlider", _knob_tex(true))
	# on/off switches: a pill in the accent colour with the knob to the right, grey with it left
	var on_tex := _toggle_tex(true)
	var off_tex := _toggle_tex(false)
	for k in ["checked", "checked_mirrored", "checked_disabled", "checked_disabled_mirrored"]:
		theme_res.set_icon(k, "CheckButton", on_tex)
	for k in ["unchecked", "unchecked_mirrored", "unchecked_disabled", "unchecked_disabled_mirrored"]:
		theme_res.set_icon(k, "CheckButton", off_tex)
	for k in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
		theme_res.set_stylebox(k, "CheckButton", StyleBoxEmpty.new())
	theme_res.set_stylebox("focus", "CheckButton", focus)

## A switch drawn at four times its size and scaled down, so its edges are smooth.
func _toggle_tex(on: bool) -> ImageTexture:
	var k := 4
	var w := 60 * k
	var h := 32 * k
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var track := ACCENT if on else Color(1, 1, 1, 0.22)
	var r := h * 0.5
	var knob_c := Vector2(w - r, r) if on else Vector2(r, r)
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var cx := clampf(p.x, r, w - r)
			var col := Color(0, 0, 0, 0)
			if p.distance_to(Vector2(cx, r)) <= r:
				col = track
			if p.distance_to(knob_c) <= r - 4.0 * k:
				col = Color(1, 1, 1) if on else Color(0.9, 0.9, 0.86)
			img.set_pixel(x, y, col)
	img.resize(60, 32, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)

## The settings screen keeps its first look (players liked it): flat translucent buttons and
## an orange tab, on the plain dark gradient.
func _classic_theme() -> Theme:
	var th := Theme.new()
	th.default_font = body_font
	th.default_font_size = 24
	th.set_color("font_color", "Label", INK)
	for t in ["Button", "OptionButton", "CheckButton"]:
		th.set_color("font_color", t, INK)
		th.set_color("font_hover_color", t, Color.WHITE)
		th.set_color("font_pressed_color", t, Color.WHITE)
		th.set_color("font_focus_color", t, Color.WHITE)
	th.set_color("font_disabled_color", "Button", Color(0.55, 0.55, 0.5))
	th.set_font("font", "Button", bold_font)
	th.set_font_size("font_size", "Button", 24)
	th.set_stylebox("normal", "Button", _sb(Color(1, 1, 1, 0.08), 10))
	th.set_stylebox("hover", "Button", _sb(Color(1, 1, 1, 0.16), 10))
	th.set_stylebox("pressed", "Button", _sb(Color(1, 1, 1, 0.22), 10))
	th.set_stylebox("disabled", "Button", _sb(Color(1, 1, 1, 0.04), 10))
	var focus := _sb(Color(0, 0, 0, 0), 10)
	focus.border_color = GOLD
	focus.set_border_width_all(3)
	focus.draw_center = false
	th.set_stylebox("focus", "Button", focus)
	th.set_stylebox("panel", "PanelContainer", _sb(PANEL, 16, 28))
	th.set_stylebox("normal", "OptionButton", _sb(Color(1, 1, 1, 0.08), 10))
	th.set_stylebox("hover", "OptionButton", _sb(Color(1, 1, 1, 0.16), 10))
	th.set_stylebox("focus", "OptionButton", focus)
	var slider := _sb(Color(1, 1, 1, 0.15), 6)
	slider.content_margin_top = 4
	slider.content_margin_bottom = 4
	th.set_stylebox("slider", "HSlider", slider)
	th.set_stylebox("grabber_area", "HSlider", _sb(ACCENT, 6, 0, 4))
	th.set_stylebox("grabber_area_highlight", "HSlider", _sb(ACCENT.lightened(0.15), 6, 0, 4))
	var on_tex := _toggle_tex(true)
	var off_tex := _toggle_tex(false)
	for k in ["checked", "checked_mirrored", "checked_disabled", "checked_disabled_mirrored"]:
		th.set_icon(k, "CheckButton", on_tex)
	for k in ["unchecked", "unchecked_mirrored", "unchecked_disabled", "unchecked_disabled_mirrored"]:
		th.set_icon(k, "CheckButton", off_tex)
	for k in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
		th.set_stylebox(k, "CheckButton", StyleBoxEmpty.new())
	th.set_stylebox("focus", "CheckButton", focus)
	return th

## Buttons are enamel plates on a dark cloth: a little lip under them that goes orange on hover,
## and they sink when pressed. Primary ones are orange enamel with a cream rim.
func _btn_styles(primary: bool, left_pad := 14) -> Dictionary:
	var out := {}
	var base := ACCENT if primary else Color(0.15, 0.16, 0.14, 0.96)
	var lip := ACCENT.darkened(0.55) if primary else Color(0.0, 0.0, 0.0, 0.55)
	var rim := Color(1.0, 0.9, 0.72, 0.5) if primary else Color(1, 1, 1, 0.09)
	for k in ["normal", "hover", "pressed", "disabled"]:
		var s := _sb(base, 10)
		s.content_margin_left = left_pad
		s.set_border_width_all(2 if primary else 1)
		s.border_color = rim
		s.shadow_size = 1
		s.shadow_offset = Vector2(0, 4)
		s.shadow_color = lip
		match k:
			"hover":
				s.bg_color = base.lightened(0.12) if primary else Color(0.21, 0.22, 0.19, 0.98)
				s.shadow_color = ACCENT.darkened(0.6) if primary else ACCENT.darkened(0.25)
				if not primary:
					s.border_color = Color(ACCENT, 0.55)
			"pressed":
				s.bg_color = base.darkened(0.12)
				s.shadow_offset = Vector2(0, 1)
				s.content_margin_top += 3
				s.content_margin_bottom -= 3
			"disabled":
				s.bg_color = Color(0.12, 0.12, 0.11, 0.7)
				s.border_color = Color(1, 1, 1, 0.05)
				s.shadow_color = Color(0, 0, 0, 0.25)
				s.shadow_offset = Vector2(0, 2)
		out[k] = s
	var focus := _sb(Color(0, 0, 0, 0), 12)
	focus.border_color = GOLD
	focus.set_border_width_all(3)
	focus.expand_margin_left = 3
	focus.expand_margin_right = 3
	focus.expand_margin_top = 3
	focus.expand_margin_bottom = 3
	focus.draw_center = false
	out["focus"] = focus
	return out

var _tex_cache := {}

## Oilcloth with a running stitch just inside the edge, drawn at three times the size and scaled
## down so the curves are clean, then nine-sliced with its edges tiled so the stitches keep step.
func _stitch_tex(bg: Color, small := false) -> ImageTexture:
	var key := "%s%s" % [bg, small]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var n1 := 64 if small else 96
	var rad := 12.0 if small else 16.0
	var inset := 5.0 if small else 7.0
	var period := 8.0 if small else 12.0
	var mid0 := n1 / 4.0
	var k := 3.0
	var n := int(n1 * k)
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var half := n * 0.5
	var stitch := Color(0.96, 0.9, 0.78, 0.26)
	var hole := Color(0, 0, 0, 0.3)
	for y in n:
		Game.breathe()
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := _rr_sdf(p, half, rad * k)
			if d > 0.5 * k:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var c := bg
			var edge_a := clampf(0.5 - d / k, 0.0, 1.0)
			# a darker hem and a faint light fold just inside it
			if d > -1.2 * k:
				c = c.darkened(0.35)
			elif d > -2.6 * k:
				c = c.lightened(0.05)
			# the stitches: dashes along the inset path, with a shadow of a hole at each end
			var ds := absf(_rr_sdf(p, half - inset * k, (rad - inset) * k))
			var along := 0.0
			var lo := rad * k
			var hi := n - rad * k
			if p.x >= lo and p.x <= hi:
				along = p.x / k - mid0
			elif p.y >= lo and p.y <= hi:
				along = p.y / k - mid0
			else:
				var cc := Vector2(clampf(p.x, lo, hi), clampf(p.y, lo, hi))
				along = (p - cc).angle() * (rad - inset)
			var ph := fposmod(along, period) / period
			if ds < 1.0 * k and ph < 0.55:
				var sa := clampf((1.0 * k - ds) / (0.5 * k), 0.0, 1.0)
				c = c.lerp(Color(stitch, 1.0), stitch.a * sa)
			elif ds < 1.3 * k and ph < 0.68:
				c = c.lerp(Color(hole, 1.0), hole.a * 0.5)
			c.a = bg.a * edge_a
			img.set_pixel(x, y, c)
	img.resize(n1, n1, Image.INTERPOLATE_LANCZOS)
	# a little weave in the cloth, added at full size so it doesn't blur away
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in n1:
		for x in n1:
			var c := img.get_pixel(x, y)
			if c.a > 0.01:
				var w := 0.012 * (1.0 if (x + y) % 3 == 0 else -0.4) + rng.randf_range(-0.012, 0.012)
				img.set_pixel(x, y, Color(c.r + w, c.g + w, c.b + w * 0.8, c.a))
	var t := ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t

func _rr_sdf(p: Vector2, half: float, r: float) -> float:
	var q := (p - Vector2(half, half)).abs() - Vector2(half - r, half - r)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r

func _stitched(bg: Color, pad := 28, small := false) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = _stitch_tex(bg, small)
	var m := 16.0 if small else 24.0
	s.texture_margin_left = m
	s.texture_margin_right = m
	s.texture_margin_top = m
	s.texture_margin_bottom = m
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.75
	s.content_margin_bottom = pad * 0.75
	return s

## The slider knob: a cream bead with an orange dot.
func _knob_tex(hot: bool) -> ImageTexture:
	var k := 4
	var n := 28 * k
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) * 0.5
	for y in n:
		Game.breathe()
		for x in n:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var col := Color(0, 0, 0, 0)
			if d < 12.5 * k:
				col = Color(0, 0, 0, 0.35)
			if d < 11.0 * k:
				col = Color(1.0, 0.96, 0.88) if hot else Color(0.93, 0.89, 0.8)
			if d < 4.5 * k:
				col = ACCENT
			img.set_pixel(x, y, col)
	img.resize(28, 28, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)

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
	Game.breathe()
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if font:
		l.add_theme_font_override("font", font)
	l.add_theme_color_override("font_color", color)
	return l

func _shadowed(l: Label) -> Label:
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.02, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	return l

func _button(text: String, primary := false, icon := "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(340, 58)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if primary or icon != "":
		var st := _btn_styles(primary, 64 if icon != "" else 14)
		for k in st:
			b.add_theme_stylebox_override(k, st[k])
	if primary:
		b.add_theme_color_override("font_color", Color(1.0, 0.98, 0.93))
		b.add_theme_color_override("font_outline_color", ACCENT.darkened(0.5))
		b.add_theme_constant_override("outline_size", 3)
	if icon != "":
		var ic := HudIcon.make(icon, 34, bold_font)
		ic.position = Vector2(16, 12)
		b.add_child(ic)
		# a small chevron at the right when it's the one you're on
		b.draw.connect(func():
			if b.is_hovered() or b.has_focus():
				var x := b.size.x - 26.0
				var y := b.size.y * 0.5 + (2.0 if b.button_pressed else 0.0)
				var col := Color(1, 1, 1, 0.9) if primary else ACCENT
				b.draw_polyline(PackedVector2Array([Vector2(x - 6, y - 9), Vector2(x + 3, y), Vector2(x - 6, y + 9)]), col, 3.5, true))
		b.mouse_entered.connect(b.queue_redraw)
		b.mouse_exited.connect(b.queue_redraw)
		b.focus_entered.connect(b.queue_redraw)
		b.focus_exited.connect(b.queue_redraw)
	b.pressed.connect(func(): Game.play("click", -8.0))
	return b

## Index tabs along the top of a notebook: the open one is the page colour with an orange
## band on top and sits on the page; the others are darker and set back.
func _tab_style(b: Button, on: bool) -> void:
	for k in ["normal", "hover", "pressed", "focus"]:
		var s := _sb(Color(0.14, 0.15, 0.13, 0.97) if on else Color(0.07, 0.08, 0.07, 0.75), 10, 12, 8)
		s.corner_radius_bottom_left = 0
		s.corner_radius_bottom_right = 0
		if on:
			s.border_width_top = 4
			s.border_color = ACCENT
		elif k == "hover":
			s.bg_color = Color(0.12, 0.13, 0.11, 0.9)
			s.border_width_top = 2
			s.border_color = Color(ACCENT, 0.5)
		if k == "focus":
			s.draw_center = false
			s.border_color = GOLD
			s.set_border_width_all(2)
		b.add_theme_stylebox_override(k, s)
	b.add_theme_color_override("font_color", INK if on else MUTED)
	b.add_theme_color_override("font_hover_color", Color.WHITE)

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

## Paper grain: soft blotches and fibres, mostly transparent, tiled over a page.
func _grain_tex() -> ImageTexture:
	if _grain:
		return _grain
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.06
	noise.fractal_octaves = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for y in n:
		for x in n:
			# tileable: sample the noise on a torus
			var a := TAU * x / n
			var b := TAU * y / n
			var v := noise.get_noise_3d(cos(a) * 20.0, sin(a) * 20.0 + cos(b) * 20.0, sin(b) * 20.0)
			var speck := 0.08 if rng.randf() < 0.012 else 0.0
			img.set_pixel(x, y, Color(0.35, 0.25, 0.12, clampf(0.05 + v * 0.1 + speck, 0.0, 0.25)))
	_grain = ImageTexture.create_from_image(img)
	return _grain

## A sheet out of grandpa's notebook: cream paper with grain, faint blue rules and a red margin,
## a strip of tape at the top. Returns [panel, vbox].
func _paper(pad := 26, ruled := true) -> Array:
	var p := PanelContainer.new()
	var sb := _sb(PAPER, 4, pad)
	sb.content_margin_left = pad + (34 if ruled else 0)
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 5)
	p.add_theme_stylebox_override("panel", sb)
	var grain := _grain_tex()
	p.draw.connect(func():
		var r := Rect2(Vector2.ZERO, p.size)
		p.draw_texture_rect(grain, r, true)
		if ruled:
			var y := 58.0
			while y < p.size.y - 10.0:
				p.draw_line(Vector2(8, y), Vector2(p.size.x - 8, y), Color(0.35, 0.5, 0.75, 0.16), 1.5)
				y += 31.0
			p.draw_line(Vector2(pad + 16, 0), Vector2(pad + 16, p.size.y), Color(0.8, 0.25, 0.2, 0.35), 2.0)
		# tape across the top
		p.draw_set_transform(Vector2(p.size.x * 0.5, 2), -0.035, Vector2.ONE)
		p.draw_rect(Rect2(-62, -14, 124, 30), Color(0.93, 0.88, 0.7, 0.7))
		p.draw_rect(Rect2(-62, -14, 124, 30), Color(0.6, 0.55, 0.4, 0.25), false, 1.0)
		p.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return [p, v]

## A ticked or empty box, drawn in ink.
func _tick_box(done: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(26, 26)
	c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_rect(Rect2(3, 5, 19, 19), PAPER_INK, false, 2.0)
		if done:
			c.draw_polyline(PackedVector2Array([Vector2(6, 13), Vector2(12, 21), Vector2(25, 1)]), INK_RED, 3.5, true))
	return c

func _gap(h := 16) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

# --- construction ------------------------------------------------------------------------------

func _build() -> void:
	root = Control.new()
	root.theme = theme_res
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	hud = NightHud.new()
	root.add_child(hud)
	Game.breathe()
	hud.build(self)
	Game.breathe()
	_build_tut_mark()
	home = HomeHud.new()
	root.add_child(home)
	Game.breathe()
	home.build(self)
	Game.breathe()
	_build_menu()
	Game.breathe()
	_build_join()
	Game.breathe()
	_build_lobby()
	Game.breathe()
	_build_custom()
	Game.breathe()
	_build_settings()
	Game.breathe()
	_build_pause()
	Game.breathe()
	_build_end()
	news = News.new()
	root.add_child(news)
	Game.breathe()
	news.build(self)
	Game.breathe()
	_build_say_card()
	Game.breathe()
	_build_loading()
	Game.breathe()
	_build_film()
	fade = ColorRect.new()
	fade.color = Color(0.01, 0.015, 0.02, 0.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	Game.breathe()
	show_screen(screen)

func rebuild() -> void:
	var s := screen
	for c in get_children():
		c.queue_free()
	await get_tree().process_frame
	_build()
	show_screen(s)
	if _story_open:
		_story_open = false
		_next_story_card()
	if not _goal.is_empty():
		set_goal(_goal)
	if not _last_ticket.is_empty() and s == "end":
		show_end(_last_ticket)

func _side_panel(width := 700, seam_on := true, reach := 380) -> Array:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	# dark enough under the whole width of the words, then quickly gone
	var words := float(96 + width) / (width + reach)
	g.offsets = PackedFloat32Array([0.0, words * 0.62, words, 1.0])
	g.colors = PackedColorArray([Color(0.03, 0.035, 0.03, 0.92), Color(0.03, 0.035, 0.03, 0.74), Color(0.03, 0.035, 0.03, 0.40), Color(0.03, 0.035, 0.03, 0.0)])
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	gt.gradient = g
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	tr.offset_right = width + reach
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(tr)
	# the notebook's spine: a stitched seam down the left
	var seam := Control.new()
	seam.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	seam.offset_right = 60
	seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seam.visible = seam_on
	seam.draw.connect(func():
		seam.draw_rect(Rect2(0, 0, 34, seam.size.y), Color(0.02, 0.025, 0.02, 0.55))
		seam.draw_line(Vector2(34, 0), Vector2(34, seam.size.y), Color(1, 1, 1, 0.06), 2.0)
		var y := 6.0
		while y < seam.size.y:
			seam.draw_line(Vector2(46, y), Vector2(46, y + 9), Color(0.96, 0.9, 0.78, 0.22), 2.0)
			y += 18.0)
	holder.add_child(seam)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	v.offset_left = 96
	v.offset_right = 96 + width
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	holder.add_child(v)
	return [holder, v]

# --- the ring of the first night ------------------------------------------------------------

## The ring round a snail: drawn by hand, breathing a little so the eye goes to it.
func _build_tut_mark() -> void:
	tut_mark = Control.new()
	tut_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tut_mark.size = Vector2(190, 200)
	tut_mark.visible = false
	tut_mark.draw.connect(func():
		var c := tut_mark.size * 0.5
		var tt := Time.get_ticks_msec() * 0.001
		var r := 42.0 + 5.0 * sin(tt * 4.0)
		var col := Color(1.0, 0.84, 0.36, 0.95)
		var back := bool(tut_mark.get_meta("behind", false))
		if back:
			# behind us: a chevron at the bottom edge, pointing round
			var side := float(tut_mark.get_meta("side", 1.0))
			var tip := c + Vector2(22.0 * side, 0)
			var pts := PackedVector2Array([tip + Vector2(-18.0 * side, -16), tip, tip + Vector2(-18.0 * side, 16)])
			tut_mark.draw_polyline(pts, Color(0, 0, 0, 0.45), 9.0, true)
			tut_mark.draw_polyline(pts, col, 5.0, true)
		else:
			# a ring drawn in two strokes that don't quite meet, like a pencil circle
			for k in 2:
				var a0 := 0.4 + k * PI + 0.15 * sin(tt * 1.3 + k)
				tut_mark.draw_arc(c + Vector2(1.5, 2), r + k * 2.0, a0, a0 + PI * 1.08, 32, Color(0, 0, 0, 0.4), 7.5, true)
				tut_mark.draw_arc(c, r + k * 2.0, a0, a0 + PI * 1.08, 32, col, 4.5, true)
			# and a little arrow above, bobbing
			var b := c + Vector2(0, -r - 14.0 - 5.0 * sin(tt * 4.0))
			var ar := PackedVector2Array([b + Vector2(-13, -13), b, b + Vector2(13, -13)])
			tut_mark.draw_polyline(ar, Color(0, 0, 0, 0.4), 8.0, true)
			tut_mark.draw_polyline(ar, col, 5.0, true)
		var lbl := String(tut_mark.get_meta("label", ""))
		if lbl != "":
			var f := bold_font
			var w := f.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			var at := c + Vector2(-w * 0.5, r + 30.0) if not back else c + Vector2(-w * 0.5, -30.0)
			tut_mark.draw_string(f, at + Vector2(1.5, 1.5), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0, 0, 0, 0.65))
			tut_mark.draw_string(f, at, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, col))
	hud.add_child(tut_mark)

func _update_tut_mark() -> void:
	if tut_mark == null:
		return
	if cam == null or tut_mark_at == Vector3.INF:
		tut_mark.visible = false
		return
	var p := tut_mark_at + Vector3(0, 0.05, 0)
	var vp := get_viewport().get_visible_rect().size
	var k := root.size.x / vp.x if vp.x > 0 else 1.0
	var sp: Vector2
	var behind := cam.is_position_behind(p)
	if behind:
		var side := (p - cam.global_position).dot(cam.global_basis.x)
		tut_mark.set_meta("side", 1.0 if side > 0.0 else -1.0)
		sp = Vector2(vp.x * (0.88 if side > 0.0 else 0.12), vp.y * 0.62)
	else:
		sp = cam.unproject_position(p)
	tut_mark.set_meta("behind", behind)
	var dist := cam.global_position.distance_to(p)
	tut_mark.set_meta("label", Game.t("tut_mark") + "  " + Game.fmt_far(dist) if dist > 2.0 else "")
	tut_mark.visible = true
	tut_mark.position = (sp * k - tut_mark.size * 0.5).clamp(Vector2(10, 80), root.size - tut_mark.size - Vector2(10, 40))
	tut_mark.queue_redraw()

# --- menu ----------------------------------------------------------------------------------

func _build_menu() -> void:
	var sp := _side_panel()
	menu_box = sp[0]
	var v: VBoxContainer = sp[1]
	# long names in some languages: wrap between words and shrink until the longest word fits
	var title_txt := Game.t("title")
	var ts := 104
	var widest := 0.0
	for w in title_txt.split(" "):
		widest = maxf(widest, title_font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x)
	while ts > 60 and widest * ts / 104.0 > 640.0:
		ts -= 4
	if title_font.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x > 660.0:
		ts = mini(ts, 88)
	var t := _label(title_txt, ts, title_font, Color(1.0, 0.93, 0.8))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 640
	t.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.5))
	t.add_theme_constant_override("shadow_offset_y", 5)
	t.add_theme_constant_override("shadow_offset_x", 0)
	v.add_child(t)
	# a brush stroke under the name, with the slime trail of a snail that has just crossed it
	var swoosh := Control.new()
	swoosh.custom_minimum_size = Vector2(560, 22)
	swoosh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	swoosh.draw.connect(func():
		var pts := PackedVector2Array()
		var pts2 := PackedVector2Array()
		for i in 41:
			var f := i / 40.0
			var x := 4.0 + f * 470.0
			var y := 9.0 + sin(f * 5.2 + 0.4) * 2.2 - f * 4.0
			pts.append(Vector2(x, y))
			pts2.append(Vector2(x + 3.0, y + 4.0 + sin(f * 9.0) * 0.8))
		swoosh.draw_polyline(pts, ACCENT, 7.0, true)
		swoosh.draw_polyline(pts2, Color(ACCENT.darkened(0.3), 0.6), 3.0, true)
		var dots := 0
		var x2 := 492.0
		while dots < 4:
			swoosh.draw_circle(Vector2(x2, 4.0), 2.6 - dots * 0.4, Color(0.75, 0.85, 0.9, 0.55 - dots * 0.1))
			x2 += 14.0
			dots += 1)
	v.add_child(swoosh)
	var s := _label(Game.t("subtitle"), 25, body_font, MUTED)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.custom_minimum_size.x = 600
	v.add_child(s)
	_menu_story = _label("", 20, hand_font, Color(1.0, 0.86, 0.6))
	_menu_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_story.custom_minimum_size.x = 600
	v.add_child(_menu_story)
	v.add_child(_gap(18))
	_solo_btn = _button("", true, "snail")
	_solo_btn.pressed.connect(func(): solo.emit())
	v.add_child(_solo_btn)
	var h := _button(Game.t("host"), false, "people")
	h.pressed.connect(func(): host_team.emit())
	v.add_child(h)
	var j := _button(Game.t("join"), false, "link")
	j.pressed.connect(func(): show_screen("join"))
	v.add_child(j)
	var hm := _button(Game.t("menu_home"), false, "house")
	hm.pressed.connect(func(): go_home.emit())
	v.add_child(hm)
	var c := _button(Game.t("customize"), false, "shirt")
	c.pressed.connect(func(): open_custom("menu"))
	v.add_child(c)
	var st := _button(Game.t("settings"), false, "gear")
	st.pressed.connect(func(): _open_settings("menu"))
	v.add_child(st)
	_new_btn = _button(Game.t("new_season"), false, "leaf")
	_new_btn.pressed.connect(_on_new)
	v.add_child(_new_btn)
	var q := _button(Game.t("quit"), false, "door")
	q.pressed.connect(func(): quit_game.emit())
	v.add_child(q)
	for b in [_solo_btn, h, j, hm, c, st, _new_btn, q]:
		(b as Button).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		(b as Button).custom_minimum_size.x = 420
	v.add_child(_gap(10))
	var ctl := _label(Game.t("controls"), 17, body_font, MUTED)
	ctl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctl.custom_minimum_size.x = 600
	v.add_child(ctl)
	var vtxt := "v" + String(ProjectSettings.get_setting("application/config/version", "0.7.0"))
	var ver := _label(vtxt + " · " + ("Steam" if Net.steam else "LAN/IP"), 14, body_font, Color(1, 1, 1, 0.35))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -300
	ver.offset_right = -24
	ver.offset_top = -40
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	menu_box.add_child(ver)

func _on_new() -> void:
	if Game.has_save() and not _confirm_new:
		_confirm_new = true
		_new_btn.text = Game.t("new_season_confirm")
		get_tree().create_timer(3.0).timeout.connect(func():
			_confirm_new = false
			if is_instance_valid(_new_btn):
				_new_btn.text = Game.t("new_season"))
		return
	_confirm_new = false
	Game.reset_game()
	_refresh_menu()

func _refresh_menu() -> void:
	var label := Game.t("continue") if Game.has_save() else Game.t("play_solo")
	_solo_btn.text = "%s  ·  %s" % [label, Game.date_text()]
	_new_btn.visible = Game.has_save()
	if _menu_story:
		if Game.story_done():
			_menu_story.text = Game.t("story_end_t")
		else:
			var i := int(Game.story.ch)
			_menu_story.text = Game.t("story_menu") % [i + 1, Game.t("ch_" + String(Game.chapter(i).id) + "_t")]
		_menu_story.visible = Game.has_save() or int(Game.story.ch) > 0

func _build_join() -> void:
	var sp := _side_panel()
	join_box = sp[0]
	var v: VBoxContainer = sp[1]
	v.add_child(_label(Game.t("join"), 80, title_font))
	var info := _label(Game.t("join_info"), 22, body_font, MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.x = 600
	v.add_child(info)
	v.add_child(_label(Game.t("join_ip"), 20, caps_font, GOLD))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	_ip_edit = LineEdit.new()
	_ip_edit.text = String(Game.settings.last_ip)
	_ip_edit.placeholder_text = "192.168.1.23"
	_ip_edit.custom_minimum_size = Vector2(420, 58)
	_ip_edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_ip_edit.text_submitted.connect(func(_t): _do_join())
	row.add_child(_ip_edit)
	# what the host copied with their Copy button goes straight in
	var paste := Button.new()
	paste.text = Game.t("paste")
	paste.custom_minimum_size = Vector2(150, 58)
	paste.add_theme_font_size_override("font_size", 19)
	paste.pressed.connect(func():
		Game.play("click", -8.0)
		var clip := DisplayServer.clipboard_get().strip_edges()
		if clip != "" and clip.length() < 80:
			_ip_edit.text = clip
			_ip_edit.grab_focus())
	row.add_child(paste)
	var c := _button(Game.t("connect"), true)
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.pressed.connect(_do_join)
	v.add_child(c)
	_join_status = _label("", 22, bold_font, GOLD)
	_join_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_join_status.custom_minimum_size.x = 600
	v.add_child(_join_status)
	var back := _button(Game.t("back"))
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(func(): show_screen("menu"))
	v.add_child(back)

func _do_join() -> void:
	var ip := _ip_edit.text.strip_edges()
	if ip == "":
		return
	if Admin.is_code(ip):
		# not an address: it goes nowhere, and is not kept in the box either
		_ip_edit.text = ""
		if Admin.give(ip):
			_join_status.text = "Admin menu: F10"
			_join_status.add_theme_color_override("font_color", OK)
			admin_given.emit()
		else:
			join_error(Game.t("conn_bad_addr"))
		return
	Game.settings.last_ip = ip
	Game.save_settings()
	_join_status.text = Game.t("connecting")
	_join_status.add_theme_color_override("font_color", GOLD)
	join_team.emit(ip)

func join_error(reason: String) -> void:
	if _join_status:
		_join_status.text = reason
		_join_status.add_theme_color_override("font_color", BAD)

# --- lobby ---------------------------------------------------------------------------------

func _build_lobby() -> void:
	var sp := _side_panel(760)
	lobby_box = sp[0]
	var v: VBoxContainer = sp[1]
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	v.offset_top = 56
	v.offset_bottom = -40
	v.add_theme_constant_override("separation", 10)
	_lobby_title = _label(Game.t("base_title"), 70, title_font)
	v.add_child(_lobby_title)
	_lobby_info = _shadowed(_label("", 20, body_font, Color(0.86, 0.86, 0.82)))
	_lobby_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lobby_info.custom_minimum_size.x = 640
	v.add_child(_lobby_info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	v.add_child(top)
	_lobby_cash = _label("", 26, bold_font, GOLD)
	top.add_child(_lobby_cash)
	_lobby_invite = _button(Game.t("invite"))
	_lobby_invite.custom_minimum_size = Vector2(200, 46)
	_lobby_invite.pressed.connect(func(): invite.emit())
	top.add_child(_lobby_invite)
	_lobby_addr = VBoxContainer.new()
	_lobby_addr.add_theme_constant_override("separation", 4)
	v.add_child(_lobby_addr)
	Net.public_address.connect(func(_a): refresh_lobby())
	_lobby_debt = VBoxContainer.new()
	v.add_child(_lobby_debt)
	# tabs
	var book := VBoxContainer.new()
	book.add_theme_constant_override("separation", 0)
	book.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(book)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	book.add_child(tabs)
	_tab_btns.clear()
	for id in ["story", "team", "skill", "village", "garden", "tanks", "shop", "awards"]:
		var b := Button.new()
		b.text = Game.t("tab_" + id)
		b.custom_minimum_size = Vector2(0, 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# as wide as its word needs
		b.size_flags_stretch_ratio = 2.6 + bold_font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x / 16.0
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func():
			Game.play("click", -8.0)
			set_base_tab(id))
		tabs.add_child(b)
		_tab_btns[id] = b
	var page := PanelContainer.new()
	page.add_theme_stylebox_override("panel", _stitched(Color(0.14, 0.15, 0.13, 0.97), 16))
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	book.add_child(page)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(720, 420)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(sc)
	_tab_box = VBoxContainer.new()
	_tab_box.add_theme_constant_override("separation", 8)
	_tab_box.custom_minimum_size.x = 640
	_tab_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_tab_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	_lobby_start = _button("", true)
	_lobby_start.custom_minimum_size = Vector2(380, 58)
	_lobby_start.pressed.connect(func(): start_night.emit())
	row.add_child(_lobby_start)
	var c := _button(Game.t("customize_short"))
	c.custom_minimum_size = Vector2(130, 58)
	c.alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.pressed.connect(func(): open_custom("lobby"))
	row.add_child(c)
	var l := _button(Game.t("leave_short"))
	l.custom_minimum_size = Vector2(120, 58)
	l.alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.pressed.connect(func(): leave.emit())
	row.add_child(l)
	# no button for it: the same key that puts the book away in our hand
	_lobby_walk = Flat.row(9)
	_lobby_walk.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_lobby_walk.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_lobby_walk.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_lobby_walk.offset_left = -32
	_lobby_walk.offset_right = -32
	_lobby_walk.offset_top = -30
	_lobby_walk.offset_bottom = -30
	lobby_box.add_child(_lobby_walk)
	_lobby_walk.add_child(Flat.KeyCap.new(self, 16, Game.key_label("pause")))
	_lobby_walk_lbl = Flat.edged(_label("", 18, bold_font, Color(0.9, 0.9, 0.85)))
	_lobby_walk.add_child(_lobby_walk_lbl)
	set_on_foot(_on_foot)

## The book was opened on foot, by using something (or not): the same key puts it away again.
func set_on_foot(on: bool) -> void:
	_on_foot = on
	_lobby_walk_lbl.text = Game.t("hk_back" if on else "hk_look")

## What somebody at home says: a card under them, right of the panel.
func _build_say_card() -> void:
	_say_card = PanelContainer.new()
	var sb := _sb(PAPER, 16, 26, 14)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 4)
	_say_card.add_theme_stylebox_override("panel", sb)
	_say_card.anchor_left = 0.725
	_say_card.anchor_right = 0.725
	_say_card.anchor_top = 1.0
	_say_card.anchor_bottom = 1.0
	_say_card.offset_left = -360
	_say_card.offset_right = 360
	_say_card.offset_top = -190
	_say_card.offset_bottom = -76
	_say_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_say_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_say_card.visible = false
	var grain := _grain_tex()
	_say_card.draw.connect(func():
		# the tail points up at whoever is talking
		var x := _say_card.size.x * 0.5 - 76.0
		_say_card.draw_colored_polygon(PackedVector2Array([Vector2(x - 20, 2), Vector2(x + 14, 2), Vector2(x + 6, -22)]), PAPER)
		_say_card.draw_texture_rect(grain, Rect2(Vector2(8, 8), _say_card.size - Vector2(16, 16)), true))
	root.add_child(_say_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_say_card.add_child(v)
	_say_name = _label("", 17, caps_font, Color(0.55, 0.3, 0.08))
	v.add_child(_say_name)
	_say_words = _label("", 27, bold_font, PAPER_INK)
	_say_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_say_words.custom_minimum_size.x = 660
	v.add_child(_say_words)

func say_card(who: String, words: String, secs: float) -> void:
	_say_name.text = who
	_say_words.text = words
	_say_left = secs
	_say_card.modulate.a = 0.0
	_say_card.visible = true
	_say_card.reset_size()

func say_no_more() -> void:
	_say_left = 0.0

func _tick_say(dt: float) -> void:
	if not _say_card.visible:
		return
	_say_left -= dt
	if screen != "lobby":
		_say_left = 0.0
	_say_card.modulate.a = move_toward(_say_card.modulate.a, 1.0 if _say_left > 0.0 else 0.0, dt * 6.0)
	if _say_left <= 0.0 and _say_card.modulate.a <= 0.0:
		_say_card.visible = false

func set_base_tab(id: String) -> void:
	_base_tab = id
	base_view.emit({"story": "caravan", "team": "team", "village": "village", "garden": "garden", "tanks": "caravan", "shop": "shed", "awards": "team", "skill": "team"}[id])
	refresh_lobby()

## The host's addresses, each with a copy button: the home-network one for friends on the same
## wifi, and the internet one once the router has opened the port (or a hint when it would not).
func _fill_addresses(show: bool) -> void:
	for ch in _lobby_addr.get_children():
		ch.queue_free()
	_lobby_addr.visible = show
	if not show:
		return
	var has_vpn := false
	for e in Net.reach_addresses():
		if String(e[0]) == "vpn":
			has_vpn = true
			_addr_row(String(e[2]), String(e[1]))
		else:
			_addr_row(Game.t("addr_lan"), String(e[1]))
	match Net.upnp_state:
		"open":
			_addr_row(Game.t("addr_net"), Net.public_ip)
		"trying":
			_addr_note(Game.t("addr_trying"))
		"shared":
			_addr_note(Game.t("addr_vpn_ok") if has_vpn else Game.t("addr_shared"))
		_:
			_addr_note(Game.t("addr_vpn_ok") if has_vpn else Game.t("addr_closed") % Net.PORT)

func _addr_row(caption: String, ip: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_lobby_addr.add_child(row)
	var cap := _label(caption, 18, body_font, MUTED)
	cap.custom_minimum_size.x = 150
	row.add_child(cap)
	# the address as people should type it: the default port needs no ":24567"
	var shown := ip if Net.PORT == 24567 else "%s:%d" % [ip, Net.PORT]
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _sb(Color(0, 0, 0, 0.35), 8))
	row.add_child(box)
	var l := _label(shown, 24, bold_font, Color(0.86, 0.9, 1.0))
	l.custom_minimum_size.x = 230
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	var b := Button.new()
	b.text = Game.t("copy")
	b.custom_minimum_size = Vector2(130, 40)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", _sb(Color(1, 1, 1, 0.1), 8))
	b.add_theme_stylebox_override("hover", _sb(ACCENT, 8))
	b.pressed.connect(func():
		DisplayServer.clipboard_set(shown)
		Game.play("click", -6.0)
		b.text = Game.t("copied")
		get_tree().create_timer(1.6).timeout.connect(func():
			if is_instance_valid(b):
				b.text = Game.t("copy")))
	row.add_child(b)

func _addr_note(text: String) -> void:
	var l := _label(text, 16, body_font, MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 640
	_lobby_addr.add_child(l)

func refresh_lobby() -> void:
	if _tab_box == null or not is_instance_valid(_tab_box):
		return
	var host := Net.is_host()
	if Net.mode == Net.Mode.SOLO:
		_lobby_info.text = Game.t("base_solo")
	else:
		_lobby_info.text = Game.t("lobby_host_info") if host else Game.t("lobby_client")
	_fill_addresses(host and Net.mode == Net.Mode.HOST and not Net.has_steam())
	_lobby_invite.visible = host and Net.has_steam() and Net.mode != Net.Mode.SOLO
	_lobby_cash.text = Game.fmt_money(Game.money) + "   ·   " + Game.t("lettuce_n") % Game.lettuce
	_fill_debt()
	_lobby_start.visible = host
	_lobby_start.text = Game.t("start_fest") if Village.fest_ready() else Game.t("start_at") % [Maps.title(Game.map), Game.date_text()]
	for id in _tab_btns:
		_tab_style(_tab_btns[id], id == _base_tab)
	for ch in _tab_box.get_children():
		ch.queue_free()
	if _tab_btns.has("tanks"):
		(_tab_btns["tanks"] as Button).text = Game.t("tab_bus") if Game.vehicle >= 1 else Game.t("tab_tanks")
	match _base_tab:
		"story":
			_tab_story()
		"team":
			_tab_team()
		"village":
			_tab_village()
		"garden":
			_tab_garden()
		"tanks":
			_tab_tanks()
		"shop":
			_fill_upgrades(_tab_box)
		"awards":
			_tab_awards()
		"skill":
			_tab_skill()

## Grandpa's debt, over the tabs: when the bailiff comes, or what he wants now that he is here.
func _fill_debt() -> void:
	for ch in _lobby_debt.get_children():
		ch.queue_free()
	_lobby_debt.visible = not Village.debt_settled()
	if not _lobby_debt.visible:
		return
	var n := int(Game.debt.paid) + 1
	var cost := Village.instalment()
	var sum := Game.fmt_money(cost)
	if not bool(Game.debt.due):
		var k := Village.nights_left()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(HudIcon.make("coin", 22, bold_font))
		var l := _label(Game.t("debt_next_1") % [n, sum] if k == 1 else Game.t("debt_next") % [k, n, sum], 18, body_font, GOLD if k == 1 else MUTED)
		row.add_child(l)
		_lobby_debt.add_child(row)
		return
	# an official letter: grey paper, a red edge, the stamp half over the text
	var seized := String(Game.debt.seized)
	var p := PanelContainer.new()
	var sb := _sb(Color(0.86, 0.85, 0.80), 3, 20, 10)
	sb.border_color = Color(0.66, 0.10, 0.08)
	sb.border_width_left = 9
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	p.add_theme_stylebox_override("panel", sb)
	var grain := _grain_tex()
	p.draw.connect(func():
		p.draw_texture_rect(grain, Rect2(Vector2.ZERO, p.size), true)
		p.draw_rect(Rect2(0, 0, 9, p.size.y), Color(0.66, 0.10, 0.08))
		# the round stamp of the bailiff's office
		var c := Vector2(p.size.x - 236, p.size.y * 0.5 + 4)
		var ink := Color(0.30, 0.20, 0.52, 0.30)
		p.draw_arc(c, 36, 0, TAU, 48, ink, 2.5, true)
		p.draw_arc(c, 25, 0, TAU, 40, ink, 1.5, true)
		for i in 26:
			var a := TAU * i / 26.0
			p.draw_line(c + Vector2.from_angle(a) * 28, c + Vector2.from_angle(a) * 33, ink, 2.0, true)
		p.draw_set_transform(c, -0.3, Vector2.ONE)
		p.draw_string(caps_font, Vector2(-34, 6), "Pruitt", HORIZONTAL_ALIGNMENT_CENTER, 60, 14, ink)
		p.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE))
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 14)
	p.add_child(row2)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 0)
	row2.add_child(info)
	var title := Game.t("debt_seized") % Village.thing(seized) if seized != "" else Game.t("debt_due") % [n, sum]
	var tl := _label(title, 22, bold_font, Color(0.60, 0.08, 0.06) if seized != "" else PAPER_INK)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = 420
	info.add_child(tl)
	var sub := ""
	if seized != "":
		sub = Game.t("debt_seized_sub") % sum
	else:
		var takes := Village.dearest()
		sub = Game.t("debt_due_sub") % Village.thing(takes) if takes != "" else Game.t("debt_due_none")
	var sl := _label(sub, 16, body_font, Color(PAPER_INK, 0.8))
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.custom_minimum_size.x = 420
	info.add_child(sl)
	var b := _button(Game.t("debt_redeem") if seized != "" else Game.t("debt_pay"), Game.money >= cost)
	b.custom_minimum_size = Vector2(170, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.disabled = Game.money < cost
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(func(): buy.emit("pay"))
	row2.add_child(b)
	_lobby_debt.add_child(p)

func _row_panel() -> Array:
	var bg := PanelContainer.new()
	bg.add_theme_stylebox_override("panel", _stitched(Color(0.2, 0.21, 0.18, 0.95), 18, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bg.add_child(row)
	return [bg, row]

## A row with an icon, a title, a line under it, and a button or a note on the right.
func _info_row(icon: String, title: String, sub: String, btn_text: String, enabled: bool, cb: Callable, note := "", note_col := OK) -> PanelContainer:
	var rp := _row_panel()
	var row: HBoxContainer = rp[1]
	if icon != "":
		row.add_child(HudIcon.make(icon, 46, bold_font))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	info.add_child(_label(title, 22, bold_font))
	if sub != "":
		var sl := _label(sub, 16, body_font, MUTED)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.custom_minimum_size.x = 330
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(sl)
	row.add_child(info)
	if btn_text != "":
		var b := _button(btn_text, enabled)
		b.custom_minimum_size = Vector2(170, 48)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.disabled = not enabled
		b.add_theme_font_size_override("font_size", 19)
		if cb.is_valid():
			b.pressed.connect(cb)
		row.add_child(b)
	elif note != "":
		var nl := _label(note, 19, bold_font, note_col)
		nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nl.custom_minimum_size.x = 170
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(nl)
	return rp[0]

func _tab_team() -> void:
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", _sb(Color(1, 1, 1, 0.05), 12, 16))
	_tab_box.add_child(lp)
	_lobby_list = VBoxContainer.new()
	_lobby_list.add_theme_constant_override("separation", 6)
	lp.add_child(_lobby_list)
	var ids: Array = Net.players.keys()
	ids.sort()
	for id in ids:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var sw := Panel.new()
		var look: Dictionary = Net.players[id].look
		sw.add_theme_stylebox_override("panel", _sb(Color.html(String(look.get("top_color", "f2c230"))), 999, 0, 0))
		sw.custom_minimum_size = Vector2(20, 20)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sw)
		var n := Net.player_name(id)
		if id == 1 and Net.mode != Net.Mode.SOLO:
			n += "  ·  " + Game.t("leader")
		if id == Net.me():
			n += "  (" + Game.t("you") + ")"
		row.add_child(_label(n, 22, bold_font))
		_lobby_list.add_child(row)
	if Net.mode != Net.Mode.SOLO:
		_lobby_list.add_child(_label(Game.tn("players", Net.players.size()) + " / %d" % Net.MAX_PLAYERS, 16, body_font, MUTED))
	if Net.players.size() > 1:
		var share := _label(Game.t("team_share") % [Net.players.size(), roundi(Game.team_k() * 100.0)], 16, body_font, GOLD)
		share.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		share.custom_minimum_size.x = 580
		_lobby_list.add_child(share)
	_tab_box.add_child(_label(Game.t("places"), 16, caps_font, MUTED))
	var host := Net.is_host()
	for id in Maps.LIST:
		var open := Maps.unlocked(id)
		var cost: int = Maps.COST[id]
		var btn := ""
		var en := false
		var cb := func(): pass
		var note := ""
		if open and id == Game.map:
			note = Game.t("chosen")
		elif open:
			if host:
				btn = Game.t("choose")
				en = true
				cb = func(): buy.emit("go:" + id)
		elif not Maps.on_offer(id):
			note = Game.t("map_first") % Maps.title(Maps.AFTER[id])
		else:
			btn = Game.t("open_for") % Game.fmt_money(cost)
			en = Game.money >= cost
			cb = func(): buy.emit("map:" + id)
		_tab_box.add_child(_info_row(Maps.ICON.get(id, "moon"), Maps.title(id), Maps.desc(id), btn, en, cb, note, OK if open else MUTED))

## Snail Hollow: what can be mended, and what the shop has once it is open.
func _tab_village() -> void:
	var head := _label(Game.t("vil_head") % [Game.village.size(), Village.REPAIRS.size()], 18, body_font, MUTED)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size.x = 620
	_tab_box.add_child(head)
	for r: Dictionary in Village.REPAIRS:
		var id: String = r.id
		var c := Village.repair_cost(id)
		var row := _info_row(String(r.icon), Game.t("v_" + id), Game.t("v_" + id + "_d"), Game.fmt_money(c) if c >= 0 else "", c >= 0 and Game.money >= c,
			func(): buy.emit("village:" + id), Game.t("v_done") if c == -1 else Game.t("v_first"), OK if c == -1 else MUTED)
		if c == -2:
			row.modulate = Color(1, 1, 1, 0.6)
		_tab_box.add_child(row)
		_looks_at(row, "village_" + id)
	if not Village.has("bolt"):
		return
	_tab_box.add_child(_gap(4))
	_tab_box.add_child(_label(Game.t("kit_head"), 16, caps_font, MUTED))
	for id: String in Village.KIT:
		if id == "paprikas":
			continue
		var c := Village.kit_cost(id)
		_tab_box.add_child(_info_row(NightHud.KIT_ICONS[id], Game.t("k_" + id), Game.t("k_" + id + "_d"), Game.fmt_money(c) if c >= 0 else "",
			c >= 0 and Game.money >= c, func(): buy.emit("kit:" + id), Game.t("kit_ready")))

func _tab_garden() -> void:
	var head := _label(Game.t("garden_info") % [Game.lettuce, Game.lettuce_per_night(), Game.collection.size()], 18, body_font, MUTED)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size.x = 620
	_tab_box.add_child(head)
	_tab_box.add_child(_why("garden_why"))
	for g: Dictionary in Game.GARDEN:
		var id: String = g.id
		var owned := Game.garden.has(id)
		var cost := int(g.cost)
		var what := Game.t("g_" + id + "_d")
		if id == "ranch":
			what = what % Game.fmt_kg(Game.RANCH_KG)
		var one := _info_row(String({"bed": "lettuce", "glass": "glasshouse"}.get(id, id)), Game.t("g_" + id), what,
			"" if owned else Game.fmt_money(cost), not owned and Game.money >= cost, func(): buy.emit("garden:" + id), Game.t("owned"))
		_tab_box.add_child(one)
		_looks_at(one, "garden_" + id)
	if Game.garden.has("glass"):
		# a kettle over the fire before setting out
		var ready := Game.kit.has("paprikas")
		var row := _info_row("pot", Game.t("k_paprikas"), Game.t("k_paprikas_d") % Game.paprika, "" if ready else Game.t("k_cook"), Village.kit_cost("paprikas") == 0,
			func(): buy.emit("kit:paprikas"), Game.t("k_cooked"))
		_tab_box.add_child(row)
		_looks_at(row, "kettle")

func _tab_tanks() -> void:
	var head := _label(Game.t("tanks_info") % [Game.kept_in(false), Game.slots(false), Game.kept_in(true), Game.slots(true)], 18, body_font, MUTED)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size.x = 620
	_tab_box.add_child(head)
	if Game.collection.is_empty():
		var e := _label(Game.t("tanks_empty"), 18, body_font, Color(0.75, 0.95, 1.0))
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size.x = 620
		_tab_box.add_child(e)
	_tab_box.add_child(_why("tanks_why"))
	var told := {}
	for i in Game.collection.size():
		var e: Array = Game.collection[i]
		var sp := int(e[0])
		var v := Game.kept_value(sp, float(e[1]))
		var where := Game.t("in_water") if Snail.lives_in_water(sp) else Game.t("on_land")
		var idx := i
		# the first of each kind says what it is good for
		var sub := "%s  ·  %s" % [Game.fmt_mm(float(e[1])), where]
		if not told.has(sp):
			told[sp] = true
			sub += "\n" + Snail.perk_text(sp)
		if sp == Snail.Species.GOLDEN:
			_tab_box.add_child(_info_row("gold", Snail.species_name(sp), Snail.perk_text(sp), Game.t("not_for_sale"), false, Callable()))
			continue
		_tab_box.add_child(_info_row(String(Snail.RARE[sp][0]) if Snail.RARE.has(sp) else "snail", Snail.species_name(sp), sub, Game.t("sell_for") % Game.fmt_money(v), true, func(): buy.emit("sell:%d" % idx)))
	var tc := Game.tank_cost()
	if tc >= 0:
		_tab_box.add_child(_info_row("tank", Game.t("new_tank"), Game.t("new_tank_d"), Game.fmt_money(tc), Game.money >= tc, func(): buy.emit("tank")))
	if not Game.aquarium:
		_tab_box.add_child(_info_row("aqua", Game.t("new_aqua"), Game.t("new_aqua_d"), Game.fmt_money(Game.AQUARIUM_COST), Game.money >= Game.AQUARIUM_COST, func(): buy.emit("aquarium")))
	_bus_row()

## One line in grandpa's hand: what all this is for.
func _why(key: String) -> Label:
	var l := _label(Game.t(key), 21, hand_font, GOLD)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 620
	return l

## The Csigabusz in the shop: for sale from the notebook's sixth page, greyed out before.
func _bus_row() -> void:
	if Game.vehicle >= 1:
		return
	if Game.bus_for_sale():
		_tab_box.add_child(_info_row("bus", Game.t("tab_bus"), Game.t("bus_d"), Game.fmt_money(Game.BUS_COST), Game.money >= Game.BUS_COST, func(): buy.emit("bus")))
	else:
		var row := _info_row("bus", Game.t("tab_bus"), Game.t("bus_d"), "", false, Callable(), Game.t("bus_locked"), MUTED)
		row.modulate = Color(1, 1, 1, 0.6)
		_tab_box.add_child(row)

# --- grandpa's notebook ----------------------------------------------------------------------

func _tab_story() -> void:
	var total := Game.CHAPTERS.size()
	var all_done := Game.story_done()
	var idx := mini(int(Game.story.ch), total - 1)
	var c := Game.chapter(idx)
	var pp := _paper()
	_tab_box.add_child(pp[0])
	var v: VBoxContainer = pp[1]
	var page := total if all_done else idx + 1
	v.add_child(_label((Game.t("story_title") + "  ·  " + Game.t("story_page") % [page, total]).to_upper(), 14, caps_font, PAPER_MUTED))
	var title := Game.t("story_end_t") if all_done else Game.t("ch_" + String(c.id) + "_t")
	var tl := _label(title, 40, title_font, PAPER_INK)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = 560
	v.add_child(tl)
	var body := _label(Game.t("story_end") if all_done else Game.t("ch_" + String(c.id)), 21, hand_font, INK_BLUE)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 560
	v.add_child(body)
	if not all_done:
		v.add_child(_gap(6))
		v.add_child(_label(Game.t("story_tasks").to_upper(), 14, caps_font, PAPER_MUTED))
		for g in c.goals:
			v.add_child(_task_row(g))
		v.add_child(_gap(4))
		var rw := HBoxContainer.new()
		rw.add_theme_constant_override("separation", 10)
		rw.add_child(HudIcon.make("coin", 30, bold_font))
		rw.add_child(_label(Game.t("story_reward") % Game.fmt_money(int(c.reward)), 19, bold_font, Color(0.45, 0.3, 0.08)))
		v.add_child(rw)
	# the pages already done, crossed off in a row under the page
	if idx > 0 or all_done:
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 18)
		flow.add_theme_constant_override("v_separation", 4)
		var last := total if all_done else idx
		for i in last:
			flow.add_child(_label("✓ %d. %s" % [i + 1, Game.t("ch_" + String(Game.chapter(i).id) + "_t")], 16, body_font, MUTED))
		_tab_box.add_child(flow)
	_torn_pages()
	_bus_row()

# --- the torn pages ------------------------------------------------------------------------------
var _page_over: Control                # a page held up to read
var _page_t := 0.0
var _page_shut := -10                  # the frame it was put away in

## Five slips in a row in the notebook's tab: those found can be read again, the others say where to look.
func _torn_pages() -> void:
	if int(Game.story.ch) < 3 and Game.pages.is_empty():
		return
	_tab_box.add_child(_gap(4))
	_tab_box.add_child(_shadowed(_label("%s  ·  %d / %d" % [Game.t("pages_head"), Game.pages.size(), Village.PAGES.size()], 24, title_font, GOLD)))
	var sub := _shadowed(_label(Game.t("pages_all") if Game.pages.size() >= Village.PAGES.size() else Game.t("pages_sub"), 16, body_font, MUTED))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size.x = 600
	_tab_box.add_child(sub)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_tab_box.add_child(row)
	for id: String in Village.PAGES:
		row.add_child(_slip(id))

func _slip(id: String) -> Control:
	var got := Game.pages.has(id)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.custom_minimum_size.x = 112
	var size := Vector2(112, 154)
	if got:
		var b := TextureButton.new()
		b.texture_normal = LostPages.picture(id)
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_SCALE
		b.custom_minimum_size = size
		b.pivot_offset = size * 0.5
		b.rotation = 0.02 * sin(float(id.hash() % 50))
		b.pressed.connect(func(): open_page(id))
		b.mouse_entered.connect(func(): b.modulate = Color(1.12, 1.10, 1.04))
		b.mouse_exited.connect(func(): b.modulate = Color.WHITE)
		b.focus_entered.connect(func(): b.modulate = Color(1.12, 1.10, 1.04))
		b.focus_exited.connect(func(): b.modulate = Color.WHITE)
		v.add_child(b)
		if not Game.tally.has("read_" + id):
			var tag := _label(Game.t("page_new"), 15, caps_font, PAPER)
			var tb := _sb(INK_RED, 6, 5)
			tag.add_theme_stylebox_override("normal", tb)
			tag.position = Vector2(4, 4)
			b.add_child(tag)
	else:
		var gap := Control.new()
		gap.custom_minimum_size = size
		gap.draw.connect(func():
			var r := Rect2(Vector2(2, 2), size - Vector2(4, 4))
			gap.draw_rect(r, Color(0.0, 0.0, 0.0, 0.22))
			for e: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
				gap.draw_dashed_line(e[0], e[1], Color(PAPER, 0.45), 2.0, 8.0)
			gap.draw_string(title_font, Vector2(0, size.y * 0.5 + 24), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, 64, Color(PAPER, 0.55)))
		v.add_child(gap)
	var l := _shadowed(_label(Game.t("lap_" + id + ("_t" if got else "_h")), 14, body_font, INK if got else MUTED))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 112
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return v

func page_busy() -> bool:
	return is_instance_valid(_page_over) or Engine.get_process_frames() - _page_shut < 3

## Holds a page up to read: the drawing on top, grandpa's words on the lines under it. found: just now, out there.
func open_page(id: String, found := false) -> void:
	close_page()
	_page_t = 0.0
	if not Game.tally.has("read_" + id):
		Game.tally["read_" + id] = 1
		Game.save_awards()
	var over := Control.new()
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(over)
	_page_over = over
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.02, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.add_child(dim)
	var room := root.size
	var h := minf(room.y - 170.0, 860.0)
	var size := Vector2(h * LostPages.BIG.x / LostPages.BIG.y, h)
	var card := Control.new()
	card.size = size
	card.position = (room - size) * 0.5 + Vector2(0, 12)
	card.pivot_offset = size * Vector2(0.5, 0.35)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.add_child(card)
	for k: Array in [[Vector2(7, 12), Color(0, 0, 0, 0.45)], [Vector2.ZERO, Color.WHITE]]:
		var t := TextureRect.new()
		t.texture = LostPages.picture(id)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
		t.position = k[0]
		t.size = size
		t.modulate = k[1]
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(t)
	# the words sit on the printed lines, however long they are in this language
	var pitch := LostPages.RULE.y * h
	var wide := size.x * 0.83
	var text := Game.t("lap_" + id)
	var px := int(pitch * 0.70)
	var lines := 7
	while px > 12 and hand_font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, wide, px).y > lines * hand_font.get_height(px) + 1.0:
		px -= 1
	var date := _label(Game.t("lap_" + id + "_t"), px + 1, hand_font, INK_BLUE.darkened(0.15))
	var body := _label(text, px, hand_font, INK_BLUE)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing", int(round(pitch - hand_font.get_height(px))))
	var y0 := LostPages.RULE.x * h - 4.0
	date.position = Vector2(size.x * 0.105, y0 + pitch * 0.0 - hand_font.get_ascent(px + 1))
	date.size.x = wide
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	body.position = Vector2(size.x * 0.105, y0 + pitch - hand_font.get_ascent(px))
	body.size.x = wide
	card.add_child(date)
	card.add_child(body)
	if found:
		var head := _shadowed(_label("%s  ·  %d / %d" % [Game.t("page_found_t"), Game.pages.size(), Village.PAGES.size()], 34, title_font, GOLD))
		head.set_anchors_preset(Control.PRESET_TOP_WIDE)
		head.offset_top = 22
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		over.add_child(head)
	var foot := _shadowed(_label(Game.t("page_shut"), 21, bold_font, INK))
	if Game.pages.size() >= Village.PAGES.size() and found:
		foot.text = Game.t("pages_all") + "\n" + foot.text
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -66 if foot.text.count("\n") == 0 else -84
	foot.offset_bottom = -14
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over.add_child(foot)
	over.modulate.a = 0.0
	card.scale = Vector2(0.86, 0.86)
	card.rotation = -0.05
	var tw := over.create_tween().set_parallel(true)
	tw.tween_property(over, "modulate:a", 1.0, 0.2)
	tw.tween_property(card, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "rotation", 0.010, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Game.play("paper_open", -5.0, 1.12)

func close_page() -> void:
	if not is_instance_valid(_page_over):
		return
	var over := _page_over
	_page_over = null
	_page_shut = Engine.get_process_frames()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := over.create_tween()
	tw.tween_property(over, "modulate:a", 0.0, 0.16)
	tw.tween_callback(over.queue_free)
	Game.play("paper_shut", -7.0, 1.1)
	if screen == "lobby" and _base_tab == "story":
		refresh_lobby()                 # (it is not new any more)

func _task_row(g: Array) -> Control:
	var st := Game.task_state(g)
	var now := float(st[0])
	var target := float(st[1])
	var done := now >= target - 0.0001
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_tick_box(done))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	var l := _label(Game.task_text(g), 20, bold_font, PAPER_MUTED if done else PAPER_INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	if target > 1.0 and not done:
		var bar := _bar(INK_BLUE, 6)
		bar.add_theme_stylebox_override("background", _sb(Color(0.2, 0.15, 0.1, 0.12), 6, 0, 0))
		bar.value = clampf(now / target, 0.0, 1.0)
		col.add_child(bar)
	row.add_child(col)
	var right := ""
	if done:
		right = Game.t("story_done_all")
	elif target > 1.0:
		var kind := String(g[0])
		if kind == "kg" or kind == "best":
			right = "%s / %s" % [Game._num(snappedf(now * (Game.LB if Game.pounds() else 1.0), 0.1)), Game.fmt_weight(target)]
		else:
			right = "%d / %d" % [int(now), int(target)]
	var rl := _label(right, 17, mono_font, INK_RED if done else PAPER_MUTED)
	rl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(rl)
	return row

## A page finished: a card from the notebook with the reward and the next page. Queued, one at a time.
func story_card(done_idx: int) -> void:
	_story_queue.append(done_idx)
	if not _story_open:
		_next_story_card()

func _next_story_card() -> void:
	if _story_queue.is_empty():
		_story_open = false
		return
	_story_open = true
	# not in the middle of a night, a fade or the bus show: look again in a moment
	if cards_held or screen == "play" or screen == "pause" or (is_instance_valid(fade) and fade.color.a > 0.05):
		get_tree().create_timer(0.5).timeout.connect(_next_story_card)
		return
	var i: int = _story_queue.pop_front()
	var total := Game.CHAPTERS.size()
	var c := Game.chapter(i)
	var recapture := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if recapture:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var over := Control.new()
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(over)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.02, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.add_child(cc)
	var pp := _paper(34)
	var card: PanelContainer = pp[0]
	card.custom_minimum_size = Vector2(680, 0)
	cc.add_child(card)
	var v: VBoxContainer = pp[1]
	v.add_child(_label(Game.t("story_title").to_upper(), 14, caps_font, PAPER_MUTED))
	v.add_child(_label(Game.t("story_done_t"), 50, title_font, INK_RED))
	var done_l := _label("✓ " + Game.t("ch_" + String(c.id) + "_t"), 26, bold_font, PAPER_INK)
	v.add_child(done_l)
	var rw := HBoxContainer.new()
	rw.add_theme_constant_override("separation", 12)
	rw.add_child(HudIcon.make("coin", 40, bold_font))
	rw.add_child(_label("+" + Game.fmt_money(int(c.reward)), 40, title_font, Color(0.3, 0.45, 0.15)))
	v.add_child(rw)
	v.add_child(_gap(6))
	var next_t := ""
	var next_body := ""
	if i + 1 < total:
		var n := Game.chapter(i + 1)
		next_t = Game.t("story_next") % Game.t("ch_" + String(n.id) + "_t")
		next_body = Game.t("ch_" + String(n.id))
	else:
		next_t = Game.t("story_end_t")
		next_body = Game.t("story_end")
	var nt := _label(next_t, 22, bold_font, PAPER_INK)
	nt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nt.custom_minimum_size.x = 580
	v.add_child(nt)
	var nb := _label(next_body, 21, hand_font, INK_BLUE)
	nb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nb.custom_minimum_size.x = 580
	v.add_child(nb)
	v.add_child(_gap(8))
	var b := _button(Game.t("story_cont"), true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.custom_minimum_size = Vector2(260, 56)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	b.pressed.connect(func():
		var out_tw := create_tween()
		out_tw.tween_property(over, "modulate:a", 0.0, 0.2)
		out_tw.tween_callback(func():
			over.queue_free()
			if recapture and screen == "roam" and _story_queue.is_empty():
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			if screen == "lobby":
				refresh_lobby()
			_next_story_card()))
	# it lands on the table: in, a little turned, and settles
	over.modulate.a = 0.0
	card.pivot_offset = Vector2(340, 260)
	card.scale = Vector2(0.88, 0.88)
	card.rotation = -0.04
	var tw := create_tween().set_parallel(true)
	tw.tween_property(over, "modulate:a", 1.0, 0.25)
	tw.tween_property(card, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "rotation", 0.012, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Game.play("slide", -10.0, 1.3)
	Game.play("chime", -13.0)
	b.grab_focus.call_deferred()

## What each of us is good at: everybody learns for themselves, by picking.
func _tab_skill() -> void:
	var free := Game.skill_free()
	var got := Game.skill_points()
	var head := _label(Game.t("sk_free") % free if free > 0 else Game.t("sk_none"), 22, bold_font, GOLD if free > 0 else MUTED)
	_tab_box.add_child(head)
	if got < Game.SKILL_AT.size():
		var next := _label(Game.t("sk_next") % [int(Game.tally.get("picked", 0.0)), int(Game.SKILL_AT[got])], 17, body_font, MUTED)
		_tab_box.add_child(next)
	for id: String in Game.SKILLS:
		var lv := Game.skill_lv(id)
		var full := lv >= Game.SKILL_MAX
		var row := _info_row(Game.SKILL_ICON[id], Game.t("sk_" + id), Game.t("sk_" + id + "_d"), "" if full else Game.t("sk_learn"), free > 0 and not full,
			func():
				if Game.learn(id):
					Game.play("levelup", -14.0, 1.0 + 0.08 * Game.skill_lv(id))
					Net.update_look()
					refresh_lobby(), Game.t("sk_full"))
		# (the levels: filled and empty dots under the name)
		var dots := Control.new()
		dots.custom_minimum_size = Vector2(120, 18)
		dots.draw.connect(func():
			for i in Game.SKILL_MAX:
				var c := Vector2(9 + i * 24, 9)
				dots.draw_circle(c, 7.5, GOLD if i < lv else Color(1, 1, 1, 0.14))
				dots.draw_arc(c, 7.5, 0, TAU, 24, Color(0, 0, 0, 0.45), 1.5, true))
		var info := (row.get_child(0) as Container).get_child(1) as VBoxContainer
		info.add_child(dots)
		info.move_child(dots, 1)
		_tab_box.add_child(row)
	if Net.players.size() < 2:
		return
	# what the others are good at
	_tab_box.add_child(_gap(4))
	_tab_box.add_child(_label(Game.t("sk_others"), 16, caps_font, MUTED))
	for who in Net.players:
		if who == Net.me():
			continue
		var words: Array = []
		for id: String in Game.SKILLS:
			var n := Net.skill(who, id)
			if n > 0:
				words.append("%s %d" % [Game.t("sk_" + id), n])
		_tab_box.add_child(_info_row("people", Net.player_name(who), " · ".join(words) if not words.is_empty() else Game.t("sk_nothing"), "", false, Callable()))

func _tab_awards() -> void:
	var head := _label(Game.t("awards_info") % [Game.awards_got.size(), Game.AWARDS.size()], 18, body_font, MUTED)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size.x = 620
	_tab_box.add_child(head)
	# earned ones first, then the rest by how close they are
	var list: Array = []
	for i in Game.AWARDS.size():
		var a: Dictionary = Game.AWARDS[i]
		var got_k := 1.0 if Game.awards_got.has(a.id) else 0.0
		var frac := minf(1.0, float(Game.tally.get(a.stat, 0.0)) / Game.award_need(a))
		list.append([got_k * 10.0 + frac - i * 0.0001, a])
	list.sort_custom(func(x, y): return x[0] > y[0])
	list = list.map(func(x): return x[1])
	for a in list:
		var got: bool = Game.awards_got.has(a.id)
		var of := Game.award_need(a)
		var have := minf(float(Game.tally.get(a.stat, 0.0)), of)
		if String(a.stat) == "kg" and Game.pounds():
			# the text beside it says pounds, in round numbers
			of = float(a.lb)
			have = minf(have * Game.LB, of)
		var note := Game.t("award_got") if got else ("%s / %s" % [_short_num(have), _short_num(of)])
		var row := _info_row(String(a.icon), Game.t("aw_" + a.id), Game.t("aw_" + a.id + "_d"), "", false, Callable(), note, OK if got else MUTED)
		if not got:
			row.modulate = Color(1, 1, 1, 0.62)
		_tab_box.add_child(row)

func _short_num(v: float) -> String:
	return str(int(v)) if v >= 10.0 or is_equal_approx(v, roundf(v)) else ("%.1f" % v)

# --- character editor --------------------------------------------------------------------------

func _build_custom() -> void:
	custom_box = Control.new()
	custom_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	custom_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(custom_box)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _sb(PANEL, 18, 26))
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -720
	panel.offset_right = -60
	panel.offset_top = 60
	panel.offset_bottom = -60
	custom_box.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(_label(Game.t("customize"), 56, title_font))
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 12)
	nr.add_child(_label(Game.t("your_name"), 22, bold_font, MUTED))
	_name_edit = LineEdit.new()
	_name_edit.max_length = 16
	_name_edit.custom_minimum_size = Vector2(300, 50)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_changed.connect(func(t):
		Game.settings.name = t
		look_changed.emit())
	nr.add_child(_name_edit)
	var rnd := Button.new()
	rnd.text = Game.t("randomize")
	rnd.custom_minimum_size = Vector2(150, 50)
	rnd.pressed.connect(func():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		Game.settings.look = CharRig.random_look(rng)
		_fill_custom()
		look_changed.emit())
	nr.add_child(rnd)
	v.add_child(nr)
	v.add_child(_ready_row())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_custom_rows = VBoxContainer.new()
	_custom_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_custom_rows.add_theme_constant_override("separation", 8)
	scroll.add_child(_custom_rows)
	var done := _button(Game.t("done"), true)
	done.alignment = HORIZONTAL_ALIGNMENT_CENTER
	done.size_flags_horizontal = Control.SIZE_FILL
	done.pressed.connect(close_custom)
	v.add_child(done)
	# under the picker: how to see oneself from behind
	var turn := Flat.edged(_label(Game.t("c_turn"), 20, bold_font, Color(0.9, 0.9, 0.85)))
	turn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	turn.offset_left = 340
	turn.offset_right = 1010
	turn.offset_top = -72
	turn.offset_bottom = -36
	turn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_box.add_child(turn)

## Twelve pickers to take as they are; whatever one chooses below goes on from there.
var ready_ones: GridContainer
func _ready_row() -> Control:
	var room := MarginContainer.new()
	room.add_theme_constant_override("margin_bottom", 8)
	var g := GridContainer.new()
	ready_ones = g
	room.add_child(g)
	g.columns = 6
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	var sheet: Texture2D = load("res://assets/textures/szedok.png")
	var side := sheet.get_width() / 6
	for i in CharRig.READY.size():
		var pic := AtlasTexture.new()
		pic.atlas = sheet
		pic.region = Rect2(i % 6 * side, i / 6 * side, side, side)
		var b := Button.new()
		b.icon = pic
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = String(CharRig.READY[i][0])
		b.custom_minimum_size = Vector2(94, 94)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for st in [["normal", Color(1, 1, 1, 0.07)], ["hover", Color(1, 1, 1, 0.16)], ["pressed", Color(ACCENT, 0.55)], ["focus", Color(0, 0, 0, 0)]]:
			var sb := _sb(st[1], 10, 3)
			if st[0] == "focus":
				sb.set_border_width_all(2)
				sb.border_color = ACCENT
			b.add_theme_stylebox_override(st[0], sb)
		b.pressed.connect(func():
			var was := String(Game.settings.name).strip_edges()
			if was == "" or CharRig.READY.any(func(q: Array) -> bool: return q[0] == was):
				Game.settings.name = String(CharRig.READY[i][0])      # (who has a name of their own keeps it)
			Game.settings.look = CharRig.ready_look(i)
			_fill_custom()
			look_changed.emit())
		g.add_child(b)
	return room

## Kész, or Esc: what was chosen stays.
func close_custom() -> void:
	Game.settings.look = CharRig.sanitize(Game.settings.look)
	Game.save_settings()
	look_changed.emit()
	show_screen(_prev_screen)

func open_custom(from: String) -> void:
	_prev_screen = from
	_fill_custom()
	show_screen("custom")

func _fill_custom() -> void:
	_name_edit.text = String(Game.settings.name)
	for c in _custom_rows.get_children():
		c.queue_free()
	var look := CharRig.sanitize(Game.settings.look)
	Game.settings.look = look
	_swatch_row("c_skin", "skin", CharRig.SKINS)
	_choice_row("c_hair", "hair")
	_swatch_row("c_hair_color", "hair_color", CharRig.HAIR_COLORS)
	_choice_row("c_eyes", "eyes")
	_choice_row("c_nose", "nose")
	_choice_row("c_mouth", "mouth")
	_choice_row("c_brows", "brows")
	_choice_row("c_fh", "fh")
	_choice_row("c_hat", "hat")
	_swatch_row("c_hat_color", "hat_color", CharRig.PALETTE)
	_choice_row("c_top", "top")
	_swatch_row("c_top_color", "top_color", CharRig.PALETTE)
	_choice_row("c_bottom", "bottom")
	_swatch_row("c_bottom_color", "bottom_color", CharRig.PALETTE)
	_choice_row("c_feet", "feet")
	_swatch_row("c_feet_color", "feet_color", CharRig.PALETTE)
	_choice_row("c_acc", "acc")

func _row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := _label(Game.t(title), 20, bold_font, MUTED)
	l.custom_minimum_size.x = 190
	row.add_child(l)
	_custom_rows.add_child(row)
	return row

func _choice_row(title: String, key: String) -> void:
	var row := _row(title)
	var opts: Array = CharRig.OPTIONS[key]
	var val := Label.new()
	var prev := Button.new()
	prev.text = "‹"
	prev.custom_minimum_size = Vector2(50, 44)
	var next := Button.new()
	next.text = "›"
	next.custom_minimum_size = Vector2(50, 44)
	val.text = Game.opt(String(Game.settings.look[key]))
	val.add_theme_font_override("font", bold_font)
	val.add_theme_font_size_override("font_size", 22)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.custom_minimum_size.x = 250
	var step := func(d: int):
		var i: int = opts.find(Game.settings.look[key])
		i = (i + d + opts.size()) % opts.size()
		Game.settings.look[key] = opts[i]
		val.text = Game.opt(String(opts[i]))
		Game.play("click", -10.0, 1.1)
		look_changed.emit()
	prev.pressed.connect(step.bind(-1))
	next.pressed.connect(step.bind(1))
	row.add_child(prev)
	row.add_child(val)
	row.add_child(next)

func _swatch_row(title: String, key: String, colors: Array) -> void:
	var row := _row(title)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flow)
	var cur := Color.html(String(Game.settings.look[key]))
	for c in colors:
		var col: Color = c
		var b := Button.new()
		b.custom_minimum_size = Vector2(34, 34)
		var sel := col.is_equal_approx(cur) or col.to_html(false) == cur.to_html(false)
		var sb := _sb(col, 8, 0, 0)
		if sel:
			sb.border_color = Color.WHITE
			sb.set_border_width_all(3)
		else:
			# a faint edge, so dark swatches still show on the dark panel
			sb.border_color = Color(1, 1, 1, 0.2)
			sb.set_border_width_all(1)
		b.add_theme_stylebox_override("normal", sb)
		var hov := _sb(col.lightened(0.15), 8, 0, 0)
		hov.border_color = GOLD
		hov.set_border_width_all(2)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("pressed", hov)
		b.pressed.connect(func():
			Game.settings.look[key] = col.to_html(false)
			Game.play("click", -10.0, 1.2)
			look_changed.emit()
			_fill_custom.call_deferred())
		flow.add_child(b)

# --- settings and pause ------------------------------------------------------------------------

var _set_tab := "general"
var _set_pages := {}
var _set_tab_btns := {}
var _key_btns := {}
var _rebinding := ""
var _preset_opt: OptionButton

func _build_settings() -> void:
	var sp := _side_panel(860, false)
	settings_box = sp[0]
	settings_box.theme = _classic_theme()
	var v: VBoxContainer = sp[1]
	v.add_child(_label(Game.t("settings"), 64, title_font))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	v.add_child(tabs)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(800, 720)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var holder := VBoxContainer.new()
	holder.custom_minimum_size.x = 780
	sc.add_child(holder)
	_set_pages.clear()
	_set_tab_btns.clear()
	_key_btns.clear()
	_rebinding = ""
	for id in ["general", "graphics", "controls", "audio"]:
		var b := Button.new()
		b.text = Game.t("tab_" + id)
		b.custom_minimum_size = Vector2(170, 48)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(func():
			Game.play("click", -8.0)
			_show_set_tab(id))
		tabs.add_child(b)
		_set_tab_btns[id] = b
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 12)
		holder.add_child(page)
		_set_pages[id] = page
	_settings_general(_set_grid(_set_pages.general))
	_settings_graphics(_set_grid(_set_pages.graphics))
	_settings_controls(_set_grid(_set_pages.controls))
	_settings_audio(_set_grid(_set_pages.audio))
	var back := _button(Game.t("back"))
	back.add_theme_stylebox_override("normal", _sb(ACCENT, 10))
	back.add_theme_stylebox_override("hover", _sb(ACCENT.lightened(0.12), 10))
	back.add_theme_stylebox_override("pressed", _sb(ACCENT.darkened(0.15), 10))
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(func(): show_screen(_prev_screen))
	v.add_child(back)
	_show_set_tab(_set_tab)

func _show_set_tab(id: String) -> void:
	_set_tab = id
	_rebind_cancel()
	for k in _set_pages:
		(_set_pages[k] as Control).visible = k == id
		var b: Button = _set_tab_btns[k]
		var on: bool = k == id
		b.add_theme_stylebox_override("normal", _sb(ACCENT if on else Color(1, 1, 1, 0.08), 10))
		b.add_theme_stylebox_override("hover", _sb(ACCENT.lightened(0.1) if on else Color(1, 1, 1, 0.16), 10))

func _set_grid(page: VBoxContainer) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 28)
	g.add_theme_constant_override("v_separation", 8)
	page.add_child(g)
	return g

func _set_row(g: GridContainer, key: String, c: Control) -> Control:
	var l := _label(Game.t(key), 22)
	l.custom_minimum_size.x = 360
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g.add_child(l)
	g.add_child(c)
	return c

func _set_note(g: GridContainer, key: String) -> void:
	var l := _label(Game.t(key), 18, body_font, MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 760
	(g.get_parent() as Container).add_child(l)

func _set_opt(items: Array, sel: int, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(String(it))
	o.selected = clampi(sel, 0, items.size() - 1)
	o.custom_minimum_size = Vector2(380, 44)
	o.item_selected.connect(cb)
	return o

func _set_check(on: bool, cb: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.button_pressed = on
	c.toggled.connect(cb)
	return c

## A slider with its value written beside it; shown(x) gives that text.
func _set_slider(lo: float, hi: float, step: float, val: float, shown: Callable, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = step
	sl.value = val
	sl.custom_minimum_size = Vector2(300, 40)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(sl)
	var l := _label(shown.call(val), 20, bold_font, MUTED)
	l.custom_minimum_size.x = 70
	h.add_child(l)
	sl.value_changed.connect(func(x):
		l.text = shown.call(x)
		cb.call(x))
	return h

func _pct(x: float) -> String:
	return "%d%%" % roundi(x * 100.0)

## Sets one graphics value; a preset becomes "custom" when something in it changes by hand.
func _gfx_set(key: String, val) -> void:
	Game.settings[key] = val
	if key not in ["vsync", "max_fps", "auto_res"]:
		Game.settings.by_hand = true
	Game.preset_or_custom(key)
	Game.save_settings()
	Game.apply_graphics()
	if _preset_opt and is_instance_valid(_preset_opt):
		var i := Game.QUALITY.find(String(Game.settings.quality))
		_preset_opt.selected = i if i >= 0 else Game.QUALITY.size()

func _settings_general(g: GridContainer) -> void:
	var names := []
	for l in Game.LANGS:
		names.append(l[1])
	_set_row(g, "language", _set_opt(names, Game.lang_index(), func(i):
		Game.set_lang(Game.LANGS[i][0])
		rebuild()))
	_set_row(g, "fov", _set_slider(60.0, 100.0, 1.0, float(Game.settings.fov), func(x): return "%d°" % roundi(x), func(x):
		Game.settings.fov = x
		Game.save_settings()
		Game.settings_changed.emit()))
	_set_row(g, "bright", _set_slider(0.6, 1.6, 0.05, float(Game.settings.bright), _pct, func(x): _gfx_set("bright", x)))
	_set_row(g, "bob", _set_check(bool(Game.settings.bob), func(on):
		Game.settings.bob = on
		Game.save_settings()))
	var again := Button.new()
	again.text = Game.t("tut_again") if bool(Game.settings.get("tutorial_done", false)) else Game.t("tut_again_ok")
	again.disabled = not bool(Game.settings.get("tutorial_done", false))
	again.custom_minimum_size = Vector2(380, 44)
	again.pressed.connect(func():
		Game.settings.tutorial_done = false
		Game.save_settings()
		Game.play("click", -6.0)
		again.text = Game.t("tut_again_ok")
		again.disabled = true)
	_set_row(g, "tutorial", again)

func _settings_graphics(g: GridContainer) -> void:
	var qn := []
	for q in Game.QUALITY:
		qn.append(Game.t("q_" + q))
	qn.append(Game.t("q_custom"))
	var qi := Game.QUALITY.find(String(Game.settings.quality))
	_preset_opt = _set_opt(qn, qi if qi >= 0 else qn.size() - 1, func(i):
		if i >= Game.QUALITY.size():
			return
		Game.set_preset(Game.QUALITY[i])
		Game.settings.by_hand = true
		Game.save_settings()
		Game.apply_graphics()
		rebuild())
	_preset_opt.set_item_disabled(qn.size() - 1, true)
	_set_row(g, "quality", _preset_opt)
	var modes := ["windowed", "borderless", "fullscreen"]
	var sizes := [""]
	var scr := DisplayServer.screen_get_size() if DisplayServer.get_name() != "headless" else Vector2i(1920, 1080)
	for r in Game.RESOLUTIONS:
		var p := String(r).split("x")
		if int(p[0]) <= scr.x and int(p[1]) <= scr.y:
			sizes.append(r)
	var size_opt := _set_opt(sizes.map(func(r): return Game.t("win_auto") if r == "" else String(r).replace("x", " × ")),
		maxi(0, sizes.find(String(Game.settings.resolution))), func(i):
			Game.settings.resolution = sizes[i]
			Game.save_settings()
			Game.apply_settings())
	size_opt.disabled = String(Game.settings.window) != "windowed"
	_set_row(g, "window", _set_opt(modes.map(func(m): return Game.t("win_" + m)), maxi(0, modes.find(String(Game.settings.window))), func(i):
		Game.settings.window = modes[i]
		Game.save_settings()
		Game.apply_settings()
		size_opt.disabled = modes[i] != "windowed"))
	_set_row(g, "win_size", size_opt)
	_set_row(g, "vsync", _set_check(bool(Game.settings.vsync), func(on): _gfx_set("vsync", on)))
	_set_row(g, "max_fps", _set_opt(Game.FPS_CAPS.map(func(f): return Game.t("fps_none") if f == 0 else str(f)),
		maxi(0, Game.FPS_CAPS.find(int(Game.settings.max_fps))), func(i): _gfx_set("max_fps", Game.FPS_CAPS[i])))
	_set_row(g, "res_scale", _set_slider(0.5, 1.0, 0.05, float(Game.settings.res_scale), _pct, func(x): _gfx_set("res_scale", x)))
	_set_row(g, "auto_res", _set_check(bool(Game.settings.auto_res), func(on): _gfx_set("auto_res", on)))
	var aas := ["off", "fxaa", "taa", "msaa2", "msaa4"]
	var aan := [Game.t("off"), "FXAA", "TAA", "MSAA 2×", "MSAA 4×"]
	_set_row(g, "aa", _set_opt(aan, maxi(0, aas.find(String(Game.settings.aa))), func(i): _gfx_set("aa", aas[i])))
	var shn := [Game.t("off")]
	for i in range(1, 5):
		shn.append(Game.t("shq_%d" % i))
	_set_row(g, "shadows", _set_opt(shn, int(Game.settings.shadows), func(i): _gfx_set("shadows", i)))
	for k in ["ssao", "glow", "vfog", "fine_water"]:
		var key: String = k
		_set_row(g, key, _set_check(bool(Game.settings[key]), func(on): _gfx_set(key, on)))
	_set_row(g, "view", _set_slider(0.5, 1.0, 0.05, float(Game.settings.view), _pct, func(x): _gfx_set("view", x)))
	_set_row(g, "grass", _set_slider(0.25, 1.0, 0.05, float(Game.settings.grass), _pct, func(x): _gfx_set("grass", x)))
	_set_note(g, "next_map")

func _settings_controls(g: GridContainer) -> void:
	_set_row(g, "sensitivity", _set_slider(0.2, 2.5, 0.05, float(Game.settings.sens), func(x): return "%.2f" % x, func(x):
		Game.settings.sens = x
		Game.save_settings()))
	_set_row(g, "invert_y", _set_check(bool(Game.settings.invert_y), func(on):
		Game.settings.invert_y = on
		Game.save_settings()))
	for a in Game.REBIND:
		var act: String = a
		var b := Button.new()
		b.custom_minimum_size = Vector2(220, 42)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.add_theme_font_override("font", bold_font)
		b.pressed.connect(func():
			Game.play("click", -8.0)
			if _rebinding == act:
				_rebind_cancel()
			else:
				_rebind_start(act))
		_key_btns[act] = b
		_set_row(g, "act_" + act, b)
	_refresh_keys()
	var reset := _button(Game.t("reset_keys"))
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.pressed.connect(func():
		Game.reset_keys()
		_rebind_cancel())
	(g.get_parent() as Container).add_child(reset)
	_set_note(g, "keys_hint")

func _settings_audio(g: GridContainer) -> void:
	for s in [["volume", "volume", 0.0, 1.0], ["music", "music", 0.0, 1.0], ["voice_vol", "voice_vol", 0.0, 2.5]]:
		var key: String = s[1]
		_set_row(g, s[0], _set_slider(s[2], s[3], 0.01, float(Game.settings[key]), _pct, func(x):
			Game.settings[key] = x
			Game.save_settings()
			Game.apply_audio()))
	var modes := ["open", "ptt", "off"]
	_set_row(g, "voice", _set_opt(modes.map(func(m): return Game.t("voice_" + m)), maxi(0, modes.find(String(Game.settings.voice))), func(i):
		Game.settings.voice = modes[i]
		Game.save_settings()))
	if voice and Net.steam == null:                      # (Steam has its own page for it)
		var mics := Array(Voice.microphones())
		mics.erase("Default")
		mics.push_front("Default")
		var o := _set_opt(mics.map(func(m: String) -> String: return Game.t("mic_usual") if m == "Default" else m), maxi(0, mics.find(String(Game.settings.mic))), func(i: int):
			Game.settings.mic = mics[i]
			Game.save_settings())
		o.fit_to_longest_item = false
		o.clip_text = true
		_set_row(g, "mic", o)
		var tries := HBoxContainer.new()
		tries.add_theme_constant_override("separation", 16)
		var go := _button(Game.t("mic_go"))
		go.pressed.connect(voice.try_out)
		tries.add_child(go)
		var bar := MicBar.new()
		bar.voice = voice
		bar.font = body_font
		tries.add_child(bar)
		_set_row(g, "mic_try", tries)
	_set_note(g, "voice_hint")

## How loudly the microphone hears us while it is tried out, and what is happening just now.
class MicBar extends Control:
	var voice: Voice
	var font: Font
	var _k := 0.0
	var _mute := false                   # it has been tried, and there was nothing

	func _init() -> void:
		custom_minimum_size = Vector2(300, 66)

	func _process(dt: float) -> void:
		if not is_visible_in_tree():
			return
		if voice.trial == 1:
			_mute = false
		elif voice.trial == 2:
			_mute = voice.trial_heard < 0.05
		_k = lerpf(_k, voice.level if voice.trial == 1 else voice.level_of(Voice.OWN), 1.0 - exp(-dt * 18.0))
		custom_minimum_size.y = 96.0 if _mute else 66.0
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(0, 8, size.x, 14), Color(0, 0, 0, 0.35))
		draw_rect(Rect2(0, 8, size.x * clampf(_k, 0.0, 1.0), 14), Color(0.55, 0.74, 0.30))
		var s := ""
		if _mute:
			s = "mic_silent"
		elif voice.trial > 0:
			s = "mic_say" if voice.trial == 1 else "mic_back"
		if s != "":
			draw_multiline_string(font, Vector2(0, 42), Game.t(s), HORIZONTAL_ALIGNMENT_LEFT, size.x, 17, 4, MUTED)

func _refresh_keys() -> void:
	for a in _key_btns:
		var b: Button = _key_btns[a]
		if is_instance_valid(b):
			b.text = Game.t("press_key") if a == _rebinding else Game.key_label(a)

func _rebind_start(act: String) -> void:
	_rebinding = act
	_refresh_keys()

func _rebind_cancel() -> void:
	_rebinding = ""
	_refresh_keys()

## While a key button waits, the next key pressed becomes that action's key (Esc cancels).
func _input(e: InputEvent) -> void:
	if is_instance_valid(_page_over) and _page_t > 0.35:
		if e.is_action_pressed("interact") or e.is_action_pressed("ui_accept") or (e is InputEventMouseButton and e.pressed):
			get_viewport().set_input_as_handled()
			close_page()
			return
	if _rebinding == "" or not (e is InputEventKey) or not e.pressed or e.echo:
		return
	var k := e as InputEventKey
	get_viewport().set_input_as_handled()
	if k.keycode == KEY_ESCAPE or k.physical_keycode == KEY_ESCAPE:
		_rebind_cancel()
		return
	var code := int(k.physical_keycode) if k.physical_keycode != KEY_NONE else int(k.keycode)
	if code == KEY_NONE:
		return
	Game.bind_key(_rebinding, code)
	_rebind_cancel()

func _open_settings(from: String) -> void:
	_prev_screen = from
	show_screen("settings")

# --- the end of the festival, like a film ------------------------------------------------------------

var film_box: Control                # two black bars, and what is said between them
var _film_who: Label
var _film_what: Label
var _film_big: Label
var _film_by: Label
var _film_skip: Label
var _film_white: ColorRect
var _film_black: ColorRect
var _film_tw: Array = []

func _build_film() -> void:
	film_box = Control.new()
	film_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	film_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film_box.visible = false
	root.add_child(film_box)
	_film_black = ColorRect.new()
	_film_black.color = Color(0.008, 0.010, 0.014, 0.0)
	_film_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_film_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film_box.add_child(_film_black)
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0.008, 0.010, 0.014)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		if top:
			bar.offset_bottom = 110
		else:
			bar.offset_top = -160
		film_box.add_child(bar)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	v.offset_top = -148
	v.offset_bottom = -14
	v.offset_left = 220
	v.offset_right = -220
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film_box.add_child(v)
	_film_who = _label("", 20, caps_font, GOLD)
	_film_what = _label("", 34, bold_font)
	_film_what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for l: Label in [_film_who, _film_what]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var m := VBoxContainer.new()
	m.set_anchors_preset(Control.PRESET_CENTER)
	m.grow_horizontal = Control.GROW_DIRECTION_BOTH
	m.grow_vertical = Control.GROW_DIRECTION_BOTH
	m.alignment = BoxContainer.ALIGNMENT_CENTER
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film_box.add_child(m)
	_film_big = _shadowed(_label("", 76, hand_font))
	_film_big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_film_big.custom_minimum_size.x = 1240
	_film_big.add_theme_constant_override("outline_size", 14)
	_film_by = _shadowed(_label("", 34, hand_font, GOLD))
	for l: Label in [_film_big, _film_by]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.modulate.a = 0.0
		m.add_child(l)
	_film_skip = _label("", 17, body_font, MUTED)
	_film_skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_film_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_film_skip.offset_right = -36
	_film_skip.offset_top = 40
	film_box.add_child(_film_skip)
	_film_white = ColorRect.new()
	_film_white.color = Color(1.0, 0.98, 0.93, 0.0)
	_film_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_film_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film_box.add_child(_film_white)

func _film_clear() -> void:
	for t: Tween in _film_tw:
		if t and t.is_valid():
			t.kill()
	_film_tw.clear()
	if _film_who == null:
		return
	for l: Label in [_film_who, _film_what, _film_skip]:
		l.text = ""
	_film_big.modulate.a = 0.0
	_film_by.modulate.a = 0.0
	_film_white.color.a = 0.0
	_film_black.color.a = 0.0

func _film_tween() -> Tween:
	var t := create_tween()
	_film_tw.append(t)
	return t

## Somebody says something: who and what, along the bottom.
func film_say(who: String, words: String, secs: float) -> void:
	_film_who.text = who
	_film_what.text = words
	_film_what.modulate.a = 0.0
	_film_who.modulate.a = 0.0
	var t := _film_tween()
	for l: Label in [_film_who, _film_what]:
		t.parallel().tween_property(l, "modulate:a", 1.0, 0.25)
	t.tween_interval(maxf(1.0, secs - 0.4))
	t.tween_property(_film_what, "modulate:a", 0.0, 0.35)
	t.parallel().tween_property(_film_who, "modulate:a", 0.0, 0.35)

## A line across the middle of the picture, written by hand.
func film_words(words: String, by: String, secs: float) -> void:
	_film_big.text = words
	_film_by.text = by
	_film_by.visible = by != ""
	_film_big.modulate.a = 0.0
	_film_by.modulate.a = 0.0
	var t := _film_tween()
	t.tween_property(_film_big, "modulate:a", 1.0, 0.7)
	if by != "":
		t.tween_property(_film_by, "modulate:a", 1.0, 0.6)
	t.tween_interval(maxf(0.5, secs - 2.0))
	t.tween_property(_film_big, "modulate:a", 0.0, 0.7)
	t.parallel().tween_property(_film_by, "modulate:a", 0.0, 0.7)

func film_flash() -> void:
	_film_white.color.a = 1.0
	_film_tween().tween_property(_film_white, "color:a", 0.0, 0.9)

func film_dark(secs: float) -> void:
	_film_tween().tween_property(_film_black, "color:a", 1.0, secs)

func film_skip(text: String) -> void:
	_film_skip.text = text

func _build_pause() -> void:
	var sp := _side_panel()
	pause_box = sp[0]
	var v: VBoxContainer = sp[1]
	v.add_child(_label(Game.t("paused"), 80, title_font))
	var hint := _label(Game.t("pause_online"), 20, body_font, MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 560
	hint.name = "OnlineHint"
	v.add_child(hint)
	var r := _button(Game.t("resume"), true)
	r.pressed.connect(func(): resume.emit())
	v.add_child(r)
	var s := _button(Game.t("settings"))
	s.pressed.connect(func(): _open_settings("pause"))
	v.add_child(s)
	_tut_skip_btn = _button(Game.t("tut_skip"))
	_tut_skip_btn.pressed.connect(func():
		_tut_skip_btn.visible = false
		skip_tutorial.emit())
	_tut_skip_btn.visible = tut_shown()
	v.add_child(_tut_skip_btn)
	var m := _button(Game.t("main_menu"))
	m.pressed.connect(func(): leave.emit())
	v.add_child(m)
	var q := _button(Game.t("quit"))
	q.pressed.connect(func(): quit_game.emit())
	v.add_child(q)
	for b in [r, s, _tut_skip_btn, m, q]:
		(b as Button).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

# --- end of the night: the buyer's ticket and the gear shop --------------------------------------

func _build_end() -> void:
	end_box = Control.new()
	end_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(end_box)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.02, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_box.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_box.add_child(center)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 40)
	center.add_child(h)
	# the paper ticket
	var paper := PanelContainer.new()
	var psb := _sb(PAPER, 4, 34, 28)
	psb.shadow_color = Color(0, 0, 0, 0.5)
	psb.shadow_size = 18
	psb.shadow_offset = Vector2(6, 8)
	paper.add_theme_stylebox_override("panel", psb)
	paper.custom_minimum_size = Vector2(560, 0)
	paper.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	paper.rotation = -0.015
	h.add_child(paper)
	# the same paper grain as the notebook, and a torn edge along the bottom
	var grain := _grain_tex()
	paper.draw.connect(func():
		paper.draw_texture_rect(grain, Rect2(Vector2.ZERO, paper.size), true)
		var y := paper.size.y
		var pts := PackedVector2Array([Vector2(0, y - 2)])
		var x := 0.0
		var i := 0
		while x < paper.size.x:
			x = minf(x + 9.0, paper.size.x)
			pts.append(Vector2(x, y + (5.0 if i % 2 == 0 else -1.0)))
			i += 1
		pts.append(Vector2(paper.size.x, y - 2))
		paper.draw_colored_polygon(pts, PAPER))
	_ticket = VBoxContainer.new()
	_ticket.add_theme_constant_override("separation", 6)
	paper.add_child(_ticket)
	# the right column: what happened, cash and gear
	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(760, 0)
	h.add_child(right)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	right.add_child(v)
	_end_title = _label("", 52, title_font)
	v.add_child(_end_title)
	_end_sub = _label("", 22, body_font, MUTED)
	_end_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_sub.custom_minimum_size.x = 700
	v.add_child(_end_sub)
	_shop_cash = _label("", 30, bold_font, GOLD)
	v.add_child(_shop_cash)
	v.add_child(_label(Game.t("home_head"), 16, caps_font, MUTED))
	_home_list = VBoxContainer.new()
	_home_list.add_theme_constant_override("separation", 6)
	v.add_child(_home_list)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	_end_base = _button(Game.t("to_base"), true)
	_end_base.custom_minimum_size.x = 200
	_end_base.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_base.pressed.connect(func(): go_base.emit())
	row.add_child(_end_base)
	_end_next = _button("")
	_end_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_end_next.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_next.pressed.connect(func(): next_night.emit())
	row.add_child(_end_next)
	_end_wait = _label(Game.t("wait_host"), 22, bold_font, GOLD)
	_end_wait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_end_wait)
	var mm := _button(Game.t("main_menu"))
	mm.custom_minimum_size.x = 230
	mm.alignment = HORIZONTAL_ALIGNMENT_CENTER
	mm.pressed.connect(func(): leave.emit())
	row.add_child(mm)

func _ticket_line(a: String, b: String, strong := false, col := PAPER_INK) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	var l := _label(a, 21 if not strong else 24, bold_font if strong else mono_font, col)
	r.add_child(l)
	var dots := _label("·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·  ·", 16, body_font, Color(col, 0.35))
	dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dots.clip_text = true
	r.add_child(dots)
	r.add_child(_label(b, 21 if not strong else 26, bold_font, col))
	_ticket.add_child(r)

## d: the night's numbers from the host.
func show_end(d: Dictionary) -> void:
	_last_ticket = d
	for c in _ticket.get_children():
		c.queue_free()
	var head := _label(Game.t("ticket"), 30, caps_font, PAPER_INK)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ticket.add_child(head)
	var sub := _label("%s  ·  %s" % [Maps.title(String(d.get("map", "szel"))), String(d.get("date", ""))], 18, body_font, Color(PAPER_INK, 0.7))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ticket.add_child(sub)
	_ticket.add_child(_rule())
	_ticket_line(Game.t("t_price") % Game.fmt_price(float(d.price)), "")
	_ticket_line("%s  %s" % [Game.t("t_legal"), Game.fmt_kg(float(d.kg))], Game.fmt_money(int(d.pay)))
	if int(d.get("late_cut", 0)) > 0:
		_ticket_line(Game.t("t_late"), "−" + Game.fmt_money(int(d.late_cut)), false, Color(0.6, 0.12, 0.08))
	if int(d.clean) > 0:
		_ticket_line(Game.t("t_clean"), "+" + Game.fmt_money(int(d.clean)), false, Color(0.1, 0.42, 0.16))
	if int(d.goal_pay) > 0:
		_ticket_line(Game.t("t_goal"), "+" + Game.fmt_money(int(d.goal_pay)), false, Color(0.1, 0.42, 0.16))
	_ticket.add_child(_rule())
	_ticket_line(Game.t("t_total"), Game.fmt_money(int(d.total)), true)
	_ticket.add_child(_gap(6))
	var sq := _label(Game.t("t_squashed") % int(d.squashed), 18, body_font, Color(PAPER_INK, 0.75))
	_ticket.add_child(sq)
	# the night's titles: who picked most, who the deer liked, who sat in the mud
	var titles: Array = d.get("titles", [])
	if not titles.is_empty():
		_ticket.add_child(_gap(4))
		_ticket.add_child(_label(Game.t("t_titles"), 17, caps_font, Color(0.55, 0.3, 0.08)))
		for tt in titles:
			if typeof(tt) != TYPE_ARRAY or tt.size() < 3:
				continue
			var id := String(tt[0])
			var val: Variant = Game.fmt_kg(float(tt[2])) if id == "trader" else int(tt[2])
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			row.add_child(_label("★ " + Game.t("tt_" + id), 18, bold_font, Color(0.45, 0.22, 0.05)))
			row.add_child(_label(Game.one(Game.t("td_" + id) % [String(tt[1]), val], int(tt[2])), 17, body_font, Color(PAPER_INK, 0.8)))
			_ticket.add_child(row)
	# the night of the festival: how it went with the golden snail
	match String(d.get("fest", "")):
		"stage", "out":
			var fl := _label(Game.t("t_fest_" + String(d.fest)), 18, bold_font, Color(0.50, 0.30, 0.02))
			fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			fl.custom_minimum_size.x = 480
			_ticket.add_child(fl)
		"sold":
			_ticket_line(Game.t("t_fest_sold"), "+" + Game.fmt_money(Village.OFFER), false, Color(0.50, 0.30, 0.02))
	# rare finds go home to the base; the garden grows; the kept snails may have young
	var found: Array = d.get("found", [])
	var home: Dictionary = d.get("home", {})
	for f in found:
		var fl := _label(Game.t("t_found") % [Snail.species_name(int(f[0])), String(f[2])], 18, bold_font, Color(0.1, 0.32, 0.42))
		_ticket.add_child(fl)
	if int(home.get("ranch", 0)) > 0:
		_ticket_line(Game.t("t_ranch") % Game.fmt_kg(Game.RANCH_KG), "+" + Game.fmt_money(int(home.ranch)), false, Color(0.1, 0.42, 0.16))
	if int(home.get("sold_pay", 0)) > 0:
		_ticket_line(Game.t("t_rare_sold") % (home.sold as Array).size(), "+" + Game.fmt_money(int(home.sold_pay)), false, Color(0.1, 0.42, 0.16))
	var hl: Array = []
	if int(home.get("harvest", 0)) > 0:
		hl.append(Game.t("t_harvest") % int(home.harvest))
	if int(home.get("paprika", 0)) > 0:
		hl.append(Game.t("t_paprika"))
	if (home.get("born", []) as Array).size() > 0:
		hl.append(Game.t("t_born") % (home.born as Array).size())
	if int(home.get("hungry", 0)) > 0:
		hl.append(Game.t("t_hungry") % int(home.hungry))
	if not hl.is_empty():
		var hlab := _label("  ·  ".join(hl), 17, body_font, Color(PAPER_INK, 0.75))
		hlab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hlab.custom_minimum_size.x = 480
		_ticket.add_child(hlab)
	# a rubber stamp, slightly crooked (containers straighten their children, so it sits in a plain holder)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 96)
	_ticket.add_child(holder)
	var ink := Color(0.72, 0.12, 0.1, 0.78)
	var stamp := PanelContainer.new()
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(0, 0, 0, 0)
	ssb.border_color = ink
	ssb.set_border_width_all(4)
	ssb.set_corner_radius_all(8)
	ssb.content_margin_left = 16
	ssb.content_margin_right = 16
	ssb.content_margin_top = 2
	ssb.content_margin_bottom = 2
	stamp.add_theme_stylebox_override("panel", ssb)
	stamp.add_child(_label(Game.t("stamp"), 40, caps_font, ink))
	holder.add_child(stamp)
	stamp.position = Vector2(250, 18)
	stamp.rotation = -0.14
	# right side
	var season_end := bool(d.get("season_end", false))
	_end_title.text = Game.t("season_over_t") if season_end else Game.t("night_end")
	var s := ""
	if season_end:
		s = Game.t("season_over") % Game.fmt_weight(float(d.get("season_kg", 0.0)))
		if bool(d.get("gold_left", false)):
			s += "\n" + Game.t("fest_again")
	else:
		s = Game.t("goal_line_done") if bool(d.goal_done) else Game.t("goal_line_missed")
		s = s % Game.goal_text(d.goal)
	_end_sub.text = s
	var next_label := Game.t("next_season") % Game.season if season_end else Game.t("next_night") % Game.date_text()
	_end_next.text = next_label
	# with the bailiff in the yard nobody slips off without going home first
	_end_next.visible = Net.is_host() and not bool(Game.debt.due)
	_end_base.visible = Net.is_host()
	_end_base.size_flags_horizontal = Control.SIZE_FILL if _end_next.visible else Control.SIZE_EXPAND_FILL
	_end_wait.visible = not Net.is_host()
	fill_home()
	show_screen("end")
	if Net.is_host():
		_end_base.grab_focus()

var _load_snail: Node2D
var _load_trail: Node2D
var _load_tip: Label
var _load_t0 := 0
const LOAD_W := 560.0

## The card shown while a place is built: the place's name, a snail crawling along a slime trail
## as the build goes on, and a tip. Everything that moves is a Node2D, so it moves even while the
## build keeps the main loop busy (see Game.build_step).
func _build_loading() -> void:
	_loading = ColorRect.new()
	(_loading as ColorRect).color = Color(0.03, 0.035, 0.035, 1.0)
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.visible = false
	root.add_child(_loading)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(c)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	c.add_child(v)
	_loading_lbl = _label("", 72, title_font, Color(1.0, 0.93, 0.8))
	_loading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_loading_lbl)
	var sub := _label(Game.t("loading"), 22, body_font, MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	# room for the trail; the Node2Ds hang off this spacer
	var lane := Control.new()
	lane.custom_minimum_size = Vector2(LOAD_W + 80.0, 90)
	v.add_child(lane)
	var track := Line2D.new()
	track.points = PackedVector2Array([Vector2(40, 66), Vector2(40 + LOAD_W, 66)])
	track.width = 4.0
	track.default_color = Color(1, 1, 1, 0.08)
	track.begin_cap_mode = Line2D.LINE_CAP_ROUND
	track.end_cap_mode = Line2D.LINE_CAP_ROUND
	lane.add_child(track)
	_load_trail = Node2D.new()
	_load_trail.position = Vector2(40, 66)
	lane.add_child(_load_trail)
	var slime := Line2D.new()
	slime.points = PackedVector2Array([Vector2(0, 0), Vector2(LOAD_W, 0)])
	slime.width = 6.0
	slime.default_color = Color(0.75, 0.85, 0.8, 0.45)
	_load_trail.add_child(slime)
	_load_trail.scale = Vector2(0.001, 1)
	_load_snail = _snail_figure()
	_load_snail.position = Vector2(40, 66)
	_load_snail.scale = Vector2(1.4, 1.4)
	lane.add_child(_load_snail)
	_load_tip = _label("", 24, body_font, Color(1.0, 0.93, 0.8, 0.8))
	_load_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_load_tip.custom_minimum_size.x = 760
	v.add_child(_load_tip)

## A little snail made of flat shapes, facing right, its foot on y = 0.
func _snail_figure() -> Node2D:
	var n := Node2D.new()
	var foot := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 25:
		var u := i / 24.0
		var x := lerpf(-46.0, 34.0, u)
		var h := 9.0 + 9.0 * sin(u * PI * 0.9) + (8.0 if u > 0.78 else 0.0) * (u - 0.78) / 0.22
		pts.append(Vector2(x, -h))
	pts.append(Vector2(40, -8))
	pts.append(Vector2(38, 0))
	pts.append(Vector2(-52, 0))
	foot.polygon = pts
	foot.color = Color(0.78, 0.66, 0.5)
	foot.antialiased = true
	n.add_child(foot)
	for side in [-1.0, 1.0]:
		var stalk := Line2D.new()
		stalk.points = PackedVector2Array([Vector2(30, -14), Vector2(36 + side * 4.0, -34), Vector2(40 + side * 7.0, -44)])
		stalk.width = 4.0
		stalk.default_color = Color(0.72, 0.6, 0.45) if side > 0 else Color(0.62, 0.5, 0.37)
		stalk.begin_cap_mode = Line2D.LINE_CAP_ROUND
		stalk.end_cap_mode = Line2D.LINE_CAP_ROUND
		n.add_child(stalk)
		var eye := Polygon2D.new()
		var ep := PackedVector2Array()
		for i in 10:
			ep.append(Vector2(40 + side * 7.0, -45) + Vector2.from_angle(TAU * i / 10.0) * 3.4)
		eye.polygon = ep
		eye.color = Color(0.18, 0.13, 0.1)
		n.add_child(eye)
	var shell := Polygon2D.new()
	var sp := PackedVector2Array()
	for i in 32:
		sp.append(Vector2(-10, -30) + Vector2.from_angle(TAU * i / 32.0) * 27.0)
	shell.polygon = sp
	shell.color = Color(0.56, 0.37, 0.2)
	shell.antialiased = true
	n.add_child(shell)
	var spiral := Line2D.new()
	var spp := PackedVector2Array()
	for i in 60:
		var a := -i * 0.24
		spp.append(Vector2(-10, -30) + Vector2.from_angle(a) * (23.0 * (1.0 - i / 64.0)))
	spiral.points = spp
	spiral.width = 3.0
	spiral.default_color = Color(0.36, 0.22, 0.12)
	n.add_child(spiral)
	var shine := Polygon2D.new()
	var shp := PackedVector2Array()
	for i in 12:
		shp.append(Vector2(-20, -44) + Vector2(cos(TAU * i / 12.0) * 7.0, sin(TAU * i / 12.0) * 3.5))
	shine.polygon = shp
	shine.color = Color(1, 0.95, 0.85, 0.35)
	shine.rotation = 0.0
	n.add_child(shine)
	return n

func show_loading(title: String) -> void:
	if _loading == null:
		return
	_loading_lbl.text = title
	_load_tip.text = Game.t("tip_%d" % randi_range(1, 16))
	_load_t0 = Time.get_ticks_msec()
	_loading_progress(0.0)
	_loading.visible = true
	Game.build_tick = _loading_progress

func hide_loading() -> void:
	if _loading:
		_loading.visible = false
	if Game.build_tick == Callable(_loading_progress):
		Game.build_tick = Callable()

func _loading_progress(f: float) -> void:
	if _load_snail == null:
		return
	f = clampf(f, 0.0, 1.0)
	var t := (Time.get_ticks_msec() - _load_t0) / 1000.0
	_load_trail.scale = Vector2(maxf(0.001, f), 1.0)
	_load_snail.position.x = 40.0 + LOAD_W * f
	# a slow stretch-and-gather as it crawls
	_load_snail.scale = Vector2(1.0 + 0.06 * sin(t * 5.0), 1.0 - 0.04 * sin(t * 5.0)) * 1.4

func _rule() -> Control:
	var r := ColorRect.new()
	r.color = Color(PAPER_INK, 0.35)
	r.custom_minimum_size = Vector2(0, 2)
	return r

## What the money is good for, and who is waiting for it at home.
func fill_home() -> void:
	if _home_list == null:
		return
	_shop_cash.text = Game.t("cash") % Game.fmt_money(Game.money)
	for c in _home_list.get_children():
		c.queue_free()
	if not Village.debt_settled():
		var n := int(Game.debt.paid) + 1
		var sum := Game.fmt_money(Village.instalment())
		var k := Village.nights_left()
		var text := Game.t("home_vegh_due") % [n, sum]
		if not bool(Game.debt.due):
			text = Game.t("debt_next_1") % [n, sum] if k == 1 else Game.t("debt_next") % [k, n, sum]
		_home_list.add_child(_info_row("danger" if bool(Game.debt.due) else "coin", Game.t("home_vegh"), text, "", false, Callable()))
	# the cheapest thing still to be had from the master, and in the village
	var best := []
	for u in Game.UPGRADES:
		var c := Game.upgrade_cost(u.id)
		if c >= 0 and String(Game.debt.seized) != u.id and (best.is_empty() or c < int(best[1])):
			best = [Game.upgrade_title(u.id), c]
	if not best.is_empty():
		_home_list.add_child(_info_row("bucket", Game.t("home_work"), _can_or_need(best[0], best[1]), "", false, Callable()))
	best = []
	for r: Dictionary in Village.REPAIRS:
		var c := Village.repair_cost(r.id)
		if c >= 0 and (best.is_empty() or c < int(best[1])):
			best = [Game.t("v_" + String(r.id)), c]
	if not best.is_empty():
		_home_list.add_child(_info_row("house", "Snail Hollow", _can_or_need(best[0], best[1]), "", false, Callable()))

func _can_or_need(what: String, cost: int) -> String:
	if Game.money >= cost:
		return Game.t("home_can") % ("%s (%s)" % [what, Game.fmt_money(cost)])
	return Game.t("home_need") % [what, Game.fmt_money(cost - Game.money)]

## While the mouse is on this row (or its button has the focus) the lobby's camera looks at that.
func _looks_at(row: Control, view: String) -> void:
	var look := func(): base_view.emit(view)
	row.mouse_entered.connect(look)
	for b: Button in row.find_children("*", "Button", true, false):
		b.mouse_entered.connect(look)
		b.focus_entered.connect(look)

## What the master in the shed has for sale: of each kind the next one. While the mouse is on something the
## camera goes to where it hangs, and he says what it is good for.
func _fill_upgrades(list: VBoxContainer) -> void:
	var tip := _label(Game.keys_in(Game.t("shop_tip")), 18, body_font, MUTED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 620
	list.add_child(tip)
	for u in Game.UPGRADES:
		var id: String = u.id
		var l: int = Game.lv[id]
		var top := Game.steps_of(id)
		var step := mini(l + 1, top)
		var cost := Game.upgrade_cost(id)
		var held := String(Game.debt.seized) == id
		var can := cost >= 0 and Game.money >= cost and not held
		var bg := PanelContainer.new()
		var sb := _sb(Color(1, 1, 1, 0.075 if can else 0.045), 14, 14, 10)
		if can:
			sb.border_width_left = 4
			sb.border_color = GOLD
		bg.add_theme_stylebox_override("panel", sb)
		var row := Flat.row(16)
		bg.add_child(row)
		var plate := PanelContainer.new()
		plate.add_theme_stylebox_override("panel", _sb(Color(0, 0, 0, 0.30), 12, 9, 8))
		plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(HudIcon.make(Game.step_icon(id, step), 50, bold_font))
		row.add_child(plate)
		var info := Flat.col(4)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(info)
		var head := Flat.row(12)
		head.add_child(_label(Game.step_name(id, step), 24, bold_font))
		head.add_child(Flat.Dots.new(l, top))
		info.add_child(head)
		var stats := HFlowContainer.new()
		stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stats.add_theme_constant_override("h_separation", 20)
		stats.add_theme_constant_override("v_separation", 0)
		for r in Game.step_rows(id, step):
			stats.add_child(_stat_chip(String(r[0]), String(r[1]), String(r[2]), r[3]))
		info.add_child(stats)
		if cost < 0:
			var done := Flat.row(8)
			done.custom_minimum_size.x = 168
			done.alignment = BoxContainer.ALIGNMENT_CENTER
			done.add_child(HudIcon.make("check", 24, bold_font))
			done.add_child(_label(Game.t("shop_ours"), 20, bold_font, OK))
			row.add_child(done)
		else:
			var b := _button(Game.t("seized_note") if held else Game.fmt_money(cost), can)
			b.custom_minimum_size = Vector2(168, 52)
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.disabled = not can
			if held:
				b.add_theme_color_override("font_disabled_color", BAD)
			b.pressed.connect(func(): buy.emit(id))
			row.add_child(b)
		list.add_child(bg)
		_looks_at(bg, "shed_" + id)

## "Fits in it 1,0 kg › 1,6 kg" in small print; with nothing to compare just the words. worse: the price of it.
func _stat_chip(words: String, a: String, b: String, worse := false) -> Control:
	var h := Flat.row(7)
	if a == "" and b == "":
		h.add_child(_label(words, 17, body_font, MUTED))
		return h
	h.add_child(_label(words, 17, body_font, MUTED))
	if a != b:
		h.add_child(_label(a, 17, bold_font, MUTED))
		h.add_child(Flat.To.new())
	h.add_child(_label(b, 18, bold_font, INK if a == b else (WORSE if worse else OK.lightened(0.2))))
	return h

# --- screens -----------------------------------------------------------------------------------

func show_screen(s: String) -> void:
	screen = s
	close_page()
	if hud == null:
		return
	hud.visible = s == "play"
	home.visible = s == "roam"
	news.place(s)
	menu_box.visible = s == "menu"
	join_box.visible = s == "join"
	lobby_box.visible = s == "lobby"
	custom_box.visible = s == "custom"
	settings_box.visible = s == "settings"
	pause_box.visible = s == "pause"
	end_box.visible = s == "end"
	film_box.visible = s == "film"
	if s != "film":
		_film_clear()
	match s:
		"menu":
			_refresh_menu()
			_solo_btn.grab_focus.call_deferred()
		"join":
			_join_status.text = ""
			_ip_edit.grab_focus.call_deferred()
		"lobby":
			set_base_tab(_base_tab)
		"pause":
			var hint := pause_box.find_child("OnlineHint", true, false)
			if hint:
				(hint as Control).visible = Net.is_online()
			(pause_box.find_children("*", "Button", true, false)[0] as Button).grab_focus.call_deferred()
	screen_changed.emit(s)

# --- while we play: NightHud, HomeHud and News draw it, these hand things on ------------------

func update_hud(k: float, time_left: float, player: Player, hint: String) -> void:
	if hud == null or not hud.visible:
		return
	hud.cam = cam
	hud.update(k, time_left, player, hint, get_process_delta_time())
	_update_tut_mark()

func set_weather(rain: float, snails: int, sky := Vector2.ZERO) -> void:
	hud.set_weather(rain, snails, sky)

## The errands under way (Errands.lines), on whichever display is up.
func set_errands(all: Array) -> void:
	if hud == null:
		return
	if hud.visible:
		hud.errands.show_lines(all)
	elif home.visible:
		home.errands.show_lines(all)

## A lost thing not far from us (INF: none).
func set_errand_mark(at: Vector3, what: String, me: Vector3) -> void:
	if hud == null:
		return
	hud.set_thing_mark(at, what, me)
	home.set_thing_mark(at, what, me)

func set_mic(on: bool, level: float) -> void:
	hud.set_mic(on, level)

## Who is where with their bucket: [name, how full, talking].
func set_team(rows: Array) -> void:
	hud.set_team(rows)

func set_pockets(lettuce: int, cans: int) -> void:
	hud.set_pockets(lettuce, cans)

func set_goal(g: Dictionary) -> void:
	_goal = g
	hud.set_goal(g)

func update_goal(progress: float, done: bool, failed: bool) -> void:
	hud.update_goal(progress, done, failed)

func set_tutorial(d: Dictionary) -> void:
	hud.set_tutorial(d)
	if _tut_skip_btn:
		_tut_skip_btn.visible = not d.is_empty()

## The first night's lesson is on the screen.
func tut_shown() -> bool:
	return hud != null and hud._tut.visible

func set_fest(fest: FestNight, player: Player) -> void:
	hud.set_fest(fest, player)

func got(sp: int, mm: float, pay: int, who := "") -> void:
	hud.got(sp, mm, pay, who)

## A word at the bottom of the menus and at home (out picking, the display's own line says it).
func tell(text: String, secs := 5.0) -> void:
	news.tell(text, secs)

func banner(kind: String, title: String, sub: String) -> void:
	news.banner(kind, title, sub)

func show_intro(title: String, sub: String) -> void:
	news.show_intro(title, sub)

## Talking with somebody (talk.gd): the display makes room for it.
func talk_on(on: bool) -> void:
	hud.hushed = on
	news.hushed = on
	home.hush(on)

func set_roam_prompt(text: String) -> void:
	home.set_prompt(text)

func fade_to(a: float, d := 0.4) -> Tween:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", a, d)
	return tw

func _process(dt: float) -> void:
	_page_t += dt
	if _say_card:
		_tick_say(dt)
