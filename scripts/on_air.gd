class_name OnAir
extends RefCounted
## What W-SLOW reads out in a night, and when. Every machine works it out from the night's own settings, so
## all of us hear the same at the same time: the price a little after we have set out and twice more later on,
## the weather some time before it is there, and a song in between.

const AHEAD := 24.0                      # so many seconds before it comes
const APART := 15.0                      # and no two of them closer together than this
var _plan: Array = []                    # [second, key of the words, is it the price]
var _price := ""

func _init(info: Dictionary, length: float, dry: bool) -> void:
	_price = Game.fmt_price(float(info.get("price", Game.BASE_PRICE)))
	var first := absi(int(info.get("seed", 0))) % 3
	_plan = [[8.0, "air_price_%d" % (first + 1), true]]
	var sky := String(info.get("sky", ""))
	var sky_at := float(info.get("sky_at", 0.0)) * length - AHEAD
	if sky != "":
		_put(maxf(sky_at, 8.0 + APART), "air_" + sky)
	if bool(info.get("shower", false)):
		_put(float(info.get("shower_at", 0.5)) * length - AHEAD, "air_shower")
	if dry and sky == "":
		_put(8.0 + APART * 1.2, "air_dry")
	for k: Array in [[0.52, 1], [0.84, 2]]:
		_put(float(k[0]) * length, "air_price_%d" % ((first + int(k[1])) % 3 + 1), true, false)
	# and in between a song, or what a listener has seen, as long as we have none of that kind at home
	var more := ["air_song"]
	for q: Array in [[Snail.Species.CANDY, "air_candy"], [Snail.Species.STAR, "air_star"]]:
		if not Village.perk(q[0]):
			more.append(q[1])
	_put(0.34 * length, more[absi(int(info.get("seed", 0))) / 3 % more.size()], false, false)
	_plan.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])

func _put(at: float, key: String, price := false, must := true) -> void:
	for q: Array in _plan:
		if absf(float(q[0]) - at) < APART:
			if not must:
				return
			at = float(q[0]) + APART
	_plan.append([at, key, price])

## What is to be read out now: [words, is it the price], or nothing.
func step(t: float) -> Array:
	if _plan.is_empty() or t < float(_plan[0][0]):
		return []
	var q: Array = _plan.pop_front()
	if t > float(q[0]) + APART:
		return []                        # (who joins later does not hear the old ones again)
	var words := Game.t(q[1])
	return [words % _price if q[2] else words, q[2]]
