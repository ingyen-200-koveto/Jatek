class_name TeamCar
extends Node3D
## The team's own car, parked by the road: an old boxy estate, faded paint, mud up the sides from
## the farm tracks, a roof rack with snail crates strapped on, and a sticker in the back window.
## It is our own design, not any real make. Front towards +x, origin on the ground in the middle.

const LEN := 4.2
const WHEEL_X := [1.33, -1.27]
const WHEEL_R := 0.295
const ARCH_R := 0.36

var paint_col := Color(0.55, 0.66, 0.6)      # a faded mint green

## Builds it; `col` is the paint (sRGB).
func build(col := Color(0.55, 0.66, 0.6)) -> void:
	paint_col = col
	var body := MeshLib.mi(_body_mesh(), _paint_mat())
	add_child(body)
	var dark := MeshLib.tex("paint", Color(0.05, 0.05, 0.05), 2.0, 1.1)
	var chrome := MeshLib.tex("metal", Color(0.78, 0.79, 0.8), 3.0, 0.6, 0.9)
	var rubber := MeshLib.tex("rubber", Color(0.06, 0.06, 0.06), 2.0)
	var trim := MeshLib.std(Color(0.04, 0.04, 0.04), 0.4)
	# wheels in dark wells
	for wx in WHEEL_X:
		for s: float in [-1.0, 1.0]:
			add_child(MeshLib.cyl(ARCH_R - 0.02, ARCH_R - 0.02, 0.04, dark, Vector3(wx, WHEEL_R + 0.02, s * 0.62), Vector3(PI / 2, 0, 0), 18))
			MeshLib.wheel(self, Vector3(wx, WHEEL_R, s * 0.7), s, 0.98, 1.0, Color(0.62, 0.62, 0.6))
			# mud flap behind each wheel
			add_child(MeshLib.box(Vector3(0.015, 0.2, 0.16), rubber, Vector3(wx - 0.4, 0.26, s * 0.72)))
	# bumpers, grille, lamps
	for e in [1.0, -1.0]:
		add_child(MeshLib.rbox(Vector3(0.12, 0.13, 1.66), 0.04, chrome if e > 0.0 else rubber, Vector3(e * 2.12, 0.4, 0)))
		for s: float in [-1.0, 1.0]:
			add_child(MeshLib.rbox(Vector3(0.1, 0.12, 0.16), 0.03, chrome if e > 0.0 else rubber, Vector3(e * 2.05, 0.4, s * 0.79), Vector3(0, s * e * 0.5, 0)))
	add_child(MeshLib.rbox(Vector3(0.04, 0.18, 0.76), 0.02, dark, Vector3(2.115, 0.62, 0)))
	for k in 5:
		add_child(MeshLib.box(Vector3(0.012, 0.012, 0.72), chrome, Vector3(2.135, 0.55 + k * 0.035, 0)))
	var head := MeshLib.std(Color(1, 0.96, 0.85), 0.2, 0.0, Color(1.0, 0.9, 0.72), 0.6)
	var tail := MeshLib.std(Color(0.55, 0.04, 0.03), 0.3, 0.0, Color(0.7, 0.04, 0.02), 0.5)
	var amber := MeshLib.std(Color(1.0, 0.55, 0.1), 0.3, 0.0, Color(1.0, 0.45, 0.05), 0.2)
	for s: float in [-1.0, 1.0]:
		add_child(MeshLib.rbox(Vector3(0.05, 0.15, 0.26), 0.03, chrome, Vector3(2.1, 0.63, s * 0.56)))
		add_child(MeshLib.rbox(Vector3(0.03, 0.12, 0.22), 0.025, head, Vector3(2.122, 0.63, s * 0.56)))
		add_child(MeshLib.rbox(Vector3(0.03, 0.06, 0.08), 0.015, amber, Vector3(2.11, 0.5, s * 0.69)))
		add_child(MeshLib.rbox(Vector3(0.04, 0.22, 0.14), 0.02, tail, Vector3(-2.1, 0.68, s * 0.7)))
		add_child(MeshLib.rbox(Vector3(0.035, 0.07, 0.14), 0.015, amber, Vector3(-2.1, 0.53, s * 0.7)))
	# number plates
	for pl in [[Vector3(2.19, 0.4, 0), PI / 2], [Vector3(-2.19, 0.58, 0), -PI / 2]]:
		var pp: Vector3 = pl[0]
		add_child(MeshLib.box(Vector3(0.01, 0.11, 0.52), MeshLib.tex("paint", Color(0.94, 0.94, 0.9), 3.0), pp))
		add_child(_text("CSG-118", 40, 0.0018, Color(0.05, 0.05, 0.05), pp + Vector3(0.007 * signf(pp.x), 0, 0), float(pl[1])))
	# door shut lines, handles, the window trims, mirrors, wipers, aerial
	for s: float in [-1.0, 1.0]:
		var z := s * 0.833
		for x in [0.98, -0.12, -1.16]:
			add_child(MeshLib.box(Vector3(0.008, 0.6, 0.006), trim, Vector3(x, 0.6, z)))
		add_child(MeshLib.box(Vector3(2.15, 0.006, 0.006), trim, Vector3(-0.09, 0.32, z)))
		for x in [0.12, -0.98]:
			add_child(MeshLib.rbox(Vector3(0.13, 0.03, 0.025), 0.01, chrome, Vector3(x, 0.83, s * 0.845)))
		# pillars between the side windows
		for x in [-0.12, -1.16]:
			add_child(MeshLib.box(Vector3(0.07, 0.47, 0.02), trim, Vector3(x, 1.15, s * 0.735), Vector3(s * 0.2, 0, 0)))
		# the mirror on its arm
		add_child(MeshLib.box(Vector3(0.05, 0.025, 0.12), dark, Vector3(0.98, 0.98, s * 0.86)))
		add_child(MeshLib.rbox(Vector3(0.06, 0.1, 0.15), 0.02, dark, Vector3(0.97, 1.02, s * 0.95)))
		add_child(MeshLib.box(Vector3(0.008, 0.08, 0.12), MeshLib.std(Color(0.4, 0.45, 0.5), 0.08, 0.9), Vector3(0.94, 1.02, s * 0.95)))
	for z in [-0.32, 0.2]:
		add_child(MeshLib.box(Vector3(0.02, 0.015, 0.5), dark, Vector3(1.06, 0.93, z), Vector3(0.0, 0.0, 0.5)))
	add_child(MeshLib.cyl(0.003, 0.004, 0.75, chrome, Vector3(1.72, 1.2, -0.76), Vector3(0, 0, -0.25), 4))
	# roof rack with two snail crates under a strap
	for z in [-0.55, 0.55]:
		add_child(MeshLib.cyl(0.016, 0.016, 2.1, chrome, Vector3(-0.75, 1.49, z), Vector3(0, 0, PI / 2), 8))
		for x in [-1.7, 0.2]:
			add_child(MeshLib.box(Vector3(0.05, 0.08, 0.05), dark, Vector3(x, 1.45, z)))
	for x in [-1.5, -0.75, 0.0]:
		add_child(MeshLib.cyl(0.014, 0.014, 1.15, chrome, Vector3(x, 1.5, 0), Vector3(PI / 2, 0, 0), 6))
	var crate := MeshLib.tex("paint", Color(0.22, 0.5, 0.32), 2.0, 1.3)
	var crate2 := MeshLib.tex("paint", Color(0.2, 0.42, 0.62), 2.0, 1.3)
	add_child(MeshLib.rbox(Vector3(0.5, 0.22, 0.38), 0.02, crate, Vector3(-1.05, 1.62, 0.18), Vector3(0, 0.08, 0)))
	add_child(MeshLib.rbox(Vector3(0.5, 0.22, 0.38), 0.02, crate2, Vector3(-0.45, 1.62, -0.12), Vector3(0, -0.06, 0)))
	add_child(MeshLib.box(Vector3(0.03, 0.006, 1.2), MeshLib.tex("fabric", Color(0.75, 0.32, 0.1), 6.0), Vector3(-0.75, 1.735, 0)))
	# the sticker in the back window
	add_child(_text("CSIGÁRA\nFÉKEZEK", 64, 0.0016, Color(0.95, 0.8, 0.25), Vector3(-2.075, 1.1, 0.3), -PI / 2 - 0.0))
	# exhaust
	add_child(MeshLib.cyl(0.028, 0.028, 0.3, MeshLib.std(Color(0.22, 0.2, 0.19), 0.6, 0.6), Vector3(-2.05, 0.24, 0.45), Vector3(0, 0, PI / 2), 8))
	# mud thrown up from the tracks, thickest low down and behind the wheels
	for s: float in [-1.0, 1.0]:
		add_child(mud_decal(Vector3(0, 0.42, s * 0.8), Vector3(4.3, 0.55, 0.3), 3 + int(s)))
	add_child(mud_decal(Vector3(-2.1, 0.5, 0), Vector3(0.3, 0.6, 1.7), 9, true))
	MeshLib.static_box(self, Vector3(4.35, 1.45, 1.7), Vector3(0, 0.75, 0))

