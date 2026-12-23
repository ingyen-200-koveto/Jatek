class_name GoldTrail
extends Node3D
## The track of the golden snail: a thin shining film on the ground, and sparks on the grass over it.
## Beside every torn page there is an old, dried-up one: it still comes to those places. On the night of
## the festival a fresh one leads to the snail itself.

const WIDE := 0.055
const STEP := 0.09
static var _quad: QuadMesh

## Lays it through these places (x, z), the last one being where the snail got to. fresh: 0 old and dry, 1 new.
func lay(w: World, pts: PackedVector2Array, fresh: float, seed_ := 1, on := NAN) -> void:
	for c in get_children():
		c.queue_free()
	if pts.size() < 2:
		return
	var curve := Curve3D.new()
	curve.bake_interval = STEP
	for i in pts.size():
		var a := pts[maxi(0, i - 1)]
		var b := pts[mini(pts.size() - 1, i + 1)]
		var h := (b - a) / 6.0
		curve.add_point(Vector3(pts[i].x, 0, pts[i].y), Vector3(-h.x, 0, -h.y), Vector3(h.x, 0, h.y))
	var line := curve.get_baked_points()
	var n := line.size()
	if n < 3:
		return
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var long := 0.0
	for i in n:
		var d := line[mini(n - 1, i + 1)] - line[maxi(0, i - 1)]
		d = d.normalized() if d.length() > 0.0001 else Vector3.RIGHT
		var side := Vector3(-d.z, 0, d.x) * WIDE * 0.5
		if i > 0:
			long += line[i].distance_to(line[i - 1])
		var k := smoothstep(0.0, 6.0, float(i))
		for s: float in [-1.0, 1.0]:
			var p := line[i] + side * s
			p.y = (w.floor_y(p.x, p.z) if is_nan(on) else on) + 0.012
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(long, 0.5 + 0.5 * s))
			st.set_color(Color(k, k, k))
			st.add_vertex(p)
		if i > 0:
			var j := i * 2
			for q: int in [j - 2, j - 1, j, j - 1, j + 1, j]:
				st.add_index(q)
	var film := MeshInstance3D.new()
	film.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/nyom.gdshader")
	m.set_shader_parameter("fresh", fresh)
	film.material_override = m
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.visibility_range_end = 26.0
	add_child(film)
	# the sparks: on the ground and up the blades of grass
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(2, 2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quad
	mm.instance_count = int(long * lerpf(24.0, 60.0, fresh))
	for i in mm.instance_count:
		var p := line[r.randi() % n]
		p += Vector3(r.randfn(0.0, 0.045), 0, r.randfn(0.0, 0.045))
		p.y = (w.floor_y(p.x, p.z) if is_nan(on) else on) + 0.014 + (0.17 * pow(r.randf(), 1.5) if is_nan(on) else 0.0)
		mm.set_instance_transform(i, Transform3D(Basis(), p))
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf_range(0.7, 2.6), 0.012 + 0.024 * pow(r.randf(), 2.0), r.randf() * 0.5))
	var sparks := MultiMeshInstance3D.new()
	sparks.multimesh = mm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/csillog.gdshader")
	sm.set_shader_parameter("power", lerpf(2.2, 4.0, fresh))
	sm.set_shader_parameter("awake", lerpf(0.10, 0.70, fresh))
	sparks.material_override = sm
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.extra_cull_margin = 1.0
	add_child(sparks)
