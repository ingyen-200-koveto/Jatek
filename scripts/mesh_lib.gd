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
	# a near-mirror surface under the headlamp can overflow the HDR buffer; glow then turns
	# those pixels into black squares
	m.roughness = maxf(rough, 0.08)
	m.metallic = metal
	if emi_e > 0.0:
		m.emission_enabled = true
		m.emission = emi
		m.emission_energy_multiplier = emi_e
	_cache[key] = m
	return m

## How bright each hand-made map is on average (linear), so tex() can hit a prop's old colour.
const TEX_MEAN := {"wood_planks": 0.5, "wood_fine": 0.5, "paint": 0.78, "metal": 0.62, "fabric": 0.55, "rubber": 0.5}

## A textured material (shaders/surface.gdshader) with the colour a prop had before: the map
## supplies the grain, paint, weave or rust; color sets the overall tint. Maps not in TEX_MEAN
## (rust, terracotta, vinyl) keep their own colours and are only multiplied by color.
static func tex(map: String, color := Color.WHITE, tiles := 1.0, rough := 1.0, metal := 0.0, outdoor := 1.0, vcol := false) -> ShaderMaterial:
	var key := "tex|%s|%s|%s|%s|%s|%s|%s" % [map, color.to_html(), tiles, rough, metal, outdoor, vcol]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/surface.gdshader")
	m.set_shader_parameter("col_tex", load("res://assets/textures/%s_col.png" % map))
	m.set_shader_parameter("nrm_tex", load("res://assets/textures/%s_nrm.png" % map))
	var lin := color.srgb_to_linear()
	if TEX_MEAN.has(map):
		lin = lin * (1.0 / float(TEX_MEAN[map]))
	m.set_shader_parameter("tint", lin.linear_to_srgb())
	m.set_shader_parameter("tiles", tiles)
	m.set_shader_parameter("rough_mul", rough)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("outdoor", outdoor)
	m.set_shader_parameter("use_vertex_color", vcol)
	m.set_meta("surface", true)
	_cache[key] = m
	return m

## Indoor version of tex(): rain doesn't darken it.
static func tex_in(map: String, color := Color.WHITE, tiles := 1.0, rough := 1.0, metal := 0.0) -> ShaderMaterial:
	return tex(map, color, tiles, rough, metal, 0.0)

const PROPS := "res://assets/props/props.glb"
static var _props := {}

## A mesh from tools/blender/props.py: tyre, rim, gas_bottle, gas_valve, pot, pot_soil, geranium.
static func prop(part: String) -> Mesh:
	if _props.is_empty():
		var light := Konnyu.of(PROPS)
		if light:
			_props = light.meshes
			return _props.get(part)
		var scene: PackedScene = load(PROPS)
		var root := scene.instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			_props[String(n.name)] = (n as MeshInstance3D).mesh
		root.free()
	return _props.get(part)

## A wheel from props.glb, tyre and steel rim, on an axle along z. side +1 / -1: which way the
## hub cap faces. s scales it (1 = 0.6 m across), w widens the tyre.
static func wheel(parent: Node3D, pos: Vector3, side: float, s := 1.0, w := 1.0, rim_col := Color(0.66, 0.66, 0.63)) -> void:
	var rot := Vector3(side * PI / 2, 0, 0)
	var tyre := mi(prop("tyre"), tex("rubber", Color(0.08, 0.08, 0.08), 3.0, 1.0, 0.0, 1.0, true), pos, rot)
	tyre.scale = Vector3(s, s * w, s)
	parent.add_child(tyre)
	var rim := mi(prop("rim"), tex("paint", rim_col, 3.0, 0.7, 0.6, 1.0, true), pos, rot)
	rim.scale = Vector3(s, s * w, s)
	rim.lod_bias = 4.0                    # bright steel: one sees every corner of the simpler ones
	parent.add_child(rim)

