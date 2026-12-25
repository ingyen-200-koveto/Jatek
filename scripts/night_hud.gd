class_name NightHud
extends Control
## The display while picking, flat and quiet so the dark field stays in view: the night on its way from
## dusk to dawn along the top, the job on the left, the money on the right with whatever has just gone
## into the bucket under it, and what we carry in a row of slots along the bottom.

const SLOT := 76.0
const NIGHT := Vector2(560, 84)
const TICK_SECS := 3.4                 # how long a line about a picked snail stays
const TICK_ROWS := 5
const SKY_LOW := Color(1.0, 0.36, 0.28)
const KIT_ICONS := {"tea": "tea", "kolomp": "cowbell", "talp": "sole", "paprikas": "pot"}

var ui: UI
var cam: Camera3D

var _night: Control
var _k := 0.0                          # 0 dusk .. 1 dawn
var _left := 300.0
var _clock: Label
var _date: Label
var _sky: Label
var _sky_icon: HudIcon

var _purse: Flat.Purse

var _job: PanelContainer
var _job_head: Label
var _job_pay: Label
var _job_text: Label
var _job_bar: ProgressBar
var _job_count: Label
var _job_row: Control
var _goal := {}
var _job_state := ""
var _job_done_t := 0.0

var _tut: PanelContainer
var _tut_no: Label
var _tut_badge: PanelContainer
var _tut_head: Label
var _tut_text: Label
var _tut_count: Label
var _tut_foot: Label
var _tut_shown := ""

var _ticks: VBoxContainer
var _tick_rows: Array = []             # [{row, sp, n, g, pay, t, words, sum}]

var _bar_box: HBoxContainer
var _slots := {}                       # id -> Slot
var _fx_box: HBoxContainer
var _fx := {}                          # mushroom kind -> its little clock
var _kit_shown := "~"
var _hint_box: PanelContainer
var _hint: Label
var _hint_a := 0.0

var _aim: Flat.Aim
var _prompt: Flat.Prompt
var _team: VBoxContainer
var _team_box: PanelContainer
var _mic: HudIcon
var _gold: PanelContainer
var _marks := {}
var _mark_off := {}               # how far each has moved out of another one's way

var _deal_box: Control
var _deal_bar: ProgressBar

## One thing we carry: its picture, the key that uses it, and how much there is of it.
class Slot extends Control:
	var hud: NightHud
	var icon: HudIcon
	var key := ""                      # the action whose key stands in the corner
	var words := ""                    # what is written on it
	var small := ""
	var fill := -1.0                   # 0..1: a bar along the bottom (-1: none)
	var fill_col := Color.WHITE
	var on := false                    # lit up
	var dim := false
	var pulse := 0.0
	var _was := ""

	func _init(h: NightHud, kind: String, wide := 0.0) -> void:
		hud = h
		custom_minimum_size = Vector2(SLOT + wide, SLOT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon = HudIcon.make(kind, 44.0, h.ui.bold_font)
		icon.position = Vector2(16, 16) if wide <= 0.0 else Vector2(14, 13)
		icon.size = Vector2(44, 44)
		add_child(icon)

	func set_icon(k: String) -> void:
		if icon.kind != k:
			icon.set_kind(k)

	## Draws itself again only if something on it has changed.
	func refresh() -> void:
		var now := "%s|%s|%s|%.3f|%s|%s|%.2f|%s" % [Game.key_label(key) if key != "" else "", words, small, fill, on, dim, pulse, fill_col.to_html()]
		if now != _was:
			_was = now
			icon.modulate = Color(1, 1, 1, 0.38) if dim else Color.WHITE
			queue_redraw()

	func _process(dt: float) -> void:
		if pulse > 0.0:
			pulse = maxf(0.0, pulse - dt * 3.2)
			refresh()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Flat.GLASS.lerp(Color(UI.ACCENT, 0.75), pulse * 0.55)
		bg.set_corner_radius_all(16)
		if on:
			bg.border_color = Color(UI.GOLD, 0.85)
			bg.set_border_width_all(2)
		draw_style_box(bg, r)
		if key != "":
			_cap(Vector2(7, 7), Game.key_label(key))
		var f := hud.ui.bold_font
		if size.x > SLOT + 1.0:
			# the bucket: how much is in it, large, and how much it holds
			draw_string(hud.ui.title_font, Vector2(72, 40), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, UI.INK if fill < 0.985 else Color(1.0, 0.72, 0.52))
			var w := hud.ui.title_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
			draw_string(f, Vector2(78 + w, 40), small, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UI.MUTED)
		elif words != "":
			Flat.words(self, f, Vector2(size.x - 9.0 - f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, size.y - 9.0), words, 20, UI.INK if not dim else UI.MUTED)
		if fill >= 0.0:
			var x0 := 74.0 if size.x > SLOT + 1.0 else 12.0
			var y := size.y - 21.0 if size.x > SLOT + 1.0 else size.y - 11.0
			var bar := Rect2(x0, y, size.x - x0 - 16.0, 7.0)
			Flat.box(self, bar, Color(1, 1, 1, 0.13))
			if fill > 0.004:
				Flat.box(self, Rect2(bar.position, Vector2(maxf(7.0, bar.size.x * clampf(fill, 0.0, 1.0)), bar.size.y)), fill_col)

	func _cap(at: Vector2, k: String) -> void:
		var f := hud.ui.bold_font
		var w := maxf(20.0, f.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 10.0)
		Flat.box(self, Rect2(at, Vector2(w, 19)), Color(UI.INK, 0.55 if dim else 0.92), 5)
		draw_string(f, at + Vector2(0, 14.5), k, HORIZONTAL_ALIGNMENT_CENTER, w, 13, Flat.KEY_INK)

## A mushroom at work, or something from the shop that lasts all night: its picture in a ring that runs down.
class Ring extends Control:
	var hud: NightHud
	var k := 1.0
	var secs := -1
	var icon: HudIcon

	func _init(h: NightHud, kind: String) -> void:
		hud = h
		custom_minimum_size = Vector2(50, 50)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon = HudIcon.make(kind, 30.0, h.ui.bold_font)
		icon.position = Vector2(10, 10)
		icon.size = Vector2(30, 30)
		add_child(icon)

	func put(left: float, whole: float) -> void:
		k = clampf(left / maxf(0.1, whole), 0.0, 1.0)
		secs = int(ceil(left))
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 24.0, Flat.GLASS)
		if secs >= 0:
			draw_arc(c, 22.0, -PI / 2, -PI / 2 + TAU * k, 40, UI.FX_COL, 3.0, true)
			var f := hud.ui.bold_font
			var t := str(secs)
			var at := Vector2(c.x - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x * 0.5, size.y + 1.0)
			Flat.words(self, f, at, t, 14, UI.INK)

