class_name Admin
extends CanvasLayer
## The maker's own menu (F10): money, gear, the clock, the weather, snails, the town, places, and a camera that flies.
## It is there only on a computer where the right code has once been put into the address box of the "Join" screen.
## The game does not know that code, only what is left of it when it has been ground a great many times (KEY), so it
## cannot be read out of the game. It works for whoever runs the night: alone, or as the one who started the team;
## a guest can only use the page about the picture.

const KEY := "8d9e886e1e3027baf192bafd162496bace68f973c63fde696d80a967f98e93f5"
const SALT := "csigaszedo/admin/1:"
const ROUNDS := 60000
const FILE := "user://admin.bin"
const TOGGLE := KEY_F10
const WIDE := 640

static var ok := false                  # the code has been given on this computer

var m: Node                             # main.gd
var ui: UI
var cam: Camera3D                       # flying about (null: we see with our own eyes)

var _box: Control
var _tabs := {}                         # id -> its button
var _list: VBoxContainer
var _scroll: ScrollContainer
var _tab := "gear"
var _was_mouse := Input.MOUSE_MODE_VISIBLE
var _was_enabled := false
var _sure := false                      # "start over" has been pressed once
var _cam_speed := 6.0
var _cam_yaw := 0.0
var _cam_pitch := 0.0
var _clear := false                     # nothing of the display is shown
var _hands_off := false
var _numbers: Label
var _clock: Label
var _slider: HSlider

const TABS := [["gear", "Gear"], ["night", "Night"], ["snails", "Snails"], ["home", "Town"], ["places", "Places"], ["view", "View"]]
const GEAR := {"bucket": "Container", "tool": "Picking tool", "lamp": "Headlamp", "boots": "Boots", "coat": "Coat", "cart": "Handcart"}
const PLACES := [
	["home", "Home, at the gate"], ["van", "The buyer"], ["ter", "Town square"], ["templom", "Church"], ["bolt", "Store"], ["kut", "Windmill"],
	["kereszt", "Historical marker"], ["kaptarak", "Beehives"], ["rom", "Ruined cabin"], ["les", "Deer stand"], ["suni", "The hedgehog's nest"], ["pince", "Cellar entrance"],
	["kilato", "Lookout"], ["to_part", "Lakeside, boat"], ["allomas", "Train depot"], ["sorompo", "Railroad crossing"], ["gyumolcsos", "Orchard"],
	["malom", "Watermill"], ["viztorony", "Water tower"], ["radio", "Radio station"], ["var", "Old fort"], ["banya", "Quarry"],
]
const SKIES := [
	["Dry", {"rain": 0.0, "shower": false}, ""], ["Drizzle", {"rain": 0.28, "shower": false}, ""], ["Rain", {"rain": 0.62, "shower": false}, ""],
	["Storm", {"rain": 0.85, "shower": false}, "storm"], ["Fog", {"rain": 0.12, "shower": false}, "fog"],
]

# --- the code -------------------------------------------------------------------------------------

## Looks like one of our codes ("csiga-abcd-efgh-jkmn"): never an address, so it is not looked up anywhere.
static func is_code(text: String) -> bool:
	var p := text.strip_edges().to_lower().split("-")
	return p.size() == 4 and p[0] == "csiga" and p[1].length() == 4 and p[2].length() == 4 and p[3].length() == 4

static func ground(text: String) -> PackedByteArray:
	var b := (SALT + text.strip_edges().to_lower()).sha256_buffer()
	var h := HashingContext.new()
	for i in ROUNDS:
		h.start(HashingContext.HASH_SHA256)
		h.update(b)
		b = h.finish()
	return b

static func _fits(b: PackedByteArray) -> bool:
	return b.hex_encode().sha256_text() == KEY

## What is kept of it here opens the menu on this computer only.
static func _with_ours(b: PackedByteArray) -> PackedByteArray:
	var o := (SALT + OS.get_unique_id()).sha256_buffer()
	var out := PackedByteArray()
	for i in mini(b.size(), o.size()):
		out.append(b[i] ^ o[i])
	return out

