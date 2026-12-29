class_name Snail
extends Node3D
## One snail on the ground. Most are Roman snails (Helix pomatia); grove snails (Cepaea) are
## smaller and banded, and weigh less. Every one of them can be picked and is paid by weight.

enum State { CRAWL, HELD, GONE }

## Snails on the ground are drawn this much bigger than life so they can be spotted from standing
## height. Sizes and weights use the real millimetres.
const VIS_K := 4.4
enum Species { ROMAN, GROVE, ALBINO, LEFTY, POND, RAMSHORN, GLASS, GOLDEN, GLOW, GHOST }
## Rare snails a collector wants: name, price for a mid-sized one, lives in water, shell size range (mm).
const RARE := {
	Species.ALBINO: ["sp_albino", 6000, false, 34.0, 44.0],
	Species.LEFTY: ["sp_lefty", 9000, false, 32.0, 42.0],
	Species.POND: ["sp_pond", 4000, true, 40.0, 54.0],
	Species.RAMSHORN: ["sp_ram", 7000, true, 24.0, 32.0],
	Species.GLASS: ["sp_glass", 8000, false, 20.0, 27.0],
	Species.GOLDEN: ["sp_golden", 25000, false, 36.0, 46.0],
	Species.GLOW: ["sp_glow", 11000, false, 34.0, 44.0],        # only out in a storm
	Species.GHOST: ["sp_ghost", 13000, false, 36.0, 48.0],      # only out in the fog
}
## Shell shape (see MeshLib.SHAPES), shell colouring for the shader, and a tint for the skin.
const LOOK := {
	Species.ROMAN: ["roman", 0, Vector3(1, 1, 1)],
	Species.GROVE: ["roman", 1, Vector3(1, 1, 1)],
	Species.ALBINO: ["roman", 2, Vector3(2.5, 2.5, 2.7)],
	Species.LEFTY: ["lefty", 0, Vector3(1, 1, 1)],
	Species.POND: ["pond", 3, Vector3(0.72, 0.72, 0.72)],
	Species.RAMSHORN: ["ram", 4, Vector3(2.0, 0.6, 0.55)],
	Species.GLASS: ["glass", 5, Vector3(0.65, 0.75, 1.0)],
	Species.GOLDEN: ["roman", 6, Vector3(2.1, 1.7, 1.05)],
	Species.GLOW: ["roman", 7, Vector3(0.42, 0.62, 0.62)],
	Species.GHOST: ["roman", 2, Vector3(1, 1, 1)],
}
## What the glowing and the ghost snail light up round themselves: colour, energy, reach (m).
const LIGHT := {
	Species.GLOW: [Color(0.36, 1.0, 0.80), 0.9, 2.1],
	Species.GHOST: [Color(0.66, 0.82, 1.0), 0.55, 1.6],
}

static func is_rare(sp: int) -> bool:
	return RARE.has(sp)

static func lives_in_water(sp: int) -> bool:
	return RARE.has(sp) and bool(RARE[sp][2])

## What keeping one at home is good for (see Village.perk), "" for the everyday kinds.
static func perk_text(sp: int) -> String:
	return Game.t("pk_" + String(RARE[sp][0]).trim_prefix("sp_")) if RARE.has(sp) else ""

static func species_name(sp: int) -> String:
	if RARE.has(sp):
		return Game.t(String(RARE[sp][0]))
	return Game.t("species_grove") if sp == Species.GROVE else Game.t("species_ok")

## What a collector pays: bigger ones a little more.
static func rare_value(sp: int, size_mm: float) -> int:
	if not RARE.has(sp):
		return 0
	var r: Array = RARE[sp]
	var k := inverse_lerp(float(r[3]), float(r[4]), size_mm)
	return int(round(float(r[1]) * (0.8 + 0.4 * clampf(k, 0.0, 1.2)) / 10.0)) * 10

var id := 0
var mm := 30.0
var species := Species.ROMAN
var seed_v := 0.0
var speed := 0.01
var born := 0.0
var yaw := 0.0
var state := State.CRAWL
var holder := 0                 # peer holding it
var perch := -1                 # it sits on top of a wall (World.walls): which one
var body: MeshInstance3D
var shell: MeshInstance3D
var _retract := 0.0
var _scared := 0.0
var _trail_acc := 0.0
var _fix := Vector3.INF
var _fix_yaw := 0.0
var _hl := 0.0
var _sense := 0.0

