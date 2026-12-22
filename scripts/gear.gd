class_name Gear
extends RefCounted
## The team's gear, bought from the night's money: what the snails go into (from a small plastic
## bucket up to a handcart pulled behind you) and what they are picked with (from bare hands up to a
## snail rake that sweeps in every snail around). Everyone on the team uses the same gear.

const CONTAINERS := [
	{"id": "vodor", "cap": 1.0, "speed": 1.0, "kind": "hand", "icon": "bucket"},
	{"id": "zomanc", "cap": 1.6, "speed": 1.0, "kind": "hand", "icon": "enamel"},
	{"id": "kosar", "cap": 2.4, "speed": 1.0, "kind": "hand", "icon": "basket"},
	{"id": "zsak", "cap": 3.5, "speed": 0.97, "kind": "sack", "icon": "sack"},
	{"id": "puttony", "cap": 5.0, "speed": 0.95, "kind": "back", "icon": "backbasket"},
	{"id": "kocsi", "cap": 7.0, "speed": 0.9, "kind": "cart", "icon": "cart"},
]
const TOOLS := [
	# hold: how long a picked snail sits in your palm before it drops in the bucket; better tools are quicker
	{"id": "kez", "reach": 2.3, "sweep": 0.0, "icon": "glove", "hold": 0.95, "prompt": "prompt_pick"},
	{"id": "csipesz", "reach": 2.9, "sweep": 0.0, "icon": "tongs", "hold": 0.7, "prompt": "prompt_pick"},
	{"id": "kanal", "reach": 3.1, "sweep": 0.45, "icon": "scoop", "hold": 0.55, "prompt": "prompt_scoop"},     # takes the close neighbours too
	{"id": "gereblye", "reach": 3.2, "sweep": 1.1, "icon": "rake", "hold": 0.45, "prompt": "prompt_rake"},     # sweeps in everything around
]

static func container_tier() -> int:
	return clampi(int(Game.lv.get("bucket", 0)), 0, CONTAINERS.size() - 1)

static func tool_tier() -> int:
	return clampi(int(Game.lv.get("tool", 0)), 0, TOOLS.size() - 1)

static func container() -> Dictionary:
	return CONTAINERS[container_tier()]

static func tool() -> Dictionary:
	return TOOLS[tool_tier()]

## Seconds a picked snail sits in the palm before it goes in the container.
static func hold_t() -> float:
	return float(tool().get("hold", 0.75))

static func capacity() -> float:
	return float(container().cap)

static func reach() -> float:
	return float(tool().reach)

## How far around the aimed snail the tool gathers others in one go (0 = just the one).
static func sweep_r() -> float:
	return float(tool().get("sweep", 0.0))

static func sweeps() -> bool:
	return sweep_r() > 0.0

# --- models ------------------------------------------------------------------------------------
# Every container model has its bottom centre at the origin and carries metadata:
#   fill (Node3D), fill_lo / fill_hi (heights of the snail layer), fill_r (how wide it spreads),
#   fill_sx (oval stretch), body (Node3D that bulges as it fills, or null).

static func weave_mat(a: Color, b: Color, count: Vector2, rough := 0.85, relief := 0.6) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/weave.gdshader")
	m.set_shader_parameter("col_a", a)
	m.set_shader_parameter("col_b", b)
	m.set_shader_parameter("count", count)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("relief", relief)
	return m

