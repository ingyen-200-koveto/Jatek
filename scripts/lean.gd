class_name Lean
extends RefCounted
## Nobody picks a snail off the ground standing as straight as a post: the knees give, the back bends, the face comes
## down nearer to it, and goes up again with what the hand has found. This is how our own eyes go along with our hands
## (what it looks like to everybody else is Stoop's business). FpView says how far they have to go; the spot of ground
## in the middle of the view stays there, so nobody loses aim over it.

const STIFF := 14.0                    # how quickly the body follows the hand (1/s)
const CALM := 0.45                     # so much of it is left with the bobbing of the head turned off
const FAR := 4.0                       # what we look at is no farther off than this (m)

var at := Vector4.ZERO                 # now: to the right, down, ahead (m), the head's tilt to the left (radians)
var _v := Vector4.ZERO

func reset() -> void:
	at = Vector4.ZERO
	_v = Vector4.ZERO

## Moves on towards `want` like something heavy that never swings past it.
func step(dt: float, want: Vector4) -> void:
	var d := at - want
	var c := _v + d * STIFF
	var e := exp(-STIFF * dt)
	at = want + (d + c * dt) * e
	_v = (_v - c * STIFF * dt) * e
	if want == Vector4.ZERO and at.length_squared() < 1e-9 and _v.length_squared() < 1e-7:
		reset()

## How deep we are in it: 0 straight .. 1 the knees well bent.
func deep() -> float:
	return clampf(at.y / 0.30, 0.0, 1.0)

## Takes the eyes there. `cam` is where it would be otherwise, looking up or down by `pitch`; `ground` is how high the
## ground is in its space; `room` tells how far ahead there is room for the head.
func take(cam: Camera3D, pitch: float, ground: float, room: Callable) -> void:
	if at == Vector4.ZERO:
		return
	var o := cam.position
	var down := -sin(pitch)
	var far := FAR if down < 0.05 else minf(FAR, (o.y - ground) / down)
	var spot := o + Vector3(0.0, -down, -cos(pitch)) * far
	var way := Vector3(at.x, -at.y, -at.z)
	way *= float(room.call(way))
	cam.position = o + way
	var to := spot - cam.position
	var ahead := maxf(0.12, -to.z)
	cam.rotation.x += clampf(atan2(to.y, ahead), -1.45, 1.35) - pitch
	cam.rotation.y += atan2(-to.x, ahead)
	cam.rotation.z += at.w
