class_name ValleyThings
extends Node3D
## What people have built and left about in the valley: the village with its church, its shop and its
## lamps, the stone bridge, the ruin in the wood, the fences that part the meadow from the wood and
## the marsh, the boardwalk and the hide, hay, hives, haystacks, the press house and the lookout.
##
## Where everything is comes from the survey (tools/volgy.py -> volgy.json); the models are those of
## tools/blender/falu.py, templom.py, hid.py, mezo.py and hegy.py. refresh() shows how far the village
## has come back to life (Game.village) and which gates are open (Game.maps).

const FALU := Gear.FALU
const MEZO := Gear.MEZO
const HEGY := Gear.HEGY
const HID := Gear.HID
const TEMPLOM := Gear.TEMPLOM
const SZINPAD := Gear.SZINPAD

const ROOF := 5.46                       # what a house measures (falu.py)
const LAMP := Color(1.0, 0.76, 0.46)     # an old bulb
const ROOM := Color(1.0, 0.70, 0.38)
const PODIUM := Vector3(0, 0.62, 0.55)  # where the podium stands on it (from the ground in its middle)
const CUSHION := 0.7637                   # and how high its cushion is
const STAGE := Vector2(2.6, -21.5)       # the middle of the festival's stage (tools/volgy.py keeps its ground clear)

var w: WorldValley
var homes: ValleyHomes                  # the houses one can walk into
var places: ValleyPlaces                # castle, mill, railway, lake
var works: ValleyWorks                  # the water tower with its sprinklers, the radio station
var _homes := {}                         # house -> [its panes, its lights, its bulbs]
var _lamps: Array = []                   # [bulb, light] of every street lamp
var _hands: Array = []                   # [hour hand, minute hand] on each side of the tower
var _bell: Node3D
var _goods: Array = []                   # the crate before the shop with one night's help on it
var _goods_body: StaticBody3D
var _swing := 0.0                        # how hard the bell still swings
var _beat := 2.6                         # and how fast
var _gates := {}                         # name -> {map, leaves [[node, shut, open]], shut [nodes], body, k}
var stage := Transform3D()               # the stage's own frame: its floor is at y 0.62, the audience at +z
var _bulbs: MeshInstance3D            # round its roof
var _spots: Array[OmniLight3D] = []
var _stage := {"new": [], "old": [], "walls": [], "rubble": [], "floors": []}      # what there is of it once mended, and until then
var _live: Array = []                    # [a, b] stretches of electric wire that are switched on
var _lid: Node3D                         # the ruin's hatch
var _lid_k := 0.0
var _lid_open := false
var _vane: Node3D                        # the wind pump's head, and the wheel on it
var _sails: Node3D
var _heron: Node3D
var _heron_at := Vector3.ZERO
var _fly := {}                           # the heron on its way: from, to, t
var _tv: Array = []
var _far: MultiMeshInstance3D            # the village's lights as they are seen from far away
var _t := 0.0

func _init(world: WorldValley) -> void:
	w = world
	name = "Things"

func build() -> void:
	Game.stage = "_houses"
	_houses()
	places = ValleyPlaces.new(self)
	add_child(places)
	Game.stage = "places"
	places.build()
	Game.stage = "works"
	works = ValleyWorks.new(self)
	add_child(works)
	works.build()
	Game.stage = "_shop"
	_shop()
	Game.stage = "_church"
	_church()
	Game.stage = "_street_lamps"
	_street_lamps()
	Game.stage = "_pickets"
	_pickets()
	Game.stage = "_square"
	_square()
	Game.stage = "_festival"
	_festival()
	Game.stage = "_meadow"
	_meadow()
	Game.stage = "_fences"
	_fences()
	Game.stage = "_bridge"
	_bridge()
	Game.stage = "_ruin"
	_ruin()
	Game.stage = "_walkway"
	_walkway()
	Game.stage = "_marsh"
	_marsh()
	Game.stage = "_wood"
	_wood()
	Game.stage = "_hill"
	_hill()
	Game.stage = "_signs"
	_signs()
	Game.stage = "_pages"
	_pages()
	_far = MultiMeshInstance3D.new()
	add_child(_far)
	Game.stage = "refresh"
	refresh()
	Game.base_changed.connect(refresh)

# --- putting things down -------------------------------------------------------------------------

func at(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, w.ground_y(x, z) + up, z)

func spot(x: float, z: float, yaw := 0.0, up := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), at(x, z, up))

## One part of a model, `end` metres away it is no longer drawn (0: always).
func put(part: String, glb: String, xf: Transform3D, end := 0.0, shadow := true) -> MeshInstance3D:
	var m := Gear.part(part, Vector3.ZERO, glb)
	m.transform = xf
	if end > 0.0:
		far(m, end)
	if not shadow:
		Konnyu.no_shadow(m)
	add_child(m)
	return m

func far(m: GeometryInstance3D, end: float) -> void:
	end *= Game.view_k()
	Konnyu.end_at(m, end, end * 0.1)
	m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

## The same mesh many times over, cut up into squares of 24 m so that what is behind you costs nothing.
func many(mesh: Mesh, xfs: Array, end: float, shadow := false, mat: Material = null) -> void:
	var lots := {}
	for x: Transform3D in xfs:
		var k := Vector2i(floori(x.origin.x / 24.0), floori(x.origin.z / 24.0))
		if not lots.has(k):
			lots[k] = []
		lots[k].append(x)
	for k: Vector2i in lots:
		var l: Array = lots[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = l.size()
		var box := AABB(l[0].origin, Vector3.ZERO)
		var big := 0.0
		for i in l.size():
			mm.set_instance_transform(i, l[i])
			box = box.expand(l[i].origin)
			big = maxf(big, l[i].basis.y.length())
		mm.custom_aabb = MeshLib.reach(box, mesh, big)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		if not shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		far(mi, end)
		add_child(mi)

func shape_of(part: String, glb: String) -> Mesh:
	return Gear.mesh_of(part, glb)

## Something to bump into; `grid`: snails and deer go round it too, and no grass grows inside it.
func solid(xf: Transform3D, middle: Vector3, size: Vector3, turn := 0.0, grid := true) -> StaticBody3D:
	var c := xf * middle
	var yaw := xf.basis.get_euler().y + turn
	if grid:
		w.solid_box(Vector2(c.x, c.z), Vector2(size.x, size.z) * 0.5, yaw)
	return MeshLib.static_box(self, size, c, yaw)

func post(xf: Transform3D, middle: Vector3, r: float, h := 2.0) -> void:
	var c := xf * middle
	w.solid_circle(Vector2(c.x, c.z), r)
	MeshLib.static_cyl(self, r, h, c + Vector3(0, h * 0.5, 0))

## A lamp's light without a shadow of its own, off as soon as nobody is near.
func glow(p: Vector3, energy: float, reach: float, col := ROOM, seen := 40.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = seen
	l.distance_fade_length = 10.0
	add_child(l)
	return l

## Big roofs of single tiles do not throw their own shadows; a plain block with a ridge does it for them.
func _shade(xf: Transform3D, x0: float, x1: float, hz: float, wall: float, over: Vector2, eave: float, ridge: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := func(a: Array) -> void:
		# eight corners: 0-3 below, 4-7 above, both going round
		for q: Array in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7], [3, 2, 1, 0]]:
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(a[q[i]])
	box.call([Vector3(x0, -0.3, -hz), Vector3(x1, -0.3, -hz), Vector3(x1, -0.3, hz), Vector3(x0, -0.3, hz), Vector3(x0, wall, -hz), Vector3(x1, wall, -hz), Vector3(x1, wall, hz), Vector3(x0, wall, hz)])
	var a0 := x0 - over.x
	var a1 := x1 + over.x
	var z := hz + over.y
	box.call([Vector3(a0, eave, -z), Vector3(a1, eave, -z), Vector3(a1, eave, z), Vector3(a0, eave, z), Vector3(a0, ridge, -0.04), Vector3(a1, ridge, -0.04), Vector3(a1, ridge, 0.04), Vector3(a0, ridge, 0.04)])
	var m := MeshLib.mi(st.commit(), _dark(), xf.origin, xf.basis.get_euler())
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(m)

static var _black: StandardMaterial3D
static func _dark() -> StandardMaterial3D:
	if _black == null:
		_black = StandardMaterial3D.new()
		_black.albedo_color = Color.BLACK
		_black.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _black

static var _paints := {}
## Paints what the model left white. Every colour is mixed once.
static func paint(mi: MeshInstance3D, c: Color) -> void:
	for n in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(n) as ShaderMaterial
		if m == null or m == Gear.mat("iron"):
			continue
		var key := "%d %s" % [m.get_instance_id(), c.to_html()]
		if not _paints.has(key):
			var d := m.duplicate() as ShaderMaterial
			var t: Color = (d.get_shader_parameter("tint") as Color).srgb_to_linear()
			var l := c.srgb_to_linear()
			d.set_shader_parameter("tint", Color(t.r * l.r, t.g * l.g, t.b * l.b).linear_to_srgb())
			_paints[key] = d
		mi.set_surface_override_material(n, _paints[key])

## Words on a sign, at most `wide` metres long and `high` high, lit by what light falls on them.
static func words(text: String, wide: float, high: float, col := Color(0.09, 0.08, 0.08), face := "Nunito", outline := 0) -> Label3D:
	var l := Label3D.new()
	var f: Font = load("res://assets/fonts/%s.ttf" % face)
	var size := 72
	l.font = f
	l.font_size = size
	l.outline_size = outline
	l.outline_modulate = col
	l.text = text
	l.modulate = col
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var s := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, size)
	l.pixel_size = minf(high / (size * 0.72 * text.count("\n") + size * 0.72), wide / maxf(s.x, 1.0))
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.visibility_range_end = 40.0
	return l

static func _hash(a: float) -> float:
	return fposmod(sin(a * 12.9898) * 43758.5453, 1.0)

# --- wires and ropes ---------------------------------------------------------------------------------

## A rope from a to b into `st` (see shaders/drot.gdshader), hanging `sag` lower in its middle.
static func rope(st: SurfaceTool, a: Vector3, b: Vector3, sag: float, r: float, n: int, along := 0.0) -> float:
	var last := a
	var s := along
	var rows: Array = []
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		s += p.distance_to(last)
		var d := (b - a) / n - Vector3(0, sag * 4.0 * (1.0 - 2.0 * t) / n, 0)
		rows.append([p, d.normalized(), s, sin(PI * t)])
		last = p
	for i in n:
		for q: Array in [[i, -1.0], [i + 1, -1.0], [i, 1.0], [i, 1.0], [i + 1, -1.0], [i + 1, 1.0]]:
			var row: Array = rows[q[0]]
			st.set_normal(row[1])
			st.set_uv(Vector2(q[1], row[2]))
			st.set_uv2(Vector2(r, row[3]))
			st.add_vertex(row[0])
	return s

