class_name Snail
extends Node3D
## One snail on the ground. Most are Roman snails (Helix pomatia); grove snails (Cepaea) are
## smaller and banded, and weigh less. Every one of them can be picked and is paid by weight.

enum State { CRAWL, HELD, GONE }

## Snails on the ground are drawn this much bigger than life so they can be spotted from standing
## height. Sizes and weights use the real millimetres.
const VIS_K := 2.0
enum Species { ROMAN, GROVE }

var id := 0
var mm := 30.0
var species := Species.ROMAN
var seed_v := 0.0
var speed := 0.01
var born := 0.0
var yaw := 0.0
var state := State.CRAWL
var holder := 0                 # peer holding it
var body: MeshInstance3D
var shell: MeshInstance3D
var _retract := 0.0
var _scared := 0.0
var _trail_acc := 0.0
var _fix := Vector3.INF
var _fix_yaw := 0.0
var _hl := 0.0

static func init_params(body_mi: GeometryInstance3D, shell_mi: GeometryInstance3D, seed_f: float, grove := false) -> void:
	# every instance uniform is set explicitly: unset ones are not reliably defaulted
	shell_mi.set_instance_shader_parameter("tint", Vector3(1, 1, 1))
	shell_mi.set_instance_shader_parameter("highlight", 0.0)
	shell_mi.set_instance_shader_parameter("seed", seed_f)
	shell_mi.set_instance_shader_parameter("bands", 1.0 if grove else 0.0)
	body_mi.set_instance_shader_parameter("seed", seed_f)
	body_mi.set_instance_shader_parameter("retract", 0.0)
	body_mi.set_instance_shader_parameter("crawl", 1.0)
	body_mi.set_instance_shader_parameter("highlight", 0.0)

## Grams for a shell size: big ones are heavy.
static func weight_g(size_mm: float, sp: int) -> float:
	return (0.00062 if sp == Species.ROMAN else 0.00035) * size_mm * size_mm * size_mm

static func make_model(size_mm: float, sp: int, seed_f: float, detail := false) -> Node3D:
	var n := Node3D.new()
	var b := MeshLib.mi(MeshLib.body_mesh(), MeshLib.body_material())
	var s := MeshLib.mi(MeshLib.shell_mesh(220, 32) if detail else MeshLib.shell_mesh(90, 20), MeshLib.shell_material(), MeshLib.SHELL_POS)
	b.name = "Body"
	s.name = "Shell"
	init_params(b, s, seed_f, sp == Species.GROVE)
	n.add_child(b)
	n.add_child(s)
	n.scale = Vector3.ONE * size_mm / 1000.0
	return n

func setup(d: Dictionary) -> void:
	id = int(d.id)
	mm = float(d.mm)
	species = int(d.sp)
	seed_v = float(d.seed)
	speed = float(d.speed)
	born = float(d.born)
	yaw = float(d.yaw)
	position = d.pos
	body = MeshLib.mi(MeshLib.body_mesh(), MeshLib.body_material())
	shell = MeshLib.mi(MeshLib.shell_mesh(90, 20), MeshLib.shell_material(), MeshLib.SHELL_POS)
	init_params(body, shell, seed_v, species == Species.GROVE)
	add_child(body)
	add_child(shell)
	scale = Vector3.ONE * mm * VIS_K / 1000.0
	rotation.y = yaw
	for mi in [body, shell]:
		(mi as GeometryInstance3D).visibility_range_end = 24.0
		(mi as GeometryInstance3D).visibility_range_end_margin = 3.0
		(mi as GeometryInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func data() -> Dictionary:
	return {"id": id, "mm": mm, "sp": species, "seed": seed_v, "speed": speed, "born": born, "yaw": yaw, "pos": position}

func weight() -> float:
	return weight_g(mm, species)

func set_highlight(v: float) -> void:
	if absf(v - _hl) < 0.01:
		return
	_hl = v
	shell.set_instance_shader_parameter("highlight", v)
	body.set_instance_shader_parameter("highlight", v)

func scare(amount: float) -> void:
	_scared = maxf(_scared, amount)

## Host correction: blend towards where the host says this snail is.
func correct(p: Vector3, y: float) -> void:
	_fix = p
	_fix_yaw = y

## Crawling: a slow wander that steers away from the road and the edges of the field.
func step(dt: float, t: float, world: World) -> void:
	if state != State.CRAWL:
		return
	_scared = maxf(0.0, _scared - dt * 0.6)
	var want_retract := 1.0 if _scared > 0.5 else 0.0
	_retract = move_toward(_retract, want_retract, dt * (2.5 if want_retract > _retract else 0.9))
	body.set_instance_shader_parameter("retract", _retract)
	body.set_instance_shader_parameter("crawl", 1.0 - _retract)
	if _retract > 0.05:
		return
	var age := t - born
	var turn := 0.35 * sin(age * 0.21 + seed_v * 3.0) + 0.2 * sin(age * 0.53 + seed_v * 7.0)
	yaw += turn * dt
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var p := position + fwd * speed * dt
	# keep off the road and inside the field
	var r := World.PLAY.grow(-1.0)
	if p.z > World.DITCH_Z + 2.2 or not r.has_point(Vector2(p.x, p.z)):
		yaw += PI * dt * 0.8
		p = position
	p.y = world.ground_y(p.x, p.z)
	if _fix != Vector3.INF:
		p = p.lerp(_fix, minf(1.0, dt * 0.8))
		p.y = world.ground_y(p.x, p.z)
		yaw = lerp_angle(yaw, _fix_yaw, minf(1.0, dt * 0.8))
		if p.distance_to(_fix) < 0.002:
			_fix = Vector3.INF
	_trail_acc += position.distance_to(p)
	position = p
	var n := world.ground_normal(p.x, p.z)
	var b := Basis(Vector3.UP, yaw)
	var axis := Vector3.UP.cross(n)
	if axis.length() > 0.001:
		b = Basis(axis.normalized(), Vector3.UP.angle_to(n)) * b
	basis = b.scaled(Vector3.ONE * mm * VIS_K / 1000.0)
	if _trail_acc > 0.022:
		_trail_acc = 0.0
		world.trail(p - fwd * mm * VIS_K * 0.0013, yaw, mm * VIS_K / 30.0)
