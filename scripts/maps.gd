class_name Maps
## The places a night can be spent, and the team's base. Everything above the ground is one world, the
## valley of grandad's map; only the cellar under the ruin is a world of its own.

const VALLEY := "volgy"
static var apart := false            # test runs: the places as the separate worlds they once were (--old)

const LIST := ["szel", "to", "erdo", "mocsar", "pince"]
## What it costs to open a place up for the team (-1: it has to be found).
const COST := {"szel": 0, "to": 0, "erdo": 6000, "mocsar": 14000, "pince": -1}
const ICON := {"szel": "moon", "to": "water", "erdo": "tree", "mocsar": "reed", "pince": "lamp", "bazis": "people"}

## The world a place is in.
static func world_id(place: String) -> String:
	return place if apart or place == "pince" else VALLEY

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
	return COST.get(id, -1) == 0 or Game.maps.has(id)
