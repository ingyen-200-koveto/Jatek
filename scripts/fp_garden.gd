class_name FpGarden
extends Node3D
## Our right hand putting down a head of lettuce, or tipping the watering can, as we see it. The tool
## goes under the arm meanwhile (see FpView.aside). Owned by FpView, which runs it every frame.

const LAY := 1.12                      # the whole of it (s)
const LAY_DOWN := 0.74                 # when the lettuce touches the ground
const POUR := 3.55
const POUR_FROM := 0.86                # when the water starts, and stops
const POUR_TO := 2.95
const CAN_K := 0.72                    # drawn as much smaller as the bucket in the other hand
const FIST := Vector3(0.285, -0.300, -0.400)    # the fist round its handle (camera space)
const TILT := 0.80                     # how far the can is tipped
const TURN := 0.50                     # its spout points across, to where we are looking
const GRIP := Vector3(0.0, -0.132, 0.166)       # where the hoop is held, behind the can (can space) ...
const GRIP_WAY := Vector3(0.0, -0.955, -0.297)  # ... and which way it runs there: down, to the little finger
const ROSE := Vector3(0.0, 0.0194, -0.3150)      # where the water comes out, can space
const ROSE_DIR := Vector3(0.0, 0.8, -0.6)

var v: FpView
var act := ""                          # lay, pour, or nothing
var spot := Vector3.ZERO               # where it goes (world)
var _t := 0.0
var _hand: FpHand                      # on the can's handle
var _can: Node3D
var _drops: CPUParticles3D
var _leaf: Node3D
var _told := false
var _n := 0

func busy() -> bool:
	return act != ""

## 0..1: we bend down with the lettuce.
func lays() -> float:
	return smoothstep(0.30, 0.46, _t) * (1.0 - smoothstep(LAY_DOWN - 0.02, LAY_DOWN + 0.12, _t)) if act == "lay" else 0.0

## 0..1: how far the tool has to be out of the way.
func aside() -> float:
	match act:
		"lay":
			return smoothstep(0.0, 0.16, _t) * (1.0 - smoothstep(LAY - 0.16, LAY, _t))
		"pour":
			return smoothstep(0.0, 0.2, _t) * (1.0 - smoothstep(POUR - 0.25, POUR, _t))
	return 0.0

func stop() -> void:
	act = ""
	if _leaf:
		_leaf.queue_free()
		_leaf = null
	if _can:
		_can.visible = false
	if _hand:
		_hand.visible = false
	if _drops:
		_drops.emitting = false

## Where the look meets the ground, not nearer than the toes and not farther than the arm.
func _ahead(near: float, far: float) -> Vector3:
	var p := v.player
	var fwd := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var d := far
	if p.pitch < -0.1:
		d = clampf((v.cam.global_position.y - p.global_position.y) / tan(-p.pitch), near, far)
	var at := p.global_position + fwd * d
	at.y = p.world.floor_y(at.x, at.z)
	return at

func start(what: String) -> void:
	stop()
	act = what
	_t = 0.0
	_told = false
	if what == "lay":
		spot = _ahead(0.75, 1.35)
		_n += 1
		_leaf = Gear.part(["salata_a", "salata_b", "salata_c"][_n % 3], Vector3.ZERO, Gear.GARDEN)
		_leaf.top_level = true
		add_child(_leaf)
		Gear.no_shadows(_leaf, FpView.LAYER)
		_leaf.visible = false
	else:
		spot = _ahead(0.9, 1.35)
		_need_can()

func _need_can() -> void:
	if _can:
		return
	_can = can_model()
	_can.top_level = true
	add_child(_can)
	_drops = _can.get_meta("drops")
	Gear.no_shadows(_can, FpView.LAYER)
	_can.visible = false

func refresh_look() -> void:
	if _hand:
		_hand.queue_free()
		_hand = null

func _need_hand() -> void:
	if _hand:
		return
	_hand = FpHand.make(false, v._look())
	_hand.size = FpView.HAND_K
	_hand.top_level = true
	add_child(_hand)
	_hand.pose("wood", true)
	Gear.no_shadows(_hand, FpView.LAYER)

func update(dt: float, off: Vector3) -> void:
	if act == "":
		return
	_t += dt
	if act == "lay":
		_lay()
	else:
		_pour(off)

# --- lettuce -----------------------------------------------------------------------------------------

