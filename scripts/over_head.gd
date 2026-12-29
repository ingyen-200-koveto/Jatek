class_name OverHead
extends Node3D
## Words over somebody's head. They hang in the world, but they are written on the screen, under the
## display: the lens' soft background would smear the letters where there is sky or a far wood behind
## them, and a few steps away they would be too small to read.

var text := "":
	set(v):
		text = v
		if _lbl:
			_lbl.text = v
var tall := 0.126                    # the letters' height in the world, metres,
var small := 18.0                    # but on the screen never less than this
var large := 34.0                    # and never more (in a picture 1080 lines high)
var gone := 60.0                     # metres: nothing beyond this
var wide := 0.0                      # lines are broken at this width, 0: never
var stand := false                   # the words stand on the point (else their middle is there)
var colour := Color(1.0, 0.98, 0.94)
var edge := Color(0.05, 0.03, 0.04, 0.72)
const TOP := 104.0                   # nothing is written higher than this: there the clock and the money are
var _layer: CanvasLayer
var _lbl: Label
var _px := 0
static var _there := {}              # who has written where: instance id -> [frame, Rect2, said (or only a name)]

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _layer and not is_visible_in_tree():
		_layer.visible = false

## How far they are from the eye; -1 when they cannot be seen at all.
func away() -> float:
	if text == "" or not is_visible_in_tree():
		return -1.0
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(global_position):
		return -1.0
	var d := global_position.distance_to(cam.global_position)
	return d if d <= gone else -1.0

## Writes them where they belong, this strong (0..1).
func write(a: float) -> void:
	var d := away() if a > 0.01 else -1.0
	if d < 0.0:
		if _layer:
			_layer.visible = false
		return
	if _layer == null:
		_make()
	var cam := get_viewport().get_camera_3d()
	var view := get_viewport().get_visible_rect().size
	var k := view.y / 1080.0
	# as large as they would be in the world, but never too small to read and never in the way
	var px := int(clampf(tall * view.y * 0.5 / (tan(deg_to_rad(cam.fov) * 0.5) * maxf(d, 0.3)), small * k, large * k))
	if px != _px:
		_px = px
		_lbl.label_settings.font_size = px
		_lbl.label_settings.outline_size = int(px * 0.3)
	_lbl.modulate.a = a
	if wide > 0.0:
		var f: Font = _lbl.label_settings.font
		_lbl.custom_minimum_size.x = minf(wide * k, f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 4.0)
	_lbl.reset_size()
	var at := cam.unproject_position(global_position) - _lbl.size * Vector2(0.5, 1.0 if stand else 0.5)
	if wide > 0.0:                                   # (what is said stays on the screen when we stand close)
		at.x = clampf(at.x, 24.0 * k, maxf(24.0 * k, view.x - _lbl.size.x - 24.0 * k))
		at.y = maxf(_free_of_others(at, 4.0 * k), TOP * k)
	elif at.y < TOP * k:
		# (a friend so near that their name would be cut off by the upper edge: it stays whole, under the clock,
		# and is gone when their head is out of sight as well)
		_lbl.modulate.a = a * smoothstep(-260.0 * k, -110.0 * k, at.y)
		at.y = TOP * k
	_lbl.position = at
	_layer.visible = true
	_there[get_instance_id()] = [Engine.get_process_frames(), Rect2(at, _lbl.size), wide > 0.0]

## When several people speak at once, their words go above each other's: names and whoever began
## earlier stay where they are, the others move up.
func _free_of_others(at: Vector2, gap: float) -> float:
	var now := Engine.get_process_frames()
	var me := get_instance_id()
	var others: Array[Rect2] = []
	for id: int in _there.keys():
		var e: Array = _there[id]
		if now - int(e[0]) > 1:
			_there.erase(id)
		elif id != me and (not e[2] or id < me):
			others.append(e[1])
	var box := Rect2(at, _lbl.size)
	for again in 6:
		var hit := false
		for o in others:
			if box.intersects(o):
				box.position.y = o.position.y - box.size.y - gap
				hit = true
		if not hit:
			break
	return box.position.y

func _make() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = -1
	add_child(_layer)
	_lbl = Label.new()
	_lbl.text = text
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if wide > 0.0:
		_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ls := LabelSettings.new()
	ls.font = font()
	ls.outline_color = edge
	ls.font_color = colour
	_lbl.label_settings = ls
	_layer.add_child(_lbl)

static var _f: FontVariation

static func font() -> Font:
	if _f == null:
		_f = FontVariation.new()
		_f.base_font = load("res://assets/fonts/Nunito.ttf")
		_f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800}
	return _f
