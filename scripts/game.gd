extends Node
## Global state: team progress, settings, the player's look, translations, sounds, music and input.

signal money_changed(value: int)
signal settings_changed
signal graphics_changed
signal xp_changed
signal level_up(level: int)
signal gear_changed
signal base_changed
signal place_changed               # the red pin was moved on the map
signal award(id: String)
signal chapter_done(ch: int)          # a page of grandad's notebook was finished (its index)

const SAVE_PATH := "user://save.json"
const SETTINGS_PATH := "user://settings.json"

const ROUND_LEN := 300.0              # real seconds of one outing
const WALK_LEN := 130.0               # and more in the valley, where the way there and back is walked
const CLOCK_START := 20.0             # 20:00 golden dusk ...
const CLOCK_END := 25.0               # ... to 01:00
const GIANT_MM := 40.0
const SPEED := [2.7, 3.2, 3.65, 4.05]                 # boots, m/s: a slow start, the boots make you quicker
const MUD_SLOW := [0.55, 0.70, 0.82, 0.92]            # speed kept in mud
const DEEP_MUD := [0.36, 0.48, 0.62, 0.78]            # speed kept in the middle of a deep mud patch
const SLIPS := [0.55, 0.30, 0.14, 0.05]               # how often the boots go from under you, running on mud (a second)
const LAMP := [[2.8, 30.0, 15.0], [3.8, 35.0, 20.0], [5.0, 40.0, 26.0], [6.2, 45.0, 33.0]]   # energy, angle, reach
const COAT := [0.0, 35.0, 70.0, 110.0]                 # extra seconds
## All money is in cents.
const UPGRADES := [
	{"id": "bucket", "cost": [2500, 7000, 14000, 26000, 42000, 65000]},      # see Gear.CONTAINERS
	{"id": "tool", "cost": [3000, 8000, 16000, 28000, 45000, 75000]},        # see Gear.TOOLS
	{"id": "lamp", "cost": [1800, 6500, 15000]},
	{"id": "boots", "cost": [1500, 5200, 13000]},
	{"id": "coat", "cost": [3000, 9000, 20000]},
	{"id": "cart", "cost": [9000, 18000]},                           # one for the whole team (see Cart), then its balloon tyres
]
## The more of them there are, the less the snails are worth: a full team together brings in hardly more than
## one picker alone, so it takes them as long to get on. For one to five players.
const TEAM_K := [1.0, 0.52, 0.36, 0.28, 0.23]
## The garden at the base: bought once each, and they show up in the yard.
const GARDEN := [
	{"id": "bed", "cost": 3000},         # lettuce bed: +4 heads a night
	{"id": "barrel", "cost": 5000},      # rain barrel: +3 heads a night
	{"id": "compost", "cost": 8000},     # compost heap: kept snails fetch a quarter more
	{"id": "glass", "cost": 16000},      # greenhouse: +6 heads, twice the young
	{"id": "pumpkins", "cost": 22000},   # pumpkin patch: +8 heads' worth of feed
	{"id": "ranch", "cost": 30000},      # snail ranch: so many of our own to sell every morning
]
const LETTUCE := {"bed": 4, "barrel": 3, "glass": 6, "pumpkins": 8}
const RANCH_KG := 1.2                  # what the ranch gives in a night
const TANK_COST := [4000, 9000, 14000] # the second, the third and (in the bus) the fourth terrarium
## The snail bus: the old coach the caravan is traded up for. Room for a fourth terrarium and a
## bigger aquarium; it goes on sale from the eighth page of the notebook.
const BUS_COST := 60000
const BUS_CHAPTER := 7
const AQUA_SLOTS := [4, 6]           # aquarium places: caravan, bus
const AQUARIUM_COST := 6000
const TANK_SLOTS := 4
const BASE_PRICE := 2400              # cents for a kg of snails
const CLEAN_BONUS := 0.12
const LEVEL_BONUS := 0.03
const XP_PER_KG := 25
const XP_PER_GOAL := 40
const SEASON_DAYS := 75               # 1 April .. 15 June
const NIGHT_STEP := 3.5
const MUSIC := {"menu": "res://assets/music/menu.ogg", "night": "res://assets/music/night.ogg", "shop": "res://assets/music/shop.ogg"}
const MUSIC_BASE_DB := -5.0

var money := 0
var season := 1
var night := 1                        # 1-based within the season
var total_kg := 0.0
var season_kg := 0.0
var best_kg := 0.0
var xp := 0
var lv := {"bucket": 0, "tool": 0, "lamp": 0, "boots": 0, "coat": 0, "cart": 0}
var settings := {
	"lang": "en", "sens": 1.0, "volume": 0.8, "music": 0.6, "fullscreen": false, "fov": 75.0,
	"name": "", "look": {}, "last_ip": "127.0.0.1", "voice": "open", "voice_vol": 1.0, "mic": "Default",
	# graphics ("quality" is a preset name, or "custom" once something is changed by hand)
	"quality": "", "window": "windowed", "resolution": "", "vsync": true, "max_fps": 0, "bright": 1.0,
	"auto_res": true, "by_hand": false,
	"res_scale": 1.0, "aa": "msaa2", "shadows": 3, "ssao": true, "glow": true, "vfog": true, "fine_water": true, "grass": 1.0, "view": 1.0,
	# controls
	"keys": {}, "invert_y": false, "bob": true,
	# the first night's lesson has been done (or skipped)
	"tutorial_done": false,
	# the version that ran last here, and the one (if any) whose usual start stood still on this machine
	"seen": "", "plain": "",
}
var _tut_known := false               # the settings file already said whether the lesson was done

## Languages: Hungarian and English are written in the code (TXT); the others are translated
## from the English text in assets/lang/<code>.json. The game speaks English of its own accord.
const LANGS := [["en", "English"], ["de", "Deutsch"], ["es", "Español"], ["fr", "Français"], ["pl", "Polski"], ["hu", "Magyar"]]
var _lang_extra := {}               # code -> {key or English text -> translation}

## Graphics presets. shadows: 0 off, 1 low (2K, hard-ish), 2 medium, 3 high (4K), 4 ultra.
const QUALITY := ["low", "medium", "high", "ultra"]
const PRESETS := {
	"low": {"res_scale": 0.77, "aa": "fxaa", "shadows": 1, "ssao": false, "glow": true, "vfog": false, "fine_water": false, "grass": 0.5, "view": 0.6},
	"medium": {"res_scale": 0.9, "aa": "fxaa", "shadows": 2, "ssao": true, "glow": true, "vfog": true, "fine_water": true, "grass": 0.75, "view": 0.8},
	"high": {"res_scale": 1.0, "aa": "msaa2", "shadows": 3, "ssao": true, "glow": true, "vfog": true, "fine_water": true, "grass": 0.85, "view": 1.0},
	"ultra": {"res_scale": 1.0, "aa": "msaa4", "shadows": 4, "ssao": true, "glow": true, "vfog": true, "fine_water": true, "grass": 1.0, "view": 1.0},
}
const RESOLUTIONS := ["1280x720", "1366x768", "1600x900", "1920x1080", "2560x1440", "3840x2160"]
const FPS_CAPS := [0, 30, 60, 90, 120, 144, 165, 240]

## Keys the player can change, with their defaults (physical keys, so they sit in the same place
## on any keyboard layout). Escape stays the pause key so nobody can lock themselves out.
const REBIND := {
	"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
	"jump": KEY_SPACE, "interact": KEY_E, "lamp": KEY_F, "crouch": KEY_CTRL, "sprint": KEY_SHIFT, "cart": KEY_G, "talk": KEY_V,
	"map": KEY_M, "bait": KEY_Q, "water": KEY_R, "wave": KEY_H,
}
const KEY_ALT := {"move_forward": KEY_UP, "move_back": KEY_DOWN, "move_left": KEY_LEFT, "move_right": KEY_RIGHT, "crouch": KEY_C}
var safe_mode := false              # the last run didn't end cleanly: started one notch lower
## There as long as the game runs. In it: how far it got ("start", "plain" or "menu"), and which version it was.
const RUN_FLAG := "user://running.flag"
var real_start := false             # started by a player: with the studio card (test runs do without)
var plain := false                  # the last start never got as far as the menu: this one goes the plain way
var guard := Guard.new()            # looks after the start

var no_save := false              # test runs never touch the player's save
# places, the base and the collection
var maps: Array = ["szel", "to"]         # places the team can go
var map := "szel"                  # where the next night is
var garden := {}                   # garden upgrades: id -> true
var lettuce := 0                   # heads of lettuce in the shed
var collection: Array = []         # snails kept at the base: [species, mm, seed]
var tanks := 1                     # terrariums on the shelf
var aquarium := false
var vehicle := 0                   # 0 the old caravan, 1 the Csigabusz
var village: Array = []            # what the team has had mended in the village (see Village.REPAIRS)
var debt := {"paid": 0, "due": false, "seized": "", "extra": 0, "next": 3}    # grandpa's debt and the man from the bank (see Village)
var kit: Array = []                # help bought or cooked for the next night (see Village.KIT)
var paprika := 0                   # from the greenhouse: one makes a kettle of paprika potatoes
## Grandad's notebook: the page the team is on and the team's own counts for its tasks.
var story := {"ch": 0, "nights": 0, "goals": 0, "best": 0.0}
## The pages grandad tore out of it, as they are found (see Village.PAGES), and the festival: how often it
## has been held, how often the golden snail was sold instead, and which of the two was last.
var pages: Array = []
var errands := {}                   # what the people in the houses have asked for, see Errands and _read_errands
var fest := {"held": 0, "sold": 0, "last": ""}
var _sounds := {}
var _files := {}                       # where each of them is: name -> file
var _unread: PackedStringArray = []    # those that have not been read from the disk yet
var _pool: Array[AudioStreamPlayer] = []
var _music: Array[AudioStreamPlayer] = []
var _music_on := 0
var _music_id := ""
var _music_bus := -1
var _score_bus := -1

const MONTHS := [
	["április", "April"], ["május", "May"], ["június", "June"],
]

