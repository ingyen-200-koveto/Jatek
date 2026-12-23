class_name Shed
extends Node3D
## The open board shed at the snail base. The building, the workbench and all the hand tools are
## modelled in tools/blender/shed.py. The team's own gear hangs here on its hooks and pegs, the wagon
## stands underneath: whatever has been bought is in its place, and whatever has not is only a painted
## outline on the boards with a price tag on its hook.

const W := 6.2                          # outside, across the front
const D := 3.4
const FLOOR := 0.12
const FRONT := D * 0.5
const BACK_FACE := -1.59                # the faces of the inner boards (tools/blender/shed.py: IN_Z, IN_X)
const SIDE_FACE := 2.99
const RACK_TOP := 0.229
const WALLS := 1 << 10                  # the render layer the painted outlines land on
## Where the shop's camera stands and what it looks at for each upgrade, in the shed's own space.
const VIEWS := {
	"shed": [Vector3(-0.1, 1.60, 3.55), Vector3(0.25, 1.38, -1.59)],
	"shed_bucket": [Vector3(0.05, 1.42, 2.55), Vector3(-0.55, 1.10, -1.45)],
	"shed_tool": [Vector3(-1.25, 1.50, 1.75), Vector3(-2.25, 1.32, -1.55)],
	"shed_lamp": [Vector3(0.85, 1.42, -0.40), Vector3(2.94, 1.34, 0.20)],
	"shed_boots": [Vector3(0.95, 1.20, -0.50), Vector3(2.94, 0.74, 0.20)],
	"shed_coat": [Vector3(0.85, 1.38, 0.75), Vector3(2.94, 1.08, 1.00)],
}
const PANEL_K := 0.37                   # how far right of the middle they stand, clear of the shop's panel

## Where the bailiff sticks his label on what he has seized: measured from the point it hangs from, along
## the wall's own axes, how tilted, and how far it bends round the thing (a radius, 0 flat).
const SEAL := {
	"vodor": [Vector3(0, -0.315, 0.158), 0.10, 0.155], "zomanc": [Vector3(0, -0.325, 0.168), -0.09, 0.165], "kosar": [Vector3(0, -0.305, 0.232), 0.12, 0.23],
	"zsak": [Vector3(0.01, -0.30, 0.185), -0.12, 0.24], "puttony": [Vector3(0, -0.24, 0.252), 0.08, 0.24], "kocsi": [Vector3(0.24, 0.465, 0.340), 0.07, 0.0],
	"csipesz": [Vector3(0.0, -0.13, 0.035), 0.16, 0.0], "kanal": [Vector3(0.0, -0.17, 0.040), -0.14, 0.0], "gereblye": [Vector3(0.0, -0.30, 0.036), 0.12, 0.0],
	"lampa1": [Vector3(0, -0.13, 0.10), -0.10, 0.0], "lampa2": [Vector3(0, -0.14, 0.11), 0.10, 0.0],
	"kabat1": [Vector3(0, -0.40, 0.178), 0.12, 0.42], "kabat2": [Vector3(0, -0.42, 0.165), -0.10, 0.42],
	"csizma": [Vector3(0, 0.20, 0.10), 0.08, 0.0],
}

const DARK := Color(0.11, 0.18, 0.15)
const PALE := Color(0.86, 0.83, 0.74)

