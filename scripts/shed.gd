class_name Shed
extends Node3D
## The open board shed at the snail base. The building, the workbench and all the hand tools are
## modelled in tools/blender/shed.py. It is the shop as well: everything there is hangs here on its hooks
## and pegs, the wagon stands underneath. A price on the tag: that is for sale. The snail stamp: that is
## ours. Every place has its outline painted on the boards, and that is all one sees of what the team
## has with it while it is out picking.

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
	"shed_cart": [Vector3(0.55, 1.55, 1.35), Vector3(-1.00, 0.52, -1.10)],
}
const PANEL_K := 0.37                   # how far right of the middle they stand, clear of the shop's panel

## Where the bailiff sticks his label on what he has seized: measured from the point it hangs from, along
## the wall's own axes, how tilted, and how far it bends round the thing (a radius, 0 flat).
const SEAL := {
	"vodor": [Vector3(0, -0.315, 0.158), 0.10, 0.155], "zomanc": [Vector3(0, -0.325, 0.168), -0.09, 0.165], "kosar": [Vector3(0, -0.305, 0.232), 0.12, 0.23],
	"zsak": [Vector3(0.01, -0.30, 0.185), -0.12, 0.24], "puttony": [Vector3(0, -0.24, 0.252), 0.08, 0.24], "kocsi": [Vector3(0.24, 0.465, 0.395), 0.07, 0.0],
	"csipesz": [Vector3(0.0, -0.13, 0.035), 0.16, 0.0], "kanal": [Vector3(0.0, -0.17, 0.040), -0.14, 0.0], "gereblye": [Vector3(0.0, -0.30, 0.036), 0.12, 0.0],
	"lampa1": [Vector3(0, -0.13, 0.10), -0.10, 0.0], "lampa2": [Vector3(0, -0.14, 0.11), 0.10, 0.0],
	"kabat1": [Vector3(0, -0.40, 0.178), 0.12, 0.42], "kabat2": [Vector3(0, -0.42, 0.165), -0.10, 0.42],
	"csizma": [Vector3(0, 0.20, 0.10), 0.08, 0.0],
}

## Where the string of the tag is tied on each of them, along the same axes (the wagon's as seen from the room).
const TIE := {
	"vodor": Vector3(0.055, -0.150, 0.172), "zomanc": Vector3(0.055, -0.150, 0.176), "kosar": Vector3(0.080, -0.215, 0.212), "zsak": Vector3(0.020, -0.235, 0.236),
	"puttony": Vector3(0.060, -0.065, 0.186), "kocsi": Vector3(0.375, 0.575, 0.392),
	"csipesz": Vector3(0.0, -0.075, 0.042), "kanal": Vector3(0.0, -0.075, 0.034), "gereblye": Vector3(0.0, -0.210, 0.030),
	"lampa1": Vector3(0.0, -0.030, 0.036), "lampa2": Vector3(0.0, -0.030, 0.040),
	"kabat1": Vector3(0.070, -0.270, 0.186), "kabat2": Vector3(0.030, -0.300, 0.208), "csizma": Vector3(0.105, 0.235, 0.110),
}

const DARK := Color(0.11, 0.18, 0.15)
const PALE := Color(0.86, 0.83, 0.74)

