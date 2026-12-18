class_name MeshLib
extends RefCounted
## Procedural meshes and materials for the stylised winter estate.

static var _snowy: Shader
static var _cache := {}
static var _tree_meshes: Array = []

static func snowy(color: Color, rough := 0.85, metal := 0.0, snow := 0.8, vc := false, emi := Color.BLACK, emi_e := 0.0) -> ShaderMaterial:
	var key := "%s|%s|%s|%s|%s|%s|%s" % [color.to_html(), rough, metal, snow, vc, emi.to_html(), emi_e]
	if _cache.has(key):
		return _cache[key]
	if _snowy == null:
		_snowy = load("res://shaders/snowy.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _snowy
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("roughness", rough)
	m.set_shader_parameter("metallic", metal)
	m.set_shader_parameter("snow", snow)
	m.set_shader_parameter("use_vertex_color", vc)
	m.set_shader_parameter("emission_color", emi)
	m.set_shader_parameter("emission_energy", emi_e)
	_cache[key] = m
	return m

static func std(color: Color, rough := 0.5, metal := 0.0, emi := Color.BLACK, emi_e := 0.0) -> StandardMaterial3D:
	var key := "std|%s|%s|%s|%s|%s" % [color.to_html(), rough, metal, emi.to_html(), emi_e]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if emi_e > 0.0:
		m.emission_enabled = true
		m.emission = emi
		m.emission_energy_multiplier = emi_e
	_cache[key] = m
	return m

static func mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, shadows := true) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = pos
	n.rotation = rot
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func box(size: Vector3, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mi(b, mat, pos, rot)

static func cyl(top: float, bottom: float, h: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, seg := 16) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return mi(c, mat, pos, rot)

static func sphere(r: float, mat: Material, pos := Vector3.ZERO, seg := 16) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	return mi(s, mat, pos)

static func static_box(parent: Node3D, size: Vector3, pos: Vector3, rot_y := 0.0) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	body.position = pos
	body.rotation.y = rot_y
	parent.add_child(body)

# --- Christmas tree ---------------------------------------------------------

static func lin(c: Color) -> Color:
	return c.srgb_to_linear()

## A lying pine tree along +X, trunk end at the origin. Returns {mesh, length, radius, axis_y, branches}.
static func tree_variant(i: int) -> Dictionary:
	while _tree_meshes.size() <= i:
		_tree_meshes.append(_build_tree(_tree_meshes.size() * 7919 + 13))
	return _tree_meshes[i]

static var _needle_tex: ImageTexture
static var _foliage_mat: ShaderMaterial

static func needle_texture() -> ImageTexture:
	if _needle_tex:
		return _needle_tex
	var W := 256
	var H := 512
	var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var twig := Color(0.33, 0.24, 0.15)
	# needles first (two layers), twig on top
	for layer in 2:
		var y := H - 12.0
		while y > 6.0:
			var f := y / H  # 1 at the base, 0 at the tip
			for side in [-1.0, 1.0]:
				var a := deg_to_rad(r.randf_range(38.0, 62.0) + layer * 14.0)
				var ln := r.randf_range(70.0, 104.0) * (0.55 + 0.45 * f) * (1.0 - layer * 0.25)
				var cx := W * 0.5 + sin(y / H * 3.0) * 4.0
				var d := Vector2(side * sin(a), -cos(a))
				var g := r.randf_range(0.0, 1.0)
				var base_c := Color(0.16, 0.36, 0.2).lerp(Color(0.26, 0.52, 0.28), g)
				var tip_c := Color(0.34, 0.62, 0.34).lerp(Color(0.5, 0.74, 0.42), g)
				var steps := int(ln / 1.5)
				for k in steps:
					var t := float(k) / steps
					var p := Vector2(cx, y) + d * (t * ln)
					var w := 3 if t < 0.8 else 2
					var c := base_c.lerp(tip_c, t)
					var px := int(p.x)
					var py := int(p.y)
					if px >= 1 and px < W - 2 and py >= 1 and py < H - 2:
						img.fill_rect(Rect2i(px - 1, py - 1, w, w), c)
			y -= r.randf_range(5.0, 8.0) * (1.0 + layer * 0.4)
	for yy in H:
		var cx2 := int(W * 0.5 + sin(float(yy) / H * 3.0) * 4.0)
		var tw := 5 if yy > H * 0.3 else 3
		img.fill_rect(Rect2i(cx2 - tw / 2, yy, tw, 1), twig)
	img.generate_mipmaps()
	_needle_tex = ImageTexture.create_from_image(img)
	return _needle_tex

static func foliage_material() -> ShaderMaterial:
	if _foliage_mat == null:
		_foliage_mat = ShaderMaterial.new()
		_foliage_mat.shader = load("res://shaders/foliage.gdshader")
		_foliage_mat.set_shader_parameter("needles", needle_texture())
	return _foliage_mat

static func _build_tree(seed_v: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var L := rng.randf_range(1.8, 2.4)
	var R := L * rng.randf_range(0.27, 0.32)
	var yc := R * 0.55
	var floor_y := -yc + 0.06
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var off := Vector3(0, yc, 0)
	# trunk, slightly tapering, through the whole tree
	var trunk_c := lin(Color(0.42, 0.28, 0.17))
	var seg := 8
	var t0 := 0.055
	var t1 := 0.012
	for k in seg:
		var a0 := TAU * k / seg
		var a1 := TAU * (k + 1) / seg
		var p := [Vector3(-0.02, cos(a0) * t0, sin(a0) * t0), Vector3(-0.02, cos(a1) * t0, sin(a1) * t0), Vector3(L, cos(a1) * t1, sin(a1) * t1), Vector3(L, cos(a0) * t1, sin(a0) * t1)]
		var n0 := Vector3(0, cos(a0), sin(a0))
		var n1 := Vector3(0, cos(a1), sin(a1))
		for idx in [0, 1, 2, 0, 2, 3]:
			wood.set_color(trunk_c)
			wood.set_normal(n0 if idx == 0 or idx == 3 else n1)
			wood.add_vertex(p[idx] + off)
		for v in [Vector3(-0.02, 0, 0), Vector3(-0.02, cos(a1) * t0, sin(a1) * t0), Vector3(-0.02, cos(a0) * t0, sin(a0) * t0)]:
			wood.set_color(lin(Color(0.86, 0.72, 0.5)))
			wood.set_normal(Vector3(-1, 0, 0))
			wood.add_vertex(v + off)
	# dark inner core so the tree never looks hollow
	var core_c := lin(Color(0.1, 0.22, 0.12))
	var cs := 10
	var cx0 := L * 0.22
	for k in cs:
		var a0 := TAU * k / cs
		var a1 := TAU * (k + 1) / cs
		var rr := R * 0.3
		var q0 := Vector3(cx0, cos(a0) * rr, sin(a0) * rr)
		var q1 := Vector3(cx0, cos(a1) * rr, sin(a1) * rr)
		for q in [q0, q1]:
			if q.y < floor_y:
				q.y = floor_y
		q0.y = maxf(q0.y, floor_y)
		q1.y = maxf(q1.y, floor_y)
		var tipp := Vector3(L * 0.95, 0, 0)
		for v in [q0, tipp, q1]:
			wood.set_color(core_c)
			wood.set_normal((v - Vector3(v.x, 0, 0)).normalized() if v != tipp else Vector3.RIGHT)
			wood.add_vertex(v + off)
	# branches
	var branches := []
	var whorls := rng.randi_range(12, 14)
	var golden := 2.39996
	var ang := rng.randf() * TAU
	for w in whorls:
		var f := float(w) / (whorls - 1)
		var x := lerpf(L * 0.2, L * 0.93, f)
		var per := 8 if f < 0.8 else 5
		for b in per:
			ang += TAU / per + rng.randf_range(-0.25, 0.25)
			var lb := R * (1.08 - 0.82 * f) * rng.randf_range(0.85, 1.1)
			_add_branch(leaf, branches, Vector3(x, 0, 0), ang, lb, rng, floor_y, off, f)
		# secondary twigs between whorls
		if w < whorls - 1:
			for b in 4:
				ang += golden
				var lb2 := R * (0.95 - 0.8 * f) * rng.randf_range(0.5, 0.7)
				_add_branch(leaf, branches, Vector3(x + (L * 0.73 / whorls) * rng.randf_range(0.3, 0.7), 0, 0), ang, lb2, rng, floor_y, off, f)
	# leader at the tip
	for b in 3:
		_add_card(leaf, Vector3(L * 0.86, 0, 0), Vector3(1, 0.05, 0).normalized(), L * 0.16, 0.08, TAU * b / 3.0, off, Vector3.RIGHT, 1.0)
	var mesh := wood.commit()
	leaf.commit(mesh)
	mesh.surface_set_material(0, snowy(Color.WHITE, 0.9, 0.0, 0.1, true))
	mesh.surface_set_material(1, foliage_material())
	return {"mesh": mesh, "length": L, "radius": R, "axis_y": yc, "branches": branches}

static func _add_branch(st: SurfaceTool, list: Array, base: Vector3, ang: float, lb: float, rng: RandomNumberGenerator, floor_y: float, off: Vector3, f: float) -> void:
	var radial := Vector3(0, cos(ang), sin(ang))
	var tilt := deg_to_rad(rng.randf_range(32.0, 50.0))
	var d := (radial * cos(tilt) + Vector3.RIGHT * sin(tilt)).normalized()
	var e := base + d * lb
	if e.y < floor_y:
		# branches under the tree get pressed flat against the snow
		e.y = floor_y + rng.randf_range(0.0, 0.05)
		var flat := Vector3(e.x - base.x, 0, e.z - base.z)
		e += flat.normalized() * lb * 0.25
		d = (e - base).normalized()
		lb = base.distance_to(e)
	var exposure := clampf(radial.y * 0.8 + 0.4, 0.15, 1.0)
	var w1 := d.cross(Vector3.RIGHT if absf(d.x) < 0.95 else Vector3.UP).normalized()
	_add_card(st, base, d, lb, lb * 0.95, 0.0, off, w1, exposure)
	var w2 := d.cross(w1).normalized()
	_add_card(st, base, d, lb * 0.9, lb * 0.7, 0.0, off, w2, exposure)
	if d.y > -0.25:
		list.append([base, d, lb])

static func _add_card(st: SurfaceTool, base: Vector3, d: Vector3, lb: float, width: float, spin: float, off: Vector3, wdir: Vector3, exposure: float) -> void:
	var w := wdir.rotated(d, spin).normalized() * width * 0.5
	var e := base + d * lb
	var n_base := Vector3(0, base.y, base.z)
	var n_out := Vector3(0, e.y, e.z)
	var nb := (n_base + d * 0.2).normalized() if n_base.length() > 0.01 else d
	var ne := (n_out.normalized() + d * 0.25).normalized() if n_out.length() > 0.01 else d
	var verts := [base - w * 0.35, base + w * 0.35, e + w, e - w]
	var uvs := [Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0)]
	var nrm := [nb, nb, ne, ne]
	var col := [Color(0.42, 0.42, 0.42, exposure), Color(0.42, 0.42, 0.42, exposure), Color(1, 1, 1, exposure), Color(1, 1, 1, exposure)]
	for idx in [0, 1, 2, 0, 2, 3]:
		st.set_color(col[idx])
		st.set_normal(nrm[idx])
		st.set_uv(uvs[idx])
		st.add_vertex(verts[idx] + off)

## A point on the tree surface for an ornament, local to the tree.
static func tree_surface_point(info: Dictionary, rng: RandomNumberGenerator) -> Vector3:
	var br: Array = info.branches
	var b: Array = br[rng.randi_range(0, br.size() - 1)]
	var p: Vector3 = b[0] + b[1] * b[2] * rng.randf_range(0.5, 0.85)
	return p + Vector3(0, info.axis_y + 0.04, 0)

static func snow_bank(length: float, width: float, height: float, rng: RandomNumberGenerator) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := maxi(2, int(length / 0.4))
	var cols := 9
	var ph := rng.randf() * 10.0
	for i in steps + 1:
		var x := -length / 2 + length * i / steps
		var end_f := clampf(minf(i, steps - i) / 3.0, 0.0, 1.0)
		var hh := height * (0.75 + 0.25 * sin(x * 1.3 + ph) * sin(x * 0.47 + ph * 2.0)) * (0.35 + 0.65 * end_f)
		var ww := width * (0.85 + 0.15 * sin(x * 0.9 + ph))
		for j in cols:
			var z := -0.5 + float(j) / (cols - 1)
			var prof := pow(maxf(0.0, 1.0 - pow(absf(z * 2.0), 2.4)), 0.6)
			var lump := 1.0 + 0.18 * sin(x * 3.7 + z * 9.0 + ph) * sin(x * 1.9 - z * 4.0) + 0.08 * sin(x * 11.0 + z * 13.0)
			st.set_uv(Vector2(i, j))
			st.add_vertex(Vector3(x + sin(z * 7.0 + x) * 0.05, hh * prof * lump - 0.03, z * ww * (1.0 + 0.08 * sin(x * 2.3 + ph))))
	for i in steps:
		for j in cols - 1:
			var a := i * cols + j
			var b := a + cols
			st.add_index(a)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(b + 1)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = snowy(Color(0.92, 0.95, 1.0), 0.8, 0.0, 1.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

# --- Bare deciduous tree ----------------------------------------------------

static func bare_tree(rng: RandomNumberGenerator) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := lin(Color(0.25, 0.22, 0.2))
	_branch(st, Vector3.ZERO, Vector3.UP, rng.randf_range(3.2, 4.2), 0.18, 0, rng, bark)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = snowy(Color.WHITE, 0.9, 0.0, 0.9, true)
	return m

static func _branch(st: SurfaceTool, base: Vector3, dir: Vector3, length: float, radius: float, depth: int, rng: RandomNumberGenerator, col: Color) -> void:
	var end := base + dir * length
	var side := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.FORWARD).normalized()
	var side2 := dir.cross(side).normalized()
	var seg := 6
	var r2 := radius * 0.62
	for k in seg:
		var a0 := TAU * k / seg
		var a1 := TAU * (k + 1) / seg
		var o0 := side * cos(a0) + side2 * sin(a0)
		var o1 := side * cos(a1) + side2 * sin(a1)
		var quad := [base + o0 * radius, base + o1 * radius, end + o1 * r2, end + o0 * r2]
		var nrm := [o0, o1, o1, o0]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(col.darkened(0.15) if idx < 2 else col)
			st.set_normal(nrm[idx])
			st.add_vertex(quad[idx])
	if depth >= 4 or radius < 0.02:
		return
	var kids := 2 if depth > 0 else 3
	for i in kids:
		var nd := (dir + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.05, 0.6), rng.randf_range(-0.9, 0.9))).normalized()
		_branch(st, end, nd, length * rng.randf_range(0.55, 0.75), r2, depth + 1, rng, col)

