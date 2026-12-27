class_name TalkBox
extends Control
## The box at the bottom while we talk with somebody: who it is, what they say, letter by letter, and what we can
## answer. Arrows, the walking keys, the wheel or the mouse choose, E says it; a number says that one at once.

signal chosen(i: int)
signal gone

const WIDE := 960.0
const PAD := 30
const BOTTOM := -66.0
const PACE := 52.0                     # letters a second

var ui: UI
var _pane: PanelContainer
var _who: Label
var _mine: Label
var _words: Label
var _note: Label
var _rule: ColorRect
var _list: VBoxContainer
var _keys: HBoxContainer
var _rows: Array[Answer] = []
var _sel := 0
var _shown := 0.0
var _quick := false
var _on := false                       # it is up (not on its way out)
var _k := 0.0
var _born := 0
var _loose := 0                        # frames in which the pane may still have to be pulled in (see _process)

## One of the answers.
class Answer extends PanelContainer:
	var _sb: StyleBoxFlat
	var _cap: Flat.KeyCap
	var _lbl: Label

	func _init(ui: UI, no: int, words: String) -> void:
		_sb = Flat.glass(10, 12, 7, Color(1, 1, 1, 0.0))
		add_theme_stylebox_override("panel", _sb)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var h := Flat.row(14)
		add_child(h)
		_cap = Flat.KeyCap.new(ui, 16, str(no))
		h.add_child(_cap)
		_lbl = ui._label(words, 21, ui.bold_font)
		_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(_lbl)
		light(false)

	func light(on: bool) -> void:
		_sb.bg_color = Color(UI.ACCENT, 0.88) if on else Color(1, 1, 1, 0.045)
		_cap.modulate = Color(1, 1, 1, 1.0 if on else 0.62)
		_lbl.add_theme_color_override("font_color", Color(1.0, 0.985, 0.95) if on else Color(0.86, 0.85, 0.79))

func build(u: UI) -> void:
	ui = u
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_pane = Flat.pane(18, PAD, 20, Color(0.030, 0.037, 0.041, 0.90))
	_pane.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_pane.offset_left = -WIDE * 0.5
	_pane.offset_right = WIDE * 0.5
	_pane.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_pane)
	var v := Flat.col(10)
	_pane.add_child(v)
	var head := Flat.row(24)
	v.add_child(head)
	_who = ui._label("", 19, ui.caps_font, UI.ACCENT.lightened(0.22))
	_who.uppercase = true
	head.add_child(_who)
	# what we have just said, small, on the other side
	_mine = ui._label("", 17, ui.body_font, UI.MUTED)
	_mine.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mine.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mine.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_mine)
	_words = ui._label("", 27, ui.bold_font)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size.x = WIDE - PAD * 2
	_words.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING      # (no word jumps to the next line half written)
	v.add_child(_words)
	_note = ui._label("", 21, ui.bold_font, UI.GOLD)
	v.add_child(_note)
	_rule = ColorRect.new()
	_rule.color = Color(1, 1, 1, 0.11)
	_rule.custom_minimum_size.y = 1
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_rule)
	_list = Flat.col(5)
	v.add_child(_list)
	_keys = Flat.row(26)
	_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_keys.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_keys.offset_top = -52
	_keys.offset_bottom = -20
	add_child(_keys)

func open(who: String) -> void:
	_who.text = who
	_on = true
	_born = Engine.get_process_frames()
	visible = true
	for c in _keys.get_children():
		_keys.remove_child(c)
		c.queue_free()
	for q in [["{interact}", "tk_answer"], ["{pause}", "tk_leave"]]:
		var h := Flat.row(8)
		h.add_child(Flat.KeyCap.new(ui, 15, Game.keys_in(q[0])))
		h.add_child(Flat.edged(ui._label(Game.t(q[1]), 17, ui.bold_font, Color(0.86, 0.86, 0.80))))
		_keys.add_child(h)
	wait()

func shut() -> void:
	_on = false

## Nothing to answer just now.
func wait() -> void:
	put("", [], "")

## quick: E answers even while the words are still coming.
func put(words: String, answers: Array, mine: String, quick := false) -> void:
	_words.text = words
	_shown = 0.0
	_words.visible_characters = 0
	_quick = quick
	_mine.text = Speech.quoted(mine) if mine != "" else ""
	_note.visible = false
	_rule.visible = not answers.is_empty()
	for r in _rows:
		_list.remove_child(r)
		r.queue_free()
	_rows.clear()
	for i in answers.size():
		var r := Answer.new(ui, i + 1, String(answers[i]))
		r.gui_input.connect(_over_row.bind(i))
		_list.add_child(r)
		_rows.append(r)
	_pick(0)
	_loose = 3

## Something in gold under the words: what we have just got.
func note(t: String) -> void:
	_note.text = t
	_note.visible = true
	_loose = 3

func _pick(i: int) -> void:
	_sel = clampi(i, 0, maxi(0, _rows.size() - 1))
	for j in _rows.size():
		_rows[j].light(j == _sel)

func _over_row(e: InputEvent, i: int) -> void:
	if e is InputEventMouseMotion:
		if i != _sel:
			_pick(i)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_answer(i)

func _answer(i: int) -> void:
	if _on and i >= 0 and i < _rows.size():
		chosen.emit(i)

func _all_said() -> bool:
	return _words.visible_characters < 0 or _shown >= _words.text.length()

## E, or a click beside the answers: first the rest of the words, then our answer.
func _confirm() -> void:
	if not _all_said() and not _quick:
		_shown = _words.text.length()
	else:
		_answer(_sel)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not _all_said():
		_shown = _words.text.length()

func _input(e: InputEvent) -> void:
	if not _on or ui.screen not in ["play", "roam"]:
		return
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		gone.emit()
	elif e is InputEventKey and e.pressed and not e.echo and _number(e) >= 0:
		get_viewport().set_input_as_handled()
		_answer(_number(e))
	elif e.is_action_pressed("interact") or e.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_confirm()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		_pick(_sel + (1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))

func _number(e: InputEventKey) -> int:
	var k := e.physical_keycode if e.physical_keycode != 0 else e.keycode
	if k > KEY_0 and k <= KEY_0 + _rows.size():
		return k - KEY_1
	if k > KEY_KP_0 and k <= KEY_KP_0 + _rows.size():
		return k - KEY_KP_1
	return -1

func _process(dt: float) -> void:
	if not visible:
		return
	if _loose > 0:
		# (the labels only know how high they are after the layout has run, and a pane never shrinks by itself)
		_loose -= 1
		_pane.offset_bottom = BOTTOM
		_pane.offset_top = BOTTOM
	_k = move_toward(_k, 1.0 if _on else 0.0, dt * (6.0 if _on else 8.0))
	modulate.a = _k
	position.y = 22.0 * (1.0 - smoothstep(0.0, 1.0, _k))
	mouse_filter = Control.MOUSE_FILTER_STOP if _on else Control.MOUSE_FILTER_IGNORE
	if _k <= 0.0:
		visible = false
		return
	if not _on:
		return
	_shown += dt * PACE
	_words.visible_characters = -1 if _shown >= _words.text.length() else int(_shown)
	if Engine.get_process_frames() > _born:
		if Input.is_action_just_pressed("move_forward") or Input.is_action_just_pressed("ui_up"):
			_pick(_sel - 1)
		elif Input.is_action_just_pressed("move_back") or Input.is_action_just_pressed("ui_down"):
			_pick(_sel + 1)
