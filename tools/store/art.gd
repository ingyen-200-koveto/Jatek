extends Node3D
## The store's key art: the title as big letters in the wet grass of the real valley, snails crawling
## all over it, the pickers leaning over from behind to get them, and a deer making off with a bucket.
##   ... -s tools/store/boot.gd -- --stage=res://tools/store/art.gd --pic=wide --title=DIR/cim_hu --out=x.png
## Everything stands in a small space of its own: x to the right, y up, z towards the lens.

const Pose := preload("res://tools/store/pose.gd")
const Title := preload("res://tools/store/title3d.gd")

const LOOKS := {
	"piros": {"skin": "e8b894", "top": "pulcsi", "top_color": "2f6f8f", "hat": "sapka", "hat_color": "c53a2f", "hair": "oldalt", "hair_color": "6b4424", "eyes": "eber", "mouth": "vigyor", "nose": "gomb"},
	"sarga": {"skin": "8d5a3b", "top": "esokabat", "top_color": "f2c230", "hat": "trucker", "hat_color": "e2672b", "hair": "copf", "hair_color": "1d1612", "eyes": "eber", "mouth": "vigyor", "brows": "vekony"},
	"bajusz": {"skin": "d49a73", "top": "ing", "top_color": "4d7a32", "bottom": "kertesz", "bottom_color": "3d6fb6", "hat": "cowboy", "hat_color": "b08a5a", "hair": "kopasz", "hair_color": "8c8c88", "fh": "bajusz", "eyes": "eber", "mouth": "vigyor"},
	"szemuveg": {"skin": "e6b48e", "top": "esokabat", "top_color": "d9542b", "hat": "eso", "hat_color": "f2c230", "hair": "konty", "hair_color": "b9442a", "acc": "szemuveg", "nose": "hosszu", "eyes": "eber", "mouth": "o", "brows": "vekony"},
	"kalap": {"skin": "b97a52", "top": "pulcsi", "top_color": "8e2f4f", "bottom": "rovid", "bottom_color": "b08a5a", "hat": "kalap", "hat_color": "e0bd6c", "hair": "gondor", "hair_color": "3b2618", "nose": "gomb", "eyes": "eber", "mouth": "vigyor", "brows": "vekony", "feet": "gumicsizma", "feet_color": "2f8f8a"},
}

var args := {}
var w: World
var cam: Camera3D
var at := Vector3(-30, 0, -6)          # the picture's place in the valley and the way the lens looks
var yaw := 0.0
var frame := 0
var settle := 8
var draw := 6
var people := {}
var sky := {}                          # the title's outline from above (cim_szin.py)
var tk := 0.30                         # the title's size and how high its baseline is
var tl := 0.15
var animals: Array = []
var birds: Array = []                  # and what else the moon lights from behind
var furs: Array = []
var crawlers: Array = []               # [snail, how far it gets in a second]
var _from := Vector3.ZERO              # the lens, for a shot
var _to := Vector3.ZERO

func arg(k: String, d: Variant) -> Variant:
	if not args.has(k):
		return d
	return float(args[k]) if d is float else (int(args[k]) if d is int else String(args[k]))

func vec(k: String, d: Vector3) -> Vector3:
	if not args.has(k):
		return d
	var q := String(args[k]).split_floats(",")
	return Vector3(q[0], q[1], q[2])

func _ready() -> void:
	seed(20261224)
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		args[p[0]] = p[1] if p.size() > 1 else "1"
	Game.no_save = true
	Game.village = Array(String(args.get("village", "lampak,ora,bolt,szinpad,radio,viztorony")).split(","))
	Game.settings.vfog = not args.has("novfog")
	Game.settings.ssao = not args.has("nossao")
	Game.settings.grass = arg("grass", 1.0)
	Game.settings.shadows = arg("shadows", 3)
	settle = arg("settle", 8)
	draw = arg("draw", 5)
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][arg("msaa", 0)]
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if args.has("fxaa") else Viewport.SCREEN_SPACE_AA_DISABLED
	get_viewport().mesh_lod_threshold = arg("lod", 0.6)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	get_viewport().positional_shadow_atlas_size = arg("atlas", 4096)
	if args.has("title"):
		sky = JSON.parse_string(FileAccess.get_file_as_string(String(args.title) + ".json"))
	if args.has("bare"):
		_bare()
	else:
		w = Maps.make("volgy")
		add_child(w)
		w.build(2026)
		w.set_rain(arg("rain", 0.35))
		w.apply_quality()
		w.set_time(arg("k", 0.36))
	if args.has("at"):
		var q := String(args.at).split_floats(",")
		at = Vector3(q[0], 0, q[1])
		yaw = q[2]
	at.y = ground(at.x, at.z)
	if w:
		_tidy()
		w.rain_fx.visible = false          # a drop right before the lens is a stripe across a face; compose.py lets it rain
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 600.0
	add_child(cam)
	cam.current = true
	if w:
		cam.attributes = w.cam_attr
		w.look_far(true)
	call("_" + String(args.get("pic", "wide")))
	if w and args.has("title"):
		_flat()
	var f := out_of(vec("cam", _cam[0]))
	cam.look_at_from_position(f, out_of(vec("aim", _cam[1])), Vector3.UP.rotated((basis_of() * Vector3.BACK).normalized(), arg("tilt", 0.0)))
	cam.fov = arg("fov", float(_cam[2]))
	_from = f
	_to = out_of(vec("aim", _cam[1]))
	if w and args.has("blur"):
		var q := vec("blur", Vector3(9, 14, 0.06))
		w.cam_attr.dof_blur_far_distance = q.x
		w.cam_attr.dof_blur_far_transition = q.y
		w.cam_attr.dof_blur_amount = q.z
	if args.has("mist") and w:
		w.env.fog_density *= arg("mist", 1.0)
	var mv: Vector3 = vec("moon_at", _moon)
	moon(mv.x, mv.y, mv.z)
	if w:
		w.follow(cam.position)
	_lights()
	cam.cull_mask = 0

