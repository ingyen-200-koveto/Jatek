class_name MeshLib
extends RefCounted
## Procedural meshes and materials: snails, the gauge ring, the bucket and general helpers.

static var _cache := {}

# --- materials ---------------------------------------------------------------------------------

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

## Vertex-coloured material (used by merged meshes).
static func vc(rough := 0.7, metal := 0.0, double_sided := false) -> StandardMaterial3D:
	var key := "vc|%s|%s|%s" % [rough, metal, double_sided]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metal
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache[key] = m
	return m

static func shader_mat(path: String) -> ShaderMaterial:
	if _cache.has(path):
		return _cache[path]
	var m := ShaderMaterial.new()
	m.shader = load(path)
	_cache[path] = m
	return m

# --- node helpers -----------------------------------------------------------------------------

static func mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, shadows := true) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	if mat:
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
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	body.position = pos
	body.rotation.y = rot_y
	parent.add_child(body)

static func static_cyl(parent: Node3D, r: float, h: float, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	cs.shape = shape
	body.add_child(cs)
	body.position = pos
	parent.add_child(body)

## A tube along a path into a SurfaceTool, radius going from r0 to r1. Vertex colour col,
## alpha channel goes 0 -> 1 along the path (used for sway in shaders).
static func tube_into(st: SurfaceTool, pts: Array, r0: float, r1: float, col: Color, seg := 8, alpha_ramp := false, close_end := true) -> void:
	var n := pts.size()
	var rings: Array = []
	var prev_side := Vector3.ZERO
	for i in n:
		var p: Vector3 = pts[i]
		var tng: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var ref := Vector3.UP if absf(tng.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var side := tng.cross(ref).normalized()
		if prev_side != Vector3.ZERO:
			side = (prev_side - tng * prev_side.dot(tng)).normalized()
		prev_side = side
		var up := side.cross(tng).normalized()
		var k := float(i) / float(n - 1)
		var r := lerpf(r0, r1, k)
		var ring: Array = []
		for s in seg + 1:
			var a := TAU * float(s) / float(seg)
			var nrm := side * cos(a) + up * sin(a)
			ring.append([p + nrm * r, nrm, Vector2(float(s) / seg, k)])
		rings.append([ring, k])
	for i in n - 1:
		var ra: Array = rings[i][0]
		var rb: Array = rings[i + 1][0]
		var ka: float = rings[i][1]
		var kb: float = rings[i + 1][1]
		for s in seg:
			var quad := [[ra[s], ka], [rb[s], kb], [rb[s + 1], kb], [ra[s], ka], [rb[s + 1], kb], [ra[s + 1], ka]]
			for q in quad:
				var c := col
				if alpha_ramp:
					c.a = q[1]
				st.set_color(c)
				st.set_normal(q[0][1])
				st.set_uv(q[0][2])
				st.add_vertex(q[0][0])
	if close_end:
		var last: Array = rings[n - 1][0]
		var tip: Vector3 = pts[n - 1]
		var tn: Vector3 = ((pts[n - 1] as Vector3) - (pts[n - 2] as Vector3)).normalized()
		for s in seg:
			var c2 := col
			if alpha_ramp:
				c2.a = 1.0
			st.set_color(c2)
			st.set_normal(tn)
			st.set_uv(Vector2(0.5, 1))
			st.add_vertex(tip + tn * r1 * 0.6)
			st.add_vertex(last[s + 1][0])
			st.add_vertex(last[s][0])

static func ellipsoid_into(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, seg := 10, basis := Basis()) -> void:
	var rings := seg / 2 + 1
	var grid: Array = []
	for j in rings:
		var v := float(j) / float(rings - 1)
		var phi := PI * v
		var row: Array = []
		for i in seg + 1:
			var u := float(i) / float(seg)
			var th := TAU * u
			var d := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			row.append([c + basis * (d * r), (basis * (d / r)).normalized(), Vector2(u, v)])
		grid.append(row)
	for j in rings - 1:
		for i in seg:
			for q in [grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i], grid[j + 1][i + 1], grid[j][i + 1]]:
				st.set_color(col)
				st.set_normal(q[1])
				st.set_uv(q[2])
				st.add_vertex(q[0])

# --- the snail ----------------------------------------------------------------------------------
# Units: shell diameter = 1. A snail node is scaled by its real shell diameter in metres.

const SHELL_POS := Vector3(0.0, 0.5, 0.18)

static func shell_mesh(steps := 150, seg := 18) -> ArrayMesh:
	var key := "shell%d_%d" % [steps, seg]
	if _cache.has(key):
		return _cache[key]
	var turns := 4.4
	var expand := 2.05          # whorl radius grows this much per turn
	var tube_k := 0.86          # tube radius relative to the coil radius
	var drop := 1.75            # how fast the whorls move down the axis
	var theta_end := TAU * turns
	var pts: Array = []
	var max_r := 0.0
	for i in steps + 1:
		var u := float(i) / steps
		var th := theta_end * u
		var r := pow(expand, th / TAU)
		pts.append([th, r])
		max_r = maxf(max_r, r)
	# aperture faces forward and slightly right; coil axis tilted back
	var rad_end := Vector3(cos(theta_end), 0, sin(theta_end))
	var target := Vector3(0.35, 0, -1).normalized()
	var ang := atan2(-target.z, target.x) - atan2(-rad_end.z, rad_end.x)
	var basis := Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.UP, ang)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for i in steps + 1:
		var th: float = pts[i][0]
		var r: float = pts[i][1]
		var radial := Vector3(cos(th), 0, sin(th))
		var centre := radial * r + Vector3(0, -drop * r, 0)
		var tr := tube_k * r
		var row: Array = []
		for s in seg + 1:
			var a := TAU * float(s) / seg
			var nrm := radial * cos(a) + Vector3.UP * sin(a)
			row.append([basis * (centre + nrm * tr), basis * nrm, Vector2(float(i) / steps, float(s) / seg)])
		rows.append(row)
	# normalise: widest horizontal extent = 1, centred on the origin
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := -lo
	for row in rows:
		for v in row:
			lo = lo.min(v[0])
			hi = hi.max(v[0])
	var size := hi - lo
	var sc := 1.0 / maxf(size.x, size.z)
	var mid := (lo + hi) * 0.5
	for i in steps:
		for s in seg:
			for q in [rows[i][s], rows[i + 1][s], rows[i + 1][s + 1], rows[i][s], rows[i + 1][s + 1], rows[i][s + 1]]:
				st.set_normal(q[1])
				st.set_uv(q[2])
				st.add_vertex((q[0] - mid) * sc)
	var m := st.commit()
	_cache[key] = m
	return m