## A surface of revolution through profile points (radius, height); sx/sz stretch it into an oval.
static func lathe(profile: Array, seg: int, sx := 1.0, sz := 1.0, wobble := 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for j in profile.size():
		var pr: Vector2 = profile[j]
		var row: Array = []
		for i in seg + 1:
			var a := TAU * float(i) / seg
			var r := pr.x * (1.0 + wobble * sin(a * 3.0 + pr.y * 9.0))
			row.append(Vector3(cos(a) * r * sx, pr.y, sin(a) * r * sz))
		rows.append(row)
	for j in profile.size() - 1:
		for i in seg:
			var p00: Vector3 = rows[j][i]
			var p01: Vector3 = rows[j][i + 1]
			var p10: Vector3 = rows[j + 1][i]
			var p11: Vector3 = rows[j + 1][i + 1]
			var u0 := float(i) / seg
			var u1 := float(i + 1) / seg
			var v0 := float(j) / (profile.size() - 1)
			var v1 := float(j + 1) / (profile.size() - 1)
			for q in [[p00, u0, v0], [p11, u1, v1], [p10, u0, v1], [p00, u0, v0], [p01, u1, v0], [p11, u1, v1]]:
				st.set_uv(Vector2(q[1], q[2]))
				st.add_vertex(q[0])
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

static func _ring_tube(st: SurfaceTool, r: float, y: float, thick: float, col: Color, sx := 1.0, sz := 1.0, seg := 32) -> void:
	var pts: Array = []
	for i in seg + 1:
		var a := TAU * float(i) / seg
		pts.append(Vector3(cos(a) * r * sx, y, sin(a) * r * sz))
	MeshLib.tube_into(st, pts, thick, thick, col, 6)

static func _fill_node(n: Node3D, lo: float, hi: float, r: float, sx := 1.0, disc := true) -> Node3D:
	var f := Node3D.new()
	f.name = "Fill"
	n.add_child(f)
	if disc:
		# the dark mass of shells below the top layer
		var d := CylinderMesh.new()
		d.top_radius = r * 0.98
		d.bottom_radius = r * 0.9
		d.height = 0.02
		d.radial_segments = 20
		d.rings = 1
		var dm := MeshLib.mi(d, MeshLib.std(Color(0.18, 0.11, 0.06), 0.45), Vector3(0, -0.006, 0))
		dm.scale = Vector3(sx, 1, 1)
		f.add_child(dm)
	n.set_meta("fill", f)
	n.set_meta("fill_lo", lo)
	n.set_meta("fill_hi", hi)
	n.set_meta("fill_r", r)
	n.set_meta("fill_sx", sx)
	return f

static func container_model(tier: int) -> Node3D:
	match CONTAINERS[clampi(tier, 0, CONTAINERS.size() - 1)].id:
		"zomanc":
			return _enamel_bucket()
		"kosar":
			return _basket()
		"zsak":
			return _sack()
		"puttony":
			return _back_basket()
		"kocsi":
			return _cart()
	var b := MeshLib.bucket(Color(0.86, 0.42, 0.12))
	_fill_node(b, 0.03, 0.23, 0.11)
	b.set_meta("grip", 0.415)
	return b

static func _enamel_bucket() -> Node3D:
	var n := Node3D.new()
	var enamel := MeshLib.std(Color(0.93, 0.92, 0.86), 0.22).duplicate() as StandardMaterial3D
	enamel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var c := CylinderMesh.new()
	c.top_radius = 0.15
	c.bottom_radius = 0.125
	c.height = 0.27
	c.radial_segments = 28
	c.rings = 1
	c.cap_top = false
	n.add_child(MeshLib.mi(c, enamel, Vector3(0, 0.135, 0)))
	var blue := Color(0.13, 0.27, 0.58)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ring_tube(st, 0.151, 0.27, 0.008, blue)
	_ring_tube(st, 0.127, 0.012, 0.007, blue)
	# chips knocked out of the enamel, showing the black iron
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 7:
		var a := rng.randf() * TAU
		var y := rng.randf_range(0.04, 0.25)
		var r := 0.125 + 0.025 * y / 0.27 + 0.002
		MeshLib.ellipsoid_into(st, Vector3(cos(a) * r, y, sin(a) * r), Vector3(0.011, 0.008, 0.011) * rng.randf_range(0.6, 1.3),
			Color(0.08, 0.08, 0.09), 8, Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, 0.0))
	# wire handle with a wooden grip
	var pts: Array = []
	for k in 17:
		var a := PI * float(k) / 16.0
		pts.append(Vector3(cos(a) * 0.155, 0.26 + sin(a) * 0.18, 0))
	MeshLib.tube_into(st, pts, 0.0035, 0.0035, Color(0.55, 0.57, 0.6), 6)
	n.add_child(MeshLib.mi(st.commit(), MeshLib.vc(0.35, 0.3)))
	n.add_child(MeshLib.cyl(0.012, 0.012, 0.09, MeshLib.std(Color(0.55, 0.36, 0.2), 0.7), Vector3(0, 0.44, 0), Vector3(0, 0, PI / 2), 10))
	_fill_node(n, 0.03, 0.245, 0.12)
	n.set_meta("grip", 0.44)
	return n