func build(u: UI) -> void:
	ui = u
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the corners of the picture a little darker
	var vig := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.0))
	g.set_color(1, Color(0, 0, 0, 0.42))
	g.add_point(0.6, Color(0, 0, 0, 0.0))
	gt.gradient = g
	vig.texture = gt
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig)
	_build_night()
	_build_left()
	_build_right()
	_build_bottom()
	_build_middle()

# --- the night, from dusk to dawn ----------------------------------------------------------------

func _build_night() -> void:
	_night = Control.new()
	_night.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_night.offset_left = -NIGHT.x * 0.5
	_night.offset_right = NIGHT.x * 0.5
	_night.offset_top = 20
	_night.offset_bottom = 20 + NIGHT.y
	_night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_night.draw.connect(_draw_night)
	add_child(_night)
	_clock = Flat.edged(ui._label("", 26, ui.title_font))
	_clock.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_clock.offset_top = 32
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_night.add_child(_clock)
	_date = Flat.edged(ui._label("", 17, ui.bold_font, Color(0.86, 0.86, 0.80)))
	_date.position = Vector2(34, 38)
	_date.size = Vector2(190, 24)
	_night.add_child(_date)
	var w := Flat.row(7)
	w.alignment = BoxContainer.ALIGNMENT_END
	w.position = Vector2(NIGHT.x - 34 - 210, 34)
	w.size = Vector2(210, 30)
	_night.add_child(w)
	_sky_icon = HudIcon.make("rain", 24)
	w.add_child(_sky_icon)
	_sky = Flat.edged(ui._label("", 17, ui.bold_font, Color(0.86, 0.86, 0.80)))
	w.add_child(_sky)