func _paint_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.42
	m.clearcoat_enabled = true
	m.clearcoat = 0.5
	m.clearcoat_roughness = 0.35
	return m

func _text(t: String, px: int, k: float, col: Color, pos: Vector3, yaw: float) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = load("res://assets/fonts/Fredoka.ttf") if px > 50 else load("res://assets/fonts/Nunito.ttf")
	l.font_size = px
	l.pixel_size = k
	l.modulate = col
	l.outline_size = 0
	l.line_spacing = -10
	l.shaded = true
	l.double_sided = false
	l.position = pos
	l.rotation.y = yaw
	return l

# --- the body ---------------------------------------------------------------------------------
# Lofted through cross-sections along x: a slab-sided lower body up to the waist line, then the
# glasshouse narrowing to the roof. Over the wheels the bottom lifts into round arches. Window
# panes are the same shell painted dark glass.

## [x, sill y, waist y, roof y (= waist: no glass here), half width, roof half width]
const STATIONS := [
	[-2.13, 0.4, 0.8, 1.3, 0.72, 0.6], [-2.1, 0.33, 0.85, 1.37, 0.79, 0.64], [-2.0, 0.3, 0.87, 1.4, 0.82, 0.67],
	[-1.7, 0.29, 0.875, 1.41, 0.83, 0.68], [-0.6, 0.28, 0.885, 1.42, 0.835, 0.685], [0.3, 0.28, 0.89, 1.415, 0.835, 0.68],
	[0.42, 0.28, 0.892, 1.405, 0.835, 0.675], [0.6, 0.28, 0.895, 1.3, 0.835, 0.69], [0.8, 0.28, 0.898, 1.14, 0.835, 0.72],
	[1.0, 0.285, 0.9, 0.96, 0.835, 0.77], [1.05, 0.29, 0.9, 0.9, 0.834, 0.8], [1.4, 0.3, 0.885, 0.885, 0.83, 0.8],
	[1.8, 0.32, 0.85, 0.85, 0.815, 0.78], [2.05, 0.35, 0.8, 0.8, 0.79, 0.76], [2.12, 0.42, 0.74, 0.74, 0.74, 0.7]]