func _ropes(st: SurfaceTool, col: Color, end: float, twist := 0.0, sway := 0.0) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/drot.gdshader")
	m.set_shader_parameter("colour", col)
	m.set_shader_parameter("twist", twist)
	m.set_shader_parameter("sway", sway)
	var mi := MeshLib.mi(st.commit(), m, Vector3.ZERO, Vector3.ZERO, false)
	mi.extra_cull_margin = 1.0
	if end > 0.0:
		mi.visibility_range_end = end * Game.view_k()
	add_child(mi)
	return mi

static func _strips() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

# --- the village ---------------------------------------------------------------------------------------

func home(id: String) -> Transform3D:
	var h: Array = w.J.houses[id]
	return Transform3D(Basis(Vector3.UP, h[3]), Vector3(h[0], h[1], h[2]))

func _houses() -> void:
	homes = ValleyHomes.new(self)
	add_child(homes)
	homes.build()

## Wood smoke from a chimney, more seen than there is of it.
func _smoke(p: Vector3) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = 18
	g.lifetime = 7.0
	g.preprocess = 7.0
	g.position = p
	g.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 9, 8))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.25, 1, 0.12)
	pm.spread = 8.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 0.8
	pm.gravity = Vector3(0.06, 0.02, 0.03)
	pm.scale_min = 0.8
	pm.scale_max = 1.3
	var sc := CurveTexture.new()
	var c := Curve.new()
	c.max_value = 4.0
	c.add_point(Vector2(0, 0.35))
	c.add_point(Vector2(1, 3.2))
	sc.curve = c
	pm.scale_curve = sc
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	var fade := GradientTexture1D.new()
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.30), Color(1, 1, 1, 0)])
	fade.gradient = gr
	pm.color_ramp = fade
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	q.material = _puff()
	g.draw_pass_1 = q
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_range_end = 90.0
	add_child(g)
	return g

static var _puff_mat: StandardMaterial3D
static func _puff() -> StandardMaterial3D:
	if _puff_mat == null:
		var im := Image.create_empty(64, 64, true, Image.FORMAT_RGBA8)
		var n := FastNoiseLite.new()
		n.seed = 7
		n.frequency = 0.05
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
				var a := smoothstep(1.0, 0.15, d + 0.35 * n.get_noise_2d(x, y))
				im.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
		im.generate_mipmaps()
		_puff_mat = StandardMaterial3D.new()
		_puff_mat.albedo_texture = ImageTexture.create_from_image(im)
		_puff_mat.albedo_color = Color(0.62, 0.63, 0.66)
		_puff_mat.vertex_color_use_as_albedo = true
		_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_puff_mat.roughness = 1.0
	return _puff_mat

## The general store: a false front, a porch of boards along the whole of it (tools/blender/uzlet.py).
func _shop() -> void:
	var xf := home("bolt")
	put("bolt", FALU, xf, 0.0, false)
	put("bolt_teto", FALU, xf, 0.0, false)
	put("bolt_felirat", FALU, xf, 110.0, false)
	paint(put("bolt_szin", FALU, xf, 0.0, false), Color(0.60, 0.20, 0.15))
	paint(put("bolt_disz", FALU, xf, 90.0, false), Color(0.20, 0.30, 0.25))
	var pane := put("bolt_uveg", FALU, xf, 0.0, false)
	pane.set_instance_shader_parameter("lit", 0.0)
	_shade(xf, -4.92, 4.92, 2.90, 2.9, Vector2(0.28, 0.34), 2.76, 5.30)
	_awning(xf, -5.2, 5.2, Vector2(2.95, 2.60), Vector2(4.47, 2.22))
	_awning(xf, -5.0, 5.0, Vector2(2.92, 4.10), Vector2(2.93, 2.60))
	w.shelter(xf.origin, Vector3(10.6, 4.4, 6.6), xf.basis.get_euler().y)
	w.shelter(xf * Vector3(0, 0, 3.72), Vector3(10.4, 2.3, 1.5), xf.basis.get_euler().y)
	Blinds.new().roof(-5.1, 5.1, 3.1, 2.72, 5.12, -4.85, 4.85, -0.35, 2.80).block(-4.85, 4.85, -2.80, 2.80, -0.35, 2.9).wall(Vector2(-4.85, 2.90), Vector2(4.85, 2.90), 2.7, 4.0).put(self, xf)
	solid(xf, Vector3(0, 1.6, 0), Vector3(10.0, 3.6, 6.0))
	w.deck(xf, Vector2(0, 3.70), Vector2(5.07, 0.75), PORCH, true)
	w.deck(xf * Transform3D(Basis(), Vector3(2.40, 0, -3.20)), Vector2.ZERO, Vector2(0.52, 0.30), 0.12)
	for x: float in [-4.80, -1.62, 1.62, 4.80]:
		post(xf, Vector3(x, 0, 4.32), 0.09, 2.2)
	porch_flag(xf, Vector3(1.62, 1.80, 4.375))
	for q: Vector2 in [Vector2(-4.38, 3.29), Vector2(-3.86, 3.26)]:
		post(xf, Vector3(q.x, 0, q.y), 0.22, 0.95)
	for q: Array in [[0.90, 3.20, 0.3], [1.20, 3.23, 1.9]]:
		put("tejeskanna", FALU, xf * Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], PORCH, q[1])), 50.0)
	solid(xf, Vector3(1.05, 0.45, 3.20), Vector3(0.52, 0.7, 0.26))
	var lights: Array = [glow(xf * Vector3(-2.6, 1.6, 3.9), 0.7, 5.0), glow(xf * Vector3(2.6, 1.6, 3.9), 0.7, 5.0), glow(xf * Vector3(0.0, 4.35, 4.1), 0.8, 4.2, LAMP, 60.0)]
	_homes["bolt"] = [pane, lights, null]
	# what Nell has for one night, on a crate by the door
	var c := xf * Transform3D(Basis(Vector3.UP, -0.16), Vector3(-1.10, PORCH, 3.52))
	for q: Array in [["lada", Vector3.ZERO, 0.0], ["abrosz", Vector3.ZERO, 0.0], ["termosz", Vector3(-0.17, 0.302, -0.03), 0.6], ["kolomp", Vector3(0.0, 0.414, 0.03), 0.3], ["talp", Vector3(0.19, 0.303, 0.03), 0.25]]:
		_goods.append(put(q[0], Gear.KIS, c * Transform3D(Basis(Vector3.UP, q[2]), q[1]), 28.0, q[0] == "lada"))
	_goods_body = solid(c, Vector3(0, 0.22, 0), Vector3(0.7, 0.44, 0.46))

const PORCH := 0.155                     # how high the boards before the store lie

