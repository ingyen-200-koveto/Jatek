class_name FpCarry
extends Node3D
## The golden snail in our bare right hand, as we see it: picked up with two fingers like any other,
## held up to the eyes for a moment, then carried low on the palm, where it looks about while we walk.
## The tool goes under the arm meanwhile. Owned by FpView, which runs it every frame.

const REACH := 0.20                    # how long the moves take (s)
const LIFT := 0.46
const SHOW := 2.3                      # held up to be looked at
const LOWER := 0.75
const DOWN := 0.26
const BACK := 0.30
const AT := Vector3(0.150, -0.176, -0.375)     # the palm while we walk (camera space)
const WIDE := 0.094                    # the shell in the palm is this wide, however big it is

var v: FpView
var act := ""                          # reach, lift, carry, down, back, or nothing
var snail: Node3D
var _t := 0.0
var _age := 0.0                        # since we have it
var _from := Transform3D()
var _aim := Vector3.ZERO
var _got := false
var _mm := 45.0
var _s0 := 1.0
var _was := Transform3D()              # where it sat in the grass
var _light: OmniLight3D
var _sparks: Node3D

func busy() -> bool:
	return act != ""

func has() -> bool:
	return snail != null

## What we reach for, or where we put it down (world).
func aim() -> Vector3:
	return _aim

## 0..1: how far the tool has to be out of the way.
func aside() -> float:
	match act:
		"":
			return 0.0
		"reach":
			return smoothstep(0.0, 0.14, _t)
		"back":
			return 1.0 - smoothstep(BACK * 0.4, BACK, _t)
	return 1.0

func _begin(what: String) -> void:
	act = what
	_t = 0.0
	_from = v.hand.transform if v.hand.visible else v._hip()

func stop() -> void:
	act = ""
	_drop()
	if v.tool == null and v._act == "":
		v.hand.visible = false

func _drop() -> void:
	_got = false
	for n: Node in [snail, _light, _sparks]:
		if n:
			n.queue_free()
	snail = null
	_light = null
	_sparks = null

## Out for it, before the host has said whether it is ours.
func reach(at: Vector3) -> void:
	_drop()
	_aim = at
	_begin("reach")

## It is: from the grass, or out of a friend's hand.
func take(d: Dictionary, from_hand := Vector3.INF) -> void:
	_drop()
	_mm = float(d.get("mm", 45.0))
	_age = 0.0
	snail = Snail.make_model(_mm, Snail.Species.GOLDEN, float(d.get("seed", 0.0)), true)
	snail.top_level = true
	add_child(snail)
	Gear.no_shadows(snail, 1)
	var at: Vector3 = d.get("pos", v.player.global_position)
	if from_hand != Vector3.INF:
		at = from_hand
	_was = Transform3D(Basis(Vector3.UP, float(d.get("yaw", 0.0))).scaled(Vector3.ONE * _mm / 1000.0 * Snail.VIS_K), at)
	snail.global_transform = _was
	_aim = at
	if act != "reach" or _t > 0.6:
		_begin("reach")
	_got = true

## Down with it onto that spot (world). It leaves the hand after DOWN seconds.
func put(at: Vector3) -> void:
	if snail:
		_aim = at
		_begin("down")

## The hand comes back empty: it was not ours to take.
func give_up() -> void:
	if act == "reach" and not _got:
		_begin("back")

## It is not ours any more.
func let_go() -> void:
	_drop()
	if act != "":
		_begin("back")

## Where it is, for its light and its chime (world).
func where() -> Vector3:
	return snail.global_position if snail else v.cam.global_transform * AT

func _low(off: Vector3) -> Transform3D:
	var p := v.player
	var s := p._bob
	var m := p.moving * (1.5 if p.sprinting else 1.0)
	var at := AT + off * 0.6 + Vector3(-cos(s) * 0.004, -absf(sin(s)) * 0.009, -sin(s) * 0.008) * m + Vector3(0, sin(_age * 1.3) * 0.002, 0)
	var b := Basis(Vector3.UP, 0.40) * Basis(Vector3.RIGHT, 0.40) * Basis(Vector3.BACK, PI - 0.10)
	b = b.scaled(Vector3.ONE * FpView.PALM_K)
	return Transform3D(b, at - b * Vector3(-0.002, -0.014, -0.072))