var _moon := Vector3(10.5, 7.4, 3.6)
var _key_at := Vector3(-1.2, 2.0, 4.9)
var _cam := [Vector3(0, 0.85, 5.6), Vector3(0, 0.72, 0), 27.0]

func ground(x: float, z: float) -> float:
	return w.ground_y(x, z) if w else 0.0

## The marsh's electric fence runs right behind the group: not in this picture.
func _tidy() -> void:
	var things := w.find_child("Things", true, false)
	if things == null:
		return
	var stake: Mesh = things.shape_of("villanykaro", things.MEZO)
	for n in things.find_children("*", "GeometryInstance3D", true, false):
		if n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh == stake:
			n.visible = false
		elif n is MeshInstance3D and n.mesh:
			var b: AABB = n.global_transform * n.mesh.get_aabb()
			if b.position.x > 30.0 and b.size.x > 90.0 and b.size.y < 40.0:
				n.visible = false

## Strings of warm bulbs between poles behind the group: the village is getting ready for its festival.
func bulbs(from: Vector3, to: Vector3, n: int, sag: float, size := 0.055, energy := 5.0) -> void:
	var mm := MultiMesh.new()
	var ball := SphereMesh.new()
	ball.radius = size
	ball.height = size * 2.0
	ball.radial_segments = 12
	ball.rings = 6
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.66, 0.30) * energy
	m.disable_fog = true
	ball.material = m
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ball
	mm.instance_count = n
	for i in n:
		var k := (i + 0.5) / n
		var p := from.lerp(to, k) - Vector3(0, sag * 4.0 * k * (1.0 - k), 0)
		mm.set_instance_transform(i, Transform3D(Basis(), out_of(p)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## No tall stalks before the letters (the flowering grass is a layer of its own, see Cover).
func _flat() -> void:
	for n in w.find_children("*", "MultiMeshInstance3D", true, false):
		if String(n.get_meta("kind", "")).begins_with("cover2."):
			(n as MultiMeshInstance3D).layers = 0

## Warm lamps before the houses back there; each: where (in the picture's space), how strong.
func town(at_: Array) -> void:
	for q in at_:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.64, 0.32)
		l.light_energy = float(q[1]) * arg("town", 1.0)
		l.omni_range = 12.0
		l.omni_attenuation = 1.1
		l.light_specular = 0.15
		add_child(l)
		l.position = out_of(q[0])

## Snails going about in the grass in front.
func scatter(n: int, from: Vector3, to: Vector3, seed_v: int, small := 0.09, big := 0.13) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	for i in n:
		var p := Vector3(r.randf_range(from.x, to.x), 0, r.randf_range(from.z, to.z))
		var q := put(p)
		q.y += 0.07
		var s := snail(Vector3.ZERO, r.randf_range(small, big), 0 if r.randf() < 0.75 else 1, r.randf_range(-1.8, 1.8), Vector3(r.randf_range(-0.2, 0.2), 1, r.randf_range(-0.1, 0.25)), r.randf() * 40.0)
		s.global_position = q

## No valley, only the figures on a dark floor: to try poses quickly.
func _bare() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.09, 0.17)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.27, 0.45)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.22
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	if args.has("clear"):
		# nothing behind it: rendered once on black and once on white, kivag.py works out what is see-through
		env.background_color = Color.WHITE if String(args.clear) == "1" else Color.BLACK
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color(0.42, 0.52, 0.86)
		sm.sky_horizon_color = Color(1.0, 0.86, 0.68)
		sm.ground_horizon_color = Color(0.42, 0.30, 0.20)
		sm.ground_bottom_color = Color(0.10, 0.07, 0.05)
		sm.sun_angle_max = 0.0
		env.sky = Sky.new()
		env.sky.sky_material = sm
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = arg("amb", 0.55)
		at = Vector3.ZERO
		return
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	fl.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.10, 0.04)
	fl.material_override = m
	add_child(fl)
	at = Vector3.ZERO

func basis_of() -> Basis:
	return Basis(Vector3.UP, yaw)

## From the picture's own space into the valley, standing on its ground.
func put(p: Vector3) -> Vector3:
	var q := at + basis_of() * Vector3(p.x, 0, p.z)
	q.y = ground(q.x, q.z) + p.y
	return q

## The same, but level: heights from the ground in the middle.
func out_of(p: Vector3) -> Vector3:
	return at + basis_of() * p

# --- who and what is in it -----------------------------------------------------------------------

func picker(name: String, p: Vector3, turn_y: float, cont: int, tool: int, pose := {}) -> CharRig:
	var r := CharRig.new()
	add_child(r)
	r.build()
	var l := CharRig.default_look()
	for k in LOOKS[name]:
		l[k] = LOOKS[name][k]
	for k in pose.get("look", {}):
		l[k] = pose.look[k]
	r.wear({"bucket": 0, "tool": 0, "lamp": int(pose.get("lamp", 0)), "boots": 0, "coat": 0})
	r.set_look(l)
	r.equip(cont, tool)
	r.set_fill(float(pose.get("fill", 0.6)))
	r.position = out_of(p) if pose.has("level") else put(p)
	r.rotation.y = yaw + PI + turn_y          # 0: looks into the lens
	r.scale = Vector3.ONE * float(pose.get("size", 1.0))
	r.play(String(pose.get("anim", "idle")), 0.0)
	r.anim.seek(float(pose.get("seek", 0.3)), true)
	r.anim.pause()
	r._gaze_to = pose.get("gaze", Vector2.ZERO)
	r._gaze = r._gaze_to
	r._gaze_t = 9999.0
	r._blink_t = 9999.0
	r._blink_age = 9.0
	r.mouth_force = float(pose.get("mouth", 0.0))
	r.set_lamp(bool(pose.get("lit", true)), float(pose.get("lamp_e", 1.2)), float(pose.get("lamp_a", 24.0)), 14.0, bool(pose.get("beam", false)))
	r.lamp.light_volumetric_fog_energy = arg("beam", 5.0) if pose.has("beam") else 1.0
	var ps := Pose.on(r)
	ps[0].turn = pose.get("turn", {})
	people[name] = [r, ps[0], ps[1]]
	return r