## A flag on a pole that goes along `up`; its corner by the top of the pole is at `top`. It is `high` along
## the pole and nearly twice as long (shaders/zaszlo.gdshader). lee: how much of the wind gets to it.
func flag(top: Vector3, up: Vector3, high: float, end: float, lee := 1.0) -> MeshInstance3D:
	var nx := 22 if high > 0.8 else 14
	var ny := 8
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var far_ := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in ny + 1:
		for i in nx + 1:
			p.append(-up * high * j / ny)
			n.append(up)
			uv.append(Vector2(float(i) / nx, float(j) / ny))
			far_.append(Vector2(high * 1.9 * i / nx, high))
			if i < nx and j < ny:
				var k := j * (nx + 1) + i
				idx.append_array(PackedInt32Array([k, k + 1, k + nx + 2, k, k + nx + 2, k + nx + 1]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = far_
	a[Mesh.ARRAY_INDEX] = idx
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	me.custom_aabb = AABB(Vector3.ONE * -high * 2.3, Vector3.ONE * high * 4.6)
	if _cloth == null:
		_cloth = ShaderMaterial.new()
		_cloth.shader = load("res://shaders/zaszlo.gdshader")
		_cloth.set_shader_parameter("cloth", load("res://assets/textures/zaszlo.png"))
	me.surface_set_material(0, _cloth)
	var m := MeshInstance3D.new()
	m.mesh = me
	m.position = top
	m.set_instance_shader_parameter("lee", lee)
	far(m, end)
	add_child(m)
	return m

static var _cloth: ShaderMaterial

## The same on a short pole that leans out from a porch post; p: where its bracket is screwed on (tools/blender/utcai.py).
func porch_flag(xf: Transform3D, p: Vector3) -> void:
	var x := xf * Transform3D(Basis(), p)
	put("zaszlotarto", FALU, x, 60.0)
	var up := (x.basis * Vector3(0, 0.5, 0.866)).normalized()
	flag(x * (Vector3(0, 0.03, 0.045) + Vector3(0, 0.5, 0.866) * 1.10), up, 0.62, 90.0, 0.55)

## A slab one only sees the shadow of, from a = (z, y) to b: the roof of a porch.
func _awning(xf: Transform3D, x0: float, x1: float, a: Vector2, b: Vector2) -> void:
	var m := MeshLib.box(Vector3(x1 - x0, 0.05, a.distance_to(b)), _dark())
	m.transform = xf * Transform3D(Basis(Vector3.RIGHT, atan2(a.y - b.y, b.x - a.x)), Vector3((x0 + x1) * 0.5, (a.y + b.y) * 0.5, (a.x + b.x) * 0.5))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(m)

func _church() -> void:
	var xf := home("templom")
	put("templom", TEMPLOM, xf, 0.0, false)
	put("templom_teto", TEMPLOM, xf, 0.0, false)
	var pane := put("templom_uveg", TEMPLOM, xf, 0.0, false)
	pane.set_instance_shader_parameter("lit", 0.0)
	_homes["templom"] = [pane, [], null]
	_shade(xf, -4.5, 5.8, 3.6, 4.3, Vector2(0.28, 0.44), 4.06, 7.30)
	_shade(xf, 5.7, 8.0, 1.97, 3.05, Vector2(0.24, 0.34), 2.88, 4.74)
	# the shade of the tower, of what stands on it and of the steeple
	var turn := xf.basis.get_euler()
	for m: MeshInstance3D in [MeshLib.box(Vector3(4.3, 8.0, 4.3), _dark(), xf * Vector3(-6.8, 3.5, 0), turn), MeshLib.box(Vector3(3.36, 3.9, 3.36), _dark(), xf * Vector3(-6.8, 9.45, 0), turn),
			MeshLib.cyl(1.40, 2.68, 1.05, _dark(), xf * Vector3(-6.8, 11.87, 0), turn + Vector3(0, PI / 4, 0), 4), MeshLib.cyl(0.02, 1.36, 6.0, _dark(), xf * Vector3(-6.8, 15.38, 0), turn, 8)]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(m)
	Blinds.new().roof(-4.4, 5.7, 3.95, 4.00, 7.18, INF, 5.6, -0.4, 3.5).block(-4.6, 5.6, -3.5, 3.5, -0.4, 4.2).put(self, xf)
	# the tower up to its bell, and what stands behind the nave
	Blinds.new().block(-8.7, -4.8, -2.0, 2.0, -0.4, 7.4).block(-8.35, -5.25, -1.55, 1.55, 9.35, 11.2).block(5.7, 7.95, -1.9, 1.9, -0.4, 2.95).roof(5.7, 8.0, 2.2, 2.85, 4.62, INF, 7.95, -0.4, 1.9).put(self, xf)
	solid(xf, Vector3(-6.8, 3.4, 0), Vector3(4.54, 8.4, 4.54))
	solid(xf, Vector3(0.65, 2.0, 0), Vector3(10.6, 5.2, 7.52))
	solid(xf, Vector3(7.0, 1.6, 0), Vector3(2.34, 4.2, 4.24))
	for i in 3:
		var d := 1.02 - 0.32 * i
		w.deck(xf, Vector2(-9.0 - d * 0.5 + 0.03, 0), Vector2(d * 0.5, 1.5 - 0.26 * i), [0.13, 0.205, 0.31][i])
	w.shelter(xf * Vector3(0.65, 0, 0), Vector3(10.9, 6.0, 8.1), turn.y)
	w.shelter(xf * Vector3(7.0, 0, 0), Vector3(2.5, 4.2, 4.6), turn.y)
	w.shelter(xf * Vector3(-6.8, 0, 0), Vector3(4.6, 14.0, 4.6), turn.y)
	# the clock on three sides, and the bell under it
	for q: Array in [[Vector3(-8.564, 9.98, 0), -PI / 2], [Vector3(-6.8, 9.98, 1.764), 0.0], [Vector3(-6.8, 9.98, -1.764), PI]]:
		var dial := xf * Transform3D(Basis(Vector3.UP, q[1]), q[0])
		put("templom_ora", TEMPLOM, dial, 0.0, false)
		_hands.append([put("templom_mutato_o", TEMPLOM, dial, 0.0, false), put("templom_mutato_p", TEMPLOM, dial, 0.0, false), dial])
	_bell = put("templom_harang", TEMPLOM, xf * Transform3D(Basis(), Vector3(-6.8, 8.62, 0)), 90.0, false)
	put("kocsi_lampas", Gear.GLB, xf * Transform3D(Basis().scaled(Vector3.ONE * 2.2), Vector3(-9.33, 2.60, 1.55)), 60.0, false)
	_homes["templom"][1].append(glow(xf * Vector3(-9.62, 2.25, 1.55), 0.7, 5.0, LAMP, 50.0))

func _street_lamps() -> void:
	var at_: Array = w.J.things.lampa
	var ways := [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [1, 6], [6, 7]]
	var foot: Array = []
	var out: Array = []
	for q: Array in at_:
		foot.append(at(q[0], q[1]))
		out.append(Vector2.ZERO)
	for e: Array in ways:
		var d := Vector2(foot[e[1]].x - foot[e[0]].x, foot[e[1]].z - foot[e[0]].z).normalized()
		for i: int in e:
			out[i] += d if (out[i] as Vector2).dot(d) >= 0.0 else -d
	# four wires from pole to pole, each pair of ends in the same order across the line
	var pegs: Array = []
	for i in foot.size():
		var d: Vector2 = (out[i] as Vector2).normalized()
		var arm := Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), foot[i])
		put("villanyoszlop", FALU, Transform3D(Basis(Vector3.UP, at_[i][2]), foot[i]), 120.0)
		put("villanykar", FALU, arm, 90.0, false)
		var p: Array = []
		for x: float in [-0.46, -0.22, 0.22, 0.46]:
			p.append(arm * Vector3(x, 5.36, 0.085))
		pegs.append(p)
		var lx := Transform3D(Basis(Vector3.UP, at_[i][2]), foot[i])
		post(lx, Vector3.ZERO, 0.16, 3.0)
		put("lampa_bura", FALU, lx, 90.0, false)
		if i in [1, 4, 7]:
			put("trafo", FALU, lx, 90.0, false)
		var bulb := put("lampa_ego", FALU, lx, 120.0, false)
		var l := SpotLight3D.new()
		l.transform = lx * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 4.36, 1.18))
		l.light_color = LAMP
		l.light_energy = 3.2
		l.spot_range = 9.0
		l.spot_angle = 66.0
		l.spot_angle_attenuation = 0.7
		l.spot_attenuation = 0.9
		l.light_volumetric_fog_energy = 1.6
		l.shadow_enabled = true
		l.shadow_blur = 1.5
		l.distance_fade_enabled = true
		l.distance_fade_begin = 55.0
		l.distance_fade_shadow = 12.0      # (and they fade from there on)
		l.distance_fade_length = 10.0
		add_child(l)
		_lamps.append([bulb, l])
	var st := _strips()
	for e: Array in ways:
		var a: Vector3 = foot[e[0]]
		var b: Vector3 = foot[e[1]]
		var n := Vector3(-(b.z - a.z), 0, b.x - a.x)
		var pa: Array = pegs[e[0]].duplicate()
		var pb: Array = pegs[e[1]].duplicate()
		var by := func(p: Vector3, q: Vector3) -> bool: return p.dot(n) < q.dot(n)
		pa.sort_custom(by)
		pb.sort_custom(by)
		for i in 4:
			rope(st, pa[i], pb[i], a.distance_to(b) * (0.022 + 0.003 * _hash(i + e[0] * 7.0)), 0.006, 14)
	# and one from the nearest pole to every gable
	var gables: Array = [home("bolt") * Vector3(-5.0, 4.3, 0.0), home("templom") * Vector3(-8.55, 5.9, 2.26)]
	for id: String in ["haz1", "haz2", "haz3", "haz4", "haz5", "haz6"]:
		gables.append(home(id) * Vector3(-4.98, 3.72, 0.55))
	for g: Vector3 in gables:
		var best := 0
		for i in foot.size():
			if g.distance_to(foot[i]) < g.distance_to(foot[best]):
				best = i
		rope(st, pegs[best][1 if g.x < foot[best].x else 2] - Vector3(0, 0.05, 0), g, g.distance_to(foot[best]) * 0.03, 0.009, 12)
	_ropes(st, Color(0.035, 0.035, 0.04), 140.0)

## Picket fences round the front gardens. What has fallen down lies about or hangs askew.
func _pickets() -> void:
	var stakes: Array = []
	var posts: Array = []
	var rails: Array = []
	for id: String in w.J.pickets:
		var q: Dictionary = w.J.pickets[id]
		var line: Array = q.line
		var s0 := 0.0
		for i in line.size() - 1:
			var a := Vector2(line[i][0], line[i][1])
			var b := Vector2(line[i + 1][0], line[i + 1][1])
			var len := a.distance_to(b)
			var d := (b - a) / len
			var yaw := atan2(-d.y, d.x)
			# the stretches between which there is a gate
			var runs := [Vector2(0.0, len)]
			if q.gate != null and float(q.gate) > s0 and float(q.gate) + 1.0 < s0 + len:
				var g := float(q.gate) - s0
				runs = [Vector2(0.0, g), Vector2(g + 1.02, len)]
				var hinge := a + d * g
				put("kiskapu", FALU, spot(hinge.x + d.x * 0.03, hinge.y + d.y * 0.03, yaw + (1.15 if id != "haz3" else -0.9)), 60.0)
				var out := Vector2(-d.y, d.x)
				var h_ := home(id).origin
				if out.dot(Vector2(h_.x, h_.z) - hinge) > 0.0:
					out = -out
				mailbox(hinge - d * 0.34 + out * 0.30, out, ValleyHomes.HOMES[id][5])
			for r: Vector2 in runs:
				var n := maxi(1, int(round((r.y - r.x) / 2.1)))
				for k in n + 1:
					var p := a + d * lerpf(r.x, r.y, float(k) / n)
					if k == 0 and r.x == 0.0 and i > 0:
						continue
					posts.append(spot(p.x, p.y, yaw))
				for k in n:
					var p0 := a + d * lerpf(r.x, r.y, float(k) / n)
					var p1 := a + d * lerpf(r.x, r.y, float(k + 1) / n)
					var h := _hash(p0.x * 3.1 + p0.y * 1.7)
					for y: float in [0.27, 0.73]:
						if h < float(q.gone) * 0.55 and y > 0.5:
							continue
						var v0 := at(p0.x, p0.y, y)
						var v1 := at(p1.x, p1.y, y - (0.42 if h < float(q.gone) * 0.8 and y > 0.5 else 0.0))
						var x := (v1 - v0).normalized()
						var z := Vector3(-d.y, 0, d.x)
						rails.append(Transform3D(Basis(x * v0.distance_to(v1), z.cross(x) * 0.075, z * 0.034), (v0 + v1) * 0.5 - z * 0.030))
				var m := int((r.y - r.x - 0.1) / 0.125)
				for k in m:
					var t := r.x + 0.05 + (k + 0.5) * (r.y - r.x - 0.1) / m
					var p := a + d * t
					var h := _hash(p.x * 7.7 + p.y * 3.3)
					var gone := h < float(q.gone) * (0.4 + 1.2 * _hash(floorf((s0 + t) / 1.7) + 5.0))
					if gone and _hash(h * 91.0) < 0.7:
						continue
					var xf := spot(p.x, p.y, yaw, 0.02 * _hash(h + 3.0) - 0.01)
					xf.basis = xf.basis * Basis(Vector3.BACK, (h - 0.5) * (0.7 if gone else 0.045))
					stakes.append(xf)
				var c := (a + d * r.x + a + d * r.y) * 0.5
				if id != "haz2":
					solid(Transform3D(Basis(Vector3.UP, yaw), at(c.x, c.y)), Vector3(0, 0.6, 0), Vector3(r.y - r.x, 1.4, 0.14))
			s0 += len
	many(shape_of("kerites", FALU), stakes, 75.0, true)
	many(shape_of("kerites_oszlop", FALU), posts, 75.0)
	many(BoxMesh.new(), rails, 75.0, false, w._plank_mat(Color(0.84, 0.83, 0.78)))
	# where there is no gate it stands by the road
	for id: String in MAIL:
		var q: Array = MAIL[id]
		mailbox(q[0], q[1], ValleyHomes.HOMES[id][5] if ValleyHomes.HOMES.has(id) else Color(0.62, 0.64, 0.64))

