class_name Maps
## The places a night can be spent, and the team's base. Each place is a World with its own layout.

const LIST := ["szel", "erdo", "mocsar", "pince"]
## What it costs to open a place up for the team (-1: it has to be found).
const COST := {"szel": 0, "erdo": 6000, "mocsar": 14000, "pince": -1}
const ICON := {"szel": "moon", "erdo": "tree", "mocsar": "rain", "pince": "lamp", "bazis": "people"}

static func make(id: String) -> World:
	var w: World
	match id:
		"erdo":
			w = WorldForest.new()
		"mocsar":
			w = WorldSwamp.new()
		"pince":
			w = WorldCellar.new()
		"bazis":
			w = WorldBase.new()
		"volgy":
			w = WorldValley.new()
		_:
			w = World.new()
			id = "szel"
	w.map_id = id
	return w

static func title(id: String) -> String:
	return Game.t("map_" + id)

static func desc(id: String) -> String:
	return Game.t("map_" + id + "_d")

static func unlocked(id: String) -> bool:
	return Game.maps.has(id)