## Puts a hand somewhere (in the picture's space): 0 the left one, 1 the right one.
func hand(name: String, i: int, grab: Vector3, fingers: Vector3, back: Vector3, pose := "pinch", pole := Vector3.ZERO) -> void:
	var b := basis_of()
	var h := {"grab": out_of(grab), "fingers": b * fingers, "back": b * back, "pose": pose}
	if pole != Vector3.ZERO:
		h.pole = b * pole
	people[name][2].hand[i] = h

func snail(p: Vector3, size: float, sp := 0, head := 0.0, up := Vector3.UP, sd := 1.0, retract := 0.0) -> Node3D:
	var s := Snail.make_model(size * 1000.0, sp, sd, true)
	add_child(s)
	var f := Vector3(sin(head), 0, cos(head))                # where it is going, 0 = towards the lens
	var u := up.normalized()
	f = (f - u * f.dot(u)).normalized()
	s.global_transform = Transform3D((basis_of() * Basis(u.cross(-f), u, -f)).scaled(Vector3.ONE * size), out_of(p))
	var b := s.get_node("Body") as GeometryInstance3D
	b.set_instance_shader_parameter("retract", retract)
	b.set_instance_shader_parameter("crawl", 0.6)
	crawlers.append([s, f * size * 0.075])
	return s

func title(scale_k: float, lift: float) -> Node3D:
	if not args.has("title"):
		return null
	var t: Node3D = Title.make(String(args.title))
	add_child(t)
	t.global_transform = Transform3D(basis_of().scaled(Vector3.ONE * scale_k), out_of(Vector3(0, lift, 0)))
	for m: VisualInstance3D in t.find_children("*", "VisualInstance3D", true, false):
		m.layers = 3                       # it has a light of its own besides the others
		if String(args.get("pic", "")) == "tall":
			# the lamp is nearer here: the letters would be paler than on the other pictures
			for i in (m as MeshInstance3D).mesh.get_surface_count():
				var q := (m as MeshInstance3D).get_active_material(i) as StandardMaterial3D
				if q and q.albedo_texture:
					q.albedo_color = Color(0.90, 0.80, 0.66)
	tk = scale_k
	tl = lift
	return t

## How high the title is at x (in the picture's space).
func top(x: float) -> float:
	if sky.is_empty():
		return 0.55
	var i := clampi(roundi((x / tk - float(sky.x0)) / float(sky.step)), 0, (sky.top as Array).size() - 1)
	return tl + float(sky.top[i]) * tk

## A snail on top of the letters at x; where: over the middle of the letter (z) and its way (1 to the right, -1 to the left).
func on_top(x: float, size: float, way: float, sp := 0, sd := 1.0, z := 0.0, turn_out := 0.35) -> Node3D:
	var d := 0.05
	var n := Vector3(-(top(x + d) - top(x - d)) / (2.0 * d), 1.0, 0.25).normalized()
	return snail(Vector3(x, top(x) - 0.012, z), size, sp, way * PI / 2 - way * turn_out, n, sd)

## A roe deer with somebody's bucket in its mouth; `to`: where it looks.
func deer(p: Vector3, turn_y: float, to: Vector3, buck := false, tier := 0) -> Deer:
	Game.lv.bucket = tier
	var d := Deer.new()
	add_child(d)
	d.setup(w, null, 7, buck)
	d.position = put(p)
	d.rotation.y = yaw + PI + turn_y          # 0: comes towards the lens
	d.state = Deer.S.FREEZE
	d._look = out_of(to)
	d.carry = 1
	for i in 60:
		d.animate(0.05)
	d._flick_t = 9999.0
	d._flick = 0.0
	animals.append(d)
	furs.append(d._fur)
	return d

func hog(p: Vector3, turn_y: float) -> Hedgehog:
	var h := Hedgehog.new()
	add_child(h)
	h.setup(w, null, 4)
	h.position = put(p)
	h.rotation.y = yaw + PI + turn_y
	h.state = Hedgehog.S.SEEK
	for i in 30:
		h.animate(0.03)
	animals.append(h)
	return h

## One of the birds of the night; prey: [mm, species, seed] in its bill.
func woodcock(p: Vector3, turn_y: float, prey: Array = [], seed_v := 3) -> Bird:
	var b := Bird.new()
	add_child(b)
	b.setup(w, null, seed_v)
	var q := put(p)
	b.obey(["stand", q, yaw + PI + turn_y, yaw + PI + turn_y, 60.0, false], 0.0)
	if not prey.is_empty():
		b.hold(prey)
	for i in 20:
		b.step(0.03)
	birds.append(b)
	return b

## A bicycle on its stand; pail: whose bucket (its step) is in the basket.
func bicycle(p: Vector3, turn_y: float, color: int, pail := -1, turned := 0.30) -> Bike:
	var b := Bike.new()
	b.build(color)
	add_child(b)
	b.pose(Transform3D(Basis(Vector3.UP, yaw + PI + turn_y), put(p)), Bike.REST, turned, 0.0, 1.0, 1.0)
	if pail >= 0:
		var g := Gear.tied_model(pail)
		Gear.set_fill(g, 0.8, 40)
		b.load_basket(g)
		g.rotation.y = PI / 2
		if g.has_meta("handle"):
			(g.get_meta("handle") as Node3D).rotation.x = 1.62
	birds.append(b)
	return b

## One more lamp from somewhere out of the picture.
func spot(from: Vector3, to: Vector3, angle: float, energy: float, col := Color(1.0, 0.90, 0.74)) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.spot_range = 14.0
	l.spot_angle = angle
	l.spot_attenuation = 0.7
	l.spot_angle_attenuation = 1.2
	l.light_specular = 0.3
	add_child(l)
	l.look_at_from_position(out_of(from), out_of(to), Vector3.UP)
	return l

# --- light ---------------------------------------------------------------------------------------

