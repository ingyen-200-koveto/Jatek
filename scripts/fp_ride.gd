class_name FpRide
extends Node3D
## What we see of our own hands at the oars, at the handcar's beam or at a bicycle's bars: both closed round the wood,
## wherever it goes just now (rides.gd and bikes.gd say where). Owned by FpView, which runs it every frame.

var v: FpView
var job := ""                          # row, pump, sit, bike, or nothing
var _grips: Callable
var _hands: Array = [null, null]
var _k := 0.0

func begin(what: String, grips: Callable) -> void:
	job = what
	_grips = grips
	_k = 0.0

func stop() -> void:
	job = ""
	for h: FpHand in _hands:
		if h:
			h.visible = false

func refresh_look() -> void:
	for h: Node in _hands:
		if h:
			h.queue_free()
	_hands = [null, null]

## 0..1: how far the bucket and the tool have to be out of the way.
func both() -> float:
	return _k

func update(dt: float) -> void:
	_k = move_toward(_k, 1.0 if job != "" else 0.0, dt * 4.0)
	if job == "" or job == "sit" or not _grips.is_valid():
		for h: FpHand in _hands:
			if h:
				h.visible = false
		return
	var g: Array = _grips.call()           # for each hand: where, which way it goes out [, how, 0..1 whether it is there yet]
	var x: Transform3D = v.player.rig.global_transform.orthonormalized()
	for i in 2:
		var h: FpHand = _hands[i]
		if h == null:
			h = FpHand.make(i == 0, v._look())
			h.size = FpView.HAND_K
			h.top_level = true
			add_child(h)
			h.pose("wood", true)
			Gear.no_shadows(h, FpView.LAYER)
			_hands[i] = h
		var o := float(ArmRig.OUT[i])
		var elbow := x * Vector3(o * 0.33, 0.52, 0.06)
		var q: Array = g[i]
		var how: String = q[2] if q.size() > 2 else "wood"
		var k: float = q[3] if q.size() > 3 else 1.0
		h.pose(how)
		h.hold(q[0], q[1], elbow, how)
		if k < 1.0:
			# it comes up from below, or goes back down there
			h.global_position += v.global_basis.orthonormalized() * Vector3(o * 0.06, -0.46, 0.16) * (1.0 - k)
		h.visible = v.visible and k > 0.01