# --- Props --------------------------------------------------------------------

static func car(color: Color) -> Node3D:
	var n := Node3D.new()
	var paint := snowy(color, 0.35, 0.3, 0.95)
	var glass := std(Color(0.05, 0.07, 0.1), 0.1, 0.2)
	var tyre := std(Color(0.05, 0.05, 0.06), 0.9)
	n.add_child(box(Vector3(4.2, 0.75, 1.8), paint, Vector3(0, 0.62, 0)))
	n.add_child(box(Vector3(2.3, 0.62, 1.6), paint, Vector3(-0.25, 1.28, 0)))
	n.add_child(box(Vector3(2.35, 0.48, 1.62), glass, Vector3(-0.25, 1.25, 0)))
	for x in [-1.35, 1.35]:
		for z in [-0.82, 0.82]:
			n.add_child(cyl(0.34, 0.34, 0.24, tyre, Vector3(x, 0.34, z), Vector3(PI / 2, 0, 0)))
	n.add_child(box(Vector3(0.05, 0.16, 0.4), std(Color(1, 0.95, 0.8), 0.3, 0.0, Color(1, 0.9, 0.7), 0.3), Vector3(2.11, 0.75, 0.6)))
	n.add_child(box(Vector3(0.05, 0.16, 0.4), std(Color(1, 0.95, 0.8), 0.3, 0.0, Color(1, 0.9, 0.7), 0.3), Vector3(2.11, 0.75, -0.6)))
	n.add_child(box(Vector3(0.05, 0.14, 0.36), std(Color(0.5, 0.05, 0.05), 0.3, 0.0, Color(0.8, 0.05, 0.05), 0.6), Vector3(-2.11, 0.8, 0.62)))
	n.add_child(box(Vector3(0.05, 0.14, 0.36), std(Color(0.5, 0.05, 0.05), 0.3, 0.0, Color(0.8, 0.05, 0.05), 0.6), Vector3(-2.11, 0.8, -0.62)))
	# snow cap
	var cap := box(Vector3(2.1, 0.12, 1.5), snowy(Color(0.93, 0.95, 1.0), 0.8), Vector3(-0.25, 1.64, 0))
	n.add_child(cap)
	return n

