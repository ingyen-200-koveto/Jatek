class_name ValleyPlaces
extends Node3D
## The new places of the valley's southern half: the old fort on its hill, the watermill's wheel in
## its stream, the old railway with its handcar, the lake with its landing stage and boat (the models are
## tools/blender/videk.py), and the old stone walls one can help each other up to (see World.add_wall).

const VIDEK := Gear.VIDEK
const MEZO := "res://assets/props/mezo.glb"
const RAIL_Y := 0.125                    # the top of the rails over the line the survey gives (the bed)
const GAUGE := 0.76
const STAGE_UP := 0.42                   # the landing stage over the lake
const STAGE_AT := Vector2(-62.9, 88.9)   # where it leaves the shore, and which way it goes
const STAGE_TO := Vector2(-0.46, 0.888)
const STAGE_BACK := 5.0                  # how far it reaches back over the wet bank, and out over the water
const STAGE_OUT := 5.0
const FOOT := [Vector2(-32.6, 121.8), Vector2(-0.355, 0.935), 3, -0.70]     # the plank bridge over the mill stream

## Round the fort's yard, clockwise from the gate: the piece, how long it is, or a gap ("").
const RING := [["var_fal_a", 4.2], ["var_fal_b", 4.2], ["var_fal_c", 3.4], ["", 1.1], ["var_torony", 4.5], ["", 0.7], ["var_fal_b", 4.2], ["var_fal_a", 4.2], ["var_fal_c", 3.4], ["", 3.0],
	["var_palota", 5.2], ["var_fal_a", 4.2], ["", 2.8], ["var_fal_c", 3.4], ["var_fal_b", 4.2], ["var_fal_a", 4.2]]

## Old field walls near the places one picks at: x, z, which way their front looks.
const WALLS := [[-87.1, -1.8, 2.65], [-100.0, -41.1, -2.7], [-18.1, -56.7, 2.05], [-7.5, -44.4, 0.82], [4.4, -94.4, -0.34], [19.3, -10.3, -2.77], [16.5, -1.6, 0.59],
	[-16.7, 71.4, 1.08], [31.8, 53.4, -0.17]]

var t: ValleyThings
var w: WorldValley
var line := PackedVector3Array()         # the middle of the track, on top of its rails
var line_len := 0.0
var station_s := 0.0                     # how far along it the station is, and the quarry's end
var moor := Transform3D()                # where the boat is tied up
var stage_end := Vector3.ZERO            # the end of the landing stage
var bell_wall := -1                      # the fort's low wall on top of which the little bell stands (see World.walls)
var tower_at := Transform3D()            # its blockhouse: the middle of it, the doorway towards +z
var boat: Node3D                         # and what moves on them: rides.gd moves it
var oars: Array = []                     # left and right, as whoever rows sees them
var car: Node3D
var beam: Node3D
var car_sound: AudioStreamPlayer3D
var _rod: Node3D
var _crank: Node3D
var _axles: Array = []
var _wheel: Node3D
var _race: Array[Node] = []            # what there is of water at the mill's wheel, once it runs
var _runs := true
var _t := 0.0

func _init(things: ValleyThings) -> void:
	t = things
	w = things.w
	name = "Places"

func build() -> void:
	_fort()
	_mill()
	_railway()
	_stage()
	_footbridge()
	_boat()
	_handcar()
	for q: Array in WALLS:
		_old_wall(q[0], q[1], q[2])

# --- the old fort ---------------------------------------------------------------------------------------

