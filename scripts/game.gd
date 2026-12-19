extends Node
## Global state: progress, settings, save files, translations, input map and sounds.

signal money_changed(value: int)
signal settings_changed
signal earned(value: int, kind: String)
signal xp_changed
signal level_up(level: int)

const SAVE_PATH := "user://save.json"
const SETTINGS_PATH := "user://settings.json"

const CAP := [1, 3, 5, 8, 12]
const SPEED := [4.2, 5.0, 5.9, 7.0]
const REACH := [3.0, 3.6, 4.3, 5.2]
const STRIP := [0.7, 0.5, 0.36, 0.24]
const MULT := [1.0, 1.5, 2.0]
const LAMP := [0, 20, 40]
const BASE_VALUE := 100
const DAY_LEN := 120.0
const MAX_FREE_TREES := 60
const LEVEL_BONUS := 0.03          # +3% on every forint per level above 1
const XP_PER_TREE := 6
const XP_PER_GOAL := 40
const MUSIC := {"menu": "res://assets/music/menu.ogg", "play": "res://assets/music/play.ogg", "shop": "res://assets/music/shop.ogg"}
const MUSIC_BASE_DB := -4.0

const UPGRADES := [
	{"id": "cap", "cost": [800, 2500, 7000, 18000]},
	{"id": "boot", "cost": [600, 2000, 6000]},
	{"id": "glove", "cost": [500, 1800, 5000]},
	{"id": "chip", "cost": [3000, 12000]},
	{"id": "lamp", "cost": [1200, 5000]},
	{"id": "kid", "cost": [9000]},
]

# kind, colour, value, weight
const ORNAMENTS := [
	["ball_red", Color(0.84, 0.12, 0.18), 20, 30],
	["ball_gold", Color(0.95, 0.72, 0.25), 20, 20],
	["ball_blue", Color(0.2, 0.45, 0.9), 20, 15],
	["candy", Color(0.96, 0.96, 0.96), 30, 12],
	["wrapper", Color(0.75, 0.77, 0.8), 0, 10],
	["lights", Color(1.0, 0.82, 0.4), 50, 5],
	["tinsel", Color(0.88, 0.9, 0.95), 10, 8],
]

var money := 0
var day := 1
var total := 0
var xp := 0
var lv := {"cap": 0, "boot": 0, "glove": 0, "chip": 0, "lamp": 0, "kid": 0}
var settings := {"lang": "hu", "sens": 1.0, "volume": 0.8, "music": 0.7, "fullscreen": false}

var _sounds := {}
var _pool: Array[AudioStreamPlayer] = []
var _music: Array[AudioStreamPlayer] = []
var _music_on := 0
var _music_id := ""
var _music_bus := -1
var _duck_tw: Tween