## A corrugated sheet w wide (x) and d long (z), waves pitch apart and amp high, centred.
## Vertex colour darkens the last 15 cm of the low (+z) end where the rain runs off.
static func corrugated(w: float, d: float, pitch := 0.076, amp := 0.009) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := int(ceil(w / pitch * 8.0))
	var zs := [-d * 0.5, d * 0.5 - 0.15, d * 0.5]
	for i in n:
		var x0 := -w * 0.5 + w * float(i) / n
		var x1 := -w * 0.5 + w * float(i + 1) / n
		var p0 := TAU * (x0 + w * 0.5) / pitch
		var p1 := TAU * (x1 + w * 0.5) / pitch
		var y0 := amp * sin(p0)
		var y1 := amp * sin(p1)
		var n0 := Vector3(-amp * TAU / pitch * cos(p0), 1.0, 0.0).normalized()
		var n1 := Vector3(-amp * TAU / pitch * cos(p1), 1.0, 0.0).normalized()
		for k in zs.size() - 1:
			var za: float = zs[k]
			var zb: float = zs[k + 1]
			var ca := Color(1, 1, 1) if k == 0 else Color(1, 1, 1)
			var cb := Color(1, 1, 1) if k == 0 else Color(0.62, 0.6, 0.58)
			for v in [[x0, y0, za, n0, ca], [x1, y1, zb, n1, cb], [x1, y1, za, n1, ca], [x0, y0, za, n0, ca], [x0, y0, zb, n0, cb], [x1, y1, zb, n1, cb]]:
				st.set_normal(v[3])
				st.set_color(v[4])
				st.add_vertex(Vector3(v[0], v[1], v[2]))
	return st.commit()

## Sets which way a textured object's grain runs (0 x, 1 y, 2 z).
static func grain(mi: MeshInstance3D, axis: int) -> MeshInstance3D:
	mi.set_instance_shader_parameter("grain_axis", axis)
	return mi

## Turns the grain of a textured material along a box's longest side.
static func _grain(mi: MeshInstance3D, size: Vector3) -> void:
	var mat := mi.material_override
	if mat == null or not mat.has_meta("surface"):
		return
	var axis := 0
	if size.y > size.x and size.y >= size.z:
		axis = 1
	elif size.z > size.x and size.z > size.y:
		axis = 2
	mi.set_instance_shader_parameter("grain_axis", axis)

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
	# (one for everybody: whoever sets parameters of its own on it wants own_shader_mat)
	if _cache.has(path):
		return _cache[path]
	var m := ShaderMaterial.new()
	m.shader = load(path)
	_cache[path] = m
	return m

static func own_shader_mat(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	return m

# --- node helpers -----------------------------------------------------------------------------

## How far a group of the same mesh reaches: `roots` is the box round their origins, `big` their
## largest scale (they may be turned and tilted any way).
static func reach(roots: AABB, mesh: Mesh, big: float) -> AABB:
	var b := mesh.get_aabb()
	var side := Vector2(maxf(absf(b.position.x), absf(b.end.x)), maxf(absf(b.position.z), absf(b.end.z))).length() * big
	var up := maxf(b.end.y, 0.0) * big
	var down := maxf(-b.position.y, 0.0) * big
	# a tilted one leans out by a part of its height
	side += up * 0.25
	return AABB(roots.position - Vector3(side, down + side * 0.3, side), roots.size + Vector3(side * 2.0, up + down + side * 0.6, side * 2.0))

static func mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, shadows := true) -> MeshInstance3D:
	Game.breathe()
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
	var m := mi(b, mat, pos, rot)
	_grain(m, size)
	return m

