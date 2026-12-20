class_name HudIcon
extends Control
## Small vector icons drawn in code, so the HUD needs no image files.

var kind := "coin"
var value := 0.0      # clock: hour of day, badge: level number
var font: Font

static func make(k: String, px := 32.0, f: Font = null) -> HudIcon:
	var i := HudIcon.new()
	i.kind = k
	i.font = f
	i.custom_minimum_size = Vector2(px, px)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i

func set_kind(k: String) -> void:
	kind = k
	queue_redraw()

var _c := Vector2.ZERO
var _r := 1.0

func _p(x: float, y: float) -> Vector2:
	return _c + Vector2(x, y) * _r

func _poly(pts: Array, col: Color) -> void:
	var a := PackedVector2Array()
	for q in pts:
		a.append(_p(q[0], q[1]))
	draw_colored_polygon(a, col)

func _rect(x0: float, y0: float, x1: float, y1: float, col: Color) -> void:
	draw_rect(Rect2(_p(x0, y0), (_p(x1, y1) - _p(x0, y0))), col)

func _disc(x: float, y: float, rad: float, col: Color) -> void:
	draw_circle(_p(x, y), rad * _r, col)

func _line(x0: float, y0: float, x1: float, y1: float, col: Color, w: float) -> void:
	draw_line(_p(x0, y0), _p(x1, y1), col, w * _r, true)