static func lamp_post(height := 5.5) -> Node3D:
	var n := Node3D.new()
	var metal := snowy(Color(0.18, 0.2, 0.24), 0.5, 0.6, 0.7)
	n.add_child(cyl(0.07, 0.11, height, metal, Vector3(0, height / 2, 0)))
	n.add_child(box(Vector3(0.9, 0.08, 0.08), metal, Vector3(0.38, height - 0.1, 0)))
	n.add_child(box(Vector3(0.5, 0.14, 0.3), metal, Vector3(0.75, height - 0.15, 0)))
	n.add_child(box(Vector3(0.42, 0.04, 0.24), std(Color(1, 0.8, 0.5), 0.3, 0.0, Color(1.0, 0.72, 0.38), 6.0), Vector3(0.75, height - 0.23, 0)))
	return n

static func bench() -> Node3D:
	var n := Node3D.new()
	var wood := snowy(Color(0.45, 0.3, 0.18), 0.8, 0.0, 0.95)
	var iron := snowy(Color(0.12, 0.13, 0.15), 0.5, 0.5, 0.6)
	for z in [-0.18, 0.0, 0.18]:
		n.add_child(box(Vector3(1.8, 0.05, 0.14), wood, Vector3(0, 0.46, z)))
	for z in [0.0, 0.16]:
		n.add_child(box(Vector3(1.8, 0.14, 0.04), wood, Vector3(0, 0.72 + z, -0.3)))
	for x in [-0.75, 0.75]:
		n.add_child(box(Vector3(0.06, 0.46, 0.5), iron, Vector3(x, 0.23, 0)))
		n.add_child(box(Vector3(0.06, 0.5, 0.06), iron, Vector3(x, 0.7, -0.3)))
	return n

