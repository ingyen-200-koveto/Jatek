class_name Village
## What the team does it all for. Grandad left them a debt, a dark village and a last wish: one more
## Snail Festival. Here is what the bailiff wants and when, what can be mended in Csigaháza and what
## that is good for, what can be had for one night, what the rare snails at home are good for, and the
## pages missing from the notebook. The state itself is Game's: it is saved, and sent with the rest.

## The bailiff's instalments, one after the other; he comes after every third night of the season.
const DEBT := [3000, 4500, 6500, 9000, 12000, 16000, 21000]
const EVERY := 3
const FEE := 600                   # for coming out with the lorry to take something away
const LATE := 300                  # and for every night it is late

## What can be mended in the village.
const REPAIRS := [
	{"id": "lampak", "cost": 4000, "icon": "lamp"},          # street lamps: the deer keeps out of the light, snails come to it
	{"id": "ora", "cost": 9000, "icon": "moon"},             # the church clock: the bell tells the time, and gives half a minute
	{"id": "bolt", "cost": 16000, "icon": "bucket"},         # the shop: help for one night
	{"id": "szinpad", "cost": 30000, "icon": "trophy"},      # the stage: without it there is no festival
]
const BELL_SECS := 30.0            # how much later the bell-ringer rings midnight, for our sake

## Help for one night: the shop sells the first three, the last is cooked at home.
const KIT := {"tea": 700, "kolomp": 500, "talp": 900, "paprikas": 0}

static func repair(id: String) -> Dictionary:
	for r in REPAIRS:
		if r.id == id:
			return r
	return {}

static func has(id: String) -> bool:
	return Game.village.has(id)

## What a repair costs now: -1 done already, -2 something else has to come first.
static func repair_cost(id: String) -> int:
	var r := repair(id)
	if r.is_empty() or has(id):
		return -1
	if id == "szinpad" and Game.village.size() < REPAIRS.size() - 1:
		return -2
	return int(r.cost)

# --- the debt --------------------------------------------------------------------------------------

static func debt_settled() -> bool:
	return int(Game.debt.paid) >= DEBT.size()

## What is to be paid now, with what has been added for being late.
static func instalment() -> int:
	return 0 if debt_settled() else int(DEBT[int(Game.debt.paid)]) + int(Game.debt.extra)

static func debt_left() -> int:
	var n := int(Game.debt.extra)
	for i in range(int(Game.debt.paid), DEBT.size()):
		n += int(DEBT[i])
	return n

## Nights still to go before he comes (0: he is here).
static func nights_left() -> int:
	return 0 if bool(Game.debt.due) else maxi(1, int(Game.debt.next) - int(Game.story.nights))

## The dearest thing he could carry off, "" if there is nothing worth taking.
static func dearest() -> String:
	var best := ""
	var best_v := 0
	for u in Game.UPGRADES:
		var v := 0
		for i in int(Game.lv[u.id]):
			v += int(u.cost[i])
		if v > best_v:
			best_v = v
			best = u.id
	return best

## After a night (host): is it time for him?
static func after_night() -> void:
	if not debt_settled() and not bool(Game.debt.due) and int(Game.story.nights) >= int(Game.debt.next):
		Game.debt.due = true

## Setting out for a night (host) without having paid: he takes something away, once, and it costs a
## little more every night. Returns what he took.
static func before_night() -> String:
	if not bool(Game.debt.due) or debt_settled():
		return ""
	if String(Game.debt.seized) != "":
		Game.debt.extra = int(Game.debt.extra) + LATE
		return ""
	var what := dearest()
	Game.debt.seized = what
	Game.debt.extra = int(Game.debt.extra) + (FEE if what != "" else LATE)
	return what

static func pay() -> bool:
	var c := instalment()
	if not bool(Game.debt.due) or c <= 0 or Game.money < c:
		return false
	Game.money -= c
	Game.debt.paid = int(Game.debt.paid) + 1
	Game.debt.due = false
	Game.debt.seized = ""
	Game.debt.extra = 0
	Game.debt.next = int(Game.story.nights) + EVERY
	return true

static func fresh_debt() -> Dictionary:
	return {"paid": 0, "due": false, "seized": "", "extra": 0, "next": EVERY}

static func read_debt(v: Variant) -> Dictionary:
	var d := fresh_debt()
	if typeof(v) != TYPE_DICTIONARY:
		# a save from before there was a bailiff: he starts coming from now on
		d.next = int(Game.story.nights) + EVERY
		return d
	d.paid = clampi(int(v.get("paid", 0)), 0, DEBT.size())
	d.due = bool(v.get("due", false)) and int(d.paid) < DEBT.size()
	d.extra = maxi(0, int(v.get("extra", 0)))
	d.next = int(v.get("next", EVERY))
	var s := String(v.get("seized", ""))
	d.seized = s if bool(d.due) and Game.lv.has(s) else ""
	return d

## What the thing is called that he has, or would take.
static func thing(id: String) -> String:
	match id:
		"":
			return ""
		"bucket":
			return Game.t("ct_" + String(Gear.CONTAINERS[int(Game.lv.bucket)].id))
		"tool":
			return Game.t("tt_" + String(Gear.TOOLS[int(Game.lv.tool)].id))
	return Game.t("up_" + id)

# --- one night's help -------------------------------------------------------------------------------

static func kit_cost(id: String) -> int:
	if not KIT.has(id) or id == "paprikas" or Game.kit.has(id) or not has("bolt"):
		return -1
	return int(KIT[id])

static func read_kit(v: Variant) -> Array:
	var out: Array = []
	if typeof(v) == TYPE_ARRAY:
		for k in v:
			if KIT.has(String(k)) and not out.has(String(k)):
				out.append(String(k))
	return out
