class_name Maps
## The places a night can be spent, and the team's base. It is all one world, the valley of grandad's map,
## with the cellar under the ruin once it has been opened up.

const VALLEY := "volgy"
static var apart := false            # test runs: the places as the separate worlds they once were (--old)

const LIST := ["szel", "to", "erdo", "mocsar", "pince"]
## What it costs to open a place up for the team, and which one has to be open before that.
const COST := {"szel": 0, "to": 0, "erdo": 8000, "mocsar": 18000, "pince": 30000}
const AFTER := {"pince": "erdo"}
const ICON := {"szel": "moon", "to": "water", "erdo": "tree", "mocsar": "reed", "pince": "lamp", "bazis": "people"}

## The world a place is in.
static func world_id(place: String) -> String:
	return place if apart else VALLEY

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

## Can it be opened up now? (The way down to the cellar is in the old wood.)
static func on_offer(id: String) -> bool:
	return not unlocked(id) and COST.has(id) and (not AFTER.has(id) or unlocked(AFTER[id]))
