class_name Splash
extends CanvasLayer
## The studio card at start-up: a paprika drops in, PAPRIKASSS pops up letter by letter (the
## three S's keep hissing like a snake), "presents" fades in, the pepper sizzles, then it all
## fades into the menu.
## Everything moves by transform and colour only, worked out from the wall clock in tick(), so
## it keeps playing while the first place is being built and the main loop is busy.

signal finished
signal going                       # it starts to fade: from now on the game behind can be seen

const WORD := "PAPRIKASSS"
const BG := Color(0.075, 0.05, 0.04)
const CREAM := Color(1.0, 0.94, 0.84)
const RED := Color(0.83, 0.16, 0.1)
const DROP_AT := 0.15
const LAND_AT := 0.55
const LETTERS_AT := 0.72
const LETTER_GAP := 0.075
const MIN_TIME := 3.3              # the card stays at least this long, even if the game is ready
const FADE := 0.55

static var card: Splash            # the one on the screen (null: none)

var ahead: Ahead                   # what has been read for the first place: kept until that stands
var share := 0.0                   # 0..1: how far the game behind has got (the thin line at the bottom)
var _shown := 0.0
var _line: ColorRect
var _t0 := 0
var _root: Control
var _black: ColorRect
var _chili: Node2D
var _letters: Array[Node2D] = []    # each letter's Label sits in a Node2D, which is what moves
var _presents: Node2D
var _word_y := 0.0
var _steam: Array[Node2D] = []
var _popped := 0
var _sizzled := false
var _ready_at := -1.0             # when the game behind said it was ready
var _fade_at := -1.0
var _done := false
var _center := Vector2(960, 540)
var _shots: Array = []            # test: splash times (ms) to save a picture at
var _shot_to := ""

func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_t0 = Time.get_ticks_msec()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	# a warm glow behind the word, like a lamp over a kitchen table
	var glow := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(0.36, 0.14, 0.07, 0.55))
	g.set_color(1, Color(0.36, 0.14, 0.07, 0.0))
	gt.gradient = g
	glow.texture = gt
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(glow)
	_center = _root.get_viewport_rect().size * 0.5
	_build_line()
	_build_chili()
	_build_word()
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 1)
	_black.modulate.a = 1.0
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_black)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--splash_shots="):
			for v in a.trim_prefix("--splash_shots=").split(","):
				_shots.append(int(v))
		elif a.begins_with("--shot="):
			_shot_to = a.trim_prefix("--shot=")
	tick()

## The game behind is built and waiting: the card may go once it has played.
func game_ready() -> void:
	if _ready_at < 0.0:
		_ready_at = _now()

## The card's own clock: it follows the wall clock but never jumps more than a twentieth of a
## second, so a long hitch (the first frame of the 3D scene, say) pauses the show instead of
## skipping half of it.
var _clock := 0.0
var _last_ms := -1

func _now() -> float:
	var ms := Time.get_ticks_msec()
	if _last_ms >= 0:
		_clock += minf((ms - _last_ms) / 1000.0, 0.05)
	_last_ms = ms
	return _clock

func _process(_dt: float) -> void:
	tick()

