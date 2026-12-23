class_name Pace
extends Node
## Keeps the picture moving evenly. It watches how long the graphics card works on a frame. When that is too
## long for a smooth picture, the land is drawn a little smaller and enlarged again (the writing on the
## screen stays sharp); when there is time to spare, it is drawn bigger again. If even the smallest is too
## much for the card, and nobody has set the graphics by hand, it takes the next simpler preset.

const SMOOTH := 72.0                # frames a second it takes a smaller picture for (fewer on a slower screen)
const LEAST := 0.62                 # never drawn smaller than this
const STEP := 0.05
const LOOK := 40                    # frames it looks at before it makes up its mind

var k := 1.0                        # how much of the size chosen in the settings is drawn now
var fake := Callable()              # test: how long a frame would take, instead of asking the card
var _ms := PackedFloat32Array()
var _calm := 2.0                    # seconds until it looks again
var _over := 0
var _under := 0
var _asked := false

func _process(dt: float) -> void:
	if not bool(Game.settings.auto_res) or (DisplayServer.get_name() == "headless" and not fake.is_valid()):
		if k < 1.0:
			_set_k(1.0)
		return
	var root := get_tree().root
	if not _asked:
		_asked = true
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	# not while something is being put together, nor behind another window
	if Game.build_tick.is_valid() or root.disable_3d or not (DisplayServer.window_is_focused() or fake.is_valid()):
		_rest(1.5)
		return
	_calm -= dt
	if _calm > 0.0:
		return
	_ms.append(float(fake.call()) if fake.is_valid() else RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	if _ms.size() < LOOK:
		return
	_ms.sort()
	var ms := _ms[LOOK / 2]
	_ms.clear()
	if ms > 0.0:
		_judge(ms)

func _judge(ms: float) -> void:
	var hz := DisplayServer.screen_get_refresh_rate() if not fake.is_valid() else 165.0
	if hz < 30.0:
		hz = 60.0
	if int(Game.settings.max_fps) > 0:
		hz = minf(hz, float(Game.settings.max_fps))
	var goal := 1000.0 / minf(hz, SMOOTH)
	_over = _over + 1 if ms > goal * 0.95 else 0
	_under = _under + 1 if ms < goal * 0.66 else 0
	var least := minf(1.0, LEAST / clampf(float(Game.settings.res_scale), 0.5, 1.0))
	if _over >= 2 and k > least + 0.001:
		_set_k(maxf(least, snappedf(k * sqrt(goal * 0.85 / ms) - STEP * 0.4, STEP)))
	elif _over >= 14 and not bool(Game.settings.by_hand):
		var i := Game.QUALITY.find(String(Game.settings.quality))
		if i > 0:
			Game.set_preset(Game.QUALITY[i - 1])
			Game.save_settings()
			k = 1.0
			Game.apply_graphics()
		_rest(3.0)
	elif _under >= 8 and k < 1.0:
		_set_k(minf(1.0, k + STEP))

func _set_k(x: float) -> void:
	k = x
	Game.apply_scale()
	_rest(1.0)

func _rest(s: float) -> void:
	_calm = s
	_ms.clear()
	_over = 0
	_under = 0