static func _basket() -> Node3D:
	var n := Node3D.new()
	var mat := weave_mat(Color(0.72, 0.55, 0.3), Color(0.36, 0.24, 0.12), Vector2(56, 9))
	var prof := [Vector2(0.14, 0.0), Vector2(0.155, 0.03), Vector2(0.18, 0.1), Vector2(0.195, 0.17), Vector2(0.2, 0.2)]
	n.add_child(MeshLib.mi(lathe(prof, 32, 1.3, 1.0), mat))
	var bottom := CylinderMesh.new()
	bottom.top_radius = 0.14
	bottom.bottom_radius = 0.14
	bottom.height = 0.012
	bottom.radial_segments = 24
	var b := MeshLib.mi(bottom, mat, Vector3(0, 0.006, 0))
	b.scale = Vector3(1.3, 1, 1)
	n.add_child(b)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cane := Color(0.62, 0.45, 0.24)
	_ring_tube(st, 0.2, 0.2, 0.012, cane, 1.3, 1.0)
	# the arched handle, two canes twisted round each other
	for strand in 2:
		var pts: Array = []
		for k in 25:
			var t := float(k) / 24.0
			var a := PI * t
			var tw := TAU * 3.0 * t + PI * strand
			pts.append(Vector3(cos(a) * 0.255 + cos(tw) * 0.006, 0.2 + sin(a) * 0.22, sin(tw) * 0.006))
		MeshLib.tube_into(st, pts, 0.008, 0.008, cane.darkened(0.08 * strand), 6)
	n.add_child(MeshLib.mi(st.commit(), MeshLib.vc(0.8)))
	_fill_node(n, 0.03, 0.18, 0.13, 1.3)
	n.set_meta("grip", 0.415)
	return n

static func _sack() -> Node3D:
	var n := Node3D.new()
	var mat := weave_mat(Color(0.66, 0.52, 0.32), Color(0.42, 0.31, 0.18), Vector2(110, 44), 0.95, 0.35)
	var body := Node3D.new()
	body.name = "Body"
	n.add_child(body)
	var prof := [Vector2(0.02, 0.0), Vector2(0.13, 0.012), Vector2(0.175, 0.06), Vector2(0.19, 0.16), Vector2(0.18, 0.26),
		Vector2(0.15, 0.33), Vector2(0.135, 0.37)]
	body.add_child(MeshLib.mi(lathe(prof, 28, 1.0, 0.85, 0.04), mat))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ring_tube(st, 0.138, 0.37, 0.016, Color(0.6, 0.47, 0.29), 1.0, 0.85, 24)
	# a rope tied round the neck
	_ring_tube(st, 0.142, 0.335, 0.007, Color(0.78, 0.7, 0.52), 1.0, 0.85, 24)
	MeshLib.tube_into(st, [Vector3(0.14, 0.335, 0), Vector3(0.17, 0.3, 0.02), Vector3(0.18, 0.24, 0.03)], 0.006, 0.005, Color(0.78, 0.7, 0.52), 6)
	body.add_child(MeshLib.mi(st.commit(), MeshLib.vc(0.9)))
	_fill_node(n, 0.26, 0.36, 0.1)
	n.set_meta("body", body)
	n.set_meta("grip", 0.36)
	return n