func _draw_night() -> void:
	var w := _night
	var a := Vector2(34, 16)
	var b := Vector2(NIGHT.x - 34, 16)
	var low := _left < 30.0
	var at := a.lerp(b, clampf(_k, 0.0, 1.0))
	w.draw_line(a, b, Color(0.03, 0.04, 0.046, 0.62), 10.0, true)
	w.draw_circle(a, 5.0, Color(0.03, 0.04, 0.046, 0.62))
	w.draw_circle(b, 5.0, Color(0.03, 0.04, 0.046, 0.62))
	# what is behind us, from the red of dusk to the blue of the night
	var n := 24
	for i in n:
		var u0 := float(i) / n * _k
		var u1 := float(i + 1) / n * _k
		var col := Color(0.95, 0.52, 0.30).lerp(Color(0.52, 0.64, 1.0), smoothstep(0.0, 0.45, u0))
		w.draw_line(a.lerp(b, u0), a.lerp(b, u1), col if not low else SKY_LOW, 4.0, false)
	# a tick for every hour on the way
	var from := Game.CLOCK_START
	var to := Game.CLOCK_END
	for h in range(int(ceil(from)), int(floor(to)) + 1):
		var p := a.lerp(b, (h - from) / (to - from))
		if p.x > at.x + 8.0:
			w.draw_line(p + Vector2(0, -3), p + Vector2(0, 3), Color(1, 1, 1, 0.34), 1.5)
	# the sun where it went down and where it comes up again
	for s in [[a, Color(0.95, 0.52, 0.30)], [b, Color(1.0, 0.80, 0.42)]]:
		var c: Vector2 = s[0] + Vector2(0, 0)
		w.draw_circle(c, 7.0, s[1])
		w.draw_rect(Rect2(c.x - 8, c.y + 1.5, 16, 7), Color(0.03, 0.04, 0.046, 0.95))
		w.draw_line(c + Vector2(-10, 1.5), c + Vector2(10, 1.5), s[1], 2.0)
	# the moon on its way
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008) if low else 0.0
	w.draw_circle(at, 15.0 + 3.0 * beat, Color(SKY_LOW if low else Color(0.75, 0.82, 1.0), 0.20 + 0.2 * beat))
	w.draw_circle(at, 10.5, Color(0.98, 0.95, 0.84) if not low else Color(1.0, 0.80, 0.70))
	w.draw_circle(at + Vector2(-3.0, -2.5), 2.0, Color(0.80, 0.78, 0.68, 0.7))
	w.draw_circle(at + Vector2(3.2, 2.8), 2.8, Color(0.80, 0.78, 0.68, 0.6))
	w.draw_circle(at + Vector2(-2.0, 4.4), 1.4, Color(0.80, 0.78, 0.68, 0.6))

func _step_night(k: float, left: float) -> void:
	var low := left < 30.0
	if low or absf(k - _k) > 0.0008 or absf(left - _left) > 5.0:
		_k = k
		_left = left
		_night.queue_redraw()
	var hours := Game.CLOCK_START + (Game.CLOCK_END - Game.CLOCK_START) * clampf(k, 0.0, 1.0)
	var c := "%02d:%02d" % [int(hours) % 24, int(fmod(hours, 1.0) * 60.0)]
	if low:
		c = "%s  ·  %d s" % [c, int(ceil(left))]
	if c != _clock.text:
		_clock.text = c
		_clock.add_theme_color_override("font_color", UI.BAD.lightened(0.25) if low else UI.INK)
	var d := Game.date_text()
	if d != _date.text:
		_date.text = d

func set_weather(rain: float, snails: int, sky := Vector2.ZERO) -> void:
	var w := "w_after"
	if rain < 0.0:
		w = "w_damp"      # underground: no weather, just the damp
	elif sky.x > 0.4:
		w = "w_storm"
	elif sky.y > 0.4:
		w = "w_fog"
	elif rain > 0.75:
		w = "w_pour"
	elif rain > 0.45:
		w = "w_rain"
	elif rain > 0.2:
		w = "w_drizzle"
	var n := "snails_few"
	if snails > 120:
		n = "snails_many"
	elif snails > 60:
		n = "snails_some"
	_sky.text = Game.t(w)
	_sky_icon.set_kind("storm" if w == "w_storm" else "fog" if w == "w_fog" else "snail" if n == "snails_many" else "rain")
	_sky.tooltip_text = Game.t(n)

# --- the left: tonight's job, and the first night's lesson -----------------------------------------