const TXT := {
	"title": ["Snail Pickers", "Snail Pickers"],
	"subtitle": ["Esik. Előjöttek a csigák. Fogd a vödröt, kapcsold fel a fejlámpát, és vigyázz, hova lépsz.", "It's raining. The snails are out. Grab a bucket, switch on your headlamp and watch your step."],
	"play_solo": ["Egyedül", "Play solo"],
	"host": ["Csapat indítása", "Host a team"],
	"join": ["Csatlakozás", "Join a team"],
	"customize": ["Karakter", "Character"],
	"settings": ["Beállítások", "Settings"],
	"quit": ["Kilépés", "Quit"],
	"resume": ["Vissza a játékba", "Resume"],
	"main_menu": ["Főmenü", "Main menu"],
	"paused": ["Szünet", "Paused"],
	"back": ["Vissza", "Back"],
	"done": ["Kész", "Done"],
	"language": ["Nyelv", "Language"],
	"sensitivity": ["Egér érzékenysége", "Mouse sensitivity"],
	"volume": ["Hangerő", "Volume"],
	"music": ["Zene", "Music"],
	"fov": ["Látószög", "Field of view"],
	"fullscreen": ["Teljes képernyő", "Fullscreen"],
	"tab_general": ["Általános", "General"],
	"tab_graphics": ["Grafika", "Graphics"],
	"tab_controls": ["Irányítás", "Controls"],
	"tab_audio": ["Hang", "Audio"],
	"quality": ["Grafikai minőség", "Graphics quality"],
	"q_low": ["Alacsony", "Low"],
	"q_medium": ["Közepes", "Medium"],
	"q_high": ["Magas", "High"],
	"q_ultra": ["Ultra", "Ultra"],
	"q_custom": ["Egyéni", "Custom"],
	"window": ["Megjelenítés", "Display mode"],
	"win_windowed": ["Ablakban", "Windowed"],
	"win_borderless": ["Keret nélküli teljes képernyő", "Borderless fullscreen"],
	"win_fullscreen": ["Kizárólagos teljes képernyő", "Exclusive fullscreen"],
	"win_size": ["Ablakméret", "Window size"],
	"win_auto": ["Automatikus", "Automatic"],
	"vsync": ["Függőleges szinkron (VSync)", "VSync"],
	"max_fps": ["Képkocka-korlát", "Frame rate limit"],
	"fps_none": ["Nincs korlát", "Unlimited"],
	"res_scale": ["Renderelési felbontás", "Render resolution"],
	"auto_res": ["Kisebb felbontás, ha akadna", "Lower it when frames drop"],
	"aa": ["Élsimítás", "Anti-aliasing"],
	"off": ["Ki", "Off"],
	"shadows": ["Árnyékok", "Shadows"],
	"shq_1": ["Alacsony", "Low"],
	"shq_2": ["Közepes", "Medium"],
	"shq_3": ["Magas", "High"],
	"shq_4": ["Ultra", "Ultra"],
	"ssao": ["Környezeti takarás (SSAO)", "Ambient occlusion (SSAO)"],
	"glow": ["Ragyogás", "Glow"],
	"vfog": ["Térfogati köd", "Volumetric fog"],
	"fine_water": ["Részletes víz", "Detailed water"],
	"view": ["Látótávolság", "View distance"],
	"grass": ["Fű sűrűsége", "Grass density"],
	"bright": ["Fényerő", "Brightness"],
	"next_map": ["A fű és a látótávolság a következő pályától számít.", "Grass and view distance apply from the next map."],
	"invert_y": ["Függőleges nézés megfordítása", "Invert vertical look"],
	"bob": ["Fejbillegés járás közben", "Head bob while walking"],
	"act_move_forward": ["Előre", "Forward"],
	"act_move_back": ["Hátra", "Back"],
	"act_move_left": ["Balra", "Left"],
	"act_move_right": ["Jobbra", "Right"],
	"act_jump": ["Ugrás", "Jump"],
	"act_interact": ["Felvétel / használat", "Pick up / use"],
	"act_lamp": ["Fejlámpa", "Headlamp"],
	"act_crouch": ["Óvatos lépés", "Careful steps"],
	"act_sprint": ["Futás", "Run"],
	"act_wave": ["Integetés", "Wave"],
	"act_talk": ["Beszéd (lenyomva)", "Push to talk"],
	"act_map": ["Térkép", "Map"],
	"map_buyer": ["felvásárló", "buyer"],
	"map_bucket": ["vödör!", "bucket!"],
	"press_key": ["Nyomj egy gombot…", "Press a key…"],
	"reset_keys": ["Alapértelmezett gombok", "Reset keys"],
	"keys_hint": ["Kattints egy gombra, majd nyomd meg az újat. Az Esc mindig szünet, a nyilak és a C tartaléknak megmaradnak, amíg szabadok.",
		"Click a key, then press the new one. Esc always pauses; the arrows and C stay as spares while they are free."],
	"q_small_1": ["Ennyiért kár volt felkelni. De azért kifizetem.", "Hardly worth getting up for. I'll pay you anyway."],
	"q_small_2": ["Ez egy csigacsalád, nem szállítmány.", "That's a snail family, not a delivery."],
	"q_small_3": ["Hoztál csigát, vagy csak beköszöntél?", "Did you bring snails, or just drop by to say hi?"],
	"q_mid_1": ["Na, ez már valami! Az anyósom is ennyit szed. Egy hét alatt.", "Now that's something! My mother-in-law picks that much too. In a week."],
	"q_mid_2": ["Szép darabok. Párizsban ezt vajjal és fokhagymával eszik.", "Nice ones. In Paris they eat these with butter and garlic."],
	"q_mid_3": ["Ne bámuld a mérleget, attól nem lesz nehezebb.", "Staring at the scale won't make it heavier."],
	"q_big_1": ["Hű! A kocsi rugói is felsóhajtottak.", "Whoa, Nelly! Even the van's springs let out a sigh."],
	"q_big_2": ["Ma éjjel te vagy a csigakirály. Már csak a korona hiányzik.", "You're the snail king tonight. All that's missing is the crown."],
	"q_big_3": ["Ennyi csiga! Holnaptól a lányom is beáll szedni.", "So many! My daughter's joining you from tomorrow."],
	"q_crunch": ["Hallottam ám a ropogást a mezőről. Azokat nem veszem át.", "I heard the crunching from the field, you know. I don't take those."],
	"q_empty_1": ["Üres vödörrel? Bátor.", "With an empty bucket? Brave."],
	"q_empty_2": ["A levegőt nem mérem, fiam.", "I don't weigh air, my friend."],
	"q_empty_3": ["A csigák a fűben vannak, nem nálam.", "The snails are in the grass, not here."],
	"tab_awards": ["Kitüntetések", "Awards"],
	"tab_skill": ["Képesség", "Skills"],
	"sk_free": ["%d pontod van: miben leszel jobb?", "You have %d points: what will you get better at?"],
	"sk_none": ["Most nincs elkölthető pontod.", "You have no points to spend right now."],
	"sk_next": ["Szedéssel leszel ügyesebb. Eddig %d csigát szedtél, a következő pont %d csigánál jár.", "You get better by picking. %d snails so far, the next point comes at %d."],
	"sk_learn": ["Fejlesztem", "Improve"],
	"sk_full": ["Mester", "Master"],
	"sk_strong": ["Erős", "Strong"],
	"sk_strong_d": ["Szintenként 10 százalékkal több fér a vödrödbe, és kevésbé lassít a teher meg a kiskocsi.", "10 percent more fits in your bucket per level, and loads and the handcart slow you less."],
	"sk_fast": ["Gyors", "Fast"],
	"sk_fast_d": ["Szintenként 4,5 százalékkal gyorsabban jársz és futsz.", "You walk and run 4.5 percent faster per level."],
	"sk_quiet": ["Halk", "Quiet"],
	"sk_quiet_d": ["A csigák csak egészen közelről húzódnak be előled, és a szarvas is ritkábban szemeli ki a vödrödet.", "Snails only hide from you at very close range, and the deer goes for your bucket less often."],
	"sk_sharp": ["Éles szemű", "Sharp-eyed"],
	"sk_sharp_d": ["A csigák háza kiragyog a fűből, szintenként egyre messzebbről.", "Snail shells stand out from the grass, from farther away with each level."],
	"sk_others": ["A többiek", "The others"],
	"sk_nothing": ["Még semmit nem fejlesztett.", "Has not improved anything yet."],
	"sk_point": ["Ügyesebb lettél!", "You got better!"],
	"sk_point_d": ["Egy pont vár otthon, a Képesség fülön.", "A point waits at home, on the Skills tab."],
	"award_t": ["Kitüntetés!", "Award!"],
	"award_got": ["Megvan", "Got it"],
	"awards_info": ["%d / %d megszerezve. Ezek a sajátjaid: ezen a gépen gyűlnek, akárkivel is szedsz.", "%d / %d earned. These are yours: they're kept on this computer, whoever you pick with."],
	"aw_first": ["Az első", "The first one"],
	"aw_first_d": ["Szedd fel az első csigádat.", "Pick up your first snail."],
	"aw_hundred": ["Százas", "A hundred"],
	"aw_hundred_d": ["Szedj fel 100 csigát.", "Pick up 100 snails."],
	"aw_thousand": ["Csigaszedő mester", "Master picker"],
	"aw_thousand_d": ["Szedj fel 1000 csigát.", "Pick up 1000 snails."],
	"aw_tenk": ["Tízezer", "Ten Thousand"],
	"aw_tenk_d": ["Szedj fel 10 000 csigát.", "Pick up 10,000 snails."],
	"aw_kg50": ["Ötven kiló", "A hundred pounds"],
	"aw_kg50_d": ["Adj le összesen 50 kg csigát.", "Hand in 100 lb of snails in all."],
	"aw_kg250": ["Negyed tonna", "Quarter ton"],
	"aw_kg250_d": ["Adj le összesen 250 kg csigát.", "Hand in 500 lb of snails in all."],
	"aw_nights10": ["Éjszakai műszak", "Night shift"],
	"aw_nights10_d": ["Szedj végig 10 éjszakát.", "Pick through 10 nights."],
	"aw_nights50": ["Az eső barátja", "Friend of the rain"],
	"aw_nights50_d": ["Szedj végig 50 éjszakát.", "Pick through 50 nights."],
	"aw_nights100": ["Száz éjszaka", "A Hundred Nights"],
	"aw_nights100_d": ["Szedj végig 100 éjszakát.", "Pick through 100 nights."],
	"aw_clean": ["Pihekönnyű", "Light-footed"],
	"aw_clean_d": ["Fejezz be egy éjszakát úgy, hogy a csapat egy csigára sem lép rá.", "Finish a night without the team stepping on a single snail."],
	"aw_brim": ["Csurig", "Full to the brim"],
	"aw_brim_d": ["Töltsd tele a vödrödet.", "Fill your container to the top."],
	"aw_giant5": ["Óriásvadász", "Giant hunter"],
	"aw_giant5_d": ["Találj 5 óriás csigát.", "Find 5 giant snails."],
	"aw_rare1": ["Gyűjtő", "Collector"],
	"aw_rare1_d": ["Találj egy ritka csigát.", "Find a rare snail."],
	"aw_rare25": ["Ritka jó szem", "A Rare Eye"],
	"aw_rare25_d": ["Találj 25 ritka csigát.", "Find 25 rare snails."],
	"aw_king": ["Királyi kihallgatás", "Royal audience"],
	"aw_king_d": ["Találd meg a csigakirályt (balra csavarodó házú).", "Find the snail king (left-coiled shell)."],
	"aw_slip1": ["Hanyatt!", "Flat on your back!"],
	"aw_slip1_d": ["Ess hanyatt a sárban. Futás közben könnyű.", "Go flat on your back in the mud. Running helps."],
	"aw_slip10": ["Sárbirkózó", "Mud wrestler"],
	"aw_slip10_d": ["Ess hanyatt a sárban 10-szer.", "Go flat on your back in the mud 10 times."],
	"aw_crunch10": ["Ropogós", "Crunchy"],
	"aw_crunch10_d": ["Lépj rá 10 csigára. Nem dicséret.", "Step on 10 snails. Not a compliment."],
	"aw_hog3": ["Tüskés barátság", "Prickly friendship"],
	"aw_hog3_d": ["Szúrjon meg a sün háromszor.", "Get pricked by the hedgehog three times."],
	"aw_deer5": ["Reflektor", "Spotlight"],
	"aw_deer5_d": ["Kapd rajta lámpával a szarvast ötször.", "Catch the deer in your lamp five times."],
	"aw_deer_robbed": ["Hé, az az enyém!", "Hey, that's mine!"],
	"aw_deer_robbed_d": ["Vigye el egy szarvas a vödrödet.", "Have a deer run off with your bucket."],
	"aw_shroom10": ["Gombász", "Mushroom fan"],
	"aw_shroom10_d": ["Egyél meg 10 gombát (csak a játékban!).", "Eat 10 mushrooms (in the game only!)."],
	"aw_wave50": ["Integetős", "The waver"],
	"aw_wave50_d": ["Integess 50-szer.", "Wave 50 times."],
	"n_slip_t": ["Huppsz!", "Whoops!"],
	"n_slip_me": ["Hanyatt estél a sárban, és kiborult %d csiga. Szedd össze őket!", "You went flat on your back in the mud and %d snails flew out. Pick them up!"],
	"n_slip_me0": ["Hanyatt estél a sárban. Legalább a vödör üres volt.", "Flat on your back in the mud. At least the bucket was empty."],
	"n_slip": ["%s hanyatt esett a sárban. Ezt mindenki látta.", "%s went flat on their back in the mud. Everyone saw."],
	"n_zap_t": ["Bzzzt!", "Bzzzt!"],
	"n_zap_me": ["Villanypásztor! A teheneknek szól, de rád is hat.", "An electric fence! It's meant for the cows, but it works on you too."],
	"n_zap": ["%s nekiment a villanypásztornak. Most égnek áll a haja.", "%s walked into the electric fence. Their hair is standing on end."],
	"board_title": ["CSIGA-\nFELVÁSÁRLÁS", "SNAILS\nBOUGHT HERE"],
	"board_price": ["Mai ár:", "Today:"],
	"tip_1": ["A csiga nem siet. A felvásárló viszont egykor elmegy.", "The snail is in no hurry. The buyer, however, leaves at 1 am."],
	"tip_2": ["A sün nem kollégád. Csak úgy viselkedik.", "The hedgehog is not your coworker. It only acts like one."],
	"tip_3": ["Ha ráléptél egy csigára, azt mindenki hallotta. Mindenki.", "If you stepped on a snail, everyone heard it. Everyone."],
	"tip_4": ["A fejlámpa a fejre kerül, nem a vödörbe.", "The headlamp goes on your head, not in the bucket."],
	"tip_5": ["Az öreg Jed szerint régen nagyobbak voltak a csigák. Szerinte régen minden nagyobb volt.", "Old Jed says the snails used to be bigger. He says everything used to be bigger."],
	"tip_6": ["A balra csavarodó házú csiga a csigakirály. Illik neki köszönni.", "A left-coiled snail is a snail king. It's polite to say hello."],
	"tip_7": ["A sár nem ellenség. Csak nagyon ragaszkodó.", "Mud isn't your enemy. It's just very attached to you."],
	"tip_8": ["Csigát számolni nehéz, ezért mérjük.", "Counting snails is hard. That's why we weigh them."],
	"tip_9": ["Az eső nem rossz idő. A csigaszedőnek ez a jó idő.", "Rain isn't bad weather. For a snail picker it's the good kind."],
	"tip_10": ["A gombát csak a játékban edd meg. Komolyan.", "Only eat the mushrooms in the game. Seriously."],
	"tip_11": ["Integetni ingyen van, és a csapat is jobban szed tőle. Állítólag.", "Waving is free, and the team picks faster for it. Reportedly."],
	"tip_12": ["Egy csiga óránként ötven métert is megtesz, ha nagyon siet.", "A snail can cover fifty yards an hour if it's in a real hurry."],
	"tip_13": ["A szarvas nem lop. Csak kölcsönveszi a vödröt, és elfelejti visszahozni.", "The deer doesn't steal. It borrows your bucket and forgets to bring it back."],
	"tip_14": ["Reccsent valami mögötted? Fordulj meg. Most.", "Did a twig snap behind you? Turn around. Now."],
	"rush_t": ["Csigaroham!", "Snail rush!"],
	"rush_d": ["Leszakadt az ég – most mind előjönnek. Szedd, amíg tart!", "The sky has opened – they're all coming out now. Pick while it lasts!"],
	"t_titles": ["Az éjszaka díjai", "Tonight's titles"],
	"tt_magnet": ["Csigamágnes", "Snail Magnet"],
	"td_magnet": ["%s · %d csiga", "%s · %d snails"],
	"tt_deer": ["A szarvas kedvence", "The Deer's Favorite"],
	"td_deer": ["%s · %d× kirabolva", "%s · robbed %d×"],
	"tt_crunch": ["Csigaroppantó", "Shell Cruncher"],
	"td_crunch": ["%s · %d reccs", "%s · %d crunches"],
	"tt_mud": ["Sárbirkózó", "Mud Wrestler"],
	"td_mud": ["%s · %d× a sárban", "%s · %d× in the mud"],
	"tt_storm": ["Villámkezű", "Lightning Hands"],
	"td_storm": ["%s · %d csiga egy szuszra", "%s · %d snails in one go"],
	"tt_gourmet": ["Gombaínyenc", "Mushroom Gourmet"],
	"td_gourmet": ["%s · %d gomba", "%s · %d mushrooms"],
	"tt_tourist": ["Turista", "The Tourist"],
	"td_tourist": ["%s · %d csiga, de szép volt a séta", "%s · %d snails, but a lovely walk"],
	"tt_hunter": ["Vödörvadász", "Bucket Hunter"],
	"td_hunter": ["%s · %d vödör visszaszerezve", "%s · got %d buckets back"],
	"tt_trader": ["Nagykereskedő", "Big Trader"],
	"td_trader": ["%s · %s eladva", "%s · %s sold"],
	"aw_combo10": ["Villámkéz", "Quick Hands"],
	"aw_combo10_d": ["Szedj 10 csigát gyorsan egymás után.", "Pick 10 snails in a quick run."],
	"aw_rush3": ["Viharvadász", "Storm Chaser"],
	"aw_rush3_d": ["Élj túl 3 csigarohamot.", "Live through 3 snail rushes."],
	"tip_15": ["Ha gyorsan szedsz egymás után, sorozatot kapsz. Ki bírja tovább?", "Pick quickly one after another to build a run. Who can keep it going longest?"],
	"tip_16": ["Ha dörög és leszakad az ég, jön a csigaroham. Ilyenkor ne a furgonnál ácsorogj!", "When it thunders and the sky opens, a snail rush is coming. Don't hang around the van then!"],
	"safe_mode_t": ["Óvatos indulás", "Safe start"],
	"safe_mode": ["Legutóbb nem zárult be rendesen a játék, ezért most alacsonyabb grafikával indult. A Beállításokban visszaállíthatod.",
		"The game didn't close properly last time, so it started with lower graphics. You can change this in Settings."],
	"your_name": ["Neved", "Your name"],
	"randomize": ["Véletlen", "Randomize"],
	"c_turn": ["Húzd oldalra az egérrel, és körbefordul", "Drag sideways with the mouse to turn around"],
	"lobby": ["Csapat", "Team"],
	"lobby_host_info": ["Barátaid Steam-meghívással vagy ezzel a címmel tudnak csatlakozni. Nyomd meg a Másolás gombot, és küldd el nekik:", "Friends join through a Steam invite or with this address. Press Copy and send it to them:"],
	"lobby_client": ["Bent vagy! A csapat vezetője indítja az éjszakát.", "You're in! The team leader starts the night."],
	"team_share": ["Többen több csigát hoztok, ezért darabja kevesebbet ér: %d fővel a szokásos ár %d%%-át.", "More pickers bring in more snails, so each one is worth less: with %d of you, %d%% of the usual price."],
	"invite": ["Barát meghívása (Steam)", "Invite a friend (Steam)"],
	"join_ip": ["Cím (IP)", "Address (IP)"],
	"connect": ["Csatlakozás", "Connect"],
	"connecting": ["Csatlakozás…", "Connecting…"],
	"conn_failed": ["Nem sikerült csatlakozni. Jó a cím, és fut a csapat?", "Couldn't connect. Is the address right and the team open?"],
	"menu_home": ["Ház", "Home"],
	"prompt_scoop": ["[{interact}] Kanalazás", "[{interact}] Scoop them up"],
	"copy": ["Másolás", "Copy"],
	"copied": ["Kimásolva!", "Copied!"],
	"paste": ["Beillesztés", "Paste"],
	"addr_lan": ["Otthoni hálózat", "Home network"],
	"addr_net": ["Interneten át", "Over the internet"],
	"addr_trying": ["Az internetes cím keresése a routeren…", "Asking the router for an internet address…"],
	"addr_closed": ["A router nem nyitotta ki magától a(z) %d-es UDP portot, ezért más házból most nem érnek el. Távoli barátokkal: telepítsétek mind az ingyenes Radmin VPN-t (vagy ZeroTiert), lépjetek be egy közös hálózatba, és itt megjelenik a VPN-es cím: azt küldd el.", "Your router didn't open UDP port %d by itself, so friends in another house can't reach you yet. For far-away friends: all install the free Radmin VPN (or ZeroTier), join one shared network, and the VPN address shows up here: send them that."],
	"addr_shared": ["Az internet-szolgáltatód megosztott címet ad (CGNAT), ezért kívülről senki sem ér el közvetlenül. Távoli barátokkal: telepítsétek mind az ingyenes Radmin VPN-t (vagy ZeroTiert), lépjetek be egy közös hálózatba, és itt megjelenik a VPN-es cím: azt küldd el.", "Your internet provider shares one address between many homes (CGNAT), so nobody outside can reach you directly. For far-away friends: all install the free Radmin VPN (or ZeroTier), join one shared network, and the VPN address shows up here: send them that."],
	"addr_vpn_ok": ["Távoli barátoknak a VPN-es címet küldd: aki ugyanabban a VPN-hálózatban van, bárhonnan csatlakozhat.", "Send far-away friends the VPN address: anyone in the same VPN network can join from anywhere."],
	"conn_timeout": ["A csapat nem válaszol. Nézd meg: jól írtad-e be a címet, és hogy a vezetőnél a tűzfal engedi-e a játékot. Ugyanazon a wifin az „Otthoni hálózat” cím kell, más házból az „Interneten át” vagy a VPN-es cím.", "The team isn't answering. Check the address is typed right and the leader's firewall allows the game. On the same wifi use the \"Home network\" address; from another house, the \"Over the internet\" or VPN address."],
	"conn_bad_addr": ["Ez nem úgy néz ki, mint egy cím. Kérd el a vezetőtől a Másolás gombbal.", "That doesn't look like an address. Ask the leader to send it with the Copy button."],
	"conn_version": ["Nem ugyanaz a játékotok verziója: nálad %s van, a csapatnál %s. Mindenkinél ugyanaz kell.", "Your versions of the game differ: you have %s, the team has %s. Everyone needs the same one."],
	"conn_old_host": ["A csapat vezetőjének régebbi a játéka. Küldjétek el neki ezt a verziót (%s), és menni fog.", "The team leader has an older version of the game. Send them this one (%s) and it will work."],
	"n_ver_t": ["Más verzió", "Different version"],
	"n_ver": ["Egy barátod be akart lépni, de nála %s van, nálad %s. Küldd el neki a tiédet.", "A friend tried to join, but they have %s and you have %s. Send them yours."],
	"n_ver_old": ["egy régebbi verzió", "an older version"],
	"tab_story": ["Napló", "Notebook"],
	"tab_bus": ["Csigabusz", "Snail Bus"],
	"story_title": ["Nagyapa naplója", "Grandpa's notebook"],
	"story_page": ["%d. oldal a %d-ből", "Page %d of %d"],
	"story_tasks": ["Teendők", "To do"],
	"story_reward": ["Jutalom nagyapa bádogdobozából: %s", "Reward from grandpa's cookie tin: %s"],
	"story_done_t": ["Egy oldallal beljebb!", "Page done!"],
	"story_next": ["Következő oldal: %s", "Next page: %s"],
	"story_cont": ["Lapozok", "Turn the page"],
	"story_menu": ["Napló, %d. oldal: %s", "Notebook, page %d: %s"],
	"story_end_t": ["A napló végére értetek", "You've reached the end of the notebook"],
	"story_end": ["Az Aranycsiga nálatok lakik, és a 87-es fénykép mellett ott lóg a mostani. Snail Hollow-ban este fény van az ablakokban, és valaki már a jövő évi fesztivált szervezi. Nagyapa most csak annyit mondana: na, ugye.", "The Golden Snail lives with you now, and next to the photo from '87 hangs a new one. At night there's light in the windows of Snail Hollow, and somebody is already planning next year's festival. Grandpa would only say: told you so."],
	"story_done_all": ["Kész", "Done"],
	"task_kg": ["Adjatok le összesen %s csigát", "Hand in %s of snails all told"],
	"task_nights": ["Menjetek ki %d éjszakára", "Go out for %d nights"],
	"task_goals": ["Teljesítsetek %d éjszakai célt", "Meet %d nightly goals"],
	"task_best": ["Egyetlen éjszaka alatt %s", "%s in a single night"],
	"task_errands": ["Segítsetek %d alkalommal a falubelieknek", "Help the folks in town %d times"],
	"task_upgrades": ["Vegyetek %d fejlesztést a fészerben", "Buy %d upgrades in the shed"],
	"task_level": ["Érjétek el a(z) %d. szintet", "Reach level %d"],
	"task_kept": ["Tartsatok %d ritka csigát a bázison", "Keep %d rare snails at the base"],
	"task_garden": ["Építsétek meg a kertben: %s", "Build in the garden: %s"],
	"task_map": ["Jussatok el ide: %s", "Get to: %s"],
	"task_bus": ["Cseréljétek le a lakókocsit a Csigabuszra", "Trade the camper for the Snail Bus"],
	"bus_d": ["Az öreg iskolabusz a falu széléről, rendbe hozva: négy terrárium fér a pultra, hat hely az akváriumban, ágy, konyha, a régi ülések és egy csíkos ponyva, ami alatt jó üldögélni.", "The old school bus from the edge of town, fixed up: four terrariums on the counter, six places in the aquarium, a bed, a kitchen, the old seats and a striped awning to sit under."],
	"bus_locked": ["A napló 6. oldalától vehető meg.", "For sale from page 6 of the notebook."],
	"bus_build": ["Szerelik a Csigabuszt…", "The Snail Bus is being fixed up…"],
	"bus_built_t": ["Megérkezett a Csigabusz!", "The Snail Bus is here!"],
	"bus_built": ["Négy terrárium, nagyobb akvárium. Nézzetek be!", "Four terrariums, a bigger aquarium. Go take a look!"],
	"use_notebook": ["[{interact}] Nagyapa naplója", "[{interact}] Grandpa's notebook"],
	"ch_inherit_t": ["Az örökség", "The inheritance"],
	"ch_inherit": ["Ha ezt olvasod, rád maradt a lakókocsim, a térképem, és sajnos az adósságom is. Hogy miből lett, azt kitéptem innen, mert szégyelltem. Kezdd az elején: ha esik, menj ki, szedj pár kilót, és végy Walt műhelyében valami rendeset a kezedbe!", "If you're reading this, you've got my camper, my map and, I'm sorry to say, my debt. How that came about I tore out of here, because I was ashamed. Start at the beginning: when it rains, go out, pick a few pounds, and get yourself something decent to hold from Walt's workshop!"],
	"ch_forest_t": ["Az öreg bükkös", "The old beech woods"],
	"ch_forest": ["A kitépett lapokat odadugtam, ahol az egész történt. Az elsőt a réten keresd, a szélkeréknél. Aztán menjetek be a bükkösbe: ott laknak a legszebb csigák, meg a szarvas is. Tavaly kétszer lopta el a vödrömet. Ne nevess!", "I hid the torn pages where it all happened. Look for the first one in the meadow, by the windmill. Then go into the beech woods: that's where the finest snails live, and the deer too. It stole my bucket twice last year. Don't laugh!"],
	"ch_swamp_t": ["Sár a csizmán", "Mud on your boots"],
	"ch_swamp": ["A mocsárban a csizma többet ér, mint a vödör. Áll ott egy leshely a nád szélén, fönt a hegyen meg egy kilátó: mindkettőben hagytam valamit. Olvasd el, és talán nem haragszol majd annyira az adósság miatt. És nyissátok ki a boltot: bolt nélkül nincs falu, csak házak.", "In the swamp, boots are worth more than buckets. There's a duck blind at the edge of the cattails, and a lookout up on the hill: I left something in each of them. Read it, and maybe you won't be quite so sore about the debt. And get the store open again: without a store it isn't a town, just houses."],
	"ch_cellar_t": ["Ami a föld alatt van", "What lies beneath"],
	"ch_cellar": ["A romos erdőőrház alatt van egy pince, még a szeszcsempészek ásták a húszas években: ott kong a föld a lépted alatt. Az utolsó lapot oda vittem le. Ha azt is megtaláltad, már mindent tudsz. És szólaljon meg megint a rádió: máskülönben honnan tudnák meg az emberek, hogy újra lesz fesztivál?", "There's a cellar under the ruined ranger cabin. Bootleggers dug it, back in the twenties: that's where the ground sounds hollow under your feet. I took the last page down there. Once you've found that one, you'll know everything. And get the radio back on the air: how else would folks find out there's going to be a festival again?"],
	"ch_festival_t": ["Az utolsó kívánság", "The last wish"],
	"ch_festival": ["Nem kérek mást, csak még egy fesztivált. Legyen színpad, legyen fény, és ne tartozzunk senkinek. Az Aranycsiga azon az éjszakán elő fog jönni, én tudom. Vidd vissza a színpadra! Csak egyszer lássák még.", "I ask for nothing else, just one more festival. Let there be a stage, let there be light, and let us owe nobody a thing. The Golden Snail will come out that night, I know it will. Take it back to the stage! Let them see it just once more."],
	"ch_lights_t": ["Egy égő lámpa", "One burning lamp"],
	"ch_lights": ["Snail Hollow-ban valamikor minden ablakban fény volt. Most este csak a kutya ugat. Egyetlen égő utcalámpa elég hozzá, hogy valaki hazataláljon: kezdjétek azzal. Ültessetek salátát is, azért jön a csiga. És fizessétek ki Mr. Pruittot, ne miattam fájjon a fejetek!", "There used to be a light in every window in Snail Hollow. Now at night there's only the dog barking. A single street light is enough for somebody to find their way home: start with that. Plant some lettuce too, snails come for it. And pay Mr. Pruitt, so you don't get a headache on my account!"],
	"ch_folks_t": ["Akik itt maradtak", "The ones who stayed"],
	"ch_folks": ["A házakban laknak még páran, csak elszoktak tőle, hogy valaki bekopog. Kopogjatok be! Kérnek ezt-azt, és nem maradnak adósok érte. Egyedül én se jutottam volna semmire: a fél szerszámomat tőlük kaptam.", "There are still folks living in these houses, they've just gotten out of the habit of somebody knocking. So knock! They'll ask you for this and that, and they always pay their debts. I'd have gotten nowhere on my own either: half my tools came from them."],
	"ch_clock_t": ["Megállt az óra", "The clock that stopped"],
	"ch_clock": ["A toronyóra azon a nyáron állt meg, amikor abbamaradt a fesztivál. Senkinek nem volt szíve felhúzni. Húzzátok fel ti! És a ritka csigákat ne adjátok el mindjárt: tartsatok meg otthon párat, meghálálják.", "The church clock stopped the summer the festival ended. Nobody had the heart to wind it. You wind it! And don't sell every rare snail right away: keep a few at home, they'll thank you for it."],
	"ch_mill_t": ["Áll a kerék", "The wheel that stands still"],
	"ch_mill": ["Amos kereke évek óta áll. Amíg őrölt, a korpát kiszórtuk a földek szélére, és akkora csigák nőttek rajta, hogy kettő megtöltött egy kalapot. Hozzátok helyre! És fizessétek Mr. Pruittot, amíg még előre köszön nektek.", "Amos's wheel hasn't turned for years. While he was grinding we scattered the bran along the edge of the fields, and the snails grew so big on it that two of them filled a hat. Get it going again! And keep paying Mr. Pruitt while he still tips his hat first."],
	"ch_tower_t": ["Jó szerszám, jó szem", "Good tools, good eyes"],
	"ch_tower": ["Harminc év alatt két dolgot tanultam meg. A jó szerszám a fél munka. A másik fele meg az, hogy tudd, melyik csigát nem szabad eladni. Én mindet eladtam. Ti tartsatok meg belőlük párat! A víztoronyban meg legyen megint víz: száraz éjszakán akkor mennek a locsolók a réten, és a csiga azt hiszi, esik.", "In thirty years I learned two things. Good tools are half the job. The other half is knowing which snail you should never sell. I sold every one of them. You keep a few! And get water back into the tower: then the sprinklers run in the meadow on dry nights, and a snail can't tell that from rain."],
	"task_repair": ["Hozassátok rendbe a faluban: %s", "Get fixed in town: %s"],
	"task_debt": ["Fizessetek ki %d részletet Mr. Pruittnak", "Payments made to Mr. Pruitt: %d"],
	"task_debt_all": ["Fizessétek ki nagyapa egész tartozását", "Pay off all of grandpa's debt"],
	"task_pages": ["Keressetek meg %d kitépett lapot", "Torn pages found: %d"],
	"task_fest": ["Tartsátok meg a Csigafesztivált", "Hold the Snail Festival"],
	"pages_head": ["Kitépett lapok", "Torn pages"],
	"pages_all": ["Mind az öt lap megvan. Most már tudjátok, miért maradt abba a fesztivál.", "You have all five pages. Now you know why the festival ended."],
	"fest_night": ["A Csigafesztivál éjszakája", "The night of the Snail Festival"],
	"goal_fest": ["Vigyétek a színpadra az Aranycsigát", "Take the Golden Snail to the stage"],
	"goal_wish": ["Nagyapa utolsó kívánsága", "Grandpa's last wish"],
	"not_for_sale": ["Nem eladó", "Not for sale"],
	"film_skip": ["[{interact}] Tovább", "[{interact}] Skip"],
	"polgi_come": ["Jönnek! Látom a fényt! Helyet nekik!", "They're coming! I can see the light! Make way!"],
	"nep_eljen_1": ["Éljen!", "Hooray!"],
	"nep_eljen_2": ["Na végre!", "At last!"],
	"nep_eljen_3": ["Hurrá, megvan!", "They've got it!"],
	"nep_var_1": ["Én még láttam a nyolcvanhetest. Azóta tartom a helyet.", "I was here in eighty-seven. I've been saving this seat ever since."],
	"nep_var_2": ["Skeeter azt mondta, bicikli méretű. De Skeeter mindenre ezt mondja.", "Skeeter says it's the size of a bicycle. But Skeeter says that about everything."],
	"nep_var_3": ["Ha elkések a munkából, azt mondom, csiga miatt volt. Nem is hazugság.", "If I'm late for work I'll say it was because of a snail. It won't even be a lie."],
	"nep_var_4": ["Hoztam pokrócot. Tavaly is hoztam. Meg tavalyelőtt is.", "I brought a blanket. I brought one last year too. And the year before."],
	"nep_var_5": ["Nagyapátok biztos itt ül valahol. Csak halkabb, mint szokott.", "Your grandpa is sitting here somewhere, I'm sure. Just quieter than usual."],
	"nep_var_6": ["Earlt ne engedjétek a közelébe. Láttam a bőröndjét.", "Keep Earl away from it. I've seen that suitcase."],
	"polgi_fest_1": ["Egy-két, egy-két. Hallanak az utolsó sorban is? Mondjuk két sor van.", "One-two, one-two. Can you hear me in the back row? Well, there are two rows."],
	"polgi_fest_2": ["Türelem, csigaháziak! Vártunk eddig is, tíz percet már kibírunk.", "Patience, everyone! We've waited this long, ten more minutes won't hurt."],
	"vegh_fest_1": ["Csak nézelődöm. Matricát nem hoztam.", "I'm only looking. I didn't bring any stickers."],
	"vegh_fest_2": ["Harminc éve nem ültem padon. Hivatalból mindig álltam.", "I haven't sat on a bench in thirty years. In my line of work one stands."],
	"mester_fest_1": ["Ha leszakad a színpad, nem én csináltam. Ha nem, akkor én.", "If the stage falls down, I didn't build it. If it doesn't, I did."],
	"mester_fest_2": ["Száztizenkét izzó. Egy se ég ki. Kettő talán.", "A hundred and twelve bulbs. Not one will blow. Two, maybe."],
	"boltos_fest_1": ["Hoztam kukoricakenyeret. Csiga nincs benne, esküszöm.", "I baked cornbread. No snails in it, I swear."],
	"boltos_fest_2": ["Hazajöttem egy hétre. Az tavaly volt.", "I came home for a week. That was last year."],
	"fest_say_1": ["Snail Hollow! 1987 óta először: kezdődjön a Csigafesztivál!", "Snail Hollow! For the first time since 1987: let the Snail Festival begin!"],
	"fest_say_2": ["És itt van ő is. Nem kupa. Él, és hazatalált.", "And here it is. Not a trophy. It's alive, and it found its way home."],
	"fest_say_3": ["Ma este semmit nem foglalok le. Legfeljebb egy helyet az első sorban.", "Tonight I'm not repossessing anything. Except maybe a seat in the front row."],
	"fest_say_4": ["Összébb! Még! Mindenki mondja: csííí-ga!", "Closer together! Closer! Everybody say: esss-cargot!"],
	"fest_grandad": ["Na, ugye.", "Told you so."],
	"fest_grandad_by": ["– nagyapa", "– Grandpa"],
	"fest_sold_1": ["Öröm volt üzletelni. A bőröndöt is tartsátok meg.", "A pleasure doing business. Keep the suitcase."],
	"fest_sold_2": ["Semmi baj. Majd… jövőre.", "It's all right. Maybe… next year."],
	"fest_sold_3": ["Gazdagok vagytok. A faluban meg újra csak a kutya ugat.", "You're rich. And in town there's only a dog barking again."],
	"fest_sold_4": ["De az a csiga mindig hazatalál.", "But that snail always finds its way home."],
	"fest_again": ["Az Aranycsiga éjjel megint útra kelt. Snail Hollow már a következő fesztiválra készül.", "The Golden Snail set off again in the night. Snail Hollow is already getting ready for the next festival."],
	"tt_grabber": ["Kapzsi kéz", "Sticky Fingers"],
	"td_grabber": ["%s · %d× vette ki más kezéből", "%s · snatched it %d×"],
	"aw_pages5": ["Nagyapa olvasója", "Grandpa's Reader"],
	"aw_pages5_d": ["Találjátok meg a napló mind az öt kitépett lapját.", "Find all five pages torn from the notebook."],
	"aw_village4": ["Megint falu", "A Town Again"],
	"aw_village4_d": ["Hozzatok rendbe négy dolgot Snail Hollow-ban.", "Fix four things in Snail Hollow."],
	"aw_village7": ["Az egész falu", "The Whole Town"],
	"aw_village7_d": ["Hozzatok rendbe mindent Snail Hollow-ban.", "Fix everything there is to fix in Snail Hollow."],
	"aw_gear21": ["Jól felszerelve", "Fully Equipped"],
	"aw_gear21_d": ["Vegyetek 21 fejlesztést a fészerben.", "Buy 21 upgrades in the shed."],
	"aw_help20": ["Jó szomszéd", "Good Neighbor"],
	"aw_help20_d": ["Segítsetek 20-szor a falubelieknek.", "Help the folks in town 20 times."],
	"aw_debt0": ["Senkinek semmivel", "Debt Free"],
	"aw_debt0_d": ["Fizessétek ki nagyapa egész tartozását.", "Pay off all of grandpa's debt."],
	"aw_skills10": ["Kitanult szedő", "Skilled Picker"],
	"aw_skills10_d": ["Ossz el tíz pontot a Képesség fülön.", "Spend ten points on the Skills tab."],
	"aw_fest1": ["Na, ugye", "Told You So"],
	"aw_fest1_d": ["Vigyétek a színpadra az Aranycsigát.", "Bring the Golden Snail to the stage."],
	"aw_sold1": ["Mindennek ára van", "Everything Has a Price"],
	"aw_sold1_d": ["Adjátok el az Aranycsigát Earlnek.", "Sell the Golden Snail to Earl."],
	"start_fest": ["Indulás: a Csigafesztivál éjszakája", "Head out: the night of the Snail Festival"],
	"hint_fest": ["Ott jár, ahol nagyapa a lapokat hagyta. A nyoma csillog a fűben. Keressétek meg, és vigyétek a színpadra!", "It's somewhere grandpa left his pages. Its trail glitters in the grass. Find it and take it to the stage!"],
	"hint_fest_near": ["Halljátok? Mintha egy zenedoboz szólna a fűben.", "Hear that? Like a music box playing in the grass."],
	"hint_fest_carry": ["Vigyétek a faluba, a színpadra! Futni is lehet vele, csak elcsúszni ne.", "Take it to town, to the stage! You can run with it, just don't slip."],
	"hint_fest_guard": ["Kísérd a színpadig! Ha túl sokáig nézegeti Earl bőröndjét, vedd ki a kezéből.", "Walk with them to the stage! If they stare at Earl's suitcase for too long, take the snail off them."],
	"fest_pick": ["[{interact}] Felveszem az Aranycsigát", "[{interact}] Pick up the Golden Snail"],
	"fest_down": ["[{interact}] Leteszem a fűbe", "[{interact}] Put it down in the grass"],
	"fest_put": ["[{interact}] A párnára teszem", "[{interact}] Put it on the cushion"],
	"fest_sell": ["[{interact}] Tartsd nyomva: eladom Earlnek, %s", "[{interact}] Hold: sell it to Earl, %s"],
	"fest_grab": ["[{interact}] Kiveszem a kezéből: %s", "[{interact}] Take it from %s"],
	"fest_one": ["Egy van belőle", "There is only one"],
	"fest_hand": ["Vödörbe nem való: kézben kell vinni.", "Not one for the bucket: carry it in your hand."],
	"fest_stage_n": ["Színpad", "Stage"],
	"fest_found_t": ["Megvan az Aranycsiga!", "The Golden Snail is found!"],
	"fest_found": ["%s találta meg. Vigyétek a színpadra!", "%s found it. Take it to the stage!"],
	"fest_found_me": ["Itt van a kezedben. A faluban már várják.", "It's right there in your hand. The town is waiting."],
	"fest_took_t": ["Gazdát cserélt", "It has changed hands"],
	"fest_took_me": ["%s kivette a kezedből az Aranycsigát.", "%s took the Golden Snail out of your hand."],
	"fest_took": ["Mostantól %s viszi, nem %s.", "%s has it now, not %s."],
	"fest_deal_t": ["%s el akarja adni!", "%s wants to sell it!"],
	"fest_deal": ["Earlnél áll. Vedd ki a kezéből, amíg nem késő!", "They're standing at Earl's. Take it off them before it's too late!"],
	"fest_waits_t": ["Az éjfél vár egy kicsit", "Midnight can wait a little"],
	"fest_waits": ["Látták a toronyból, hogy hozzátok. Siessetek!", "They saw you coming from the tower. Hurry!"],
	"fest_empty_t": ["Itt nincs", "Not here"],
	"fest_empty_kut": ["A szélkeréknél csak a víz csillog.", "At the windmill only the water glitters."],
	"fest_empty_rom": ["A romnál csak a hold süt be az ajtón.", "At the ruin only the moon comes in at the door."],
	"fest_empty_les": ["A madárlesnél csak a békák ülnek.", "At the duck blind there are only frogs."],
	"fest_empty_kilato": ["A kilátónál csak a szél jár.", "At the lookout there is only the wind."],
	"q_fest_1": ["Fél millió, készpénz. Még a bőröndöt is hozzáadom!", "Half a million, cash. I'll even throw in the suitcase!"],
	"q_fest_2": ["Nézd ezt a bőröndöt! És nézd azt a színpadot. Melyik ér többet?", "Look at this suitcase! Now look at that stage. Which one is worth more?"],
	"q_fest_3": ["Nagyapád egyszer már majdnem igent mondott, tudtad?", "Your grandpa very nearly said yes once, did you know?"],
	"q_fest_4": ["Senkinek nem kell megtudnia. Na jó, a barátaidnak talán.", "Nobody has to know. Well, maybe your friends do."],
	"q_fest_5": ["Egy csiga! Ennyi pénzért! Gondold végig még egyszer.", "One snail! For this much money! Think it over again."],
	"q_deal": ["Okos döntés. Csak tartsd ide, lassan, ne remegjen a kezed.", "Clever choice. Just hold it out here, slowly, no shaky hands."],
	"t_fest_stage": ["Az Aranycsiga a színpadon volt, és ott volt az egész falu.", "The Golden Snail was on the stage, and the whole town was there."],
	"t_fest_sold": ["Earl fizetett az Aranycsigáért", "Earl paid for the Golden Snail"],
	"t_fest_out": ["Az Aranycsiga még odakint van. Holnap este újra várja a falu.", "The Golden Snail is still out there. The town will wait again tomorrow night."],
	"page_new": ["ÚJ", "NEW"],
	"page_found_t": ["Megvan a napló egy lapja!", "A page of the notebook!"],
	"page_found": ["%s találta meg  ·  %d / 5", "Found by %s  ·  %d / 5"],
	"use_page": ["[{interact}] A napló kitépett lapja", "[{interact}] A torn page of the notebook"],
	"use_up": ["[{interact}] Felmászom", "[{interact}] Climb up"],
	"use_door_open": ["[{interact}] Ajtó kinyitása", "[{interact}] Open the door"],
	"use_door_shut": ["[{interact}] Ajtó becsukása", "[{interact}] Close the door"],
	# a word with somebody: what we can answer (what they talk about themselves is in assets/talk)
	"who_dezso": ["Earl, a felvásárló", "Earl, the snail buyer"],
	"tk_yes": ["Persze, máris megyünk!", "Sure, we're on it!"],
	"tk_yes_n": ["Meglesz, hozzuk!", "You'll have them!"],
	"tk_pay": ["És mit kapunk érte?", "And what do we get for it?"],
	"tk_pay_r": ["Ezt szántam rá: %s. Meg egy nagy köszönömöt.", "This is what I put aside: %s. And a big thank-you."],
	"tk_no": ["Most nem érünk rá.", "We have no time right now."],
	"tk_no_1": ["Semmi baj, megvárom. Nem szaladok sehová.", "Never mind, I'll wait. I'm not running anywhere."],
	"tk_no_2": ["Jó, de el ne felejtsétek! Én ugyanis el fogom.", "All right, but don't you forget! Because I will."],
	"tk_thx": ["Köszönöm! %s", "Thank you! %s"],
	"tk_thx_n": ["Köszönöm! Ha mind megvan a vödörben, hozzátok be!", "Thank you! Bring them in once they're all in your bucket!"],
	"tk_go": ["Már megyünk is.", "On our way."],
	"tk_chat": ["Beszélgessünk egy kicsit!", "Let's have a little chat!"],
	"tk_more": ["Kérdezz még valamit!", "Ask me something else!"],
	"tk_bye": ["Mennem kell, szia!", "I have to go, bye!"],
	"tk_bye_1": ["Szervusz! És nézz a lábad elé!", "Bye! And mind where you step!"],
	"tk_bye_2": ["Gyere máskor is! Én mindig itt vagyok.", "Come again! I'm always here."],
	"tk_bye_3": ["Jó szedést! És ha a szarvas köszön, ne köszönj vissza.", "Happy picking! And if the deer says hello, don't say it back."],
	"tk_bye_4": ["Menj csak. A csigák nem várnak. Vagyis de.", "Off you go. The snails won't wait. Well, they will."],
	"tk_bye_vegh": ["Viszontlátásra. Ez nálam nem csak szólás.", "Until we meet again. With me that is not just a phrase."],
	"tk_bye_dezso": ["Tele vödörrel gyere vissza!", "Come back with a full bucket!"],
	"tk_shop": ["Mutasd, mid van!", "Show me what you've got!"],
	"tk_village": ["Mit hozzunk rendbe a faluban?", "What should we fix up in town?"],
	"tk_kit": ["Mit lehet kapni?", "What have you got for sale?"],
	"tk_debt": ["A részletről lenne szó.", "It's about the payment."],
	"tk_answer": ["válaszolsz", "answer"],
	"tk_leave": ["elköszönsz", "say goodbye"],
	"use_talk": ["[{interact}] Beszélgetés: %s", "[{interact}] Talk to %s"],
	"er_haz1_ask": ["Jó, hogy jöttök! A füstölőmet kint felejtettem a kaptárokon. Nélküle a méhek füstölnek ki engem. Visszahoznátok?", "Good that you're here! I left my smoker out on the hives. Without it the bees run me right off. Would you bring it back?"],
	"er_haz1_rem": ["A füstölő ott lesz valamelyik kaptár tetején, a falutól nyugatra.", "The smoker will be on top of one of the hives, west of town."],
	"er_haz1_thx": ["Ez az, az én öreg füstölőm! Tessék, ez a tiétek.", "That's it, my old smoker! Here, this is yours."],
	"er_haz1_job": ["Hozd vissza a füstölőt a kaptárokról", "Bring the smoker back from the hives"],
	"er_haz2_ask": ["Olyan képet festek, amelyik sötétben is világít. Keressetek viharban három világító csigát!", "I'm painting a picture that shines in the dark. Find me three glowing snails in a storm!"],
	"er_haz2_rem": ["Csak viharban jönnek elő. Három kell, hogy eltaláljam a színét.", "They only come out in a storm. I need three to get the color right."],
	"er_haz2_thx": ["Hát ilyen a fényük! Most már tudom, mit keverjek. Köszönöm!", "So that's what their light is like! Now I know what to mix. Thank you!"],
	"er_haz2_job": ["Szedj viharban világító csigát", "Pick glowing snails in a storm"],
	"er_haz3_ask": ["A szél elvitte a tévéantennámat, pedig ma van a meccs! Azt mondják, a kilátó tetején akadt fenn.", "The wind took my TV antenna, and the big game is on today! They say it got caught on top of the lookout."],
	"er_haz3_rem": ["Siessetek azzal az antennával, mindjárt kezdődik a második félidő!", "Hurry with that antenna, the second half is about to start!"],
	"er_haz3_thx": ["Na végre, van kép! Hét–null… oda. Tessék, ezt megérdemeltétek.", "At last, a picture! Seven–nothing… for them. Here, you've earned this."],
	"er_haz3_job": ["Hozd le az antennát a kilátó tetejéről", "Fetch the antenna from the top of the lookout"],
	"er_haz4_ask": ["Ez a csomag az állomásfőnöké. Vigyétek el neki, de ne rázzátok, tojás van benne!", "This package is for the stationmaster. Take it to him, but don't shake it, there are eggs in it!"],
	"er_haz4_rem": ["A csomag az állomásra megy, Clyde-nak. A sínek mellett lakik, a falutól délre.", "The package goes to the depot, to Clyde. He lives by the tracks, south of town."],
	"er_haz4_thx": ["Á, a tojásom! És csak egy tört el. Köszönöm, ez a tiétek.", "Ah, my eggs! And only one is broken. Thank you, this is yours."],
	"er_haz4_job": ["Vidd el a csomagot az állomásra, Clyde-nak", "Take the package to Clyde at the depot"],
	"er_haz5_ask": ["Kirándulni voltunk a régi erődnél, és az iskola könyve ott maradt a toronyban. Elhoznátok?", "I took the class on a field trip to the old fort, and the school's book got left in the tower. Would you fetch it?"],
	"er_haz5_rem": ["A könyv a régi erőd tornyában maradt, a délkeleti dombon.", "The book is in the tower of the old fort, on the hill to the southeast."],
	"er_haz5_thx": ["Megvan! Holnap ebből tanulunk. Köszönöm szépen!", "Here it is! Tomorrow we'll learn from it. Thank you so much!"],
	"er_haz5_job": ["Hozd el a könyvet az erőd tornyából", "Fetch the book from the tower of the old fort"],
	"er_haz6_ask": ["A nagyapáink a kisharangot az erőd falának tetejére dugták el. Egyedül nem érem fel: ehhez ketten kelltek, egyikőtök bakot tart!", "Our grandfathers hid the little bell on top of the old fort's wall. I can't reach it alone: it takes two, one gives the other a leg up!"],
	"er_haz6_rem": ["A kisharang a régi erőd falán van. Egyikőtök tartson bakot, a másik eléri.", "The little bell is on the old fort's wall. One of you gives a leg up, the other can reach it."],
	"er_haz6_thx": ["Hallgasd csak, milyen tiszta a hangja! Vasárnap már ez szól. Köszönöm!", "Just listen how clear it sounds! On Sunday it will ring. Thank you!"],
	"er_haz6_job": ["Hozd le a kisharangot az erőd faláról (ketten, bakkal)", "Get the little bell down from the old fort's wall (two of you, with a leg up)"],
	"er_haz7_ask": ["Nem indul a traktor: a mágnese ott maradt a sínek nyugati végén, a régi rakodónál. Hajtánnyal egykettőre ott vagytok!", "The tractor won't start: its magneto got left at the west end of the tracks, by the old loading dock. With the handcar you'll be there in no time!"],
	"er_haz7_rem": ["A mágnes a sínek nyugati végén van. A hajtány az állomásnál áll, de ahhoz ketten kelltek.", "The magneto is at the west end of the tracks. The handcar is at the depot, but it takes two."],
	"er_haz7_thx": ["Ezzel már beindul! Ha pufogást hallotok, az én vagyok. Köszi!", "This'll get it going! If you hear chugging, that's me. Thanks!"],
	"er_haz7_job": ["Hozd el a traktor mágnesét a sínek nyugati végéről", "Fetch the tractor's magneto from the west end of the tracks"],
	"er_haz8_ask": ["Kész a halász új inge! Elvinnétek Otisnak a tópartra? A régi már magától is megáll.", "The fisherman's new shirt is ready! Would you take it to Otis by the lake? The old one stands up by itself by now."],
	"er_haz8_rem": ["Az ing Otisé, a halászé. A tó keleti partján lakik.", "The shirt is for Otis, the fisherman. He lives on the east shore of the lake."],
	"er_haz8_thx": ["Új ing! Ebben már vasárnap is mehetek… halászni. Köszönöm!", "A new shirt! In this I can even go out on Sundays… fishing. Thank you!"],
	"er_haz8_job": ["Vidd el az inget a halásznak, Otisnak", "Take the shirt to Otis, the fisherman"],
	"er_haz9_ask": ["Csigagumbót főznék, ahogy a nagyanyám csinálta. Hozzatok hozzá tizenkét éti csigát!", "I'd like to cook snail gumbo, the way my grandma made it. Bring me twelve Roman snails for it!"],
	"er_haz9_rem": ["Tizenkét éti csiga kell a lábasba. Addig pirítom a hagymát.", "Twelve Roman snails for the pot. Meanwhile I'll brown the onions."],
	"er_haz9_thx": ["Gyönyörűek! Itt a pénz, és adok hozzá egy adag paprikát is a chilitekbe.", "They're beautiful! Here's the money, and some peppers for your chili too."],
	"er_haz9_job": ["Vigyél 12 éti csigát Josie néninek", "Bring Aunt Josie 12 Roman snails"],
	"er_haz10_ask": ["A nagy bika elhullatta az egyik agancsát, valahol a magasles környékén. Nagyon kéne a falamra. Megkeresitek?", "The big buck has shed one of his antlers, somewhere around the deer stand. I'd love it for my wall. Will you look for it?"],
	"er_haz10_rem": ["Az agancs az erdőben lesz, a magasles közelében.", "The antler will be in the woods, near the deer stand."],
	"er_haz10_thx": ["Micsoda szép darab! Már a helye is megvan a falon. Köszönöm!", "What a beauty! I've got the spot on the wall ready. Thank you!"],
	"er_haz10_job": ["Keresd meg az agancsot a magasles körül", "Find the antler near the deer stand"],
	"er_allomas_ask": ["Baj van! A postazsák ledőlt a vonatról a kőfejtőnél, a sínek végén. Vigyétek a hajtányt, de ketten pumpáljátok!", "Trouble! The mailbag fell off the train by the quarry, at the end of the tracks. Take the handcar, but it takes two to pump!"],
	"er_allomas_rem": ["A postazsák a kőfejtőnél van, a sínek keleti végén.", "The mailbag is by the quarry, at the east end of the tracks."],
	"er_allomas_thx": ["Megvan a posta! A menetrend szerint csak harminckét évet késett. Köszönöm!", "The mail is here! According to the timetable it's only thirty-two years late. Thank you!"],
	"er_allomas_job": ["Hozd el a postazsákot a kőfejtőtől, a sínek végéről", "Fetch the mailbag from the quarry at the end of the tracks"],
	"er_halaszhaz_ask": ["A varsám ott maradt a szigeten, én meg fázós vagyok. Itt a csónakom a mólónál: áteveztek érte?", "My fish trap got left on the island, and I catch cold easily. My boat is at the dock: will you row over for it?"],
	"er_halaszhaz_rem": ["A varsa a szigeten van. A csónak a mólónál áll, vigyétek csak!", "The trap is on the island. The boat is at the dock, just take it!"],
	"er_halaszhaz_thx": ["Az én jó varsám! Még egy hal is van benne… na jó, csak volt. Köszönöm!", "My good old trap! There's even a fish in it… all right, there was. Thank you!"],
	"er_halaszhaz_job": ["Evezz át a szigetre a varsáért", "Row over to the island for the fish trap"],
	"er_malom_ask": ["Kész van Josie néni lisztje. Elvinnétek neki? A falu alsó végén lakik.", "Aunt Josie's flour is ready. Would you take it to her? She lives at the lower end of town."],
	"er_malom_rem": ["A liszt Josie nénié, az alsó faluban. El ne ázzon!", "The flour is for Aunt Josie, at the lower end of town. Don't let it get wet!"],
	"er_malom_thx": ["Jaj, de jó, megjött a lisztem! Holnap almás pite lesz. Tessék, ez jár érte.", "Oh good, my flour is here! Tomorrow there'll be apple pie. Here, this is for you."],
	"er_malom_job": ["Vidd el a lisztet Josie néninek", "Take the flour to Aunt Josie"],
	"er_later_1": ["Most nincs semmi, amit rátok bíznék. Nézzetek be a következő éjszakán!", "There's nothing I need just now. Drop by the next night!"],
	"er_later_2": ["Mindenem megvan, hála nektek. Holnap este gyertek megint!", "I have all I need, thanks to you. Come again tomorrow night!"],
	"er_ask_0": ["Vendégek jönnek hozzám. Hoznátok nekem %d éti csigát?", "I'm having guests. Would you bring me %d Roman snails?"],
	"er_ask_1": ["Színes csigákat szeretnék a kertembe. Hoznátok %d ligeti csigát?", "I'd like some colorful snails for my garden. Would you bring me %d grove snails?"],
	"er_rem": ["Még várom a csigákat. Ha mind megvan a vödörben, hozzátok be!", "I'm still waiting for the snails. Bring them in once they're all in your bucket!"],
	"er_thx_1": ["Pont ennyi kellett. Köszönöm, ez a tiétek!", "Just what I needed. Thank you, this is yours!"],
	"er_thx_2": ["Szebbek, mint amiket Earl árul. Tessék, megérdemlitek!", "Nicer than the ones Earl sells. Here, you deserve it!"],
	"er_job_0": ["Vigyél %d éti csigát: %s", "Bring %d Roman snails: %s"],
	"er_job_1": ["Vigyél %d ligeti csigát: %s", "Bring %d grove snails: %s"],
	"er_back": ["Vidd vissza: %s", "Take it back: %s"],
	"er_take": ["Vidd el neki: %s", "Take it to: %s"],
	"er_tell": ["Megvan mind! Szólj neki: %s", "That's all of them! Tell: %s"],
	"th_t_fustolo": ["méhészfüstölő", "bee smoker"],
	"th_t_antenna": ["tévéantenna", "TV antenna"],
	"th_t_csomag": ["csomag", "package"],
	"th_t_konyv": ["iskolai könyv", "school book"],
	"th_t_harang": ["kisharang", "little bell"],
	"th_t_magnes": ["traktormágnes", "tractor magneto"],
	"th_t_ing": ["új ing", "new shirt"],
	"th_t_agancs": ["agancs", "antler"],
	"th_t_posta": ["postazsák", "mailbag"],
	"th_t_varsa": ["varsa", "fish trap"],
	"th_t_liszt": ["liszteszsák", "sack of flour"],
	"use_thing": ["[{interact}] Felkötöd a hátadra: %s", "[{interact}] Tie it on your back: %s"],
	"use_give": ["[{interact}] Átadod: %s", "[{interact}] Hand over: %s"],
	"use_give_n": ["[{interact}] Átadod a csigákat", "[{interact}] Hand over the snails"],
	"er_list": ["Megbízások", "Errands"],
	"er_new": ["Új megbízás", "New errand"],
	"er_done": ["Megbízás kész!", "Errand done!"],
	"er_have": ["A hátadra kötötted", "Tied on your back"],
	"er_has": ["Nála van: %s", "Carried by %s"],
	"er_one": ["Egyszerre csak egy dolog fér a hátadra.", "Only one thing at a time fits on your back."],
	"er_more": ["és még %d", "and %d more"],
	"er_lettuce": ["saláta", "lettuce"],
	"er_paprika": ["paprika", "peppers"],
	"use_boat": ["[{interact}] Beszállás a csónakba", "[{interact}] Get into the boat"],
	"use_car": ["[{interact}] Fel a hajtányra", "[{interact}] Climb onto the handcar"],
	"ride_off": ["[{interact}] Kiszállás", "[{interact}] Get out"],
	"ride_row": ["[{move_forward}] Evezés   [{move_left}] [{move_right}] Kanyar", "[{move_forward}] Row   [{move_left}] [{move_right}] Turn"],
	"ride_push": ["[{move_forward}] Nyomd le!   [{move_back}] Fék   [{interact}] Leszállás", "[{move_forward}] Push down!   [{move_back}] Brake   [{interact}] Get off"],
	"ride_wait": ["Most a társad nyom…   [{move_back}] Fék   [{interact}] Leszállás", "Your partner's turn…   [{move_back}] Brake   [{interact}] Get off"],
	"ride_alone": ["A kar túlsó végére is kell valaki!   [{interact}] Leszállás", "Somebody has to take the other end!   [{interact}] Get off"],
	"hint_row": ["Előre és hátra evezel, balra és jobbra fordulsz. Kiszállni a mólónál vagy a part mellett tudsz.", "Forward and back to row, left and right to turn. You can get out at the dock or close to the shore."],
	"hint_pump": ["A hajtányhoz ketten kelltek: amikor a te oldaladon van fent a kar, nyomd le! Ha áll, a fék gomb irányt vált.", "The handcar takes two: when the beam is up on your side, push it down! When it stands still, the brake key changes direction."],
	"hint_ashore": ["Itt túl mély a víz. Evezz közelebb a parthoz vagy a mólóhoz!", "The water is too deep here. Row closer to the shore or the dock!"],
	"use_bike": ["[{interact}] Felszállás a biciklire", "[{interact}] Get on the bike"],
	"bike_off": ["[{interact}] Leszállás", "[{interact}] Get off"],
	"hint_bike": ["[{move_forward}] tekersz, [{move_back}] fékezel, [{move_left}] [{move_right}] kormányzol, [{sprint}] erősebben tekersz.", "[{move_forward}] to pedal, [{move_back}] to brake, [{move_left}] [{move_right}] to steer, [{sprint}] to pedal harder."],
	"who_nep1": ["Chester, a méhész", "Chester, the beekeeper"],
	"who_nep5": ["Ruby, a festő", "Ruby, the painter"],
	"who_lako3": ["Gus bácsi", "Uncle Gus"],
	"who_nep3": ["Abby, a tanító", "Abby, the teacher"],
	"who_nep7": ["Homer, a harangozó", "Homer, the bell ringer"],
	"who_nep4": ["Boone, a traktoros", "Boone, the tractor driver"],
	"who_lako8": ["Loretta, a varrónő", "Loretta, the seamstress"],
	"who_lako9": ["Josie néni", "Aunt Josie"],
	"who_lako10": ["Wyatt, az erdész", "Wyatt, the ranger"],
	"who_bakter": ["Clyde, az állomásfőnök", "Clyde, the stationmaster"],
	"who_halasz": ["Otis, a halász", "Otis, the fisherman"],
	"who_nep6": ["Amos, a molnár", "Amos, the miller"],
	"use_down": ["[{interact}] Lemászom", "[{interact}] Climb down"],
	"pages_sub": ["Nagyapa kitépte őket, és mindegyiket ott hagyta, ahol a dolog történt. A térképen kérdőjel jelzi, merre keressétek.", "Grandpa tore them out and left each one where it happened. Question marks on the map show where to look."],
	"page_shut": ["[{interact}] Elteszem", "[{interact}] Put it away"],
	"lap_kut_t": ["1987. május 30.", "May 30, 1987"],
	"lap_kut": ["Hajnalban láttam meg, itt a szélkeréknél. Azt hittem, valaki elejtette az aranygyűrűjét. Aztán a gyűrű megmozdult, és elindult a salátám felé.", "I saw it at dawn, right here by the windmill. I thought somebody had dropped a gold ring. Then the ring moved, and set off toward my lettuce."],
	"lap_kut_h": ["A réten, a szélkeréknél", "In the meadow, by the windmill"],
	"lap_rom_t": ["1987. június 3.", "June 3, 1987"],
	"lap_rom": ["Már az egész falu tudja, de senki nem bántja. Esténként kijönnek ide a romhoz, leülnek a fűbe, és megvárják. Ilyen csöndben még sosem láttam a kocsmárost.", "The whole town knows by now, but nobody harms it. In the evenings they come out here to the ruin, sit down in the grass and wait for it. I've never seen the bartender so quiet."],
	"lap_rom_h": ["A bükkösben, a romos erdőőrháznál", "In the beech woods, at the ruined cabin"],
	"lap_les_t": ["1987. június 11.", "June 11, 1987"],
	"lap_les": ["Earl vevőt talált rá New Yorkból. Több pénzt adnának érte, mint amennyit egész életemben láttam. Az előleget már ideadták, és én, szamár, megvettem belőle a színpadot.", "Earl has found a buyer in New York. They'd pay more for it than I've seen in all my life. They've given me the advance already, and like a fool I spent it on the stage."],
	"lap_les_h": ["A mocsárban, a nád szélén álló leshelyen", "In the swamp, in the duck blind by the cattails"],
	"lap_kilato_t": ["1987. június 13., éjjel", "June 13, 1987, at night"],
	"lap_kilato": ["Holnap viszik el. Nem bírtam ki: felhoztam ide, ahonnan az egész falut látni, és elengedtem. Reggel üres üveg áll majd a színpadon. Az előleget meg visszafizetem, akármeddig tart.", "They're taking it away tomorrow. I couldn't bear it: I brought it up here, where you can see the whole town, and let it go. In the morning there'll be an empty jar on the stage. And I'll pay back the advance, however long it takes."],
	"lap_kilato_h": ["Fönt a szőlőhegyen, a kilátó tetején", "Up on Vineyard Hill, at the top of the lookout"],
	"lap_pince_t": ["Azóta", "Ever since"],
	"lap_pince": ["Mindenkinek azt mondtam, az Aranycsiga csak egy kupa volt. Nem kupa. Él. Láttam azóta is, kétszer. A csiga mindig hazatalál, csak legyen hova. Ha egyszer újra áll a színpad, vidd vissza!", "I told everyone the Golden Snail was only a trophy. It's no trophy. It's alive. I've seen it twice since. A snail always finds its way home, as long as there's a home to go to. When the stage stands again one day, take it back!"],
	"lap_pince_h": ["A pincében, a legmélyén", "In the cellar, at the very bottom"],
	"host_left": ["A csapat vezetője kilépett.", "The team leader left."],
	"full_lobby": ["A csapat tele van (5 fő).", "The team is full (5 players)."],
	"joined_n": ["%s csatlakozott", "%s joined"],
	"left_n": ["%s kilépett", "%s left"],
	"new_season_confirm": ["Biztosan újrakezded a szezont? Kattints újra.", "Restart the season? Click again."],
	"new_season": ["Új szezon", "New season"],
	"continue": ["Folytatás", "Continue"],
	"date_fmt": ["%s %d.", "%s %d"],
	"season_n": ["%d. szezon", "Season %d"],
	"night_of": ["%d/%d. éjszaka", "night %d of %d"],
	# hints and prompts
	"prompt_pick": ["[{interact}] Felveszem", "[{interact}] Pick up"],
	"prompt_full": ["Tele a vödör – vidd a felvásárlóhoz", "Bucket full – take it to the buyer"],
	"prompt_sell": ["[{interact}] Leadom a vödröt (%s)", "[{interact}] Hand in the bucket (%s)"],
	"species_grove": ["Ligeti csiga (Cepaea)", "Grove snail (Cepaea)"],
	"species_ok": ["Éti csiga (Helix pomatia)", "Roman snail (Helix pomatia)"],
	"giant": ["Óriás!", "A giant!"],
	"hint_start": ["Keresd a csigákat a fűben, a csalánban és az erdőszélen.", "Look for snails in the grass, the nettles and along the edge of the woods."],
	"hint_start_erdo": ["A fák alatt sötétebb van. Nézz be a rönkök és kövek mellé, a patakpartra, és az erdőőrház romjainak falára.", "It's darker under the trees. Look beside the logs and rocks, along the creek and on the walls of the old ranger cabin."],
	"hint_start_mocsar": ["Maradj a pallón, ahol lehet: a tocsogó lelassít. A vízparton keresd a vízi csigákat.", "Keep to the boardwalk where you can: the water slows you down. Look for water snails at the pool edges."],
	"hint_start_pince": ["Itt nincs eső és nincs hold: csak a fejlámpád. A nyirkos falak tövében keresd őket.", "No rain and no moon down here: only your headlamp. Look along the foot of the damp walls."],
	"hint_lamp": ["Sötétedik – [{lamp}] fejlámpa", "It's getting dark – [{lamp}] headlamp"],
	"hint_crouch": ["[{crouch}] Óvatos lépés: így nem taposol rá semmire.", "[{crouch}] Careful steps: you won't step on anything."],
	"hint_full": ["Tele a vödör! Vidd a felvásárló kocsijához.", "Bucket full! Take it to the buyer's van."],
	"hint_some": ["%s a vödörben. Szedj még, vagy add le a felvásárlónál.", "%s in the bucket. Pick more or hand it in at the van."],
	"hint_map": ["[{map}] Nagyapa térképe: megmutatja, hol jársz, és merre van a felvásárló. Még egyszer [{map}]: elteszed.", "[{map}] Grandpa's map: it shows where you are and where the buyer is. [{map}] again to put it away."],
	"act_bait": ["Saláta letétele", "Put down lettuce"],
	"act_water": ["Locsolókanna", "Watering can"],
	"hint_bait": ["Előmásznak a saláta szagára. És a szarvasnak is jobban tetszik, mint a vödröd!", "They crawl out after the smell of lettuce. And the deer likes it better than your bucket!"],
	"hint_water": ["A csiga azt hiszi, esik. Ne szólj neki.", "The snails think it's raining. Don't tell them."],
	"hint_friend": ["A süni mellett ül valami ritka. Kövesd a szuszogást!", "There's something rare beside the hedgehog. Follow the snuffling!"],
	"hint_bell": ["A harang annyit üt, ahány negyed még hátravan az éjszakából.", "The bell strikes once for every quarter of the night still left."],
	"hint_no_lettuce": ["Nincs nálad saláta. Otthon, a kertben terem.", "You have no lettuce. It grows in the garden at home."],
	"hint_no_barrel": ["Ehhez esővíz kell: otthon, a kertben lehet hordót venni.", "That takes rainwater: you can buy a barrel for the garden at home."],
	"hint_no_water": ["Üres a kanna. Holnapra megtelik a hordó.", "The can is empty. The barrel will be full again tomorrow."],
	"n_ate_t": ["Csemege!", "Yum!"],
	"n_ate": ["A szarvas megette a salátát. Most egy darabig nem kell neki vödör.", "The deer ate the lettuce. It won't want a bucket for a while."],
	"n_found_t": ["A süni talált valamit!", "The hedgehog found something!"],
	"n_found": ["Ott ül mellette, és szuszog, amíg oda nem értek.", "It sits beside it and snuffles until you get there."],
	"n_hog_friend": ["Ez a ti sünitek! Otthon a komposztból lakmározik: a csigát békén hagyja, a ritkákat megkeresi nektek.", "It's your hedgehog! It feasts on the compost at home: it leaves the snails alone and finds you the rare ones."],
	"n_near_t": ["Kürtszó!", "A little horn!"],
	"n_near": ["Valaki a vödrödre pályázik. Nézz hátra!", "Somebody has an eye on your bucket. Look behind you!"],
	"tut_map": ["Vedd elő nagyapa térképét: [{map}]. A lila nyíl te vagy, a pirossal bekarikázott furgon a felvásárló.", "Take out grandpa's map: [{map}]. The purple arrow is you, the van ringed in red is the buyer."],
	# the first night's lesson
	"tut_title": ["Első éjszaka", "First night"],
	"tut_move": ["Sétálj egy kicsit: [{move}]. Körülnézni az egérrel tudsz.", "Take a few steps: [{move}]. Look around with the mouse."],
	"tut_lamp": ["Kapcsold fel a fejlámpát: [{lamp}]. Sötétben ezzel veszed észre a csigákat.", "Switch on your headlamp: [{lamp}]. In the dark it's how you spot the snails."],
	"tut_find": ["Keress egy csigát! A sárga karika mutatja a legközelebbit. Menj oda, és nézz rá.", "Find a snail! The yellow ring shows the nearest one. Walk over and look at it."],
	"tut_pick": ["Megvan! Vedd fel: [{interact}]. Rögtön a vödörbe is teszed.", "There it is! Pick it up: [{interact}]. It goes straight into your bucket."],
	"tut_more": ["Szedj még! Ahol sok a csiga, lépj óvatosan: [{crouch}] lenyomva nem taposod el őket.", "Pick some more! Where there are lots of snails, step carefully: hold [{crouch}] and you won't step on them."],
	"tut_sell": ["Vidd a vödröt a felvásárló furgonjához (a mérleg jel mutatja az utat), és add le: [{interact}].", "Take the bucket to the buyer's van (the scale sign shows the way) and hand it in: [{interact}]."],
	"tut_done": ["Ügyes vagy, ennyi az egész! Vigyázz: a sün megeszi a csigákat, a szarvas pedig elcseni a vödröt. A felvásárló hajnali egykor indul.", "Well done, that's all there is to it! Watch out: the hedgehog eats snails and the deer runs off with buckets. The buyer leaves at 1 am."],
	"tut_skip_hint": ["Kihagyás: [{pause}] → Bemutató kihagyása", "Skip: [{pause}] → Skip the tutorial"],
	"tut_skip": ["Bemutató kihagyása", "Skip the tutorial"],
	"tut_mark": ["csiga", "snail"],
	"tutorial": ["Bemutató az első éjszakán", "First-night tutorial"],
	"tut_again": ["Újra megmutatja", "Show it again"],
	"tut_again_ok": ["A következő éjszakán jön", "Comes on the next night"],
	"controls": ["{move}: mozgás · Egér: nézelődés · {interact}: felvétel · {jump}: ugrás · {lamp}: fejlámpa · {map}: térkép · {crouch}: óvatos lépés · {sprint}: futás · {wave}: integetés · {talk}: beszéd · {pause}: szünet",
		"{move}: move · Mouse: look · {interact}: pick up · {jump}: jump · {lamp}: headlamp · {map}: map · {crouch}: careful steps · {sprint}: run · {wave}: wave · {talk}: talk · {pause}: pause"],
	# notifications
	"n_squash_t": ["Reccs!", "Crunch!"],
	"n_squash": ["%s rálépett egy csigára.", "%s stepped on a snail."],
	"n_squash_me": ["Rácsigára léptél. Figyelj, hova lépsz!", "You stepped on a snail. Watch your step!"],
	"n_full_t": ["Tele a vödör", "Bucket full"],
	"n_full": ["Irány a felvásárló!", "Off to the buyer!"],
	"n_time_t": ["Fogy az idő!", "Time is running out!"],
	"n_time": ["A felvásárló 30 másodperc múlva indul.", "The buyer leaves in 30 seconds."],
	"n_giant_t": ["Óriáscsiga!", "Giant snail!"],
	"n_giant": ["%s óriáscsigát talált!", "%s found a giant snail!"],
	"n_sold_t": ["Leadva", "Handed in"],
	"n_sold": ["%s: %s → %s", "%s: %s → %s"],
	"n_dark_t": ["Besötétedett", "It's dark now"],
	"n_dark": ["[{lamp}] Fejlámpa be.", "[{lamp}] Switch on your headlamp."],
	# end of night
	"night_end": ["Vége az éjszakának", "The night is over"],
	"ticket": ["FELVÁSÁRLÁSI JEGY", "SALES TICKET"],
	"t_price": ["Napi ár: %s", "Today's price: %s"],
	"t_legal": ["Csiga", "Snails"],
	"t_clean": ["Óvatos munka (egy se taposva el)", "Careful work (none stepped on)"],
	"t_goal": ["Éjszakai feladat", "Night job"],
	"t_total": ["Összesen", "Total"],
	"t_squashed": ["Eltaposott csiga: %d", "Snails stepped on: %d"],
	"cash": ["Csapatkassza: %s", "Team cash: %s"],
	"next_night": ["Következő éjszaka: %s", "Next night: %s"],
	"wait_host": ["A csapat vezetője indítja a következő éjszakát…", "The team leader starts the next night…"],
	"season_over_t": ["Vége a szezonnak!", "The season is over!"],
	"season_over": ["Június 15-től tilos a gyűjtés. Ebben a szezonban %s csigát adtatok le.", "Picking is closed from June 15. You handed in %s of snails this season."],
	"next_season": ["Jöhet a következő szezon (%d.)", "On to season %d"],
	# upgrades
	"upgrades": ["Felszerelés", "Gear"],
	"level": ["%d. szint", "Level %d"],
	"owned": ["Megvan", "Owned"],
	"up_bucket": ["Tároló", "Container"],
	"up_tool": ["Szedőeszköz", "Picking tool"],
	"ct_vodor": ["Kisvödör", "Small bucket"],
	"ct_zomanc": ["Zománcos vödör", "Enamel bucket"],
	"ct_kosar": ["Fonott kosár", "Wicker basket"],
	"ct_zsak": ["Jutazsák", "Burlap sack"],
	"ct_taska": ["Almaszedő táska", "Picking bag"],
	"ct_puttony": ["Puttony", "Pack basket"],
	"ct_kanna": ["Háti tejeskanna", "Milk can"],
	"up_cart": ["Kiskocsi", "Handcart"],
	"up_cart_d": ["Húzod magad után, öt teli vödör fér rá", "Pull it behind you, it takes five full buckets"],
	"up_cart2": ["Fújt kerekek a kiskocsira", "Air tires for the handcart"],
	"up_cart2_d": ["Rakottan is alig lassít", "Hardly slows you down, even full"],
	"mester_cart_1": ["Kiskocsi! Öt teli vödröt elbír, csak húzni kell. A csapatnak elég egy.", "A handcart! It takes five full buckets, you just have to pull it. One is enough for the team."],
	"mester_cart_2": ["Fújt kerekek. Öt teli vödörrel is úgy gurul, mintha üres volna.", "Air tires. With five full buckets it still rolls as if it were empty."],
	"act_cart": ["Kiskocsi: húzom / leteszem", "Handcart: pull / let go"],
	"prompt_cart_take": ["[{interact}] Húzom a kiskocsit", "[{interact}] Pull the handcart"],
	"prompt_cart_put": ["[{interact}] Felteszem a vödröt, viszek egy üreset (%d/5)", "[{interact}] Load the bucket, take an empty one (%d/5)"],
	"prompt_cart_get": ["[{interact}] Elveszek egy üres vödröt", "[{interact}] Take an empty bucket"],
	"prompt_cart_full": ["Tele a kiskocsi! Irány a felvásárló.", "The handcart is full! Off to the buyer."],
	"hint_full_cart": ["Tele a vödröd! Tedd fel a kiskocsira, és vigyél egy üreset.", "Your bucket is full! Load it onto the handcart and take an empty one."],
	"n_cart_t": ["Kiskocsi", "Handcart"],
	"n_cart_put": ["%d/5 vödör van tele rajta.", "%d of 5 buckets on it are full."],
	"n_cart_all": ["Mind az öt vödör tele! Irány a felvásárló.", "All five buckets are full! Off to the buyer."],
	"n_cart_by": ["Most %s húzza a kiskocsit.", "%s is pulling the handcart now."],
	"n_cart_near": ["Valami szaglászik a kiskocsi körül…", "Something is sniffing around the handcart…"],
	"tt_kez": ["Kézzel", "Bare hands"],
	"tt_csipesz": ["Szedőcsipesz", "Picking tongs"],
	"tt_fogo": ["Fogókar", "Grabber"],
	"tt_kanal": ["Szedőkanál", "Snail scoop"],
	"tt_gereblye": ["Csigagereblye", "Snail rake"],
	"tt_halo": ["Merítőháló", "Sweep net"],
	"tt_gurito": ["Diószedő henger", "Nut gatherer"],
	"td_csipesz": ["Messzebbről eléred a csigát", "Reach snails from further away"],
	"td_kanal": ["Egy mozdulattal a mellette mászókat is felveszi", "Scoops up the ones crawling next to it too"],
	"td_gereblye": ["Egy húzással bent minden csiga a környéken", "One sweep pulls in every snail around"],
	"voice": ["Hangchat", "Voice chat"],
	"voice_open": ["Nyitott mikrofon", "Open mic"],
	"voice_ptt": ["Lenyomva beszél ({talk})", "Push to talk ({talk})"],
	"voice_off": ["Kikapcsolva", "Off"],
	"voice_vol": ["Társak hangereje", "Teammates' volume"],
	"voice_hint": ["Csak azokat hallod, akik közel vannak hozzád.", "You only hear those standing near you."],
	"mic": ["Mikrofon", "Microphone"],
	"mic_usual": ["A gép alapértelmezettje", "System default"],
	"mic_try": ["Mikrofonpróba", "Microphone test"],
	"mic_go": ["Próba", "Test"],
	"mic_say": ["Mondj valamit…", "Say something…"],
	"mic_back": ["Így hallanak a többiek", "This is how the others hear you"],
	"mic_silent": ["Nem hallak. Válassz másik mikrofont, vagy engedélyezd: Windows beállítások → Adatvédelem → Mikrofon.", "I can't hear you. Pick another microphone, or allow it: Windows Settings → Privacy → Microphone."],
	"n_hog_t": ["Süni a réten!", "A hedgehog!"],
	"n_hog": ["Ő is csigára vadászik. Ha túl közel mész, összegömbölyödik.", "It is after the snails too. Get too close and it rolls into a ball."],
	"n_hog_ate": ["A süni bekapott egy csigát az orrod előtt.", "The hedgehog snapped up a snail right in front of you."],
	"n_hog_ouch": ["Au! Ez szúr.", "Ouch! Prickly."],
	"n_birds": ["Erdei szalonkák! Ők is csigára vadásznak. Ha odamész, felröppennek.", "Woodcocks! They are after the snails too. Walk up to them and they fly off."],
	"n_deer_t": ["Szarvas a mező szélén!", "A deer at the edge of the field!"],
	"n_deer": ["Nem a csiga kell neki, hanem a vödröd. Ha reccsenést hallasz, fordulj meg és világíts rá!", "It isn't after the snails. It's after your bucket. If you hear a twig snap, turn around and shine your lamp on it!"],
	"n_grab_t": ["A szarvas elvitte a vödröt!", "The deer took the bucket!"],
	"n_grab_me": ["A szarvas elvitte a vödröd! Kergesd meg, vagy figyeld, hol ejti el!", "The deer took your bucket! Chase it, or watch where it drops it!"],
	"n_grab_me_n": ["A szarvas elvitte a vödröd! %d csiga kiborult, a többivel elfutott – kergesd meg!", "The deer took your bucket! %d snails tumbled out, it ran off with the rest – chase it!"],
	"n_grab": ["%s vödrével rohan el egy szarvas!", "A deer is running off with %s's bucket!"],
	"n_knock": ["Beledugta az orrát a kiskocsiba, és kiborított %d csigát.", "It stuck its nose into the handcart and knocked out %d snails."],
	"n_drop_t": ["Elejtette!", "It dropped it!"],
	"n_drop_me": ["A vödröd %s-re fekszik a fűben. Menj érte!", "Your bucket is lying in the grass %s away. Go and get it!"],
	"n_drop": ["A szarvas elejtette %s vödrét.", "The deer dropped %s's bucket."],
	"n_back_t": ["Megvan a vödör!", "Got the bucket back!"],
	"n_back_me": ["Ami benne maradt, az megvan. Szedhetsz tovább.", "Whatever stayed in is still there. Back to picking."],
	"n_spot_t": ["Lámpafényben!", "Caught in the lamp!"],
	"n_spot_me": ["Rajtakaptad! Megmerevedett, aztán elugrott.", "Caught it! It froze, then bounded away."],
	"n_spot": ["%s rávilágított a szarvasra. Elinalt.", "%s caught the deer in the lamp. It's off."],
	"hint_deer": ["Nincs vödröd – a szarvas vitte el! Ha elejti, a képernyőn látod, hol van.", "No bucket – the deer took it! Once it drops it, the screen shows where."],
	"prompt_lost": ["Nincs vödröd!", "No bucket!"],
	"prompt_bak": ["Bakot tartasz a falnál", "Give a leg up at the wall"],
	"prompt_bak_off": ["Elég volt, leteszed a kezed", "Enough, lower your hands"],
	"prompt_bak_down": ["Leugrasz", "Jump down"],
	"prompt_bak_over": ["Átmászol a túloldalra", "Climb over to the other side"],
	"prompt_mate_take": ["Elveszed: %s vödre", "Take %s's bucket"],
	"prompt_mate_back": ["Visszaveszed a vödröd", "Take your bucket back"],
	"prompt_mate_give": ["Visszaadod a vödrét: %s", "Give %s the bucket back"],
	"prompt_mate_up": ["Fellépsz a kezére, fel a falra: %s", "Step on %s's hands, up the wall"],
	"prompt_mate_down": ["Leteszed: %s vödre", "Put %s's bucket down"],
	"n_took_t": ["Vödröt vitt!", "Bucket taken!"],
	"n_took_me": ["%s kivette a kezedből a vödröt. Vedd vissza, ha utoléred!", "%s took the bucket out of your hand. Take it back if you can catch up!"],
	"n_took": ["%s kivette a vödröt a kezéből: %s", "%s took the bucket from %s"],
	"n_put_t": ["Megvan a vödröd", "There's your bucket"],
	"n_put_me": ["%s letette a földre. Menj oda érte!", "%s put it on the ground. Go and get it!"],
	"hint_bak": ["A magas falak tetején ritka csigák ülnek. Az egyikőtök bakot tart a falnál, a másik fellép a kezére.", "Rare snails sit on top of the high walls. One of you gives a leg up at the wall, the other steps on their hands."],
	"hint_bak_solo": ["Ehhez ketten kellenek: egyedül nem érsz fel.", "This takes two: you can't reach it alone."],
	"prompt_spare": ["Másik vödör kérése: [{interact}]", "Ask for another bucket: [{interact}]"],
	"n_spare_t": ["Van másik vödör!", "There's a spare!"],
	"n_spare_me": ["Kaptál másik vödröt. A régit még megtalálhatod, és átöntheted belőle a csigákat.", "Here's a spare. You can still find the old one and tip its snails into this."],
	"n_spare": ["%s másik vödröt kapott a felvásárlótól.", "%s got a spare bucket from the buyer."],
	"n_poured": ["%d csigát öntöttél át, több nem fér bele. Add le, és gyere vissza a többiért!", "You tipped %d snails over; no more will fit. Sell them and come back for the rest!"],
	"q_spare_1": ["Megint a szarvas? Vidd ezt, de vissza is kérem!", "The deer again? Take this one, but I want it back!"],
	"q_spare_2": ["Lassan annak a szarvasnak több vödre lesz, mint nekem.", "That deer will soon own more buckets than I do."],
	"q_spare_3": ["Pont ezért hordok magammal hármat.", "This is exactly why I carry three."],
	"q_radio_1": ["Megint bemondták. Most aztán fizethetem.", "They said it on the air again. Now I've got to pay it."],
	"q_radio_2": ["A csiga beszél, én meg fizetek. Szép kis világ.", "A snail talks and I pay. What a world."],
	"sign_spare": ["KÖLCSÖNVÖDÖR\nszarvas esetére", "LOAN BUCKETS\nin case of deer"],
	"your_bucket": ["Vödröd", "Your bucket"],
	"prompt_rake": ["[{interact}] Gereblyézés", "[{interact}] Rake them in"],
	"prompt_net": ["[{interact}] Merítés a hálóval", "[{interact}] Net them"],
	"prompt_roll": ["Tartsd nyomva: [{interact}] Gurítás", "Hold [{interact}] to roll"],
	"hint_cart": ["A kiskocsi itt vár a közelben: [{cart}], és húzod magad után. Ha megtelik a vödröd, magától kicserélődik egy üresre, amíg van rajta.", "The handcart is waiting nearby: press [{cart}] to pull it behind you. When your bucket is full it swaps for an empty one by itself, as long as there is one."],
	"up_lamp": ["Erősebb fejlámpa", "Brighter headlamp"],
	"up_lamp_d": ["Szélesebb és messzebb világít", "Wider and longer beam"],
	"up_boots": ["Gumicsizma", "Rubber boots"],
	"up_boots_d": ["Gyorsabb lépés, a sár kevésbé fog meg", "Faster walking, mud slows you less"],
	"up_coat": ["Esőkabát", "Raincoat"],
	"up_coat_d": ["+40 másodperc kint minden éjszaka", "+40 seconds outside every night"],
	# goals
	"goal_title": ["ÉJSZAKAI FELADAT", "NIGHT JOB"],
	"goal_kg": ["Adjatok le %s csigát", "Hand in %s of snails"],
	"goal_careful": ["Szedjetek %d csigát, egyet se taposva el", "Pick %d snails without stepping on any"],
	"goal_big": ["Találjatok %d óriáscsigát", "Find %d giant snails"],
	"goal_grove": ["Szedjetek %d ligeti csigát", "Pick %d grove snails"],
	"goal_early": ["Adjatok le %s csigát tizenegy előtt", "Hand in %s of snails before eleven"],
	"goal_steady": ["Szedjetek %d csigát, és közben senki se essen el", "Pick %d snails without anybody falling over"],
	"goal_reward": ["Jutalom: %s", "Reward: %s"],
	"goal_done": ["Teljesítve!", "Done!"],
	"goal_failed": ["Elúszott", "Missed"],
	"goal_banner": ["Feladat teljesítve!", "Job done!"],
	# levels
	"level_up": ["Szintlépés!", "Level up!"],
	"level_up_sub": ["%d. szint · %s · +%d%% minden bevételre", "Level %d · %s · +%d%% on all earnings"],
	"xp": ["%d / %d TP", "%d / %d XP"],
	# weather
	"w_drizzle": ["Szemerkél", "Drizzle"],
	"w_rain": ["Esik", "Rain"],
	"w_pour": ["Zuhog", "Pouring"],
	"w_after": ["Eső után", "After rain"],
	"w_damp": ["Nyirkos pince", "Damp cellar"],
	"w_storm": ["Vihar", "Thunderstorm"],
	"w_fog": ["Köd", "Fog"],
	"storm_t": ["Vihar jön!", "A storm is coming!"],
	"storm_d": ["Ilyenkor bújik elő a világító csiga. Messziről látszik, és sokat ér.", "This is when the glowing snail comes out. You can see it from afar, and it's worth a lot."],
	"fog_t": ["Leszállt a köd", "The fog is down"],
	"fog_d": ["Ilyenkor jár a szellemcsiga. Átlátni rajta, de sokat ér.", "This is when the ghost snail walks. You can see right through it, but it's worth a lot."],
	"snails_few": ["kevés csiga", "few snails"],
	"snails_some": ["sok csiga", "lots of snails"],
	"snails_many": ["csigaözön", "snails everywhere"],
	"bucket": ["vödör", "bucket"],
	"van": ["Felvásárló", "Buyer"],
	"join_info": ["Kérd el a csapat vezetőjétől a címet: a bázison a Másolás gombbal küldheti át neked (pl. Discordon). Más házból az „Interneten át” vagy a VPN-es (pl. Radmin VPN) címét kérd. Steamen elég elfogadni a meghívását.", "Ask the team leader for their address: they can send it from the base with the Copy button (e.g. on Discord). From another house, ask for their \"Over the internet\" or VPN (e.g. Radmin VPN) address. On Steam, just accept their invite."],
	"leader": ["vezető", "leader"],
	"you": ["te", "you"],
	"pause_online": ["A csapatjáték közben nem áll meg az idő.", "Time keeps running while you play with a team."],
	"stamp": ["KIFIZETVE", "PAID"],
	"goal_line_done": ["Feladat teljesítve: %s", "Job done: %s"],
	"goal_line_missed": ["A feladat most nem jött össze: %s", "Missed the job this time: %s"],
	"hint_time": ["A felvásárló hajnali egykor indul. Ami addig a vödrödben marad, azért kevesebbet fizet.", "The buyer leaves at 1 am. Whatever is still in your bucket then pays less."],
	"t_late": ["Késve leadva (−30%)", "Handed in late (−30%)"],
	"players": ["%d játékos", "%d players"],
	# the base, places and the collection
	"base_title": ["Csigabázis", "Snail HQ"],
	"base_solo": ["Innen indul minden este. Válaszd ki a helyszínt, nézz rá a kertre és a terráriumokra, aztán irány a sötét!", "Every evening starts here. Pick the place, look after the garden and the tanks, then out into the dark!"],
	"tab_team": ["Indulás", "Head out"],
	"tab_garden": ["Kert", "Garden"],
	"tab_tanks": ["Lakókocsi", "Camper"],
	"tab_shop": ["Felszerelés", "Gear"],
	"customize_short": ["Karakter", "Character"],
	"leave_short": ["Kilépés", "Leave"],
	"hk_walk": ["séta", "walk"],
	"hk_run": ["futás", "run"],
	"hk_use": ["használat", "use"],
	"hk_team": ["csapat", "team"],
	"hk_back": ["vissza", "back"],
	"hk_look": ["körülnézek itthon", "look around at home"],
	"hk_buy": ["Megveszem", "Buy it"],
	"nm_lamp_0": ["Régi fejlámpa", "Old headlamp"],
	"nm_lamp_1": ["Erősebb fejlámpa", "Brighter headlamp"],
	"nm_lamp_2": ["Nagy keresőlámpa", "Big searchlight"],
	"nm_lamp_3": ["Hármas fejlámpa", "Triple headlamp"],
	"nm_boots_0": ["Bakancs", "Work boots"],
	"nm_boots_1": ["Gumicsizma", "Rubber boots"],
	"nm_boots_2": ["Szegecselt csizma", "Spiked boots"],
	"nm_boots_3": ["Vadászbakancs", "Duck boots"],
	"nm_coat_1": ["Esőkabát", "Raincoat"],
	"nm_coat_2": ["Hosszú viharkabát", "Long storm coat"],
	"nm_coat_3": ["Viaszolt lovaglókabát", "Waxed duster"],
	"r_holds": ["Belefér", "Holds"],
	"r_walk": ["Járás vele", "Walking with it"],
	"r_reach": ["Eddig ér el", "Reach"],
	"r_pick": ["Egy szedés", "One pick"],
	"r_secs": ["%s mp", "%s s"],
	"r_sweep": ["Egy mozdulattal", "In one go"],
	"r_one": ["1 csiga", "1 snail"],
	"r_round": ["mind %s-en belül", "all within %s"],
	"r_rolls": ["folyamatosan, amíg gurítod", "non-stop while it rolls"],
	"r_beam": ["Ellátsz vele", "Lights up"],
	"r_wide": ["Fénykör", "Beam"],
	"r_speed": ["Tempó", "Pace"],
	"r_mud": ["Tempó a sárban", "Pace in mud"],
	"r_time": ["Ennyivel több idő kint", "Extra time outside"],
	"r_cart_kit": ["Öt üres vödör jár hozzá", "Comes with five empty buckets"],
	"shop_ours": ["A miénk", "Ours"],
	"shop_in_use": ["A miénk, ezzel járunk szedni", "Ours, we pick with it"],
	"shop_first": ["Előbb ez kell: %s", "You need this first: %s"],
	"shop_short": ["Hiányzik %s", "%s short"],
	"shop_tip": ["Mindez a fészerben is ott van: gyalog is megnézheted, és ott is megveheted: [{interact}]", "All of this is in the shed too. You can look at it on foot and buy it there: [{interact}]"],
	"mester_poor_1": ["Ennyiből csak nézelődni lehet. Az viszont ingyen van.", "For that much you can only look. But looking is free."],
	"mester_poor_2": ["Hozzatok még pár kiló csigát, addig félreteszem.", "Bring a few more pounds of snails, I'll put it aside for you."],
	"mester_poor_3": ["Hitelbe utoljára nagyapátok vitt. Láttátok, mi lett belőle.", "The last one to buy on credit was your grandpa. You saw how that went."],
	"your_cart": ["Kiskocsi", "Handcart"],
	"use_tanks": ["[{interact}] A gyűjtemény", "[{interact}] The collection"],
	"use_board": ["[{interact}] Hová menjünk ma éjjel?", "[{interact}] Where to tonight?"],
	"use_shed": ["[{interact}] Felszerelés", "[{interact}] Gear"],
	"use_garden": ["[{interact}] A kert", "[{interact}] The garden"],
	"use_kettle": ["[{interact}] A bogrács", "[{interact}] The chili pot"],
	"mester_ust_1": ["Paprika nélkül ez csak főtt bab. Várd meg, míg terem egy adag az üvegházban.", "Without peppers it's just beans. Wait until the greenhouse has grown some."],
	"mester_ust_2": ["Van paprika? Akkor hozom a babot. Tele hassal a vödör is könnyebb.", "Got peppers? Then I'll fetch the beans. A bucket weighs less on a full belly."],
	"mester_ust_3": ["Rotyog már. Aki nem kever, az nem eszik.", "It's simmering. If you don't stir, you don't eat."],
	"use_mester": ["[{interact}] Walt bácsi, a mester", "[{interact}] Uncle Walt, the handyman"],
	"use_vegh": ["[{interact}] Mr. Pruitt, a végrehajtó", "[{interact}] Mr. Pruitt, the repo man"],
	"use_polgi": ["[{interact}] Dottie, a polgármester", "[{interact}] Dottie, the mayor"],
	"use_boltos": ["[{interact}] Nell boltja", "[{interact}] Nell's store"],
	"vegh_due_1": ["Jó estét. Pruitt, a banktól. A nagyapátok első részlete: %s.", "Good evening. Pruitt, from the bank. Your grandpa's first payment: %s."],
	"vegh_due_2": ["Megint én. A második részlet: %s. Ráérek, de nem egész este.", "Me again. The second payment: %s. I have time, but not all evening."],
	"vegh_due_3": ["Harmadik részlet: %s. Csigában nem fogadom el. Próbálták már.", "Third payment: %s. I do not accept snails. People have tried."],
	"vegh_due_4": ["Negyedik: %s. Eddig még senki nem jutott el nálam.", "Fourth: %s. Nobody has ever got this far with me."],
	"vegh_due_5": ["Ötödik részlet: %s. És kérem, most ne a vödörben. Csúszik.", "Fifth payment: %s. And please, not in the bucket this time. It gets slimy."],
	"vegh_due_6": ["Utolsó előtti: %s. Kezdem megszokni ezt a helyet.", "Next to last: %s. I am getting used to this place."],
	"vegh_due_7": ["Az utolsó részlet: %s. Nem hittem, hogy ezt itt valaha kimondom.", "The last payment: %s. I never thought I would say that here."],
	"vegh_paid_1": ["Köszönöm. Itt a nyugta, ne a csigák mellé tegyétek.", "Thank you. Here is the receipt. Keep it away from the snails."],
	"vegh_paid_2": ["Stimmel. Három éjszaka múlva jövök. Addig aludjatok is.", "Correct. I will be back in three nights. Do get some sleep."],
	"vegh_paid_3": ["Rendben. Jó szedést. Ezt nem tőlem hallottátok.", "In order. Good picking. You did not hear that from me."],
	"vegh_done": ["Ez volt az utolsó. Tudjátok, az én nagyapám is csigázott. A fesztiválra eljövök.", "That was the last one. You know, my grandpa picked snails too. I will come to the festival."],
	"vegh_took_1": ["Sajnálom, ezt lefoglaltam: %s. Kiváltható.", "I am sorry, I had to repossess this: %s. You can buy it back."],
	"vegh_took_2": ["A matricát ne kapargassátok. (%s) Az is lefoglalt.", "Do not pick at the sticker. (%s) That is bank property as well."],
	"vegh_wait": ["Csak nyugodtan. Van nálam szendvics.", "Take your time. I brought a sandwich."],
	"home_head": ["Otthon vár", "Waiting at home"],
	"home_work": ["Walt bácsi műhelye", "Uncle Walt's workshop"],
	"home_can": ["Megfutja: %s", "You can afford: %s"],
	"home_need": ["Következik: %s  ·  még %s kell", "Next: %s  ·  %s to go"],
	"home_vegh": ["Mr. Pruitt, a végrehajtó", "Mr. Pruitt, the repo man"],
	"home_vegh_due": ["Az udvaron vár. %d. részlet: %s", "He is waiting in the yard. Payment %d: %s"],
	"mester_hi_1": ["Na, mi kéne, ha volna?", "So, what would you have, if I had it?"],
	"mester_hi_2": ["Nagyapátok is mindent itt vett. Hitelbe.", "Your grandpa bought everything here too. On credit."],
	"mester_hi_3": ["Nézelődjetek csak. Amit elejtetek, azt megveszitek.", "Have a look around. You drop it, you buy it."],
	"mester_hi_4": ["Vigyázat, frissen festve! Vagy az tavaly volt.", "Careful, wet paint! Or was that last year."],
	"mester_max_1": ["Ennél jobbat nem tudok. Más se.", "I can't make a better one. Neither can anybody else."],
	"mester_max_2": ["Ez már a csúcs. Innen csak a pucolás van.", "That's the top. All that's left is polishing."],
	"mester_buy_1": ["Jó lesz az. Garancia is van rá: ha eltört, eltört.", "That will do nicely. It has a guarantee: if it breaks, it breaks."],
	"mester_buy_2": ["Vigyétek egészséggel! És hozzatok csigát is.", "Take it and good luck! And bring back some snails."],
	"mester_buy_3": ["Olajozni nem kell. Azt a csiga elintézi.", "No need to oil it. The snails will see to that."],
	"mester_buy_4": ["Na, ezt nézzétek! Saját kezem munkája.", "Now look at that! Made with my own hands."],
	"mester_buy_5": ["Kezet rá! Várj, olajos. Na mindegy.", "Shake on it! Wait, it's oily. Never mind."],
	"mester_bucket_1": ["Zománcos vödör. Több fér bele, és szépen koppan benne a csiga.", "An enamel bucket. It holds more, and the snails clink so nicely."],
	"mester_bucket_2": ["Vesszőkosár. Több fér bele, és közben szellőznek is.", "A wicker basket. It holds more, and they get some air."],
	"mester_bucket_3": ["Válltáska zsákvászonból. Ezzel kevesebbet kell a kocsihoz futkosni.", "A burlap shoulder sack. Less running back to the van."],
	"mester_bucket_4": ["Almaszedő táska. Elöl lóg, és mindkét kezed szabad. Az anyósomé volt, de ő csak almát szedett vele.", "An apple picker's bag. It hangs in front and leaves both hands free. It was my mother-in-law's, but she only ever picked apples."],
	"mester_bucket_5": ["Puttony. A hátadon viszed, öt és fél kiló is elfér benne.", "A pack basket. You carry it on your back, and it takes twelve pounds."],
	"mester_bucket_6": ["Tejeskanna, háton. Hét és fél kiló csiga. Tejet ne tegyetek bele többet.", "A milk can for your back. Sixteen pounds of snails. Just don't put milk in it again."],
	"mester_tool_1": ["Csipesz. Nem kell mindenért lehajolni, és gyorsabb is.", "Tongs. You don't have to bend down for everything, and it's quicker."],
	"mester_tool_2": ["Fogókar. Meghúzod a ravaszt, és már fogja is. Fájós derekúaknak találták ki.", "A grabber. Pull the trigger and it's got it. Invented for people with a bad back."],
	"mester_tool_3": ["Szedőkanál. Egy mozdulat, és már a vödörben van.", "A scoop. One move and it is in the bucket."],
	"mester_tool_4": ["Gereblye. Egyszerre többet is összehúz. Nagyapátok esküdött rá.", "A rake. It pulls in several at once. Your grandpa swore by it."],
	"mester_tool_5": ["Merítőháló. Egy suhintás, és a fél rét benne van. Lepkére kicsit nehéz.", "A sweep net. One swing and half the meadow is in it. A bit heavy for butterflies."],
	"mester_tool_6": ["Diószedő henger. Csak tolod magad előtt, a csiga meg beugrik a drótok közé. Diófám nincs, de ez megmaradt.", "A nut gatherer. You just push it along and the snails pop in between the wires. My pecan tree is long gone, but I've still got this."],
	"mester_lamp_1": ["Erősebb fejlámpa. Messzebbről megcsillan benne a csigaház.", "A stronger headlamp. Shells glint in it from further away."],
	"mester_lamp_2": ["Ezzel a toronyóráig ellátsz. Bár az nem jár.", "With this you can see as far as the church clock. Not that it runs."],
	"mester_lamp_3": ["Három lámpa egy pánton. Ha szembenézel vele, nappal van.", "Three lamps on one strap. Look into it and it's daytime."],
	"mester_boots_1": ["Gumicsizma, bordás talppal. Gyorsabb, és a sár se ránt vissza úgy.", "Rubber boots with a ribbed sole. Faster, and the mud lets go sooner."],
	"mester_boots_2": ["Szegecselt talp. Ebben a mocsárban is futsz.", "Spiked soles. In these you can run even in the swamp."],
	"mester_boots_3": ["Vadászbakancs. Lent gumi, fent bőr. A mocsár csak cuppog utána.", "Duck boots. Rubber below, leather above. The swamp just smacks its lips after them."],
	"mester_coat_1": ["Esőkabát. Szárazon tovább bírjátok: harmincöt másodperccel minden éjjel.", "A raincoat. Dry pickers last longer: thirty-five seconds every night."],
	"mester_coat_2": ["Hosszú kabát, vállgallérral. Hetven másodperc ráadás, és fényvisszaverő is.", "A long coat with a cape. Seventy extra seconds, and it reflects light too."],
	"mester_coat_3": ["Viaszolt kabát, bokáig. Száztíz másodperc ráadás. Ebben a vihar is csak időjárás.", "A waxed duster, down to the ankles. A hundred and ten extra seconds. In this a storm is just weather."],
	"debt_next": ["Mr. Pruitt %d éjszaka múlva jön  ·  %d. részlet: %s", "Mr. Pruitt comes in %d nights  ·  payment %d: %s"],
	"debt_next_1": ["Mr. Pruitt a következő éjszaka után jön  ·  %d. részlet: %s", "Mr. Pruitt comes after the next night  ·  payment %d: %s"],
	"debt_due": ["Itt a végrehajtó!  %d. részlet: %s", "The repo man is here!  Payment %d: %s"],
	"debt_due_sub": ["Ha így indultok az éjszakába, elviszi: %s", "If you set out like this, he takes: %s"],
	"debt_due_none": ["Ha így indultok az éjszakába, nő a tartozás.", "If you set out like this, the debt grows."],
	"debt_seized": ["LEFOGLALVA: %s", "REPOSSESSED: %s"],
	"debt_seized_sub": ["Kiváltás: %s. Minden éjszakával drágább.", "To buy it back: %s. It costs more every night."],
	"debt_pay": ["Kifizetem", "Pay him"],
	"debt_redeem": ["Kiváltom", "Buy it back"],
	"seized_note": ["LEFOGLALVA", "REPO'D"],
	"ban_paid_t": ["Részlet kifizetve", "Payment made"],
	"ban_paid": ["%d / %d  ·  Mr. Pruitt három éjszaka múlva jön újra", "%d / %d  ·  Mr. Pruitt will be back in three nights"],
	"ban_free_t": ["Kiváltva!", "Bought back!"],
	"ban_free": ["Újra a tiétek: %s", "Yours again: %s"],
	"ban_took_t": ["LEFOGLALVA", "REPOSSESSED"],
	"ban_took": ["%s  ·  amíg ki nem váltjátok, anélkül kell szedni", "%s  ·  you pick without it until you buy it back"],
	"ban_done_t": ["Nincs több adósság!", "No more debt!"],
	"ban_done": ["Nagyapa háza mostantól a tiétek.", "Grandpa's place is yours now."],
	"tab_village": ["Falu", "Town"],
	"vil_head": ["Snail Hollow  ·  %d / %d javítás kész. Minden javítás után hazajön valaki, és kigyullad egy ablak.", "Snail Hollow  ·  %d / %d repairs done. After every repair somebody comes home and a window lights up."],
	"v_lampak": ["Utcalámpák", "Street lights"],
	"v_lampak_d": ["Fény a főutcán: a szarvas nem mer bejönni, a csiga viszont igen, és messziről hazatalálsz.", "Light on Main Street: the deer won't dare come in, the snails will, and you can find your way home from afar."],
	"v_ora": ["Toronyóra", "Church clock"],
	"v_ora_d": ["A harang jelzi, mennyi van még az éjszakából, és a harangozó a kedvetekért fél perccel később üti az utolsót.", "The bell tells how much of the night is left, and for your sake the ringer strikes the last one half a minute late."],
	"v_malom": ["Vízimalom", "Watermill"],
	"v_malom_d": ["Megint őröl: a korpát kiszórják a földek szélére, és a csigák egyhatoddal nehezebbre híznak rajta.", "It grinds again: the bran goes out along the edge of the fields, and the snails grow a sixth heavier on it."],
	"v_bolt": ["A bolt", "The store"],
	"v_bolt_d": ["Nell hazajön és kinyit: kávé, kolomp és szöges talp, mindig egy éjszakára.", "Nell comes home and opens up: coffee, a cowbell and spiked soles, each for one night."],
	"v_viztorony": ["Víztorony", "Water tower"],
	"v_viztorony_d": ["Megint áll benne a víz: száraz éjszakán mennek a locsolók a réteken, és úgy jön elő a csiga, mintha esne.", "There's water in it again: on dry nights the sprinklers run all over the meadows, and the snails come out as if it were raining."],
	"v_radio": ["Rádióállomás", "Radio station"],
	"v_radio_d": ["Minden este bemondja, mit ér a csiga, és ha már az egész völgy hallotta, Earl sem fizethet kevesebbet: 8%-kal többet kaptok. Az időjárást is megmondja előre.", "Every night it reads out what snails are worth, and once the whole valley has heard it, Earl can't pay any less: 8% more for you. It also says what weather is coming."],
	"v_szinpad": ["Színpad", "The stage"],
	"v_szinpad_d": ["Nagyapa utolsó kívánsága: legyen még egy Csigafesztivál. Ehhez kell egy színpad a térre.", "Grandpa's last wish: one more Snail Festival. That takes a stage on the square."],
	"v_first": ["Előbb a többi", "The others first"],
	"v_done": ["Kész", "Done"],
	"polgi_hi_1": ["Végre valaki! Dottie vagyok, a polgármester. Meg a postás.", "Somebody at last! I'm Dottie, the mayor. And the mail carrier."],
	"polgi_hi_2": ["Régen ezren jöttek a fesztiválra. Most két ablak ég, abból egy a tévé.", "A thousand people used to come to the festival. Now two windows are lit, and one of them is a TV."],
	"polgi_hi_3": ["Nagyapátok azt mondta, ti majd rendbe hozzátok. Én hittem neki.", "Your grandpa said you would fix it up. I believed him."],
	"polgi_hi_4": ["A falu kasszája? Egy befőttesüveg. Kettő, ha visszahozzák a másikat.", "The town budget? One mason jar. Two, if they bring back the other."],
	"polgi_lampak": ["Sötétben a postás is belelép a kútba. Pedig a postás én vagyok.", "In the dark even the mail carrier walks into the pump. And that's me."],
	"polgi_ora": ["Ezen az órán 1987 óta 22 óra 36 van. Nálunk nem lehet elkésni.", "That clock has said 10:36 since 1987. Nobody is ever late here."],
	"polgi_malom": ["Amos azt mondja, csak egy szög hiányzik a kerékből. Tizenöt éve ezt mondja.", "Amos says the wheel is only missing one nail. He's been saying so for fifteen years."],
	"polgi_bolt": ["Nell a lányánál lakik a városban. Egy szóra hazajönne.", "Nell lives with her daughter in the city. One word and she'd come home."],
	"polgi_viztorony": ["Az a torony '91 óta nem látott vizet. Galambot annál többet.", "That tower hasn't seen water since '91. It has seen a lot of pigeons."],
	"polgi_radio": ["Amikor kidőlt az antenna, egy hétig észre se vettük. A műsorvezető amúgy is lassan beszélt.", "When the mast came down, nobody noticed for a week. The host always was a slow talker."],
	"polgi_szinpad": ["A régi színpadon még nagyapátok táncolt. Azóta csak a szú.", "Your grandpa danced on the old stage. Since then only the termites have."],
	"polgi_ok": ["Ez már kész, hála nektek. Nézzétek, milyen szép!", "That one is done, thanks to you. Look how lovely it is!"],
	"who_mester": ["Walt bácsi", "Uncle Walt"],
	"who_vegh": ["Mr. Pruitt", "Mr. Pruitt"],
	"who_polgi": ["Dottie", "Dottie"],
	"who_boltos": ["Nell, a boltos", "Nell, the storekeeper"],
	"polgi_got_lampak": ["Nézzétek! Ezer éve nem láttam este a saját cipőmet.", "Look at that! I haven't seen my own shoes at night for ages."],
	"polgi_got_ora": ["Jár! Végre nem mindig 22 óra 36 van.", "It runs! At last it isn't always 10:36."],
	"polgi_got_malom": ["Forog! Amos megtalálta a szöget. A zsebében volt.", "It's turning! Amos found the nail. It was in his pocket."],
	"polgi_got_bolt": ["Nell már söpri a küszöböt. Lassan falu lesz ez!", "Nell is sweeping her doorstep already. This is turning into a town!"],
	"polgi_got_viztorony": ["Halljátok? Megy föl a víz! A galamboknak már szóltam.", "Hear that? The water's going up! I've already told the pigeons."],
	"polgi_got_radio": ["Adásban vagyunk! A reggeli műsor délben kezdődik. Addigra ér oda a mikrofonhoz.", "We're on the air! The morning show starts at noon. That's when he reaches the microphone."],
	"polgi_got_szinpad": ["Színpad! Nagyapátok most sírna. Én is, de festve vagyok.", "A stage! Your grandpa would be crying. So would I, but I'm wearing makeup."],
	"air_price_1": ["Itt a W-SLOW, 88,8. A csiga ma este: %s. Hallottad, Earl. Az egész völgy hallotta.", "This is W-SLOW, 88.8. Snails tonight: %s. You heard it, Earl. So did the whole valley."],
	"air_price_2": ["W-SLOW, a völgy leglassabb rádiója. Tőzsdehírek. Csiga: %s. Más nincs.", "W-SLOW, the slowest station in the valley. The markets. Snails: %s. That was the markets."],
	"air_price_3": ["Ez itt a W-SLOW. Bocsánat a szünetért, felfelé kellett másznom. Csiga: %s.", "This is W-SLOW. Sorry for the pause, it was uphill. Snails are at %s."],
	"air_storm": ["Időjárás: vihar jön a hegy felől. Néhány csiga világítani fog. Nem a rádiótól van.", "The weather: a storm is coming over the hill. Some of the snails will glow. That's not from the radio."],
	"air_fog": ["Időjárás: köd jön. Ha valami fehér mászik a fűben, az nem zsebkendő.", "The weather: fog is coming. If something white is crawling in the grass, it isn't a napkin."],
	"air_shower": ["Időjárás: mindjárt zápor. Vigyetek üres vödröt, de ne a víznek.", "The weather: a shower any minute now. Bring an empty bucket, and not for the water."],
	"air_dry": ["Időjárás: nekem kicsit száraz. Mennek a locsolók. Köszönjük, víztorony.", "The weather: a little dry for my taste. The sprinklers are on. Thank you, water tower."],
	"air_song": ["És most egy szám. Hosszú.", "And now a song. It's a long one."],
	"ban_mended_t": ["Kész van!", "Fixed!"],
	"kit_head": ["Nell boltja  ·  a következő éjszakára", "Nell's store  ·  for the next night"],
	"k_tea": ["Egy termosz kávé", "A thermos of coffee"],
	"k_tea_d": ["Melegen tart: egész éjjel gyorsabban mozogtok.", "Keeps you warm: everybody moves faster all night."],
	"k_kolomp": ["Kolomp a vödrökre", "Cowbells for the buckets"],
	"k_kolomp_d": ["Ha a szarvas elvisz egyet, hallani fogjátok, merre jár. Meg is ijed tőle, és hamarabb elejti.", "If the deer runs off with one, you'll hear where it is. The noise scares it, so it drops it sooner."],
	"k_talp": ["Szöges talpak", "Spiked soles"],
	"k_talp_d": ["Egész éjjel senki nem csúszik el a sárban.", "Nobody slips in the mud all night."],
	"kit_ready": ["Megvan", "Got it"],
	"boltos_hi_1": ["Jöjjenek csak! Friss kávé, régi termosz.", "Come in, come in! Fresh coffee, old thermos."],
	"boltos_hi_2": ["Fánk csak reggel. De ti olyankor alszotok.", "Donuts only in the morning. But that's when you sleep."],
	"boltos_buy_1": ["Vigyétek csak. A termoszt hozzátok vissza!", "There you go. Bring the thermos back!"],
	"boltos_buy_2": ["Jó éjszakát! Mármint jó munkát.", "Good night! I mean, good hunting."],
	"lettuce_n": ["%d fej saláta", "%d lettuce"],
	"start_at": ["Indulás: %s · %s", "Head out: %s · %s"],
	"places": ["Helyszínek", "Places"],
	"chosen": ["Kiválasztva", "Chosen"],
	"choose": ["Ide megyünk", "Go here"],
	"open_for": ["Megnyitás · %s", "Open · %s"],
	"map_first": ["Előbb: %s", "First: %s"],
	"map_szel": ["Szélkerék-rét", "Windmill Meadow"],
	"map_szel_d": ["Kaszáló az erdő szélén, árokkal, szélkerékkel és a felvásárló furgonjával.", "A meadow at the edge of the woods with a ditch, a windmill and the buyer's van."],
	"map_to": ["Alsóvölgy, tópart", "Lower Valley, lakeside"],
	"map_to_d": ["Tó csónakkal, vízimalom, egy régi erőd és a régi vasút, rajta a hajtány.", "A lake with a boat, a watermill, an old fort and the old railroad with its handcar."],
	"map_erdo": ["Öreg bükkös", "Old Beech Woods"],
	"map_erdo_d": ["Hatalmas bükkök, patak, mohás rönkök. Sötétebb, de több itt a csiga, és csigakirály is akadhat.", "Huge beeches, a creek and mossy logs. Darker, but more snails, and maybe a snail king."],
	"map_mocsar": ["Nádas-mocsár", "Cattail Swamp"],
	"map_mocsar_d": ["Pallóút a nád között, köd és békakoncert. A tocsogók szélén vízi ritkaságok élnek.", "A boardwalk through the cattails, mist and frog song. Rare water snails live at the pools."],
	"map_pince": ["Csempészpince", "Bootleggers' Cellar"],
	"map_pince_d": ["Boltíves, nyirkos folyosók, egy régi szeszfőzde és egy barlang az erdőőrház alatt. Ha megvettétek, a rom csapóajtaján bármelyik éjszaka le- és feljárhattok.", "Damp vaulted passages, an old still and a cave under the ranger cabin. Once it's yours, the trapdoor in the ruin is open every night: go down and come up as you like."],
	"map_bazis": ["Csigabázis", "Snail HQ"],
	"sign_falu": ["Falu", "Town"],
	"sign_ret": ["Kaszáló", "Meadow"],
	"sign_hegy": ["Szőlőhegy", "Vineyard Hill"],
	"sign_kut": ["Szélkerék", "Windmill"],
	"sign_vad": ["VADKERÍTÉS\nBelépés csak engedéllyel!", "DEER FENCE\nEntry by permit only!"],
	"sign_nev": ["SNAIL HOLLOW", "SNAIL HOLLOW"],
	"sign_lakos": ["37 lakos  ·  csiga: megszámlálhatatlan", "pop. 37  ·  snails: lost count"],
	"sh_eye": ["Csigaszem", "Snail-eye"],
	"sh_lure": ["Csalogató", "Lurecap"],
	"sh_feather": ["Pihelépés", "Featherstep"],
	"sh_rain": ["Esőhívás", "Raincaller"],
	"shd_eye": ["%d másodpercig a közeli csigák halványan világítanak, a fűben is.", "For %d seconds snails nearby glow faintly, even down in the grass."],
	"shd_lure": ["%d másodpercig előbújnak körülötted a csigák, és feléd másznak.", "For %d seconds snails come out around you and crawl your way."],
	"shd_feather": ["%d másodpercig pihekönnyű a lépted: nem taposol el csigát, és nem bújnak el előled.", "For %d seconds you step light as a feather: you can't squash a snail and they don't hide from you."],
	"shd_rain": ["%s esőt hívott! %d másodpercig zuhog, és több csiga bújik elő.", "%s called the rain! For %d seconds it pours and more snails come out."],
	"eat_shroom": ["[{interact}] %s megevése", "[{interact}] Eat the %s"],
	"shroom_small": ["%s: még kicsi, esőben megnő", "%s: still small, it grows in the rain"],
	"hint_shroom": ["A játék gombái kitaláltak. A valóságban soha ne egyél olyan gombát, amit szakértő nem ismert fel biztosan!", "The mushrooms in this game are made up. In real life never eat a mushroom an expert hasn't identified for sure!"],
	"use_hatch": ["[{interact}] Le a pincébe", "[{interact}] Down into the cellar"],
	"use_hatch_up": ["[{interact}] Fel a romhoz", "[{interact}] Up to the ruin"],
	"use_hatch_shut": ["[{interact}] Lelakatolt csapóajtó", "[{interact}] Padlocked trapdoor"],
	"hint_hatch": ["Le van lakatolva. A pincét otthon, az Indulás lapon nyithatjátok meg: %s.", "It's padlocked. You can open up the cellar at home, on the Head out page: %s."],
	"hint_hatch_far": ["Le van lakatolva.", "It's padlocked."],
	"garden_info": ["Saláta a fészerben: %d fej (+%d éjszakánként). Minden tartott csiga (most %d) egy fejet eszik meg egy éjszaka alatt, a jóllakott párokból kicsinyek kelnek.", "Lettuce in the shed: %d (+%d a night). Each kept snail (now %d) eats one a night, and fed pairs have young."],
	"g_bed": ["Veteményes ágyás", "Lettuce bed"],
	"g_bed_d": ["+4 fej saláta éjszakánként. Etetni és csalinak: éjszaka [{bait}] leteszed, és előmásznak rá.", "+4 lettuce a night. Food for the tanks, and bait: put one down at night with [{bait}] and they come crawling."],
	"g_barrel": ["Esővízgyűjtő hordó", "Rain barrel"],
	"g_barrel_d": ["+3 fej saláta, és esővíz a locsolókannába: [{water}] megöntözöd a füvet, és a csiga azt hiszi, esik.", "+3 lettuce, and rainwater for the can: water the grass with [{water}] and the snails think it's raining."],
	"g_compost": ["Komposztáló", "Compost heap"],
	"g_compost_d": ["Giliszta a süninek: nem eszi többé a csigát, hanem kiszagolja nektek a ritkákat. A tartott csigák is többet érnek.", "Worms for the hedgehog: it stops eating snails and sniffs out the rare ones for you. Kept snails are worth more, too."],
	"g_glass": ["Üvegház", "Greenhouse"],
	"g_glass_d": ["+6 fej saláta, kétszer annyi kicsinye lesz a csigáknak, és minden éjszakára egy adag paprika a bográcsba.", "+6 lettuce, twice as many young, and enough peppers for a pot of chili every night."],
	"g_pumpkins": ["Tökágyás", "Pumpkin patch"],
	"g_pumpkins_d": ["+8 fej salátát érő tök éjszakánként. A csiga ezt is megeszi, belülről kifelé.", "+8 lettuce's worth of pumpkin a night. Snails eat that too, from the inside out."],
	"g_ranch": ["Csigafarm", "Snail ranch"],
	"g_ranch_d": ["Saját csigák, akik maguktól híznak: minden reggel ennyit visz el belőlük Earl a napi áron: %s.", "Snails of your own that fatten up by themselves: every morning Earl takes this much of them at the day's price: %s."],
	"garden_why": ["Ami itt terem, az éjszaka dolgozik nektek.", "What grows here works for you at night."],
	"k_paprikas": ["Chilis bab a bográcsban", "Campfire chili"],
	"k_paprikas_d": ["Tele hassal többet bírtok: egy éjszakán át negyedével több fér a vödrötökbe. Van hozzá paprika: %d adag.", "A full belly carries more: for one night you can all carry a quarter more. Peppers in store: %d."],
	"k_cook": ["Megfőzöm", "Cook it"],
	"k_cooked": ["Rotyog", "Simmering"],
	"t_paprika": ["Üvegház: +1 adag paprika", "Greenhouse: +1 helping of peppers"],
	"tanks_info": ["Terráriumok: %d / %d hely  ·  Akvárium: %d / %d hely", "Terrariums: %d / %d places  ·  Aquarium: %d / %d places"],
	"tanks_empty": ["Még nincs ritka csigátok. Éjszaka figyeljetek a különös példányokra: albínó, balra csavarodó, vízi fajok… A ritkát nem a vödörbe teszed: hazakerül a lakókocsiba, egy terráriumba.", "No rare snails yet. Watch for odd ones at night: albino, left-coiled, water snails… A rare one does not go in the bucket: it comes home to a tank in the camper."],
	"in_water": ["vízi csiga", "water snail"],
	"on_land": ["szárazföldi", "land snail"],
	"sell_for": ["Eladás · %s", "Sell · %s"],
	"new_tank": ["Új terrárium", "New terrarium"],
	"new_tank_d": ["+4 hely a szárazföldi ritkaságoknak.", "+4 places for rare land snails."],
	"new_aqua": ["Akvárium", "Aquarium"],
	"new_aqua_d": ["4 hely a vízi csigáknak: mocsárcsiga, tányércsiga.", "4 places for water snails: pond snail, ramshorn."],
	"loading": ["Úton…", "On the way…"],
	"to_base": ["Haza", "Home"],
	"t_found": ["Ritka lelet: %s (%s)", "Rare find: %s (%s)"],
	"t_rare_sold": ["Gyűjtőnek eladva, nem fért el: %d", "Sold to a collector, no room: %d"],
	"t_ranch": ["Csigafarm: %s", "Snail ranch: %s"],
	"t_harvest": ["Kert: +%d saláta", "Garden: +%d lettuce"],
	"t_born": ["Kicsinyek: %d", "Young: %d"],
	"t_hungry": ["Éhes csiga: %d", "Hungry snails: %d"],
	"rare_t": ["Ritka csiga: %s!", "Rare snail: %s!"],
	"rare_sub": ["%s találta · kb. %s · hazavisszük a bázisra", "%s found it · about %s · it goes home to the base"],
	"sp_albino": ["Albínó éti csiga", "Albino Roman snail"],
	"sp_lefty": ["Csigakirály (balra csavarodó)", "Snail king (left-coiled)"],
	"sp_pond": ["Nagy mocsárcsiga", "Great pond snail"],
	"sp_ram": ["Vörös tányércsiga", "Red ramshorn"],
	"sp_glass": ["Pincei üvegcsiga", "Cellar glass snail"],
	"sp_golden": ["Aranycsiga", "Golden Snail"],
	"sp_glow": ["Világító csiga", "Glowing snail"],
	"sp_ghost": ["Szellemcsiga", "Ghost snail"],
	"pk_glow": ["Csak viharban bújik elő.", "It only comes out in a storm."],
	"pk_ghost": ["Csak ködben jár.", "It only walks in the fog."],
	"pk_albino": ["Amíg nálatok lakik: a fejlámpák negyedével messzebb világítanak.", "While it lives with you: your headlamps reach a quarter farther."],
	"pk_lefty": ["Amíg nálatok lakik: kétszer olyan gyakran bukkantok ritka csigára.", "While it lives with you: you come across rare snails twice as often."],
	"pk_pond": ["Amíg nálatok lakik: a sár feleannyira sem fog vissza.", "While it lives with you: mud slows you down only half as much."],
	"pk_ram": ["Amíg nálatok lakik: kürtszó figyelmeztet, ha a szarvas mögötted ólálkodik.", "While it lives with you: a little horn warns you when the deer sneaks up behind you."],
	"pk_glass": ["Amíg nálatok lakik: olyan halkan jártok, hogy a csigák nem húzódnak be tőletek.", "While it lives with you: you walk so softly that the snails don't pull in."],
	"pk_golden": ["Amíg nálatok lakik: Earl tíz százalékkal többet fizet.", "While it lives with you: Earl pays ten percent more."],
	"tanks_why": ["A legtöbb ritka fajta tud valamit. Ha eladjátok az utolsót, elfelejtitek ti is.", "Most rare kinds know a trick. Sell the last one and you forget it too."],
	# customiser
	"c_skin": ["Bőrszín", "Skin"],
	"c_hair": ["Haj", "Hair"],
	"c_hair_color": ["Hajszín", "Hair color"],
	"c_eyes": ["Szem", "Eyes"],
	"c_nose": ["Orr", "Nose"],
	"c_mouth": ["Száj", "Mouth"],
	"c_brows": ["Szemöldök", "Brows"],
	"c_fh": ["Arcszőrzet", "Facial hair"],
	"c_hat": ["Kalap", "Hat"],
	"c_hat_color": ["Kalap színe", "Hat color"],
	"c_top": ["Felső", "Top"],
	"c_top_color": ["Felső színe", "Top color"],
	"c_bottom": ["Nadrág", "Pants"],
	"c_bottom_color": ["Nadrág színe", "Pants color"],
	"c_feet": ["Lábbeli", "Shoes"],
	"c_feet_color": ["Lábbeli színe", "Shoe color"],
	"c_acc": ["Kiegészítő", "Extra"],
	"o_gondor": ["göndör", "curly"], "o_oldalt": ["oldalra fésült", "side part"], "o_copf": ["copf", "ponytail"],
	"o_konty": ["konty", "bun"], "o_tuske": ["tüsi", "spiky"], "o_kopasz": ["kopasz", "bald"],
	"o_almos": ["álmos", "sleepy"], "o_nyugodt": ["nyugodt", "calm"], "o_eber": ["éber", "wide awake"],
	"o_krumpli": ["krumpliorr", "potato"], "o_gomb": ["gomborr", "button"], "o_hosszu": ["hosszú", "long"],
	"o_mosoly": ["mosoly", "smile"], "o_vigyor": ["vigyor", "grin"], "o_o": ["csodálkozó", "surprised"],
	"o_vastag": ["vastag", "bushy"], "o_vekony": ["vékony", "thin"], "o_nincs": ["nincs", "none"],
	"o_bajusz": ["bajusz", "mustache"], "o_szakall": ["szakáll", "beard"], "o_kecske": ["kecskeszakáll", "goatee"],
	"o_kalap": ["kalap", "felt hat"], "o_cowboy": ["cowboykalap", "cowboy hat"], "o_trucker": ["kamionos sapka", "trucker cap"], "o_sapka": ["kötött sapka", "beanie"], "o_baseball": ["baseballsapka", "cap"],
	"o_eso": ["esőkalap", "rain hat"], "o_svajci": ["svájcisapka", "beret"],
	"o_esokabat": ["esőkabát", "raincoat"], "o_triko": ["trikó", "tank top"], "o_pulcsi": ["kapucnis pulcsi", "hoodie"],
	"o_ing": ["flanelling", "flannel shirt"], "o_melleny": ["láthatósági mellény", "hi-vis vest"],
	"o_farmer": ["farmer", "jeans"], "o_rovid": ["rövidnadrág", "shorts"], "o_kertesz": ["kertésznadrág", "dungarees"],
	"o_gumicsizma": ["gumicsizma", "rubber boots"], "o_szandal": ["szandál zoknival", "sandals with socks"], "o_cipo": ["edzőcipő", "trainers"],
	"o_szemuveg": ["szemüveg", "glasses"], "o_hatizsak": ["hátizsák", "backpack"], "o_sal": ["sál", "scarf"],
}