const TXT := {
	"title": ["Fenyőfa-begyűjtő", "Pine Pickup"],
	"subtitle": ["Január van. A fák kint vannak. Valakinek el kell vinnie őket.", "It's January. The trees are out. Someone has to take them away."],
	"new_game": ["Új játék", "New game"],
	"continue": ["Folytatás", "Continue"],
	"settings": ["Beállítások", "Settings"],
	"quit": ["Kilépés", "Quit"],
	"resume": ["Vissza a játékba", "Resume"],
	"main_menu": ["Főmenü", "Main menu"],
	"paused": ["Szünet", "Paused"],
	"back": ["Vissza", "Back"],
	"language": ["Nyelv", "Language"],
	"sensitivity": ["Egér érzékenysége", "Mouse sensitivity"],
	"volume": ["Hangerő", "Volume"],
	"music": ["Zene", "Music"],
	"fullscreen": ["Teljes képernyő", "Fullscreen"],
	"day_name": ["Január %d.", "January %d"],
	"bonus_day": ["Ráadásnap %d", "Bonus day %d"],
	"day_end": ["%s vége", "End of %s"],
	"summary": ["Ma %d fa ment az aprítóba, %s bevétellel. Eddig összesen %d fa.", "%d trees went into the chipper today, earning %s. %d trees in total."],
	"jan_over": ["Ezzel vége a januárnak! Innen ráadásnapok jönnek.", "That's the end of January! Bonus days from here."],
	"cash": ["Kasszában: %s", "Cash: %s"],
	"start_day": ["%s indul", "Start %s"],
	"new_confirm": ["Biztosan újrakezded? Kattints újra.", "Start over? Click again."],
	"prompt_pick": ["[E] Leszedem a díszt és felveszem", "[E] Strip decorations and pick up"],
	"prompt_full": ["Megtelt a kötél. Vidd az aprítóhoz.", "The rope is full. Take them to the chipper."],
	"hint_go": ["Keress egy kidobott fát.", "Find a discarded tree."],
	"hint_full": ["Megtelt a kötél. Vidd a fákat az aprítóhoz.", "The rope is full. Drag the trees to the chipper."],
	"hint_some": ["%d/%d fa a kötélen. Szedhetsz még, vagy vidd őket az aprítóhoz.", "%d/%d trees on the rope. Grab more or take them to the chipper."],
	"hint_none": ["Mára elfogytak a fák. Holnap jönnek újak.", "No more trees today. New ones come tomorrow."],
	"hint_none_carry": ["Minden fát összeszedtél. Vidd, ami nálad van, az aprítóhoz.", "You found them all. Take what you have to the chipper."],
	"hint_feed": ["Darálás…", "Chipping…"],
	"drop": ["[Q] Kötél elengedése", "[Q] Drop the rope"],
	"trees": ["%d/%d fa", "%d/%d trees"],
	"wrapper": ["üres szaloncukorpapír +0", "empty candy wrapper +0"],
	"gift": ["elfelejtett ajándék +%d", "forgotten present +%d"],
	"lights": ["égősor +%d", "string lights +%d"],
	"cat": ["Egy macska ugrott ki a fából!", "A cat jumped out of the tree!"],
	"chipper": ["Aprító", "Chipper"],
	"maxed": ["Maximumon", "Maxed"],
	"owned": ["Megvan", "Owned"],
	"level": ["%d. szint", "Level %d"],
	"not_yet": ["még nincs", "not yet"],
	"up_cap": ["Szánkó és kötél", "Sled and rope"],
	"up_cap_d": ["%d fa egyszerre (most %d)", "%d trees at once (now %d)"],
	"up_boot": ["Téli bakancs", "Winter boots"],
	"up_boot_d": ["Gyorsabb lépés: +%d%%", "Faster walking: +%d%%"],
	"up_glove": ["Munkáskesztyű", "Work gloves"],
	"up_glove_d": ["Messzebbről elérsz, gyorsabban szeded le a díszt", "Longer reach, faster stripping"],
	"up_chip": ["Ágaprító", "Wood chipper"],
	"up_chip_d": ["Egy fa %s lesz (most %s)", "A tree pays %s (now %s)"],
	"up_lamp": ["Fejlámpa", "Head torch"],
	"up_lamp_d": ["+20 másodperc minden nap", "+20 seconds every day"],
	"up_kid": ["Szomszéd gyerek", "Neighbour's kid"],
	"up_kid_d": ["Magától hordja a fákat az aprítóba", "Carries trees to the chipper on his own"],
	"controls": ["WASD: mozgás · Egér: nézelődés · E: felvétel · Q: kötél elengedése · Shift: futás · Esc: szünet", "WASD: move · Mouse: look · E: pick up · Q: drop rope · Shift: run · Esc: pause"],
	"day_intro": ["Kikerültek a fák a lakótelepre.", "The trees are out on the estate."],
	"place": ["Fenyő utcai lakótelep", "Pine Street estate"],
	"goal_title": ["NAPI FELADAT", "DAILY JOB"],
	"goal_word": ["Napi feladat", "Daily job"],
	"goal_chip": ["Darálj le %d fát", "Chip %d trees"],
	"goal_orn": ["Szedj le %s értékű díszt", "Collect %s of decorations"],
	"goal_fast": ["Darálj le %d fát 18:00 előtt", "Chip %d trees before 18:00"],
	"goal_run": ["Vigyél egyszerre %d fát az aprítóba", "Bring %d trees to the chipper in one go"],
	"goal_reward": ["Jutalom: %s", "Reward: %s"],
	"goal_done": ["Teljesítve!", "Done!"],
	"goal_failed": ["Lejárt az idő", "Time's up"],
	"goal_banner": ["Feladat teljesítve!", "Job done!"],
	"goal_shop_ok": ["Napi feladat teljesítve, +%s.", "Daily job done, +%s."],
	"goal_shop_no": ["A napi feladat most nem jött össze.", "The daily job didn't work out this time."],
	"level_short": ["%d. szint", "Level %d"],
	"level_up": ["Szintlépés!", "Level up!"],
	"level_up_sub": ["%d. szint · %s · +%d%% minden bevételre", "Level %d · %s · +%d%% on all earnings"],
	"xp": ["%d / %d TP", "%d / %d XP"],
	"bonus": ["+%d%% bevétel", "+%d%% earnings"],
	"rank_line": ["Rang: %s (%d. szint)", "Rank: %s (level %d)"],
	"map_trees": ["%d fa vár az udvaron", "%d trees waiting in the yard"],
	"map_trees_none": ["Az udvar tiszta", "The yard is clear"],
	"n_full_t": ["Megtelt a kötél", "Rope is full"],
	"n_full": ["Vidd a fákat az aprítóhoz.", "Take the trees to the chipper."],
	"n_time_t": ["Fogy az idő!", "Time is running out!"],
	"n_time": ["Már csak 30 másodperc van hátra.", "Only 30 seconds left."],
	"n_clear_t": ["Tiszta az udvar", "The yard is clear"],
	"n_clear": ["Minden fát összeszedtél.", "You picked up every tree."],
	"n_gift_t": ["Ajándék!", "A present!"],
	"n_cat_t": ["Miáú!", "Meow!"],
	"n_run_t": ["Szép fuvar!", "Nice haul!"],
	"n_run": ["%d fa egy fordulóval.", "%d trees in one trip."],
}