func _station(x: float) -> Array:
	for i in STATIONS.size() - 1:
		var a: Array = STATIONS[i]
		var b: Array = STATIONS[i + 1]
		if x >= float(a[0]) and x <= float(b[0]):
			var k := (x - float(a[0])) / (float(b[0]) - float(a[0]))
			var r := []
			for j in 6:
				r.append(lerpf(float(a[j]), float(b[j]), k))
			return r
	return STATIONS[0] if x < float(STATIONS[0][0]) else STATIONS[-1]

## The sill height with the wheel arches cut out.
func _sill(x: float, base: float) -> float:
	var y := base
	for wx in WHEEL_X:
		var d := absf(x - float(wx))
		if d < ARCH_R:
			y = maxf(y, WHEEL_R + 0.02 + sqrt(ARCH_R * ARCH_R - d * d))
	return y

## One half cross-section (z >= 0) from the bottom middle round to the top middle.
func _half(x: float) -> Array:
	var s := _station(x)
	var yb := _sill(x, float(s[1]))
	var yl: float = s[2]
	var yt: float = s[3]
	var w: float = s[4]
	var wt: float = s[5]
	var glass := yt > yl + 0.04
	var pts := [Vector2(0, yb + 0.02), Vector2(w * 0.9, yb), Vector2(w, yb + 0.06), Vector2(w, lerpf(yb + 0.06, yl, 0.5)),
		Vector2(w, yl - 0.05), Vector2(w * 0.985, yl)]
	if glass:
		pts.append_array([Vector2(w - 0.08, yl + 0.02), Vector2(wt, yt - 0.06), Vector2(wt * 0.88, yt), Vector2(wt * 0.4, yt + 0.015), Vector2(0, yt + 0.02)])
	else:
		pts.append_array([Vector2(w * 0.95, yl + 0.012), Vector2(w * 0.82, yl + 0.024), Vector2(w * 0.6, yl + 0.032), Vector2(w * 0.3, yl + 0.037), Vector2(0, yl + 0.038)])
	return pts