const RANKS := [
	["Kezdő csigász", "Rookie Picker"], ["Esőjáró", "Rain Walker"], ["Fejlámpás", "Headlamp Hero"],
	["Bokorfésű", "Bush Comber"], ["Sárdagasztó", "Mud Stomper"], ["Csigasuttogó", "Snail Whisperer"],
	["Vödörkirály", "Bucket King"], ["Holdfényes", "Moonlighter"], ["Viharvadász", "Storm Chaser"],
	["Házgyűjtő", "Shell Collector"], ["Nyálkamester", "Slime Master"], ["Éjféli bagoly", "Midnight Owl"],
	["Csigacowboy", "Snail Wrangler"], ["A völgy hőse", "Hollow Hero"], ["Csigabáró", "Snail Baron"],
	["A tavasz ura", "Lord of Spring"],
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if args.has("--trace_start"):
		_trace_at = 0
	trace("engine up")
	real_start = DisplayServer.get_name() != "headless" and (args.is_empty() or args.has("--splash"))
	get_tree().auto_accept_quit = false          # the window's cross goes through quit() as well
	_setup_input()
	var came := _bring_over()
	load_settings()
	if came:
		_settle_in()
	_first_quality()
	_crash_check()
	if real_start:
		guard.begin(plain, String(settings.quality))
		_test_hang(args)
	apply_keys()
	load_lang(settings.lang)
	# the title font has no ő, ű or Polish letters: those come from the body font
	var title: FontFile = load("res://assets/fonts/Fredoka.ttf")
	title.fallbacks = [load("res://assets/fonts/Nunito.ttf")]
	load_game()
	load_awards()
	if not _tut_known:
		# someone who has played before this version doesn't need the first night explained
		settings.tutorial_done = total_kg > 2.0 or night > 1 or season > 1
		save_settings()
	_story_live = true
	var names := ["crunch", "pick", "plop", "clink", "slide", "click", "coin", "chime", "scale", "thunder", "owl", "switch",
		"rain_loop", "frogs_loop", "crickets_loop", "hog_sniff", "hog_huff", "hog_munch", "deer_twig", "deer_bark", "deer_thud", "drip1", "drip2", "drip3", "pop", "sizzle", "hammer", "drill", "tarp", "horn",
		"bell", "heron", "zap", "locked", "gate", "paper_open", "paper_shut", "dog1", "dog2", "watering", "stew_loop",
		"kolomp1", "kolomp2", "kolomp3", "salata", "ragcsal", "kurt", "szuszog", "petarda_fel", "petarda1", "petarda2", "petarda3", "fenykep",
		"fall_slip", "fall_seat", "fall_back", "fall_up", "locsolo_loop", "radio_szignal", "bike_stand",
		"bird_up", "bird_down", "peent", "peck"]
	for on: String in Player.STEPS:
		for i: int in Player.STEPS[on]:
			names.append("step_%s%d" % [on, i + 1])
	for n: String in names + ["levelup", "goal", "sold", "arany_loop", "arany_vege", "taps_loop"]:
		for ext in ["wav", "ogg"]:
			var path := "res://assets/sounds/%s.%s" % [n, ext]
			if ResourceLoader.exists(path):
				_files[n] = path
				_unread.append(n)
				break
	# the studio card's own two are wanted at once
	for n in ["pop", "sizzle"]:
		sound(n)
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_setup_music()
	if settings.look.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		settings.look = CharRig.random_look(rng)
	if String(settings.name).strip_edges() == "":
		var nrng := RandomNumberGenerator.new()
		nrng.randomize()
		settings.name = CharRig.fitting_name(settings.look, nrng)
	pace = Pace.new()
	add_child(pace)
	apply_settings()
	trace("Game ready")

## Whatever has not been read yet comes in a little at a time.
func _process(_dt: float) -> void:
	var all_in := real_start and Splash.card != null or read_sounds(3)
	if all_in and guard.gone() and _unread.is_empty():
		set_process(false)

func t(key: String) -> String:
	var pair: Array = TXT.get(key, [key, key])
	return keys_in(pick(pair, key))

## What is painted on a sign stays in the language of the place.
func en(key: String) -> String:
	return String((TXT.get(key, [key, key]) as Array)[1])

## The same with a number in it.
func tn(key: String, n: int) -> String:
	return one(t(key) % n, n)

## One is "1 snail" in English, not "1 snails".
func one(s: String, n: int) -> String:
	if n == 1 and String(settings.lang) != "hu":
		for w: String in ["snail", "bucket", "player"]:
			s = s.replace("1 %ss" % w, "1 " + w)
	return s

## The text of a [Hungarian, English] pair in the current language. Other languages look the
## English text (or the key, when given) up in their file, and fall back to English.
func pick(pair: Array, key := "") -> String:
	var lang := String(settings.lang)
	if lang == "hu":
		return pair[0]
	if lang == "en" or not _lang_extra.has(lang):
		return pair[1]
	var d: Dictionary = _lang_extra[lang]
	if key != "" and d.has(key):
		return d[key]
	return d.get(pair[1], pair[1])

## Puts the player's own keys in for {interact}, {lamp}, {move} and the like.
func keys_in(text: String) -> String:
	if text.find("{") < 0:
		return text
	for a in REBIND:
		var tok := "{%s}" % a
		if text.find(tok) >= 0:
			text = text.replace(tok, key_label(a))
	if text.find("{move}") >= 0:
		var m := [key_label("move_forward"), key_label("move_left"), key_label("move_back"), key_label("move_right")]
		text = text.replace("{move}", "WASD" if "".join(m) == "WASD" else "/".join(m))
	text = text.replace("{pause}", "Esc")
	return text

func key_code(action: String) -> int:
	var k = settings.keys.get(action, REBIND.get(action, KEY_NONE))
	return int(k)

## How the key bound to an action is written on this keyboard.
func key_label(action: String) -> String:
	if action == "pause":
		return "Esc"                    # this one can't be changed
	var k := key_code(action)
	if k == KEY_NONE:
		return "-"
	var shown := DisplayServer.keyboard_get_keycode_from_physical(k) if DisplayServer.get_name() != "headless" else k
	var label := OS.get_keycode_string(shown)
	if label == "":
		label = OS.get_keycode_string(k)
	if k == KEY_CTRL:
		label = "Ctrl"
	return label

## Binds the player's keys: the chosen key for each action, plus the arrows / C as spares where
## they aren't taken by something else.
func apply_keys() -> void:
	var used := {}
	for a in REBIND:
		used[key_code(a)] = true
	for a in REBIND:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for ev in InputMap.action_get_events(a):
			if ev is InputEventKey:
				InputMap.action_erase_event(a, ev)
		var ek := InputEventKey.new()
		ek.physical_keycode = key_code(a) as Key
		InputMap.action_add_event(a, ek)
		if KEY_ALT.has(a) and not used.has(KEY_ALT[a]):
			var e2 := InputEventKey.new()
			e2.physical_keycode = KEY_ALT[a] as Key
			InputMap.action_add_event(a, e2)

## Sets an action's key; whatever had that key before gets this action's old key.
func bind_key(action: String, k: int) -> void:
	var old := key_code(action)
	for a in REBIND:
		if a != action and key_code(a) == k:
			settings.keys[a] = old
	settings.keys[action] = k
	apply_keys()
	save_settings()

func reset_keys() -> void:
	settings.keys = {}
	apply_keys()
	save_settings()

func lang_index() -> int:
	for i in LANGS.size():
		if LANGS[i][0] == settings.lang:
			return i
	return 0

func set_lang(code: String) -> void:
	settings.lang = code
	load_lang(code)
	save_settings()

## Languages that write 1,5 kg rather than 1.5 kg, and what they put between thousands.
const _COMMA_LANGS := {"hu": " ", "de": ".", "es": ".", "fr": " ", "pl": " "}

func _decimal(s: String) -> String:
	return s.replace(".", ",") if _COMMA_LANGS.has(String(settings.lang)) else s

func load_lang(code: String) -> void:
	if code == "hu" or code == "en" or _lang_extra.has(code):
		return
	var path := "res://assets/lang/%s.json" % code
	if not FileAccess.file_exists(path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) == TYPE_DICTIONARY:
		_lang_extra[code] = d

func opt(val: String) -> String:
	return t("o_" + val)

# --- calendar -------------------------------------------------------------------------------

func nights_in_season() -> int:
	return int(floor(SEASON_DAYS / NIGHT_STEP)) + 1

## Days after 1 April for a night of the season.
func night_offset(n: int) -> int:
	return mini(SEASON_DAYS, int(round((n - 1) * NIGHT_STEP)))

func date_text(n := -1) -> String:
	if n < 0:
		n = night
	var d := night_offset(n)
	var month := 0
	var day := d + 1
	if day > 30:
		day -= 30
		month = 1
		if day > 31:
			day -= 31
			month = 2
	var fmt := t("date_fmt")
	if fmt.find("{m}") >= 0:
		# a language file may put the day first: "{d} de {m}"
		return fmt.replace("{m}", pick(MONTHS[month])).replace("{d}", str(day))
	return fmt % [pick(MONTHS[month]), day]

func season_over() -> bool:
	return night > nights_in_season()

## The weather of a night: base rain 0..1, whether a shower comes, and the price.
func night_info(n := -1, s := -1) -> Dictionary:
	if n < 0:
		n = night
	if s < 0:
		s = season
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(n, s * 101 + 7))
	var rain := rng.randf_range(0.15, 0.85)
	var shower := rng.randf() < 0.55
	var shower_at := rng.randf_range(0.3, 0.65)
	var price_mult := rng.randf_range(0.88, 1.15) * (1.0 + 0.15 * (s - 1))
	# early in the season the price is a bit higher, the snails are bigger
	price_mult *= 1.08 - 0.12 * float(night_offset(n)) / SEASON_DAYS
	if village.has("radio"):
		price_mult *= Village.RADIO_K          # everybody hears on the radio what snails are worth
	var price := int(round(BASE_PRICE * price_mult / 10.0)) * 10
	var info := {"rain": rain, "shower": shower, "shower_at": shower_at, "price": price, "seed": rng.randi()}
	info.merge(_sky_of(n, s))
	return info