func _lights() -> void:
	var b := basis_of()
	# the headlamp of whoever takes the picture
	var key := SpotLight3D.new()
	key.light_color = Color(1.0, 0.90, 0.74)
	key.light_energy = arg("key", 2.7)
	key.light_size = arg("key_size", 0.18)
	key.spot_range = 16.0
	key.spot_angle = arg("key_a", 34.0)
	key.spot_angle_attenuation = 0.9
	key.spot_attenuation = 0.7
	key.shadow_enabled = true
	key.shadow_blur = 1.6
	key.shadow_opacity = arg("key_dark", 0.82)
	key.light_specular = 0.35
	add_child(key)
	key.look_at_from_position(out_of(vec("key_at", _key_at)), out_of(vec("key_to", Vector3(0.1, 0.55, 0))), Vector3.UP)
	RenderingServer.global_shader_parameter_set("lamp_pos", Vector4(key.position.x, key.position.y, key.position.z, 1.0))
	RenderingServer.global_shader_parameter_set("lamp_dir", -key.global_basis.z)
	# moonlight from behind, on hats, shoulders and shells
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.46, 0.62, 1.0)
	rim.light_energy = arg("rim", 1.5)
	rim.light_cull_mask = 6                 # the figures and the letters; the meadow gets less of it
	rim.light_specular = 0.35
	rim.shadow_enabled = true
	rim.directional_shadow_max_distance = 30.0
	add_child(rim)
	rim.global_basis = Basis.looking_at(b * Vector3(-0.45, -0.75, 1.0).normalized())
	var moonlit := rim.duplicate() as DirectionalLight3D
	moonlit.light_energy = arg("moonlit", 0.45)
	moonlit.light_cull_mask = 1
	add_child(moonlit)
	for who in people.values():
		for g: VisualInstance3D in (who[0] as Node).find_children("*", "VisualInstance3D", true, false):
			if not (g is Light3D):
				g.layers = 4 | 8
	for a in animals + birds:
		for g: VisualInstance3D in (a as Node).find_children("*", "VisualInstance3D", true, false):
			if not (g is Light3D):
				g.layers = 4 | 8
	key.light_cull_mask = 0xFFFFF
	# the letters are what must be read first
	var own := SpotLight3D.new()
	own.light_color = Color(1.0, 0.86, 0.60)
	own.light_energy = arg("own", 1.9)
	own.light_cull_mask = 2
	own.spot_range = 14.0
	own.spot_angle = 36.0
	own.spot_attenuation = 0.6
	own.light_specular = 0.35
	add_child(own)
	own.look_at_from_position(out_of(Vector3(0.6, 2.6, 5.0)), out_of(Vector3(0, tl + 0.2, 0)), Vector3.UP)
	# the night's own blue in the shadows
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.40, 0.52, 0.95)
	fill.light_energy = arg("fill", 0.55)
	fill.omni_range = 9.0
	fill.light_specular = 0.1
	add_child(fill)
	fill.position = out_of(Vector3(2.6, 1.2, 3.2))

## A big moon low over the roofs. az, el: degrees from where the lens looks; size: degrees across.
func moon(az: float, el: float, size: float, bright := 1.05) -> void:
	var dir := String(args.get("moon", ""))
	if dir == "" or dir == "0":
		return
	var c := cam.global_basis.get_euler().y
	var way := Vector3(-sin(c - deg_to_rad(az)) * cos(deg_to_rad(el)), sin(deg_to_rad(el)), -cos(c - deg_to_rad(az)) * cos(deg_to_rad(el)))
	for q in [["udvar.png", 5.9, 0.72, 300.0], ["hold.png", 1.0, bright, 299.0]]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = Title.pic(dir + "/" + q[0])
		m.albedo_color = Color(q[2], q[2], q[2], 1.0)
		if q[0] == "udvar.png":
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_fog = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.render_priority = -100
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE * 2.0 * float(q[3]) * tan(deg_to_rad(size * 0.5)) * float(q[1])
		mi.mesh = qm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.look_at_from_position(cam.position + way * float(q[3]), cam.position + way * 2.0 * float(q[3]), Vector3.UP)

# --- pictures ------------------------------------------------------------------------------------

## The wide one: main capsule, headers.
const WHOA := [Vector3(0.24, 1.26, -0.06), Vector3(0.10, 1.0, 0.05), Vector3(0.75, 0.1, -0.6)]        # where his hand is, its fingers, its back