func _build_left() -> void:
	var col := Flat.col(10)
	col.set_anchors_preset(Control.PRESET_TOP_LEFT)
	col.position = Vector2(28, 26)
	col.custom_minimum_size.x = 372
	add_child(col)
	_job = Flat.pane(14, 18, 12)
	col.add_child(_job)
	var v := Flat.col(3)
	_job.add_child(v)
	var h := Flat.row(8)
	v.add_child(h)
	_job_head = ui._label(Game.t("goal_title").to_upper(), 13, ui.caps_font, UI.ACCENT.lightened(0.28))
	_job_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_job_head)
	_job_pay = ui._label("", 17, ui.bold_font, UI.GOLD)
	h.add_child(_job_pay)
	_job_text = ui._label("", 20, ui.bold_font)
	_job_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_job_text.custom_minimum_size.x = 336
	v.add_child(_job_text)
	var r := Flat.row(12)
	v.add_child(r)
	_job_row = r
	_job_bar = ui._bar(UI.ACCENT, 7)
	r.add_child(_job_bar)
	_job_count = ui._label("", 17, ui.mono_font, UI.INK)
	r.add_child(_job_count)
	# the lesson: the number of the step in a disc, and what to do beside it
	_tut = Flat.pane(14, 16, 14)
	col.add_child(_tut)
	var th := Flat.row(14)
	_tut.add_child(th)
	_tut_badge = PanelContainer.new()
	_tut_badge.add_theme_stylebox_override("panel", Flat.glass(999, 0, 0, UI.ACCENT))
	_tut_badge.custom_minimum_size = Vector2(40, 40)
	_tut_badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_tut_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th.add_child(_tut_badge)
	_tut_no = ui._label("1", 23, ui.title_font, Color.WHITE)
	_tut_no.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tut_no.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tut_badge.add_child(_tut_no)
	var tv := Flat.col(3)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(tv)
	_tut_head = ui._label("", 13, ui.caps_font, UI.ACCENT.lightened(0.28))
	tv.add_child(_tut_head)
	_tut_text = ui._label("", 20, ui.bold_font)
	_tut_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_text.custom_minimum_size.x = 284
	tv.add_child(_tut_text)
	_tut_count = ui._label("", 18, ui.mono_font, UI.GOLD)
	tv.add_child(_tut_count)
	_tut_foot = ui._label("", 14, ui.body_font, UI.MUTED)
	_tut_foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_foot.custom_minimum_size.x = 284
	tv.add_child(_tut_foot)
	_tut.visible = false

func set_goal(g: Dictionary) -> void:
	_goal = g
	if g.is_empty():
		_job.visible = false
		return
	_job.visible = true
	_job.modulate.a = 1.0
	_job_state = ""
	_job_done_t = 0.0
	_job_head.text = Game.t("goal_title").to_upper()
	_job_text.text = Game.goal_text(g)
	_job_text.visible = true
	_job_row.visible = true
	_job_pay.text = "+" + Game.fmt_money(int(g.reward)) if int(g.reward) > 0 else ""
	update_goal(0.0, false, false)

func update_goal(progress: float, done: bool, failed: bool) -> void:
	if _goal.is_empty():
		return
	var tgt := float(_goal.target)
	_job_bar.value = clampf(progress / tgt, 0.0, 1.0)
	var state := "done" if done else ("failed" if failed else "on")
	if state != _job_state:
		_job_state = state
		var col: Color = {"done": UI.OK, "failed": UI.BAD}.get(state, UI.ACCENT)
		_job_bar.add_theme_stylebox_override("fill", ui._sb(col, 6, 0, 0))
		_job_count.add_theme_color_override("font_color", UI.INK if state == "on" else col)
		_job_head.add_theme_color_override("font_color", UI.ACCENT.lightened(0.28) if state == "on" else col)
		_job_done_t = 0.0
	var words := ""
	if done:
		words = Game.t("goal_done")
	elif failed:
		words = Game.t("goal_failed")
	elif _goal.kind == "kg" or _goal.kind == "clean":
		words = "%s / %s" % [Game._num(snappedf(progress, 0.01)), Game._num(tgt)]
	else:
		words = "%d / %d" % [int(progress), int(tgt)]
	if words != _job_count.text:
		_job_count.text = words

## A job that is over needs no more than a line of its own.
func _step_job(dt: float) -> void:
	if _job_state == "on" or _job_state == "" or _goal.is_empty():
		return
	_job_done_t += dt
	if _job_done_t > 5.0 and _job_text.visible:
		_job_text.visible = false
		_job_row.visible = false
		_job_head.text = ("✓  " if _job_state == "done" else "✗  ") + _job_text.text
		_job.reset_size()
	if _job_state == "failed" and _job_done_t > 12.0:
		_job.modulate.a = move_toward(_job.modulate.a, 0.0, dt)

## The lesson's step: what to do now, which of how many, a tick when it is done.
func set_tutorial(d: Dictionary) -> void:
	_tut.visible = not d.is_empty()
	if d.is_empty():
		_tut_shown = ""
		return
	var last := bool(d.get("last", false))
	_tut_head.text = Game.t("tut_title").to_upper() + ("" if last else "  %d/%d" % [int(d.n), int(d.of)])
	var text := String(d.text)
	if text != _tut_shown:
		_tut_shown = text
		_tut_text.text = text
		_tut_text.add_theme_color_override("font_color", UI.INK)
		_tut_badge.add_theme_stylebox_override("panel", Flat.glass(999, 0, 0, UI.OK.darkened(0.25) if last else UI.ACCENT))
		_tut_no.text = "✓" if last else str(int(d.n))
		_tut.modulate.a = 0.0
		create_tween().tween_property(_tut, "modulate:a", 1.0, 0.35)
	_tut_count.text = String(d.count)
	_tut_count.visible = String(d.count) != ""
	_tut_foot.text = "" if last else Game.keys_in(Game.t("tut_skip_hint"))
	_tut_foot.visible = not last
	if bool(d.ticked) and _tut_no.text != "✓":
		_tut_no.text = "✓"
		_tut_badge.add_theme_stylebox_override("panel", Flat.glass(999, 0, 0, UI.OK.darkened(0.25)))
		_tut_text.add_theme_color_override("font_color", UI.OK.lightened(0.3))