func _fort() -> void:
	var c: Array = w.J.castle
	var mid := Vector2(c[0], c[1])
	var road: Array = w.J.paths.varut
	var gate := (Vector2(road[-1][0], road[-1][1]) - mid).normalized()
	var a := atan2(gate.x, gate.y)            # the direction seen from above: (sin a, cos a)
	var r := 10.6
	# the gate first, half of it on either side of the road
	var on := func(angle: float, out := 0.0) -> Transform3D:
		# a piece of the ring: its front looks into the yard
		var p := mid + Vector2(sin(angle), cos(angle)) * (r + out)
		return Transform3D(Basis(Vector3.UP, angle + PI), t.at(p.x, p.y, -0.03))
	_gate(on.call(a))
	var pole := mid + Vector2(sin(a + 2.5), cos(a + 2.5)) * 3.4
	var step := func(l: float) -> float: return 2.0 * asin(l * 0.5 / r)
	a -= float(step.call(5.4)) * 0.5
	var used := float(step.call(5.4))
	for q: Array in RING:
		used += float(step.call(q[1]))
	var spare := maxf(0.0, TAU - used) / RING.size()
	for q: Array in RING:
		var d: float = step.call(q[1]) + spare
		a -= d * 0.5
		var xf: Transform3D = on.call(a)
		match String(q[0]):
			"":
				# what has fallen out of the wall lies about
				var h := ValleyThings._hash(a * 7.0)
				var p := xf * Vector3((h - 0.5) * 0.8, 0, 0.5 + h)
				if float(q[1]) > 2.9:
					_cannon(on.call(a, -1.5))
				elif float(q[1]) > 2.0:
					t.put("var_ko_a", VIDEK, t.spot(p.x, p.z, h * TAU, -0.06), 90.0)
					var p2 := xf * Vector3(0.9 - h, 0, -1.3)
					t.put("var_ko_b", VIDEK, t.spot(p2.x, p2.z, h * 3.0, -0.05), 90.0)
			"var_torony":
				_blockhouse(on.call(a, 0.9))
			"var_palota":
				_quarters(xf)
			"var_fal_c":
				var i := _climb_wall(xf)
				if i % 2 == 1 and bell_wall < 0:
					bell_wall = i
			_:
				t.put(q[0], VIDEK, xf)
				t.solid(xf, Vector3(0, 1.9, 0), Vector3(4.2, 4.2, 0.46))
				if q[0] == "var_fal_a":
					Blinds.new().wall(Vector2(-2.0, 0), Vector2(0.80, 0), -0.5, 2.25).wall(Vector2(1.15, 0), Vector2(2.0, 0), -0.5, 1.2).put(t, xf)
				else:                                       # (a loophole at x 0.3)
					Blinds.new().wall(Vector2(-1.65, 0), Vector2(0.15, 0), -0.5, 2.25).wall(Vector2(0.45, 0), Vector2(2.0, 0), -0.5, 2.25).wall(Vector2(0.15, 0), Vector2(0.45, 0), -0.5, 1.15).put(t, xf)
		a -= d * 0.5
	var px := t.spot(pole.x, pole.y, 0.4, -0.03)
	t.put("zaszlorud", VIDEK, px, 220.0)
	t.post(px, Vector3.ZERO, 0.30, 4.0)
	t.flag(px * Vector3(0, 7.50, 0), Vector3.UP, 0.95, 220.0)
	w.shelter(Vector3(c[0], c[3], c[1]), Vector3(0.1, 0.1, 0.1))

func _gate(xf: Transform3D) -> void:
	t.put("var_kapu", VIDEK, xf)
	t.solid(xf, Vector3(1.91, 1.8, 0), Vector3(1.60, 4.0, 0.50))
	t.solid(xf, Vector3(-1.91, 1.8, 0.20), Vector3(1.60, 4.0, 0.90))
	t.solid(xf, Vector3(1.10, 1.3, 0.72), Vector3(0.16, 2.6, 1.10))                    # the leaf that still hangs
	Blinds.new().wall(Vector2(1.15, 0), Vector2(1.80, 0), -0.5, 2.25).wall(Vector2(1.80, 0), Vector2(2.25, 0), -0.5, 1.1).wall(Vector2(-2.6, 0), Vector2(-1.48, 0), -0.5, 1.9) \
		.wall(Vector2(-1.41, 0), Vector2(-1.15, 0), -0.5, 1.9).put(t, xf)          # (there is a crack beside the post)

func _cannon(xf: Transform3D) -> void:
	# it looks out between the logs, over the valley
	var x := t.spot(xf.origin.x, xf.origin.z, xf.basis.get_euler().y + PI + 0.12, -0.02)
	t.put("agyu", VIDEK, x, 90.0)
	t.solid(x, Vector3(0, 0.5, 0.08), Vector3(1.26, 1.1, 0.95))
	t.solid(x, Vector3(0, 0.3, -0.95), Vector3(0.32, 0.6, 1.15))
	t.post(x, Vector3(0.98, 0, -0.42), 0.20, 0.35)