## Every place: the upgrade and the step that fill it, the outline's picture, which wall it is on
## ("back", "side", "floor", "rack"), where the thing hangs from (or stands).
const PLACES := [
	{"lv": "bucket", "step": 0, "mark": "vodor", "wall": "back", "at": Vector3(-1.93, 1.6746, -1.424)},
	{"lv": "bucket", "step": 1, "mark": "zomanc", "wall": "back", "at": Vector3(-1.545, 1.6766, -1.418)},
	{"lv": "bucket", "step": 2, "mark": "kosar", "wall": "back", "at": Vector3(-1.075, 1.675, -1.404)},
	{"lv": "bucket", "step": 3, "mark": "zsak", "wall": "back", "at": Vector3(-0.60, 1.678, -1.469)},
	{"lv": "bucket", "step": 5, "mark": "puttony", "wall": "back", "at": Vector3(-0.10, 1.688, -1.462)},
	{"lv": "cart", "step": 1, "mark": "kocsi", "wall": "floor", "at": Vector3(-1.02, FLOOR, -1.16), "yaw": PI / 2},
	{"lv": "tool", "step": 1, "mark": "csipesz", "wall": "back", "at": Vector3(-2.86, 1.871, -1.548)},
	{"lv": "tool", "step": 3, "mark": "kanal", "wall": "back", "at": Vector3(-2.655, 1.871, -1.546)},
	{"lv": "tool", "step": 4, "mark": "gereblye", "wall": "back", "at": Vector3(-2.33, 1.871, -1.542)},
	{"lv": "lamp", "step": 0, "mark": "", "wall": "side", "at": Vector3(2.940, 1.610, -0.66)},
	{"lv": "lamp", "step": 1, "mark": "lampa1", "wall": "side", "at": Vector3(2.940, 1.610, -0.43)},
	{"lv": "lamp", "step": 2, "mark": "lampa2", "wall": "side", "at": Vector3(2.940, 1.610, -0.20)},
	{"lv": "coat", "step": 1, "mark": "kabat1", "wall": "side", "at": Vector3(2.972, 1.612, 0.40)},
	{"lv": "coat", "step": 2, "mark": "kabat2", "wall": "side", "at": Vector3(2.972, 1.612, 1.03)},
	{"lv": "boots", "step": 0, "mark": "", "wall": "rack", "at": Vector3(2.845, RACK_TOP, -0.65)},
	{"lv": "boots", "step": 1, "mark": "csizma", "wall": "rack", "at": Vector3(2.845, RACK_TOP, -0.27)},
	{"lv": "boots", "step": 2, "mark": "csizma", "wall": "rack", "at": Vector3(2.845, RACK_TOP, 0.11)},
]

var bulb: OmniLight3D
var _gear: Node3D                       # what hangs here now
var _had := {}                          # upgrade -> level at the last look
var _out := false                       # the team is out picking, and its gear with it
var _pins: Array = []                   # for each of PLACES: {is, nodes, pin (null: gone), home, k, busy}
var _aim := -1                          # the one somebody here is looking at
var _spot: SpotLight3D                  # shines on it
var _spot_k := 0.0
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
		Konnyu.no_shadow(g)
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

## From the far end of the yard nobody can tell what throws which shadow in here.
static func _from_afar(l: Light3D) -> void:
	l.distance_fade_enabled = true
	l.distance_fade_begin = 80.0
	l.distance_fade_shadow = 11.0
	l.distance_fade_length = 6.0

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
	_from_afar(bulb)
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
	_from_afar(spot)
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
	var left := -W * 0.5                     # (one sees through the window in this one)
	Blinds.new().wall(Vector2(left, -FRONT), Vector2(1.8, -FRONT), 0.2, 2.45).wall(Vector2(2.0, -FRONT), Vector2(-left, -FRONT), 0.2, 2.45).wall(Vector2(-left, -FRONT), Vector2(-left, FRONT), 0.0, 2.45) \
		.wall(Vector2(left, -FRONT), Vector2(left, -0.50), 0.0, 2.45).wall(Vector2(left, 0.40), Vector2(left, FRONT), 0.0, 2.45) \
		.wall(Vector2(left, -0.50), Vector2(left, 0.40), 0.0, 1.08).wall(Vector2(left, -0.50), Vector2(left, 0.40), 1.96, 2.45) \
		.four(Vector3(left, 2.62, -FRONT), Vector3(-left, 2.62, -FRONT), Vector3(-left, 2.62, FRONT), Vector3(left, 2.62, FRONT)).put(world, Transform3D(Basis(), at))
	_wagon_box = MeshLib.static_box(world, Vector3(1.75, 0.7, 0.80), at + Vector3(-1.10, 0.35, -1.17))
	_wagon_solid()

## The wagon is only in the way while it stands there.
func _wagon_solid() -> void:
	if _wagon_box:
		for c in _wagon_box.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).set_deferred("disabled", _out and int(Game.lv.cart) > 0)

# --- the team's gear -----------------------------------------------------------------------------

## The team sets out with its gear, or is back with it.
func set_out(on: bool) -> void:
	if on != _out:
		_out = on
		refresh()

## Is this one with the team just now?
func _gone(p: Dictionary) -> bool:
	return _out and int(Game.lv.get(p.lv, 0)) == int(p.step)