func _draw() -> void:
	_c = size / 2
	_r = minf(size.x, size.y) * 0.5
	var white := Color(1, 1, 1)
	var dark := Color(0.06, 0.12, 0.1)
	var gold := Color(1.0, 0.8, 0.32)
	match kind:
		"coin":
			_disc(0, 0, 0.95, Color(0.72, 0.5, 0.1))
			_disc(0, 0, 0.8, gold)
			_disc(0, 0, 0.52, Color(0.93, 0.66, 0.18))
			draw_arc(_p(-0.08, -0.08), 0.62 * _r, PI * 1.05, PI * 1.5, 10, Color(1, 1, 0.85, 0.9), 0.13 * _r, true)
		"tree":
			_rect(-0.12, 0.55, 0.12, 0.92, Color(0.5, 0.32, 0.18))
			var g := Color(0.36, 0.78, 0.45)
			_poly([[0, -0.95], [0.42, -0.25], [-0.42, -0.25]], g)
			_poly([[0, -0.6], [0.62, 0.2], [-0.62, 0.2]], g.darkened(0.08))
			_poly([[0, -0.2], [0.82, 0.62], [-0.82, 0.62]], g.darkened(0.16))
			_poly([[0, -0.95], [0.2, -0.62], [-0.2, -0.62]], Color(0.92, 0.96, 1.0))
		"clock":
			_disc(0, 0, 0.92, white)
			_disc(0, 0, 0.76, dark)
			var h := fmod(value, 12.0) / 12.0 * TAU - PI / 2
			var m := fmod(value, 1.0) * TAU - PI / 2
			draw_line(_c, _c + Vector2(cos(h), sin(h)) * _r * 0.4, white, 0.15 * _r, true)
			draw_line(_c, _c + Vector2(cos(m), sin(m)) * _r * 0.6, gold, 0.11 * _r, true)
			_disc(0, 0, 0.1, gold)
		"target":
			_disc(0, 0, 0.92, Color(0.9, 0.22, 0.27))
			_disc(0, 0, 0.66, white)
			_disc(0, 0, 0.42, Color(0.9, 0.22, 0.27))
			_disc(0, 0, 0.17, white)
		"check", "ok":
			_disc(0, 0, 0.92, Color(0.22, 0.72, 0.4))
			var a := PackedVector2Array([_p(-0.42, 0.02), _p(-0.12, 0.32), _p(0.45, -0.3)])
			draw_polyline(a, white, 0.17 * _r, true)
		"failed":
			_disc(0, 0, 0.92, Color(0.4, 0.44, 0.46))
			_line(-0.35, -0.35, 0.35, 0.35, white, 0.16)
			_line(0.35, -0.35, -0.35, 0.35, white, 0.16)
		"warn":
			_poly([[0, -0.92], [0.95, 0.78], [-0.95, 0.78]], Color(1.0, 0.7, 0.2))
			_line(0, -0.38, 0, 0.22, dark, 0.17)
			_disc(0, 0.47, 0.1, dark)
		"info":
			_disc(0, 0, 0.92, Color(0.32, 0.6, 1.0))
			_disc(0, -0.42, 0.12, white)
			_line(0, -0.12, 0, 0.5, white, 0.2)
		"danger":
			_disc(0, 0, 0.92, Color(0.9, 0.22, 0.27))
			_line(0, -0.48, 0, 0.12, white, 0.18)
			_disc(0, 0.42, 0.11, white)
		"star":
			var pts := []
			for i in 10:
				var ang := -PI / 2 + i * PI / 5
				var rr := 0.95 if i % 2 == 0 else 0.42
				pts.append([cos(ang) * rr, sin(ang) * rr + 0.06])
			_poly(pts, gold)
			_poly([[0, -0.89], [0.12, -0.3], [-0.12, -0.3]], Color(1, 0.95, 0.7, 0.7))
		"trophy":
			draw_arc(_p(-0.55, -0.42), 0.26 * _r, PI * 0.5, PI * 1.5, 12, gold, 0.13 * _r, true)
			draw_arc(_p(0.55, -0.42), 0.26 * _r, -PI * 0.5, PI * 0.5, 12, gold, 0.13 * _r, true)
			_poly([[-0.62, -0.82], [0.62, -0.82], [0.48, -0.15], [0.16, 0.18], [-0.16, 0.18], [-0.48, -0.15]], gold)
			_rect(-0.1, 0.15, 0.1, 0.52, gold.darkened(0.15))
			_rect(-0.46, 0.5, 0.46, 0.78, gold.darkened(0.25))
			_poly([[-0.38, -0.72], [-0.22, -0.72], [-0.3, -0.25]], Color(1, 1, 0.85, 0.6))
		"gift":
			_rect(-0.72, -0.28, 0.72, 0.86, Color(0.86, 0.2, 0.25))
			_rect(-0.84, -0.5, 0.84, -0.2, Color(0.7, 0.14, 0.2))
			_rect(-0.11, -0.5, 0.11, 0.86, gold)
			_disc(-0.26, -0.64, 0.2, gold)
			_disc(0.26, -0.64, 0.2, gold)
		"cat":
			_poly([[-0.72, -0.2], [-0.62, -0.92], [-0.15, -0.5]], Color(0.4, 0.4, 0.46))
			_poly([[0.72, -0.2], [0.62, -0.92], [0.15, -0.5]], Color(0.4, 0.4, 0.46))
			_disc(0, 0.12, 0.72, Color(0.4, 0.4, 0.46))
			_disc(-0.28, 0.02, 0.13, Color(1.0, 0.85, 0.3))
			_disc(0.28, 0.02, 0.13, Color(1.0, 0.85, 0.3))
			_disc(0, 0.34, 0.08, Color(0.95, 0.55, 0.6))
		"badge":
			_disc(0, 0, 0.96, gold)
			_disc(0, 0, 0.82, Color(0.1, 0.24, 0.18))
			if font:
				var fs := int(_r * (1.0 if value < 10 else 0.8))
				draw_string(font, Vector2(0, _c.y + fs * 0.36), str(int(value)), HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, gold)
		"sled":
			draw_polyline(PackedVector2Array([_p(-0.9, 0.56), _p(0.55, 0.56), _p(0.78, 0.46), _p(0.9, 0.22)]), Color(0.8, 0.84, 0.9), 0.13 * _r, true)
			_line(-0.6, 0.18, -0.6, 0.56, Color(0.8, 0.84, 0.9), 0.11)
			_line(0.35, 0.18, 0.35, 0.56, Color(0.8, 0.84, 0.9), 0.11)
			_rect(-0.85, -0.06, 0.65, 0.22, Color(0.78, 0.26, 0.22))
			_rect(-0.85, -0.06, 0.65, 0.02, Color(0.92, 0.4, 0.32))
			_poly([[-0.55, -0.12], [0.5, -0.42], [0.5, 0.0]], Color(0.32, 0.68, 0.4))
		"boot":
			_poly([[-0.45, -0.75], [0.15, -0.75], [0.15, 0.22], [0.82, 0.42], [0.88, 0.78], [-0.5, 0.78]], Color(0.52, 0.33, 0.2))
			_rect(-0.58, -0.95, 0.28, -0.62, Color(0.95, 0.94, 0.9))
			_rect(-0.55, 0.68, 0.92, 0.88, Color(0.2, 0.16, 0.14))
			_line(-0.25, -0.4, 0.05, -0.4, Color(0.9, 0.75, 0.5), 0.07)
			_line(-0.25, -0.15, 0.05, -0.15, Color(0.9, 0.75, 0.5), 0.07)
		"glove":
			var o := Color(0.95, 0.55, 0.16)
			for fx in [-0.36, -0.12, 0.12, 0.36]:
				_rect(fx - 0.1, -0.78, fx + 0.1, 0.05, o)
				_disc(fx, -0.78, 0.1, o)
			_disc(0, 0.1, 0.48, o)
			_poly([[-0.42, -0.05], [-0.82, -0.32], [-0.68, -0.5], [-0.3, -0.28]], o)
			_rect(-0.42, 0.5, 0.42, 0.9, Color(0.75, 0.38, 0.1))
		"chip":
			_rect(-0.82, -0.12, 0.42, 0.5, Color(0.95, 0.5, 0.12))
			_poly([[0.3, -0.12], [0.95, -0.62], [0.95, 0.0], [0.42, 0.2]], Color(0.82, 0.4, 0.1))
			_line(-0.6, -0.1, -0.88, -0.72, Color(0.6, 0.62, 0.66), 0.2)
			_disc(-0.48, 0.62, 0.22, Color(0.15, 0.15, 0.17))
			_disc(0.2, 0.62, 0.22, Color(0.15, 0.15, 0.17))
			_rect(-0.6, 0.02, 0.2, 0.12, Color(0.2, 0.2, 0.22))
		"lamp":
			_poly([[0.55, -0.22], [1.0, -0.62], [1.0, 0.5], [0.55, 0.12]], Color(1, 0.9, 0.5, 0.45))
			draw_arc(_p(-0.12, 0.05), 0.55 * _r, 0, TAU, 24, Color(0.3, 0.32, 0.38), 0.16 * _r, true)
			_disc(0.45, -0.05, 0.27, Color(0.25, 0.27, 0.3))
			_disc(0.45, -0.05, 0.18, Color(1, 0.92, 0.55))
		"snail":
			var shell := Color(0.72, 0.5, 0.28)
			_poly([[-0.95, 0.62], [0.85, 0.62], [0.95, 0.4], [0.62, 0.3], [-0.7, 0.38]], Color(0.82, 0.7, 0.55))
			_line(0.7, 0.32, 0.86, -0.12, Color(0.82, 0.7, 0.55), 0.09)
			_line(0.6, 0.34, 0.62, -0.05, Color(0.82, 0.7, 0.55), 0.08)
			_disc(0.86, -0.14, 0.08, dark)
			_disc(-0.12, -0.02, 0.62, shell)
			draw_arc(_p(-0.12, -0.02), 0.42 * _r, 0, TAU * 0.92, 24, shell.darkened(0.35), 0.1 * _r, true)
			draw_arc(_p(-0.04, -0.06), 0.22 * _r, 0, TAU * 0.9, 18, shell.darkened(0.35), 0.09 * _r, true)
			_disc(-0.3, -0.28, 0.12, Color(1, 1, 1, 0.35))
		"bucket":
			_poly([[-0.7, -0.45], [0.7, -0.45], [0.52, 0.88], [-0.52, 0.88]], Color(0.92, 0.46, 0.14))
			_rect(-0.78, -0.55, 0.78, -0.38, Color(0.98, 0.58, 0.22))
			draw_arc(_p(0, -0.45), 0.7 * _r, PI, TAU, 20, Color(0.75, 0.78, 0.82), 0.08 * _r, true)
			_line(-0.4, 0.0, -0.32, 0.7, Color(1, 1, 1, 0.25), 0.08)
		"enamel":
			_poly([[-0.66, -0.42], [0.66, -0.42], [0.52, 0.88], [-0.52, 0.88]], Color(0.94, 0.93, 0.88))
			_rect(-0.72, -0.52, 0.72, -0.36, Color(0.16, 0.3, 0.62))
			_rect(-0.56, 0.76, 0.56, 0.9, Color(0.16, 0.3, 0.62))
			draw_arc(_p(0, -0.45), 0.66 * _r, PI, TAU, 20, Color(0.62, 0.64, 0.68), 0.07 * _r, true)
			_rect(-0.16, -1.0, 0.16, -0.9, Color(0.58, 0.38, 0.2))
			_disc(0.3, 0.1, 0.07, Color(0.1, 0.1, 0.12))
			_disc(-0.22, 0.48, 0.05, Color(0.1, 0.1, 0.12))
		"basket":
			var cane := Color(0.78, 0.58, 0.3)
			draw_arc(_p(0, -0.1), 0.7 * _r, PI, TAU, 20, cane.darkened(0.15), 0.12 * _r, true)
			_poly([[-0.92, -0.1], [0.92, -0.1], [0.68, 0.82], [-0.68, 0.82]], cane)
			for yy in [0.12, 0.36, 0.6]:
				_line(-0.86 + yy * 0.25, yy, 0.86 - yy * 0.25, yy, cane.darkened(0.3), 0.06)
			for xx in [-0.5, -0.17, 0.17, 0.5]:
				_line(xx, -0.08, xx * 0.78, 0.8, cane.darkened(0.2), 0.05)
			_rect(-0.96, -0.2, 0.96, -0.04, cane.lightened(0.15))
		"sack":
			var jute := Color(0.74, 0.6, 0.38)
			_poly([[-0.3, -0.62], [0.3, -0.62], [0.72, -0.1], [0.8, 0.5], [0.6, 0.88], [-0.6, 0.88], [-0.8, 0.5], [-0.72, -0.1]], jute)
			_poly([[-0.36, -0.95], [0.36, -0.95], [0.26, -0.6], [-0.26, -0.6]], jute.darkened(0.1))
			_rect(-0.36, -0.66, 0.36, -0.54, Color(0.9, 0.82, 0.6))
			_line(0.3, -0.6, 0.52, -0.3, Color(0.9, 0.82, 0.6), 0.07)
			_line(-0.4, 0.2, 0.4, 0.2, jute.darkened(0.22), 0.05)
			_line(-0.5, 0.5, 0.5, 0.5, jute.darkened(0.22), 0.05)
		"backbasket":
			var cane2 := Color(0.74, 0.55, 0.28)
			_poly([[-0.72, -0.85], [0.72, -0.85], [0.4, 0.9], [-0.4, 0.9]], cane2)
			_rect(-0.78, -0.95, 0.78, -0.8, cane2.lightened(0.15))
			for yy2 in [-0.45, -0.05, 0.35]:
				var hw: float = 0.72 - (float(yy2) + 0.85) * 0.18
				_line(-hw, yy2, hw, yy2, cane2.darkened(0.3), 0.06)
			_line(-0.32, -0.8, -0.22, 0.75, Color(0.36, 0.2, 0.1), 0.12)
			_line(0.32, -0.8, 0.22, 0.75, Color(0.36, 0.2, 0.1), 0.12)
		"cart":
			_line(0.55, -0.15, 1.0, -0.75, Color(0.2, 0.33, 0.22), 0.09)
			_rect(0.86, -0.86, 1.0, -0.66, Color(0.15, 0.15, 0.15))
			_poly([[-0.95, -0.42], [0.62, -0.42], [0.55, 0.3], [-0.88, 0.3]], Color(0.3, 0.52, 0.34))
			_rect(-0.98, -0.5, 0.66, -0.38, Color(0.22, 0.38, 0.25))
			_disc(-0.3, -0.5, 0.15, Color(0.72, 0.52, 0.3))
			_disc(0.05, -0.55, 0.15, Color(0.66, 0.46, 0.26))
			_disc(-0.2, 0.52, 0.36, Color(0.1, 0.1, 0.1))
			_disc(-0.2, 0.52, 0.22, Color(0.78, 0.2, 0.14))
			_disc(-0.2, 0.52, 0.07, Color(0.3, 0.3, 0.3))
		"tongs":
			var steel := Color(0.78, 0.8, 0.84)
			_line(-0.7, 0.8, 0.5, -0.82, steel, 0.09)
			_line(-0.55, 0.88, 0.7, -0.7, steel, 0.09)
			_line(-0.72, 0.82, -0.38, 0.36, Color(0.85, 0.2, 0.14), 0.2)
			_line(-0.55, 0.9, -0.2, 0.42, Color(0.85, 0.2, 0.14), 0.2)
			draw_arc(_p(-0.72, 0.95), 0.12 * _r, 0, TAU, 12, steel, 0.06 * _r, true)
			_disc(0.6, -0.84, 0.1, steel)
		"scoop":
			_line(-0.82, 0.88, 0.1, -0.02, Color(0.68, 0.48, 0.26), 0.16)
			draw_arc(_p(0.38, -0.36), 0.44 * _r, 0, TAU, 28, Color(0.8, 0.82, 0.86), 0.09 * _r, true)
			draw_arc(_p(0.38, -0.36), 0.2 * _r, 0, TAU, 20, gold, 0.07 * _r, true)
			_line(0.06, -0.36, 0.7, -0.36, Color(0.8, 0.82, 0.86, 0.6), 0.04)
			_line(0.38, -0.68, 0.38, -0.04, Color(0.8, 0.82, 0.86, 0.6), 0.04)
		"rake":
			_line(-0.1, 0.95, 0.05, -0.3, Color(0.68, 0.48, 0.26), 0.15)
			_rect(-0.85, -0.42, 0.85, -0.26, Color(0.26, 0.42, 0.3))
			for i in 7:
				var x: float = -0.75 + 0.25 * i
				_line(x, -0.3, x - 0.05, -0.92, Color(0.8, 0.82, 0.86), 0.07)
		"voice":
			# a little speaker with sound waves
			_poly([[-0.8, -0.28], [-0.45, -0.28], [-0.05, -0.68], [-0.05, 0.68], [-0.45, 0.28], [-0.8, 0.28]], Color(0.55, 0.9, 0.55))
			draw_arc(_p(0.0, 0.0), 0.38 * _r, -0.9, 0.9, 12, Color(0.55, 0.9, 0.55), 0.12 * _r, true)
			draw_arc(_p(0.0, 0.0), 0.72 * _r, -0.85, 0.85, 16, Color(0.55, 0.9, 0.55, 0.7), 0.12 * _r, true)
		"mic":
			var mc := Color(0.55, 0.9, 0.55)
			_rect(-0.24, -0.85, 0.24, 0.1, mc)
			_disc(0, -0.85, 0.24, mc)
			_disc(0, 0.1, 0.24, mc)
			draw_arc(_p(0, 0.05), 0.46 * _r, 0.0, PI, 14, mc, 0.11 * _r, true)
			_line(0, 0.5, 0, 0.85, mc, 0.11)
			_line(-0.32, 0.88, 0.32, 0.88, mc, 0.11)
		"hog":
			# a hedgehog from the side: spiny back, pointed snout, little feet
			var spine := Color(0.36, 0.26, 0.17)
			var tipc := Color(0.86, 0.8, 0.66)
			for i in 9:
				var a := PI + PI * (float(i) + 0.5) / 9.0
				var base := Vector2(cos(a) * 0.62, sin(a) * 0.52 + 0.2)
				var tip := base * 1.32 + Vector2(0.12, -0.05)
				_line(base.x, base.y, tip.x, tip.y, tipc, 0.1)
			_poly([[-0.8, 0.3], [-0.62, -0.18], [-0.2, -0.42], [0.25, -0.4], [0.6, -0.12], [0.72, 0.3]], spine)
			_poly([[0.45, 0.32], [0.55, -0.02], [0.98, 0.26], [0.6, 0.42]], Color(0.72, 0.58, 0.44))
			_disc(0.96, 0.26, 0.07, dark)
			_disc(0.62, 0.1, 0.05, dark)
			_rect(-0.5, 0.3, -0.36, 0.46, Color(0.5, 0.36, 0.26))
			_rect(0.22, 0.3, 0.36, 0.46, Color(0.5, 0.36, 0.26))
		"rain":
			_disc(-0.3, -0.25, 0.38, Color(0.72, 0.78, 0.88))
			_disc(0.22, -0.35, 0.45, Color(0.8, 0.85, 0.93))
			_rect(-0.6, -0.25, 0.62, 0.1, Color(0.8, 0.85, 0.93))
			for dx in [-0.45, -0.05, 0.35]:
				_line(dx, 0.32, dx - 0.12, 0.72, Color(0.45, 0.7, 1.0), 0.11)
		"moon":
			_disc(0, 0, 0.82, Color(1.0, 0.92, 0.65))
			_disc(0.38, -0.25, 0.7, Color(0.1, 0.16, 0.28))
			_disc(-0.4, 0.3, 0.1, Color(0.9, 0.8, 0.5))
		"scale":
			_rect(-0.85, 0.55, 0.85, 0.85, Color(0.24, 0.42, 0.62))
			_rect(-0.12, -0.1, 0.12, 0.6, Color(0.24, 0.42, 0.62))
			_disc(0, -0.38, 0.48, Color(0.95, 0.94, 0.9))
			_line(0, -0.38, 0.28, -0.62, Color(0.85, 0.15, 0.1), 0.09)
			_rect(-0.9, 0.42, 0.9, 0.56, Color(0.75, 0.77, 0.8))
		"ring":
			draw_arc(_c + Vector2(0, -0.15) * _r, 0.52 * _r, 0, TAU, 32, Color(0.8, 0.82, 0.86), 0.16 * _r, true)
			_rect(-0.08, 0.35, 0.08, 0.95, Color(0.8, 0.82, 0.86))
			if font:
				draw_string(font, Vector2(0, _c.y - 0.02 * _r), "30", HORIZONTAL_ALIGNMENT_CENTER, size.x, int(_r * 0.5), gold)
		"coat":
			_poly([[-0.3, -0.85], [0.3, -0.85], [0.85, -0.5], [0.95, 0.85], [-0.95, 0.85], [-0.85, -0.5]], Color(0.98, 0.78, 0.15))
			_line(0, -0.7, 0, 0.85, Color(0.7, 0.5, 0.05), 0.08)
			_poly([[-0.3, -0.85], [0.3, -0.85], [0, -0.45]], Color(0.75, 0.55, 0.08))
			_disc(0.15, -0.2, 0.06, dark)
			_disc(0.15, 0.2, 0.06, dark)
		"people":
			_disc(-0.38, -0.3, 0.26, Color(0.95, 0.78, 0.62))
			_poly([[-0.8, 0.85], [-0.75, 0.1], [0.0, 0.1], [0.05, 0.85]], Color(0.95, 0.75, 0.2))
			_disc(0.38, -0.18, 0.24, Color(0.75, 0.52, 0.36))
			_poly([[0.0, 0.85], [0.05, 0.2], [0.78, 0.2], [0.82, 0.85]], Color(0.25, 0.5, 0.82))
		"sh_eye":
			var stalk := Color(0.82, 0.78, 0.7)
			_line(-0.1, 0.9, -0.42, -0.4, stalk, 0.16)
			_line(0.1, 0.9, 0.4, -0.45, stalk, 0.16)
			_disc(-0.45, -0.55, 0.26, Color(0.2, 0.26, 0.36))
			_disc(0.43, -0.6, 0.26, Color(0.2, 0.26, 0.36))
			_disc(-0.45, -0.55, 0.12, Color(0.4, 0.95, 0.85))
			_disc(0.43, -0.6, 0.12, Color(0.4, 0.95, 0.85))
		"sh_lure":
			_rect(-0.16, -0.05, 0.16, 0.9, Color(0.9, 0.84, 0.7))
			_rect(-0.28, 0.25, 0.28, 0.36, Color(0.96, 0.93, 0.85))
			_poly([[-0.95, 0.05], [-0.8, -0.3], [-0.4, -0.55], [0.4, -0.55], [0.8, -0.3], [0.95, 0.05]], Color(0.85, 0.5, 0.15))
			_disc(0, -0.38, 0.3, Color(0.5, 0.24, 0.08))
			_rect(-0.95, 0.0, 0.95, 0.1, Color(0.82, 0.68, 0.45))
		"sh_feather":
			for b in [[-0.42, 0.35, 0.36], [0.4, 0.42, 0.3], [0.0, -0.05, 0.45]]:
				_disc(b[0], b[1], b[2], Color(0.95, 0.93, 0.88))
				_disc(b[0] - b[2] * 0.3, b[1] - b[2] * 0.35, b[2] * 0.3, Color(1, 1, 1))
			_rect(-0.8, 0.72, 0.8, 0.85, Color(0.45, 0.36, 0.26))
		"sh_rain":
			_poly([[-0.75, -0.55], [0.75, -0.55], [0.2, 0.25], [0.14, 0.9], [-0.14, 0.9], [-0.2, 0.25]], Color(0.5, 0.44, 0.62))
			_poly([[-0.62, -0.55], [0.62, -0.55], [0.0, -0.2]], Color(0.22, 0.19, 0.3))
			for dx in [-0.5, 0.0, 0.5]:
				_line(dx, -0.98, dx - 0.08, -0.72, Color(0.45, 0.7, 1.0), 0.1)
		"kid":
			_rect(-0.4, 0.05, 0.4, 0.92, Color(0.22, 0.45, 0.82))
			_disc(0, -0.3, 0.3, Color(0.95, 0.78, 0.62))
			_poly([[-0.34, -0.4], [0.34, -0.4], [0.12, -0.9]], Color(0.2, 0.55, 0.32))
			_disc(0.12, -0.92, 0.11, white)
			_rect(-0.36, -0.02, 0.36, 0.12, Color(0.85, 0.2, 0.22))