## The low piece: whoever is helped up reaches its top. Its front is level with the ground before it.
func _climb_wall(xf: Transform3D) -> int:
	var foot := xf * Vector3(0, 0, 0.40)
	var x := Transform3D(xf.basis, Vector3(xf.origin.x, w.ground_y(foot.x, foot.z), xf.origin.z))
	t.put("var_fal_c", VIDEK, x)
	t.solid(x, Vector3(0, 0.75, 0), Vector3(3.4, 1.5, 0.80))
	w.add_wall(x * Transform3D(Basis(), Vector3(0, 0, 0.40)))
	return w.walls.size() - 1

func _old_wall(px: float, pz: float, yaw: float) -> void:
	var xf := t.spot(px, pz, yaw)
	_climb_wall(xf)
	var h := ValleyThings._hash(px + pz)
	var p := xf * Vector3(2.5 if h > 0.5 else -2.5, 0, (h - 0.5) * 0.8)
	t.put("var_ko_b", VIDEK, t.spot(p.x, p.z, h * TAU, -0.05), 90.0)

## The blockhouse: squared logs, the upper storey wider than the lower one, the doorway towards the yard.
func _blockhouse(xf: Transform3D) -> void:
	tower_at = xf
	t.put("var_torony", VIDEK, xf)
	t.solid(xf, Vector3(0, 2.0, -1.82), Vector3(4.02, 4.6, 0.36))
	for s: float in [-1.0, 1.0]:
		t.solid(xf, Vector3(s * 1.82, 2.0, 0), Vector3(0.36, 4.6, 4.02))
	t.solid(xf, Vector3(1.24, 2.0, 1.82), Vector3(1.54, 4.6, 0.36))
	t.solid(xf, Vector3(-1.24, 2.0, 1.86), Vector3(1.54, 4.6, 0.46))                 # (its door stands open against it)
	# as high as the gun slits, and again above them
	Blinds.new().wall(Vector2(-1.85, -1.85), Vector2(1.85, -1.85), -0.5, 1.34).wall(Vector2(-1.85, -1.85), Vector2(-1.85, 1.85), -0.5, 1.48).wall(Vector2(1.85, -1.85), Vector2(1.85, 1.85), -0.5, 1.48) \
		.wall(Vector2(-1.85, 1.85), Vector2(-0.50, 1.85), -0.5, 1.34).wall(Vector2(0.50, 1.85), Vector2(1.85, 1.85), -0.5, 1.34) \
		.block(-1.85, 1.85, -1.85, 1.85, 1.94, 2.44).block(-2.17, 2.17, -2.17, 2.17, 2.66, 3.40).put(t, xf)
	w.shelter(xf.origin, Vector3(3.6, 2.6, 3.6), xf.basis.get_euler().y)

## What is left of the officers' house: two walls and the chimney.
func _quarters(xf: Transform3D) -> void:
	t.put("var_palota", VIDEK, xf)
	t.solid(xf, Vector3(0, 1.4, 0), Vector3(5.2, 3.4, 0.78))
	t.solid(xf, Vector3(2.225, 1.4, 1.85), Vector3(0.78, 3.4, 3.1))
	t.solid(xf, Vector3(1.60, 1.4, 1.15), Vector3(0.92, 3.4, 1.38))
	Blinds.new().wall(Vector2(-2.5, 0), Vector2(2.5, 0), -0.5, 0.95).wall(Vector2(-0.78, 0), Vector2(0.26, 0), -0.5, 2.45).wall(Vector2(1.18, 0), Vector2(2.5, 0), -0.5, 2.45) \
		.wall(Vector2(2.22, 0.2), Vector2(2.22, 1.7), -0.5, 1.7).block(1.32, 1.92, 0.72, 1.58, 1.15, 4.6).put(t, xf)

# --- the mill -------------------------------------------------------------------------------------------