func _body_mesh() -> ArrayMesh:
	var xs: Array = []
	var x := float(STATIONS[0][0])
	var x_end := float(STATIONS[-1][0])
	while x < x_end:
		xs.append(x)
		var near := false
		for wx in WHEEL_X:
			if absf(x - float(wx)) < ARCH_R + 0.05:
				near = true
		x += 0.035 if near else 0.08
	xs.append(x_end)
	# make sure the glass edges fall on stations, for crisp window lines
	for e in [0.42, 1.05, -2.1, -0.12, -1.16, 0.98]:
		if not xs.has(e):
			xs.append(e)
	xs.sort()
	var rings: Array = []
	for xi in xs:
		var h: Array = _half(xi)
		var ring: Array = []
		# right half (z > 0) from the bottom up, then the left half back down
		for p in h:
			ring.append(Vector3(xi, (p as Vector2).y, (p as Vector2).x))
		for k in range(h.size() - 2, -1, -1):
			var p2: Vector2 = h[k]
			ring.append(Vector3(xi, p2.y, -p2.x))
		rings.append(ring)
	var n := (rings[0] as Array).size()
	var half_n := (_half(0.0) as Array).size()
	var paint := paint_col
	var glass := Color(0.05, 0.06, 0.07)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rings.size() - 1:
		var ra: Array = rings[j]
		var rb: Array = rings[j + 1]
		var xm := (float(xs[j]) + float(xs[j + 1])) * 0.5
		for k in n - 1:
			# which band of the section: k counts up the right side, then down the left
			var band := k if k < half_n - 1 else (n - 2 - k)
			var col := _face_col(xm, band, paint, glass)
			# clockwise seen from outside (Godot's front face)
			for q in [ra[k], rb[k + 1], rb[k], ra[k], ra[k + 1], rb[k + 1]]:
				st.set_color(col)
				st.add_vertex(q)
	# end caps, shaded on their own (not rounded into the sides)
	st.set_smooth_group(1)
	for ring_i in [0, rings.size() - 1]:
		var r: Array = rings[ring_i]
		var c := Vector3(float(xs[ring_i]), 0.0, 0.0)
		for p in r:
			c.y += (p as Vector3).y / float(n)
		for k in n - 1:
			var tri := [r[k + 1], r[k], c] if ring_i == 0 else [r[k], r[k + 1], c]
			var col2 := glass if (ring_i == 0 and (r[k] as Vector3).y > 0.9) else paint
			for q in tri:
				st.set_color(col2)
				st.add_vertex(q)
	st.generate_normals()
	return MeshLib.agree_winding(st.commit())

## Paint, or dark glass for the windscreen, the side windows and the back window.
func _face_col(x: float, band: int, paint: Color, glass: Color) -> Color:
	var col := paint
	if band == 6 and x > -2.08 and x < 0.98:
		col = glass         # the side windows
	elif band >= 8 and x > 0.42 and x < 1.05:
		col = glass         # the windscreen
	# the paint fades and chalks on the roof and the bonnet, where the sun gets it
	if col == paint and band >= 8:
		col = paint.lightened(0.06)
	return col

## A mud splash, projected onto whatever is under it: dense at the bottom, flecks higher up.
static func mud_decal(pos: Vector3, size: Vector3, seed_v: int, on_end := false) -> Decal:
	var d := Decal.new()
	d.position = pos
	d.size = Vector3(size.x, size.z, size.y) if not on_end else Vector3(size.z, size.x, size.y)
	# a decal projects down its -y, with the texture's v along +z: turn -y to face the panel and
	# +z to point at the ground
	if on_end:
		d.rotation = Vector3(PI / 2, -PI / 2, 0)
	elif pos.z >= 0.0:
		d.rotation = Vector3(PI / 2, 0, 0)
	else:
		d.rotation = Vector3(PI / 2, PI, 0)
	d.texture_albedo = _mud_tex(seed_v)
	d.albedo_mix = 0.9
	d.upper_fade = 0.05
	d.lower_fade = 0.05
	d.cull_mask = 1
	return d

static var _mud_cache := {}

static func _mud_tex(seed_v: int) -> ImageTexture:
	if _mud_cache.has(seed_v):
		return _mud_cache[seed_v]
	var w := 512
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = 0.035
	n.fractal_octaves = 4
	var fleck := FastNoiseLite.new()
	fleck.seed = seed_v + 7
	fleck.noise_type = FastNoiseLite.TYPE_CELLULAR
	fleck.frequency = 0.09
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for y in h:
		# v = 0 at the top of the texture, 1 at the bottom (nearest the ground)
		var v := float(y) / float(h - 1)
		for x in w:
			var dense := smoothstep(0.35, 1.0, v + n.get_noise_2d(x, y * 2.0) * 0.35)
			var spots := smoothstep(0.55, 0.8, -fleck.get_noise_2d(x * 1.3, y * 1.3)) * smoothstep(0.0, 0.7, v) * 0.8
			var a := clampf(maxf(dense, spots), 0.0, 1.0)
			var tone := 0.85 + n.get_noise_2d(x * 3.0 + 99.0, y * 3.0) * 0.3
			img.set_pixel(x, y, Color(0.3 * tone, 0.23 * tone, 0.15 * tone, a * 0.92))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_mud_cache[seed_v] = t
	return t
