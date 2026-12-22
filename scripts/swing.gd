class_name Swing
extends RefCounted
## A thing hanging from a hand: a weight on a string in world space. It lags behind when the hand
## sets off, swings on when it stops and rocks along with the steps.

var damp := 1.9                        # how soon it comes to rest (1/s)
var limit := 0.62                      # how far it may swing (rad)
var _bob := Vector3.INF
var _v := Vector3.ZERO
var _at := Vector3.INF

func reset() -> void:
	_bob = Vector3.INF

func resting() -> bool:
	return _bob == Vector3.INF

## A knock from the side (m/s).
func push(v: Vector3) -> void:
	_v += v

## Moves on by dt with the hand at g and the thing hang long; returns the way it hangs (down when
## at rest). Near floor_y it stands on the ground instead of swinging.
func step(g: Vector3, hang: float, dt: float, floor_y := -INF) -> Vector3:
	var l := maxf(0.05, hang * 0.86)       # most of the weight is low in it
	if _bob == Vector3.INF or _bob.distance_to(g) > 2.0 or dt <= 0.0:
		_bob = g + Vector3.DOWN * l
		_v = Vector3.ZERO
		_at = g
	var gv := (g - _at) / maxf(dt, 0.0001)
	var left := minf(dt, 0.1)
	var steps := maxi(1, int(ceil(left / 0.011)))
	var h := left / steps
	var at := _at
	for n in steps:
		at += gv * h
		_v += Vector3.DOWN * 9.8 * h
		_v = gv + (_v - gv) * exp(-damp * h)
		_bob += _v * h
		var d := (_bob - at).normalized()
		var a := d.angle_to(Vector3.DOWN)
		if a > limit:
			d = Vector3.DOWN.slerp(d, limit / a)
		_bob = at + d * l
		# only the speed along the arc is left
		var r := _v - gv
		r -= d * r.dot(d)
		if a > limit:
			r *= 0.6
		_v = gv + r
	_at = g
	var dir := (_bob - g).normalized()
	if g.y - hang * dir.dot(Vector3.DOWN) < floor_y + 0.004:
		_v = gv
		dir = dir.slerp(Vector3.DOWN, 1.0 - exp(-14.0 * dt))
		_bob = g + dir * l
	return dir
