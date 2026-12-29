class_name RemotePlayer
extends Node3D
## Another picker on the team, drawn from the updates their game sends: their character,
## name, headlamp, the team's container and picking tool (held by the character, see CharRig.equip).

var peer := 0
var rig: CharRig
var fill_k := 0.0
var _target := Vector3.ZERO
var _yaw := 0.0
var _target_yaw := 0.0
var _pitch := 0.0
var _anim := "idle"
var _have := false
var _last := 0.0
var _pace := 0.0                # how fast they are (m/s)
var lamp_on := false
var inspecting := false
var golden := false             # what they hold up is the golden snail
var crouching := false
var reading := false             # has grandpa's map open
var lost := false
var home := false                # walking about the base, where the gear hangs in the shed
var _jolt_t := -1.0
var jump := Jump.new()
var fixed := false               # two of them together: main.gd says where they stand
var fix := Transform3D()
var _speech: Speech

func setup(id: int, pname: String, look: Dictionary) -> void:
	peer = id
	rig = CharRig.new()
	add_child(rig)
	rig.build()
	rig.set_look(look)
	rig.set_name_tag(pname)
	refresh_gear()

## What they have answered to somebody (talk.gd), over their head.
func say(words: String) -> void:
	if _speech == null:
		_speech = Speech.on(rig)
		_speech.own_mouth = false
	_speech.say(words)

func mouth() -> float:
	return _speech.mouth() if _speech else 0.0

func set_look(pname: String, look: Dictionary) -> void:
	rig.set_look(look)
	rig.set_name_tag(pname)

## Gives this picker what the team has bought, in hand and to wear (at the base it is all hung up).
func refresh_gear() -> void:
	rig.equip(-1 if home else Gear.container_tier(), 0 if home else Gear.tool_tier())
	rig.wear({} if home else Game.gear_all())
	set_lost(lost)

## [position, yaw, pitch, anim, lamp, holding up a snail (2: the golden one), container fill, crouching, reading the map, and two numbers about a jump (jump.gd)]
func apply_state(s: Array) -> void:
	if s.size() < 8:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last > 0.02:
		var v := (_target as Vector3).distance_to(s[0]) / (now - _last)
		_pace = lerpf(_pace, minf(v, 6.0), 0.5) if now - _last < 0.5 else 0.0
	_target = s[0]
	_target_yaw = float(s[1])
	_pitch = float(s[2])
	var was := _anim
	_anim = String(s[3])
	var lamp_was := lamp_on
	lamp_on = bool(s[4])
	inspecting = int(s[5]) > 0
	golden = int(s[5]) == 2
	crouching = bool(s[7])
	reading = s.size() > 8 and bool(s[8])
	if s.size() > 10:
		jump.hear(float(s[9]), float(s[10]))
	var fill := clampf(float(s[6]), 0.0, 1.0)
	if absf(fill - fill_k) > 0.001:
		fill_k = fill
		rig.set_fill(fill)
	if lamp_on != lamp_was or not _have:
		var l := Game.beam()
		rig.set_lamp(lamp_on, l[0] * 0.8, l[1], l[2] * 0.85, false)
	if not _have:
		position = _target
		_yaw = _target_yaw
		rotation.y = _yaw
		rig.arms.reset()
		_have = true
	_last = now
	if _anim == "pick" and not fixed:
		if was != "pick":
			rig.arms.stoop.begin()
		else:
			rig.arms.stoop.hear()

## What the legs do under it when they bend down for something.
func _gait() -> String:
	if _anim != "pick":
		return _anim
	if crouching:
		return "crouch_walk" if _pace > 0.3 else "crouch"
	return "walk" if _pace > 0.4 else "idle"

func _process(dt: float) -> void:
	if not _have:
		return
	# (down into the cellar or up out of it: they are simply there)
	position = position.lerp(_target, minf(1.0, dt * 12.0)) if position.distance_squared_to(_target) < 400.0 else _target
	_yaw = lerp_angle(_yaw, _target_yaw, minf(1.0, dt * 12.0))
	rotation.y = _yaw
	if fixed:
		position = fix.origin
		rotation.y = fix.basis.get_euler().y
		_yaw = rotation.y
	if rig.fall.down():
		rig.fall.move(rig.fall.t + dt)
		if rig.fall.t >= Fall.LEN:
			rig.fall.stop()
	if _jolt_t >= 0.0:
		_jolt_t += dt
		var k := exp(-_jolt_t * 5.0)
		rig.position.y = 0.17 * sin(minf(_jolt_t * 9.0, PI))
		rig.rotation = Vector3(-0.16 * k, 0, 0.10 * k * sin(_jolt_t * 64.0))
		if _jolt_t >= 0.8:
			_jolt_t = -1.0
			rig.position.y = 0.0
			rig.rotation = Vector3.ZERO
	if fixed or rig.fall.down():
		jump.stop()
	jump.follow(dt)
	if not fixed:
		jump.dress(rig)
	if _anim != "" and _gait() != rig.gait() and not fixed:
		rig.play(_gait(), 0.2)
	# the beam follows where they look
	rig.lamp.rotation.x = -PI / 2 + 0.25 + clampf(_pitch, -1.2, 0.8) * 0.9
	if inspecting != rig.arms.showing or (inspecting and golden != rig.shows_gold):
		rig.show_snail(inspecting, golden)
	rig.read_map(reading)

## The deer took their container (or they got it back).
func set_lost(on: bool) -> void:
	lost = on
	rig.arms.gone = on
	_show_container()

var _aside := false              # it stands on the ground: they are up on a wall
func set_aside(on: bool) -> void:
	_aside = on
	_show_container()

## Not in their hand: the deer has it, or it hangs from the handcart they pull.
func _show_container() -> void:
	if rig.container:
		rig.container.visible = not lost and not _aside and not (rig.arms.hooked and rig.arms.cont != null)

## Where they look (for the deer: is it in their lamp?).
func look_dir() -> Vector3:
	return Vector3(-sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch))

## Which way they look, wherever something else has turned them (see `fixed`).
func look_yaw() -> float:
	return _target_yaw

func running() -> bool:
	return _anim == "run"

## Where the snail is that they hold up (world).
func snail_at() -> Vector3:
	var s := rig.arms.snail as Node3D
	return s.global_position if s and s.visible and rig.arms.showing else global_position + Vector3(0, 0.95, 0) + look_dir() * 0.3

## The boots go out from under them (see fall.gd).
func fall() -> void:
	rig.fall.begin(randi() % 2)

## They touched the electric fence: a hop and a good shake.
func jolt() -> void:
	_jolt_t = 0.0

## They have let the handcart's bar drop for a moment: the snail lies too far away.
func lets_go() -> bool:
	return rig.arms.stoop.lets_go()

## Waters the grass from the little green can.
func pour() -> void:
	rig.pour()

func is_down() -> bool:
	return rig.fall.down() and rig.fall.t < Fall.FREE

## The wagon behind them has moved: their hand goes along with its grip (null: they have let go of it).
func hold_cart(c: Cart) -> void:
	rig.arms.pull = c.grip if c and c.held else null
	rig.arms.stoop.cart = c
	rig.arms.stoop.pace = _pace
	if rig.arms.hooked != (c != null):
		rig.arms.hooked = c != null
		_show_container()