func _lay() -> void:
	var hand := v.hand
	var ground := v._sight(spot + Vector3(0, 0.09, 0), 0.66)
	var far := (v.cam.global_transform.affine_inverse() * (spot + Vector3(0, 0.09, 0))).length()
	var small := clampf(ground.length() / maxf(far, 0.3), 0.3, 1.0)
	var up := FpView._hand_at(Vector3(-0.42, 0.18, -0.9), Vector3(0.12, -1.0, 0.1), Vector3(0.12, -0.215, -0.36), FpView.SNAIL_AT)
	var down := FpView._hand_at(Vector3(-0.30, -0.35, -0.9), Vector3(0.42, -0.75, 0.35), ground + Vector3(0.045, -0.012, 0.03), FpView.SNAIL_AT)
	var hip := v._hip()
	var x: Transform3D
	if _t < 0.40:
		x = hip.interpolate_with(up, FpView._ease((_t - 0.06) / 0.34))
	elif _t < LAY_DOWN:
		x = up.interpolate_with(down, FpView._ease((_t - 0.40) / (LAY_DOWN - 0.40)))
	else:
		x = down.interpolate_with(hip, FpView._ease((_t - LAY_DOWN - 0.06) / 0.28))
	hand.visible = true
	hand.transform = x
	hand.pose("palm" if _t < LAY_DOWN else "reach")
	hand.aim(v.cam.global_transform * FpView._elbow_at(x.origin))
	if _leaf:
		_leaf.visible = _t > 0.08
		if _t < LAY_DOWN:
			var k := FpView._ease((_t - 0.40) / (LAY_DOWN - 0.40))
			var s := lerpf(0.52, small, k)
			var at := v.cam.global_transform * (x * FpView.SNAIL_AT + Vector3(0.0, 0.004, 0.0))
			var b := Basis(Vector3.UP, v.player.yaw + 0.6) * Basis(Vector3.RIGHT, 0.24 * (1.0 - k))
			_leaf.global_transform = Transform3D(b.scaled(Vector3.ONE * s), at + Vector3(0, 0.006, 0) * s)
		else:
			# it lies there until the real one is put in its place
			_leaf.global_transform = Transform3D(Basis(Vector3.UP, v.player.yaw + 0.6), spot)
			if _t > LAY_DOWN + 0.16:
				_leaf.queue_free()
				_leaf = null
	if _t >= LAY_DOWN and not _told:
		_told = true
		v.player.said.emit("bait", spot)
	if _t >= LAY:
		act = ""
		hand.visible = false

# --- the can -----------------------------------------------------------------------------------------

func _pour(off: Vector3) -> void:
	_need_hand()
	var up := FpView._ease((_t - 0.10) / 0.38) * (1.0 - FpView._ease((_t - POUR + 0.42) / 0.36))
	var tip := FpView._ease((_t - 0.50) / 0.42) * (1.0 - FpView._ease((_t - POUR_TO) / 0.3))
	var p := v.player
	var yb := Basis(Vector3.UP, p.yaw)
	var eye := v.cam.global_position
	var sway := Vector3(0.022 * sin(_t * 3.4), 0.006 * sin(_t * 5.1), 0.02 * cos(_t * 2.7)) * tip
	var base := FIST + Vector3(0.05, -0.62, 0.08) * (1.0 - up) + Vector3(-0.015, 0.085, -0.02) * tip + sway
	var g := eye + yb * (Basis(Vector3.RIGHT, p.pitch * 0.55) * base + off)
	g.y = maxf(g.y, p.global_position.y + 0.14 * CAN_K)
	var b := yb * Basis(Vector3.UP, TURN + 0.12 * sin(_t * 1.9) * tip) * Basis(Vector3.RIGHT, -TILT * tip + 0.03 * sin(_t * 4.0) * tip)
	_can.visible = up > 0.01
	_hand.visible = up > 0.01
	_can.global_transform = Transform3D(b.scaled(Vector3.ONE * CAN_K), g - b * GRIP * CAN_K)
	# the arm comes from behind the can; the elbow goes up as it is tipped
	var elbow := FpView.ELBOW_R + Vector3(0.10, 0.26, 0.02) * tip
	_hand.hold(g, b * GRIP_WAY, eye + yb * (Basis(Vector3.RIGHT, p.pitch * 0.35) * elbow + off * 0.5), "wood")
	_drops.emitting = _t > POUR_FROM and _t < POUR_TO
	if _t >= POUR_FROM and not _told:
		_told = true
		Game.play("watering", -7.0)
		p.said.emit("water", spot)
	if _t >= POUR:
		stop()

# --- the model, for our friends too ----------------------------------------------------------------------

## The little green can, its handle's top at the origin, the spout towards -z. Meta "drops": its water.
static func can_model() -> Node3D:
	var n := Node3D.new()
	n.add_child(Gear.part("locsolo", Vector3.ZERO, Gear.KIS))
	var d := CPUParticles3D.new()
	d.position = ROSE
	d.emitting = false
	d.amount = 240
	d.lifetime = 0.62
	d.local_coords = false
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	d.emission_sphere_radius = 0.024
	d.direction = ROSE_DIR
	d.spread = 11.0
	d.initial_velocity_min = 1.5
	d.initial_velocity_max = 2.2
	d.gravity = Vector3(0, -9.8, 0)
	d.particle_flag_align_y = true
	d.scale_amount_min = 0.6
	d.scale_amount_max = 1.25
	var m := CylinderMesh.new()
	m.top_radius = 0.0008
	m.bottom_radius = 0.0022
	m.height = 0.034
	m.radial_segments = 4
	m.rings = 1
	var w := StandardMaterial3D.new()
	w.albedo_color = Color(0.82, 0.91, 1.0, 0.72)
	w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	w.roughness = 0.08
	w.metallic_specular = 0.9
	w.emission_enabled = true
	w.emission = Color(0.55, 0.68, 0.85)
	w.emission_energy_multiplier = 0.10
	m.material = w
	d.mesh = m
	d.visibility_aabb = AABB(Vector3(-1.5, -2.0, -2.0), Vector3(3, 3, 3))
	n.add_child(d)
	n.set_meta("drops", d)
	return n