func _mill() -> void:
	var xf := t.home("malom")
	_wheel = Node3D.new()
	_wheel.transform = xf * Transform3D(Basis(), Vector3(1.78, -0.12, -4.62))
	add_child(_wheel)
	var m := Gear.part("malom_kerek", Vector3.ZERO, VIDEK)
	_wheel.add_child(m)
	t.put("malom_zsilip", VIDEK, xf)
	t.solid(xf, Vector3(1.78, -0.2, -4.62), Vector3(3.3, 3.4, 1.05))
	t.solid(xf, Vector3(0.02, -0.7, -4.62), Vector3(0.36, 2.9, 3.1))
	# the water off the end of the trough, down on the paddles and into the pool under it
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var way := [Vector2(-0.10, -0.300), Vector2(0.20, -0.318), Vector2(0.34, -0.345), Vector2(0.46, -0.42), Vector2(0.56, -0.56), Vector2(0.63, -0.76), Vector2(0.69, -1.02), Vector2(0.735, -1.32), Vector2(0.77, -1.64)]
	var along := 0.0
	for i in way.size():
		if i > 0:
			along += (way[i] as Vector2).distance_to(way[i - 1])
		var d: Vector2 = (way[mini(i + 1, way.size() - 1)] as Vector2) - way[maxi(i - 1, 0)]
		var hw := 0.37 - 0.02 * i / way.size()
		for s in 7:
			var k := s / 3.0 - 1.0
			st.set_normal(Vector3(-d.y, d.x, 0).normalized())
			st.set_uv(Vector2(k * hw, along))
			st.set_color(Color(clampf(float(i) / (way.size() - 1), 0, 1), 0, 0))
			st.add_vertex(Vector3(way[i].x, way[i].y - 0.015 * k * k, -4.62 + k * hw))
		if i > 0:
			for s in 6:
				var a := (i - 1) * 7 + s
				for n in [a, a + 7, a + 1, a + 1, a + 7, a + 8]:
					st.add_index(n)
	var fall := ShaderMaterial.new()
	fall.shader = load("res://shaders/zuhatag.gdshader")
	var mi := MeshLib.mi(st.commit(), fall, Vector3.ZERO, Vector3.ZERO, false)
	mi.transform = xf
	t.far(mi, 90.0)
	add_child(mi)
	_race = [mi, _spray(xf * Vector3(0.80, -1.58, -4.62))]
	var snd := AudioStreamPlayer3D.new()
	snd.stream = load("res://assets/sounds/csorgo_loop.wav")
	snd.volume_db = 2.0
	snd.pitch_scale = 0.62
	snd.unit_size = 5.0
	snd.max_distance = 38.0
	snd.position = xf * Vector3(0.8, -0.8, -4.62)
	snd.ready.connect(func():
		if _runs:
			Game.swell(snd))
	add_child(snd)
	_race.append(snd)
	_run(Village.has("malom"))

## The sluice is open and the wheel goes round; before it has been mended it stands there dry.
func _run(on: bool) -> void:
	_runs = on
	for n in _race:
		if n is AudioStreamPlayer3D:
			if not on:
				(n as AudioStreamPlayer3D).stop()
			elif (n as Node).is_inside_tree() and not (n as AudioStreamPlayer3D).playing:
				Game.swell(n)
		else:
			(n as Node3D).visible = on

func _spray(at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 46
	p.lifetime = 0.75
	p.position = at
	p.visibility_aabb = AABB(Vector3(-1.2, -0.6, -1.2), Vector3(2.4, 2.0, 2.4))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.12, 0.02, 0.32)
	m.direction = Vector3(0, 1, 0)
	m.spread = 34.0
	m.initial_velocity_min = 0.7
	m.initial_velocity_max = 1.7
	m.gravity = Vector3(0, -6.0, 0)
	m.scale_min = 0.5
	m.scale_max = 1.3
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.90, 0.95, 0.34)
	mat.albedo_texture = _dot()
	mat.roughness = 1.0
	q.material = mat
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 45.0
	add_child(p)
	return p

static func _dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var d := GradientTexture2D.new()
	d.gradient = g
	d.fill = GradientTexture2D.FILL_RADIAL
	d.fill_from = Vector2(0.5, 0.5)
	d.fill_to = Vector2(1.0, 0.5)
	d.width = 32
	d.height = 32
	return d