func _wide() -> void:
	title(0.30, 0.15)
	var wide := 3.06 if sky.is_empty() else (float(sky.hi[0]) - float(sky.lo[0]) + 0.18) * tk        # the letters with their board
	match String(args.get("crop", "main")):
		"main":                              # 1232 x 706
			_cam = [Vector3(0.0, 0.95, 5.6), Vector3(0.0, 0.80, 0), 22.5]
		"header":                            # 920 x 430
			_cam = [Vector3(0.0, 0.92, 5.6), Vector3(0.0, 0.74, 0), rad_to_deg(2.0 * atan(maxf(wide / 0.87 / 2.14, 1.66) / 11.2))]
			_moon = Vector3(0, -30, 1)           # it would only peep in at the top
		"small":                             # 462 x 174: the title fills it
			_cam = [Vector3(0.0, 0.80, 5.6), Vector3(0.0, 0.52, 0), rad_to_deg(2.0 * atan(wide / 0.94 / 2.655 / 11.2))]
			_moon = Vector3(0, -30, 1)
	# grins into the lens with the one he has
	picker("piros", Vector3(-1.52, 0, -0.38), 0.10, -1, 0, {"turn": {"spine": Vector3(0.10, 0.0, 0.06), "head": Vector3(0.02, 0.04, 0.10)}, "gaze": Vector2(0.03, 0.02), "mouth": 1.0})
	hand("piros", 1, Vector3(-1.80, 0.98, -0.08), Vector3(-0.10, 0.95, 0.20), Vector3(0.0, 0.1, -1.0), "pinch", Vector3(-0.7, -0.8, 0.0))
	hand("piros", 0, Vector3(-1.26, top(-1.26) + 0.02, -0.03), Vector3(0.0, -0.25, 1.0), Vector3(0.0, 1.0, 0.25), "rest")
	snail(Vector3(-1.81, 1.02, -0.06), 0.13, 0, 0.75, Vector3(0.0, 1, 0.2), 0.62)
	# she looks over the shoulders of the two who marvel at the big one
	picker("kalap", Vector3(-0.98, 0, -0.66), 0.16, -1, 0, {"turn": {"spine": Vector3(0.14, 0.0, -0.10), "head": Vector3(0.02, 0.16, -0.04)}, "gaze": Vector2(0.24, 0.05), "mouth": 1.5})
	hand("kalap", 0, Vector3(-0.83, top(-0.83) + 0.02, -0.05), Vector3(0.0, -0.25, 1.0), Vector3(0.0, 1.0, 0.25), "rest")
	hand("kalap", 1, Vector3(-1.12, top(-1.12) + 0.02, -0.05), Vector3(0.0, -0.25, 1.0), Vector3(0.0, 1.0, 0.25), "rest")
	picker("sarga", Vector3(-0.42, 0, -0.42), 0.36, -1, 0, {"turn": {"spine": Vector3(0.20, 0.0, -0.20), "head": Vector3(0.06, 0.10, -0.10)}, "gaze": Vector2(0.14, 0.16), "mouth": 1.7})
	hand("sarga", 1, Vector3(-0.62, top(-0.62) + 0.02, -0.03), Vector3(0.0, -0.25, 1.0), Vector3(0.0, 1.0, 0.25), "rest")
	hand("sarga", 0, Vector3(-0.19, top(-0.19) + 0.02, -0.03), Vector3(0.0, -0.25, 1.0), Vector3(0.0, 1.0, 0.25), "rest")
	picker("bajusz", Vector3(0.52, 0, -0.42), -0.40, -1, 0, {"turn": {"spine": Vector3(0.20, 0.0, 0.22), "head": Vector3(0.06, -0.10, 0.10)}, "gaze": Vector2(-0.16, 0.14), "mouth": 1.2})
	hand("bajusz", 0, Vector3(0.70, top(0.70) + 0.02, -0.03), Vector3(0.0, -0.25, 1.0), Vector3(0.0, 1.0, 0.25), "rest")
	hand("bajusz", 1, WHOA[0], WHOA[1], WHOA[2], "rest", Vector3(-0.7, -0.7, -0.3))
	on_top(0.05, 0.25, 1.0, 0, 0.31, 0.04)
	# and the last one sees where the bucket goes
	picker("szemuveg", Vector3(1.17, 0, -0.42), 0.20, -1, 0, {"turn": {"spine": Vector3(-0.02, 0.0, 0.0), "head": Vector3(-0.02, 0.26, 0.06)}, "gaze": Vector2(0.34, -0.04), "mouth": 1.6})
	hand("szemuveg", 1, Vector3(0.93, top(0.93) + 0.02, -0.03), Vector3(0.0, -0.25, 1.0), Vector3(0.0, 1.0, 0.25), "rest")
	hand("szemuveg", 0, Vector3(1.40, 0.92, -0.20), Vector3(0.25, 0.92, -0.10), Vector3(0.5, 0.0, 0.8), "rest", Vector3(0.9, -0.7, 0.2))
	deer(Vector3(2.18, 0, -1.10), -0.85, Vector3(0.2, 1.0, 5.6))
	spot(Vector3(0.6, 1.9, 3.6), Vector3(2.35, 0.75, -1.1), 13.0, 2.2)
	on_top(-1.38, 0.12, -1.0, 0, 0.77, 0.03)
	town([[Vector3(-9.0, 2.6, -31.0), 3.0], [Vector3(-1.0, 2.8, -25.5), 3.4], [Vector3(7.4, 2.6, -34.0), 3.4]])
	bulbs(Vector3(-13.0, 4.6, -27.0), Vector3(-1.5, 5.4, -30.0), 17, 0.9)
	bulbs(Vector3(-1.5, 5.4, -30.0), Vector3(12.0, 4.4, -26.0), 19, 1.0)
	bulbs(Vector3(-16.0, 3.4, -21.0), Vector3(-2.5, 4.0, -23.0), 19, 0.8, 0.045)
	scatter(9, Vector3(-2.0, 0, 0.55), Vector3(2.1, 0, 2.3), 5)
	hog(Vector3(1.42, 0, 0.62), -1.15)
	on_top(-0.46, 0.13, 1.0, 0, 0.12, 0.03)