const MAIL := {
	"haz2": [Vector2(-4.55, -42.6), Vector2(-1, 0)], "haz7": [Vector2(5.75, 59.4), Vector2(1, 0)], "haz8": [Vector2(11.45, 63.6), Vector2(-1, 0)],
	"haz9": [Vector2(6.70, 81.6), Vector2(1, 0)], "haz10": [Vector2(25.30, 82.6), Vector2(0.30, -0.95)], "halaszhaz": [Vector2(-49.2, 68.6), Vector2(-0.75, -0.66)],
	"malom": [Vector2(-10.7, 119.6), Vector2(0.9, -0.4)],
}

## A mailbox on its post; its door looks towards `to`.
func mailbox(p: Vector2, to: Vector2, col: Color) -> void:
	var xf := spot(p.x, p.y, atan2(to.x, to.y))
	put("leveles", FALU, xf, 60.0)
	paint(put("leveles_szin", FALU, xf, 60.0), col)
	post(xf, Vector3.ZERO, 0.07, 1.0)

func _square() -> void:
	var q: Array = w.J.things.kerekes[0]
	var xf := spot(q[0], q[1], q[2])
	put("kut", FALU, xf, 90.0)
	post(xf, Vector3.ZERO, 0.66, 1.9)
	for p: Array in w.J.things.pad:
		xf = spot(p[0], p[1], p[2])
		xf.origin.y = maxf(xf.origin.y, w.floor_y(p[0], p[1]))      # (one of them stands on the store's porch)
		put("pad", FALU, xf, 70.0)
		solid(xf, Vector3(0, 0.3, 0), Vector3(1.45, 0.7, 0.32))
	var c := w.place("kereszt")
	xf = spot(c.x, c.y, 0.06)
	_marker(xf)
	q = w.J.things.megallo[0]
	xf = spot(q[0], q[1], q[2])
	put("megallo", MEZO, xf, 100.0)
	solid(xf, Vector3(0, 1.0, -0.55), Vector3(3.0, 2.2, 0.42))
	for s: float in [-1.0, 1.0]:
		solid(xf, Vector3(s * 1.45, 1.0, 0.0), Vector3(0.12, 2.2, 1.5))
	post(xf, Vector3(2.2, 0, 0.92), 0.05)
	for s in 2:
		var l := words("BUS STOP", 0.27, 0.074, Color(0.93, 0.93, 0.90), "Fredoka", 2)
		l.transform = xf * Transform3D(Basis(Vector3.UP, PI * s), Vector3(2.2, 2.127, [0.9225, 0.9115][s]))
		add_child(l)
	w.shelter(xf.origin, Vector3(3.3, 2.2, 1.9), q[2])
	# the farms further out fetch their mail here
	xf = xf * Transform3D(Basis(Vector3.UP, 0.06), Vector3(-2.75, 0, 0.60))
	xf.origin.y = w.ground_y(xf.origin.x, xf.origin.z)
	put("postasor", FALU, xf, 60.0)
	solid(xf, Vector3(0, 0.5, 0), Vector3(1.9, 1.1, 0.2))

const MARKER := ["SNAIL HOLLOW", "Settled in 1871 by six families\nwho were on their way to Oregon\nuntil it started to rain.", "The snails were here first."]

## What the plate by the road says about this place.
func _marker(xf: Transform3D) -> void:
	var m := put("emlektabla", FALU, xf, 90.0)
	post(xf, Vector3.ZERO, 0.08, 2.0)
	var gold := Color(0.90, 0.74, 0.38)
	for s in 2:
		var face := Transform3D(Basis(Vector3.UP, PI * s), Vector3.ZERO)
		for q: Array in [[MARKER[0], 0.80, 0.088, 1.795, "Fredoka", 4], [MARKER[1], 0.88, 0.215, 1.590, "Nunito", 2], [MARKER[2], 0.80, 0.055, 1.385, "Nunito", 3]]:
			var l := words(q[0], q[1], q[2], gold, q[4], q[5])
			l.transform = face * Transform3D(Basis(), Vector3(0, q[3], 0.0185))
			m.add_child(l)

# --- the festival's stage ---------------------------------------------------------------------------------

## By the church wall stands what is left of the stage of 1987. Once the village can pay for the timber it
## is a stage again: steps, curtain, painted boards, bulbs, benches on the lawn and pennants over them.
func _festival() -> void:
	stage = Transform3D(Basis(), at(STAGE.x, STAGE.y) * Vector3(1, 0, 1) + Vector3(0, w.ground_y(STAGE.x, STAGE.y + 1.6), 0))
	var xf := stage
	_stage.old.append(put("szinpad_regi", SZINPAD, xf, 90.0))
	_stage.rubble.append(solid(xf, Vector3(0, 0.9, -0.1), Vector3(6.3, 2.4, 3.6)))
	var from := get_child_count()
	put("szinpad", SZINPAD, xf, 110.0)
	var bulbs := put("szinpad_egok", SZINPAD, xf, 90.0, false)
	bulbs.set_instance_shader_parameter("lit", 1.0)
	bulbs.set_instance_shader_parameter("run", 0.0)
	_bulbs = bulbs
	put("emelveny", SZINPAD, xf * Transform3D(Basis(), PODIUM), 40.0)
	put("mikrofon", SZINPAD, xf * Transform3D(Basis(), Vector3(-0.98, 0.62, 1.02)), 30.0, false)
	for s: float in [-1.0, 1.0]:
		put("hangfal", SZINPAD, xf * Transform3D(Basis(Vector3.UP, -s * 0.35), Vector3(s * 2.34, 0.62, -0.72)), 40.0)
	_spots = [glow(xf * Vector3(0, 2.45, 0.35), 1.5, 5.5, Color(1.0, 0.80, 0.56), 60.0), glow(xf * Vector3(0, 3.1, 2.7), 0.8, 6.0, Color(1.0, 0.74, 0.46), 60.0)]
	var seats: Array = []
	for i in 6:
		var x := STAGE.x + (-1.35 if i % 2 == 0 else 1.35) + 0.07 * sin(i * 2.3)
		var z := STAGE.y + 4.35 + 0.92 * (i / 2)
		var b := spot(x, z, 0.05 * sin(i * 4.1))
		seats.append(b)
		_stage.walls.append(solid(b, Vector3(0, 0.25, 0), Vector3(1.9, 0.5, 0.3), 0.0, false))
	many(shape_of("loca", SZINPAD), seats, 50.0, true)
	# pennants from the roof to the poles by the road, and across between them
	var ends: Array[Vector3] = [xf * Vector3(-3.30, 2.86, 1.95), xf * Vector3(3.30, 2.86, 1.95)]
	var poles: Array[Vector3] = [at(w.J.things.lampa[1][0], w.J.things.lampa[1][1], 3.7), at(w.J.things.lampa[0][0], w.J.things.lampa[0][1], 3.7)]
	var lines := [[ends[0], poles[0]], [ends[1], poles[1]], [ends[0], poles[1]], [ends[1], poles[0]]]
	var cord := _strips()
	var flags: Array = [[], [], [], []]
	for l: Array in lines:
		var a: Vector3 = l[0]
		var b: Vector3 = l[1]
		var long := a.distance_to(b)
		var sag := long * 0.045
		rope(cord, a, b, sag, 0.006, int(long * 1.5))
		var n := int(long / 0.34)
		for i in range(1, n):
			var t := float(i) / n
			var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
			var d := (b - a) / long - Vector3(0, sag * 4.0 * (1.0 - 2.0 * t) / long, 0)
			var x := d.normalized()
			var side := x.cross(Vector3.UP).normalized()
			var tilt := Basis(x, 0.30 * sin(i * 1.7 + a.x))
			flags[i % 4].append(Transform3D(tilt * Basis(x, side.cross(x), side), p))
	_ropes(cord, Color(0.62, 0.56, 0.46), 60.0)
	for i in 4:
		many(shape_of("zaszlo_" + "abcd"[i], SZINPAD), flags[i], 55.0)
	for i in range(from, get_child_count()):
		if not get_child(i) is StaticBody3D:
			_stage.new.append(get_child(i))
	# one walks up the steps; everywhere else its edges keep people on it, and off it
	_stage.floors.append(w.deck(xf, Vector2(0, -0.09), Vector2(3.05, 1.71), 0.62, true))
	for i in 3:
		_stage.floors.append(w.deck(xf, Vector2(-1.74, 2.325 - 0.27 * i), Vector2(0.58, 0.145), 0.155 * (i + 1), true))
	for q: Array in [[Vector3(-3.03, 1.0, -0.1), Vector3(0.12, 2.6, 3.5)], [Vector3(3.03, 1.0, -0.1), Vector3(0.12, 2.6, 3.5)], [Vector3(0, 1.2, -1.58), Vector3(6.1, 3.0, 0.34)],
			[Vector3(-2.70, 0.9, 1.62), Vector3(0.72, 2.2, 0.12)], [Vector3(0.96, 0.9, 1.62), Vector3(4.18, 2.2, 0.12)],
			[Vector3(-2.33, 0.7, 2.05), Vector3(0.10, 1.6, 0.92)], [Vector3(-1.15, 0.7, 2.05), Vector3(0.10, 1.6, 0.92)],
			[Vector3(-2.62, 1.6, 1.26), Vector3(0.55, 2.0, 0.34)], [Vector3(2.62, 1.6, 1.26), Vector3(0.55, 2.0, 0.34)],
			[Vector3(0, 1.0, 0.55), Vector3(0.52, 0.8, 0.52)], [Vector3(-2.34, 1.0, -0.72), Vector3(0.52, 0.9, 0.48)], [Vector3(2.34, 1.0, -0.72), Vector3(0.52, 0.9, 0.48)]]:
		_stage.walls.append(solid(xf, q[0], q[1], 0.0, false))

## The stage's bulbs and its two lamps; run: the bulbs chase each other round (the festival).
func stage_lights(on: bool, run := 0.0) -> void:
	_bulbs.set_instance_shader_parameter("lit", 1.0 if on else 0.0)
	_bulbs.set_instance_shader_parameter("run", run if on else 0.0)
	for i in 2:
		_spots[i].light_energy = [1.5, 0.8][i] if on else 0.0

func _show_stage() -> void:
	var on := _has("szinpad")
	for n: Node3D in _stage.new:
		n.visible = on
	for n: Node3D in _stage.old:
		n.visible = not on
	for b: StaticBody3D in _stage.walls:
		b.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for b: StaticBody3D in _stage.rubble:
		b.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	for i: int in _stage.floors:
		w.deck_shown(i, on)

# --- the meadow -------------------------------------------------------------------------------------------

