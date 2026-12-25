class_name Pair
extends RefCounted
## Two pickers doing something together, timed the same way on every machine: one takes the bucket out of the
## other's hand, or it goes back. (The leg up and the climb over the wall are in climb.gd.)

# --- the bucket: out for it, a tug, and home with it ------------------------------------------------
const REACH := 0.30
const TUG := 0.18
const HOME := 0.46
const TAKE := REACH + TUG + HOME

const TOP := 1.50                      # how high the tops of the walls are that one can be helped up

static func ease_(k: float) -> float:
	return smoothstep(0.0, 1.0, k)

## Hands and feet belong to the animation again.
static func clear(r: CharRig) -> void:
	r.arms.task = [null, null]
	r.arms.step = [null, null]
	r.arms.bow = 0.0