static func bin_container() -> Node3D:
	var n := Node3D.new()
	var green := snowy(Color(0.16, 0.34, 0.24), 0.55, 0.3, 0.9)
	n.add_child(box(Vector3(1.4, 1.1, 1.0), green, Vector3(0, 0.65, 0)))
	n.add_child(box(Vector3(1.5, 0.1, 1.1), green, Vector3(0, 1.25, -0.05), Vector3(-0.12, 0, 0)))
	for x in [-0.55, 0.55]:
		for z in [-0.35, 0.35]:
			n.add_child(cyl(0.08, 0.08, 0.06, std(Color(0.05, 0.05, 0.05), 0.9), Vector3(x, 0.08, z), Vector3(PI / 2, 0, 0), 8))
	return n

static func slide() -> Node3D:
	var n := Node3D.new()
	var red := snowy(Color(0.75, 0.16, 0.16), 0.4, 0.2, 0.9)
	var blue := snowy(Color(0.18, 0.36, 0.7), 0.4, 0.3, 0.9)
	for x in [-0.5, 0.5]:
		for z in [-0.5, 0.5]:
			n.add_child(cyl(0.05, 0.05, 2.2, blue, Vector3(x, 1.1, z), Vector3.ZERO, 8))
	n.add_child(box(Vector3(1.2, 0.08, 1.2), red, Vector3(0, 1.6, 0)))
	n.add_child(box(Vector3(0.7, 0.05, 3.0), red, Vector3(0, 0.85, 1.9), Vector3(0.58, 0, 0)))
	n.add_child(box(Vector3(0.7, 0.05, 1.8), blue, Vector3(0, 0.8, -1.2), Vector3(-0.9, 0, 0)))
	return n