const RANKS := [
	["Újonc", "Rookie"], ["Fenyőcipelő", "Tree Lugger"], ["Díszvadász", "Bauble Hunter"],
	["Udvari segéd", "Yard Helper"], ["Aprítómester", "Chipper Master"], ["Fenyőfa-profi", "Pine Pro"],
	["Lakótelepi hős", "Estate Hero"], ["A január ura", "Lord of January"],
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_settings()
	load_game()
	for n in ["step1", "step2", "step3", "step4", "pop", "coin", "grab", "chomp", "click", "chime", "chipper_loop", "drag_loop", "wind_loop"]:
		var s: AudioStream = load("res://assets/sounds/%s.wav" % n)
		if n.ends_with("_loop") and s is AudioStreamWAV:
			var w := s as AudioStreamWAV
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
		_sounds[n] = s
	for n in ["levelup", "goal"]:
		_sounds[n] = load("res://assets/sounds/%s.ogg" % n)
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_setup_music()
	apply_settings()

func t(key: String) -> String:
	var idx := 1 if settings.lang == "en" else 0
	return TXT.get(key, [key, key])[idx]

func day_name(d: int) -> String:
	return t("day_name") % d if d <= 31 else t("bonus_day") % (d - 31)

func fmt_money(n: float) -> String:
	var s := str(int(round(n)))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = (" " if settings.lang == "hu" else ",") + out
	return out + " Ft"

func add_money(v: int) -> void:
	money += v
	money_changed.emit(money)

## Money earned by work: gets the level bonus, gives experience. Returns the amount paid.
func earn(base: int, kind: String) -> int:
	var v := int(round(base * bonus_mult()))
	add_money(v)
	if kind == "orn":
		add_xp(int(v / 15.0))
	earned.emit(v, kind)
	return v

# --- experience and rank ---------------------------------------------------------------

func bonus_mult() -> float:
	return 1.0 + LEVEL_BONUS * (level() - 1)

func xp_need(l: int) -> int:
	return 100 + 60 * (l - 1)

## [level, xp into that level, xp needed for the next one]
func level_info() -> Array:
	var l := 1
	var left := xp
	while left >= xp_need(l):
		left -= xp_need(l)
		l += 1
	return [l, left, xp_need(l)]

func level() -> int:
	return level_info()[0]

func rank_name(l: int) -> String:
	var idx := 1 if settings.lang == "en" else 0
	if l <= RANKS.size():
		return RANKS[l - 1][idx]
	return "%s +%d" % [RANKS[-1][idx], l - RANKS.size()]

func add_xp(n: int) -> void:
	if n <= 0:
		return
	var before := level()
	xp += n
	xp_changed.emit()
	var after := level()
	if after > before:
		level_up.emit(after)

# --- daily jobs ---------------------------------------------------------------------------

## The day's job. Kinds: chip (trees chipped), orn (decoration money), fast (trees before 18:00),
## run (trees fed in one trip, only when the rope holds at least 3).
func goal_for_day(d: int, free_n: int) -> Dictionary:
	var cap: int = CAP[lv.cap]
	var kinds := ["chip", "orn", "fast", "run"]
	var kind: String = kinds[(d - 1) % kinds.size()]
	if kind == "run" and cap < 3:
		kind = "chip"
	var est := clampi(4 + d + 2 * lv.cap + lv.kid * 3, 4, maxi(4, int(free_n * 0.8)))
	var g := {"kind": kind, "target": est, "reward": 0}
	match kind:
		"chip":
			g.reward = 200 + 60 * d
		"orn":
			g.target = int(round(est * 70 / 50.0)) * 50
			g.reward = 220 + 60 * d
		"fast":
			g.target = maxi(2, int(est * 0.45))
			g.reward = 260 + 70 * d
		"run":
			g.target = cap
			g.reward = 250 + 60 * d + 40 * cap
	g.reward = int(round(g.reward / 50.0)) * 50
	return g

func goal_text(g: Dictionary) -> String:
	if g.kind == "orn":
		return t("goal_orn") % fmt_money(g.target)
	return t("goal_" + g.kind) % g.target

# --- music ------------------------------------------------------------------------------------

func _setup_music() -> void:
	_music_bus = AudioServer.get_bus_index("Music")
	if _music_bus == -1:
		AudioServer.add_bus()
		_music_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_music_bus, "Music")
		AudioServer.set_bus_send(_music_bus, "Master")
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -60.0
		add_child(p)
		_music.append(p)