static func give(text: String) -> bool:
	var b := ground(text)
	if not _fits(b):
		return false
	ok = true
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f:
		f.store_buffer(_with_ours(b))
	return true

## At the start: has it been given here before? (Or is it in the environment: the finished game being tried out.)
static func look_up() -> void:
	var here := OS.get_environment("CSIGA_KOD")
	if here != "" and is_code(here):
		ok = ok or _fits(ground(here))
	if FileAccess.file_exists(FILE):
		var b := FileAccess.get_file_as_bytes(FILE)
		ok = ok or (b.size() == 32 and _fits(_with_ours(b)))

## From now on it is here.
static func start(main: Node) -> void:
	if not ok or main.admin != null:
		return
	var a := Admin.new()
	a.m = main
	a.ui = main.ui
	main.admin = a
	main.add_child(a)

# --- opening and closing ------------------------------------------------------------------------------

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_numbers = Label.new()
	_numbers.position = Vector2(24, 20)
	_numbers.add_theme_font_override("font", ui.bold_font)
	_numbers.add_theme_font_size_override("font_size", 20)
	_numbers.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_numbers.add_theme_constant_override("outline_size", 6)
	_numbers.visible = false
	add_child(_numbers)

func is_open() -> bool:
	return _box != null and _box.visible

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e.physical_keycode == TOGGLE or e.keycode == TOGGLE):
		get_viewport().set_input_as_handled()
		if is_open():
			shut()
		else:
			open()
	elif is_open() and (e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		shut()
	elif cam and not is_open():
		if e is InputEventMouseMotion:
			var k := 0.0022 * float(Game.settings.sens)
			_cam_yaw -= e.relative.x * k
			_cam_pitch = clampf(_cam_pitch - e.relative.y * k, -1.5, 1.5)
			get_viewport().set_input_as_handled()
		elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_cam_speed = clampf(_cam_speed * (1.25 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), 0.4, 60.0)
			get_viewport().set_input_as_handled()
		elif e.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			_fly(false)

func open() -> void:
	if Splash.card or m._switching != "" or m.film or ui.screen in ["film", "custom", "settings"]:
		return
	if _box == null:
		_build()
	_was_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_was_enabled = m.player.enabled
	m.player.enabled = false
	_sure = false
	_box.visible = true
	_fill()
	Game.play("click", -8.0)

func shut() -> void:
	_box.visible = false
	if cam:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif ui.screen in ["play", "roam"]:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		m.player.enabled = true
	else:
		Input.mouse_mode = _was_mouse
		m.player.enabled = _was_enabled
	Game.play("click", -8.0)

## Test: --adm=... (main.gd) opens it at that page, presses the button that says so, and tells how things are after it.
## (_ stands for a space; page "go" with the name of a place goes there)
func test(page: String, words: String) -> void:
	words = words.replace("_", " ")
	if page == "go":
		_go(words)
		page = "shut"
	if page == "shut":
		if is_open():
			shut()
	else:
		if not is_open():
			open()
		if not is_open():
			print("[adm] does not open (screen %s)" % ui.screen)
			return
		_tab = page
		_fill()
	if words == "*":
		for p: Array in PLACES:
			var q := _spot(p[0])
			var f := _free(q) if q != Vector3.INF else q
			print("[adm] %s: %s, we stand %.1f m from it, water %.2f, solid %s" % [p[1], str(q.snapped(Vector3(0.1, 0.1, 0.1))), Vector2(f.x - q.x, f.z - q.z).length(), m.world.water_depth(f.x, f.z), str(m.world.is_solid(f.x, f.z))])
		return
	var hit := words == ""
	if _list == null:
		return
	for b: Button in _list.find_children("*", "Button", true, false):
		if not hit and b.text == words:
			hit = true
			if b.disabled:
				print("[adm] greyed out: ", words)
			else:
				b.pressed.emit()
	print("[adm] %s / %s%s: money %d, gear %s, skills %s, t %.0f%s, snails %d, bucket %.2f kg, page %d, village %s, debt %s, rain %.2f, deer %s, hog %s, at %s, mode %d, screen %s" % [page, words, "" if hit else " (NOT FOUND)",
		Game.money, str(Game.lv.values()), str(Game.skill), m.t, " (stopped)" if m.night_stop else "", m.field.snails.size(), m._kg(m.buckets.get(Net.me(), [])), int(Game.story.ch), str(Game.village), str(Game.debt.paid),
		m.world._rain, str(m.deer != null), str(m.hog != null), str(m.player.position.snapped(Vector3(0.1, 0.1, 0.1))), m.mode, ui.screen])

func _build() -> void:
	_box = Control.new()
	_box.theme = ui.theme_res
	_box.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_box.offset_right = WIDE + 56
	add_child(_box)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.058, 0.052, 0.95)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.add_child(bg)
	var edge := ColorRect.new()
	edge.color = UI.ACCENT
	edge.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	edge.offset_left = -3
	_box.add_child(edge)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 28
	v.offset_right = -28
	v.offset_top = 22
	v.offset_bottom = -18
	v.add_theme_constant_override("separation", 12)
	_box.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var name_l := ui._label("Admin menu", 40, ui.title_font)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_l)
	var close := _small("F10  close", shut, 130)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(close)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	v.add_child(tabs)
	for t: Array in TABS:
		var b := Button.new()
		b.text = t[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 18)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			_tab = t[0]
			_sure = false
			_scroll.scroll_vertical = 0
			Game.play("click", -8.0)
			_fill())
		tabs.add_child(b)
		_tabs[t[0]] = b
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)