static func _back_basket() -> Node3D:
	var n := Node3D.new()
	var mat := weave_mat(Color(0.7, 0.53, 0.29), Color(0.34, 0.22, 0.11), Vector2(64, 18))
	var prof := [Vector2(0.1, 0.0), Vector2(0.12, 0.05), Vector2(0.165, 0.28), Vector2(0.205, 0.5), Vector2(0.215, 0.56)]
	n.add_child(MeshLib.mi(lathe(prof, 32, 1.0, 0.78), mat))
	var bottom := CylinderMesh.new()
	bottom.top_radius = 0.1
	bottom.bottom_radius = 0.1
	bottom.height = 0.012
	var b := MeshLib.mi(bottom, mat, Vector3(0, 0.006, 0))
	b.scale = Vector3(1, 1, 0.78)
	n.add_child(b)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ring_tube(st, 0.215, 0.56, 0.014, Color(0.6, 0.43, 0.22), 1.0, 0.78)
	_ring_tube(st, 0.17, 0.3, 0.009, Color(0.5, 0.35, 0.17), 1.0, 0.78)
	n.add_child(MeshLib.mi(st.commit(), MeshLib.vc(0.7)))
	_fill_node(n, 0.2, 0.53, 0.15)
	n.get_meta("fill").scale = Vector3(1, 1, 0.78)
	return n

## The handcart: a green wooden box on two spoked wheels with a long pull handle.
## Its origin sits under the axle; the handle pivot is at the front and points -Z.
static func _cart() -> Node3D:
	var n := Node3D.new()
	var wood := MeshLib.std(Color(0.27, 0.46, 0.3), 0.7)
	var trim := MeshLib.std(Color(0.2, 0.33, 0.22), 0.7)
	var bed := Node3D.new()
	bed.name = "Bed"
	n.add_child(bed)
	var y0 := 0.3
	var L := 0.74
	var W := 0.48
	var H := 0.24
	bed.add_child(MeshLib.box(Vector3(W, 0.025, L), wood, Vector3(0, y0, 0)))
	for sx in [-1.0, 1.0]:
		bed.add_child(MeshLib.box(Vector3(0.025, H, L), wood, Vector3(sx * W * 0.5, y0 + H * 0.5, 0)))
		bed.add_child(MeshLib.box(Vector3(0.035, 0.03, L + 0.02), trim, Vector3(sx * W * 0.5, y0 + H, 0)))
	for sz in [-1.0, 1.0]:
		bed.add_child(MeshLib.box(Vector3(W, H, 0.025), wood, Vector3(0, y0 + H * 0.5, sz * L * 0.5)))
		bed.add_child(MeshLib.box(Vector3(W + 0.02, 0.03, 0.035), trim, Vector3(0, y0 + H, sz * L * 0.5)))
	# legs at the front so it stands level when let go
	for sx in [-1.0, 1.0]:
		bed.add_child(MeshLib.box(Vector3(0.03, y0, 0.03), trim, Vector3(sx * (W * 0.5 - 0.03), y0 * 0.5, -L * 0.5 + 0.04)))
	# wheels
	var wheels: Array = []
	var red := MeshLib.std(Color(0.72, 0.16, 0.1), 0.5)
	var rubber := MeshLib.std(Color(0.08, 0.08, 0.08), 0.85)
	for sx in [-1.0, 1.0]:
		var wh := Node3D.new()
		wh.position = Vector3(sx * (W * 0.5 + 0.06), 0.18, 0.12)
		bed.add_child(wh)
		var tire := TorusMesh.new()
		tire.inner_radius = 0.15
		tire.outer_radius = 0.18
		tire.rings = 28
		tire.ring_segments = 8
		wh.add_child(MeshLib.mi(tire, rubber, Vector3.ZERO, Vector3(0, 0, PI / 2)))
		for k in 6:
			var a := TAU * k / 6.0
			wh.add_child(MeshLib.box(Vector3(0.014, 0.3, 0.014), red, Vector3.ZERO, Vector3(a, 0, 0)))
		wh.add_child(MeshLib.cyl(0.035, 0.035, 0.05, red, Vector3.ZERO, Vector3(0, 0, PI / 2), 12))
		wheels.append(wh)
	bed.add_child(MeshLib.cyl(0.012, 0.012, W + 0.14, MeshLib.std(Color(0.3, 0.3, 0.32), 0.4, 0.6), Vector3(0, 0.18, 0.12), Vector3(0, 0, PI / 2), 8))
	# pull handle: two bars meeting in a T grip
	var handle := Node3D.new()
	handle.name = "Handle"
	handle.position = Vector3(0, y0 + 0.05, -L * 0.5)
	bed.add_child(handle)
	var hl := 0.95
	handle.add_child(MeshLib.cyl(0.014, 0.014, hl, trim, Vector3(0, 0, -hl * 0.5), Vector3(PI / 2, 0, 0), 8))
	handle.add_child(MeshLib.cyl(0.018, 0.018, 0.22, MeshLib.std(Color(0.12, 0.12, 0.12), 0.7), Vector3(0, 0, -hl), Vector3(0, 0, PI / 2), 10))
	n.set_meta("handle", handle)
	n.set_meta("handle_len", hl)
	n.set_meta("wheels", wheels)
	var f := _fill_node(n, y0 + 0.03, y0 + H - 0.02, 0.2, 1.5, false)
	# a heap of shells under the top layer
	var heap := MeshLib.box(Vector3(W - 0.05, 0.02, L - 0.05), MeshLib.std(Color(0.22, 0.14, 0.08), 0.5), Vector3(0, -0.012, 0))
	f.add_child(heap)
	return n