func _input(e: InputEvent) -> void:
	# a key or a click skips it, once there's a menu to skip to; until then nothing gets past the card
	if _done:
		return
	if (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		if e.is_pressed() and _ready_at >= 0.0 and _fade_at < 0.0:
			_fade_at = _now()
			going.emit()

## Is the menu already to be seen behind it?
func over() -> bool:
	return _done or _fade_at >= 0.0

func tick() -> void:
	if _done:
		return
	if Game._trace_at >= 0:
		var ms := Time.get_ticks_msec()
		if _last_ms >= 0 and ms - _last_ms > 40:
			var c := []
			for i in range(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION + 1):
				c.append(RenderingServer.get_rendering_info(i))
			print("[gap] %5d ms at %.2f s of the card  (%s)  pipelines canvas/mesh/surface/draw/special %s" % [ms - _last_ms, _clock, Game.stage, c])
	Game.guard.beat()
	var t := _now()
	_black.modulate.a = clampf(1.0 - t / 0.3, 0.0, 1.0)
	_shown = lerpf(_shown, share if _ready_at < 0.0 else 1.0, 0.12)
	_line.scale.x = maxf(0.0001, _shown)
	_line.modulate.a = 0.75 * clampf((t - 1.2) / 0.6, 0.0, 1.0)
	_animate_chili(t)
	_animate_word(t)
	if _fade_at < 0.0 and _ready_at >= 0.0 and t >= maxf(MIN_TIME, _ready_at + 0.2):
		_fade_at = t
		going.emit()
	if _fade_at >= 0.0:
		var k := clampf((t - _fade_at) / FADE, 0.0, 1.0)
		_root.modulate.a = 1.0 - k * k * (3.0 - 2.0 * k)
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if k >= 1.0:
			_done = true
			card = null
			finished.emit()
			queue_free()
			if not _shots.is_empty() or _shot_to != "" and OS.get_cmdline_user_args().has("--splash"):
				Game.quit()
	if not _shots.is_empty() and t * 1000.0 >= float(_shots[0]):
		var ms: int = _shots.pop_front()
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s_%d.png" % [_shot_to.trim_suffix(".png"), ms])
		print("[splash shot] %d at %.2f s" % [ms, t])

## How far it has got: a thin red line along the bottom edge.
func _build_line() -> void:
	_line = ColorRect.new()
	_line.color = RED
	_line.anchor_right = 1.0
	_line.anchor_top = 1.0
	_line.anchor_bottom = 1.0
	_line.offset_top = -5.0
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_line)

# --- the pepper ---------------------------------------------------------------------------

## A long Hungarian paprika, a little bent, drawn as a few layered shapes so it has a dark
## side, a lit side and a wet shine, with a green cap and a curled stem.
func _build_chili() -> void:
	_chili = Node2D.new()
	_root.add_child(_chili)
	var spine := func(u: float) -> Vector2:
		# quadratic curve from the shoulder (u = 0) to the tip (u = 1)
		var a := Vector2(0, -92)
		var b := Vector2(-62, 30)
		var c := Vector2(34, 128)
		return a.lerp(b, u).lerp(b.lerp(c, u), u)
	var width := func(u: float) -> float:
		var w := 58.0 * pow(1.0 - u, 0.8) + 3.0
		if u < 0.1:
			w *= sqrt(u / 0.1) * 0.35 + 0.65
		return w
	_chili.add_child(_pepper_poly(spine, width, 1.0, 0.0, Color(0.5, 0.06, 0.04)))
	_chili.add_child(_pepper_poly(spine, width, 0.88, 0.05, Color(0.7, 0.1, 0.06)))
	_chili.add_child(_pepper_poly(spine, width, 0.74, 0.11, RED))
	_chili.add_child(_pepper_poly(spine, width, 0.56, 0.18, Color(0.9, 0.23, 0.14)))
	_chili.add_child(_pepper_poly(spine, width, 0.36, 0.25, Color(0.97, 0.34, 0.21)))
	# the shine: a thin streak down the lit side
	var hl := Polygon2D.new()
	var pts := PackedVector2Array()
	var back := PackedVector2Array()
	for i in 13:
		var u := lerpf(0.14, 0.62, i / 12.0)
		var p: Vector2 = spine.call(u)
		var d: Vector2 = (spine.call(u + 0.01) - p).normalized()
		var n := Vector2(d.y, -d.x)
		if n.x > 0.0:
			n = -n
		var w: float = width.call(u)
		var thick := sin(PI * (i / 12.0)) * w * 0.09
		pts.append(p + n * w * 0.3)
		back.append(p + n * (w * 0.3 - thick))
	back.reverse()
	pts.append_array(back)
	hl.polygon = pts
	hl.color = Color(1, 0.93, 0.88, 0.6)
	_chili.add_child(hl)
	# a small second glint lower down
	var dot := _ellipse(Vector2(-27, 4), Vector2(5, 3), Color(1, 0.95, 0.9, 0.5))
	dot.rotation = 0.9
	_chili.add_child(dot)
	# the green cap: five soft lobes over the shoulder
	var cap := Polygon2D.new()
	var cp := PackedVector2Array()
	for i in 41:
		var a := lerpf(PI * 1.02, -0.02, i / 40.0)
		var r := 33.0 + 6.0 * absf(sin(a * 2.5))
		cp.append(Vector2(cos(a) * r, -90 + sin(a) * -r * 0.5 + 4.0))
	# five sepals hanging down over the shoulder
	for i in 31:
		var u := i / 30.0
		var x := lerpf(33.0, -33.0, u)
		var lobe := absf(sin(u * PI * 5.0))
		cp.append(Vector2(x, -84.0 + 13.0 * lobe * (1.0 - absf(u - 0.5))))
	cap.polygon = cp
	cap.color = Color(0.22, 0.42, 0.14)
	_chili.add_child(cap)
	var cap_hi := _ellipse(Vector2(-8, -96), Vector2(14, 4), Color(0.42, 0.66, 0.26, 0.85))
	_chili.add_child(cap_hi)
	# the stem: up and hooked over
	var stem := Line2D.new()
	var sp := PackedVector2Array()
	for i in 12:
		var u := i / 11.0
		sp.append(Vector2(sin(u * 1.9) * 26.0, -100.0 - 34.0 * sin(u * 1.4)))
	stem.points = sp
	stem.width = 11.0
	stem.width_curve = Curve.new()
	stem.width_curve.add_point(Vector2(0, 1))
	stem.width_curve.add_point(Vector2(1, 0.55))
	stem.default_color = Color(0.27, 0.45, 0.16)
	stem.begin_cap_mode = Line2D.LINE_CAP_ROUND
	stem.end_cap_mode = Line2D.LINE_CAP_ROUND
	_chili.add_child(stem)
	# steam that rises off it once it sizzles
	for i in 3:
		var puff := Node2D.new()
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		puff.material = add
		for j in 3:
			var e := _ellipse(Vector2((j - 1) * 11.0, -absf(j - 1) * 5.0), Vector2(16, 13), Color(0.5, 0.42, 0.36, 0.5))
			e.use_parent_material = true
			puff.add_child(e)
		puff.modulate.a = 0.0
		_chili.add_child(puff)
		_steam.append(puff)