## Hangs everything up; what has just been bought is taken down for a moment to be looked at.
func refresh() -> void:
	var held := String(Game.debt.seized)
	_wagon_solid()
	_pins.resize(PLACES.size())
	for i in PLACES.size():
		var p: Dictionary = PLACES[i]
		var own := int(Game.lv.get(p.lv, 0))
		var ours := own >= int(p.step)
		var gone := _gone(p)
		var sealed := String(p.lv) == held and int(p.step) == own and SEAL.has(p.mark)
		var now := "%s %s %s %s" % [ours, gone, sealed, Game.settings.get("lang", "")]
		var e: Dictionary = _pins[i] if _pins[i] != null else {}
		if e.get("is", "") == now:
			continue
		for n in e.get("nodes", []):
			(n as Node).queue_free()
		e = {"is": now, "nodes": [], "pin": null, "home": Transform3D.IDENTITY, "k": 0.0, "busy": false}
		_pins[i] = e
		if String(p.mark) != "":
			_put(e, _outline(p, not gone))
		if gone:
			continue
		var pin := _hung(p)
		_put(e, pin)
		Blinds.limits(pin)
		for m in pin.find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).visibility_range_end = 30.0
		e.pin = pin
		e.home = pin.transform
		if sealed:
			_put(e, _seal(p))
		var t := _tag(p, ours)
		if t:
			# it hangs on the thing and goes where that goes
			_put(e, t)
			t.reparent(pin)
			Blinds.limits(t)
		if _had.has(p.lv) and int(_had[p.lv]) < int(p.step) and ours and is_inside_tree():
			_drop_tag(p)
			_bring(e, p)
	_had = Game.lv.duplicate()

func _put(e: Dictionary, n: Node3D) -> void:
	_gear.add_child(n)
	if e.pin == null or n.get_parent() == _gear:
		(e.nodes as Array).append(n)

# --- what somebody is looking at -------------------------------------------------------------------

## The room each of them takes up, in the shed's own space.
func _room(p: Dictionary) -> AABB:
	var mark := String(p.mark)
	if mark == "":
		mark = "lampa1" if String(p.lv) == "lamp" else "csizma"
	var r: Rect2 = Outlines.AT[mark]
	var mid := Vector3(r.position.x, r.position.y, 0.06)
	var half := Vector3(r.size.x * 0.5, r.size.y * 0.5, 0.13)
	match String(p.wall):
		"floor":
			mid = Vector3(r.position.x, 0.38, -r.position.y)
			half = Vector3(r.size.x * 0.5, 0.38, r.size.y * 0.5)
		"rack":
			mid = Vector3(r.position.x, 0.17, -r.position.y)
			half = Vector3(r.size.x * 0.5, 0.18, r.size.y * 0.5)
	return Transform3D(_axes(String(p.wall), float(p.get("yaw", 0.0))), p.at) * AABB(mid - half, half * 2.0)

## Which of PLACES somebody looks at from `from` along `dir`, both in the world; -1: none of them.
## Where two are close together it is the one whose middle the eye is nearer to.
func aimed(from: Vector3, dir: Vector3) -> int:
	var o := from - global_position
	if absf(o.x) > W * 0.5 or absf(o.z) > FRONT + 0.9 or _pins.size() != PLACES.size():
		return -1
	var best := -1
	var least := 1.25
	for i in PLACES.size():
		if _pins[i].pin == null:
			continue
		var b := _room(PLACES[i])
		var out := _away(PLACES[i])
		var mid := b.get_center()
		var down := String(PLACES[i].wall) in ["floor", "rack"]
		if down:
			# these one looks down on: where the eye meets them half way up
			out = -dir
		var a := (mid - o).dot(out)
		var c := dir.dot(out)
		if c > -0.05 or a > 0.0 or a / c > 3.4:
			continue
		var q := o + dir * (a / c) - mid
		var side := Vector2(q.x, q.z).length() if down else (absf(q.z) if out.x != 0.0 else absf(q.x))
		var wide := maxf(0.5 * (maxf(b.size.x, b.size.z) if down else (b.size.z if out.x != 0.0 else b.size.x)), 0.10)
		var off := maxf(side / wide, absf(q.y) / (b.size.y * 0.5 + 0.06))
		if off < least:
			least = off
			best = i
	return best