## A box with rounded edges and corners (radius r): pressed metal, plastic, cushions.
static func rbox(size: Vector3, r: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := mi(rounded_box(size, r), mat, pos, rot)
	_grain(m, size)
	return m

static func rounded_box(size: Vector3, r: float) -> ArrayMesh:
	var key := "rbox|%s|%s" % [size, r]
	if _cache.has(key):
		return _cache[key]
	var h := size * 0.5
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.98)
	var inner := h - Vector3(r, r, r)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# each face of a cube is a grid; every grid point is pulled onto the rounded shape, and the
	# grid lines are placed so the rounded edges get even steps of angle
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for f in faces:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var su := _round_steps(absf(u.dot(h)), absf(u.dot(inner)), r)
		var sv := _round_steps(absf(v.dot(h)), absf(v.dot(inner)), r)
		var hn := absf(nrm.dot(h))
		var pts: Array = []
		var nrs: Array = []
		for b in su:
			for a in sv:
				var p: Vector3 = nrm * hn + u * float(b) + v * float(a)
				var c := p.clamp(-inner, inner)
				var d := p - c
				var dn := d.normalized() if d.length() > 1e-6 else nrm
				pts.append(c + dn * r)
				nrs.append(dn)
		var m := sv.size()
		for j in su.size() - 1:
			for i in m - 1:
				var q := [j * m + i, j * m + i + 1, (j + 1) * m + i + 1, (j + 1) * m + i]
				var tri := [0, 1, 2, 0, 2, 3]
				var a0: Vector3 = pts[q[0]]
				if (Vector3(pts[q[1]]) - a0).cross(Vector3(pts[q[2]]) - a0).dot(nrm) > 0.0:
					tri = [0, 2, 1, 0, 3, 2]
				for k in tri:
					st.set_normal(nrs[q[k]])
					st.add_vertex(pts[q[k]])
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh

## Grid positions across one face: three steps round each edge, one flat span between.
static func _round_steps(half: float, inner: float, r: float) -> Array:
	var out: Array = []
	for k in range(3, 0, -1):
		out.append(-(inner + r * tan(PI / 4.0 * k / 3.0)))
	out.append(-inner)
	out.append(inner)
	for k in range(1, 4):
		out.append(inner + r * tan(PI / 4.0 * k / 3.0))
	return out

static func cyl(top: float, bottom: float, h: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, seg := 16) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	var m := mi(c, mat, pos, rot)
	_grain(m, Vector3(0.0, 1.0, 0.0))
	return m

static func sphere(r: float, mat: Material, pos := Vector3.ZERO, seg := 16) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	return mi(s, mat, pos)