static func swing() -> Node3D:
	var n := Node3D.new()
	var blue := snowy(Color(0.18, 0.36, 0.7), 0.4, 0.3, 0.9)
	var seat := snowy(Color(0.95, 0.7, 0.15), 0.5, 0.0, 0.9)
	for x in [-1.4, 1.4]:
		n.add_child(cyl(0.05, 0.05, 2.6, blue, Vector3(x, 1.2, 0.5), Vector3(0.38, 0, 0), 8))
		n.add_child(cyl(0.05, 0.05, 2.6, blue, Vector3(x, 1.2, -0.5), Vector3(-0.38, 0, 0), 8))
	n.add_child(cyl(0.05, 0.05, 2.9, blue, Vector3(0, 2.4, 0), Vector3(0, 0, PI / 2), 8))
	for x in [-0.6, 0.6]:
		n.add_child(box(Vector3(0.02, 1.8, 0.02), std(Color(0.3, 0.3, 0.3), 0.5, 0.8), Vector3(x - 0.2, 1.5, 0)))
		n.add_child(box(Vector3(0.02, 1.8, 0.02), std(Color(0.3, 0.3, 0.3), 0.5, 0.8), Vector3(x + 0.2, 1.5, 0)))
		n.add_child(box(Vector3(0.5, 0.05, 0.22), seat, Vector3(x, 0.6, 0)))
	return n

static func snow_mound(size: Vector3) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 16
	s.rings = 8
	var m := mi(s, snowy(Color(0.92, 0.95, 1.0), 0.8, 0.0, 1.0))
	m.scale = size
	return m