# --- what the pages are put together from -------------------------------------------------------------

func _small(text: String, what: Callable, wide := 64, on := true) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(wide, 40)
	b.add_theme_font_size_override("font_size", 18)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not on
	b.pressed.connect(func():
		Game.play("click", -8.0)
		what.call())
	return b

func _head(text: String) -> void:
	var l := ui._label(text, 17, ui.caps_font, UI.GOLD)
	_list.add_child(l)

func _note(text: String) -> void:
	var l := ui._label(text, 18, ui.body_font, UI.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDE - 40
	_list.add_child(l)

## A picture, a name with a line under it, and buttons: [words, what they do, (can it be pressed), (how wide)].
func _row(icon: String, title: String, sub: String, buttons: Array) -> void:
	var rp: Array = ui._row_panel()
	var row: HBoxContainer = rp[1]
	row.add_theme_constant_override("separation", 8)
	if icon != "":
		row.add_child(HudIcon.make(icon, 36, ui.bold_font))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", -2)
	info.add_child(ui._label(title, 19, ui.bold_font))
	if sub != "":
		info.add_child(ui._label(sub, 16, ui.body_font, UI.MUTED))
	row.add_child(info)
	for b: Array in buttons:
		row.add_child(_small(b[0], b[1], int(b[3]) if b.size() > 3 else 56, bool(b[2]) if b.size() > 2 else true))
	_list.add_child(rp[0])

## Buttons side by side, over the whole width.
func _strip(buttons: Array) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	for b: Array in buttons:
		var s := _small(b[0], b[1], 40, bool(b[2]) if b.size() > 2 else true)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(s)
	_list.add_child(h)

func _yes(on: bool) -> String:
	return "Yes" if on else "No"

func _fill() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_clock = null
	_slider = null
	for id: String in _tabs:
		ui._tab_style(_tabs[id], id == _tab)
	if Net.mode == Net.Mode.CLIENT and _tab != "view":
		_note("You are a guest in this crew. This page only works when you play alone or host the crew yourself.")
		return
	match _tab:
		"gear":
			_page_gear()
		"night":
			_page_night()
		"snails":
			_page_snails()
		"home":
			_page_home()
		"places":
			_page_places()
		"view":
			_page_view()

## Something about the team's things has changed: everybody hears of it, and it is saved.
func _changed() -> void:
	Game.team_awards()
	Game.money_changed.emit(Game.money)
	Game.gear_changed.emit()
	Game.base_changed.emit()
	Game.save_game()
	if Net.mode != Net.Mode.NONE:
		var d := Game.progress_state()
		d["hush"] = true
		Net.to_all("progress", d)
	ui._refresh_menu()
	_fill()

# --- money and gear --------------------------------------------------------------------------------------

func _money(cents: int) -> void:
	Game.money = maxi(0, Game.money + cents)
	_changed()

func _step(id: String, d: int) -> void:
	Game.lv[id] = clampi(int(Game.lv[id]) + d, 0, Game.steps_of(id))
	_changed()

func _page_gear() -> void:
	_row("coin", "Money", Game.fmt_money(Game.money), [["zero", func(): _money(-Game.money), true, 72], ["+$100", func(): _money(10000), true, 76], ["+$1000", func(): _money(100000), true, 84]])
	_head("Gear")
	for u: Dictionary in Game.UPGRADES:
		var id: String = u.id
		var l := int(Game.lv[id])
		var top := Game.steps_of(id)
		var what := Game.step_name(id, l) if l > 0 or id in ["bucket", "tool"] else "none"
		_row(Game.step_icon(id, l), GEAR[id], "%s  ·  %d / %d" % [what, l, top], [["−", _step.bind(id, -1), l > 0], ["+", _step.bind(id, 1), l < top]])
	_strip([
		["Everything to the top", func():
			for u: Dictionary in Game.UPGRADES:
				Game.lv[u.id] = Game.steps_of(u.id)
			_changed()],
		["Everything back to the start", func():
			for u: Dictionary in Game.UPGRADES:
				Game.lv[u.id] = 0
			_changed()]])
	_head("Skills (only yours)")
	for i in Game.SKILLS.size():
		var id: String = Game.SKILLS[i]
		var l := Game.skill_lv(id)
		var put := func(d: int):
			Game.skill[i] = clampi(l + d, 0, Game.SKILL_MAX)
			Game.save_awards()
			Net.update_look()
			ui.refresh_lobby()
			_fill()
		_row(Game.SKILL_ICON[id], Game.t("sk_" + id), "%d / %d" % [l, Game.SKILL_MAX], [["−", put.bind(-1), l > 0], ["+", put.bind(1), l < Game.SKILL_MAX]])
	_head("Garden")
	_row("lettuce", "Lettuce", "%d heads" % Game.lettuce, [["+10", func():
		Game.lettuce += 10
		_changed()]])

# --- the night --------------------------------------------------------------------------------------------

func _playing() -> bool:
	return m.mode == m.Mode.PLAY and m.running

func _tell_all(d: Dictionary) -> void:
	Net.to_all("adm", d)

func _sky(rain: Dictionary, what: String) -> void:
	var k: float = m.t / m.length
	var info := rain.duplicate()
	info["sky"] = what
	info["sky_at"] = k - 0.055
	info["sky_to"] = 3.0
	_tell_all({"info": info})
	_fill()

func _clock_text(k: float) -> String:
	var h := lerpf(Game.CLOCK_START, Game.CLOCK_END, clampf(k, 0.0, 1.0))
	return "%02d:%02d" % [int(h) % 24, int(fmod(h, 1.0) * 60.0)]

func _page_night() -> void:
	if not _playing():
		_note("Time, weather and animals can be set at night, while you are picking.")
		_head("Which night comes next")
		var put := func(n: int, s: int):
			Game.season = maxi(1, Game.season + s)
			Game.night = clampi(Game.night + n, 1, Game.nights_in_season())
			_changed()
		_row("moon", "Night", "%d / %d  ·  %s" % [Game.night, Game.nights_in_season(), Game.date_text()], [["−", put.bind(-1, 0), Game.night > 1], ["+", put.bind(1, 0), Game.night < Game.nights_in_season()]])
		_row("star", "Season", str(Game.season), [["−", put.bind(0, -1), Game.season > 1], ["+", put.bind(0, 1)]])
		return
	_head("Time")
	var rp: Array = ui._row_panel()
	var row: HBoxContainer = rp[1]
	_clock = ui._label(_clock_text(m.t / m.length), 24, ui.bold_font)
	_clock.custom_minimum_size.x = 80
	row.add_child(_clock)
	_slider = HSlider.new()
	_slider.min_value = 0.0
	_slider.max_value = 0.99
	_slider.step = 0.005
	_slider.value = m.t / m.length
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.custom_minimum_size.y = 36
	_slider.focus_mode = Control.FOCUS_NONE
	_slider.value_changed.connect(func(x: float):
		_clock.text = _clock_text(x)
		_tell_all({"t": x * float(m.length)}))
	row.add_child(_slider)
	_list.add_child(rp[0])
	_strip([["Let time run on" if m.night_stop else "Stop the time", func():
		_tell_all({"stop": not m.night_stop})
		_fill()], ["End the night", func():
			shut()
			m._host_end_night()]])
	_head("Weather")
	var skies: Array = []
	for s: Array in SKIES:
		skies.append([s[0], _sky.bind(s[1], s[2])])
	_strip(skies)
	_strip([["Snail rush", func(): Net.to_all("rush", m.RUSH_SECS)], ["Lightning", func(): Net.to_all("flash", 1.4)]])
	_head("Animals")
	var rng := RandomNumberGenerator.new()
	var room: bool = m.world.beast_spot(rng, [m.player.global_position], 22.0) != Vector3.INF
	if not room:
		_note("They don't come out among the houses. Go out to the fields, the woods or the lakeside.")
	_strip([
		["Call the deer", func():
			m.beasts_now = true
			m._deer_at = m.t
			_fill(), room and m.deer == null and m.world.deer_ok],
		["Call the hedgehog", func():
			m.beasts_now = true
			m._hog_at = m.t
			_fill(), room and m.hog == null and m.world.hog_ok],
		["Call the birds", func():
			m.beasts_now = true
			m.birds.at = m.t
			_fill(), m.world.hog_ok and not m.birds.any()]])

# --- snails --------------------------------------------------------------------------------------------------

## So many of a kind, on the ground in front of us.
func _snails(sp: int, n: int, mm := 0.0) -> void:
	var f: SnailField = m.field
	var p: Player = m.player
	var c := p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 0, -1.7 - 0.05 * n)
	var out: Array = []
	for i in n:
		var d := f.make_snail(m.world.snail_spot_near(f.rng, c, 0.0, 0.35 + 0.16 * n))
		d["sp"] = sp
		if Snail.RARE.has(sp):
			var r: Array = Snail.RARE[sp]
			d["mm"] = snappedf(f.rng.randf_range(float(r[3]), float(r[4])), 0.1)
			d["up"] = true
		else:
			d["mm"] = mm if mm > 0.0 else snappedf(clampf(f.rng.randfn(20.5, 2.2), 15.0, 25.0) if sp == Snail.Species.GROVE else clampf(f.rng.randfn(31.0, 5.0), 18.0, 46.0), 0.1)
		out.append(d)
	Net.to_all("snail_add", out)