const INTO_WIND := 2.714                 # the turn at which +x looks to where the wind comes from (shaders/wind.gdshaderinc)
const BALES := [[107.5, 21.0, 0.15], [118.0, 19.6, -0.10], [131.0, 20.8, 0.05], [139.5, 24.5, 0.30], [112.6, 29.5, 0.08], [124.4, 30.2, -0.18], [136.0, 33.4, 0.02], [119.5, 38.0, 0.12], [131.4, 39.4, 1.45]]

func _meadow() -> void:
	var c := w.place("kut")
	var xf := spot(c.x, c.y, 0.35)
	put("szelkut", MEZO, xf, 170.0)
	solid(xf, Vector3(0, 1.2, 0), Vector3(2.0, 2.8, 2.0))
	post(xf, Vector3(0, 0, 2.02), 0.99, 0.66)
	_vane = put("szelkut_fej", MEZO, Transform3D(Basis(Vector3.UP, INTO_WIND), xf * Vector3(0, 6.42, 0)), 200.0)
	_sails = Gear.part("szelkut_kerek", Vector3(0.40, 0.42, 0), MEZO)
	far(_sails, 200.0)
	_vane.add_child(_sails)
	# straw in round bales: three in a heap here and there, the rest where the baler has dropped them
	var straw: Array = []
	for i in 5:
		c = w.place("kazal%d" % (i + 1))
		xf = spot(c.x, c.y, i * 2.1)
		for q: Vector3 in [Vector3(0.03, 0, -0.625), Vector3(-0.04, 0, 0.625), Vector3(0.05, 1.03, 0.02)]:
			straw.append(xf * Transform3D(Basis(Vector3.UP, 0.05 * sin(i * 3.0 + q.z * 9.0) + (PI if _hash(i + q.z) > 0.5 else 0.0)), q))
		solid(xf, Vector3(0, 0.55, 0), Vector3(1.16, 1.2, 2.46))
		solid(xf, Vector3(0, 1.6, 0), Vector3(1.16, 1.2, 1.16), 0.0, false)
	for q: Array in BALES:
		xf = spot(q[0], q[1], q[2])
		straw.append(xf)
		solid(xf, Vector3(0, 0.55, 0), Vector3(1.16, 1.2, 1.16))
	many(shape_of("bala", MEZO), straw, 150.0, true)
	var k := 0
	for q: Array in w.J.things.kaptar:
		xf = spot(q[0], q[1], q[2])
		put("kaptar_" + "abcab"[k], MEZO, xf, 80.0)
		solid(xf, Vector3(0, 0.45, 0), Vector3(0.55, 1.1, 0.55))
		k += 1
	for q: Array in w.J.things.madarijeszto:
		xf = spot(q[0], q[1], q[2])
		put("madarijeszto", MEZO, xf, 100.0)
		post(xf, Vector3.ZERO, 0.1, 1.8)
	# the old rail fences
	var rails: Array = []
	for q: Array in w.J.things.karam:
		var d := Vector2(cos(q[2]), -sin(q[2])) * 1.25
		var a := at(q[0] - d.x, q[1] - d.y)
		var b := at(q[0] + d.x, q[1] + d.y)
		var x := (b - a) / 2.5
		rails.append(Transform3D(Basis(x, Vector3.UP, Basis(Vector3.UP, q[2]).z), a))
		solid(Transform3D(Basis(Vector3.UP, q[2]), (a + b) * 0.5), Vector3(0, 0.5, 0), Vector3(2.5, 1.3, 0.16))
	many(shape_of("karam", MEZO), rails, 110.0, true)

# --- the fences --------------------------------------------------------------------------------------------

func _fences() -> void:
	# round the wood: game netting between posts
	var posts: Array = []
	var st := _strips()
	for line: Array in w.J.fences.vad:
		var s := 0.0
		for i in line.size():
			var p := Vector2(line[i][0], line[i][1])
			var a := Vector2(line[maxi(i - 1, 0)][0], line[maxi(i - 1, 0)][1])
			var b := Vector2(line[mini(i + 1, line.size() - 1)][0], line[mini(i + 1, line.size() - 1)][1])
			var d := (b - a).normalized()
			var xf := spot(p.x, p.y, atan2(-d.y, d.x), -0.04 * _hash(p.x))
			xf.basis = xf.basis * Basis(Vector3.RIGHT, (_hash(p.y) - 0.5) * 0.07)
			posts.append(xf)
			if i == 0:
				continue
			var n := 3
			var side := Vector3(-d.y, 0, d.x) * 0.049
			var len := a.distance_to(p)
			for k in n:
				var p0 := a.lerp(p, float(k) / n)
				var p1 := a.lerp(p, float(k + 1) / n)
				var v0 := at(p0.x, p0.y) + side
				var v1 := at(p1.x, p1.y) + side
				var s0 := s + len * k / n
				var s1 := s + len * (k + 1) / n
				for v: Array in [[v0, s0, 0.0], [v1, s1, 0.0], [v1, s1, 1.95], [v0, s0, 0.0], [v1, s1, 1.95], [v0, s0, 1.95]]:
					st.set_normal(Vector3(-d.y, 0, d.x))
					st.set_uv(Vector2(v[1], v[2]))
					st.add_vertex((v[0] as Vector3) + Vector3(0, v[2], 0))
			s += len
		_wall(line, 3.0)
	many(shape_of("vadoszlop", MEZO), posts, 120.0, true)
	var net := ShaderMaterial.new()
	net.shader = load("res://shaders/halo.gdshader")
	var mi := MeshLib.mi(st.commit(), net, Vector3.ZERO, Vector3.ZERO, false)
	mi.visibility_range_end = 90.0 * Game.view_k()
	add_child(mi)
	# round the marsh: two live ropes on stakes
	var stakes: Array = []
	st = _strips()
	for line: Array in w.J.fences.villany:
		var last: Array = []
		var s := 0.0
		for i in line.size():
			var p := Vector2(line[i][0], line[i][1])
			var a := Vector2(line[maxi(i - 1, 0)][0], line[maxi(i - 1, 0)][1])
			var b := Vector2(line[mini(i + 1, line.size() - 1)][0], line[mini(i + 1, line.size() - 1)][1])
			var d := (b - a).normalized()
			var xf := spot(p.x, p.y, atan2(-d.y, d.x), 0.03 * _hash(p.x) - 0.02)
			xf.basis = xf.basis * Basis(Vector3.RIGHT, (_hash(p.y) - 0.5) * 0.12) * Basis(Vector3.BACK, (_hash(p.x + 2.0) - 0.5) * 0.10)
			stakes.append(xf)
			var here := [xf * Vector3(0, 0.42, 0.060), xf * Vector3(0, 0.82, 0.060)]
			if i > 0:
				var e := s
				for k in 2:
					e = rope(st, last[k], here[k], 0.035 + 0.02 * _hash(p.x + k), 0.0042, 5, s)
				s = e
			last = here
		_wall(line, 2.2)
	many(shape_of("villanykaro", MEZO), stakes, 70.0, true)
	_ropes(st, Color(0.86, 0.87, 0.84), 90.0, 16.0, 0.02)
	_fence_gates()

## A thin wall along a fence, reaching into the ground and over everybody's head.
func _wall(line: Array, up: float) -> void:
	var f := PackedVector3Array()
	for i in line.size() - 1:
		var a := at(line[i][0], line[i][1])
		var b := at(line[i + 1][0], line[i + 1][1])
		var lo := Vector3(0, -1.0, 0)
		var hi := Vector3(0, up, 0)
		f.append_array(PackedVector3Array([a + lo, b + lo, b + hi, a + lo, b + hi, a + hi]))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(f)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)

func _fence_gates() -> void:
	for id: String in w.J.gates:
		var g: Array = w.J.gates[id]
		var a := Vector2(g[0], g[1])
		var b := Vector2(g[2], g[3])
		var d := (b - a).normalized()
		var yaw := atan2(-d.y, d.x)
		var e := {"map": "erdo" if id in ["hid", "csapas"] else "mocsar", "leaves": [], "shut": [], "open": [], "k": 0.0}
		var c := (a + b) * 0.5
		var mid := Transform3D(Basis(Vector3.UP, yaw), at(c.x, c.y))
		e.body = MeshLib.static_box(self, Vector3(a.distance_to(b), 4.0, 0.14), mid.origin + Vector3(0, 1.0, 0), yaw)
		if e.map == "erdo":
			# two leaves of netting, a padlock and what the forester has to say
			var out := 1.0 if id == "hid" else -1.0
			for s in 2:
				var p := a if s == 0 else b
				var leaf := put("vadkapu", MEZO, spot(p.x, p.y, yaw + PI * s), 100.0)
				e.leaves.append([leaf, yaw + PI * s, yaw + PI * s + (1.75 if s == 0 else -1.75) * out])
				var w2 := (b - a).length() * 0.5 - 0.02
				leaf.scale.x = w2 / 1.56
			e.shut.append(put("lakat", MEZO, mid * Transform3D(Basis(), Vector3(0, 0.98, 0.07)), 25.0, false))
			for s in 2:
				# one board on each leaf, to be read from the one side and from the other
				var board := Gear.part("tabla_badog", Vector3(0.80, 1.30, 0.034), MEZO)
				board.rotation.z = 0.03 - 0.05 * s
				far(board, 60.0)
				var l := words(Game.en("sign_vad"), 0.52, 0.20, Color(0.09, 0.08, 0.08), "Nunito", 4)
				l.position = Vector3(0, 0, 0.0055)
				board.add_child(l)
				(e.leaves[s][0] as Node3D).add_child(board)
		else:
			# two ropes with spring handles and a little sign on the upper one
			var st := _strips()
			var t0 := spot(a.x, a.y, yaw)
			var t1 := spot(b.x, b.y, yaw)
			for y: float in [0.42, 0.82]:
				rope(st, t0 * Vector3(0, y, 0.06), t1 * Vector3(0, y, 0.06), 0.05, 0.0042, 6)
			e.shut.append(_ropes(st, Color(0.86, 0.87, 0.84), 90.0, 16.0, 0.02))
			var tab := put("tabla_villany", MEZO, mid * Transform3D(Basis(), Vector3(0.1, 0.785, 0.06)), 40.0, false)
			e.shut.append(tab)
			# let down: the ropes lie coiled at the foot of the stake
			var coil := _strips()
			for k in 26:
				var a0 := k * 0.62
				var a1 := (k + 1) * 0.62
				var r := 0.13 + 0.03 * _hash(k)
				rope(coil, t0 * Vector3(cos(a0) * r, 0.05 + 0.002 * k, 0.16 + sin(a0) * r), t0 * Vector3(cos(a1) * r, 0.05 + 0.002 * k, 0.16 + sin(a1) * r), 0.0, 0.0042, 1, a0 * r)
			e.open.append(_ropes(coil, Color(0.86, 0.87, 0.84), 40.0, 16.0))
		_gates[id] = e
	# what makes it tick
	var l: Array = w.J.gates.lap
	var dd := Vector2(l[2] - l[0], l[3] - l[1]).normalized()
	var xf := spot(l[0] - dd.x * 0.9, l[1] - dd.y * 0.9, atan2(-dd.y, dd.x))
	xf.origin += xf.basis.z * -0.35
	put("villanydoboz", MEZO, xf, 60.0)
	post(xf, Vector3(0, 0, 0.05), 0.16, 1.2)
	xf.basis = xf.basis.orthonormalized()