## In every four nights from the second one on there is a thunderstorm and there is a fog, each on a night
## of its own. sky: "", "storm" or "fog"; sky_at, sky_to: from when till when (0 dusk .. 1 midnight).
func _sky_of(n: int, s: int) -> Dictionary:
	if n < 2:
		return {"sky": ""}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i((n - 2) / 4, s * 31 + 5))
	var four := ["storm", "fog", "", ""]
	for i in range(3, 0, -1):
		var j := rng.randi_range(0, i)
		var x: String = four[i]
		four[i] = four[j]
		four[j] = x
	var at := rng.randf_range(0.20, 0.34)
	return {"sky": four[(n - 2) % 4], "sky_at": at, "sky_to": at + 0.48}

# --- money and levels --------------------------------------------------------------------------

## Money is counted in cents and told in dollars; the cents only when there are any.
func fmt_money(n: float) -> String:
	var all := int(round(absf(n)))
	var s := str(all / 100)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = String(_COMMA_LANGS.get(String(settings.lang), ",")) + out
	if all % 100 != 0:
		out += _decimal(".%02d" % (all % 100))
	return ("-$" if n < 0 else "$") + out

const LB := 2.20462
const FT := 3.28084

## Those who play it in English think in pounds and feet, everybody else in kilograms and metres.
func pounds() -> bool:
	return String(settings.lang) == "en"