## Cross-fades to another looping track: "menu", "play", "shop" or "" for silence.
func play_music(id: String, fade := 1.6) -> void:
	if id == _music_id or _music.is_empty():
		return
	_music_id = id
	var old := _music[_music_on]
	if old.playing:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -60.0, fade)
		tw.tween_callback(old.stop)
	if id == "":
		return
	_music_on = 1 - _music_on
	var p := _music[_music_on]
	var s = load(MUSIC[id])
	if s is AudioStreamOggVorbis:
		s.loop = true
	p.stream = s
	p.pitch_scale = 1.0
	p.volume_db = -40.0
	p.play()
	create_tween().tween_property(p, "volume_db", 0.0, fade * 0.7)

## Last half minute of the day: the music speeds up a little.
func music_hurry(on: bool) -> void:
	if _music.is_empty():
		return
	create_tween().tween_property(_music[_music_on], "pitch_scale", 1.06 if on else 1.0, 1.2)

func music_duck(on: bool) -> void:
	if _music_bus < 0:
		return
	if _duck_tw:
		_duck_tw.kill()
	_duck_tw = create_tween()
	_duck_tw.tween_method(func(db: float): AudioServer.set_bus_volume_db(_music_bus, db),
		AudioServer.get_bus_volume_db(_music_bus), _music_db() - (9.0 if on else 0.0), 0.4)

func _music_db() -> float:
	return linear_to_db(maxf(0.0001, float(settings.music))) + MUSIC_BASE_DB

func upgrade_name(id: String) -> String:
	return t("up_" + id)

func upgrade_desc(id: String) -> String:
	var l: int = lv[id]
	match id:
		"cap": return t("up_cap_d") % [CAP[l + 1], CAP[l]]
		"boot": return t("up_boot_d") % int(round((SPEED[l + 1] / SPEED[l] - 1.0) * 100.0))
		"chip": return t("up_chip_d") % [fmt_money(BASE_VALUE * MULT[l + 1]), fmt_money(BASE_VALUE * MULT[l])]
	return t("up_" + id + "_d")

func upgrade_cost(id: String) -> int:
	for u in UPGRADES:
		if u.id == id:
			var l: int = lv[id]
			return u.cost[l] if l < u.cost.size() else -1
	return -1

func buy(id: String) -> bool:
	var c := upgrade_cost(id)
	if c < 0 or money < c:
		return false
	money -= c
	lv[id] += 1
	money_changed.emit(money)
	save_game()
	return true

func day_length() -> float:
	return DAY_LEN + LAMP[lv.lamp]

func has_save() -> bool:
	return total > 0 or day > 1

func reset_game() -> void:
	money = 0
	day = 1
	total = 0
	xp = 0
	for k in lv.keys():
		lv[k] = 0
	save_game()
	money_changed.emit(money)

func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"money": money, "day": day, "total": total, "xp": xp, "lv": lv}))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return
	money = int(d.get("money", 0))
	day = int(d.get("day", 1))
	total = int(d.get("total", 0))
	xp = maxi(0, int(d.get("xp", 0)))
	var l = d.get("lv", {})
	if typeof(l) == TYPE_DICTIONARY:
		for k in lv.keys():
			lv[k] = clampi(int(l.get(k, 0)), 0, _max_level(k))

func _max_level(id: String) -> int:
	for u in UPGRADES:
		if u.id == id:
			return u.cost.size()
	return 0

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		var loc := OS.get_locale_language()
		settings.lang = "hu" if loc == "hu" else "en"
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if typeof(d) == TYPE_DICTIONARY:
		for k in settings.keys():
			if d.has(k):
				settings[k] = d[k]

func apply_settings() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.0001, float(settings.volume))))
	if _music_bus >= 0:
		AudioServer.set_bus_volume_db(_music_bus, _music_db())
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
	settings_changed.emit()

func sound(n: String) -> AudioStream:
	return _sounds.get(n)

func play(n: String, vol_db := 0.0, pitch := 1.0) -> void:
	var s: AudioStream = _sounds.get(n)
	if s == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = s
			p.volume_db = vol_db
			p.pitch_scale = pitch
			p.play()
			return

func _setup_input() -> void:
	var map := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E], "drop": [KEY_Q], "sprint": [KEY_SHIFT], "pause": [KEY_ESCAPE],
	}
	for a in map:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in map[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("interact", mb)