# --- the right: money, news, and what has just gone into the bucket ----------------------------------

func _build_right() -> void:
	_purse = Flat.Purse.new(ui)
	add_child(_purse)
	_ticks = Flat.col(4)
	_ticks.alignment = BoxContainer.ALIGNMENT_END
	_ticks.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_ticks.offset_left = -460
	_ticks.offset_right = -30
	_ticks.offset_top = -60
	_ticks.offset_bottom = 170
	add_child(_ticks)
	_team_box = Flat.pane(14, 14, 10)
	_team_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_team_box.offset_left = -40
	_team_box.offset_right = -28
	_team_box.offset_top = -40
	_team_box.offset_bottom = -26
	_team_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_team_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_team_box)
	_team = Flat.col(6)
	_team_box.add_child(_team)
	_team_box.visible = false

func refresh_level() -> void:
	if _purse:
		_purse.refresh()

## A snail has gone into the bucket: a small line on the right, more of the same kind on the same line.
func got(sp: int, mm: float, pay: int) -> void:
	var g := Snail.weight_g(mm, sp)
	var rare := Snail.is_rare(sp)
	if not rare:
		for r in _tick_rows:
			if int(r.sp) == sp and float(r.t) < TICK_SECS - 0.4:
				r.n += 1
				r.g += g
				r.pay += pay
				r.t = 0.0
				_tick_text(r)
				(r.row as Control).scale = Vector2.ONE * 1.12
				return
	var row := Flat.row(9)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(HudIcon.make("star" if rare else "snail", 28 if rare else 22, ui.bold_font))
	var a := Flat.edged(ui._label("", 21 if rare else 18, ui.bold_font, Color(0.62, 0.95, 1.0) if rare else UI.INK), 6)
	row.add_child(a)
	var b := Flat.edged(ui._label("", 19 if rare else 17, ui.bold_font, UI.GOLD), 6)
	row.add_child(b)
	_ticks.add_child(row)
	var d := {"row": row, "sp": sp, "n": 1, "g": g, "pay": pay, "t": 0.0, "words": a, "sum": b, "rare": rare}
	_tick_rows.append(d)
	_tick_text(d)
	row.modulate.a = 0.0
	while _tick_rows.size() > TICK_ROWS:
		var old: Dictionary = _tick_rows.pop_front()
		(old.row as Node).queue_free()

func _tick_text(r: Dictionary) -> void:
	var w := Snail.species_name(int(r.sp)).get_slice(" (", 0)      # the Latin name is for the collection
	if int(r.n) > 1:
		w += "  ×%d" % int(r.n)
	if not bool(r.rare):
		w += "   %d g" % int(round(float(r.g)))
	(r.words as Label).text = w
	(r.sum as Label).text = "+" + Game.fmt_money(int(r.pay)) if int(r.pay) > 0 else ""

func _step_ticks(dt: float) -> void:
	for r in _tick_rows.duplicate():
		r.t += dt
		var row: Control = r.row
		var life := TICK_SECS * (1.7 if bool(r.rare) else 1.0)
		row.pivot_offset = Vector2(row.size.x, row.size.y * 0.5)
		row.scale = row.scale.lerp(Vector2.ONE, 1.0 - exp(-12.0 * dt))
		row.modulate.a = move_toward(row.modulate.a, 1.0 if float(r.t) < life else 0.0, dt * (7.0 if float(r.t) < life else 2.5))
		if float(r.t) > life and row.modulate.a <= 0.0:
			row.queue_free()
			_tick_rows.erase(r)

