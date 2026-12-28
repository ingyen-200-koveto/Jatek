class_name HomeHud
extends Control
## On foot at home: the aim, what E would do, the money, and in the shed the card of whatever we are
## looking at on the wall: what it is, what it is good for and what it costs.

const CARD_W := 430.0
const AT_X := 190.0                     # how far right of the middle the card stands

var ui: UI
var _aim: Flat.Aim
var _prompt: Flat.Prompt
var errands: ErrandList
var _thing: Flat.FarMark
var _keys: HBoxContainer
var _purse: Flat.Purse
var _card: PanelContainer
var _card_a := 0.0
var _card_want := {}
var _card_shown := ""
var _icon: HudIcon
var _name: Label
var _dots: Flat.Dots
var _rows: VBoxContainer
var _foot: HBoxContainer
var _price: Label
var _state: Label
var _key: Flat.KeyCap
var _verb: Label
var _shake := 0.0

func build(u: UI) -> void:
	ui = u
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aim = Flat.Aim.new()
	add_child(_aim)
	_prompt = Flat.Prompt.new(ui)
	add_child(_prompt)
	_purse = Flat.Purse.new(ui)
	add_child(_purse)
	_thing = Flat.FarMark.new(ui, "gift", UI.GOLD)
	add_child(_thing)
	errands = ErrandList.make(ui)
	errands.position = Vector2(28, 26)
	add_child(errands)
	_keys = Flat.row(26)
	_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_keys.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_keys.offset_top = -62
	_keys.offset_bottom = -28
	add_child(_keys)
	_build_card()
	refresh_keys()

## The keys along the bottom, each on its cap with a word after it.
func refresh_keys() -> void:
	for c in _keys.get_children():
		_keys.remove_child(c)
		c.queue_free()
	for q in [["{move}", "hk_walk"], ["{sprint}", "hk_run"], ["{interact}", "hk_use"], ["{pause}", "hk_team"]]:
		var h := Flat.row(8)
		h.add_child(Flat.KeyCap.new(ui, 15, Game.keys_in(q[0])))
		h.add_child(Flat.edged(ui._label(Game.t(q[1]), 17, ui.bold_font, Color(0.86, 0.86, 0.80))))
		_keys.add_child(h)

func _build_card() -> void:
	_card = Flat.pane(18, 24, 20, Color(0.035, 0.042, 0.046, 0.86))
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.offset_left = AT_X
	_card.offset_right = AT_X + CARD_W
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_card.modulate.a = 0.0
	_card.visible = false
	add_child(_card)
	var v := Flat.col(12)
	_card.add_child(v)
	var h := Flat.row(16)
	v.add_child(h)
	_icon = HudIcon.make("bucket", 58, ui.bold_font)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_icon)
	var hv := Flat.col(5)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(hv)
	_name = ui._label("", 28, ui.title_font)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.custom_minimum_size.x = CARD_W - 48 - 74
	_name.add_theme_constant_override("line_spacing", -4)
	hv.add_child(_name)
	# where this one stands among its kind: a dot for each step, the ones we have filled
	_dots = Flat.Dots.new()
	_dots.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hv.add_child(_dots)
	_rows = Flat.col(4)
	v.add_child(_rows)
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.12)
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(line)
	_foot = Flat.row(10)
	v.add_child(_foot)
	_price = ui._label("", 32, ui.title_font, UI.GOLD)
	_foot.add_child(_price)
	_state = ui._label("", 18, ui.bold_font, UI.MUTED)
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_foot.add_child(_state)
	_key = Flat.KeyCap.new(ui, 20, "E")
	_foot.add_child(_key)
	_verb = ui._label(Game.t("hk_buy"), 20, ui.bold_font)
	_verb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_foot.add_child(_verb)

## Something somebody has lost, not far from here (INF: nothing).
func set_thing_mark(at: Vector3, what: String, me: Vector3) -> void:
	if _thing.put(get_viewport().get_camera_3d() if visible else null, at, what + "  " + Game.fmt_far(me.distance_to(at) if at != Vector3.INF else 0.0), size):
		_thing.position = _thing.spot.clamp(Vector2(24, 60), size - _thing.size - Vector2(24, 90))

## While we talk with somebody the middle and the bottom are for that (talk_box.gd).
func hush(on: bool) -> void:
	_aim.visible = not on
	_keys.visible = not on

func set_prompt(text: String) -> void:
	_prompt.put(text)
	_aim.hot = text != "" or not _card_want.is_empty()

## What we are looking at on the shed's wall ({}: nothing): {icon, name, have, of, rows: [[words, now, then]],
## price, state: buy|poor|own|later|held, note}. A row may end in true: that number gets worse.
func set_item(d: Dictionary) -> void:
	_card_want = d
	if d.is_empty():
		return
	var now := str(d)
	if now == _card_shown:
		return
	_card_shown = now
	_icon.set_kind(String(d.icon))
	_name.text = String(d.name)
	_dots.put(int(d.have), int(d.of))
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for r in d.rows:
		_rows.add_child(_stat(String(r[0]), String(r[1]), String(r[2]), r[3]))
	var st := String(d.state)
	_price.visible = st == "buy" or st == "poor"
	_price.text = Game.fmt_money(int(d.price)) if int(d.price) >= 0 else ""
	_price.add_theme_color_override("font_color", UI.GOLD if st == "buy" else Color(1.0, 0.55, 0.48))
	_state.text = String(d.note)
	_state.add_theme_color_override("font_color", {"own": UI.OK, "held": UI.BAD, "poor": Color(1.0, 0.62, 0.55)}.get(st, UI.MUTED))
	_key.visible = st == "buy"
	_key.lbl.text = Game.key_label("interact")
	_verb.visible = st == "buy"
	# (its labels only know how high they are after the layout has run)
	_fit.call_deferred()
	get_tree().process_frame.connect(_fit, CONNECT_ONE_SHOT)

func _fit() -> void:
	_card.offset_top = 0
	_card.offset_bottom = 0

## "Fits in it   1,0 kg  ›  1,6 kg", or just words when there is nothing to compare.
func _stat(words: String, a: String, b: String, worse := false) -> Control:
	var h := Flat.row(10)
	var l := ui._label(words, 18, ui.body_font, Color(0.86, 0.85, 0.79))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	if a == "" and b == "":
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = CARD_W - 48
		return h
	if a != "" and a != b:
		h.add_child(ui._label(a, 18, ui.bold_font, UI.MUTED))
		h.add_child(Flat.To.new())
	h.add_child(ui._label(b, 20, ui.bold_font, UI.INK if a == b else (UI.WORSE if worse else UI.OK.lightened(0.25))))
	return h

## Not enough money, or somebody else was quicker: the card shakes its head.
func refuse() -> void:
	_shake = 0.45

func _process(dt: float) -> void:
	if not visible:
		return
	_card_a = move_toward(_card_a, 0.0 if _card_want.is_empty() else 1.0, dt * 7.0)
	_card.visible = _card_a > 0.0
	_card.modulate.a = _card_a
	_shake = maxf(0.0, _shake - dt)
	_card.offset_left = AT_X + 18.0 * (1.0 - _card_a) + 9.0 * sin(_shake * 46.0) * (_shake / 0.45)
	_card.offset_right = _card.offset_left + CARD_W