## Snail shells to show in a container (every container keeps its own handful).
static func add_shells(n: Node3D, count: int, seed_v: int) -> Array:
	var f: Node3D = n.get_meta("fill")
	var r: float = n.get_meta("fill_r")
	var sx: float = n.get_meta("fill_sx")
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i in count:
		var m := Snail.make_model(rng.randf_range(28, 40), Snail.Species.ROMAN, rng.randf() * 50.0)
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		m.position = Vector3(cos(a) * d * sx, 0.012, sin(a) * d)
		m.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
		var body := m.get_node("Body") as GeometryInstance3D
		body.set_instance_shader_parameter("retract", 1.0)
		body.set_instance_shader_parameter("crawl", 0.0)
		f.add_child(m)
		out.append(m)
	return out

## Shows how full a container is (k = 0..1, shown = how many shells to show).
static func set_fill(n: Node3D, k: float, shown: int, shells: Array) -> void:
	var f: Node3D = n.get_meta("fill")
	var lo: float = n.get_meta("fill_lo")
	var hi: float = n.get_meta("fill_hi")
	f.visible = shown > 0
	f.position.y = lerpf(lo, hi, clampf(k, 0.0, 1.0))
	for i in shells.size():
		(shells[i] as Node3D).visible = i < shown
	var body = n.get_meta("body") if n.has_meta("body") else null
	if body is Node3D:
		var b := 0.72 + 0.3 * clampf(k, 0.0, 1.0)
		(body as Node3D).scale = Vector3(b, 0.86 + 0.14 * clampf(k, 0.0, 1.0), b)

# --- tools ---------------------------------------------------------------------------------------
# Tool models hold the grip at the origin and reach out along -Z; meta "tip" is the working end.