## The tall one: one big face, a snail held out to you, two friends at his shoulders, two more craning their
## necks from behind (they stand on something), the moon over his hat.
func _tall() -> void:
	var lines := 1 if sky.is_empty() or float(sky.hi[0]) > 4.0 else 2
	match String(args.get("crop", "library")):
		"library":                           # 600 x 900
			title(arg("tk", 0.127 if lines == 1 else 0.180), arg("tl", 0.13 if lines == 1 else 0.03))
		"vertical":                          # 748 x 896
			title(arg("tk", 0.158 if lines == 1 else 0.195), arg("tl", 0.13 if lines == 1 else 0.02))
	_cam = [Vector3(0.0, 0.98, 2.75), Vector3(0.0, 0.90 if lines == 1 else 0.885, 0), 41.0]
	_moon = Vector3(1.5, 11.5, 13.0)
	_key_at = Vector3(-0.9, 1.7, 3.2)
	var up := 0.0 if lines == 1 else 0.075          # two lines of letters: he holds it higher
	picker("bajusz", Vector3(0.0, 0, -0.35), 0.0, -1, 0, {"turn": {"spine": Vector3(0.12, 0.0, 0.04), "head": Vector3(-0.04, 0.0, 0.07)}, "gaze": Vector2(0.0, 0.03), "mouth": 1.7})
	hand("bajusz", 1, Vector3(-0.10, 0.575 + up, 0.15), Vector3(0.80, 0.10, 0.60), Vector3(0.05, -1.0, 0.15), "palm", Vector3(-0.8, -0.8, 0.0))
	hand("bajusz", 0, Vector3(0.14, 0.555 + up, 0.13), Vector3(-0.80, 0.10, 0.60), Vector3(-0.05, -1.0, 0.15), "palm", Vector3(0.8, -0.8, 0.0))
	snail(Vector3(0.0, 0.60 + up, 0.16), 0.22, 0, 0.55, Vector3(0.0, 1, 0.10), 0.31)
	picker("piros", Vector3(-0.58, 0, -0.80), 0.22, -1, 0, {"turn": {"spine": Vector3(0.10, 0.0, -0.16), "head": Vector3(0.04, 0.0, -0.10)}, "gaze": Vector2(0.18, 0.12), "mouth": 1.0})
	hand("piros", 0, Vector3(-0.29, 0.80, -0.40), Vector3(0.70, -0.10, 0.70), Vector3(-0.3, 0.95, 0.2), "rest", Vector3(-0.4, -0.6, -0.6))
	picker("sarga", Vector3(0.56, 0, -0.84), -0.22, -1, 0, {"look": {"mouth": "vigyor"}, "turn": {"spine": Vector3(0.10, 0.0, 0.16), "head": Vector3(0.04, 0.0, 0.10)}, "gaze": Vector2(-0.18, 0.12), "mouth": 1.5})
	hand("sarga", 1, Vector3(0.29, 0.80, -0.42), Vector3(-0.70, -0.10, 0.70), Vector3(0.3, 0.95, 0.2), "rest", Vector3(0.4, -0.6, -0.6))
	picker("kalap", Vector3(-0.47, arg("lift", 0.40), -1.42), 0.12, -1, 0, {"turn": {"spine": Vector3(0.16, 0.0, 0.08), "head": Vector3(0.12, 0.0, 0.10)}, "gaze": Vector2(0.10, 0.16), "mouth": 1.4})
	picker("szemuveg", Vector3(0.50, arg("lift", 0.40), -1.50), -0.14, -1, 0, {"turn": {"spine": Vector3(0.16, 0.0, -0.08), "head": Vector3(0.12, 0.0, -0.10)}, "gaze": Vector2(-0.10, 0.16), "mouth": 1.6})
	town([[Vector3(-9.0, 2.6, -31.0), 3.0], [Vector3(-1.0, 2.8, -25.5), 3.4], [Vector3(7.4, 2.6, -34.0), 3.4]])
	bulbs(Vector3(-13.0, 4.6, -27.0), Vector3(-1.5, 5.4, -30.0), 17, 0.9)
	bulbs(Vector3(-1.5, 5.4, -30.0), Vector3(12.0, 4.4, -26.0), 19, 1.0)

## The icon: one big snail before the moon.
func _icon() -> void:
	_cam = [Vector3(0.0, 0.42, 3.0), Vector3(0.0, 0.26, 0), 20.0]
	_moon = Vector3(0.0, -60, 1)
	_key_at = Vector3(-0.8, 1.9, 2.6)
	snail(Vector3(arg("ix", -0.03), arg("iy", 0.0), 0.0), arg("isize", 0.55), int(arg("isp", 1)), arg("ihead", 0.92), Vector3(0.0, 1, 0.06), arg("iseed", 0.55), arg("iret", 0.10))

## The letters alone.
func _logo() -> void:
	title(0.30, 0.0)
	var w2 := (float(sky.hi[0]) - float(sky.lo[0]) + 0.26) * tk
	var h2 := (float(sky.hi[1]) - float(sky.lo[1]) + 0.26) * tk
	var mid := Vector3((float(sky.hi[0]) + float(sky.lo[0])) * 0.5, (float(sky.hi[1]) + float(sky.lo[1])) * 0.5, 0) * tk
	var ratio := float(get_viewport().get_visible_rect().size.aspect())
	_cam = [mid + Vector3(0, 0.12, 7.6), mid, rad_to_deg(2.0 * atan(maxf(h2, w2 / ratio) * 0.5 / 7.5))]
	_moon = Vector3(0.0, -60, 1)
	_key_at = mid + Vector3(-1.2, 1.9, 4.9)

## Nobody in it, only the night: behind the store page's text.
func _land() -> void:
	_cam = [Vector3(0.0, 0.62, 6.5), Vector3(0.0, 1.05, 0), 27.0]
	_moon = Vector3(-9.0, 10.0, 4.2)
	town([[Vector3(-9.0, 2.6, -31.0), 3.0], [Vector3(-1.0, 2.8, -25.5), 3.4], [Vector3(7.4, 2.6, -34.0), 3.4]])
	bulbs(Vector3(-24.0, 4.8, -27.0), Vector3(-1.5, 5.4, -30.0), 32, 1.0)
	bulbs(Vector3(-1.5, 5.4, -30.0), Vector3(24.0, 4.4, -26.0), 36, 1.1)
	scatter(14, Vector3(-3.0, 0, 0.9), Vector3(3.0, 0, 3.9), 3, 0.08, 0.13)
	hog(Vector3(1.9, 0, 1.6), -2.0)

