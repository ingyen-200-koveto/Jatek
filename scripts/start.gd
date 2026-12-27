extends Node
## The very first scene. The studio card is up at once, and moves: behind it everything the game needs at home is
## read from the disk (Ahead), and then the game is put together in small steps (Game.breathe).
##
## If the last start never got as far as the menu, this one goes the plain way (Game.plain): the card, and then
## everything in one go, with nothing prepared beside it.

const MAIN := "res://scenes/main.tscn"
## The biggest scenes: each is one long step, so they are read before there is a card to stand still.
const FIRST := ["res://assets/characters/csigasz.glb", "res://assets/characters/hands_light.glb", "res://assets/nature/nature.glb"]

var _ahead: Ahead
var _first: Array = []
var _frames := 0

func _ready() -> void:
	if not Game.real_start:
		get_tree().change_scene_to_file.call_deferred(MAIN)      # test runs go straight there
		return
	Game.trace("start")
	if not Game.plain:
		for f: String in FIRST:
			_first.append(load(f))
			Game.guard.beat()
		Game.trace("the big scenes")
		_ahead = Ahead.new(Maps.VALLEY, [MAIN])
	get_tree().root.disable_3d = true                            # nothing to be seen of it behind the card
	Splash.card = Splash.new()
	get_tree().root.add_child.call_deferred(Splash.card)         # it stays while the scenes change

func _process(_dt: float) -> void:
	_frames += 1
	if not Game.real_start or _frames < 3:
		return
	if _ahead:
		Splash.card.share = 0.32 * _ahead.share()
		if not _ahead.here() or not Game.read_sounds(14):
			return
		Game.trace("read from the disk")
		_ahead.held.append_array(_first)
		Splash.card.ahead = _ahead
	set_process(false)
	get_tree().change_scene_to_packed(load(MAIN))
