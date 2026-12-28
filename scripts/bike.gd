class_name Bike
extends Node3D
## One of the team's bicycles: its parts, and how they move together (bikes.gd says how it goes). It faces -z, its
## origin is on the ground under the saddle. The measures are those of tools/blender/bicikli.py.

const GLB := "res://assets/props/bicikli.glb"
const R := 0.175                       # a wheel, and where the two of them stand
const REAR := 0.245
const FRONT := -0.585
const BASE := REAR - FRONT
const BB := Vector3(0, 0.150, -0.105)  # the cranks' axle
const CRANK := 0.056
const PEDAL := Vector3(0.125, 0, 0)    # how far out from it the middle of a pedal is, and its top over its axle
const PEDAL_TOP := 0.0095
const HEAD := Vector3(0, 0.425, -0.468)            # the bars turn about AXIS through this
const AXIS := Vector3(0, 0.928477, 0.371391)
const SADDLE := 0.367
const STAND := Vector3(-0.026, 0.146, -0.070)
const REST := 0.103                    # how far it leans on its stand (rad)
const BASKET := Vector3(0, 0.404, -0.580)
# the two ends of a grip, on the right side
const GRIP := [Vector3(0.2072, 0.6478, -0.2660), Vector3(0.2224, 0.6405, -0.1720)]
const COLORS := [Color("7fb8a4"), Color("c4473a"), Color("6f9ec7"), Color("e0b04a"), Color("b58bb0")]

var bars: Node3D                       # everything that turns with them (origin: HEAD)
var wheels: Array[Node3D] = [null, null]           # rear, front
var cranks: Node3D
var pedals: Array[Node3D] = [null, null]           # left, right
var stand: Node3D
var load_: Node3D                      # what stands in the basket
var beam: SpotLight3D
var _glass: MeshInstance3D
var _lit := -1.0

func build(color: int) -> void:
	_part("bicikli_szin", self, 95.0, COLORS[color % COLORS.size()])
	_part("bicikli", self, 95.0)
	_part("bicikli_festes", self, 18.0)
	bars = Node3D.new()
	bars.position = HEAD
	add_child(bars)
	_part("bicikli_kormany_szin", bars, 95.0, COLORS[color % COLORS.size()])
	_part("bicikli_kormany", bars, 95.0)
	_part("bicikli_kosar", bars, 95.0)
	_glass = _part("bicikli_lampa", bars, 60.0)
	_glass.material_override = (Gear.mat("lens") as Material).duplicate()
	wheels[0] = _part("bicikli_kerek", self, 95.0)
	wheels[0].position = Vector3(0, R, REAR)
	wheels[1] = _part("bicikli_kerek", bars, 95.0)
	wheels[1].position = Vector3(0, R, FRONT) - HEAD
	cranks = _part("bicikli_hajto", self, 45.0)
	cranks.position = BB
	for i in 2:
		pedals[i] = _part("bicikli_pedal", self, 45.0)
		pedals[i].rotation.y = PI if i == 0 else 0.0
	stand = _part("bicikli_tamasz", self, 45.0)
	stand.position = STAND

func _part(n: String, to: Node3D, end: float, tint := Color.WHITE) -> MeshInstance3D:
	var m := Gear.part(n, Vector3.ZERO, GLB)
	end *= Game.view_k()
	Konnyu.end_at(m, end, end * 0.1)
	m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if end < 90.0 * Game.view_k():
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if tint != Color.WHITE:
		ValleyThings.paint(m, tint)
	to.add_child(m)
	return m

## on: where it stands (its two wheels on the ground); lean: over to the left; turned: the bars to the left; rolled: how far
## the wheels have gone (m); crank: how far round, 0 = the right pedal up; down: the stand, 0..1. All angles in radians.
func pose(on: Transform3D, lean: float, turned: float, rolled: float, crank: float, down: float) -> void:
	transform = on * Transform3D(Basis(Vector3.BACK, lean), Vector3.ZERO)
	bars.basis = Basis(AXIS, turned)
	for w in wheels:
		w.rotation.x = -fposmod(rolled / R, TAU)
	cranks.rotation.x = -fposmod(crank, TAU)
	for i in 2:
		pedals[i].position = pedal_at(i, crank)
	stand.rotation.x = lerpf(-1.62, 0.0, smoothstep(0.0, 1.0, down))

## The middle of a pedal (0 left, 1 right) in the bicycle's own space.
static func pedal_at(i: int, crank: float) -> Vector3:
	var o := -1.0 if i == 0 else 1.0
	return BB + Vector3(o * PEDAL.x, 0, 0) + Basis(Vector3.RIGHT, -crank) * Vector3(0, o * CRANK, 0)

## [the middle of a grip, the way it goes out from the bars] (world).
func grip(i: int) -> Array:
	var o := -1.0 if i == 0 else 1.0
	var a: Vector3 = GRIP[0]
	var b: Vector3 = GRIP[1]
	var side := Vector3(o, 1, 1)
	var x := bars.global_transform
	return [x * ((a + b) * 0.5 * side - HEAD), (x.basis * ((b - a) * side)).normalized()]

## Puts something into the basket (null: takes it out).
func load_basket(n: Node3D) -> void:
	if load_:
		load_.queue_free()
	load_ = n
	if n:
		n.scale = Vector3.ONE * 0.67
		n.position = BASKET - HEAD
		bars.add_child(n)

## Its lamp, 0..1: the faster the wheels go round, the brighter.
func shine(k: float) -> void:
	if absf(k - _lit) < 0.01:
		return
	_lit = k
	var m := _glass.material_override as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if k > 0.02 else BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = k > 0.02
	m.emission = Color(1.0, 0.88, 0.62)
	m.emission_energy_multiplier = 3.2 * k
	if beam == null and k > 0.0:
		beam = SpotLight3D.new()
		beam.position = Vector3(0, 0.345, -0.765) - HEAD
		beam.rotation.x = -0.16
		beam.light_color = Color(1.0, 0.90, 0.70)
		beam.spot_angle = 27.0
		beam.spot_range = 9.0
		beam.spot_attenuation = 1.1
		beam.spot_angle_attenuation = 0.8
		beam.light_specular = 0.4
		beam.distance_fade_enabled = true
		beam.distance_fade_begin = 36.0
		beam.distance_fade_length = 8.0
		bars.add_child(beam)
	if beam:
		beam.visible = k > 0.02
		beam.light_energy = 1.7 * k