## The very wide one without letters: the deer is off with the bucket, one runs after it, the rest have not noticed.
func _hero() -> void:
	_cam = [Vector3(0.0, 0.80, 8.2), Vector3(0.0, 0.86, 0), 16.4]
	_moon = Vector3(-13.0, 5.4, 3.6)
	picker("piros", Vector3(-1.72, 0, 0.10), 0.55, 0, 0, {"anim": "crouch", "seek": 0.2, "turn": {"head": Vector3(0.10, 0.10, 0.0)}, "gaze": Vector2(0.10, 0.14), "mouth": 1.0, "fill": 0.9})
	hand("piros", 1, Vector3(-1.55, 0.22, 0.56), Vector3(0.15, -0.55, 0.80), Vector3(0.0, 0.85, 0.5), "reach", Vector3(-0.6, 0.2, 0.0))
	snail(Vector3(-1.51, 0.10, 0.70), 0.15, 0, 1.3, Vector3(0.0, 1, 0.1), 0.31)
	# she has just come on her bicycle, and leans over to see what he has there
	picker("kalap", Vector3(-1.20, 0, -1.02), 0.26, 1, 0, {"turn": {"spine": Vector3(0.10, 0.0, 0.05), "head": Vector3(0.06, 0.10, -0.04)}, "gaze": Vector2(0.20, 0.02), "mouth": 1.4, "fill": 0.6})
	bicycle(Vector3(0.70, 0, -1.30), 1.05, 1, 6)
	picker("sarga", Vector3(-0.72, 0, -0.45), 0.12, 2, 1, {"turn": {"spine": Vector3(0.05, 0.0, 0.0), "head": Vector3(0.0, 0.12, 0.05)}, "gaze": Vector2(0.14, -0.05), "mouth": 1.0, "fill": 0.8})
	picker("bajusz", Vector3(0.05, 0, 0.0), -0.20, -1, 0, {"turn": {"spine": Vector3(0.02, 0.0, 0.0), "head": Vector3(-0.08, -0.10, 0.06)}, "gaze": Vector2(-0.24, -0.10), "mouth": 1.4})
	hand("bajusz", 1, Vector3(-0.29, 0.98, 0.24), Vector3(-0.10, 0.92, 0.10), Vector3(0.0, 0.1, -1.0), "pinch", Vector3(-0.7, -0.8, 0.0))
	hand("bajusz", 0, Vector3(0.36, 0.60, 0.10), Vector3(-0.20, 0.50, 0.70), Vector3(0.5, -0.6, 0.3), "palm", Vector3(0.8, -0.8, 0.0))
	snail(Vector3(-0.29, 1.015, 0.26), 0.14, 0, 0.6, Vector3(-0.05, 1, 0.15), 0.62)
	picker("szemuveg", Vector3(1.22, 0, -0.30), 1.05, -1, 0, {"anim": "run", "seek": 0.16, "turn": {"spine": Vector3(0.16, 0.0, 0.0), "head": Vector3(-0.10, -0.40, 0.0)}, "gaze": Vector2(0.12, 0.0), "mouth": 1.8, "beam": true})
	hand("szemuveg", 0, Vector3(1.66, 0.92, -0.36), Vector3(0.92, 0.30, 0.0), Vector3(-0.2, 0.9, 0.3), "reach", Vector3(-0.2, -1.0, 0.0))
	hand("szemuveg", 1, Vector3(1.62, 0.78, 0.06), Vector3(0.92, 0.22, 0.10), Vector3(-0.2, 0.9, 0.3), "reach", Vector3(-0.2, -1.0, 0.0))
	var d := deer(Vector3(2.55, 0, -0.70), 1.30, Vector3(2.0, 1.0, 6.0))
	d.state = Deer.S.BOLT
	d._speed = 5.5
	d._gait = 0.02
	for i in 14:
		d.animate(0.02)
	animals.erase(d)
	spot(Vector3(1.2, 1.4, 1.6), Vector3(2.75, 0.62, -0.7), 20.0, 2.4)
	town([[Vector3(-9.0, 2.6, -31.0), 3.0], [Vector3(-1.0, 2.8, -25.5), 3.4], [Vector3(7.4, 2.6, -34.0), 3.4]])
	bulbs(Vector3(-24.0, 4.8, -27.0), Vector3(-1.5, 5.4, -30.0), 32, 1.0)
	bulbs(Vector3(-1.5, 5.4, -30.0), Vector3(24.0, 4.4, -26.0), 36, 1.1)
	scatter(16, Vector3(-3.4, 0, 0.75), Vector3(3.4, 0, 2.2), 8, 0.07, 0.11)
	hog(Vector3(0.78, 0, 0.90), 1.9)
	# and it is not only the deer
	woodcock(Vector3(1.86, 0, 0.72), 1.25, [38.0, 0, 0.31])

# --- frames --------------------------------------------------------------------------------------

## The trailer's last shot (--film=DIR --frames=N): the same picture, only alive. Saved as DIR/000.png ...
## What happens in it falls on the music: at 2.5 s they cheer, then the deer is off with the bucket.
const CHEER := 2.5
const OFF := 3.45

func _soft(a: float, b: float, t: float) -> float:
	return smoothstep(0.0, 1.0, clampf((t - a) / (b - a), 0.0, 1.0))