func fmt_kg(kg: float) -> String:
	return _decimal("%.2f" % (kg * LB)) + " lb" if pounds() else _decimal("%.2f" % kg) + " kg"

## A round weight, for tasks and labels: "4.5 lb", "2 kg".
func fmt_weight(kg: float) -> String:
	return _num(snappedf(kg * LB, 0.1)) + " lb" if pounds() else _num(snappedf(kg, 0.1)) + " kg"

## What one or two snails weigh, from grams: "4.9 oz", "138 g".
func fmt_small(g: float) -> String:
	if not pounds():
		return "%d g" % roundi(g)
	var oz := g * LB * 0.016
	return "%.1f oz" % oz if oz < 15.95 else fmt_kg(g * 0.001)

## What a pound (or a kilogram) costs.
func fmt_price(per_kg: float) -> String:
	return fmt_money(per_kg / LB) + " / lb" if pounds() else fmt_money(per_kg) + " / kg"

## How far off something is, for signs that change as one walks: whole metres, or round feet.
func fmt_far(m: float) -> String:
	return "%d ft" % (roundi(m * FT / 5.0) * 5) if pounds() else "%d m" % int(m)

func fmt_len(m: float, digits := 0) -> String:
	return _decimal(("%.*f" % [digits, m * FT])) + " ft" if pounds() else _decimal("%.*f" % [digits, m]) + " m"

