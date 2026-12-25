class_name MapBoard
extends Node3D
## Grandad's map on its stand in the yard (tools/blender/yard.py, drawn by tools/terkep.py): blue pins
## where the team can go, the red one with its thread where the buyer waits tonight. A place that is
## not open yet is only pencil on the map; once it is, the watercolour runs over it. The second sheet,
## the lower valley, is on a wing hinged to the left post.

const PIN := {
	"bazis": Vector3(0.028, 1.083, 0.0143), "szel": Vector3(-0.446, 1.161, 0.0174), "erdo": Vector3(-0.287, 1.593, 0.0156),
	"mocsar": Vector3(0.552, 1.314, 0.0168), "pince": Vector3(0.075, 1.457, 0.0158)}
## The empty ribbons on the map, for the names: middle and width.
const RIBBON := {
	"bazis": [Vector3(0.030, 0.983, 0.0143), 0.215], "szel": [Vector3(-0.516, 1.049, 0.0157), 0.245], "erdo": [Vector3(-0.434, 1.435, 0.0183), 0.245],
	"mocsar": [Vector3(0.522, 1.149, 0.0166), 0.245], "pince": [Vector3(0.286, 1.554, 0.0227), 0.185]}
## The wing: its hinge on the stand and how far it is turned towards us, and on it its one pin and ribbon.
const WING := Transform3D(Basis(Vector3(0.878, 0, -0.479), Vector3.UP, Vector3(0.479, 0, 0.878)), Vector3(-1.095, 0, 0.012))
const WING_PIN := {"to": Vector3(-0.699, 1.5357, 0.0151)}
const WING_RIBBON := {"to": [Vector3(-0.971, 1.2229, 0.0165), 0.168]}
const INK := Color(0.17, 0.11, 0.07)
const PENCIL := Color(0.42, 0.40, 0.37)

var _sheet: MeshInstance3D
var _pins: Node3D
var _wing := Node3D.new()
var _wing_pins: Node3D
var _paint := Vector2.ZERO            # how far the paint has got: the wood, the marsh
var _tw: Tween

func _init() -> void:
	name = "MapBoard"
	for part in ["terkep_allvany", "terkep_uveg", "terkep_cetlik"]:
		add_child(Gear.part(part, Vector3.ZERO, Gear.YARD))
	_sheet = Gear.part("terkep_lap", Vector3.ZERO, Gear.YARD)
	add_child(_sheet)
	_wing.transform = WING
	add_child(_wing)
	for part in ["terkep_szarny", "terkep_lap2", "terkep_szeg2"]:
		_wing.add_child(Gear.part(part, Vector3.ZERO, Gear.YARD))
	_pins = Node3D.new()
	add_child(_pins)
	_wing_pins = Node3D.new()
	_wing.add_child(_wing_pins)
	# a lantern on the end of the tie beam, its light on the map
	add_child(Gear.part("kocsi_lampas", Vector3(-1.035, 2.078, 0.375)))
	var glow := OmniLight3D.new()
	glow.position = Vector3(-1.035, 1.985, 0.40)
	glow.light_color = Color(1.0, 0.70, 0.40)
	glow.light_energy = 0.35
	glow.omni_range = 2.6
	add_child(glow)
	var spot := SpotLight3D.new()
	spot.position = Vector3(-0.42, 2.02, 0.62)
	spot.light_color = Color(1.0, 0.80, 0.55)
	spot.light_energy = 0.42
	spot.spot_range = 3.4
	spot.spot_angle = 58.0
	spot.spot_attenuation = 0.7
	spot.distance_fade_enabled = true
	spot.distance_fade_begin = 26.0
	spot.distance_fade_length = 6.0
	add_child(spot)
	spot.look_at_from_position(spot.position, Vector3(0.05, 1.30, 0.0), Vector3.UP)
	_paint = _opened()
	_show_paint(_paint)
	refresh()

func _opened() -> Vector2:
	return Vector2(1.0 if Maps.unlocked("erdo") else 0.0, 1.0 if Maps.unlocked("mocsar") else 0.0)

func _show_paint(v: Vector2) -> void:
	_paint = v
	_sheet.set_instance_shader_parameter("opened", v)

func refresh() -> void:
	for c in _pins.get_children() + _wing_pins.get_children():
		c.queue_free()
	var to := _opened()
	if to != _paint and (_tw == null or not _tw.is_running()):
		if is_inside_tree() and to.x + to.y > _paint.x + _paint.y:
			_tw = create_tween()
			_tw.tween_method(_show_paint, _paint, to, 3.2).set_trans(Tween.TRANS_SINE)
		else:
			_show_paint(to)
	if Maps.unlocked("pince"):
		_pins.add_child(Gear.part("cetli_pince", Vector3.ZERO, Gear.YARD))
	for id: String in PIN.keys() + WING_PIN.keys():
		var low := WING_PIN.has(id)
		var on: Node3D = _wing_pins if low else _pins
		var ribbon: Array = WING_RIBBON[id] if low else RIBBON[id]
		var open: bool = id == "bazis" or Maps.unlocked(id)
		if id == "pince" and not open:
			continue
		var tonight: bool = id == Game.map
		if open:
			var p := Gear.part("gombostu_piros" if tonight else "gombostu_kek", WING_PIN[id] if low else PIN[id], Gear.YARD)
			# nobody pushes a pin in quite straight
			p.rotation = Vector3(0.16 * sin(id.hash() % 7), 0.20 * cos(id.hash() % 11), 0.0)
			on.add_child(p)
		if tonight:
			on.add_child(Gear.part("zsinor_" + id, Vector3.ZERO, Gear.YARD))
		var l := ValleyThings.words(Maps.title(id).get_slice(",", 0), ribbon[1], 0.018 if low else 0.026, INK if open else PENCIL, "Fredoka")
		l.position = (ribbon[0] as Vector3) + Vector3(0, 0, 0.0012)
		l.visibility_range_end = 9.0
		on.add_child(l)