func _fill_bucket() -> void:
	var id: int = Net.me()
	var b: Array = m.buckets.get(id, [])
	var kg: float = m._kg(b)
	for i in 900:
		var d: Dictionary = m.field.make_snail(m.player.global_position)
		if Snail.is_rare(int(d.sp)):
			continue
		var more: float = m._kg([[d.mm, d.sp]])
		if kg + more > Net.capacity(id):
			break
		kg += more
		b.append([float(d.mm), int(d.sp)])
	m.buckets[id] = b
	Net.to_peer(id, "bucket", b)

func _page_snails() -> void:
	if not _playing():
		_note("Snails can be put down at night, while you are picking. They appear in the grass in front of you.")
		return
	_strip([["Fill the bucket", _fill_bucket], ["Giant snail", _snails.bind(Snail.Species.ROMAN, 1, 47.0)], ["Make them all vanish", func():
		var gone: Array = []
		for s: Snail in m.field.snails.values():
			if s.state == Snail.State.CRAWL and s.species != Snail.Species.GOLDEN:
				gone.append(s.id)
		Net.to_all("snail_far", gone)]])
	for name_: String in Snail.Species:
		var sp: int = Snail.Species[name_]
		if sp == Snail.Species.GOLDEN:
			continue
		var worth := "worth %s at home" % Game.fmt_money(Game.kept_value(sp, (float(Snail.RARE[sp][3]) + float(Snail.RARE[sp][4])) * 0.5)) if Snail.RARE.has(sp) else "goes into the bucket"
		_row(String(Snail.RARE[sp][0]) if Snail.RARE.has(sp) else "snail", Snail.species_name(sp), worth, [["1", _snails.bind(sp, 1)], ["10", _snails.bind(sp, 10)]])