## How big a snail is.
func fmt_mm(mm: float) -> String:
	return _decimal("%.1f" % (mm / 25.4)) + " in" if pounds() else "%d mm" % roundi(mm)

func fmt_speed(ms: float) -> String:
	return _decimal("%.1f" % (ms * 2.23694)) + " mph" if pounds() else _decimal("%.1f" % ms) + " m/s"

## What there is for the snails with so many players about (now, if n is left out): see TEAM_K.
func team_k(n := -1) -> float:
	return float(TEAM_K[clampi(n if n > 0 else Net.players.size(), 1, TEAM_K.size()) - 1])

func add_money(v: int) -> void:
	money = maxi(0, money + v)
	money_changed.emit(money)

func bonus_mult() -> float:
	return 1.0 + LEVEL_BONUS * (level() - 1)

func xp_need(l: int) -> int:
	return 100 + 60 * (l - 1)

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
	if l <= RANKS.size():
		return pick(RANKS[l - 1])
	return "%s +%d" % [pick(RANKS[-1]), l - RANKS.size()]

func add_xp(n: int) -> void:
	if n <= 0:
		return
	var before := level()
	xp += n
	xp_changed.emit()
	var after := level()
	if after > before:
		level_up.emit(after)

# --- goals ---------------------------------------------------------------------------------

func goal_for_night(n: int, players: int) -> Dictionary:
	var kinds := ["kg", "careful", "big", "grove", "early", "steady"] if n > 3 or season > 1 else ["kg", "careful", "big"]
	var kind: String = kinds[(n - 1 + season) % kinds.size()]
	var p := clampi(players, 1, Net.MAX_PLAYERS)
	var cap: float = Gear.plain_capacity()
	var g := {"kind": kind, "target": 0.0, "reward": 0}
	match kind:
		"kg":
			g.target = _round_kg(clampf(cap * 0.9 + 0.12 * n, 1.0, cap * 2.2) * (0.6 + 0.4 * p))
			g.reward = 600 + 90 * n
		"careful":
			g.target = (12 + n + 3 * lv.bucket) * (1 + p) / 2
			g.reward = 650 + 80 * n
		"grove":
			g.target = (4 + n / 2 + lv.tool) * (1 + p) / 2
			g.reward = 700 + 80 * n
		"early":
			g.target = _round_kg(clampf(cap * 0.7 + 0.08 * n, 0.9, cap * 1.5) * (0.6 + 0.4 * p))
			g.reward = 850 + 90 * n
		"steady":
			g.target = (16 + n + 3 * lv.bucket) * (1 + p) / 2
			g.reward = 700 + 80 * n
		"big":
			g.target = clampi(1 + n / 6 + (p - 1) / 2, 1, 5)
			g.reward = 800 + 90 * n
	g.reward = int(round(g.reward * (1.0 + 0.2 * (season - 1)) / 50.0)) * 50
	return g

## A weight to ask for: whole half pounds, which is what most players will read.
static func _round_kg(kg: float) -> float:
	return snappedf(kg * LB, 0.5) / LB

func goal_text(g: Dictionary) -> String:
	match g.get("kind", ""):
		"fest":
			return t("goal_fest")
		"kg", "early":
			return t("goal_" + g.kind) % fmt_weight(float(g.target))
		"careful", "big", "grove", "steady":
			return t("goal_" + g.kind) % int(g.target)
	return ""