func update(dt: float, off: Vector3) -> void:
	if act == "":
		return
	_t += dt
	_age += dt
	var hand := v.hand
	var x := hand.transform
	match act:
		"reach":
			var to := FpView._arm_to(v._sight(_aim, 0.66), 0.10)
			x = _from.interpolate_with(to, FpView._ease(_t / REACH))
			hand.pose("reach" if _t < REACH * 0.6 else "pinch")
			if _got and _t >= REACH:
				_close()
				hand.transform = x
				_begin("lift")
			elif not _got and _t > 0.7:
				_begin("back")
		"lift":
			var k := FpView._ease(_t / LIFT)
			x = _from.interpolate_with(v._palm_up(_age), k)
			hand.pose("palm", false, "pinch", 1.0 - k)
			if _t >= LIFT + SHOW:
				_begin("carry")
		"carry":
			x = _low(off)
			if _t < LOWER:
				x = _from.interpolate_with(x, FpView._ease(_t / LOWER))
			hand.pose("palm")
		"down":
			var k := FpView._ease(_t / DOWN)
			var ground := v._sight(_aim + Vector3(0, 0.05, 0), 0.66)
			x = _from.interpolate_with(FpView._hand_at(Vector3(-0.22, -0.30, -0.93), Vector3(0.35, -0.80, 0.30), ground, FpView.SNAIL_AT), k)
			hand.pose("palm")
		"back":
			x = _from.interpolate_with(v._hip(), FpView._ease(_t / BACK))
			hand.pose("rest")
			if _t >= BACK:
				stop()
				return
	hand.visible = true
	hand.transform = x
	hand.aim(v.cam.global_transform * FpView._elbow_at(x.origin))
	_place(dt)

func _close() -> void:
	if snail == null:
		return
	Gear.no_shadows(snail, FpView.HELD_LAYER)
	Game.play("pick", -3.0, 0.9)
	var inv := v.cam.global_transform.affine_inverse()
	var far := maxf(0.3, (inv * _was.origin).length())
	_s0 = v._sight(_was.origin, 0.66).length() / far * Snail.VIS_K
	# its own light on the palm: the one that falls on the grass would bleach it from this near
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.72, 0.34)
	_light.light_energy = 0.0
	_light.omni_range = 0.55
	_light.omni_attenuation = 1.0
	_light.light_specular = 0.7
	_light.light_cull_mask = FpView.LAYER | FpView.HELD_LAYER | 1 << 0 | CharRig.NEAR_LAYER
	_light.light_volumetric_fog_energy = 0.0
	v.add_child(_light)
	_sparks = FestNight.sparks(16, 0.035, 0.125, 2.2, 0.15)
	v.add_child(_sparks)

func _place(dt: float) -> void:
	if snail == null:
		return
	var body := snail.get_node("Body") as GeometryInstance3D
	if act == "reach":
		snail.global_transform = _was
		body.set_instance_shader_parameter("retract", clampf(_t / REACH, 0.0, 1.0))
		return
	# startled at first; then it comes out and has a look at who is carrying it, and where to
	var r := 1.0 - smoothstep(1.0, 3.2, _age)
	body.set_instance_shader_parameter("retract", r)
	body.set_instance_shader_parameter("crawl", (1.0 - r) * 0.7)
	var gx := v.cam.global_transform
	var k := FpView._ease(_t / LIFT) if act == "lift" else 1.0
	var low := FpView._ease(_t / LOWER) if act == "carry" else (0.0 if act == "lift" else 1.0)
	var look := Basis(Vector3.RIGHT, lerpf(0.85, 0.50, low) + sin(_age * 0.45) * 0.08) * Basis(Vector3.UP, PI * 0.5 + sin(_age * 0.42) * 0.45)
	var was := (gx.affine_inverse().basis * _was.basis).orthonormalized()
	var b := Basis(was.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), k))
	var zoom := lerpf(_s0, minf(FpView.PALM_ZOOM, WIDE / (_mm / 1000.0)), k * k)
	var at := v.hand.transform * FpView.PINCH_AT.lerp(FpView.SNAIL_AT, k) + Vector3(0, 0.012 * k, 0)
	snail.global_transform = gx * Transform3D(b.scaled(Vector3.ONE * _mm / 1000.0 * zoom), at)
	if _light:
		_light.position = at + Vector3(-0.01, 0.115, 0.055)
		_light.light_energy = move_toward(_light.light_energy, 0.055 * (0.88 + 0.12 * sin(_age * 1.7)), dt * 0.1)
	if _sparks:
		_sparks.position = at + Vector3(0, 0.02, 0)
