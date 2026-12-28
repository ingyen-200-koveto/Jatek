class_name Village
## What the team does it all for. Grandpa left them a debt, a dark town and a last wish: one more
## Snail Festival. Here is what the bank wants and when, what can be mended in Snail Hollow and what
## that is good for, what can be had for one night, what the rare snails at home are good for, and the
## pages missing from the notebook. The state itself is Game's: it is saved, and sent with the rest.

## The bank's instalments, one after the other; its man comes after every third night of the season.
const DEBT := [3000, 4500, 6500, 9000, 12000, 16000, 21000, 27000, 34000, 42000]
const EVERY := 3
const FEE := 600                   # for coming out with the lorry to take something away
const LATE := 300                  # and for every night it is late

## What can be mended in the town.
const REPAIRS := [
	{"id": "lampak", "cost": 4000, "icon": "streetlamp"},    # street lamps: the deer keeps out of the light, snails come to it
	{"id": "ora", "cost": 9000, "icon": "churchbell"},       # the church clock: the bell tells the time, and gives half a minute
	{"id": "malom", "cost": 15000, "icon": "mill"},          # the mill: its bran on the fields makes the snails fat
	{"id": "bolt", "cost": 20000, "icon": "shop"},           # the store: help for one night
	{"id": "viztorony", "cost": 28000, "icon": "watertower"},# the water tower: on dry nights the sprinklers run
	{"id": "radio", "cost": 36000, "icon": "radio"},         # the radio station: it reads out the price of snails
	{"id": "szinpad", "cost": 50000, "icon": "stage"},       # the stage: without it there is no festival
]
const FAT_K := 1.05                # how much bigger the snails grow on the mill's bran (a sixth heavier)
const WATER_MIN := 0.5             # it is never drier than this under the sprinklers
const RADIO_K := 1.08              # what the radio does for the price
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
	d.paid = clampi(int(Game._nr(v, "paid", 0)), 0, DEBT.size())
	d.due = str(v.get("due", false)) == "true" and int(d.paid) < DEBT.size()
	d.extra = maxi(0, int(Game._nr(v, "extra", 0)))
	d.next = int(Game._nr(v, "next", EVERY))
	var s := str(v.get("seized", ""))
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
	if not KIT.has(id) or Game.kit.has(id):
		return -1
	if id == "paprikas":
		return 0 if Game.paprika > 0 else -1       # cooked at home from what the greenhouse gave
	return int(KIT[id]) if has("bolt") else -1

const TEA_K := 1.1                 # how much faster everybody walks on hot tea
const STEW_K := 1.25               # and how much more they can carry on a kettle of paprika potatoes

# --- the snails at home -------------------------------------------------------------------------------
## Every kind that lives in our tanks is good for something out there, for as long as one of them does:
## the white one makes the lamp reach farther, the left-handed one brings luck with rare ones, the pond
## snail teaches us to walk in mud, the ramshorn blows when the deer is behind us, the glass snail makes
## us quieter, the golden one drives up the price, the candy-striped one gives us a sugar rush, and for the
## star-spangled one the neighbors are proud of us.
static func perk(sp: int) -> bool:
	for e in Game.collection:
		if int(e[0]) == sp:
			return true
	return false

const LAMP_K := 1.25               # albino: how much farther the lamp reaches
const LUCK_K := 2.0                # left-handed: how much likelier a rare one is
const MUD_K := 0.45                # pond snail: how much of what the mud takes away we keep after all
const QUIET_K := 0.35              # glass snail: from how much nearer the others hear us
const GOLD_K := 1.10               # golden: what the buyer pays
const SUGAR_K := 1.07              # candy-striped: how much faster everybody walks
const PROUD_K := 1.5               # star-spangled: what the neighbors pay for an errand

# --- the torn pages and the festival -----------------------------------------------------------------
## Grandpa tore these out of the notebook, because he was ashamed of how the debt came about, and hid each
## where that part of the story happened: by the sweep well, in the ruin, in the hide in the marsh, up on
## the lookout and in the cellar. They can be found in any order.
const PAGES := ["kut", "rom", "les", "kilato", "pince"]
## What Earl offers for the golden snail.
const OFFER := 500000

## Is it the night of the festival? The last page of the notebook, everything mended, the debt settled, the
## whole story known. Once it has been held it comes round again with every new season; once the snail was
## sold, when the village has been mended again.
static func fest_ready() -> bool:
	if int(Game.story.ch) < Game.CHAPTERS.size() - 1 or Game.village.size() < REPAIRS.size() or not debt_settled() or Game.pages.size() < PAGES.size():
		return false
	return String(Game.fest.last) != "stage"

## A new season: the golden snail of the last festival is on its way again. There is only the one.
static func gold_sets_off() -> bool:
	if String(Game.fest.last) != "stage":
		return false
	Game.fest.last = ""
	Game.collection = Game.collection.filter(func(e: Array) -> bool: return int(e[0]) != Snail.Species.GOLDEN)
	return true

static func read_fest(v: Variant) -> Dictionary:
	var f := {"held": 0, "sold": 0, "last": ""}
	if typeof(v) == TYPE_DICTIONARY:
		f.held = maxi(0, int(Game._nr(v, "held", 0)))
		f.sold = maxi(0, int(Game._nr(v, "sold", 0)))
		var l := str(v.get("last", ""))
		f.last = l if l in ["stage", "sold"] else ""
	return f

static func read_kit(v: Variant) -> Array:
	var out: Array = []
	if typeof(v) == TYPE_ARRAY:
		for k in v:
			if KIT.has(str(k)) and not out.has(str(k)):
				out.append(str(k))
	return out