# --- the railway ----------------------------------------------------------------------------------------

func _railway() -> void:
	for q: Array in w.J.rail:
		line.append(Vector3(q[0], float(q[1]) + RAIL_Y, q[2]))
	line_len = 0.0
	for i in line.size() - 1:
		line_len += line[i].distance_to(line[i + 1])
	# the rails: the outline of one, swept along both sides in lengths of 32 m
	var form := [Vector2(-0.040, -0.100), Vector2(-0.040, -0.088), Vector2(-0.009, -0.078), Vector2(-0.009, -0.034), Vector2(-0.021, -0.026), Vector2(-0.021, -0.004), Vector2(-0.016, 0.0),
		Vector2(0.016, 0.0), Vector2(0.021, -0.004), Vector2(0.021, -0.026), Vector2(0.009, -0.034), Vector2(0.009, -0.078), Vector2(0.040, -0.088), Vector2(0.040, -0.100)]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sin.gdshader")
	var chunk := 64
	for c in range(0, line.size() - 1, chunk):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := mini(chunk, line.size() - 1 - c)
		var mid := line[c + n / 2]
		var base := 0
		for side: float in [-1.0, 1.0]:
			for i in n + 1:
				var k := c + i
				var d := (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
				var r := d.cross(Vector3.UP).normalized()
				var up := r.cross(d)
				for j in form.size():
					var f: Vector2 = form[j]
					var a: Vector2 = form[(j + 1) % form.size()] - form[j - 1]
					var nrm := (r * -a.y + up * a.x).normalized()
					if nrm.dot(r * f.x + up * (f.y + 0.05)) < 0.0:
						nrm = -nrm
					st.set_normal(nrm)
					st.set_uv(Vector2(1.0 if j in [6, 7] else 0.0, k * 0.5))
					st.add_vertex(line[k] - mid + r * (side * (GAUGE * 0.5 + 0.022) + f.x) + up * f.y)
			for i in n:
				for j in form.size() - 1:
					var a := base + i * form.size() + j
					var b := a + form.size()
					for q in [a, a + 1, b, a + 1, b + 1, b]:
						st.add_index(q)
			base += (n + 1) * form.size()
		var mi := MeshLib.mi(MeshLib.agree_winding(st.commit()), mat, mid, Vector3.ZERO, false)
		t.far(mi, 130.0)
		add_child(mi)
	# the sleepers
	var xfs: Array = []
	var s := 0.35
	while s < line_len - 0.2:
		var x := along(s)
		var h := ValleyThings._hash(s * 3.1)
		x.origin += x.basis.y * -0.100
		x.basis = x.basis * Basis(Vector3.UP, (h - 0.5) * 0.05)
		xfs.append(x)
		s += 0.62
	t.many(t.shape_of("talpfa", VIDEK), xfs, 95.0)
	# buffers at both ends, planks where the road crosses, the platform at the station
	for e: float in [0.0, 1.0]:
		var x := along(0.6 if e == 0.0 else line_len - 0.6)
		x.origin += x.basis.y * -0.10
		if e == 0.0:
			x.basis = x.basis * Basis(Vector3.UP, PI)
		# (the rails come to it from its -z)
		x.basis = x.basis * Basis(Vector3.UP, PI)
		t.put("utkozo", VIDEK, x, 130.0)
		t.solid(x, Vector3(0, 0.6, 0.35), Vector3(1.5, 1.3, 1.0))
	var cr: Array = w.J.places.sorompo
	var cs := nearest(Vector3(cr[0], 0, cr[1]))
	var cx := along(cs)
	cx.origin += cx.basis.y * -0.105
	t.put("atjaro", VIDEK, cx, 90.0)
	w.deck(cx, Vector2.ZERO, Vector2(1.02, 1.6), 0.115, true)
	var st_ := t.home("allomas")
	t.put("peron", VIDEK, st_ * Transform3D(Basis(), Vector3(0, 0.012, 2.7)), 110.0)
	station_s = nearest(st_ * Vector3(0, 0, 6.3))

## The track `s` metres along: on top of the rails, -z the way it goes on.
func along(s: float) -> Transform3D:
	var k := clampf(s / line_len, 0.0, 1.0) * (line.size() - 1)
	var i := mini(int(k), line.size() - 2)
	var a := line[maxi(i - 1, 0)]
	var b := line[i]
	var c := line[i + 1]
	var d := line[mini(i + 2, line.size() - 1)]
	var f := k - i
	var dir := ((c - a).normalized()).lerp((d - b).normalized(), f).normalized()
	var r := dir.cross(Vector3.UP).normalized()
	return Transform3D(Basis(r, r.cross(dir), -dir), b.lerp(c, f))

func nearest(p: Vector3) -> float:
	var best := 0
	for i in line.size():
		if Vector2(line[i].x - p.x, line[i].z - p.z).length_squared() < Vector2(line[best].x - p.x, line[best].z - p.z).length_squared():
			best = i
	return line_len * best / (line.size() - 1)

# --- the lake -------------------------------------------------------------------------------------------

## The way out onto the lake: 2 m lengths of the same boards as in the marsh.
func _boards(from: Vector2, dir: Vector2, n: int, top: float) -> Transform3D:
	var lots := [[], [], []]
	var legs: Array = []
	for i in n:
		var p := from + dir * (i * 2.0 + 1.0)
		var h := ValleyThings._hash(i * 5.3 + from.x)
		var xf := Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)), Vector3(p.x, top + (0.004 if i % 2 else -0.004), p.y))
		legs.append(xf * Transform3D(Basis(), Vector3(0, -0.02, 1.0)))
		if i == 0:
			legs.append(xf * Transform3D(Basis(), Vector3(0, -0.02, -0.92)))
		xf.basis = xf.basis * Basis(Vector3.BACK, (h - 0.5) * 0.03) * Basis(Vector3.UP, PI if i % 3 == 1 else 0.0)
		lots[int(h * 2.99)].append(xf)
	for k in 3:
		if not lots[k].is_empty():
			t.many(t.shape_of("pallo_" + "abc"[k], MEZO), lots[k], 110.0, true)
	t.many(t.shape_of("pallo_cov", MEZO), legs, 90.0)
	var mid := from + dir * n
	var all := Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)), Vector3(mid.x, top, mid.y))
	w.deck(all, Vector2.ZERO, Vector2(WorldValley.WALK_HW, n), 0.0, true)
	return all

