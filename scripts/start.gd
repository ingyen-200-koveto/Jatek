extends Node
## The very first scene. The studio card is up at once, and moves: behind it everything the game needs at home is
## read from the disk on other threads (Ahead), and then the game is put together in small steps (Game.breathe).

const MAIN := "res://scenes/main.tscn"
## The few scenes that another thread reads ten times slower than this one: they come first, before the card is up.
const FIRST := ["res://assets/characters/csigasz.glb", "res://assets/characters/hands_light.glb", "res://assets/nature/nature.glb"]

var _ahead: Ahead
var _first: Array = []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or not (args.is_empty() or args.has("--splash")):
		get_tree().change_scene_to_file.call_deferred(MAIN)      # test runs go straight there
		return
	Game.trace("start")
	if not Game.safe_mode:
		for f: String in FIRST:
			_first.append(load(f))
	Game.trace("the big scenes")
	Splash.card = Splash.new()
	get_tree().root.add_child.call_deferred(Splash.card)         # it stays while the scenes change
	get_tree().root.disable_3d = true
	_ahead = Ahead.new(Maps.VALLEY, [MAIN])

func _process(_dt: float) -> void:
	if _ahead and _ahead.here():
		Game.trace("read from the disk")
		_ahead.held.append_array(_first)
		Splash.card.ahead = _ahead
		_ahead = null
		get_tree().change_scene_to_packed(load(MAIN))