func _num(v: float) -> String:
	var s := ("%.2f" % v).trim_suffix("0").trim_suffix("0").trim_suffix(".")
	return _decimal(s)

# --- upgrades ------------------------------------------------------------------------------

## The shop's title for an upgrade: containers and tools are named by what you get next.
func upgrade_title(id: String) -> String:
	var l: int = lv[id]
	if id == "bucket":
		return t("ct_" + String(Gear.CONTAINERS[mini(l + 1, Gear.CONTAINERS.size() - 1)].id))
	if id == "tool":
		return t("tt_" + String(Gear.TOOLS[mini(l + 1, Gear.TOOLS.size() - 1)].id))
	if id == "cart" and l >= 1:
		return t("up_cart2")
	return t("up_" + id)

## One step of an upgrade by itself, 0 being what everybody starts with: its name, its picture, its price.
func step_name(id: String, step: int) -> String:
	match id:
		"bucket":
			return t("ct_" + String(Gear.CONTAINERS[step].id))
		"tool":
			return t("tt_" + String(Gear.TOOLS[step].id))
		"cart":
			return t("up_cart" if step < 2 else "up_cart2")
	return t("nm_%s_%d" % [id, step])

func step_icon(id: String, step: int) -> String:
	match id:
		"bucket":
			return String(Gear.CONTAINERS[step].icon)
		"tool":
			return String(Gear.TOOLS[step].icon)
		"boots":
			return "boot"
	return id

func steps_of(id: String) -> int:
	for u in UPGRADES:
		if u.id == id:
			return (u.cost as Array).size()
	return 0

func step_cost(id: String, step: int) -> int:
	for u in UPGRADES:
		if u.id == id and step > 0 and step <= (u.cost as Array).size():
			return int(u.cost[step - 1])
	return -1

## What it is good for: [words, how it is now, how it would be, it would be worse]. What is ours already is not
## compared with anything, and where there is nothing to compare there are only the words.
func step_rows(id: String, step: int) -> Array:
	var now := mini(int(lv[id]), step)
	var out: Array = []
	match id:
		"bucket":
			var a: Dictionary = Gear.CONTAINERS[now]
			var b: Dictionary = Gear.CONTAINERS[step]
			out.append([t("r_holds"), fmt_weight(float(a.cap)), fmt_weight(float(b.cap))])
			if float(b.speed) < 1.0:
				out.append([t("r_walk"), "%d%%" % roundi(float(a.speed) * 100.0), "%d%%" % roundi(float(b.speed) * 100.0), float(b.speed) < float(a.speed)])
		"tool":
			var a: Dictionary = Gear.TOOLS[now]
			var b: Dictionary = Gear.TOOLS[step]
			var many := func(q: Dictionary) -> String: return t("r_one") if float(q.sweep) <= 0.0 else t("r_round") % fmt_len(float(q.sweep), 1)
			var how := func(q: Dictionary) -> String: return t("r_rolls") if q.has("roll") else t("r_secs") % _decimal("%.2f" % (FpView.PICK / float(q.pace)))
			out.append([t("r_reach"), fmt_len(float(a.reach), 1), fmt_len(float(b.reach), 1)])
			out.append([t("r_pick"), how.call(a), how.call(b), float(b.pace) < float(a.pace) and not b.has("roll")])
			out.append([t("r_sweep"), many.call(a), many.call(b)])
		"lamp":
			out.append([t("r_beam"), fmt_len(LAMP[now][2]), fmt_len(LAMP[step][2])])
			out.append([t("r_wide"), "%d°" % (LAMP[now][1] * 2.0), "%d°" % (LAMP[step][1] * 2.0)])
		"boots":
			out.append([t("r_speed"), fmt_speed(SPEED[now]), fmt_speed(SPEED[step])])
			out.append([t("r_mud"), "%d%%" % roundi(MUD_SLOW[now] * 100.0), "%d%%" % roundi(MUD_SLOW[step] * 100.0)])
		"coat":
			out.append([t("r_time"), t("r_secs") % ("+%d" % COAT[now]), t("r_secs") % ("+%d" % COAT[step])])
		"cart":
			out.append([t("up_cart_d" if step < 2 else "up_cart2_d"), "", ""])
			if step < 2:
				out.append([t("r_cart_kit"), "", ""])
	if step > now:
		# what would stay as it is is not worth a line
		out = out.filter(func(r: Array) -> bool: return r[1] != r[2] or r[1] == "")
	for r: Array in out:
		if r.size() < 4:
			r.append(false)
	return out

func upgrade_cost(id: String) -> int:
	for u in UPGRADES:
		if u.id == id:
			var l: int = lv[id]
			return u.cost[l] if l < u.cost.size() else -1
	return -1

## Spends the team's money (or changes the base) for a request. The host runs this.
func apply_buy(id: String, by_host := true) -> bool:
	var parts := id.split(":")
	match parts[0]:
		"pay":
			if not Village.pay():
				return false
			gear_changed.emit()
			return _spent()
		"village":
			var vc := Village.repair_cost(parts[1])
			if vc < 0 or money < vc:
				return false
			money -= vc
			village.append(parts[1])
			return _spent()
		"kit":
			var kc := Village.kit_cost(parts[1])
			if kc < 0 or money < kc:
				return false
			money -= kc
			kit.append(parts[1])
			if parts[1] == "paprikas":
				paprika -= 1
			return _spent()
		"go":
			# only the one who leads the team picks the place
			if not by_host or not maps.has(parts[1]):
				return false
			map = parts[1]
			save_game()
			place_changed.emit()
			return true
		"map":
			var mc: int = Maps.COST.get(parts[1], -1)
			if not Maps.on_offer(parts[1]) or money < mc:
				return false
			money -= mc
			maps.append(parts[1])
			map = parts[1]
			_spent()
			place_changed.emit()
			return true
		"garden":
			var gc := garden_cost(parts[1])
			if gc < 0 or money < gc:
				return false
			money -= gc
			garden[parts[1]] = true
			return _spent()
		"tank":
			var tc := tank_cost()
			if tc < 0 or money < tc:
				return false
			money -= tc
			tanks += 1
			return _spent()
		"bus":
			if vehicle >= 1 or not bus_for_sale() or money < BUS_COST:
				return false
			money -= BUS_COST
			vehicle = 1
			base_changed.emit()
			check_story()
			return _spent()
		"aquarium":
			if aquarium or money < AQUARIUM_COST:
				return false
			money -= AQUARIUM_COST
			aquarium = true
			return _spent()
		"sell":
			var i := int(parts[1])
			if i < 0 or i >= collection.size():
				return false
			var e: Array = collection[i]
			if int(e[0]) == Snail.Species.GOLDEN:
				return false           # that one is nobody's to sell here
			money += kept_value(int(e[0]), float(e[1]))
			collection.remove_at(i)
			return _spent()
	var c := upgrade_cost(id)
	if c < 0 or money < c or String(debt.seized) == id:
		return false                 # (nobody mends what the bailiff has)
	money -= c
	lv[id] += 1
	check_story()
	money_changed.emit(money)
	gear_changed.emit()
	save_game()
	return true

## What the whole team has got so far counts for everybody's awards.
func team_awards() -> void:
	bump_max("pages", pages.size())
	bump_max("village", village.size())
	bump_max("debt", int(debt.paid))
	var steps := 0
	for k in lv:
		steps += int(lv[k])
	bump_max("gear", steps)
	var helped := 0
	for h in errands:
		helped += int(errands[h].get("n", 0))
	bump_max("helped", helped)

func _spent() -> bool:
	check_story()
	team_awards()
	money_changed.emit(money)
	base_changed.emit()          # what was bought shows up in the yard and in the village at once
	save_game()
	return true

func garden_cost(id: String) -> int:
	if garden.has(id):
		return -1
	for g in GARDEN:
		if g.id == id:
			return int(g.cost)
	return -1

## The next terrarium's price, or -1 when the shelf is full.
func tank_cost() -> int:
	return TANK_COST[tanks - 1] if tanks < max_tanks() else -1

## Three terrariums fit on the caravan's counter, four on the bus's.
func max_tanks() -> int:
	return 4 if vehicle >= 1 else 3

func slots(water: bool) -> int:
	if water:
		return int(AQUA_SLOTS[clampi(vehicle, 0, 1)]) if aquarium else 0
	return tanks * TANK_SLOTS

func kept_in(water: bool) -> int:
	var n := 0
	for e in collection:
		# (the golden one lives in grandad's jar, not in a tank)
		if Snail.lives_in_water(int(e[0])) == water and int(e[0]) != Snail.Species.GOLDEN:
			n += 1
	return n

func has_room(sp: int) -> bool:
	var w := Snail.lives_in_water(sp)
	return kept_in(w) < slots(w)

## What a collector pays for a kept snail.
func kept_value(sp: int, mm: float) -> int:
	return int(round(Snail.rare_value(sp, mm) * (1.25 if garden.has("compost") else 1.0) / 10.0)) * 10

func lettuce_per_night() -> int:
	var n := 0
	for k in LETTUCE:
		if garden.has(k):
			n += int(LETTUCE[k])
	return n

## After a night: the garden grows, the kept snails eat, fed pairs may have young.
## The finds of the night move in where there is room; a collector buys the rest.
func home_night(found: Array, seed_v: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var out := {"harvest": lettuce_per_night(), "kept": [], "sold": [], "sold_pay": 0, "born": [], "fed": 0, "hungry": 0}
	for f in found:
		var sp := int(f[0])
		if has_room(sp):
			collection.append([sp, float(f[1]), float(f[2])])
			out.kept.append(sp)
		else:
			var v := kept_value(sp, float(f[1]))
			money += v
			out.sold.append(sp)
			out.sold_pay += v
	lettuce += int(out.harvest)
	if garden.has("glass"):
		paprika += 1
		out["paprika"] = 1
	if garden.has("ranch"):
		# (our own snails are worth what everybody's are)
		out["ranch"] = int(round(RANCH_KG * float(night_info().price) * bonus_mult()))
		money += int(out.ranch)
	var fed := {}
	for e in collection:
		if lettuce > 0:
			lettuce -= 1
			out.fed += 1
			fed[int(e[0])] = int(fed.get(int(e[0]), 0)) + 1
		else:
			out.hungry += 1
	var chance := 0.5 if garden.has("glass") else 0.25
	for sp in fed:
		if int(sp) == Snail.Species.GOLDEN:
			continue                   # there is only one
		for p in floori(int(fed[sp]) / 2.0):
			if rng.randf() < chance and has_room(sp):
				var r: Array = Snail.RARE[sp]
				var mm := snappedf(rng.randf_range(float(r[3]), float(r[4])) * 0.8, 0.1)
				collection.append([sp, mm, snappedf(rng.randf() * 100.0, 0.001)])
				out.born.append(sp)
	money_changed.emit(money)
	return out

func round_length(on_foot := false) -> float:
	return ROUND_LEN + COAT[gear_lv("coat")] + (WALK_LEN if on_foot else 0.0) + (Village.BELL_SECS if village.has("ora") else 0.0)

## The headlamp's beam: [energy, angle, reach].
func beam() -> Array:
	var l: Array = LAMP[gear_lv("lamp")]
	var k := Village.LAMP_K if Village.perk(Snail.Species.ALBINO) else 1.0
	return [float(l[0]) * lerpf(1.0, k, 0.6), l[1], float(l[2]) * k]

## How much of our speed the mud leaves us (deep: in the middle of a big patch).
func mud_slow(deep := false) -> float:
	var v: float = (DEEP_MUD if deep else MUD_SLOW)[gear_lv("boots")]
	return lerpf(v, 1.0, Village.MUD_K) if Village.perk(Snail.Species.POND) else v

## The step of an upgrade that can be used: what the bailiff has taken is not there.
func gear_lv(id: String) -> int:
	return 0 if String(debt.seized) == id else int(lv.get(id, 0))

func gear_all() -> Dictionary:
	var d := lv.duplicate()
	if d.has(debt.seized):
		d[debt.seized] = 0
	return d

func has_save() -> bool:
	return night > 1 or season > 1 or total_kg > 0.0

func reset_game() -> void:
	money = 0
	season = 1
	night = 1
	total_kg = 0.0
	season_kg = 0.0
	best_kg = 0.0
	xp = 0
	for k in lv.keys():
		lv[k] = 0
	maps = ["szel", "to"]
	map = "szel"
	garden = {}
	lettuce = 0
	collection = []
	tanks = 1
	aquarium = false
	vehicle = 0
	village = []
	debt = Village.fresh_debt()
	kit = []
	errands = {}
	paprika = 0
	story = {"ch": 0, "nights": 0, "goals": 0, "best": 0.0}
	pages = []
	fest = {"held": 0, "sold": 0, "last": ""}
	save_game()
	money_changed.emit(money)

## Everything clients need to show the same progress as the host.
func progress_state() -> Dictionary:
	return {"money": money, "season": season, "night": night, "total_kg": total_kg, "season_kg": season_kg, "xp": xp, "lv": lv.duplicate(),
		"maps": maps.duplicate(), "map": map, "garden": garden.duplicate(), "lettuce": lettuce,
		"collection": collection.duplicate(true), "tanks": tanks, "aquarium": aquarium, "vehicle": vehicle, "village": village.duplicate(), "debt": debt.duplicate(), "kit": kit.duplicate(), "paprika": paprika, "story": story.duplicate(),
		"pages": pages.duplicate(), "fest": fest.duplicate(), "errands": errands.duplicate(true)}

func apply_progress(d: Dictionary) -> void:
	money = int(_nr(d, "money", money))
	season = int(_nr(d, "season", season))
	night = int(_nr(d, "night", night))
	total_kg = _nr(d, "total_kg", total_kg)
	season_kg = _nr(d, "season_kg", season_kg)
	var old := level()
	xp = int(_nr(d, "xp", xp))
	var l = d.get("lv", {})
	if typeof(l) == TYPE_DICTIONARY:
		var before := lv.duplicate()
		_read_lv(l, before)
		if lv != before:
			gear_changed.emit()
	_read_home(d)
	money_changed.emit(money)
	xp_changed.emit()
	base_changed.emit()
	if level() > old:
		level_up.emit(level())

## The places, the garden and the collection, from a save or from the host.
func _read_home(d: Dictionary) -> void:
	var m = d.get("maps", null)
	if typeof(m) == TYPE_ARRAY:
		maps = ["szel", "to"]
		for id in m:
			if Maps.LIST.has(str(id)) and not maps.has(str(id)):
				maps.append(str(id))
	map = str(d.get("map", map))
	if not maps.has(map):
		map = "szel"
	var g = d.get("garden", null)
	if typeof(g) == TYPE_DICTIONARY:
		garden = {}
		for k in g:
			if garden_cost(String(k)) >= 0:
				garden[String(k)] = true
	lettuce = maxi(0, int(_nr(d, "lettuce", lettuce)))
	var c = d.get("collection", null)
	if typeof(c) == TYPE_ARRAY:
		collection = []
		for e in c:
			if typeof(e) == TYPE_ARRAY and e.size() >= 3 and e.slice(0, 3).all(func(v): return v is float or v is int) and Snail.RARE.has(int(e[0])):
				collection.append([int(e[0]), float(e[1]), float(e[2])])
	vehicle = clampi(int(_nr(d, "vehicle", vehicle)), 0, 1)
	var vl = d.get("village", null)
	if typeof(vl) == TYPE_ARRAY:
		village = []
		for e in Village.REPAIRS:
			if vl.has(e.id):
				village.append(e.id)
	tanks = clampi(int(_nr(d, "tanks", tanks)), 1, max_tanks())
	var aq = d.get("aquarium", aquarium)
	aquarium = aq if aq is bool else aquarium
	var pg = d.get("pages", null)
	pages = Village.PAGES.filter(func(p): return pg.has(p)) if typeof(pg) == TYPE_ARRAY else []
	fest = Village.read_fest(d.get("fest", null))
	errands = _read_errands(d.get("errands", null))
	var sd = d.get("story", null)
	if typeof(sd) == TYPE_DICTIONARY:
		var old_ch := int(story.ch)
		story = {"ch": clampi(int(_nr(sd, "ch", 0)), 0, CHAPTERS.size()), "nights": maxi(0, int(_nr(sd, "nights", 0))),
			"goals": maxi(0, int(_nr(sd, "goals", 0))), "best": maxf(0.0, _nr(sd, "best", 0.0))}
		# a save from before there was a real festival to hold: the last page is still to do
		if int(story.ch) >= CHAPTERS.size() and int(fest.held) == 0:
			story.ch = CHAPTERS.size() - 1
		# a client hears the host finish a page (one step: joining a team further on shows no pile of pages)
		if int(story.ch) == old_ch + 1 and _story_live:
			chapter_done.emit(old_ch)
	var held := String(debt.seized)
	debt = Village.read_debt(d.get("debt", null))
	kit = Village.read_kit(d.get("kit", null))
	paprika = maxi(0, int(_nr(d, "paprika", paprika)))
	if held != String(debt.seized):
		gear_changed.emit()

## What the people in the houses have asked for (Errands): house -> under way?, how many so far, how often
## they were helped, and how many nights had gone by the last time.
func _read_errands(d: Variant) -> Dictionary:
	var out := {}
	if typeof(d) == TYPE_DICTIONARY:
		for h: String in Errands.FIRST:
			if typeof(d.get(h)) == TYPE_DICTIONARY:
				var e: Dictionary = d[h]
				out[h] = {"on": clampi(int(_nr(e, "on", 0)), 0, 1), "c": maxi(0, int(_nr(e, "c", 0))), "n": maxi(0, int(_nr(e, "n", 0))), "d": int(_nr(e, "d", -1))}
	return out

func save_game() -> void:
	if no_save:
		return
	# written beside the old one, which it replaces only when it is whole: a power cut takes no progress with it
	var f := FileAccess.open(SAVE_PATH + ".new", FileAccess.WRITE)
	if f == null:
		return
	var d := progress_state()
	d["v"] = SAVE_V
	d["best_kg"] = best_kg
	var ok := f.store_string(JSON.stringify(d))
	f.close()
	if not ok:
		return
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.rename_absolute(SAVE_PATH, SAVE_PATH + ".bak")
	DirAccess.rename_absolute(SAVE_PATH + ".new", SAVE_PATH)

## A number out of a save or from the host, whatever else may stand there.
static func _nr(d: Dictionary, key: String, other: float) -> float:
	var v = d.get(key, other)
	return float(v) if v is float or v is int else other

## What is in a saved file, or nothing if it is missing or broken.
func _saved(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {}
	return j.data

func load_game() -> void:
	if no_save:
		return
	var d := _saved(SAVE_PATH)
	if d.is_empty():
		d = _saved(SAVE_PATH + ".bak")
	if d.is_empty():
		return
	if int(_nr(d, "v", 0)) < SAVE_V:
		_from_before(d)
	money = int(_nr(d, "money", 0))
	season = maxi(1, int(_nr(d, "season", 1)))
	night = maxi(1, int(_nr(d, "night", 1)))
	total_kg = maxf(0.0, _nr(d, "total_kg", 0.0))
	season_kg = maxf(0.0, _nr(d, "season_kg", 0.0))
	best_kg = maxf(0.0, _nr(d, "best_kg", 0.0))
	story.best = maxf(float(story.best), best_kg)
	xp = maxi(0, int(_nr(d, "xp", 0)))
	var l = d.get("lv", {})
	if typeof(l) == TYPE_DICTIONARY:
		_read_lv(l, {})
	_read_home(d)

## A save from before there were new steps between the old ones: everybody keeps what they had.
func _from_before(d: Dictionary) -> void:
	var l = d.get("lv", null)
	if typeof(l) == TYPE_DICTIONARY:
		if _nr(l, "bucket", 0) >= OLD_BUCKET.size():
			l["cart"] = 1                  # (once the handcart was the last and dearest of the containers)
		l["bucket"] = OLD_BUCKET[clampi(int(_nr(l, "bucket", 0)), 0, OLD_BUCKET.size() - 1)]
		l["tool"] = OLD_TOOL[clampi(int(_nr(l, "tool", 0)), 0, OLD_TOOL.size() - 1)]
	var b = d.get("debt", null)
	if typeof(b) == TYPE_DICTIONARY and _nr(b, "paid", 0) >= 7:
		b["paid"] = Village.DEBT.size()    # who had paid it all back owes nobody anything
	var s = d.get("story", null)
	if typeof(s) == TYPE_DICTIONARY:
		s["ch"] = OLD_PAGE[clampi(int(_nr(s, "ch", 0)), 0, OLD_PAGE.size() - 1)]

## The levels out of a save or from the host; what is missing stays as in `was`.
func _read_lv(l: Dictionary, was: Dictionary) -> void:
	for k in lv.keys():
		lv[k] = clampi(int(_nr(l, k, was.get(k, 0))), 0, _max_level(k))

func _max_level(id: String) -> int:
	for u in UPGRADES:
		if u.id == id:
			return u.cost.size()
	return 0

# --- the story: grandad's notebook ---------------------------------------------------------------
## Ten pages of the notebook that came with the caravan: a few lines from him, two or three things to
## do, money from his tin when they're done. The team works through them together (the host keeps
## count). The way leads through the town: every page brings something in it back to life, and the
## last one is his wish, one more Snail Festival with the golden snail on the stage.
## A task is [kind, target]: kg handed in all told, nights out, nightly goals met, the best night's
## kg, upgrades bought, the team's level, rare snails kept, a garden piece, a place, the bus, a repair
## in the town, instalments paid to the bank, torn pages found, people helped, the festival held.
const CHAPTERS := [
	{"id": "inherit", "reward": 1500, "goals": [["kg", 3.0], ["nights", 2], ["upgrades", 1]]},
	{"id": "lights", "reward": 3000, "goals": [["repair", "lampak"], ["garden", "bed"], ["debt", 1]]},
	{"id": "folks", "reward": 4000, "goals": [["errands", 3], ["upgrades", 4], ["goals", 2]]},
	{"id": "forest", "reward": 6000, "goals": [["pages", 1], ["map", "erdo"], ["best", 4.0]]},
	{"id": "clock", "reward": 8000, "goals": [["repair", "ora"], ["kept", 2], ["goals", 6]]},
	{"id": "mill", "reward": 10000, "goals": [["repair", "malom"], ["errands", 8], ["debt", 4]]},
	{"id": "swamp", "reward": 12000, "goals": [["map", "mocsar"], ["pages", 3], ["repair", "bolt"]]},
	{"id": "tower", "reward": 16000, "goals": [["repair", "viztorony"], ["kept", 6], ["upgrades", 12]]},
	{"id": "cellar", "reward": 20000, "goals": [["map", "pince"], ["pages", 5], ["repair", "radio"]]},
	{"id": "festival", "reward": 30000, "goals": [["repair", "szinpad"], ["debt", 10], ["fest", 1]]},
]
## Saves from before 0.13 had seven of them, five containers and four tools: what each step is called now.
const OLD_PAGE := [0, 1, 3, 4, 6, 8, 9, 10]
const OLD_BUCKET := [0, 1, 2, 3, 5]
const OLD_TOOL := [0, 1, 3, 4]
const SAVE_V := 13
var _story_live := false             # set once the game is running, so loading a save doesn't replay pages

func story_done() -> bool:
	return int(story.ch) >= CHAPTERS.size()

## Has the notebook told us about the torn pages yet? From then on the maps ask for them.
func pages_wanted() -> bool:
	return (int(story.ch) >= 3 or not pages.is_empty()) and pages.size() < Village.PAGES.size()

func bus_for_sale() -> bool:
	return vehicle == 0 and int(story.ch) >= BUS_CHAPTER

func chapter(i := -1) -> Dictionary:
	if i < 0:
		i = int(story.ch)
	return CHAPTERS[clampi(i, 0, CHAPTERS.size() - 1)]

## How far a task is: [now, target] as numbers (yes/no tasks are 0 or 1 of 1).
func task_state(g: Array) -> Array:
	var kind := String(g[0])
	match kind:
		"kg":
			return [total_kg, float(g[1])]
		"nights":
			return [float(story.nights), float(g[1])]
		"goals":
			return [float(story.goals), float(g[1])]
		"best":
			# (a team is asked for more of it in one night)
			return [maxf(float(story.best), best_kg), _round_kg(float(g[1]) * (0.6 + 0.4 * clampi(Net.players.size(), 1, Net.MAX_PLAYERS)))]
		"errands":
			var done := 0
			for h in errands:
				done += int(errands[h].get("n", 0))
			return [float(done), float(g[1])]
		"upgrades":
			var n := 0
			for k in lv:
				n += int(lv[k])
			return [float(n), float(g[1])]
		"level":
			return [float(level()), float(g[1])]
		"kept":
			return [float(collection.size()), float(g[1])]
		"garden":
			return [1.0 if garden.has(String(g[1])) else 0.0, 1.0]
		"map":
			return [1.0 if maps.has(String(g[1])) else 0.0, 1.0]
		"bus":
			return [float(vehicle), 1.0]
		"repair":
			return [1.0 if village.has(String(g[1])) else 0.0, 1.0]
		"debt":
			return [float(debt.paid), float(g[1])]
		"pages":
			return [float(pages.size()), float(g[1])]
		"fest":
			return [float(fest.held), float(g[1])]
	return [0.0, 1.0]

func task_done(g: Array) -> bool:
	var s := task_state(g)
	return float(s[0]) >= float(s[1]) - 0.0001

func task_text(g: Array) -> String:
	var kind := String(g[0])
	match kind:
		"kg":
			return t("task_kg") % fmt_weight(float(g[1]))
		"best":
			return t("task_best") % fmt_weight(float(task_state(g)[1]))
		"garden":
			return t("task_garden") % t("g_" + String(g[1]))
		"map":
			return t("task_map") % Maps.title(String(g[1]))
		"bus", "fest":
			return t("task_" + kind)
		"repair":
			return t("task_repair") % t("v_" + String(g[1]))
		"debt":
			return t("task_debt_all") if int(g[1]) >= Village.DEBT.size() else t("task_debt") % int(g[1])
	return t("task_" + kind) % int(g[1])

## The host: finish every page whose tasks are all done, and pay out from grandad's tin.
## Runs after a night and after anything is bought.
func check_story() -> void:
	if not Net.is_host():
		return
	var moved := false
	while not story_done():
		var c := chapter()
		var all := true
		for g in c.goals:
			if not task_done(g):
				all = false
				break
		if not all:
			break
		money += int(c.reward)
		var done := int(story.ch)
		story.ch = done + 1
		moved = true
		print("[story] page ", done + 1, " done, +", c.reward)
		chapter_done.emit(done)
	if moved:
		money_changed.emit(money)
		save_game()

## After a night (host): the notebook's counts.
func story_night(kg: float, goal_met: bool) -> void:
	story.nights = int(story.nights) + 1
	if goal_met:
		story.goals = int(story.goals) + 1
	story.best = maxf(float(story.best), kg)
	kit = []                      # last night's help is used up
	Village.after_night()
	check_story()

# --- awards ----------------------------------------------------------------------------------
## Each player's own: counted on this computer from what they did, kept in their own file.
const AWARDS := [
	{"id": "first", "stat": "picked", "n": 1, "icon": "snail"},
	{"id": "hundred", "stat": "picked", "n": 100, "icon": "snail"},
	{"id": "thousand", "stat": "picked", "n": 1000, "icon": "trophy"},
	{"id": "kg50", "stat": "kg", "n": 50, "lb": 100, "icon": "scale"},
	{"id": "kg250", "stat": "kg", "n": 250, "lb": 500, "icon": "trophy"},
	{"id": "tenk", "stat": "picked", "n": 10000, "icon": "trophy"},
	{"id": "nights10", "stat": "nights", "n": 10, "icon": "moon"},
	{"id": "nights50", "stat": "nights", "n": 50, "icon": "moon"},
	{"id": "nights100", "stat": "nights", "n": 100, "icon": "moon"},
	{"id": "clean", "stat": "clean", "n": 1, "icon": "sh_feather"},
	{"id": "brim", "stat": "brim", "n": 1, "icon": "bucket"},
	{"id": "giant5", "stat": "giants", "n": 5, "icon": "star"},
	{"id": "rare1", "stat": "rare", "n": 1, "icon": "star"},
	{"id": "rare25", "stat": "rare", "n": 25, "icon": "star"},
	{"id": "king", "stat": "king", "n": 1, "icon": "trophy"},
	{"id": "slip1", "stat": "slips", "n": 1, "icon": "boot"},
	{"id": "slip10", "stat": "slips", "n": 10, "icon": "boot"},
	{"id": "crunch10", "stat": "squashed", "n": 10, "icon": "danger"},
	{"id": "hog3", "stat": "hog", "n": 3, "icon": "hog"},
	{"id": "deer5", "stat": "deer_spot", "n": 5, "icon": "deer"},
	{"id": "deer_robbed", "stat": "deer_robbed", "n": 1, "icon": "deer"},
	{"id": "combo10", "stat": "combo", "n": 10, "icon": "snail"},
	{"id": "rush3", "stat": "rush", "n": 3, "icon": "rain"},
	{"id": "shroom10", "stat": "shrooms", "n": 10, "icon": "sh_eye"},
	{"id": "wave50", "stat": "waves", "n": 50, "icon": "people"},
	{"id": "pages5", "stat": "pages", "n": 5, "icon": "map"},
	{"id": "village4", "stat": "village", "n": 4, "icon": "streetlamp"},
	{"id": "village7", "stat": "village", "n": 7, "icon": "watertower"},
	{"id": "gear21", "stat": "gear", "n": 21, "icon": "roller"},
	{"id": "help20", "stat": "helped", "n": 20, "icon": "people"},
	{"id": "debt0", "stat": "debt", "n": 10, "icon": "coin"},
	{"id": "skills10", "stat": "skills", "n": 10, "icon": "sk_strong"},
	{"id": "fest1", "stat": "fest", "n": 1, "icon": "gold"},
	{"id": "sold1", "stat": "fest_sold", "n": 1, "icon": "coin"},
]
const AWARDS_PATH := "user://awards.json"
var tally := {}                      # stat -> how many so far

# --- what each picker is good at -------------------------------------------------------------
# Not bought and not shared: picking makes one better at it, and everybody chooses their own.
const SKILLS := ["strong", "fast", "quiet", "sharp"]
const SKILL_ICON := {"strong": "sk_strong", "fast": "sk_fast", "quiet": "sk_quiet", "sharp": "sk_sharp"}
const SKILL_MAX := 5
## Snails picked so far, for each point.
const SKILL_AT := [20, 60, 120, 200, 320, 480, 680, 940, 1260, 1640, 2100, 2650, 3300, 4100, 5000, 6100, 7400, 9000, 11000, 13000]
const STRONG_K := 0.10               # strong: so much more fits into the bucket, for each level
const FAST_K := 0.045                # fast: so much quicker on foot
const QUIET_K := 0.17                # quiet: snails notice you from so much nearer
const SHARP_R := [0.0, 4.0, 6.0, 8.0, 10.0, 12.0]      # sharp-eyed: snails stand out in the grass this far away (m)
var skill: Array = [0, 0, 0, 0]

signal skill_point

func skill_lv(id: String) -> int:
	return int(skill[SKILLS.find(id)])

## Points earned so far, and those not spent yet.
func skill_points() -> int:
	var n := 0
	for at in SKILL_AT:
		if float(tally.get("picked", 0.0)) >= float(at):
			n += 1
	return n

func skill_free() -> int:
	return maxi(0, skill_points() - int(skill[0]) - int(skill[1]) - int(skill[2]) - int(skill[3]))

func learn(id: String) -> bool:
	var i := SKILLS.find(id)
	if i < 0 or skill_free() <= 0 or int(skill[i]) >= SKILL_MAX:
		return false
	skill[i] = int(skill[i]) + 1
	bump_max("skills", int(skill[0]) + int(skill[1]) + int(skill[2]) + int(skill[3]))
	save_awards()
	return true

## Whatever came from a file or from another machine, as four levels.
static func skill_list(v: Variant) -> Array:
	var out: Array = [0, 0, 0, 0]
	if v is Array:
		for i in mini(4, (v as Array).size()):
			if v[i] is float or v[i] is int:
				out[i] = clampi(int(v[i]), 0, SKILL_MAX)
	return out
var awards_got: Array = []           # award ids

## Raise a best-ever stat (a record, not a running count) to v if v beats it.
func bump_max(stat: String, v: float) -> void:
	var now := float(tally.get(stat, 0.0))
	if v > now:
		bump(stat, v - now)

func bump(stat: String, n := 1.0) -> void:
	tally[stat] = float(tally.get(stat, 0.0)) + n
	if stat == "picked" and SKILL_AT.has(int(tally[stat])):
		save_awards()
		skill_point.emit()
	var new_one := false
	for a in AWARDS:
		if a.stat == stat and not awards_got.has(a.id) and float(tally[stat]) >= award_need(a):
			awards_got.append(a.id)
			new_one = true
			award.emit(a.id)
	if new_one:
		save_awards()

func save_awards() -> void:
	if no_save:
		return
	var f := FileAccess.open(AWARDS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"tally": tally, "got": awards_got, "skill": skill}))