# --- the bridge, the ruin -----------------------------------------------------------------------------------

func _bridge() -> void:
	var c := Vector3(w._br_c.x, (w._br_y.x + w._br_y.y) * 0.5, w._br_c.y)
	var xf := Transform3D(Basis(Vector3.UP, atan2(-w._br_d.x, -w._br_d.y)), c)
	put("hid", HID, xf)
	for s: float in [-1.0, 1.0]:
		# the parapets, down to the bed: nobody walks under it
		solid(xf, Vector3(s * 1.80, -0.6, 0), Vector3(0.40, 5.0, 10.1))
	put("kocsi_lampas", Gear.GLB, xf * Transform3D(Basis().scaled(Vector3.ONE * 1.6), Vector3(1.58, 1.16, 4.9)), 50.0, false)

const RUIN_WALLS := [[Vector2(-3.75, -2.6), Vector2(3.75, -2.6)], [Vector2(-3.5, 2.85), Vector2(-3.5, -2.85)], [Vector2(3.5, -2.85), Vector2(3.5, 2.85)],
	[Vector2(3.75, 2.6), Vector2(1.52, 2.6)], [Vector2(0.48, 2.6), Vector2(-3.75, 2.6)]]
const HATCH := Vector2(-1.45, -1.2)

func _ruin() -> void:
	var c := w.place("rom")
	var xf := Transform3D(Basis(), Vector3(c.x, w.J.ruin_y, c.y))
	put("rom", HID, xf)
	put("rom_gerenda", HID, xf, 90.0)
	put("rom_akna", HID, xf, 40.0, false)
	_lid = put("rom_csapo", HID, xf * Transform3D(Basis(), Vector3(HATCH.x, 0.18, HATCH.y - 0.45)), 60.0)
	for q: Array in RUIN_WALLS:
		var m: Vector2 = (q[0] + q[1]) * 0.5
		var along := absf(q[1].x - q[0].x) > absf(q[1].y - q[0].y)
		var l := (q[0] as Vector2).distance_to(q[1])
		solid(xf, Vector3(m.x, 1.2, m.y), Vector3(l, 2.8, 0.54) if along else Vector3(0.54, 2.8, l))
	solid(xf, Vector3(1.65, 0.5, 0.18), Vector3(3.3, 1.2, 0.2), 0.49)
	solid(xf, Vector3(HATCH.x, 0.2, HATCH.y), Vector3(1.36, 0.6, 1.24))
	_hatch = {"id": "", "pos": xf * Vector3(HATCH.x, 0.3, HATCH.y), "r": 1.0, "prompt": ""}
	w.interactables.append(_hatch)
	show_hatch()
	_lid_k = 1.0 if _lid_open else 0.0
	_lid.rotation.x = -1.95 * _lid_k

var _hatch := {}

## The lid over the cellar steps: under lock and key until the team has bought the cellar, open from then on.
func show_hatch() -> void:
	if _hatch.is_empty():
		return
	_lid_open = Maps.unlocked("pince")
	_hatch.id = "pince:le" if _lid_open else "pince:zar"
	_hatch.prompt = "use_hatch" if _lid_open else "use_hatch_shut"

func hatch_at() -> Vector3:
	return _hatch.pos

## Where one comes out of it: [the place, which way one looks].
func hatch_side() -> Array:
	return [(_hatch.pos as Vector3) + Vector3(1.05, 0.0, 0.35), -PI / 2.0 - 0.5]

# --- the marsh ----------------------------------------------------------------------------------------------

func _walkway() -> void:
	var p := w._walk
	var step := p[0].distance_to(p[1])
	var n := int((p.size() - 1) * step / 2.0)
	var lots := [[], [], []]
	var legs: Array = []
	var top := float(w.J.water) + WorldValley.DECK
	for i in n + 1:
		var s := i * 2.0
		var a := p[clampi(int((s - 1.0) / step), 0, p.size() - 1)]
		var b := p[clampi(int((s + 1.0) / step), 0, p.size() - 1)]
		var c := p[clampi(int(s / step), 0, p.size() - 1)]
		var d := (b - a).normalized()
		var h := _hash(i * 3.7)
		var xf := Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(c.x, top + (0.004 if i % 2 else -0.004), c.y))
		legs.append(xf * Transform3D(Basis(), Vector3(0, -0.02, 1.0)))
		xf.basis = xf.basis * Basis(Vector3.BACK, (h - 0.5) * 0.03) * Basis(Vector3.UP, PI if i % 3 == 1 else 0.0)
		lots[int(h * 2.99)].append(xf)
	for k in 3:
		many(shape_of("pallo_" + "abc"[k], MEZO), lots[k], 110.0, true)
	many(shape_of("pallo_cov", MEZO), legs, 90.0)

func _marsh() -> void:
	var wy := float(w.J.water)
	# the reed cutter's boat beside the boards
	var a := w._walk[70]
	var b := w._walk[74]
	var d := (b - a).normalized()
	var c := a + Vector2(-d.y, d.x) * 1.45
	var boat := Transform3D(Basis(Vector3.UP, atan2(d.x, d.y) + 0.10), Vector3(c.x, wy, c.y))
	put("ladik", MEZO, boat, 90.0)
	WorldValley.afloat(w.marsh, boat, wy, "ladik")
	solid(boat, Vector3(0, 0.2, -0.1), Vector3(1.0, 1.6, 4.6))
	for q: Array in w.J.things.nadkup:
		var xf := spot(q[0], q[1], q[2])
		put("nadkup", MEZO, xf, 120.0)
		post(xf, Vector3.ZERO, 0.75, 2.2)
	var l: Array = w.J.things.leshely[0]
	var hide := spot(l[0], l[1], l[2], 0.22)
	put("leshely", MEZO, hide, 110.0)
	solid(hide, Vector3(0, 0.7, -0.95), Vector3(2.4, 2.6, 0.14))
	solid(hide, Vector3(0, 0.3, -0.10), Vector3(2.2, 0.9, 0.3))
	for s: float in [-1.0, 1.0]:
		solid(hide, Vector3(s * 1.15, 0.7, 0), Vector3(0.14, 2.6, 2.0))
	w.deck(hide, Vector2(0, 0), Vector2(1.2, 1.0), 0.0, true)
	w.shelter(hide.origin, Vector3(2.7, 2.1, 2.4), l[2])
	# the heron, where it can be seen from the boards
	_heron_at = _shallows(Vector2(110.0, -45.0), 5.0)
	_heron = Node3D.new()
	_heron.position = _heron_at
	_heron.rotation.y = 0.8
	add_child(_heron)
	var stands := Gear.part("gem", Vector3.ZERO, MEZO)
	stands.name = "stands"
	far(stands, 90.0)
	_heron.add_child(stands)
	var flies := Node3D.new()
	flies.name = "flies"
	flies.visible = false
	flies.add_child(Gear.part("gem_repul", Vector3.ZERO, MEZO))
	for s: float in [1.0, -1.0]:
		var wing := Gear.part("gem_szarny", Vector3.ZERO, MEZO)
		wing.name = "wing%d" % int(s)
		if s < 0.0:
			wing.scale.x = -1.0
		flies.add_child(wing)
	_heron.add_child(flies)
	# frogs on the edges of the water
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var made := 0
	for i in 900:
		var q := w._walk[r.randi_range(6, w._walk.size() - 6)] + Vector2.from_angle(r.randf() * TAU) * r.randf_range(1.0, 4.0)
		var y := w.ground_y(q.x, q.y) - wy
		if y < 0.01 or y > 0.10 or w.is_solid(q.x, q.y):
			continue
		put("beka", MEZO, Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3.ONE * r.randf_range(0.8, 1.35)), at(q.x, q.y, 0.0)), 16.0, false)
		made += 1
		if made >= 9:
			break

## A place near p where the water is a hand deep; the heron's feet are on the ground there.
func _shallows(p: Vector2, r: float) -> Vector3:
	var best := Vector3(p.x, w.ground_y(p.x, p.y), p.y)
	var bd := INF
	for j in 24:
		for i in 24:
			var q := p + Vector2(i - 11.5, j - 11.5) * r / 11.5
			var d := absf(w.water_depth(q.x, q.y) - 0.16)
			if d < bd:
				bd = d
				best = Vector3(q.x, w.ground_y(q.x, q.y), q.y)
	return best

# --- the wood and the hill -------------------------------------------------------------------------------------

func _wood() -> void:
	var c := w.place("les")
	var xf := spot(c.x, c.y, PI / 2)
	put("magasles", MEZO, xf, 130.0)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			post(xf, Vector3(sx * 0.9, 0, sz * 0.87), 0.1)
	solid(xf, Vector3(0, 1.0, 1.35), Vector3(0.6, 2.4, 0.7))
	_loft("magasles", xf, 2.745, Vector2(0.28, 0.30), 0.0, 2.05)
	for q: Array in w.J.things.rakas:
		xf = spot(q[0], q[1], q[2])
		put("rakas", MEZO, xf, 110.0)
		solid(xf, Vector3(0, 0.5, 0), Vector3(2.3, 1.6, 2.7))