## That one comes a little way out from the wall, and a light goes on over it (-1: none).
func show_place(i: int) -> void:
	if i == _aim:
		return
	_aim = i
	if i >= 0:
		if _spot == null:
			_spot = SpotLight3D.new()
			_spot.light_color = Color(1.0, 0.90, 0.74)
			_spot.light_energy = 0.0
			_spot.spot_range = 2.4
			_spot.spot_attenuation = 0.6
			_spot.spot_angle_attenuation = 1.3
			_spot.light_specular = 0.6
			add_child(_spot)
		var b := _room(PLACES[i])
		var out := _away(PLACES[i])
		var mid := b.get_center()
		_spot.position = mid + out * 1.15 + Vector3(0, 0.75, 0)
		_spot.look_at_from_position(_spot.global_position, to_global(mid), Vector3.UP)
		_spot.spot_angle = clampf(rad_to_deg(atan(b.size.length() * 0.5 / _spot.position.distance_to(mid))) * 1.15, 14.0, 42.0)
	set_process(true)

## Out from the wall, into the room.
static func _away(p: Dictionary) -> Vector3:
	return Vector3(-1, 0, 0) if String(p.wall) in ["side", "rack"] else Vector3(0, 0, 1)

func _process(dt: float) -> void:
	var still := true
	var want := 1.0 if _aim >= 0 else 0.0
	if _spot and _spot_k != want:
		_spot_k = move_toward(_spot_k, want, dt * 5.0)
		_spot.light_energy = 3.2 * smoothstep(0.0, 1.0, _spot_k)
		_spot.visible = _spot_k > 0.0
		still = false
	for i in _pins.size():
		var e: Dictionary = _pins[i]
		var to := 1.0 if i == _aim else 0.0
		if e.pin == null or float(e.k) == to or bool(e.busy):
			continue
		e.k = move_toward(float(e.k), to, dt * 5.0)
		still = false
		var s := smoothstep(0.0, 1.0, float(e.k))
		var home: Transform3D = e.home
		var wall := String(PLACES[i].wall)
		if wall == "floor":
			continue
		var up := 0.05 if wall == "rack" else 0.012
		(e.pin as Node3D).transform = Transform3D(home.basis, home.origin + _away(PLACES[i]) * 0.065 * s + Vector3(0, up * s, 0))
	if still:
		set_process(false)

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

## A piece of card on a string: the price, or our snail stamped on it.
func _tag(p: Dictionary, ours: bool) -> Node3D:
	var step := int(p.step)
	if step == 0 or not TIE.has(p.mark):
		return null
	var wall := String(p.wall)
	var ax := _axes({"floor": "back", "rack": "side"}.get(wall, wall))
	var turn := 0.10 * sin(p.at.x * 23.0 + p.at.z * 41.0)
	var t := Node3D.new()
	t.transform = Transform3D(ax * Basis(Vector3.UP, turn * 1.4) * Basis(Vector3.BACK, turn), (p.at as Vector3) + ax * (TIE[p.mark] as Vector3))
	t.scale = Vector3.ONE * {"lamp": 0.95, "boots": 0.95, "cart": 1.5}.get(String(p.lv), 1.2)
	t.add_child(Gear.part("cedula", Vector3.ZERO, Gear.SHED))
	var w: MeshInstance3D
	if ours:
		w = _paint("belyeg", Vector2(0.076, 0.076))
		w.transform = Transform3D(Basis(Vector3.BACK, 0.16 - turn), Vector3(0.001, -0.048, 0.0018))
	else:
		var ink := StandardMaterial3D.new()
		ink.albedo_texture = load("res://assets/textures/iras.png")
		ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ink.roughness = 0.9
		ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var price := Game.fmt_money(Game.step_cost(String(p.lv), step))
		w = MeshLib.mi(Penman.write(price, minf(0.0265, 0.113 / Penman.width(price))), ink, Vector3(0, -0.044, 0.0018), Vector3(0.03, 0, -0.02))
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.add_child(w)
	return t

## Paid for: the price comes off and flutters to the floor.
func _drop_tag(p: Dictionary) -> void:
	var t := _tag(p, false)
	if t == null:
		return
	add_child(t)
	var from := t.transform
	var out := _away(p)
	var low := FLOOR + 0.012
	var tw := t.create_tween()
	tw.tween_method(func(s: float) -> void:
		var k := minf(1.0, s / 1.5)
		var fall := k * k * (3.0 - 2.0 * k)
		var flat := smoothstep(0.7, 1.0, k)
		var at := from.origin + out * (0.55 * k) + Vector3(0.10 * sin(s * 5.2) * (1.0 - k), 0, 0)
		at.y = lerpf(from.origin.y, low, fall)
		var b := from.basis * Basis(Vector3.BACK, 0.9 * sin(s * 6.1) * (1.0 - flat)) * Basis(Vector3.RIGHT, -PI / 2 * flat - 0.7 * sin(s * 4.4) * (1.0 - flat))
		t.transform = Transform3D(b.scaled_local(Vector3.ONE * (1.0 - smoothstep(2.4, 2.9, s) * 0.999)), at), 0.0, 2.9, 2.9)
	tw.tween_callback(t.queue_free)