static func tool_model(tier: int) -> Node3D:
	var n := Node3D.new()
	var id: String = TOOLS[clampi(tier, 0, TOOLS.size() - 1)].id
	var steel := Color(0.7, 0.72, 0.75)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		"csipesz":
			# long steel picking tongs with red grips, sprung at the back
			for sx in [-1.0, 1.0]:
				var pts := [Vector3(sx * 0.008, 0, 0.05), Vector3(sx * 0.02, 0, -0.08), Vector3(sx * 0.016, -0.004, -0.3),
					Vector3(sx * 0.007, -0.012, -0.44), Vector3(sx * 0.006, -0.03, -0.47)]
				MeshLib.tube_into(st, pts, 0.0045, 0.0035, steel, 6)
				MeshLib.tube_into(st, [Vector3(sx * 0.016, 0, 0.02), Vector3(sx * 0.021, 0, -0.1)], 0.009, 0.009, Color(0.75, 0.14, 0.1), 8)
			var loop: Array = []
			for k in 13:
				var a := PI * float(k) / 12.0
				loop.append(Vector3(cos(a) * 0.009, 0, 0.05 + sin(a) * 0.016))
			MeshLib.tube_into(st, loop, 0.0035, 0.0035, steel, 6)
			n.set_meta("tip", Vector3(0, -0.03, -0.47))
		"kanal":
			# a wooden handle with a small wire scoop
			_shaft(n, 0.075, -0.62, 0.0135, 0.011, Color(0.62, 0.44, 0.25))
			MeshLib.tube_into(st, [Vector3(0, -0.01, -0.6), Vector3(0, -0.012, -0.68)], 0.012, 0.01, steel, 10)
			var c := Vector3(0, -0.02, -0.74)
			_flat_ring(st, c, 0.052, 0.004, steel)
			for k in 6:
				var a := TAU * k / 6.0
				var pts: Array = []
				for j in 7:
					var t := float(j) / 6.0
					var r := 0.052 * cos(t * PI * 0.5)
					pts.append(c + Vector3(cos(a) * r, -0.045 * sin(t * PI * 0.5), sin(a) * r))
				MeshLib.tube_into(st, pts, 0.0022, 0.0022, steel, 5)
			n.set_meta("tip", c)
		"gereblye":
			# a small rake whose tines stand 30 mm apart: keepers stay in, small ones fall through
			_shaft(n, 0.085, -0.78, 0.0145, 0.012, Color(0.6, 0.42, 0.24))
			var hc := Vector3(0, -0.012, -0.82)
			MeshLib.tube_into(st, [hc + Vector3(-0.17, 0, 0), hc + Vector3(0.17, 0, 0)], 0.011, 0.011, Color(0.25, 0.35, 0.28), 8)
			MeshLib.tube_into(st, [Vector3(0, -0.01, -0.76), hc + Vector3(-0.08, 0, 0)], 0.006, 0.006, steel, 6)
			MeshLib.tube_into(st, [Vector3(0, -0.01, -0.76), hc + Vector3(0.08, 0, 0)], 0.006, 0.006, steel, 6)
			for k in 11:
				var x := -0.15 + 0.03 * k
				MeshLib.tube_into(st, [hc + Vector3(x, 0, 0), hc + Vector3(x, -0.05, -0.04), hc + Vector3(x, -0.1, -0.02),
					hc + Vector3(x, -0.115, 0.015)], 0.0035, 0.0028, steel, 5)
			n.set_meta("tip", hc + Vector3(0, -0.1, 0))
		_:
			n.set_meta("tip", Vector3.ZERO)
			return n
	n.add_child(MeshLib.mi(st.commit(), MeshLib.vc(0.4, 0.25)))
	return n

## A turned wooden handle from z0 (the butt, rounded and dipped in red paint) to z1.
static func _shaft(n: Node3D, z0: float, z1: float, r0: float, r1: float, col: Color) -> void:
	var wood := MeshLib.tex("wood_fine", col, 5.0, 0.9)
	var a := Vector3(0, 0, z0)
	var b := Vector3(0, -0.01, z1)
	var rot := Vector3(-PI / 2 - atan2(0.01, z0 - z1), 0, 0)
	n.add_child(MeshLib.cyl(r1, r0, a.distance_to(b), wood, (a + b) * 0.5, rot, 14))
	var red := MeshLib.std(Color(0.43, 0.1, 0.07), 0.5)
	n.add_child(MeshLib.cyl(r0 * 1.03, r0 * 1.03, 0.035, red, a - Vector3(0, 0, 0.016), rot, 14))
	var end := MeshLib.sphere(r0 * 1.03, red, a, 14)
	end.scale = Vector3(1, 1, 0.7)
	n.add_child(end)

static func _flat_ring(st: SurfaceTool, c: Vector3, r: float, thick: float, col: Color) -> void:
	var pts: Array = []
	for i in 33:
		var a := TAU * float(i) / 32.0
		pts.append(c + Vector3(cos(a) * r, 0, sin(a) * r))
	MeshLib.tube_into(st, pts, thick, thick, col, 6)

static func no_shadows(n: Node3D, layer := 0) -> void:
	for c in n.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if layer > 0:
			(c as GeometryInstance3D).layers = layer