static func init_params(body_mi: GeometryInstance3D, shell_mi: GeometryInstance3D, seed_f: float, sp := 0) -> void:
	# every instance uniform is set explicitly: unset ones are not reliably defaulted
	var look: Array = LOOK.get(sp, LOOK[Species.ROMAN])
	shell_mi.set_instance_shader_parameter("tint", Vector3(1, 1, 1))
	shell_mi.set_instance_shader_parameter("highlight", 0.0)
	shell_mi.set_instance_shader_parameter("seed", seed_f)
	shell_mi.set_instance_shader_parameter("bands", float(look[1]))
	shell_mi.set_instance_shader_parameter("sense", 0.0)
	body_mi.set_instance_shader_parameter("sense", 0.0)
	body_mi.set_instance_shader_parameter("skin_tint", look[2])
	body_mi.set_instance_shader_parameter("seed", seed_f)
	body_mi.set_instance_shader_parameter("retract", 0.0)
	body_mi.set_instance_shader_parameter("crawl", 1.0)
	body_mi.set_instance_shader_parameter("highlight", 0.0)
	body_mi.set_instance_shader_parameter("glow", 1.0 if sp == Species.GLOW else 0.0)

## What a snail's soft parts and its shell are drawn with: the ghost snail is all of one thing.
static func skin(sp: int) -> ShaderMaterial:
	return MeshLib.shader_mat("res://shaders/szellemcsiga.gdshader") if sp == Species.GHOST else MeshLib.body_material()

static func shell_mat(sp: int) -> ShaderMaterial:
	return MeshLib.shader_mat("res://shaders/szellemcsiga.gdshader") if sp == Species.GHOST else MeshLib.shell_material()

## Grams for a shell size: big ones are heavy.
static func weight_g(size_mm: float, sp: int) -> float:
	var k := 0.00035 if sp == Species.GROVE else (0.00028 if sp == Species.RAMSHORN or sp == Species.GLASS else 0.00062)
	return k * size_mm * size_mm * size_mm

static func shape_of(sp: int) -> String:
	return String(LOOK.get(sp, LOOK[Species.ROMAN])[0])

static func make_model(size_mm: float, sp: int, seed_f: float, detail := false) -> Node3D:
	var n := Node3D.new()
	var shape := shape_of(sp)
	var b := MeshLib.mi(MeshLib.body_mesh(shape), skin(sp))
	var s := MeshLib.mi(MeshLib.shell_mesh(220, 32, shape) if detail else MeshLib.shell_mesh(90, 20, shape), shell_mat(sp), MeshLib.shell_pos(shape))
	b.name = "Body"
	s.name = "Shell"
	init_params(b, s, seed_f, sp)
	n.add_child(b)
	n.add_child(s)
	n.scale = Vector3.ONE * size_mm / 1000.0
	return n

## How finely its shell is made (along, round): in full, some steps away, and where it is a few pixels.
const FINE := [Vector2i(130, 28), Vector2i(44, 12), Vector2i(24, 8)]
const STEP_1 := 5.5
const STEP_2 := 11.0
var _shape := "roman"
var _fine := 0

static func shell_of(shape: String, low: int) -> ArrayMesh:
	return MeshLib.shell_mesh(FINE[low].x, FINE[low].y, shape)

## Makes every shell and body that can turn up in the night, so that none has to be made in the middle of it.
static func prepare() -> void:
	for sp: int in LOOK:
		for low in 3:
			shell_of(shape_of(sp), low)
			MeshLib.body_mesh(shape_of(sp), low)
			Game.breathe()

## It is looked at from `d` metres away.
func seen_from(d: float) -> void:
	var l := 0 if d < STEP_1 else (1 if d < STEP_2 else 2)
	# a little further before it gets simpler again, so that it does not change to and fro
	if l > _fine and d < (STEP_1 if _fine == 0 else STEP_2) + 0.5:
		return
	if l == _fine:
		return
	_fine = l
	body.mesh = MeshLib.body_mesh(_shape, l)
	shell.mesh = shell_of(_shape, l)