# --- the town, the notebook, what is at home ---------------------------------------------------------------------

func _flip(list: Array, id: String) -> void:
	if list.has(id):
		list.erase(id)
	else:
		list.append(id)
	_changed()

func _page_home() -> void:
	_head("Notebook")
	var ch := int(Game.story.ch)
	var last := Game.CHAPTERS.size()
	_row("map", "Page", "done" if Game.story_done() else "%d / %d  ·  %s" % [ch + 1, last, Game.t("ch_" + String(Game.chapter().id) + "_t")], [["Finish this page", func():
		Game.money += int(Game.chapter().reward)
		Game.story.ch = ch + 1
		_changed(), ch < last, 160]])
	_row("map", "Torn pages", "%d / %d" % [Game.pages.size(), Village.PAGES.size()], [["none", func():
		Game.pages = []
		_changed(), true, 76], ["all", func():
		Game.pages = Village.PAGES.duplicate()
		_changed(), true, 76]])
	var pay := func(d: int):
		Game.debt = Village.fresh_debt()
		Game.debt.paid = clampi(paid() + d, 0, Village.DEBT.size())
		Game.debt.next = int(Game.story.nights) + Village.EVERY
		_changed()
	_row("coin", "Payments made", "%d / %d%s" % [paid(), Village.DEBT.size(), "  ·  the repo man is here" if bool(Game.debt.due) else ""], [["call him", func():
		Game.debt.due = true
		_changed(), not bool(Game.debt.due) and not Village.debt_settled(), 76], ["−", pay.bind(-1), paid() > 0], ["+", pay.bind(1), not Village.debt_settled()]])
	_strip([["Make the next night festival night", func():
		for r: Dictionary in Village.REPAIRS:
			if not Game.village.has(r.id):
				Game.village.append(r.id)
		Game.debt = Village.fresh_debt()
		Game.debt.paid = Village.DEBT.size()
		Game.pages = Village.PAGES.duplicate()
		Game.story.ch = maxi(int(Game.story.ch), Game.CHAPTERS.size() - 1)
		Game.fest.last = ""
		_changed(), not Village.fest_ready()]])
	_head("Repairs in town")
	for r: Dictionary in Village.REPAIRS:
		var on := Village.has(r.id)
		_row(String(r.icon), Game.t("v_" + String(r.id)), "done" if on else "not done yet", [["break" if on else "fix", _flip.bind(Game.village, r.id), true, 124]])
	_head("Garden and home")
	for g: Dictionary in Game.GARDEN:
		var id: String = g.id
		_row(String({"bed": "lettuce", "glass": "glasshouse"}.get(id, id)), Game.t("g_" + id), _yes(Game.garden.has(id)), [["remove" if Game.garden.has(id) else "add", func():
			if Game.garden.has(id):
				Game.garden.erase(id)
			else:
				Game.garden[id] = true
			_changed(), true, 124]])
	_row("tank", "Terrariums", "%d / %d" % [Game.tanks, Game.max_tanks()], [["−", func():
		Game.tanks -= 1
		_let_go()
		_changed(), Game.tanks > 1], ["+", func():
		Game.tanks += 1
		_changed(), Game.tanks < Game.max_tanks()]])
	_row("aqua", "Aquarium", _yes(Game.aquarium), [["remove" if Game.aquarium else "add", func():
		Game.aquarium = not Game.aquarium
		_let_go()
		_changed(), true, 124]])
	_row("bus", "Bus instead of the camper", _yes(Game.vehicle > 0), [["remove" if Game.vehicle > 0 else "add", func():
		Game.vehicle = 0 if Game.vehicle > 0 else 1
		Game.tanks = mini(Game.tanks, Game.max_tanks())
		_let_go()
		_changed(), m.mode != m.Mode.PLAY, 124]])
	_row("star", "Rare snails at home", "%d" % Game.collection.size(), [["none", func():
		Game.collection = []
		_changed(), true, 76], ["one of each", func():
		for sp: int in Snail.RARE:
			if sp != Snail.Species.GOLDEN and not Village.perk(sp) and Game.has_room(sp):
				Game.collection.append([sp, (float(Snail.RARE[sp][3]) + float(Snail.RARE[sp][4])) * 0.5, randf() * 100.0])
		_changed(), true, 124]])
	_row("map", "Locations", "%d / %d" % [Game.maps.size(), Maps.LIST.size()], [["all", func():
		Game.maps = Maps.LIST.duplicate()
		_changed(), Game.maps.size() < Maps.LIST.size(), 124]])
	_head("From the beginning")
	if m.mode == m.Mode.PLAY:
		_note("You can start a new game from the main menu or from home.")
	else:
		_strip([["Sure? Everything will be lost! Press again" if _sure else "Erase everything, new game", func():
			if not _sure:
				_sure = true
				_fill()
				return
			_sure = false
			Game.reset_game()
			_changed()]])