## One layer of the pepper's body. shift > 0 moves it toward the lit (left) side.
func _pepper_poly(spine: Callable, width: Callable, scale_w: float, shift: float, col: Color) -> Polygon2D:
	var lit := PackedVector2Array()     # the left edge, shoulder to tip
	var shade := PackedVector2Array()   # the right edge, shoulder to tip
	var n_seg := 30
	var n0 := Vector2.ZERO
	for i in n_seg + 1:
		var u := i / float(n_seg)
		var p: Vector2 = spine.call(u)
		var d: Vector2 = (spine.call(minf(u + 0.01, 1.0)) - spine.call(maxf(u - 0.01, 0.0))).normalized()
		var n := Vector2(d.y, -d.x)
		if n.x > 0.0:
			n = -n                       # n points to the left side
		if i == 0:
			n0 = n
		var w: float = width.call(u) * 0.5
		var c := p + n * w * shift * 2.0
		lit.append(c + n * w * scale_w)
		shade.append(c - n * w * scale_w)
	var pts := PackedVector2Array()
	# over the rounded shoulder, from the left edge to the right one
	var p0: Vector2 = spine.call(0.0)
	var w0: float = width.call(0.0) * 0.5
	var c0 := p0 + n0 * w0 * shift * 2.0
	for i in 9:
		var a := PI + PI * (i / 8.0)
		pts.append(c0 + Vector2(cos(a) * w0 * scale_w, sin(a) * w0 * scale_w * 0.42))
	for i in range(1, shade.size()):
		pts.append(shade[i])
	for i in range(lit.size() - 2, 0, -1):
		pts.append(lit[i])
	var poly := Polygon2D.new()
	poly.polygon = pts
	poly.color = col
	poly.antialiased = true
	return poly

func _ellipse(c: Vector2, r: Vector2, col: Color) -> Polygon2D:
	var p := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	p.polygon = pts
	p.color = col
	p.antialiased = true
	return p