## Every place: the upgrade and the step that fill it, the outline's picture, which wall it is on
## ("back", "side", "floor", "rack"), where the thing hangs from (or stands), where its price tag goes.
const PLACES := [
	{"lv": "bucket", "step": 0, "mark": "vodor", "wall": "back", "at": Vector3(-1.93, 1.6746, -1.424), "tag": Vector3(-1.93, 1.604, -1.418)},
	{"lv": "bucket", "step": 1, "mark": "zomanc", "wall": "back", "at": Vector3(-1.545, 1.6766, -1.418), "tag": Vector3(-1.545, 1.604, -1.412)},
	{"lv": "bucket", "step": 2, "mark": "kosar", "wall": "back", "at": Vector3(-1.075, 1.675, -1.404), "tag": Vector3(-1.075, 1.604, -1.398)},
	{"lv": "bucket", "step": 3, "mark": "zsak", "wall": "back", "at": Vector3(-0.60, 1.678, -1.469), "tag": Vector3(-0.60, 1.604, -1.463)},
	{"lv": "bucket", "step": 4, "mark": "puttony", "wall": "back", "at": Vector3(-0.10, 1.688, -1.462), "tag": Vector3(-0.185, 1.60, -1.528)},
	{"lv": "cart", "step": 1, "mark": "kocsi", "wall": "floor", "at": Vector3(-1.02, FLOOR, -1.16), "yaw": PI / 2, "tag": Vector3(-0.98, FLOOR + 0.004, -1.12)},
	{"lv": "tool", "step": 1, "mark": "csipesz", "wall": "back", "at": Vector3(-2.86, 1.871, -1.548), "tag": Vector3(-2.86, 1.80, -1.53)},
	{"lv": "tool", "step": 2, "mark": "kanal", "wall": "back", "at": Vector3(-2.655, 1.871, -1.546), "tag": Vector3(-2.655, 1.80, -1.53)},
	{"lv": "tool", "step": 3, "mark": "gereblye", "wall": "back", "at": Vector3(-2.33, 1.871, -1.542), "tag": Vector3(-2.37, 1.80, -1.53)},
	{"lv": "lamp", "step": 0, "mark": "", "wall": "side", "at": Vector3(2.940, 1.610, -0.66)},
	{"lv": "lamp", "step": 1, "mark": "lampa1", "wall": "side", "at": Vector3(2.940, 1.610, -0.43), "tag": Vector3(2.905, 1.548, -0.43)},
	{"lv": "lamp", "step": 2, "mark": "lampa2", "wall": "side", "at": Vector3(2.940, 1.610, -0.20), "tag": Vector3(2.905, 1.548, -0.20)},
	{"lv": "coat", "step": 1, "mark": "kabat1", "wall": "side", "at": Vector3(2.972, 1.612, 0.40), "tag": Vector3(2.90, 1.548, 0.40)},
	{"lv": "coat", "step": 2, "mark": "kabat2", "wall": "side", "at": Vector3(2.972, 1.612, 1.03), "tag": Vector3(2.90, 1.548, 1.03)},
	{"lv": "boots", "step": 0, "mark": "", "wall": "rack", "at": Vector3(2.845, RACK_TOP, -0.65)},
	{"lv": "boots", "step": 1, "mark": "csizma", "wall": "rack", "at": Vector3(2.845, RACK_TOP, -0.27), "tag": Vector3(2.80, RACK_TOP + 0.012, -0.27)},
	{"lv": "boots", "step": 2, "mark": "csizma", "wall": "rack", "at": Vector3(2.845, RACK_TOP, 0.11), "tag": Vector3(2.80, RACK_TOP + 0.012, 0.11)},
]

var bulb: OmniLight3D
var _gear: Node3D                       # what hangs here now
var _had := {}                          # upgrade -> level at the last look
var _shown := ""                        # what the shed was last hung with
var _wagon_box: Node3D                  # what one bumps into where the wagon stands

func _ready() -> void:
	if _gear == null:
		build()

## A wall's own axes: x to the right along it, y up (or towards the back on a floor), z out of it.
static func _axes(wall: String, yaw := 0.0) -> Basis:
	match wall:
		"side", "rack":
			return Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))
		"floor":
			return Basis(Vector3.UP, yaw)
	return Basis.IDENTITY

func build() -> void:
	for p in ["feszer_vaz", "feszer_kint", "feszer_oldal", "feszer_deszkazat", "szerszamfal", "pad", "pad_dolgok", "kerti", "polcon"]:
		add_child(Gear.part(p, Vector3.ZERO, Gear.SHED))
	for p in ["feszer_fal", "feszer_oldal", "feszer_padlo", "feszer_vaz", "kampok"]:
		var had := get_node_or_null(p) as MeshInstance3D
		if had == null:
			had = Gear.part(p, Vector3.ZERO, Gear.SHED)
			add_child(had)
		had.layers = 1 | WALLS
	for p in ["uvegek", "feszer_ablak"]:
		var g := Gear.part(p, Vector3.ZERO, Gear.SHED)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
	_roof()
	_boards()
	_lights()
	_gear = Node3D.new()
	add_child(_gear)