## The snails there is no room for any more at home.
func _let_go() -> void:
	var was := Game.collection
	Game.collection = []
	for e: Array in was:
		if int(e[0]) == Snail.Species.GOLDEN or Game.has_room(int(e[0])):
			Game.collection.append(e)

func paid() -> int:
	return int(Game.debt.paid)

# --- places -------------------------------------------------------------------------------------------------------------

func _spot(id: String) -> Vector3:
	var w: World = m.world
	if id == "home":
		return w.spawn
	if id == "van":
		return w.scale_pos
	var v := w as WorldValley
	if v == null:
		return Vector3.INF
	var j: Dictionary = v.J
	if (j.places as Dictionary).has(id):
		return Vector3(float(j.places[id][0]), 0, float(j.places[id][1]))
	if (j.houses as Dictionary).has(id):
		# before its door
		var h: Array = j.houses[id]
		var out := Basis(Vector3.UP, float(h[3])) * Vector3(0, 0, float(h[5]) + 1.6)
		return Vector3(float(h[0]) + out.x, 0, float(h[2]) + out.z)
	if id == "pince":
		return v.things.hatch_at()
	return Vector3.INF

## The nearest place to stand to that: not in a wall, not in the water.
func _free(p: Vector3) -> Vector3:
	var w: World = m.world
	for i in 220:
		var r := 0.35 * sqrt(float(i))
		var a := i * 2.399963
		var x := p.x + cos(a) * r
		var z := p.z + sin(a) * r
		var ok_here := true
		for q: Vector2 in [Vector2.ZERO, Vector2(0.35, 0), Vector2(-0.35, 0), Vector2(0, 0.35), Vector2(0, -0.35)]:
			ok_here = ok_here and not w.is_solid(x + q.x, z + q.y)
		if ok_here and w.water_depth(x, z) < 0.25:
			return Vector3(x, 0, z)
	return p