func _stage() -> void:
	var top := float(w.J.lake.y) + STAGE_UP
	var n := int((STAGE_BACK + STAGE_OUT) / 2.0)
	var from := STAGE_AT - STAGE_TO * STAGE_BACK
	_boards(from, STAGE_TO, n, top)
	var e := STAGE_AT + STAGE_TO * (n * 2.0 - STAGE_BACK)
	stage_end = Vector3(e.x, top, e.y)
	var side := Vector2(-STAGE_TO.y, STAGE_TO.x)
	var m := e - STAGE_TO * 1.9 + side * 1.32
	moor = Transform3D(Basis(Vector3.UP, atan2(-STAGE_TO.x, -STAGE_TO.y)), Vector3(m.x, w.J.lake.y, m.y))
	# one stays on it: the water is deep on both sides
	var mid := STAGE_AT + STAGE_TO * (STAGE_OUT * 0.5)
	for s: float in [-1.0, 1.0]:
		var p := mid + side * s * (WorldValley.WALK_HW + 0.20)
		MeshLib.static_box(self, Vector3(0.1, 5.0, STAGE_OUT + 0.4), Vector3(p.x, top, p.y), atan2(STAGE_TO.x, STAGE_TO.y))
	var q := e + STAGE_TO * 0.10
	MeshLib.static_box(self, Vector3(1.8, 5.0, 0.1), Vector3(q.x, top, q.y), atan2(STAGE_TO.x, STAGE_TO.y))

## Is the shore open here (the landing stage goes through)?
static func through(p: Vector2) -> bool:
	var q := p - STAGE_AT
	return absf(q.x * STAGE_TO.y - q.y * STAGE_TO.x) < 0.9 and absf(q.dot(STAGE_TO)) < 3.0

# --- the boat and the handcar ---------------------------------------------------------------------------