## Bought: it comes off its hook, is turned round once for everybody to see, goes back and swings itself still.
func _bring(e: Dictionary, p: Dictionary) -> void:
	var pin: Node3D = e.pin
	var home: Transform3D = e.home
	var wall := String(p.wall)
	var out := _away(p)
	var hangs := wall in ["back", "side"]
	e.busy = true
	_glints(_room(p).get_center() + out * 0.3, _room(p).size.length())
	var tw := pin.create_tween()
	tw.tween_method(func(t: float) -> void:
		var come := smoothstep(0.0, 0.42, t) * (1.0 - smoothstep(1.35, 1.85, t))
		var at := home.origin + out * (0.46 if hangs else 0.34) * come + Vector3(0, (0.05 if hangs else 0.26) * come, 0)
		var b := home.basis
		if wall == "floor":
			# the wagon only hops: twice, the second time lower
			at = home.origin + Vector3(0, 0.13 * absf(sin(t * 6.4)) * exp(-1.7 * t), 0)
			b = b * Basis(Vector3.BACK, 0.05 * sin(t * 12.8) * exp(-2.0 * t))
		else:
			b = Basis(Vector3.UP, TAU * smoothstep(0.30, 1.45, t)) * b
		if hangs:
			var u := maxf(0.0, t - 1.72)
			b = b * Basis(Vector3.RIGHT, -0.30 * exp(-1.9 * u) * sin(u * 7.2)) * Basis(Vector3.BACK, 0.10 * exp(-1.6 * u) * sin(u * 5.1))
		pin.transform = Transform3D(b, at), 0.0, 4.4, 4.4)
	tw.tween_callback(func() -> void:
		e.busy = false
		e.k = 0.0
		pin.transform = home
		set_process(true))

## A handful of glints flying off it.
func _glints(at: Vector3, big: float) -> void:
	var g := CPUParticles3D.new()
	g.one_shot = true
	g.amount = 34
	g.lifetime = 1.1
	g.explosiveness = 0.55
	g.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	g.emission_sphere_radius = clampf(big * 0.32, 0.12, 0.42)
	g.direction = Vector3.UP
	g.spread = 180.0
	g.initial_velocity_min = 0.25
	g.initial_velocity_max = 0.75
	g.gravity = Vector3(0, -0.55, 0)
	g.damping_min = 0.6
	g.damping_max = 1.2
	g.scale_amount_min = 0.5
	g.scale_amount_max = 1.2
	var c := Curve.new()
	for q in [[0.0, 0.0], [0.12, 1.0], [0.6, 0.7], [1.0, 0.0]]:
		c.add_point(Vector2(q[0], q[1]))
	g.scale_amount_curve = c
	var m := QuadMesh.new()
	m.size = Vector2(0.034, 0.034)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = _star()
	mat.albedo_color = Color(1.0, 0.82, 0.42)
	m.material = mat
	g.mesh = m
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = at
	add_child(g)
	g.emitting = true
	get_tree().create_timer(2.6).timeout.connect(func():
		if is_instance_valid(g):
			g.queue_free())

static var _star_tex: ImageTexture
## A small four-pointed glint.
static func _star() -> ImageTexture:
	if _star_tex == null:
		var im := Image.create(48, 48, false, Image.FORMAT_RGBA8)
		for y in 48:
			for x in 48:
				var q := Vector2(x - 23.5, y - 23.5) / 23.5
				var a := exp(-q.length_squared() * 26.0) + 0.85 * exp(-absf(q.x) * 26.0) * maxf(0.0, 1.0 - absf(q.y)) + 0.85 * exp(-absf(q.y) * 26.0) * maxf(0.0, 1.0 - absf(q.x))
				im.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0) * smoothstep(1.0, 0.7, q.length())))
		_star_tex = ImageTexture.create_from_image(im)
	return _star_tex