func _go(id: String) -> void:
	var p := _spot(id)
	if p == Vector3.INF:
		return
	if cam:
		_fly(false)
	var pl: Player = m.player
	var at := _free(p)
	var to := p - at
	pl.spawn_at(at, atan2(-to.x, -to.z) if to.length() > 0.4 else pl.yaw)
	shut()

func _page_places() -> void:
	if not (m.mode == m.Mode.PLAY or ui.screen == "roam"):
		_note("You can jump to a place while walking: at home after Esc, or at night.")
		return
	for p: Array in PLACES:
		if _spot(p[0]) != Vector3.INF:
			_row("", p[1], "", [["go", _go.bind(p[0]), true, 90]])
	for id: int in m.remotes:
		var rp: Node3D = m.remotes[id]
		_row("people", Net.player_name(id), "", [["go", func():
			var at := _free(rp.global_position)
			m.player.spawn_at(at, m.player.yaw)
			shut(), true, 90]])

# --- the picture ---------------------------------------------------------------------------------------------------------

func _page_view() -> void:
	_row("", "Display", "the texts and icons during play", [["show" if _clear else "hide", func():
		_clear = not _clear
		_show_display()
		_fill(), true, 124]])
	_row("", "Hands", "your own hands and the tools", [["show" if _hands_off else "hide", func():
		_hands_off = not _hands_off
		_show_hands()
		_fill(), true, 124]])
	var walking: bool = m.mode == m.Mode.PLAY or ui.screen == "roam"
	_row("", "Free camera", "WASD, Space up, Ctrl down, Shift fast, wheel: speed, Esc back", [["back" if cam else "start", func():
		_fly(cam == null)
		shut(), walking, 124]])
	_row("", "Numbers", "frames, draw calls, snails", [["hide" if _numbers.visible else "show", func():
		_numbers.visible = not _numbers.visible
		_fill(), true, 124]])
	_head("Walking")
	var fast: Array = []
	for k: float in [1.0, 2.0, 4.0]:
		fast.append(["%d×" % int(k) if k > 1.0 else "normal pace", func():
			m.player.adm_speed = k
			_fill(), m.player.adm_speed != k])
	_strip(fast)
	_row("", "Slipping in the mud", "while running", [["allow" if m.player.adm_sure else "never", func():
		m.player.adm_sure = not m.player.adm_sure
		_fill(), true, 124]])