static func shell_material() -> ShaderMaterial:
	return shader_mat("res://shaders/shell.gdshader")

static func body_mesh() -> ArrayMesh:
	if _cache.has("body"):
		return _cache.body
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body_col := Color(1, 0, 0, 0)
	# foot: a long, low, flat-bottomed slug shape, head at -Z
	var seg_u := 28
	var seg_v := 14
	var grid: Array = []
	for j in seg_u + 1:
		var s := float(j) / seg_u          # 0 tail .. 1 head
		var z := lerpf(1.25, -1.2, s)
		var w := 0.27 * pow(sin(PI * clampf(s * 0.92 + 0.04, 0, 1)), 0.55) * (0.55 + 0.45 * s)
		var h := 0.2 * pow(sin(PI * clampf(s * 0.9 + 0.06, 0, 1)), 0.5) * (0.6 + 0.5 * s)
		var row: Array = []
		for i in seg_v + 1:
			var a := TAU * float(i) / seg_v
			var y := sin(a) * h
			y = maxf(y, -0.02)               # flat sole
			var p := Vector3(cos(a) * w, y + 0.04, z)
			row.append(p)
		grid.append(row)
	for j in seg_u:
		for i in seg_v:
			for q in [grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i], grid[j + 1][i + 1], grid[j][i + 1]]:
				st.set_color(body_col)
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(0, 0))
				st.add_vertex(q)
	# head bump
	ellipsoid_into(st, Vector3(0, 0.17, -1.05), Vector3(0.2, 0.15, 0.24), body_col, 12)
	# tentacles: long upper pair with eyes, short lower pair
	for sx in [-1.0, 1.0]:
		var up_pts: Array = []
		for k in 7:
			var t := float(k) / 6.0
			up_pts.append(Vector3(sx * (0.08 + 0.13 * t), 0.24 + 0.36 * t - 0.05 * t * t, -1.12 - 0.32 * t))
		tube_into(st, up_pts, 0.04, 0.022, Color(0, 0, 0, 0), 6, true)
		ellipsoid_into(st, up_pts[-1] + Vector3(0, 0.01, -0.01), Vector3(0.035, 0.035, 0.035), Color(0, 1, 0, 1), 6)
		var lo_pts: Array = []
		for k in 4:
			var t2 := float(k) / 3.0
			lo_pts.append(Vector3(sx * (0.06 + 0.06 * t2), 0.12 - 0.01 * t2, -1.2 - 0.16 * t2))
		tube_into(st, lo_pts, 0.032, 0.02, Color(0, 0, 0, 0), 6, true)
	st.generate_normals()
	var m := st.commit()
	_cache.body = m
	return m

static func body_material() -> ShaderMaterial:
	return shader_mat("res://shaders/snail_body.gdshader")

## The 30 mm gauge ring with a short handle, at real size.
static func gauge_ring() -> Node3D:
	var n := Node3D.new()
	var steel := std(Color(0.72, 0.74, 0.76), 0.28, 0.9)
	var t := TorusMesh.new()
	t.inner_radius = 0.015
	t.outer_radius = 0.0185
	t.rings = 40
	t.ring_segments = 10
	var ring := mi(t, steel, Vector3.ZERO, Vector3(PI / 2, 0, 0), false)
	n.add_child(ring)
	var handle := box(Vector3(0.007, 0.05, 0.003), steel, Vector3(0, -0.04, 0))
	handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(handle)
	var grip := box(Vector3(0.012, 0.045, 0.008), std(Color(0.12, 0.12, 0.13), 0.7), Vector3(0, -0.075, 0))
	grip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(grip)
	return n

## A plastic bucket with a wire handle; real size (about 26 cm tall).
static func bucket(col := Color(0.86, 0.42, 0.12)) -> Node3D:
	var n := Node3D.new()
	var plastic := std(col, 0.45)
	var c := CylinderMesh.new()
	c.top_radius = 0.14
	c.bottom_radius = 0.11
	c.height = 0.26
	c.radial_segments = 24
	c.rings = 1
	c.cap_top = false
	var mat := plastic.duplicate() as StandardMaterial3D
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	n.add_child(mi(c, mat, Vector3(0, 0.13, 0)))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.133
	rim.outer_radius = 0.147
	rim.rings = 32
	rim.ring_segments = 6
	n.add_child(mi(rim, plastic, Vector3(0, 0.26, 0)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for k in 17:
		var a := PI * float(k) / 16.0
		pts.append(Vector3(cos(a) * 0.145, 0.25 + sin(a) * 0.17, 0))
	tube_into(st, pts, 0.004, 0.004, Color(0.6, 0.62, 0.64), 6)
	n.add_child(mi(st.commit(), vc(0.35, 0.8)))
	return n