func _hill() -> void:
	var xf := home("preshaz")
	put("preshaz", HEGY, xf, 0.0, false)
	put("preshaz_teto", HEGY, xf, 0.0, false)
	var pane := put("preshaz_uveg", HEGY, xf, 0.0, false)
	pane.set_instance_shader_parameter("lit", 1.0)
	_shade(xf, -3.06, 3.06, 2.06, 2.0, Vector2(0.28, 0.46), 1.80, 4.0)
	w.shelter(xf.origin, Vector3(6.8, 3.6, 5.2), xf.basis.get_euler().y)
	solid(xf, Vector3(0, 1.5, 0), Vector3(6.3, 3.4, 4.3))
	w.deck(xf, Vector2(-0.35, 2.30), Vector2(0.95, 0.20), 0.06)
	put("lugas", HEGY, xf * Transform3D(Basis(), Vector3(0, 0, 2.1)), 100.0)
	Game.breathe()
	var leaves := MeshLib.mi(Crops.arbour(2.38, 1.65), VegLib.veined_mat("vine"))
	leaves.transform = xf * Transform3D(Basis(), Vector3(2.11, 2.19, 3.025))
	far(leaves, 70.0)
	add_child(leaves)
	for q: Vector2 in [Vector2(0.86, 3.95), Vector2(3.36, 3.95)]:
		post(xf, Vector3(q.x, 0, q.y), 0.07)
	for q: Array in [["aszok", Vector3(-1.95, 0, 3.0), 0.5, 80.0, Vector3(0.8, 1.0, 1.0)], ["szolopres", Vector3(-3.3, 0, 3.6), 0.2, 80.0, Vector3(1.3, 1.7, 1.1)],
			["demizson", Vector3(2.75, 0, 2.45), 0.3, 45.0, Vector3(0.36, 0.5, 0.36)], ["demizson", Vector3(2.35, 0, 2.38), 1.3, 45.0, Vector3(0.36, 0.5, 0.36)]]:
		var x := _level(xf, q[1], q[2])
		put(q[0], HEGY, x, q[3])
		solid(x, Vector3(0.0, (q[4] as Vector3).y * 0.5, 0), q[4])
	var seat := _level(xf, Vector3(1.55, 0, 2.42), 0.0)
	put("pad", FALU, seat, 60.0)
	solid(seat, Vector3(0, 0.3, 0), Vector3(1.45, 0.7, 0.32))
	put("kocsi_lampas", Gear.GLB, xf * Transform3D(Basis().scaled(Vector3.ONE * 1.6), Vector3(-1.45, 1.70, 2.34)), 70.0, false)
	glow(xf * Vector3(-1.45, 1.45, 2.75), 0.9, 6.0, Color(1.0, 0.62, 0.28), 110.0)
	# the lookout above it
	var t: Array = w.J.houses.kilato
	xf = spot(t[0], t[2], t[3])
	put("kilato", MEZO, xf)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			post(xf, Vector3(sx * 1.42, 0, sz * 1.42), 0.16)
	solid(xf, Vector3(0, 1.0, 1.95), Vector3(0.6, 2.4, 0.9))
	_loft("kilato", xf, 5.204, Vector2(0.80, 0.80), 0.2, 2.85)

## The place at p in a house's frame, down on the ground there.
func _level(xf: Transform3D, p: Vector3, turn: float) -> Transform3D:
	var q := xf * p
	return Transform3D(xf.basis * Basis(Vector3.UP, turn), at(q.x, q.z))

## A floor up a ladder, `y` over the foot of xf, `half` how far you can go on it to either side; the ladder
## leans against its +z side with its foot at z = foot.
func _loft(id: String, xf: Transform3D, y: float, half: Vector2, x: float, foot: float) -> void:
	w.lofts[id] = {"at": xf * Transform3D(Basis(), Vector3(0, y, 0)), "half": half, "foot": xf * Vector3(x, 0, foot), "yaw": xf.basis.get_euler().y}
	w.interactables.append({"id": "up:" + id, "pos": xf * Vector3(x, 1.15, foot - 0.45), "r": 0.8, "prompt": "use_up"})
	w.interactables.append({"id": "down:" + id, "pos": xf * Vector3(x, y + 0.45, half.y + 0.42), "r": 0.6, "prompt": "use_down"})

## What grandpa hid out here: four of the five torn pages (the last one is down in the cellar).
func _pages() -> void:
	var lp := LostPages.new(w)
	w.pages = lp
	add_child(lp)
	# on one leg of the wind pump
	var c := w.place("kut")
	var xf := spot(c.x, c.y, 0.35)
	lp.add("kut", xf * Transform3D(Basis(Vector3.BACK, -0.119) * Basis(Vector3.UP, -PI / 2), Vector3(-0.858, 1.05, 0.794)))
	lp.track("kut", _way(xf, [[0.2, 4.9], [-0.9, 3.9], [-1.65, 2.9], [-1.75, 1.9], [-1.55, 1.25], [-1.14, 0.90]]))
	# in the ruin, on the wall across from the door
	c = w.place("rom")
	xf = Transform3D(Basis(), Vector3(c.x, w.J.ruin_y, c.y))
	lp.add("rom", xf * Transform3D(Basis(), Vector3(2.6, 1.05, -2.325)))
	lp.track("rom", _way(xf, [[1.1, 5.4], [0.8, 3.8], [1.05, 2.4], [0.55, 1.2], [0.7, -0.3], [1.5, -1.5], [2.5, -2.2]]))
	# in the hide in the marsh, beside the slit
	var l: Array = w.J.things.leshely[0]
	xf = spot(l[0], l[1], l[2], 0.22)
	lp.add("les", xf * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-1.055, 1.02, 0.10)), 0.0, true)
	lp.track("les", _way(xf, [[0.75, 0.85], [0.35, 0.35], [-0.35, 0.55], [-0.85, 0.35], [-1.0, 0.12]]), xf.origin.y)
	# and up on the lookout
	var t: Array = w.J.houses.kilato
	xf = spot(t[0], t[2], t[3])
	var log := Basis(Quaternion(Vector3.UP, Vector3(0.058, 0.95, 0.062).normalized()))       # (the corner post leans in)
	lp.add("kilato", xf * Transform3D(log * Basis(Vector3.UP, PI / 4), Vector3(-1.042, 6.27, -1.049)), 0.100)
	lp.track("kilato", _way(xf, [[0.9, 0.85], [0.2, 0.35], [0.45, -0.35], [-0.3, -0.45], [-0.9, -0.95]]), (xf * Vector3(0, 5.204, 0)).y)

## A line of places given in a building's own frame, on the map.
static func _way(xf: Transform3D, pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: Array in pts:
		var p := xf * Vector3(q[0], 0, q[1])
		out.append(Vector2(p.x, p.z))
	return out

# --- signs ---------------------------------------------------------------------------------------------------

## Which way the arms of each signpost point: words and a place on the way there.
const WAYS := [
	[["sign_falu", Vector2(-11.6, -26.0)], ["map_mocsar", Vector2(30.0, -24.0)], ["sign_ret", Vector2(-40.0, -11.4)], ["map_bazis", Vector2(-6.3, -8.5)]],
	[["map_erdo", Vector2(-40.0, -92.0)], ["sign_hegy", Vector2(40.0, -84.0)], ["sign_falu", Vector2(-11.9, -60.0)]],
	[["sign_kut", Vector2(-132.0, -36.0)], ["sign_falu", Vector2(-78.0, -20.0)], ["map_erdo", Vector2(-131.0, -66.0)]],
	[["map_mocsar", Vector2(60.0, -41.0)], ["sign_falu", Vector2(22.0, -21.0)]],
	[["sign_hegy", Vector2(134.0, -103.0)], ["map_mocsar", Vector2(147.0, -89.0)]],
]

func _signs() -> void:
	var i := 0
	for q: Array in w.J.things.utjelzo:
		var xf := spot(q[0], q[1], i * 0.8)
		put("utjelzo", MEZO, xf, 80.0)
		post(xf, Vector3.ZERO, 0.12)
		var y := 1.86
		for a: Array in WAYS[i]:
			var d := (a[1] as Vector2) - Vector2(q[0], q[1])
			var arm := put("utjelzo_nyil", MEZO, Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)) * Basis(Vector3.BACK, (_hash(y + i) - 0.5) * 0.09), xf.origin + Vector3(0, y, 0)), 60.0)
			for s in 2:
				# the arrow's tip is not for writing on
				var l := words(Game.en(a[0]), 0.66, 0.085, Color(0.20, 0.11, 0.06), "Fredoka", 6)
				l.position = Vector3(0.38, -0.004, 0.0142 if s == 0 else -0.0142)
				l.rotation.y = PI * s
				arm.add_child(l)
			y -= 0.205
		i += 1
	for q: Array in w.J.things.nevtabla:
		var xf := spot(q[0], q[1], q[2])
		var b := put("udvozlo", FALU, xf, 110.0)
		solid(xf, Vector3(0, 0.8, 0), Vector3(2.4, 1.7, 0.14))
		var cream := Color(0.93, 0.87, 0.68)
		for s in 2:
			var face := Transform3D(Basis(Vector3.UP, PI * s), Vector3.ZERO)
			for l_: Array in [["Welcome to", 0.7, 0.115, 1.325, "Fredoka"], [Game.en("sign_nev"), 1.72, 0.235, 1.085, "Fredoka"], [Game.en("sign_lakos"), 1.62, 0.090, 0.770, "Nunito"]]:
				var l := words(l_[0], l_[1], l_[2], cream, l_[4], 3)
				l.transform = face * Transform3D(Basis(), Vector3(0, l_[3], 0.0235))
				b.add_child(l)
	_road_signs()

## What stands on the right of whoever comes along a road: [the plate, road, its how manieth point, the other way?].
const ROAD_SIGNS := [
	["tabla_stop", "falu", 5, true], ["tabla_stop", "also", 5, true],
	["tabla_csiga", "ret", 21, false], ["tabla_csiga", "ret", 66, true], ["tabla_csiga", "lap", 15, false], ["tabla_csiga", "falu", 58, true], ["tabla_csiga", "also", 72, false],
	["tabla_feher", "ret", 36, true], ["tabla_feher", "lap", 36, true], ["tabla_feher", "falu", 70, true],
]

func _road_signs() -> void:
	for q: Array in ROAD_SIGNS:
		var xf := by_road(q[1], q[2], q[3], 2.25)
		put("tabla_oszlop", FALU, xf, 80.0)
		var b := put(q[0], FALU, xf * Transform3D(Basis(), Vector3(0, 1.69, 0.028)), 100.0)
		post(xf, Vector3.ZERO, 0.06, 2.0)
		var text: Array = []
		if q[0] == "tabla_stop":
			text = [["STOP", 0.36, 0.165, 0.0, Color(0.95, 0.95, 0.92), 9]]
		elif q[0] == "tabla_feher":
			text = [["SPEED\nLIMIT", 0.28, 0.165, 0.105, Color(0.07, 0.07, 0.07), 4], ["5", 0.2, 0.20, -0.115, Color(0.07, 0.07, 0.07), 8]]
		for l_: Array in text:
			var l := words(l_[0], l_[1], l_[2], l_[4], "Nunito", l_[5])
			l.position = Vector3(0, l_[3], 0.0065)
			b.add_child(l)
	# crossed boards on both sides of the rails
	var c: Array = w.J.places.sorompo
	var road: Array = w.J.roads.also
	var n := 0
	for i in road.size():
		if Vector2(road[i][0] - c[0], road[i][1] - c[1]).length_squared() < Vector2(road[n][0] - c[0], road[n][1] - c[1]).length_squared():
			n = i
	for back: bool in [false, true]:
		var xf := by_road("also", n + (3 if back else -3), back, 2.15)
		var b := put("tabla_vasut", FALU, xf, 100.0)
		post(xf, Vector3.ZERO, 0.07, 2.0)
		for s in 2:
			var face := Transform3D(Basis(Vector3.UP, PI * s), Vector3(0, 1.92, 0))
			for l_: Array in [["RAIL", -0.26, 0.26, -1, 0.0675], ["ROAD", 0.26, -0.26, -1, 0.0675], ["CROSSING", 0.0, 0.0, 1, 0.0885]]:
				var l := words(l_[0], 0.62 if l_[3] == 1 else 0.25, 0.085, Color(0.07, 0.07, 0.07), "Nunito", 5)
				var turn := Basis(Vector3.BACK, PI / 4 * l_[3])
				l.transform = face * Transform3D(turn, Vector3(l_[1], l_[2], l_[4]))
				b.add_child(l)
	# and two hydrants along the village road
	for q: Array in [["falu", 17, false], ["falu", 41, true]]:
		var xf := by_road(q[0], q[1], q[2], 2.05)
		put("tuzcsap", FALU, xf, 70.0)
		post(xf, Vector3.ZERO, 0.14, 0.6)