func set_team(rows: Array) -> void:
	_team_box.visible = rows.size() > 1
	if not _team_box.visible:
		return
	while _team.get_child_count() > rows.size():
		var c := _team.get_child(_team.get_child_count() - 1)
		_team.remove_child(c)
		c.queue_free()
	for i in rows.size():
		var r: Array = rows[i]
		var h: HBoxContainer
		if i < _team.get_child_count():
			h = _team.get_child(i)
		else:
			h = Flat.row(9)
			h.alignment = BoxContainer.ALIGNMENT_END
			h.add_child(HudIcon.make("voice", 20))
			h.add_child(ui._label("", 18, ui.bold_font))
			var b := ui._bar(UI.ACCENT.lightened(0.1), 7)
			b.custom_minimum_size = Vector2(76, 7)
			b.size_flags_horizontal = Control.SIZE_SHRINK_END
			h.add_child(b)
			_team.add_child(h)
		(h.get_child(0) as Control).visible = r.size() > 2 and bool(r[2])
		(h.get_child(1) as Label).text = String(r[0])
		(h.get_child(2) as ProgressBar).value = float(r[1])
	_team_box.reset_size()

# --- the bottom: what we carry ---------------------------------------------------------------------

func _build_bottom() -> void:
	_bar_box = Flat.row(8)
	_bar_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar_box.offset_top = -26 - SLOT
	_bar_box.offset_bottom = -26
	add_child(_bar_box)
	for q in [["lamp", "lamp", 0.0, "lamp"], ["tool", "glove", 0.0, "interact"], ["bucket", "bucket", 168.0, ""], ["cart", "cart", 0.0, "cart"], ["bait", "lettuce", 0.0, "bait"],
			["water", "can", 0.0, "water"], ["map", "map", 0.0, "map"]]:
		var s := Slot.new(self, q[1], q[2])
		s.key = q[3]
		_bar_box.add_child(s)
		_slots[q[0]] = s
	_slots.cart.visible = false
	_slots.bait.visible = false
	_slots.water.visible = false
	_fx_box = Flat.row(8)
	_fx_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_fx_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_fx_box.offset_top = -26 - SLOT - 14 - 52
	_fx_box.offset_bottom = -26 - SLOT - 14
	add_child(_fx_box)
	# tips over the row
	_hint_box = Flat.pane(12, 20, 9)
	_hint_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_box.offset_top = -26 - SLOT - 16
	_hint_box.offset_bottom = -26 - SLOT - 16
	_hint_box.modulate.a = 0.0
	add_child(_hint_box)
	_hint = ui._label("", 19, ui.bold_font)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_box.add_child(_hint)
	_mic = HudIcon.make("mic", 34)
	_mic.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_mic.offset_left = 30
	_mic.offset_right = 64
	_mic.offset_top = -66
	_mic.offset_bottom = -32
	_mic.visible = false
	add_child(_mic)

## How many heads of lettuce and cans of water there are for tonight (-1: we have no such thing).
func set_pockets(lettuce: int, cans: int) -> void:
	for q in [["bait", lettuce], ["water", cans]]:
		var s: Slot = _slots[q[0]]
		var n := int(q[1])
		s.visible = n >= 0
		s.words = str(maxi(0, n))
		s.dim = n <= 0
		s.refresh()
	# what the shop and the kettle gave us along for this night
	var kit := str(Game.kit)
	if kit == _kit_shown:
		return
	_kit_shown = kit
	for c in _fx_box.get_children():
		if c.has_meta("kit"):
			_fx_box.remove_child(c)
			c.queue_free()
	var at := 0
	for id: String in Village.KIT:
		if Game.kit.has(id):
			var r := Ring.new(self, KIT_ICONS[id])
			r.set_meta("kit", id)
			_fx_box.add_child(r)
			_fx_box.move_child(r, at)
			at += 1

## The handcart: how many buckets stand in it (-1: we have none).
func set_cart(n: int, most: int, pulling: bool) -> void:
	var s: Slot = _slots.cart
	s.visible = n >= 0
	if n >= 0:
		s.words = "%d/%d" % [n, most]
		s.on = pulling
		s.refresh()

func _step_carried(p: Player) -> void:
	var b: Slot = _slots.bucket
	b.set_icon(String(Gear.container().icon))
	var cap := p.capacity()
	var k := clampf(p.bucket_kg / maxf(0.001, cap), 0.0, 1.0)
	b.words = Game._num(snappedf(p.bucket_kg, 0.01)) if p.bucket_kg > 0.004 else "0"
	b.small = "/ %s kg" % Game._num(snappedf(cap, 0.01))
	b.fill = move_toward(b.fill, k, get_process_delta_time() * 1.6) if b.fill >= 0.0 else k
	b.fill_col = UI.ACCENT.lightened(0.10).lerp(Color(0.98, 0.26, 0.18), smoothstep(0.80, 0.98, k))
	b.dim = p.bucket_lost
	b.refresh()
	var t: Slot = _slots.tool
	t.set_icon(String(Gear.tool().icon))
	t.on = _aim.hot
	t.refresh()
	var l: Slot = _slots.lamp
	l.on = p.lamp_on
	l.dim = not p.lamp_on
	l.refresh()
	var m: Slot = _slots.map
	m.visible = p.world.has_paper
	m.on = p.paper.wanted
	m.refresh()