## Overlapping sheets of corrugated iron: most still galvanised, two gone to rust.
func _roof() -> void:
	var roof := Node3D.new()
	roof.position = Vector3(0, 2.699, 0.0)
	roof.rotation.x = -0.0572
	add_child(roof)
	var tin := MeshLib.tex("metal", Color(0.55, 0.58, 0.56), 1.2, 1.1, 0.6, 1.0, true)
	var rusty := MeshLib.tex("rust", Color.WHITE, 1.2, 1.0, 0.1, 1.0, true)
	var n := 7
	var sw := (W + 0.72) / n
	var sheet := MeshLib.corrugated(sw + 0.08, D + 0.80)
	for i in n:
		roof.add_child(MeshLib.mi(sheet, rusty if i == 2 or i == 5 else tin, Vector3(-(W + 0.72) * 0.5 + (i + 0.5) * sw, 0.004 * (i % 2), 0.0), Vector3(0, 0, 0.004 * (i % 3 - 1))))

static func _paint(tex: String, size: Vector2) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/%s.png" % tex)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.75
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var n := MeshLib.mi(q, m)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

## The hand-painted boards: the base's name on the edge of the roof, and the one in the workshop.
func _boards() -> void:
	var top := Node3D.new()
	top.position = Vector3(0, 2.86, FRONT + 0.392)
	top.rotation.x = -0.04
	add_child(top)
	var b := Gear.part("cegtabla", Vector3.ZERO, Gear.SHED)
	top.add_child(b)
	var l := _paint("tabla_csigabazis", Vector2(2.24, 0.414))
	l.position.z = 0.0170
	top.add_child(l)
	var side := Node3D.new()
	side.position = Vector3(SIDE_FACE, 2.06, 0.72)
	side.basis = _axes("side")
	add_child(side)
	side.add_child(Gear.part("muhelytabla", Vector3.ZERO, Gear.SHED))
	var l2 := _paint("tabla_muhely", Vector2(0.765, 0.17))
	l2.position.z = 0.0245
	side.add_child(l2)

func _lights() -> void:
	# the enamelled lamp in the middle, with the only light that throws shadows
	var at := Vector3(0.05, 2.165, 0.12)
	add_child(Gear.part("fuggolampa", at, Gear.SHED))
	var glow := MeshLib.std(Color(1, 0.93, 0.78), 0.3, 0.0, Color(1.0, 0.80, 0.52), 7.0)
	var g := MeshLib.sphere(0.030, glow, at + Vector3(0, 0.004, 0), 14)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	bulb = OmniLight3D.new()
	bulb.position = at - Vector3(0, 0.025, 0)
	bulb.light_color = Color(1.0, 0.84, 0.62)
	bulb.light_energy = 2.4
	bulb.light_size = 0.03
	bulb.omni_range = 7.0
	bulb.omni_attenuation = 1.1
	bulb.shadow_enabled = true
	bulb.shadow_blur = 1.3
	bulb.light_volumetric_fog_energy = 0.6
	add_child(bulb)
	# what the boards throw back up under the roof
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 1.35, 0.1)
	fill.light_color = Color(1.0, 0.82, 0.62)
	fill.light_energy = 0.42
	fill.light_specular = 0.0
	fill.omni_range = 4.2
	fill.omni_attenuation = 0.8
	add_child(fill)
	# the swan-neck lamp over the tool panel
	var neck := Vector3(1.55, 2.235, BACK_FACE)
	add_child(Gear.part("falilampa", neck, Gear.SHED))
	var tilt := Basis(Vector3.RIGHT, 0.42)
	var head := neck + Vector3(0, 0.004, 0.498)
	var b2 := MeshLib.sphere(0.024, glow, head + tilt * Vector3(0, -0.062, 0), 12)
	b2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b2)
	var spot := SpotLight3D.new()
	spot.position = head + tilt * Vector3(0, -0.07, 0)
	add_child(spot)
	spot.basis = Basis.looking_at(Vector3(0, -1.0, -0.62))
	spot.light_color = Color(1.0, 0.85, 0.62)
	spot.light_energy = 2.4
	spot.spot_range = 2.8
	spot.spot_angle = 64.0
	spot.spot_angle_attenuation = 0.7
	spot.shadow_enabled = true
	spot.shadow_blur = 1.4
	# a string of little lights along the front beam
	var bead := MeshLib.std(Color(1, 0.85, 0.6), 0.3, 0.0, Color(1.0, 0.72, 0.38), 5.0)
	var black := MeshLib.std(Color(0.05, 0.05, 0.05), 0.6)
	var z := FRONT + 0.016
	var pts: Array[Vector3] = []
	for i in 49:
		var t := i / 48.0
		pts.append(Vector3(lerpf(-W * 0.5 - 0.02, W * 0.5 + 0.02, t), 2.505 - 0.15 * sin(fmod(t * 4.0, 1.0) * PI) if i < 48 else 2.505, z + 0.02 * absf(sin(t * 4.0 * PI))))
	for i in pts.size() - 1:
		var a := pts[i]
		var c := pts[i + 1]
		var seg := MeshLib.cyl(0.0028, 0.0028, a.distance_to(c), black, (a + c) * 0.5, Vector3(0, 0, -PI / 2 + atan2(c.y - a.y, c.x - a.x)), 5)
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(seg)
		if i % 3 == 1:
			var m := (a + c) * 0.5
			add_child(MeshLib.cyl(0.0085, 0.0085, 0.022, black, m - Vector3(0, 0.012, 0), Vector3.ZERO, 8))
			var s := MeshLib.sphere(0.0165, bead, m - Vector3(0, 0.036, 0), 8)
			s.scale = Vector3(1, 1.35, 1)
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(s)
	var front := OmniLight3D.new()
	front.position = Vector3(0, 2.45, FRONT + 1.15)
	front.light_color = Color(1.0, 0.72, 0.42)
	front.light_energy = 0.7
	front.omni_range = 5.0
	add_child(front)