## The place `off` metres to the right of a road's i-th point, looking at whoever comes along (back: the other way).
func by_road(road: String, i: int, back: bool, off: float) -> Transform3D:
	var l: Array = w.J.roads[road]
	i = clampi(i, 1, l.size() - 2)
	var t := (Vector2(l[i + 1][0], l[i + 1][1]) - Vector2(l[i - 1][0], l[i - 1][1])).normalized() * (-1.0 if back else 1.0)
	return spot(l[i][0] - t.y * off, l[i][1] + t.x * off, atan2(-t.x, -t.y))

# --- how things stand -------------------------------------------------------------------------------------------

func _has(what: String) -> bool:
	return Game.village.has(what)

## Shows what has been mended in the village and which gates stand open.
func refresh() -> void:
	show_hatch()
	for id: String in _homes:
		var who := "ott"
		match id:
			"bolt":
				who = "bolt"
			"templom":
				who = "ora"
		var on := who == "ott" or _has(who)
		var h: Array = _homes[id]
		var pane: MeshInstance3D = h[0]
		pane.set_instance_shader_parameter("lit", (0.55 if id == "templom" else 1.0) if on else 0.0)
		for l: Light3D in h[1]:
			l.visible = on
		if h[2] != null:
			(h[2] as GPUParticles3D).visible = on
			(h[2] as GPUParticles3D).emitting = on
	var open_shop := _has("bolt")
	for m: Node3D in _goods:
		m.visible = open_shop
	_goods_body.process_mode = Node.PROCESS_MODE_INHERIT if open_shop else Node.PROCESS_MODE_DISABLED
	var lit := _has("lampak")
	for q: Array in _lamps:
		(q[0] as MeshInstance3D).material_override = null if lit else Gear.mat("glass")
		(q[1] as Light3D).visible = lit
	for id: String in _gates:
		var g: Dictionary = _gates[id]
		var open := Maps.unlocked(g.map)
		for n: Node3D in g.shut:
			n.visible = not open
		for n: Node3D in g.open:
			n.visible = open
		var body: StaticBody3D = g.body
		body.process_mode = Node.PROCESS_MODE_DISABLED if open else Node.PROCESS_MODE_INHERIT
	_show_stage()
	works.refresh()
	_far_lights()
	_live.clear()
	if not Maps.unlocked("mocsar"):
		for line: Array in w.J.fences.villany:
			for i in line.size() - 1:
				_live.append([Vector2(line[i][0], line[i][1]), Vector2(line[i + 1][0], line[i + 1][1])])
		for id: String in ["lap", "nadas"]:
			var g: Array = w.J.gates[id]
			_live.append([Vector2(g[0], g[1]), Vector2(g[2], g[3])])
	_set_clock()

## From the lookout one sees by the lights how much of the village is alive again: lamp by lamp, window by window.
func _far_lights() -> void:
	var at_: Array = []                   # [where, colour, size]
	for q: Array in _lamps:
		if (q[1] as Light3D).visible:
			at_.append([(q[1] as Light3D).position, LAMP, 1.0])
	for id: String in _homes:
		for l: Light3D in _homes[id][1]:
			if l.visible:
				at_.append([l.position + Vector3(0, 0.25, 0), ROOM, 0.72])
	if _has("szinpad"):
		for x: float in [-2.4, -1.2, 0.0, 1.2, 2.4]:
			at_.append([stage * Vector3(x, 2.9, 1.5), [Color(1.0, 0.55, 0.35), Color(1.0, 0.85, 0.45), Color(0.55, 0.95, 0.6)][int(x * 5.0 + 12.0) % 3], 0.6])
	at_.append_array(works.far_lights())
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = _far_mat()
	mm.mesh = q
	mm.instance_count = at_.size()
	for i in at_.size():
		mm.set_instance_transform(i, Transform3D(Basis(), at_[i][0]))
		mm.set_instance_color(i, at_[i][1])
		mm.set_instance_custom_data(i, Color(at_[i][2], _hash(i * 3.7), 0, 0))
	_far.multimesh = mm
	_far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_far.extra_cull_margin = 8.0

static var _far_m: ShaderMaterial
static func _far_mat() -> ShaderMaterial:
	if _far_m == null:
		_far_m = ShaderMaterial.new()
		_far_m.shader = preload("res://shaders/tavfeny.gdshader")
	return _far_m

## Is there a live wire within reach of p? Then which way is away from it.
func shock_at(p: Vector3) -> Vector3:
	var q := Vector2(p.x, p.z)
	for e: Array in _live:
		var c := Geometry2D.get_closest_point_to_segment(q, e[0], e[1])
		if c.distance_squared_to(q) < 0.36 * 0.36:
			var d := (q - c).normalized()
			return Vector3(d.x, 0, d.y)
	return Vector3.ZERO

func _set_clock() -> void:
	# it stopped one evening in 1987
	var m := 22 * 60 + 36.0
	if _has("ora"):
		m = 20 * 60 + 300.0 * w._time_k
	for h: Array in _hands:
		(h[0] as Node3D).basis = (h[2] as Transform3D).basis * Basis(Vector3.BACK, -TAU * fmod(m / 720.0, 1.0))
		(h[1] as Node3D).basis = (h[2] as Transform3D).basis * Basis(Vector3.BACK, -TAU * fmod(m / 60.0, 1.0))

## The bell in the tower: n strokes, one every `gap` seconds, heard all over the valley.
func ring(n: int, gap := 2.6) -> void:
	for i in n:
		get_tree().create_timer(0.02 + gap * i).timeout.connect(_stroke.bind(gap))

func _stroke(gap: float) -> void:
	_swing = 1.0
	_beat = TAU / clampf(gap, 1.4, 2.6)
	NightAid.far_sound("bell", _bell.global_position, self, 7.0, 42.0, 520.0, 1.0 if gap > 1.0 else 1.06)

func _process(dt: float) -> void:
	_t += dt
	if int(_t * 2.0) != int((_t - dt) * 2.0):
		_set_clock()
	if _sails and _sails.is_inside_tree() and not w.below:
		_sails.rotation.x = fposmod(_sails.rotation.x + dt * (0.25 + 4.4 * w.wind), TAU)
		_vane.rotation.y = INTO_WIND + 0.10 * sin(_t * 0.31) * sin(_t * 0.173 + 1.0) + 0.03 * w.wind * sin(_t * 1.9)
	if _swing > 0.0:
		_swing = maxf(0.0, _swing - dt * 0.09)
		_bell.rotation.z = 0.62 * sin(_t * _beat) * smoothstep(0.0, 0.4, _swing)
	for id: String in _gates:
		var g: Dictionary = _gates[id]
		var to := 1.0 if Maps.unlocked(g.map) else 0.0
		if g.k != to:
			g.k = move_toward(g.k, to, dt * 0.5)
			var e := smoothstep(0.0, 1.0, float(g.k))
			for l: Array in g.leaves:
				(l[0] as Node3D).rotation.y = lerpf(l[1], l[2], e)
	if _lid_open and _lid_k < 1.0:
		_lid_k = minf(1.0, _lid_k + dt * 0.7)
		_lid.rotation.x = -1.95 * (1.0 - pow(1.0 - _lid_k, 3.0))
	if not _tv.is_empty():
		var f := 0.24 + 0.14 * _hash(floorf(_t * 3.0)) + 0.10 * _hash(floorf(_t * 0.7) + 9.0)
		for l: Light3D in _tv:
			l.light_energy = lerpf(l.light_energy, f, minf(1.0, dt * 9.0))
			l.light_color = Color(0.62, 0.74, 1.0).lerp(Color(0.95, 0.85, 0.75), _hash(floorf(_t * 0.7)))
	_bird(dt)

## The heron lets nobody come near: it takes off and comes down again farther along the water.
func _bird(dt: float) -> void:
	if _heron == null:
		return
	if _fly.is_empty():
		for p: Vector3 in w.people:
			if p.distance_to(_heron_at) < 9.0:
				var to := _shallows(Vector2(98.0, -64.0) if _heron_at.z > -58.0 else Vector2(110.0, -45.0), 4.0)
				_fly = {"from": _heron_at, "to": to, "t": 0.0}
				_heron.get_node("stands").visible = false
				_heron.get_node("flies").visible = true
				Game.play_at("heron", _heron_at, self, 0.0)
				break
		return
	_fly.t += dt / 11.0
	var t: float = _fly.t
	var a: Vector3 = _fly.from
	var b: Vector3 = _fly.to
	var pos := func(k: float) -> Vector3:
		var e := smoothstep(0.0, 1.0, k)
		var side := (b - a).cross(Vector3.UP).normalized() * 16.0 * sin(PI * e)
		return a.lerp(b, e) + side + Vector3(0, 0.6 + 7.0 * sin(PI * clampf(k, 0.0, 1.0)), 0)
	var p: Vector3 = pos.call(t)
	var d: Vector3 = pos.call(t + 0.01) - p
	_heron.position = p
	if d.length() > 0.001:
		_heron.rotation.y = atan2(d.x, d.z)
		_heron.rotation.x = -clampf(d.normalized().y, -0.5, 0.5) * 0.6
	var beat := 0.55 * sin(_t * 9.0) if t < 0.6 or t > 0.92 else 0.12 * sin(_t * 2.0)
	(_heron.get_node("flies/wing1") as Node3D).rotation.z = beat + 0.1
	(_heron.get_node("flies/wing-1") as Node3D).rotation.z = -beat - 0.1
	if t >= 1.0:
		_heron_at = b
		_heron.position = b
		_heron.rotation = Vector3(0, _heron.rotation.y, 0)
		_heron.get_node("stands").visible = true
		_heron.get_node("flies").visible = false
		_fly = {}