## The bucket's slot flashes when a snail drops in.
func plop() -> void:
	(_slots.bucket as Slot).pulse = 1.0

func _step_fx(p: Player) -> void:
	for k in _fx.keys():
		if not p.fx.has(k):
			(_fx[k] as Node).queue_free()
			_fx.erase(k)
	for k in p.fx:
		if not _fx.has(k):
			var r := Ring.new(self, "sh_" + k)
			_fx_box.add_child(r)
			_fx[k] = r
		(_fx[k] as Ring).put(float(p.fx[k]), float(p.fx_len.get(k, 1.0)))

func _step_hint(text: String, dt: float) -> void:
	if text != "" and text != _hint.text:
		_hint.text = text
		_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
		_hint.custom_minimum_size.x = 0
		var w := ui.bold_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		if w > 860.0:
			_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_hint.custom_minimum_size.x = minf(860.0, w * 0.58)
		_hint_box.reset_size()
	_hint_a = move_toward(_hint_a, 1.0 if text != "" else 0.0, dt * 5.0)
	_hint_box.modulate.a = _hint_a
	_hint_box.visible = _hint_a > 0.0
	var up := 66.0 if _fx_box.get_child_count() > 0 else 0.0
	_hint_box.offset_bottom = -26 - SLOT - 16 - up
	_hint_box.offset_top = _hint_box.offset_bottom - _hint_box.get_combined_minimum_size().y

func set_mic(on: bool, level: float) -> void:
	_mic.visible = on
	_mic.modulate.a = 0.55 + 0.45 * clampf(level * 1.5, 0.0, 1.0)

# --- the middle: the aim, what E would do, marks for what is far away --------------------------------

func _build_middle() -> void:
	_aim = Flat.Aim.new()
	add_child(_aim)
	_prompt = Flat.Prompt.new(ui)
	add_child(_prompt)
	for q in [["van", "scale", UI.GOLD], ["bucket", "bucket", UI.NOTE_COLORS.deer], ["stage", "stage", UI.NOTE_COLORS.stage], ["gold", "gold", UI.NOTE_COLORS.gold], ["cart", "cart", UI.INK]]:
		_marks[q[0]] = _far_mark(q[1], q[2])
	# the golden snail in our hands: what it is, at the side
	_gold = Flat.pane(14, 22, 14)
	_gold.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_gold.offset_left = -40
	_gold.offset_right = -30
	_gold.offset_top = -150
	_gold.offset_bottom = -80
	_gold.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(_gold)
	var gv := Flat.col(2)
	_gold.add_child(gv)
	gv.add_child(ui._label(Snail.species_name(Snail.Species.GOLDEN), 26, ui.title_font, UI.GOLD))
	gv.add_child(ui._label(Game.t("fest_one"), 18, ui.bold_font))
	var gh := ui._label(Game.t("fest_hand"), 17, ui.body_font, UI.MUTED)
	gh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gh.custom_minimum_size.x = 340
	gv.add_child(gh)
	_gold.visible = false
	_deal_box = Flat.col(0)
	_deal_box.set_anchors_preset(Control.PRESET_CENTER)
	_deal_box.offset_left = -190
	_deal_box.offset_right = 190
	_deal_box.offset_top = 110
	_deal_box.offset_bottom = 130
	_deal_box.visible = false
	add_child(_deal_box)
	_deal_bar = ui._bar(UI.NOTE_COLORS.gold, 12)
	_deal_box.add_child(_deal_bar)

## A sign for something far away: its picture and how far it is, on a small pane.
func _far_mark(icon: String, col: Color) -> Control:
	var m := Flat.pane(999, 11, 4)
	var sb := Flat.glass(999, 11, 4, Color(Flat.GLASS, 0.5))
	m.add_theme_stylebox_override("panel", sb)
	m.visible = false
	add_child(m)
	var row := Flat.row(6)
	m.add_child(row)
	row.add_child(HudIcon.make(icon, 22))
	row.add_child(ui._label("", 16, ui.bold_font, col))
	return m