## The menu camera's views of the shed for World.cam_views, for a camera `fov` high.
static func cam_views(at: Vector3, fov: float) -> Dictionary:
	var out := {}
	for k in VIEWS:
		out[k] = aim(VIEWS[k][0] + at, VIEWS[k][1] + at, fov)
	return out

## A menu camera that has `to` in the middle of what the panel on the left leaves free.
static func aim(from: Vector3, to: Vector3, fov := 50.0) -> Array:
	var d := to - from
	var side := Vector3(d.x, 0, d.z).normalized().cross(Vector3.UP)
	var half := tan(deg_to_rad(fov) * 0.5) * 16.0 / 9.0 * Vector2(d.x, d.z).length()
	return [from, to - side * half * PANEL_K]

## Things to bump into; the boxes belong to the world, where the shed stands at `at`.
func solids(world: Node3D, at: Vector3) -> void:
	MeshLib.static_box(world, Vector3(W, 2.6, 0.2), at + Vector3(0, 1.3, -FRONT))
	for s in [-1.0, 1.0]:
		MeshLib.static_box(world, Vector3(0.2, 2.6, D), at + Vector3(s * W * 0.5, 1.3, 0))
	MeshLib.static_box(world, Vector3(2.5, 1.0, 0.76), at + Vector3(1.61, 0.5, -1.21))        # the bench
	MeshLib.static_box(world, Vector3(0.46, 0.6, 1.16), at + Vector3(2.77, 0.3, -0.27))       # the boots
	MeshLib.static_box(world, Vector3(0.25, 1.9, 1.5), at + Vector3(2.88, 0.95, 0.72))        # the coats
	MeshLib.static_box(world, Vector3(0.20, 1.9, 1.0), at + Vector3(-2.90, 0.95, 1.0))        # the garden tools
	MeshLib.static_box(world, Vector3(0.48, 0.6, 1.15), at + Vector3(-2.75, 0.3, -0.30))      # the can and the crate
	_wagon_box = MeshLib.static_box(world, Vector3(1.75, 0.7, 0.72), at + Vector3(-1.10, 0.35, -1.20))
	_wagon_solid()

## The wagon is only in the way once it stands there.
func _wagon_solid() -> void:
	if _wagon_box:
		for c in _wagon_box.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).set_deferred("disabled", int(Game.lv.cart) < 1)

# --- the team's gear -----------------------------------------------------------------------------