func setup(d: Dictionary) -> void:
	id = int(d.id)
	mm = float(d.mm)
	species = int(d.sp)
	seed_v = float(d.seed)
	speed = float(d.speed)
	born = float(d.born)
	yaw = float(d.yaw)
	position = d.pos
	perch = int(d.get("perch", -1))
	if bool(d.get("up", false)):
		_up = 0.0                      # it is only just coming out of the ground
	if d.has("from"):
		_from = d.from                 # it is flying out of a bucket
		_to = position
		_air = -float(d.get("wait", 0.0))
		visible = false
	_shape = shape_of(species)
	body = MeshLib.mi(MeshLib.body_mesh(_shape), skin(species))
	shell = MeshLib.mi(shell_of(_shape, 0), shell_mat(species), MeshLib.shell_pos(_shape))
	init_params(body, shell, seed_v, species)
	add_child(body)
	add_child(shell)
	scale = Vector3.ONE * mm * VIS_K / 1000.0
	rotation.y = yaw
	for mi in [body, shell]:
		(mi as GeometryInstance3D).visibility_range_end = 30.0 if species != Species.GOLDEN and not LIGHT.has(species) else 60.0
		(mi as GeometryInstance3D).visibility_range_end_margin = 3.0
		(mi as GeometryInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if species != Species.GHOST else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if LIGHT.has(species):
		_light_up()

var _glow: Node3D

## The light it sheds on the grass, and the spark it is from far away. (Not in the snail's own small scale.)
func _light_up() -> void:
	var q: Array = LIGHT[species]
	_glow = Node3D.new()
	_glow.top_level = true
	add_child(_glow)
	var l := OmniLight3D.new()
	l.light_color = q[0]
	l.light_energy = q[1]
	l.omni_range = q[2]
	l.omni_attenuation = 1.3
	l.light_specular = 0.2
	l.light_volumetric_fog_energy = 0.8
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 26.0
	l.distance_fade_length = 8.0
	_glow.add_child(l)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var far := MeshLib.mi(quad, MeshLib.shader_mat("res://shaders/csigafeny.gdshader"), Vector3.ZERO, Vector3.ZERO, false)
	far.set_instance_shader_parameter("colour", Vector3(q[0].r, q[0].g, q[0].b))
	far.set_instance_shader_parameter("power", 1.0 if species == Species.GLOW else 0.45)
	far.visibility_range_end = 60.0
	far.extra_cull_margin = 2.0
	_glow.add_child(far)
	_glow.position = position + Vector3(0, 0.22, 0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _glow:
		_glow.visible = is_visible_in_tree()

func data() -> Dictionary:
	return {"id": id, "mm": mm, "sp": species, "seed": seed_v, "speed": speed, "born": born, "yaw": yaw, "pos": position, "perch": perch}

func weight() -> float:
	return weight_g(mm, species)

func set_highlight(v: float) -> void:
	if absf(v - _hl) < 0.01:
		return
	_hl = v
	shell.set_instance_shader_parameter("highlight", v)
	body.set_instance_shader_parameter("highlight", v)

## Csigaszem: a faint cool glow, so it can be found in the grass.
func set_sense(v: float) -> void:
	if absf(v - _sense) < 0.03:
		return
	_sense = v
	shell.set_instance_shader_parameter("sense", v)
	body.set_instance_shader_parameter("sense", v)

func scare(amount: float) -> void:
	_scared = maxf(_scared, amount)

## Host correction: blend towards where the host says this snail is.
func correct(p: Vector3, y: float) -> void:
	_fix = p
	_fix_yaw = y

## The body carries its house high and aslant. Once it has drawn itself in, the house lies on the ground, on its mouth.
var _lies := 0.0

func _lie() -> void:
	if absf(_retract - _lies) < 0.002 and (_retract > 0.0 or _lies == 0.0):
		return
	_lies = _retract
	var k := smoothstep(0.0, 1.0, _retract)
	var flat := MeshLib.shell_lying(_shape)
	shell.transform = Transform3D(Basis(Quaternion.IDENTITY.slerp(flat.basis.get_rotation_quaternion(), k)), MeshLib.shell_pos(_shape).lerp(flat.origin, k))

var _up := 1.0                         # below 1 it is still pushing up out of the wet soil

## The shell heaves up through the soil, tilted, and settles; only then does the snail look out.
func _come_up(dt: float, world: World) -> void:
	_up = minf(1.0, _up + dt / 1.5)
	_retract = 1.0
	body.set_instance_shader_parameter("retract", 1.0)
	body.set_instance_shader_parameter("crawl", 0.0)
	var k := smoothstep(0.0, 1.0, _up)
	var s := mm * VIS_K / 1000.0
	var g := world.ground_y(position.x, position.z)
	position.y = g - (1.0 - k) * s * 0.95
	_lie()
	var rock := sin(_up * 19.0) * 0.22 * (1.0 - k)
	basis = (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, (1.0 - k) * 0.7 + rock) * Basis(Vector3.BACK, rock * 0.8)).scaled(Vector3.ONE * s)

var _from := Vector3.INF               # out of whose bucket it is flying (INF: it is not), and where to
var _to := Vector3.ZERO
var _air := 0.0                        # for how long it has been in the air (below 0: it is still in there)
const AIR := 0.52

func flying() -> bool:
	return _from != Vector3.INF

## Out in an arc, turning over and over, all of it in the shell; then it lies there and thinks about it.
func _tumble(dt: float, world: World) -> void:
	_air += dt
	if _air < 0.0:
		return
	visible = true
	_retract = 1.0
	_scared = 1.6
	body.set_instance_shader_parameter("retract", 1.0)
	body.set_instance_shader_parameter("crawl", 0.0)
	var u := minf(1.0, _air / AIR)
	var s := mm * VIS_K / 1000.0
	_to.y = world.ground_y(_to.x, _to.z)
	_lie()
	position = _from.lerp(_to, u) + Vector3(0, (0.35 + 0.15 * sin(seed_v * 9.0)) * 4.0 * u * (1.0 - u), 0)
	basis = (Basis(Vector3.UP, yaw) * Basis(Vector3(cos(seed_v), 0, sin(seed_v)), (1.0 - u) * (7.0 + 3.0 * sin(seed_v * 5.0)))).scaled(Vector3.ONE * s)
	if u >= 1.0:
		_from = Vector3.INF
		Game.play_at("pick", position, get_parent(), -9.0, 0.7)

## Up on a wall it goes to and fro along the top, the same on every machine.
func _on_wall(t: float, world: World) -> void:
	if perch >= world.walls.size():
		return
	var w: Transform3D = world.walls[perch].x
	var u := (t - born) * 0.055 + seed_v
	position = w * (SnailField.ON_WALL + Vector3(0.13 * sin(u), 0.002, 0.03 * sin(u * 1.7)))
	yaw = w.basis.get_euler().y - PI / 2 * clampf(cos(u) * 3.0, -1.0, 1.0)
	basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * mm * VIS_K / 1000.0)

