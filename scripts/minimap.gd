class_name MiniMap
extends Control
## Top-down map of the courtyard: buildings, paths, lamps, free trees, the chipper,
## the neighbour's kid and the player with their view direction. North is up.

const AREA := Rect2(-50.0, -36.0, 100.0, 70.0)   # x, z in metres
const PAD := 8.0

var main: Node
var font: Font
var north := "É"
var _t := 0.0
var _acc := 0.0
var _scale := 1.0
var _origin := Vector2.ZERO
var _inner := Rect2()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	_t += dt
	_acc += dt
	if _acc >= 0.05 and is_visible_in_tree():
		_acc = 0.0
		queue_redraw()

func _m(p: Vector3) -> Vector2:
	return _origin + Vector2(p.x - AREA.position.x, p.z - AREA.position.y) * _scale

func _draw() -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.1, 0.08, 0.86)
	bg.set_corner_radius_all(16)
	bg.border_color = Color(1, 1, 1, 0.14)
	bg.set_border_width_all(2)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))
	var avail := size - Vector2(PAD, PAD) * 2
	_scale = minf(avail.x / AREA.size.x, avail.y / AREA.size.y)
	var used := AREA.size * _scale
	_origin = Vector2(PAD, PAD) + (avail - used) / 2
	_inner = Rect2(_origin, used)
	var ground := StyleBoxFlat.new()
	ground.bg_color = Color(0.2, 0.26, 0.3)
	ground.set_corner_radius_all(10)
	draw_style_box(ground, _inner)
	# paths
	for s in World.PATHS:
		var c: Vector3 = s[0]
		var sz: Vector3 = s[1]
		var a: float = s[2]
		var ax := Vector3(cos(a), 0, -sin(a)) * sz.x * 0.5
		var az := Vector3(sin(a), 0, cos(a)) * sz.z * 0.5
		draw_colored_polygon(PackedVector2Array([_m(c - ax - az), _m(c + ax - az), _m(c + ax + az), _m(c - ax + az)]), Color(0.36, 0.42, 0.48))
	# playground and chipper yard
	var pg := World.PLAYGROUND
	draw_rect(Rect2(_m(pg + Vector3(-6, 0, -3)), Vector2(12, 13) * _scale), Color(0.42, 0.36, 0.3))
	# buildings, clipped to the map
	for b in World.BLOCKS:
		var c2: Vector3 = b[0]
		var sz2: Vector3 = b[1]
		var r := Rect2(_m(c2 - sz2 * 0.5), Vector2(sz2.x, sz2.z) * _scale).intersection(_inner)
		if r.has_area():
			draw_rect(r, Color(0.62, 0.58, 0.52))
			draw_rect(r, Color(0.2, 0.2, 0.22), false, 2.0)
	# lamps
	for l in World.LAMPS:
		var lp := _m(l)
		draw_circle(lp, 6.0, Color(1.0, 0.7, 0.35, 0.16))
		draw_circle(lp, 2.0, Color(1.0, 0.82, 0.5))
	if main == null or main.world == null:
		return
	# trees
	for t in main.world.free_trees():
		var tp := _m(t.global_position)
		draw_circle(tp, 4.6, Color(0.02, 0.08, 0.04))
		draw_circle(tp, 3.4, Color(0.4, 0.95, 0.5))
	# chipper
	var cp := _m(World.CHIPPER_POS)
	var pulse := 10.0 + 3.0 * sin(_t * 4.0)
	draw_arc(cp, pulse, 0, TAU, 24, Color(1.0, 0.6, 0.2, 0.55), 2.0, true)
	draw_rect(Rect2(cp - Vector2(6, 6), Vector2(12, 12)), Color(1.0, 0.55, 0.15))
	draw_rect(Rect2(cp - Vector2(6, 6), Vector2(12, 12)), Color(0.15, 0.08, 0.02), false, 2.0)
	# kid
	if main.kid and is_instance_valid(main.kid):
		var kp := _m(main.kid.global_position)
		draw_circle(kp, 5.0, Color(0.05, 0.08, 0.15))
		draw_circle(kp, 3.8, Color(0.35, 0.6, 1.0))
	# player
	var pl: Node3D = main.player
	if pl:
		var pp := _m(pl.global_position)
		var f3 := -pl.global_transform.basis.z
		var f := Vector2(f3.x, f3.z).normalized()
		if f == Vector2.ZERO:
			f = Vector2(0, -1)
		var side := Vector2(-f.y, f.x)
		draw_colored_polygon(PackedVector2Array([pp, pp + f.rotated(-0.5) * 46.0, pp + f.rotated(0.5) * 46.0]), Color(1, 1, 1, 0.1))
		var arrow := PackedVector2Array([pp + f * 10.0, pp + side * 7.0 - f * 7.0, pp - f * 3.0, pp - side * 7.0 - f * 7.0])
		draw_colored_polygon(arrow, Color(1, 1, 1))
		arrow.append(arrow[0])
		draw_polyline(arrow, Color(0.05, 0.08, 0.07), 2.0, true)
	if font:
		draw_string(font, Vector2(size.x - PAD - 26, PAD + 22), north, HORIZONTAL_ALIGNMENT_CENTER, 22, 18, Color(1, 1, 1, 0.75))
		draw_line(Vector2(size.x - PAD - 15, PAD + 27), Vector2(size.x - PAD - 15, PAD + 40), Color(1, 1, 1, 0.5), 2.0)