## Puts up what the team owns now; what has been bought since the last look comes in with a swing.
func refresh() -> void:
	var held := String(Game.debt.seized)
	var now := "%s %s %s" % [Game.lv, held, Game.settings.get("lang", "")]
	if now == _shown:
		return
	_shown = now
	_wagon_solid()
	for c in _gear.get_children():
		c.queue_free()
	for p in PLACES:
		var own := int(Game.lv.get(p.lv, 0))
		var here := own >= int(p.step)
		if String(p.mark) != "":
			_gear.add_child(_outline(p, here))
		if here:
			var pin := _hung(p)
			_gear.add_child(pin)
			if String(p.lv) == held and int(p.step) == own and SEAL.has(p.mark):
				_gear.add_child(_seal(p))
			if _had.has(p.lv) and int(_had[p.lv]) < int(p.step) and is_inside_tree():
				_bring(pin, String(p.wall))
		else:
			var t := _tag(p)
			if t:
				_gear.add_child(t)
	_had = Game.lv.duplicate()

## The thing itself, under a pivot at the point it hangs from.
func _hung(p: Dictionary) -> Node3D:
	var pin := Node3D.new()
	pin.transform = Transform3D(_axes(String(p.wall), float(p.get("yaw", 0.0))), p.at)
	var step := int(p.step)
	var n: Node3D
	match String(p.lv):
		"bucket":
			n = Gear.container_model(step)
			match String(p.mark):
				"vodor":
					n.position.y = -0.415
				"zomanc":
					n.position.y = -0.44
				"kosar":
					n.position.y = -0.4155
				"zsak":
					n.position.y = -0.507
					n.rotation.y = PI
				"puttony":
					n.position.y = -0.55
			Gear.set_fill(n, 0.0, 0)
		"cart":
			# parked, the drawbar resting on the floor
			n = Gear.cart_model()
			(n.get_meta("front") as Node3D).rotation.y = -0.22
			(n.get_meta("handle") as Node3D).rotation.x = -0.125
		"tool":
			n = Gear.tool_model(step)
			match String(p.mark):
				"csipesz":
					n.basis = Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
					n.position = -(n.basis * Vector3(0, 0, 0.1105))
					Gear.squeeze(n, 0.45)
				"kanal":
					n.basis = Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
					n.position = -(n.basis * Vector3(0, 0, 0.143))
				"gereblye":
					n.basis = Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))
					n.position = -(n.basis * Vector3(0, 0, -0.864))
		"lamp":
			n = Gear.headlamp(step, true)
		"coat":
			var c := Gear.part("kabat%d_log" % step, Vector3.ZERO, Gear.WEAR)
			c.lod_bias = 24.0                # two layers of cloth: simplified, the lining comes through
			n = c
		"boots":
			n = Node3D.new()
			for s in [["b", 0.093], ["j", -0.093]]:
				var b := Gear.part("csizma%d_%s" % [step, s[0]], Vector3(s[1], 0, 0), Gear.WEAR)
				b.rotation.y = 0.05 * signf(s[1]) * (1.0 + step)
				n.add_child(b)
	pin.add_child(n)
	# nothing hangs perfectly straight
	if String(p.wall) == "back" or String(p.lv) == "lamp":
		pin.rotate_object_local(Vector3(0, 0, 1), 0.012 * sin(p.at.x * 31.0 + p.at.z * 17.0))
	return pin

## LEFOGLALVA: nobody takes this down until it is paid for.
func _seal(p: Dictionary) -> MeshInstance3D:
	var s: Array = SEAL[String(p.mark)]
	var wide := 0.255
	var high := wide * 0.375
	var bend: float = s[2]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 18
	var ny := 5
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / ny
			var x := (u - 0.5) * wide
			var q := Vector3(x, (0.5 - v) * high, 0.0)
			if bend > 0.0:
				q.x = sin(x / bend) * bend
				q.z = (cos(x / bend) - 1.0) * bend
			# paste never holds everywhere: it ripples, and one corner has come loose
			q.z += 0.0016 * sin(u * 23.0 + v * 4.0) + 0.030 * pow(maxf(0.0, u + v - 1.62) / 0.38, 2.0)
			st.set_uv(Vector2(u, v))
			st.add_vertex(q)
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			for k in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/matrica.png")
	m.roughness = 0.62
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var n := MeshLib.mi(st.commit(), m)
	var ax := _axes("side" if String(p.wall) == "rack" else String(p.wall), 0.0)
	if String(p.wall) == "floor":
		ax = Basis.IDENTITY
	n.transform = Transform3D(ax * Basis(Vector3.BACK, float(s[1])), (p.at as Vector3) + ax * (s[0] as Vector3))
	return n