func _show_display() -> void:
	for c: CanvasItem in [ui.hud, ui.home, ui.news]:
		if c:
			c.modulate.a = 0.0 if _clear else 1.0

func _show_hands() -> void:
	if m.mode == m.Mode.PLAY:
		m.player.view.visible = not (_hands_off or cam)

## Leaves our picker standing where they are, for everybody to see, and flies about.
func _fly(on: bool) -> void:
	var p: Player = m.player
	if on == (cam != null):
		return
	if on:
		var was := get_viewport().get_camera_3d()
		cam = Camera3D.new()
		m.add_child(cam)
		cam.global_transform = was.global_transform
		cam.fov = was.fov
		cam.near = 0.05
		cam.far = was.far
		cam.attributes = m.world.cam_attr
		_cam_yaw = cam.rotation.y
		_cam_pitch = cam.rotation.x
		cam.current = true
		p.enabled = false
		p.rig.set_first_person(false)
		p._own_layers(1)
	else:
		cam.queue_free()
		cam = null
		p.camera.current = true
		p.rig.set_first_person(true)
		p._own_layers()
		p.enabled = ui.screen in ["play", "roam"] and not is_open()
	_show_hands()

func _process(dt: float) -> void:
	if _clear:
		_show_display()                       # (a new language builds the display anew)
	if _hands_off or cam:
		_show_hands()
	if _numbers.visible:
		_numbers.text = "%d fps   %d draws   %.2f M triangles   %d snails" % [Engine.get_frames_per_second(), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0, m.field.snails.size()]
	if is_open():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if _slider and _playing() and not _slider.has_focus() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_slider.set_value_no_signal(m.t / m.length)
			_clock.text = _clock_text(m.t / m.length)
		return
	if cam == null:
		return
	if not (ui.screen in ["play", "roam"]):
		_fly(false)                           # the night is over
		return
	var v := Vector3.ZERO
	var flat := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	v.x = flat.x
	v.z = flat.y
	v = Basis(Vector3.UP, _cam_yaw) * Basis(Vector3.RIGHT, _cam_pitch) * v
	v.y += (1.0 if Input.is_action_pressed("jump") else 0.0) - (1.0 if Input.is_action_pressed("crouch") else 0.0)
	cam.position += v * _cam_speed * (4.0 if Input.is_action_pressed("sprint") else 1.0) * dt
	cam.position.y = maxf(cam.position.y, m.world.ground_y(cam.position.x, cam.position.z) + 0.08)
	cam.rotation = Vector3(_cam_pitch, _cam_yaw, 0)