## Where it stands on the screen: over the thing, or at the edge if it is out of sight or behind us.
func _place_mark(id: String, p: Vector3, text: String) -> void:
	var m: PanelContainer = _marks[id]
	if cam == null or not is_instance_valid(cam) or p == Vector3.INF:
		m.visible = false
		return
	m.visible = true
	var l := m.get_child(0).get_child(1) as Label
	if l.text != text:
		l.text = text
		m.reset_size()
	var vp := get_viewport().get_visible_rect().size
	var k := size.x / vp.x if vp.x > 0.0 else 1.0
	var sp: Vector2
	if cam.is_position_behind(p):
		sp = Vector2(vp.x * (0.85 if (p - cam.global_position).dot(cam.global_basis.x) > 0.0 else 0.15), vp.y)
	else:
		sp = cam.unproject_position(p)
	var at := (sp * k - m.size * 0.5).clamp(Vector2(24, 128), size - m.size - Vector2(24, 26 + SLOT + 26))
	m.set_meta("at", at)
	m.position = at + Vector2(0, float(_mark_off.get(id, 0.0)))

## Two things in the same direction: their signs stand over one another, never on top of each other.
func _spread_marks(dt: float) -> void:
	var taken: Array[Rect2] = []
	for id: String in ["gold", "stage", "bucket", "cart", "van"]:
		var m: PanelContainer = _marks[id]
		if not m.visible or not m.has_meta("at"):
			_mark_off[id] = 0.0
			continue
		var at: Vector2 = m.get_meta("at")
		var r := Rect2(at, m.size)
		for way: float in [-1.0, 1.0]:
			r.position = at
			for i in 5:
				var hit := false
				for t in taken:
					if r.intersects(t.grow(3.0)):
						r.position.y = t.position.y - r.size.y - 5.0 if way < 0.0 else t.end.y + 5.0
						hit = true
				if not hit:
					break
			if r.position.y >= 128.0:
				break
		taken.append(r)
		_mark_off[id] = lerpf(float(_mark_off.get(id, 0.0)), r.position.y - at.y, 1.0 - exp(-dt * 16.0))
		m.position = at + Vector2(0, float(_mark_off[id]))

func _step_marks(p: Player) -> void:
	var me := p.global_position
	var v := p.world.scale_pos + Vector3(0, 2.2, 0)
	v.y += p.world.ground_y(v.x, v.z)
	var d := me.distance_to(v)
	_place_mark("van", v if d >= 9.0 else Vector3.INF, "%s  %d m" % [Game.t("van"), int(d)])
	_place_mark("bucket", p.lost_at + Vector3(0, 0.6, 0) if p.lost_at != Vector3.INF else Vector3.INF, "%s  %d m" % [Game.t("your_bucket"), int(me.distance_to(p.lost_at)) if p.lost_at != Vector3.INF else 0])

## Our own handcart, left standing somewhere (INF: it is with us, or there is none).
func set_cart_mark(at: Vector3, me: Vector3) -> void:
	var d := me.distance_to(at) if at != Vector3.INF else 0.0
	_place_mark("cart", at + Vector3(0, 0.9, 0) if at != Vector3.INF and d > 6.0 else Vector3.INF, "%s  %d m" % [Game.t("your_cart"), int(d)])

## The night of the festival, every frame (fest null: it is over).
func set_fest(fest: FestNight, p: Player) -> void:
	if fest == null or not fest.on or not fest.known or fest.at == Vector3.INF:
		for id in ["stage", "gold"]:
			(_marks[id] as Control).visible = false
		_deal_box.visible = false
		return
	var me := p.global_position
	var st := fest.podium()
	var d := me.distance_to(st) if st != Vector3.INF else 0.0
	_place_mark("stage", st + Vector3(0, 2.4, 0) if d > 7.0 else Vector3.INF, "%s  %d m" % [Game.t("fest_stage_n"), int(d)])
	# the snail itself, unless it is in our own hand
	var g := me.distance_to(fest.at)
	var who := Net.player_name(fest.by) if fest.by != 0 else Snail.species_name(Snail.Species.GOLDEN)
	_place_mark("gold", fest.at + Vector3(0, 0.75, 0) if fest.by != Net.me() and g > 3.0 else Vector3.INF, "%s  %d m" % [who, int(g)])
	_deal_box.visible = p.carrying() and p.deal > 0.0
	_deal_bar.value = clampf(p.deal / maxf(0.1, p.deal_need), 0.0, 1.0)

# --- every frame ------------------------------------------------------------------------------------

func update(k: float, left: float, p: Player, hint: String, dt: float) -> void:
	_step_night(k, left)
	var gold := p.carrying()
	_prompt.put(p.prompt)
	_aim.hot = p.prompt != ""
	_aim.visible = not gold
	_gold.visible = gold and p._insp_t < 6.0
	_step_carried(p)
	_step_fx(p)
	_step_hint(hint, dt)
	_step_job(dt)
	_step_marks(p)

func _process(dt: float) -> void:
	if not visible:
		return
	_step_ticks(dt)
	_spread_marks(dt)