## The painted outline: a decal, so the paint runs over the boards and into the gaps between them.
func _outline(p: Dictionary, here: bool) -> Decal:
	var d := Decal.new()
	var mark := String(p.mark)
	var r: Rect2 = Outlines.AT[mark]
	d.texture_albedo = load("res://assets/textures/hely_%s.png" % mark)
	d.cull_mask = WALLS
	d.normal_fade = 0.1
	d.upper_fade = 0.02
	d.lower_fade = 0.02
	var at: Vector3 = p.at
	var ax := _axes(String(p.wall), float(p.get("yaw", 0.0)))
	match String(p.wall):
		"floor", "rack":
			# seen from above: the picture's down is the thing's front
			var b := ax if String(p.wall) == "floor" else Basis(ax.x, ax.y, ax.z)
			d.basis = b
			d.position = at + b * Vector3(r.position.x, 0, -r.position.y)
			d.size = Vector3(r.size.x, 0.06, r.size.y)
		_:
			d.basis = Basis(ax.x, ax.z, -ax.y)
			d.position = at + ax * Vector3(r.position.x, r.position.y, 0)
			if String(p.wall) == "back":
				d.position.z = BACK_FACE + 0.012
			else:
				d.position.x = SIDE_FACE - 0.012
			d.size = Vector3(r.size.x, 0.07, r.size.y)
	d.modulate = DARK if String(p.wall) == "back" else PALE
	d.modulate.a = 0.6 if here else 1.0
	return d

## The price on a piece of card, tied to the empty hook; on the floor and the boot rack it just lies there.
func _tag(p: Dictionary) -> Node3D:
	if not p.has("tag"):
		return null
	var cost := 0
	for u in Game.UPGRADES:
		if u.id == p.lv:
			cost = int(u.cost[int(p.step) - 1])
	var t := Node3D.new()
	var k := 1.35
	var turn := 0.10 * sin(p.at.x * 23.0 + p.at.z * 41.0)
	var ax := _axes("back" if String(p.wall) == "floor" else String(p.wall))
	match String(p.wall):
		"floor":
			t.basis = ax * Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.BACK, 0.12)
			k = 2.1
		"rack":
			t.basis = ax * Basis(Vector3.RIGHT, -PI / 2 + 0.10) * Basis(Vector3.BACK, turn)
			k = 1.3
		_:
			t.basis = ax * Basis(Vector3.UP, turn * 1.6) * Basis(Vector3.BACK, turn * 0.7)
			if String(p.lv) == "lamp":
				k = 1.15
	t.position = p.tag
	t.scale = Vector3.ONE * k
	if String(p.wall) in ["floor", "rack"]:
		# its middle, not its hole, is where it lies
		t.position += t.basis * Vector3(0, 0.05, 0) * 1.0
	t.add_child(Gear.part("cedula", Vector3.ZERO, Gear.SHED))
	var ink := StandardMaterial3D.new()
	ink.albedo_texture = load("res://assets/textures/iras.png")
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.roughness = 0.9
	ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var price := Game.fmt_money(cost)
	var w := MeshLib.mi(Penman.write(price, minf(0.0265, 0.113 / Penman.width(price))), ink, Vector3(0, -0.044, 0.0018), Vector3(0.03, 0, -0.02))
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.add_child(w)
	return t

## Something new: carried in from the room, hooked up, and it swings itself still.
func _bring(pin: Node3D, wall: String) -> void:
	var home := pin.transform
	var out := home.basis.z if wall != "floor" else Vector3(0, 0, 1)
	var hangs := wall in ["back", "side"]
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(pin):
			return
		var k := 1.0 - smoothstep(0.0, 0.55, t)
		var at := home.origin + out * (0.55 * k) + Vector3(0, 0.05 * sin(clampf(t / 0.55, 0.0, 1.0) * PI) + (0.10 * k if not hangs else 0.0), 0)
		var b := home.basis
		if hangs:
			var u := maxf(0.0, t - 0.42)
			b = b * Basis(Vector3.RIGHT, -0.34 * exp(-1.9 * u) * sin(u * 7.2)) * Basis(Vector3.BACK, 0.10 * exp(-1.6 * u) * sin(u * 5.1))
		pin.transform = Transform3D(b, at), 0.0, 3.6, 3.6)
	tw.tween_callback(func() -> void:
		if is_instance_valid(pin):
			pin.transform = home)