func _boat() -> void:
	boat = Node3D.new()
	boat.name = "Boat"
	boat.transform = moor
	add_child(boat)
	var m := Gear.part("csonak", Vector3.ZERO, VIDEK)
	t.far(m, 130.0)
	boat.add_child(m)
	WorldValley.afloat(w.lake, moor, float(w.J.lake.y), "csonak")
	for i in 2:
		var o := Gear.part("evezo", Vector3.ZERO, VIDEK)
		t.far(o, 90.0)
		boat.add_child(o)
		oars.append(o)
		set_oar(i, 0.0, 0.285)

## An oar in its rowlock: `swing` with the blade towards the stern, `dip` with the blade down (rad).
func set_oar(i: int, swing: float, dip: float) -> void:
	var o := -1.0 if i == 0 else 1.0
	var u := Vector3(o * cos(swing) * cos(dip), -sin(dip), sin(swing) * cos(dip))
	var y := (Vector3.UP - u * u.y).normalized()
	(oars[i] as Node3D).transform = Transform3D(Basis(u, y, u.cross(y)), Vector3(o * 0.578, 0.42, -0.30))

func _handcar() -> void:
	car = Node3D.new()
	car.name = "Handcar"
	add_child(car)
	var add := func(part: String, to: Node3D, at_: Vector3, end := 90.0) -> MeshInstance3D:
		var m := Gear.part(part, at_, VIDEK)
		t.far(m, end)
		to.add_child(m)
		return m
	add.call("hajtany", car, Vector3.ZERO, 140.0)
	beam = Node3D.new()
	beam.position = Vector3(0, 1.12, 0)
	car.add_child(beam)
	add.call("hajtany_kar", beam, Vector3.ZERO, 140.0)
	_rod = add.call("hajtany_rud", car, Vector3.ZERO)
	_crank = add.call("hajtany_fogas", car, Vector3(0, 0.30, 0.26))
	for z: float in [-0.62, 0.62]:
		_axles.append(add.call("hajtany_kerek", car, Vector3(0, 0.19, z)))
	var l := OmniLight3D.new()
	l.position = Vector3(-0.55, 0.88, 0.05)
	l.light_color = ValleyThings.LAMP
	l.light_energy = 0.55
	l.omni_range = 4.2
	l.omni_attenuation = 1.3
	l.distance_fade_enabled = true
	l.distance_fade_begin = 32.0
	l.distance_fade_length = 6.0
	car.add_child(l)
	car_sound = AudioStreamPlayer3D.new()
	car_sound.stream = load("res://assets/sounds/cart_loop.wav")
	car_sound.unit_size = 4.0
	car_sound.max_distance = 45.0
	car.add_child(car_sound)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.10, 1.0, 2.3)
	cs.shape = box
	cs.position = Vector3(0, 0.45, 0)
	body.add_child(cs)
	car.add_child(body)
	set_car(station_s, 0.0, 1)

## The handcar `s` metres along the track, its crank turned by `phase` (half a turn is one push).
func set_car(s: float, phase: float, _way: int) -> void:
	car.transform = along(s)
	var up := cos(phase)
	beam.rotation.x = -up * Rides.ROCK
	_crank.rotation.x = phase + PI
	_rod.position = Vector3(0, 1.12, 0) + Vector3(0, sin(up * Rides.ROCK) * 0.26, cos(up * Rides.ROCK) * 0.26)
	var pin := Vector3(0, 0.30, 0.26) + Vector3(0, cos(phase), sin(phase)) * 0.093
	var d := (_rod.position - pin).normalized()
	_rod.rotation.x = atan2(d.z, d.y)
	for a: Node3D in _axles:
		a.rotation.x = -s / 0.19

func _footbridge() -> void:
	var c: Vector2 = FOOT[0]
	var d: Vector2 = FOOT[1]
	_boards(c - d * float(FOOT[2]), d, FOOT[2], FOOT[3])

func _process(dt: float) -> void:
	_t += dt
	if _wheel and _runs != Village.has("malom"):
		_run(not _runs)
	if _wheel and _runs:
		# wheels like this one turn seven times a minute, and not quite evenly
		_wheel.rotate_object_local(Vector3.BACK, dt * (0.74 + 0.05 * sin(_t * 1.7)))