static func static_box(parent: Node3D, size: Vector3, pos: Vector3, rot_y := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	body.position = pos
	body.rotation.y = rot_y
	parent.add_child(body)
	return body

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

## Turns every triangle so its front face (clockwise in Godot) is on the side its stored normals
## point to. A double-sided material lights a back face with its normal flipped, so a leaf card
## wound against its normals would go dark on the side the light falls on.
static func agree_winding(m: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if arr[Mesh.ARRAY_NORMAL] == null or m.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
			out.add_surface_from_arrays(m.surface_get_primitive_type(si), arr)
			continue
		var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx := PackedInt32Array()
		if arr[Mesh.ARRAY_INDEX] != null:
			idx = arr[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			idx.resize(v.size())
			for i in v.size():
				idx[i] = i
		for t in idx.size() / 3:
			var i0 := idx[t * 3]
			var i1 := idx[t * 3 + 1]
			var i2 := idx[t * 3 + 2]
			if (v[i2] - v[i0]).cross(v[i1] - v[i0]).dot(nr[i0] + nr[i1] + nr[i2]) < 0.0:
				idx[t * 3 + 1] = i2
				idx[t * 3 + 2] = i1
		arr[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out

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
			var quad := [[ra[s], ka], [rb[s + 1], kb], [rb[s], kb], [ra[s], ka], [ra[s + 1], ka], [rb[s + 1], kb]]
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
			st.add_vertex(last[s][0])
			st.add_vertex(last[s + 1][0])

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

# --- forest floor things -------------------------------------------------------------------------

## A fallen trunk: 1 m long along z and 1 m thick, moss on top, grey-brown bark below, pale broken
## ends. Vertex coloured.
static func log_mesh() -> ArrayMesh:
	if _cache.has("log"):
		return _cache.log
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 16
	var rings := 14
	var grid: Array = []
	for j in rings + 1:
		var t := float(j) / rings
		var r := 0.5 * (1.0 - 0.14 * t)
		var row: Array = []
		for i in seg + 1:
			var a := TAU * float(i) / seg
			var n := Vector3(cos(a), sin(a), 0.0)
			var bump := 1.0 + 0.05 * sin(a * 3.0 + t * 9.0) + 0.03 * sin(a * 7.0 + t * 23.0)
			var p := Vector3(cos(a) * r * bump, sin(a) * r * bump, t - 0.5)
			var moss := smoothstep(0.05, 0.65, n.y + 0.18 * sin(t * 11.0 + a * 2.0))
			var bark := Color(0.3, 0.26, 0.21).lerp(Color(0.42, 0.38, 0.33), 0.5 + 0.5 * sin(a * 5.0 + t * 30.0))
			row.append([p, n, bark.lerp(Color(0.2, 0.36, 0.09), moss)])
		grid.append(row)
	for j in rings:
		for i in seg:
			# clockwise seen from outside: Godot's front faces
			for q in [grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i], grid[j + 1][i + 1], grid[j][i + 1]]:
				st.set_color(q[2])
				st.set_normal(q[1])
				st.add_vertex(q[0])
	# the broken ends: pale, a little sunken in the middle
	for end in [0, rings]:
		var row: Array = grid[end]
		var zc: float = (row[0][0] as Vector3).z
		var sgn := -1.0 if end == 0 else 1.0
		var c := Vector3(0, 0, zc - sgn * 0.04)
		for i in seg:
			var a: Vector3 = row[i][0]
			var b: Vector3 = row[i + 1][0]
			var tri := [c, b, a] if end == rings else [c, a, b]
			for v in tri:
				st.set_color(Color(0.62, 0.5, 0.36) if v == c else Color(0.5, 0.4, 0.3))
				st.set_normal(Vector3(0, 0, sgn))
				st.add_vertex(v)
	var m := st.commit()
	_cache.log = m
	return m

## A boulder about 1 m across, lumpy, with moss on its top. Vertex coloured.
static func rock_mesh(variant := 0) -> ArrayMesh:
	var key := "rock%d" % variant
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var noise := FastNoiseLite.new()
	noise.seed = 70 + variant
	noise.frequency = 1.3
	var lat := 12
	var lon := 18
	var grid: Array = []
	for j in lat + 1:
		var th := PI * float(j) / lat
		var row: Array = []
		for i in lon + 1:
			var ph := TAU * float(i) / lon
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var r := 0.5 * (1.0 + 0.22 * noise.get_noise_3dv(d * 1.5) + 0.08 * noise.get_noise_3dv(d * 4.0))
			var p := d * r * Vector3(1.0, 0.62, 0.9)
			var moss := smoothstep(0.35, 0.8, d.y + 0.25 * noise.get_noise_3dv(d * 3.0))
			var stone := Color(0.44, 0.43, 0.4).lerp(Color(0.56, 0.55, 0.5), 0.5 + 0.5 * noise.get_noise_3dv(d * 6.0))
			row.append([p, stone.lerp(Color(0.2, 0.34, 0.1), moss)])
		grid.append(row)
	for j in lat:
		for i in lon:
			for q in [grid[j][i], grid[j + 1][i + 1], grid[j][i + 1], grid[j][i], grid[j + 1][i], grid[j + 1][i + 1]]:
				st.set_color(q[1])
				st.add_vertex(q[0])
	st.generate_normals()
	var m := st.commit()
	_cache[key] = m
	return m

# --- the snail ----------------------------------------------------------------------------------
# Units: shell diameter = 1. A snail node is scaled by its real shell diameter in metres.


## Shell shapes. turns; how much the whorl grows each turn; tube size against the coil; how fast the
## whorls step down the axis; whorl height against width; the coil axis as the snail carries it;
## where the shell sits on the body; mirrored (coiled to the left); how long the eye tentacles are;
## how far (degrees) the mouth has come round under the shell; which way it faces.
const SHAPES := {
	# Helix pomatia: a globular shell of about four and a half rounded whorls, a low domed spire,
	# a big body whorl that dips a little just before the wide, slightly flared and thickened lip
	"roman": [4.6, 2.25, 0.95, 1.45, 1.1, Vector3(0.75, 0.45, 0.45), Vector3(0.0, 0.46, 0.16), false, 1.0, 20.0, Vector3(0, -1, 0)],
	# the same, coiled the other way: one in many thousands
	"lefty": [4.6, 2.25, 0.95, 1.45, 1.1, Vector3(0.75, 0.45, 0.45), Vector3(0.0, 0.46, 0.16), true, 1.0, 20.0, Vector3(0, -1, 0)],
	# Lymnaea stagnalis: a tall, sharp spire of thin whorls over a huge body whorl
	"pond": [6.2, 1.72, 0.84, 3.6, 1.55, Vector3(0.18, 0.5, 0.86), Vector3(-0.08, 0.39, 0.26), false, 0.42, 18.0, Vector3(0, -1, 0)],
	# Planorbarius corneus: a flat coil carried upright like a wheel
	"ram": [4.3, 2.0, 0.42, 0.0, 1.05, Vector3(1.0, 0.06, 0.1), Vector3(0.0, 0.52, 0.22), false, 0.5, 28.0, Vector3(0, -1, -0.1)],
	# a low, flattened, glassy shell with a wide last whorl
	"glass": [4.4, 2.0, 0.62, 0.35, 0.8, Vector3(0.52, 0.74, 0.38), Vector3(-0.06, 0.375, 0.17), false, 1.0, 14.0, Vector3(0, -1, -0.15)],
}

static func shell_pos(shape := "roman") -> Vector3:
	return SHAPES.get(shape, SHAPES.roman)[6]

## The same house lying on the ground by itself, on its mouth: how it is turned and where it is then. The middle of the
## mouth stays where it was, so it only goes down, rocks a little and settles in the wet soil. For every shape: about which
## level axis it turns (degrees from the right) and how far, for its lip to come as near the ground as it can.
const LYING := {"roman": [185.0, 10.0], "lefty": [175.0, 10.0], "pond": [228.0, 6.0], "ram": [182.0, 21.0], "glass": [215.0, 22.0]}

static func shell_lying(shape := "roman") -> Transform3D:
	var key := "lying_" + shape
	if _cache.has(key):
		return _cache[key]
	var mesh := shell_mesh(44, 12, shape)
	var rim: PackedVector3Array = _cache["lip12_" + shape][0]
	var mid := Vector3.ZERO
	for p: Vector3 in rim:
		mid += p / rim.size()
	var how: Array = LYING.get(shape, LYING.roman)
	var az := deg_to_rad(float(how[0]))
	var b := Basis(Vector3(cos(az), 0, sin(az)), deg_to_rad(float(how[1])))
	var low := INF
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		low = minf(low, (b * v).y)
	var at: Vector3 = shell_pos(shape) + mid - b * mid
	_cache[key] = Transform3D(b, Vector3(at.x, -low - 0.03, at.z))
	return _cache[key]

## One point of the shell's tube: [place, normal, uv]. u along the coil, a round the tube, k its width,
## out how far it sticks out of the mouth, roll how far the lip's normal has turned over (0..2).
static func _shell_point(theta_end: float, u: float, a: float, expand: float, tube_k: float, drop: float, ell: float, slant: Vector2, k: float, out: float, roll: float, uv: Vector2, basis: Basis) -> Array:
	var th := theta_end * u + tube_k * (slant.x * ell * sin(a) - slant.y * cos(a)) * smoothstep(0.0, 0.12, u)
	var r := pow(expand, th / TAU)
	var radial := Vector3(cos(th), 0, sin(th))
	var fwd := Vector3(-sin(th), 0, cos(th))
	var dip := smoothstep(0.88, 1.0, u) * 0.1 * r
	var centre := radial * r + Vector3(0, -drop * r - dip, 0)
	var p := centre + (radial * cos(a) + Vector3.UP * sin(a) * ell) * tube_k * r * k + fwd * out * r
	var n := Vector3(cos(a) * radial.x, sin(a) / ell, cos(a) * radial.z).normalized()
	if roll > 1.0:
		n = -n
	elif roll > 0.0:
		n = n.lerp((fwd - Vector3.UP * slant.x + radial * slant.y).normalized(), roll).normalized()
	return [basis * p, basis * n, uv]

static func shell_mesh(steps := 150, seg := 18, shape := "roman") -> ArrayMesh:
	var key := "shell%d_%d_%s" % [steps, seg, shape]
	if _cache.has(key):
		return _cache[key]
	var sh: Array = SHAPES.get(shape, SHAPES.roman)
	var turns: float = sh[0]
	var expand: float = sh[1]          # whorl radius grows this much per turn
	var tube_k: float = sh[2]          # tube radius relative to the coil radius (the umbilicus is closed)
	var drop: float = sh[3]            # how fast the whorls move down the axis
	var ell: float = sh[4]             # whorls a touch taller than wide
	var mirror: bool = sh[7]
	var theta_end := TAU * turns
	# How a crawling snail carries it: the apex up, back and to the right (from its right side you see
	# the spiral), the last whorl coming over the top and down in front, its mouth on the neck.
	var f0 := Vector3(-sin(theta_end), 0, cos(theta_end))
	var a1: Vector3 = (sh[5] as Vector3).normalized()
	var down := (sh[10] as Vector3).normalized()
	var f1 := (down - a1 * down.dot(a1)).normalized()
	var m0 := Basis(Vector3.UP, f0, Vector3.UP.cross(f0))
	var m1 := Basis(a1, f1, a1.cross(f1))
	var basis := m1 * m0.transposed() * Basis(Vector3.UP, -deg_to_rad(float(sh[9])))
	# The mouth is cut aslant, so that it lies flat on the neck while the axis leans over: the lip runs
	# ahead on some sides. The growth lines are old lips, so every ring is slanted the same way.
	var face := down.dot(basis * Vector3(-sin(theta_end), 0, cos(theta_end)))
	var slant := Vector2(-down.dot(basis * Vector3.UP), down.dot(basis * Vector3(cos(theta_end), 0, sin(theta_end)))) / face
	slant.x = minf(slant.x, 0.72)       # a flat shell can't lay its mouth quite flat
	var rows: Array = []
	for i in steps + 1:
		var u := float(i) / steps
		var row: Array = []
		for s in seg + 1:
			var a := TAU * float(s) / seg
			row.append(_shell_point(theta_end, u, a, expand, tube_k, drop, ell, slant, 1.0 + 0.05 * smoothstep(0.95, 1.0, u), 0.0, 0.0, Vector2(u, float(s) / seg), basis))
		rows.append(row)
	# the lip: a few rings that roll the rim over and back inside, so the edge has thickness
	for l in [[1.075, 0.012, 0.4, 1.004], [1.06, -0.012, 1.0, 1.008], [0.99, -0.05, 2.0, 1.012]]:
		var row: Array = []
		for s in seg + 1:
			var a := TAU * float(s) / seg
			row.append(_shell_point(theta_end, 1.0, a, expand, tube_k, drop, ell, slant, float(l[0]), float(l[1]), float(l[2]), Vector2(float(l[3]), float(s) / seg), basis))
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
	var flip := Vector3(-1, 1, 1) if mirror else Vector3.ONE
	# the edge of the mouth in shell space, for the body to fill it
	var lip := PackedVector3Array()
	for s in seg:
		lip.append((rows[steps][s][0] - mid) * sc * flip)
	_cache["lip%d_%s" % [seg, shape]] = [lip, down * flip]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows.size() - 1:
		for s in seg:
			var quad := [rows[i][s], rows[i + 1][s], rows[i + 1][s + 1], rows[i][s], rows[i + 1][s + 1], rows[i][s + 1]]
			if mirror:
				# a mirror image turns the faces inside out: wind them the other way round
				quad = [quad[0], quad[2], quad[1], quad[3], quad[5], quad[4]]
			for q in quad:
				st.set_normal((q[1] as Vector3) * flip)
				st.set_uv(q[2])
				st.add_vertex((q[0] - mid) * sc * flip)
	var m := st.commit()
	_cache[key] = m
	return m

static func shell_material() -> ShaderMaterial:
	return shader_mat("res://shaders/shell.gdshader")

## `low`: 1 and 2 are simpler ones, for a snail some steps away and for one that is only a few pixels.
static func body_mesh(shape := "roman", low := 0) -> ArrayMesh:
	# The soft parts of a crawling Roman snail, shell diameter = 1: a broad foot with a flat sole
	# and a little skirt, a pointed keeled tail behind the shell, a raised neck and a rounded head
	# with two long eye tentacles (club tips, a black eye on each) and two short feelers below.
	# Water snails have one pair of short, flat feelers with the eyes at their base.
	# Vertex colour: r = foot (crawl wave), g = eye, b = sole, a = how far along a tentacle.
	var key := "body_" + shape + ("" if low == 0 else "_%d" % low)
	if _cache.has(key):
		return _cache[key]
	var sh: Array = SHAPES.get(shape, SHAPES.roman)
	var tl: float = sh[8]
	var sp: Vector3 = sh[6]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_u: int = [44, 18, 9][low]
	var seg_v: int = [22, 12, 7][low]
	var fine: float = [1.0, 0.6, 0.4][low]
	var round_ := func(n: int) -> int: return maxi(4, int(ceil(n * fine)))
	var grid: Array = []
	for j in seg_u + 1:
		var s := float(j) / seg_u          # 0 tail .. 1 head
		var z := lerpf(1.02, -1.04, s)
		# half width: a pointed tail, the widest part under the shell, a slimmer neck, a round head
		var w := 0.19 * pow(sin(PI * clampf(s * 0.97 + 0.015, 0.0, 1.0)), 0.38) * (0.5 + 0.5 * smoothstep(0.0, 0.45, s))
		# height above the sole: low tail, hidden middle, the neck rising to the head
		var h := 0.075 + 0.12 * smoothstep(0.0, 0.35, s) + 0.09 * smoothstep(0.55, 0.85, s)
		h *= pow(sin(PI * clampf(s * 0.985 + 0.0075, 0.0, 1.0)), 0.3)
		# both ends of the foot are closed, and round
		var end := maxf(0.0, maxf((-z - 0.86) / 0.18, (z - 0.90) / 0.12))
		var closed := sqrt(maxf(0.0, 1.0 - end * end))
		var row: Array = []
		for i in seg_v + 1:
			var a := TAU * float(i) / seg_v
			var c := cos(a)
			var sn := sin(a)
			var x := signf(c) * pow(absf(c), 0.75) * w
			var y: float
			var sole := 0.0
			if sn >= 0.0:
				y = pow(sn, 0.62) * h
				# a low keel along the top of the tail
				y += 0.018 * exp(-pow(x / maxf(w, 0.001), 2.0) * 14.0) * (1.0 - smoothstep(0.1, 0.4, s))
			else:
				# the sole is flat; its edge sticks out a touch past the sides (the foot fringe)
				y = sn * 0.012
				x *= 1.0 + 0.06 * (1.0 + sn)
				sole = smoothstep(-0.3, -0.8, sn)
			row.append([Vector3(x * closed, lerpf(0.045, y + 0.03, closed), z), sole])
		grid.append(row)
	for j in seg_u:
		for i in seg_v:
			# wound so the outside faces out (Godot's front faces are clockwise)
			for q in [grid[j][i], grid[j + 1][i + 1], grid[j + 1][i], grid[j][i], grid[j][i + 1], grid[j + 1][i + 1]]:
				st.set_color(Color(1, 0, q[1], 0))
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(0, 0))
				st.add_vertex(q[0])
	# the head: a slightly broader brow over the mouth, with lips
	ellipsoid_into(st, Vector3(0, 0.175, -0.88), Vector3(0.135, 0.1, 0.18), Color(0, 0, 0, 0), round_.call(14))
	if low < 2:
		ellipsoid_into(st, Vector3(0, 0.1, -1.02), Vector3(0.115, 0.065, 0.075), Color(0, 0, 0, 0), round_.call(10))
	# the mantle: a soft collar that fills the shell's mouth, bulging out a little over the neck
	shell_mesh(90, 20, shape)
	var lip: PackedVector3Array = _cache["lip20_" + shape][0]
	if low > 0:
		var few := PackedVector3Array()
		for i in range(0, lip.size(), 2):
			few.append(lip[i])
		lip = few
	var out: Vector3 = _cache["lip20_" + shape][1]
	var mid := Vector3.ZERO
	for q in lip:
		mid += q / lip.size()
	var rings: Array = []
	for r: Array in [[0.86, -0.03], [0.92, -0.01], [0.83, 0.016], [0.55, 0.036], [0.0, 0.046]]:
		var ring: Array = []
		for q in lip:
			ring.append(sp + mid + (q - mid) * float(r[0]) + out * float(r[1]))
		rings.append(ring)
	for j in rings.size() - 1:
		for i in lip.size():
			var k := (i + 1) % lip.size()
			var quad := [rings[j][i], rings[j][k], rings[j + 1][k], rings[j][i], rings[j + 1][k], rings[j + 1][i]]
			if not bool(sh[7]):
				quad = [quad[0], quad[2], quad[1], quad[3], quad[5], quad[4]]
			for q: Vector3 in quad:
				st.set_color(Color(0.4, 0, 0, 0))
				st.set_normal(out)
				st.set_uv(Vector2.ZERO)
				st.add_vertex(q)
	# what joins it to the foot
	var root := sp + mid
	var hh := maxf(0.1, (root.y + 0.02) * 0.5)
	ellipsoid_into(st, Vector3(root.x * 0.5, hh + 0.03, root.z + 0.02), Vector3(0.17, hh, 0.27), Color(0.4, 0, 0, 0), round_.call(14))
	for sx in [-1.0, 1.0]:
		if tl < 0.7:
			# a water snail: one pair of short, flat, pointed feelers, black eyes at their inner base
			var fp: Array = []
			for k in 7:
				var t3 := float(k) / 6.0
				fp.append(Vector3(sx * (0.08 + 0.2 * t3 * tl * 2.0), 0.24 - 0.05 * t3, -0.95 - 0.32 * t3 * tl * 2.0))
			tube_into(st, fp, 0.045, 0.008, Color(0, 0, 0, 0), round_.call(7), true)
			if low < 2:
				ellipsoid_into(st, Vector3(sx * 0.07, 0.25, -0.93), Vector3(0.016, 0.016, 0.014), Color(0, 1, 0, 1), round_.call(6))
			continue
		# eye tentacles: long, thin, slightly bent, with club tips
		var up_pts: Array = []
		var bends: int = [8, 4, 2][low]
		for k in bends + 1:
			var t := float(k) / bends
			up_pts.append(Vector3(sx * (0.07 + 0.15 * t), 0.27 + 0.42 * t - 0.06 * t * t, -0.94 - 0.3 * t + 0.04 * t * t))
		tube_into(st, up_pts, 0.036, 0.017, Color(0, 0, 0, 0), round_.call(8), true, false)
		var tip: Vector3 = up_pts[-1]
		var dir: Vector3 = (tip - (up_pts[-2] as Vector3)).normalized()
		ellipsoid_into(st, tip + dir * 0.012, Vector3(0.027, 0.027, 0.03), Color(0, 0, 0, 1), round_.call(8))
		if low == 2:
			continue
		ellipsoid_into(st, tip + dir * 0.026 + Vector3(0, 0.008, 0), Vector3(0.013, 0.013, 0.012), Color(0, 1, 0, 1), round_.call(6))
		# feelers: short, pointing forward and down
		var lo_pts: Array = []
		for k in 5:
			var t2 := float(k) / 4.0
			lo_pts.append(Vector3(sx * (0.07 + 0.06 * t2), 0.13 - 0.03 * t2, -1.04 - 0.14 * t2))
		tube_into(st, lo_pts, 0.03, 0.016, Color(0, 0, 0, 0), round_.call(7), true)
	st.generate_normals()
	var m := st.commit()
	_cache[key] = m
	return m

static func body_material() -> ShaderMaterial:
	return shader_mat("res://shaders/snail_body.gdshader")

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