func load_awards() -> void:
	if not FileAccess.file_exists(AWARDS_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(AWARDS_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return
	if typeof(d.get("tally")) == TYPE_DICTIONARY:
		tally = d.tally
	if typeof(d.get("got")) == TYPE_ARRAY:
		for id in d.got:
			if typeof(id) == TYPE_STRING and not awards_got.has(id):
				awards_got.append(id)
	skill = skill_list(d.get("skill"))

## How much of its kind an award asks for. Who counts in pounds has a round number of them to hand in.
func award_need(a: Dictionary) -> float:
	return float(a.lb) / LB if a.has("lb") and pounds() else float(a.n)

func award_def(id: String) -> Dictionary:
	for a in AWARDS:
		if a.id == id:
			return a
	return {}

# --- settings --------------------------------------------------------------------------------

## First start: pick a preset that suits the graphics card (built-in graphics get "low").
func _first_quality() -> void:
	if settings.quality != "":
		return
	var q := "high"
	if DisplayServer.get_name() != "headless":
		match RenderingServer.get_video_adapter_type():
			RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
				q = "low"
			RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
				q = "high"
			_:
				q = "medium"
	set_preset(q)

func set_preset(q: String) -> void:
	settings.quality = q
	if PRESETS.has(q):
		for k in PRESETS[q]:
			settings[k] = PRESETS[q][k]

## What the last run left behind. If the game never got to close itself, it either stood still while it started
## (then this start goes the plain way, and so does every other of this version on this machine), or it froze or
## fell over in play: then the graphics go a notch lower, and the title screen says so.
func _crash_check() -> void:
	if no_save or OS.has_feature("editor"):
		return
	var now := String(ProjectSettings.get_setting("application/config/version", ""))
	var was := PackedStringArray()
	if FileAccess.file_exists(RUN_FLAG):
		was = FileAccess.get_file_as_string(RUN_FLAG).split("\n")
	if not was.is_empty():
		var at := String(was[0])
		if was.size() < 2 or was[1] != now:
			_give_back()                     # another version of the game: that says nothing about this one
		elif at == "start":
			settings.plain = now
		else:
			var i := QUALITY.find(String(settings.quality))
			if i < 0:
				i = 2
			if i > 0:
				set_preset(QUALITY[i - 1])
				safe_mode = at == "menu"
	plain = String(settings.plain) == now
	settings.seen = now
	save_settings()
	_mark("plain" if plain else "start")

func _mark(at: String) -> void:
	var f := FileAccess.open(RUN_FLAG, FileAccess.WRITE)
	if f:
		f.store_string("%s\n%s\n" % [at, ProjectSettings.get_setting("application/config/version", "")])

## Starts that stood still have lowered the graphics one by one in the versions before: they go back to what suits
## this machine (or stay higher, if the player had asked for that).
func _give_back() -> void:
	var own := QUALITY.find(String(settings.quality))
	if own < 0:
		return
	settings.quality = ""
	_first_quality()
	if bool(settings.by_hand) and own > QUALITY.find(String(settings.quality)):
		set_preset(QUALITY[own])

## The menu can be used: from here on the game has started.
func started() -> void:
	if not real_start:
		return
	guard.done()
	if not no_save and not OS.has_feature("editor"):
		_mark("menu")

## Called on a clean exit: the next start needn't play safe.
func clean_exit() -> void:
	if FileAccess.file_exists(RUN_FLAG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RUN_FLAG))

## Leaves the game in order: the sounds stop, the place is taken down while everything it hangs on is
## still there, and only then does the program end.
var _leaving := false

func quit() -> void:
	if _leaving:
		return
	_leaving = true
	clean_exit()
	Engine.max_fps = 0
	var root := get_tree().root
	for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for p: Node in root.find_children("*", kind, true, false):
			p.call("stop")
	Net.leave()                              # the others hear at once that we have gone
	var scene := get_tree().current_scene
	if scene:
		scene.queue_free()
	for i in 3:                              # (the sound thread lets go of what it played a moment later)
		await get_tree().process_frame
	await _settle()
	get_tree().quit()

## What still runs in the background is let through before the program ends: the router being asked about our
## port, and the engine's own jobs (shaders being prepared). If any of those were still waiting, the engine
## would get stuck at its very end and the window would never close. A job of our own goes to the back of the
## queue; once that is done, so is everything before it.
const SETTLE := 6.0
func _settle() -> void:
	var t0 := Time.get_ticks_msec()
	var last := WorkerThreadPool.add_task(func() -> void: pass, false, "leaving")
	var away := false
	while Net.asking_router() or not WorkerThreadPool.is_task_completed(last):
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		if t > SETTLE:                       # everything is saved by now: end it, whatever still hangs there
			OS.kill(OS.get_process_id())
			return
		if t > 0.3 and not away:             # nobody should have to look at an empty window
			away = true
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(last)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if real_start and Splash.card and not Splash.card.over():
			clean_exit()                     # nothing has been played yet, nothing to put away: it goes at once
			OS.kill(OS.get_process_id())
			return
		quit()
	elif what == NOTIFICATION_PREDELETE:
		clean_exit()

func preset_or_custom(changed_key: String) -> void:
	if PRESETS.has(settings.quality) and PRESETS[settings.quality].has(changed_key):
		if PRESETS[settings.quality][changed_key] != settings[changed_key]:
			settings.quality = "custom"

## Applies the graphics settings to the window and the renderer; the world and the players pick
## up the rest from graphics_changed (fog, SSAO, shadows of their own lights).
var _shadow_q := -1
var pace: Pace

## Set while a full-screen card (the studio card or the loading card) is up. Map builds call
## build_step() between their parts: the card moves on, and the window keeps answering the
## system instead of looking frozen while a big place is put together.
var build_tick := Callable()
var nan_guard_off := false       # test switch --no_guard: see NaN pixels as the player would without it
var _last_draw := 0
var stage := ""                 # test switch --trace_start: what is being put together, and how long the picture
var _trace_at := -1             # stood still for it

## One step of the start is done: it goes into the start's own log.
func trace(what: String) -> void:
	if real_start:
		guard.note(what)
	if _trace_at < 0:
		return
	var now := Time.get_ticks_msec()
	print("[start] %6d  +%5d ms  %s" % [now, now - _trace_at, what])
	_trace_at = now

func trace_slow(what: String, ms: int) -> void:
	if _trace_at >= 0:
		print("[slow] %5d ms  %s" % [ms, what])

## Test switch --hang=N: stands still N seconds after the start, as if something had got stuck.
func _test_hang(args: PackedStringArray) -> void:
	for a in args:
		if a.begins_with("--hang=") and not plain:
			_hang_at = int(float(a.trim_prefix("--hang=")) * 1000.0)

var _hang_at := -1

func build_step(frac: float) -> void:
	_built = frac
	if build_tick.is_valid():
		if DisplayServer.get_name() == "headless":
			build_tick.call(frac)
		else:
			_picture(SLICE)

## How far the building has got, 0..1.
func built() -> float:
	return _built

## Every little thing that is made on the way calls this: when the last picture is SLICE ms old, there comes a
## new one before the work goes on. So whatever moves on the card keeps moving.
const SLICE := 28
var _built := 0.0

func breathe() -> void:
	if build_tick.is_valid() and not plain and DisplayServer.get_name() != "headless":
		_picture(SLICE)

func _picture(ms: int) -> void:
	if Time.get_ticks_msec() - _last_draw < ms:
		return
	build_tick.call(_built)
	DisplayServer.process_events()
	RenderingServer.force_draw(true, 0.0)
	_last_draw = Time.get_ticks_msec()
	guard.beat()
	while _hang_at >= 0 and _last_draw >= _hang_at:
		OS.delay_msec(100)

func apply_graphics() -> void:
	var headless := DisplayServer.get_name() == "headless"
	var vp := get_tree().root
	apply_scale()
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = false
	match String(settings.aa):
		"fxaa":
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		"msaa2":
			vp.msaa_3d = Viewport.MSAA_2X
		"msaa4":
			vp.msaa_3d = Viewport.MSAA_4X
		"taa":
			vp.use_taa = true
	# (the renderer gets every material ready for this many samples; for any other number it would have to do it all over
	# again in the middle of the picture, each time something new comes into sight)
	ProjectSettings.set_setting("rendering/anti_aliasing/quality/msaa_3d", vp.msaa_3d)
	var q := clampi(int(settings.shadows), 0, 4)
	if q != _shadow_q:
		# only when it changes: a new atlas is a big allocation on the graphics card
		_shadow_q = q
		RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 2048, 4096, 4096][q], true)
		vp.positional_shadow_atlas_size = [1024, 2048, 2048, 4096, 4096][q]
	# fewer than eight samples leave a grain of dots along every edge; lamps show it more than the sun does
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH, RenderingServer.SHADOW_QUALITY_SOFT_ULTRA][q])
	var vf := 64 if q < 3 else (96 if q == 3 else 128)
	RenderingServer.environment_set_volumetric_fog_volume_size(vf, vf)
	_apply_lod()
	if not vp.size_changed.is_connected(_apply_lod):
		vp.size_changed.connect(_apply_lod)
	Engine.max_fps = int(settings.max_fps)
	if not headless:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED)
	graphics_changed.emit()

## When a model gives way to its simpler version (see Konnyu): at the same distance on every screen.
func _apply_lod() -> void:
	var vp := get_tree().root
	vp.mesh_lod_threshold = lerpf(1.0, 0.7, clampf((float(settings.view) - 0.6) / 0.4, 0.0, 1.0)) * maxf(vp.size.x, 640.0) / 1600.0

## How big the land is drawn before it is enlarged to the window: as chosen, or smaller if the card needs it.
func apply_scale() -> void:
	var rs := clampf(float(settings.res_scale) * (pace.k if pace else 1.0), 0.5, 1.0)
	var vp := get_tree().root
	# (the sharp way of enlarging needs smoothed edges: from jagged ones it makes black and white specks)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if rs < 0.99 and String(settings.aa) != "off" else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = rs

## How far the scattered plants and trees are drawn, and how thick the grass is, for map builds.
func view_k() -> float:
	return clampf(float(settings.view), 0.5, 1.0)

func grass_k() -> float:
	return clampf(float(settings.grass), 0.25, 1.0)

func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var w := String(settings.window)
	var mode := DisplayServer.WINDOW_MODE_WINDOWED
	if w == "fullscreen":
		mode = DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	elif w == "borderless":
		mode = DisplayServer.WINDOW_MODE_FULLSCREEN
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	if mode == DisplayServer.WINDOW_MODE_WINDOWED and String(settings.resolution) != "":
		var p := String(settings.resolution).split("x")
		if p.size() == 2:
			var want := Vector2i(int(p[0]), int(p[1]))
			var scr := DisplayServer.screen_get_usable_rect()
			want = want.min(scr.size)
			if DisplayServer.window_get_size() != want:
				DisplayServer.window_set_size(want)
				DisplayServer.window_set_position(scr.position + (scr.size - want) / 2)

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))

## The game had another name once, and with it another folder. What a player has in that one comes along, the
## first time the game runs under its present name.
func _bring_over() -> bool:
	if FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(SETTINGS_PATH):
		return false
	var old := OS.get_data_dir().path_join("Godot" if OS.get_name() == "Windows" else "godot").path_join("app_userdata/Csigaszedő")
	if not DirAccess.dir_exists_absolute(old):
		return false
	var some := false
	for n in ["save.json", "save.json.bak", "settings.json", "awards.json", "admin.bin", "fesztival.png"]:
		if FileAccess.file_exists(old.path_join(n)):
			some = DirAccess.copy_absolute(old.path_join(n), "user://" + n) == OK or some
	return some

## From then on it speaks English, and a name it had made up for the picker is an American one.
func _settle_in() -> void:
	if settings.lang == "hu":
		settings.lang = "en"
	if String(settings.name) in ["Laci bá", "Pista", "Gergő", "Feri", "Jóska bá", "Tibi", "Bence", "Marika", "Zsófi", "Erzsi", "Juci", "Kati", "Ilonka", "Panni", "Csigász"]:
		settings.name = ""
	save_settings()

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		var loc := OS.get_locale_language()
		settings.lang = "en"
		for l in LANGS:
			if l[0] == loc and loc != "hu":
				settings.lang = loc
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if typeof(d) == TYPE_DICTIONARY:
		_tut_known = d.has("tutorial_done")
		for k in settings.keys():
			if d.has(k):
				settings[k] = d[k]
	if PRESETS.has(settings.quality):
		set_preset(settings.quality)          # (what a preset means may have changed since)
	if typeof(settings.look) != TYPE_DICTIONARY:
		settings.look = {}
	if typeof(settings.keys) != TYPE_DICTIONARY:
		settings.keys = {}
	# older saves kept only a fullscreen switch
	if typeof(d) == TYPE_DICTIONARY and not d.has("window") and bool(settings.fullscreen):
		settings.window = "borderless"
	for k in settings.keys.keys():
		if not REBIND.has(k):
			settings.keys.erase(k)
	# somebody has put another action on a key that a newer one wants by default: that one makes way
	for a: String in REBIND:
		if settings.keys.has(a) or not settings.keys.values().any(func(q: Variant) -> bool: return int(q) == int(REBIND[a])):
			continue
		var taken := {}
		for b in REBIND:
			if b != a:
				taken[key_code(b)] = true
		if taken.has(int(REBIND[a])):
			for k: int in [KEY_T, KEY_H, KEY_X, KEY_B, KEY_N, KEY_J]:
				if not taken.has(k):
					settings.keys[a] = k
					break
	settings.name = String(settings.name).left(16)

func apply_settings() -> void:
	apply_audio()
	_apply_window()
	apply_graphics()
	settings_changed.emit()

func apply_audio() -> void:
	_knob(AudioServer.get_bus_index("Master")).volume_db = linear_to_db(maxf(0.0001, float(settings.volume)))
	var vb := AudioServer.get_bus_index("Voice")
	if vb >= 0:
		var v := float(settings.voice_vol)
		AudioServer.set_bus_volume_db(vb, linear_to_db(clampf(v, 0.001, 1.0)))
		(AudioServer.get_bus_effect(vb, 0) as AudioEffectAmplify).volume_db = linear_to_db(maxf(1.0, v))
	if _music_bus >= 0:
		_knob(_music_bus).volume_db = _music_db()

## What makes a whole bus louder or quieter. The bus' own volume goes in steps, a hundred of them a second, and while
## it moves every step is heard in headphones as a crackle; this effect goes evenly from one to the next.
func _knob(bus: int) -> AudioEffectAmplify:
	if AudioServer.get_bus_effect_count(bus) == 0:
		AudioServer.add_bus_effect(bus, AudioEffectAmplify.new())
		if bus == 0:
			# everything at once (thunder, music, three friends) stays below what the headphones can take
			var top := AudioEffectHardLimiter.new()
			top.ceiling_db = -0.6
			AudioServer.add_bus_effect(bus, top)
	return AudioServer.get_bus_effect(bus, 0)

# --- sound -----------------------------------------------------------------------------------

## Read from the disk when it is first wanted (most of them have been by then, see read_sounds).
func sound(n: String) -> AudioStream:
	if not _sounds.has(n) and _files.has(n):
		var s := load(_files[n]) as AudioStream
		if s and n.ends_with("_loop"):
			if s is AudioStreamWAV:
				var w := s as AudioStreamWAV
				w.loop_mode = AudioStreamWAV.LOOP_FORWARD
				w.loop_begin = 0
				w.loop_end = int(w.get_length() * w.mix_rate)
			elif s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = true
		_sounds[n] = s
	return _sounds.get(n)

## Reads on in the sounds for about `ms`; true when all of them are in.
func read_sounds(ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while not _unread.is_empty():
		sound(_unread[_unread.size() - 1])
		_unread.remove_at(_unread.size() - 1)
		if Time.get_ticks_msec() - t0 >= ms:
			break
	return _unread.is_empty()

func play(n: String, vol_db := 0.0, pitch := 1.0) -> void:
	var s := sound(n)
	if s == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = s
			p.volume_db = vol_db
			p.pitch_scale = pitch
			p.play()
			return

## Starts a lasting sound. It comes up within a tenth of a second: a loop that began at once, somewhere in the middle
## of a wave, would knock.
func swell(p: Node, from := 0.0) -> void:
	var loud: float = p.volume_db
	p.volume_db = -60.0
	p.play(from)
	p.create_tween().tween_property(p, "volume_db", loud, 0.1)

## A sound placed in the world (other players' steps, crunches, the van).
func play_at(n: String, pos: Vector3, parent: Node, vol_db := 0.0, pitch := 1.0) -> void:
	var s := sound(n)
	if s == null or parent == null or not parent.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.unit_size = 4.0
	p.max_distance = 40.0
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

func _setup_music() -> void:
	_music_bus = AudioServer.get_bus_index("Music")
	if _music_bus == -1:
		AudioServer.add_bus()
		_music_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_music_bus, "Music")
		AudioServer.set_bus_send(_music_bus, "Master")
	# the score gets its own bus so it can give way to the buyer's radio by the van
	_score_bus = AudioServer.get_bus_index("Score")
	if _score_bus == -1:
		AudioServer.add_bus()
		_score_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_score_bus, "Score")
		AudioServer.set_bus_send(_score_bus, "Music")
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Score"
		p.volume_db = -60.0
		add_child(p)
		_music.append(p)

func play_music(id: String, fade := 1.6) -> void:
	if id == _music_id or _music.is_empty():
		return
	_music_id = id
	var old := _music[_music_on]
	if old.playing:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -60.0, fade)
		tw.tween_callback(old.stop)
	if id == "" or not MUSIC.has(id) or not ResourceLoader.exists(MUSIC[id]):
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

## 1 = full score, lower = quieter (near the radio, or while somebody speaks).
func score_fade(k: float) -> void:
	if _score_bus >= 0:
		_knob(_score_bus).volume_db = linear_to_db(maxf(0.0001, k))

func _music_db() -> float:
	return linear_to_db(maxf(0.0001, float(settings.music))) + MUSIC_BASE_DB

func _setup_input() -> void:
	var map := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "interact": [KEY_E], "lamp": [KEY_F],
		"crouch": [KEY_CTRL, KEY_C], "sprint": [KEY_SHIFT], "wave": [KEY_H], "pause": [KEY_ESCAPE], "cart": [KEY_G],
		"talk": [KEY_V], "map": [KEY_M], "bait": [KEY_Q], "water": [KEY_R],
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
	# gamepad: Steam Deck and controllers
	var pads := {"jump": JOY_BUTTON_A, "interact": JOY_BUTTON_X, "lamp": JOY_BUTTON_Y,
		"crouch": JOY_BUTTON_LEFT_STICK, "sprint": JOY_BUTTON_LEFT_SHOULDER, "wave": JOY_BUTTON_RIGHT_SHOULDER, "pause": JOY_BUTTON_START,
		"talk": JOY_BUTTON_DPAD_DOWN, "map": JOY_BUTTON_DPAD_UP, "cart": JOY_BUTTON_DPAD_LEFT, "bait": JOY_BUTTON_DPAD_RIGHT, "water": JOY_BUTTON_B}
	for a in pads:
		var jb := InputEventJoypadButton.new()
		jb.button_index = pads[a]
		InputMap.action_add_event(a, jb)
	for a in [["move_left", JOY_AXIS_LEFT_X, -1.0], ["move_right", JOY_AXIS_LEFT_X, 1.0], ["move_forward", JOY_AXIS_LEFT_Y, -1.0], ["move_back", JOY_AXIS_LEFT_Y, 1.0]]:
		var jm := InputEventJoypadMotion.new()
		jm.axis = a[1]
		jm.axis_value = a[2]
		InputMap.action_add_event(a[0], jm)
	for a in ["look_left", "look_right", "look_up", "look_down"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.15)
	for a in [["look_left", JOY_AXIS_RIGHT_X, -1.0], ["look_right", JOY_AXIS_RIGHT_X, 1.0], ["look_up", JOY_AXIS_RIGHT_Y, -1.0], ["look_down", JOY_AXIS_RIGHT_Y, 1.0]]:
		var jm2 := InputEventJoypadMotion.new()
		jm2.axis = a[1]
		jm2.axis_value = a[2]
		InputMap.action_add_event(a[0], jm2)