func _alive(t: float, dt: float) -> void:
	_mouth(people.szemuveg[0], "mosoly" if t < OFF + 0.12 else "o")
	for q in crawlers:
		(q[0] as Node3D).position += basis_of() * (q[1] as Vector3) * dt
	var up := _soft(CHEER - 0.10, CHEER + 0.22, t)
	var sway := sin(t * TAU * 1.2)
	for who: String in people:
		var r: CharRig = people[who][0]
		if not r.anim.is_playing() and t < 0.1:
			r.anim.play()
		var turn: Dictionary = people[who][1].turn
		if not people[who][1].has_meta("rest"):
			people[who][1].set_meta("rest", turn.duplicate())
		var rest: Dictionary = people[who][1].get_meta("rest")
		var k: float = {"piros": 0.0, "sarga": 1.7, "bajusz": 3.1, "szemuveg": 4.4, "kalap": 5.5}[who]
		var s: Vector3 = rest.spine
		var h: Vector3 = rest.head
		s = s.lerp(Vector3(0.0, 0.0, s.z * 0.3), up)
		h = h.lerp(Vector3(-0.10, 0.0, h.z * 0.6), up)
		people[who][1].turn = {"spine": s + Vector3(0.018 * sin(t * 2.1 + k), 0.0, 0.022 * sin(t * 1.6 + k) + 0.045 * up * sin(t * 9.0 + k)),
			"head": h + Vector3(0.02 * sin(t * 1.9 + k * 2.0), 0.03 * sin(t * 1.2 + k), 0.03 * sin(t * 1.5 + k * 1.3) + 0.05 * up * sin(t * 9.0 + k + 0.6))}
		r.mouth_force = clampf(lerpf(float(r.get_meta("mouth", r.mouth_force)), 2.1, up) + 0.18 * sin(t * 7.0 + k) * (0.4 + up), 0.0, 2.4)
		if not r.has_meta("gaze"):
			r.set_meta("gaze", r._gaze_to)
			r.set_meta("mouth", r.mouth_force)
			r._blink_t = {"piros": 0.55, "sarga": 1.35, "bajusz": 0.95, "szemuveg": 1.75, "kalap": 1.15}[who]
		r._gaze_to = (r.get_meta("gaze") as Vector2).lerp(Vector2(0.0, 0.03), up)
		r._gaze_t = 9.0
	# three hands go up
	var wave := Vector3(0.05 * sin(t * 11.0), 0.0, 0.0) * up
	_go("bajusz", 1, WHOA[0] + Vector3(0.014 * sin(t * 1.6 + 3.1), 0.012 * sin(t * 2.1 + 3.1), 0.0), Vector3(0.22, 1.32, -0.12) - wave, WHOA[1], Vector3(-0.10, 1.0, 0.10), WHOA[2], Vector3(0.0, 0.1, -1.0), up)
	if up > 0.0:
		_go("sarga", 0, Vector3(-0.19, top(-0.19) + 0.02, -0.03), Vector3(-0.24, 1.30, -0.10) + wave, Vector3(0.0, -0.25, 1.0), Vector3(0.12, 1.0, 0.10), Vector3(0.0, 1.0, 0.25), Vector3(0.0, 0.1, -1.0), up)
		_go("kalap", 1, Vector3(-1.12, top(-1.12) + 0.02, -0.05), Vector3(-1.28, 1.42, -0.50) - wave, Vector3(0.0, -0.25, 1.0), Vector3(-0.10, 1.0, 0.10), Vector3(0.0, 1.0, 0.25), Vector3(0.0, 0.1, -1.0), up)
	# the one who saw it all the time
	var gone := _soft(OFF + 0.05, OFF + 0.45, t)
	if gone > 0.0:
		var r: CharRig = people.szemuveg[0]
		r._gaze_to = Vector2(0.0, 0.03).lerp(Vector2(0.40, 0.0), gone)
		people.szemuveg[1].turn.head += Vector3(0.0, 0.55 * gone, 0.0)
	for a in animals:
		if a is Deer:
			if t >= OFF:
				if a.state != Deer.S.BOLT:
					a.state = Deer.S.BOLT
					a._speed = 0.0
				a.rotation.y = lerp_angle(a.rotation.y, yaw + PI + 1.45, minf(1.0, dt * 7.0))
				a._speed = minf(6.0, a._speed + dt * 11.0)
				a.position += -a.global_basis.z.normalized() * a._speed * dt
				a.position.y = ground(a.position.x, a.position.z)
		a.animate(dt)
	var z := _soft(0.0, 6.5, t) * 0.10
	var off := basis_of() * Vector3(0.030 * sin(t * 0.8), 0.012 * sin(t * 1.1 + 0.7), 0.0)
	cam.look_at_from_position(_from.lerp(_to, z) + off, _to, Vector3.UP)

## Another mouth on the same face.
func _mouth(r: CharRig, kind: String) -> void:
	if r.look.mouth == kind:
		return
	r.look.mouth = kind
	for n: String in r.meshes:
		if n.begins_with("mouth_"):
			(r.meshes[n] as MeshInstance3D).visible = n == "mouth_" + kind

## A hand on its way from one place to the other (in the picture's space), the elbow outwards and down.
func _go(who: String, i: int, a: Vector3, b: Vector3, fa: Vector3, fb: Vector3, ba: Vector3, bb: Vector3, k: float) -> void:
	hand(who, i, a.lerp(b, k) + Vector3(0, 0, 0.10 * sin(k * PI)), fa.lerp(fb, k).normalized(), ba.lerp(bb, k).normalized(), "rest", Vector3([0.7, -0.7][i], -0.7, -0.3))

func _process(dt: float) -> void:
	frame += 1
	var shot := args.has("film")
	if not shot or frame <= settle:
		for a in animals:
			a.animate(0.001)
	elif frame > settle + draw - 3:
		_alive(maxf(0.0, (frame - settle - draw) / 30.0), dt if frame > settle + draw else 0.0)
	for f: Fur in furs:
		f.seen_from(0.5)
	if frame == settle:
		cam.cull_mask = 0xFFFFF
	if shot:
		# (what is in the viewport now is the frame before this one; --start=N: nothing is drawn before that one)
		var n := frame - settle - draw - 1
		var start := int(args.get("start", "0"))
		var every := int(args.get("every", "1"))
		RenderingServer.render_loop_enabled = frame <= 3 or (n >= start - 3 and (every < 4 or (n + 3) % every < 4))
		if n >= start and n % every == 0:
			var pic := get_viewport().get_texture().get_image()
			pic.convert(Image.FORMAT_RGB8)
			pic.save_png("%s/%03d.png" % [args.film, n])
		if n >= int(args.get("frames", "150")) - 1:
			print("[stage] shot done at ", Time.get_ticks_msec(), " ms")
			get_tree().quit()
		return
	if frame == settle + draw:
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.save_png(String(args.out))
		var beams := {}
		for who in people:
			var l: SpotLight3D = people[who][0].lamp
			var a := l.global_position
			var b := a - l.global_basis.z * 2.2
			if not cam.is_position_behind(b):
				var p := cam.unproject_position(a)
				var q := cam.unproject_position(b)
				beams[who] = [p.x / im.get_width(), p.y / im.get_height(), q.x / im.get_width(), q.y / im.get_height(), cam.global_position.distance_to(a), cam.global_position.distance_to(b)]
		FileAccess.open(String(args.out).get_basename() + ".json", FileAccess.WRITE).store_string(JSON.stringify({"beams": beams}))
		print("[stage] saved ", args.out, " at ", Time.get_ticks_msec(), " ms")
		get_tree().quit()