## Crawling: a slow wander that steers away from the road and the edges of the field.
func step(dt: float, t: float, world: World, lures: Array = []) -> void:
	if _glow:
		_glow.position = position + Vector3(0, 0.22, 0)
	if state != State.CRAWL:
		_from = Vector3.INF
		return
	if flying():
		_tumble(dt, world)
		return
	if _up < 1.0:
		_come_up(dt, world)
		return
	_scared = maxf(0.0, _scared - dt * 0.6)
	var want_retract := 1.0 if _scared > 0.5 else 0.0
	_retract = move_toward(_retract, want_retract, dt * (2.5 if want_retract > _retract else 0.9))
	body.set_instance_shader_parameter("retract", _retract)
	body.set_instance_shader_parameter("crawl", 1.0 - _retract)
	_lie()
	if perch >= 0:
		_on_wall(t, world)
		return
	if _retract > 0.05:
		return
	var age := t - born
	var turn := 0.35 * sin(age * 0.21 + seed_v * 3.0) + 0.2 * sin(age * 0.53 + seed_v * 7.0)
	yaw += turn * dt
	var spd := speed
	# Csalogató: snails within smelling distance turn and hurry (for a snail) towards the eater
	for lp in lures:
		var to := Vector2((lp as Vector3).x - position.x, (lp as Vector3).z - position.z)
		var dd := to.length()
		if dd < 8.0 and dd > 0.6:
			yaw = lerp_angle(yaw, atan2(-to.x, -to.y), minf(1.0, dt * 1.2))
			spd = speed * 5.0
			break
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var p := position + fwd * spd * dt
	# keep off the road, inside the field and off walls
	if not world.snail_ok(p.x, p.z):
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