func _animate_chili(t: float) -> void:
	var home := _center + Vector2(0, -262)
	if t < DROP_AT:
		_chili.position = home + Vector2(0, -900)
		return
	if t < LAND_AT:
		var k := (t - DROP_AT) / (LAND_AT - DROP_AT)
		_chili.position = home + Vector2(0, -900 * (1.0 - k * k))
		_chili.rotation = 0.5 * (1.0 - k)
		_chili.scale = Vector2(0.92, 1.1) * 1.45
		return
	var s := t - LAND_AT
	# a squash on landing that springs back
	var sq := exp(-s * 7.0) * cos(s * 22.0)
	_chili.position = home + Vector2(0, 14.0 * sq)
	_chili.scale = Vector2(1.0 + 0.22 * sq, 1.0 - 0.2 * sq) * 1.45
	_chili.rotation = 0.07 * sin(s * 2.1) * minf(1.0, s * 2.0)
	# the sizzle once the word is all there
	var hot := LETTERS_AT + LETTER_GAP * WORD.length() + 0.15
	if t >= hot and not _sizzled:
		_sizzled = true
		Game.play("sizzle", -9.0)
	for i in _steam.size():
		var puff := _steam[i]
		if t < hot:
			continue
		var ph := fmod((t - hot) * 0.55 + i / 3.0, 1.0)
		puff.position = Vector2(-34 + i * 34 + sin(ph * 6.0 + i) * 10.0, -130 - ph * 150.0)
		puff.scale = Vector2.ONE * (0.6 + ph * 1.3)
		puff.modulate.a = sin(ph * PI) * clampf((t - hot) * 2.0, 0.0, 1.0)

# --- the word ------------------------------------------------------------------------------

func _build_word() -> void:
	var font: Font = load("res://assets/fonts/Fredoka.ttf")
	var fv := FontVariation.new()
	fv.base_font = font
	fv.variation_embolden = 0.6
	var size := 168
	var widths: Array[float] = []
	var total := 0.0
	for ch in WORD:
		var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		widths.append(w)
		total += w + 4.0
	var x := _center.x - total * 0.5
	_word_y = _center.y + 70.0          # the letters' feet
	for i in WORD.length():
		var holder := Node2D.new()
		holder.position = Vector2(x + widths[i] * 0.5, _word_y)
		holder.scale = Vector2(0.001, 0.001)
		_root.add_child(holder)
		var l := Label.new()
		l.text = WORD[i]
		l.add_theme_font_override("font", fv)
		l.add_theme_font_size_override("font_size", size)
		var snake := i >= WORD.length() - 3
		l.add_theme_color_override("font_color", RED.lightened(0.08) if snake else CREAM)
		l.add_theme_color_override("font_outline_color", Color(0.2, 0.05, 0.03))
		l.add_theme_constant_override("outline_size", 14)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 8)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(widths[i] + 40.0, size * 1.3)
		l.position = Vector2(-l.size.x * 0.5, -size * 1.0)
		holder.add_child(l)
		_letters.append(holder)
		x += widths[i] + 4.0
	_presents = Node2D.new()
	_presents.position = Vector2(_center.x, _word_y + 60.0)
	_presents.modulate.a = 0.0
	_root.add_child(_presents)
	var pl := Label.new()
	var body := FontVariation.new()
	body.base_font = load("res://assets/fonts/Nunito.ttf")
	body.variation_embolden = 0.4
	body.spacing_glyph = 14
	pl.add_theme_font_override("font", body)
	pl.add_theme_font_size_override("font_size", 46)
	pl.add_theme_color_override("font_color", Color(CREAM, 0.85))
	pl.text = "presents"
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.size = Vector2(800, 60)
	pl.position = Vector2(-400, 0)
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_presents.add_child(pl)

func _animate_word(t: float) -> void:
	for i in _letters.size():
		var l := _letters[i]
		var start := LETTERS_AT + LETTER_GAP * i
		if t < start:
			l.scale = Vector2(0.001, 0.001)
			continue
		if i >= _popped:
			_popped = i + 1
			Game.play("pop", -11.0, 0.85 + 0.05 * i)
		var s := t - start
		# back-out pop: overshoots a little and settles
		var k := clampf(s / 0.3, 0.0, 1.0)
		var c1 := 2.4
		var e := maxf(0.001, 1.0 + (c1 + 1.0) * pow(k - 1.0, 3) + c1 * pow(k - 1.0, 2))
		l.scale = Vector2(e, e)
		var side := -1.0 if i % 2 == 0 else 1.0
		l.rotation = side * 0.35 * (1.0 - k) * (1.0 - k)
		if i >= _letters.size() - 3:
			# the S's slither like a snake once they're up
			var w := clampf((s - 0.25) * 2.0, 0.0, 1.0)
			var ph := t * 7.5 - i * 1.1
			l.rotation += 0.09 * sin(ph) * w
			l.position.y = _word_y + 9.0 * sin(ph + 0.8) * w
	var pk := clampf((t - 1.75) / 0.5, 0.0, 1.0)
	_presents.modulate.a = pk
	_presents.position.y = _word_y + 60.0 + 18.0 * (1.0 - pk)
