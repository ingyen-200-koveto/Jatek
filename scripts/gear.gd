class_name Gear
extends RefCounted
## The team's gear, bought from the night's money: what the snails go into (from a small plastic
## bucket up to a milk can on the back) and what they are picked with (from bare hands up to a cage of
## wires that is rolled over them). Everyone on the team uses the same gear. And the handcart: the team
## has one of it, with room for five of those containers (see Cart).

const CONTAINERS := [
	{"id": "vodor", "cap": 1.0, "speed": 1.0, "kind": "hand", "icon": "bucket"},
	{"id": "zomanc", "cap": 1.6, "speed": 1.0, "kind": "hand", "icon": "enamel"},
	{"id": "kosar", "cap": 2.4, "speed": 1.0, "kind": "hand", "icon": "basket"},
	{"id": "zsak", "cap": 3.3, "speed": 0.97, "kind": "sack", "icon": "sack"},
	{"id": "taska", "cap": 4.2, "speed": 0.97, "kind": "front", "icon": "applebag"},
	{"id": "puttony", "cap": 5.5, "speed": 0.95, "kind": "back", "icon": "backbasket"},
	{"id": "kanna", "cap": 7.5, "speed": 0.94, "kind": "back", "icon": "milkcan"},
]
const TOOLS := [
	# pace: how quick one pick is (see FpView.PICK, that is at 1.0); better tools are quicker
	{"id": "kez", "reach": 2.3, "sweep": 0.0, "icon": "glove", "pace": 0.84, "prompt": "prompt_pick"},
	{"id": "csipesz", "reach": 2.9, "sweep": 0.0, "icon": "tongs", "pace": 1.22, "prompt": "prompt_pick"},
	{"id": "fogo", "reach": 3.4, "sweep": 0.0, "icon": "grabber", "pace": 1.45, "prompt": "prompt_pick"},
	{"id": "kanal", "reach": 3.4, "sweep": 0.45, "icon": "scoop", "pace": 1.0, "prompt": "prompt_scoop"},     # takes the close neighbours too
	{"id": "gereblye", "reach": 3.4, "sweep": 1.1, "icon": "rake", "pace": 1.0, "prompt": "prompt_rake"},     # sweeps in everything around
	{"id": "halo", "reach": 3.5, "sweep": 1.6, "icon": "net", "pace": 1.0, "prompt": "prompt_net"},           # one swing takes a whole patch
	{"id": "gurito", "reach": 3.5, "sweep": 0.8, "icon": "roller", "pace": 1.0, "prompt": "prompt_roll", "roll": true},     # held down, it takes whatever it rolls over
]

## The handcart: how they stand in it, like the five on a dice (x, z), and how fast one walks with it:
## a little slower with every full one.
const PLACES := [Vector2(-0.142, -0.292), Vector2(0.142, -0.292), Vector2(0.0, 0.0), Vector2(-0.142, 0.292), Vector2(0.142, 0.292)]
const BED_Y := 0.319
const PULL := 0.94
const PULL_FULL := 0.022

## How fast one still walks with so many full buckets behind: on air tyres it hardly shows.
static func pull_k(full: int) -> float:
	return 1.0 - 0.008 * full if Game.gear_lv("cart") >= 2 else PULL - PULL_FULL * full
## How big each kind of container is in the bed, which way round, and on the hook in front.
const IN_CART := {
	"vodor": [0.88, 0.0, 0.90], "zomanc": [0.90, 0.0, 0.90], "kosar": [0.60, PI / 2, 0.66], "zsak": [0.84, 0.0, 0.76],
	"taska": [0.82, PI / 2, 0.0], "puttony": [0.66, PI / 2, 0.0], "kanna": [0.80, PI / 2, 0.0],
}

## The middle of a container's opening (world).
static func mouth_of(n: Node3D) -> Vector3:
	if n.has_meta("open"):
		return n.global_transform * Vector3(0.10, float(n.get_meta("grip", 0.5)) + 0.02, 0.0)
	return n.global_transform * Vector3(0, float(n.get_meta("fill_hi", 0.25)) + 0.05, 0)

static func container_tier() -> int:
	return clampi(Game.gear_lv("bucket"), 0, CONTAINERS.size() - 1)

static func tool_tier() -> int:
	return clampi(Game.gear_lv("tool"), 0, TOOLS.size() - 1)

static func container() -> Dictionary:
	return CONTAINERS[container_tier()]

static func tool() -> Dictionary:
	return TOOLS[tool_tier()]

## How quick the hand is with this tool.
static func pace() -> float:
	return float(tool().get("pace", 1.0))

## What the container holds; a team full of paprika potatoes carries more of it.
static func capacity() -> float:
	return plain_capacity() * (Village.STEW_K if Game.kit.has("paprikas") else 1.0)

static func plain_capacity() -> float:
	return float(container().cap)

static func reach() -> float:
	return float(tool().reach)

## How far around the aimed snail the tool gathers others in one go (0 = just the one).
static func sweep_r() -> float:
	return float(tool().get("sweep", 0.0))

static func sweeps() -> bool:
	return sweep_r() > 0.0

## The wire cage: it is not one press, one pick, but held down and pushed along.
static func rolls() -> bool:
	return tool().has("roll")

## Better gear wants more snails about.
static func crowd_k() -> float:
	return 1.0 + 0.09 * container_tier() + 0.10 * tool_tier()

# --- models ------------------------------------------------------------------------------------
# Everything is modelled in tools/blender/gear.py and gear2.py. A container stands on its bottom at the origin and
# carries metadata:
#   heap (MultiMeshInstance3D), fill (its Node3D), fill_lo / fill_hi (heights of the snails' level),
#   grip (height of the middle of the handle), bar (how a hand closes round it), handle (the Node3D
#   that folds down on its hinges, or null), body (a MeshInstance3D with the blend shape "tele").

const GLB := "res://assets/props/gear.glb"
const GLB2 := "res://assets/props/gear2.glb"       # the later ones: grabber, net, cage, orchard bag, milk can, balloon tyres
const ZSAK := "res://assets/props/zsak_kez.glb"    # the jute sack in a hand (tools/blender/zsak_kez.py)
const WEAR := "res://assets/props/wear.glb"        # lamps, boots, coats (tools/blender/wear.py)
const SHED := "res://assets/props/shed.glb"        # the shed and what is always in it (shed.py)
const VAN := "res://assets/props/caravan.glb"      # the caravan from outside (tools/blender/caravan.py)
const ROOM := "res://assets/props/caravan_in.glb"  # and what is in it (rooms.py)
const TANKS := "res://assets/props/tanks.glb"      # the terrariums and the aquarium (tanks.py)
const GARDEN := "res://assets/props/garden.glb"    # what grows and stands in the garden (garden.py)
const YARD := "res://assets/props/yard.glb"        # the map board and the yard's furniture (yard.py)
const FALU := "res://assets/props/falu.glb"        # the village: houses, shop, lamp posts (falu.py)
const BUTOR := "res://assets/props/butor.glb"      # what stands in the houses (butor.py)
const VIDEK := "res://assets/props/videk.glb"      # castle, mill, railway, boat, lost things (videk.py)
const HID := "res://assets/props/hid.glb"          # the stone bridge and the ruin (hid.py)
const TEMPLOM := "res://assets/props/templom.glb"  # the church (templom.py)
const MEZO := "res://assets/props/mezo.glb"        # out in the fields, the marsh and the wood (mezo.py)
const HEGY := "res://assets/props/hegy.glb"        # the press house on the vineyard hill (hegy.py)
const PINCE := "res://assets/props/pince.glb"      # the stone doorways of the old cellar (pince.py)
const PINCE2 := "res://assets/props/pince2.glb"    # what stands in its further rooms (pince_mely.py)
const FELV := "res://assets/props/felvasarlo.glb"   # the snail buyer's van and stall (felvasarlo.py)
const BUSZ := "res://assets/props/busz.glb"        # the old coach the caravan is traded up for (busz.py)
const SZINPAD := "res://assets/props/szinpad.glb"  # the festival's stage, mended and in ruins (szinpad.py)
const BARLANG := "res://assets/props/barlang.glb"  # the cave behind the cellar (barlang_shape.py)
const FARM := "res://assets/props/farm.glb"
const TORONY := "res://assets/props/torony.glb"              # the water tower and what it feeds (tools/blender/torony.py)
const RADIO := "res://assets/props/radio.glb"                # the radio station (tools/blender/radio.py)        # the snail ranch and the pumpkin patch at home (farm.py)
const KIS := "res://assets/props/aprosag.glb"      # what goes along for one night, and the kettle at home (aprosag.py)
const STORED := ["pince_krumpli", "pince_zsak1", "pince_zsak2", "pince_polc", "pince_polc_uveg", "pince_szarny_b", "pince_szarny_j",      # dry in the damp cellar
	"oriashordo_a", "oriashordo_b", "oriashordo_c", "hordoletra", "palacktarto", "palack_a", "palack_b", "palack_a_tav", "palack_b_tav",
	"ust", "ust_parazs", "kad", "korso_a", "korso_b",
	"haz_bent_p", "haz_bent_p_szin", "haz_bent_c", "haz_bent_c_szin", "malomko"]              # and in the houses
const OUT_THERE := ["feszer_kint", "cegtabla", "ladak", "farakas", "tonk", "talicska",     # parts of these two the rain gets to
	"haz", "ajto", "csapo", "csipke", "alvaz", "parkany", "teto", "kakas_allo", "kakas", "lepcso", "labtorlo", "felirat", "falilampa",
	"agyas", "salata_a", "salata_b", "salata_c", "hordo", "hordo_cso", "komposzt", "uveghaz", "uveghaz_ajto", "telek",
	"terkep_allvany", "terkep_szarny", "kapufelfa", "kapu", "karo", "postalada", "pad_dio", "lampaoszlop", "cserep", "muskatli_a", "muskatli_b", "kocsi_alvaz", "kocsi_teto", "kocsi_csapo", "kreta", "ladak_felv", "zsak", "allvany",
	"busz", "busz_alvaz", "busz_kepek", "busz_stop", "busz_ajto", "busz_csapo", "busz_csipke", "busz_udvar"]
static var _meshes := {}                           # file -> {name: Mesh}
static var _shades := {}                           # file -> {name: Mesh that throws its shadow}
static var _mats := {}

## A mesh from one of the model files with the game's materials on it.
static func part(n: String, pos := Vector3.ZERO, glb := GLB) -> MeshInstance3D:
	Game.breathe()
	_open(glb)
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = _meshes[glb].get(n)
	mi.position = pos
	Konnyu.shadow_by(mi, _shades[glb].get(n))
	return mi

## The mesh alone, and what throws its shadow (null: it does so itself).
static func mesh_of(n: String, glb := GLB) -> Mesh:
	_open(glb)
	return _meshes[glb].get(n)

static func _open(glb: String) -> void:
	if _meshes.has(glb):
		return
	var all := {}
	var shades := {}
	var light := Konnyu.of(glb)
	if light:
		all = light.meshes
		shades = light.shades
	else:
		var root := (load(glb) as PackedScene).instantiate()
		for c: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			all[String(c.name)] = c.mesh
		root.free()
	for n: String in all:
		var me: ArrayMesh = all[n]
		var dry: bool = (glb in [SHED, VAN, ROOM, TANKS, GARDEN, YARD, FELV, BUSZ, BUTOR] and not (n in OUT_THERE or (glb == FELV and n == "kocsi"))) or n in STORED
		for i in me.get_surface_count():
			var m := me.surface_get_material(i)
			var of := me.surface_get_name(i) if light else (String(m.resource_name) if m else "")
			me.surface_set_material(i, mat(of if of != "" else "plastic", dry))
	_meshes[glb] = all
	_shades[glb] = shades

## What the gear is made of: colour map, normal map, their mean brightness, tiles a metre, roughness,
## metal, relief, what is under the paint (colour, metal, roughness), and how often its flakes repeat.
const MATS := {
	"plastic": ["paint", "paint", 0.78, 4.0, 0.62, 0.0, 0.6],
	"painted": ["paint", "wood_fine", 0.78, 4.0, 0.95, 0.0, 0.8, Color(0.52, 0.42, 0.31), 0.0, 0.9],
	"painted_steel": ["paint", "paint", 0.78, 4.0, 0.7, 0.0, 0.8, Color(0.62, 0.62, 0.62), 0.85, 0.45],
	"glaze": ["paint", "paint", 0.78, 4.0, 0.36, 0.0, 0.5, Color(0.12, 0.1, 0.1), 0.3, 0.75],
	"black": ["paint", "rust", 0.78, 5.0, 1.1, 0.4, 0.8],
	"iron": ["metal", "rust", 0.62, 7.0, 1.15, 0.55, 0.9],
	"wire": ["metal", "paint", 0.55, 9.0, 0.9, 0.6, 0.5],
	"steel": ["metal", "paint", 0.5, 7.0, 0.85, 0.55, 0.5],
	"wood": ["wood_fine", "wood_fine", 0.5, 4.0, 0.92, 0.0, 1.0],
	"cane": ["wood_fine", "wood_fine", 0.5, 7.0, 1.25, 0.0, 0.9],
	"rubber": ["rubber", "rubber", 0.6, 7.0, 0.75, 0.0, 0.8],
	"leather": ["leather", "leather", 0.63, 5.0, 0.95, 0.0, 0.7, Color(0.36, 0.22, 0.13), 0.0, 0.9],
	"canvas": ["fabric", "fabric", 0.55, 7.0, 1.0, 0.0, 1.0],
	"burlap": ["burlap", "burlap", 1.0, 8.0, 1.0, 0.0, 1.0],
	"beam": ["wood_fine", "wood_fine", 0.5, 1.5, 1.05, 0.0, 1.4],
	"fal": ["paint", "wood_fine", 0.78, 1.4, 0.98, 0.0, 0.9, Color(0.50, 0.43, 0.35), 0.0, 0.92, 1.13],
	"deszka": ["paint", "wood_fine", 0.78, 1.4, 0.86, 0.0, 0.42, Color(0.50, 0.43, 0.35), 0.0, 0.92, 1.13],     # the caravan's painted boards
	"card": ["felt", "felt", 0.42, 3.0, 1.05, 0.0, 0.18],
	"bark": ["bark_furrowed", "bark_furrowed", 0.13, 3.0, 1.4, 0.0, 1.2],
	"kereg": ["bark_furrowed", "bark_furrowed", 0.13, 11.0, 1.4, 0.0, 1.0],           # the same on sticks as thin as a finger
	"parna": ["moss", "moss", 0.09, 17.0, 1.0, 0.0, 1.0],                             # and cushions of moss
	"clay": ["paint", "rubber", 0.78, 5.0, 1.35, 0.0, 0.7],
	"lemez": ["paint", "paint", 0.78, 1.6, 0.55, 0.0, 0.4, Color(0.62, 0.63, 0.62), 0.8, 0.42, 2.2],      # car-body paint on sheet metal
	"alu": ["paint", "paint", 0.78, 3.0, 0.52, 0.75, 0.35],
	"arany": ["paint", "paint", 0.78, 5.0, 0.40, 0.9, 0.3],
	"rez": ["paint", "paint", 0.78, 3.0, 0.52, 0.55, 0.35],                                   # copper
	"lino": ["vinyl", "paint", 0.6, 1.6, 0.8, 0.0, 0.3],
	"gyapju": ["knit", "knit", 0.46, 10.0, 1.0, 0.0, 1.0],
	"filc": ["felt", "felt", 0.42, 9.0, 1.0, 0.0, 0.8],
	"vaszon": ["twill", "twill", 0.33, 14.0, 1.0, 0.0, 0.8],
	"moha": ["moss", "moss", 0.09, 6.0, 1.0, 0.0, 1.0],
	"fold": ["mud", "mud", 0.085, 2.6, 1.3, 0.0, 1.2],
	"vakolat": ["vakolat", "vakolat", 0.715, 0.5, 1.0, 0.0, 1.0, Color(0.50, 0.43, 0.34), 0.0, 0.96, 0.42],      # lime on mud brick
	"ko": ["ko", "ko", 0.49, 1.0, 1.0, 0.0, 1.0],
	"cserep": ["cserep", "cserep", 0.508, 0.83, 1.0, 0.0, 0.9],
	"zsindely": ["zsindely", "zsindely", 0.43, 1.667, 1.0, 0.0, 1.0],                     # asphalt shingles
	"falfestek": ["paint", "paint", 0.78, 0.9, 1.1, 0.0, 0.5],                              # the painted walls of a kitchen
	"tapeta": ["tapeta", "paint", 0.88, 2.0, 1.0, 0.0, 0.3],                                # wallpaper (tools/szovet_tex.py)
	"kockas": ["kockas_piros", "twill", 1.0, 13.9, 1.0, 0.0, 0.6],                          # gingham, red and blue
	"kockas_kek": ["kockas_kek", "twill", 1.0, 13.9, 1.0, 0.0, 0.6],
	"mackinaw": ["kockas_fekete", "felt", 1.0, 10.0, 1.0, 0.0, 0.8],                        # a lumberjack's coat
	"szalma": ["szalma", "szalma", 0.52, 1.25, 1.0, 0.0, 1.0],
}

## Painted on a wall: the picture alone, cut out where it is clear (shaders/festett.gdshader).
static func _painted(tex: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/festett.gdshader")
	m.set_shader_parameter("paint", load("res://assets/textures/%s.png" % tex))
	return m

## dry = under a roof: rain never wets it.
static func mat(n: String, dry := false) -> Material:
	if n == "viz":
		dry = false
	var key := n + ("|dry" if dry else "")
	if _mats.has(key):
		return _mats[key]
	var out: Material
	match n:
		"viz":
			# what stands in a barrel or a dish; the world they are in lights it (World._small_water)
			var m := ShaderMaterial.new()
			World.water_look(m, "water")
			m.set_shader_parameter("murk", Vector3(0.020, 0.021, 0.014))
			m.set_shader_parameter("drinks", Vector3(5.0, 5.0, 7.0))
			m.set_shader_parameter("chop", 0.22)
			m.set_shader_parameter("banks", 0.30)
			out = m
		"ablak":
			# lit or dark: each window's own `lit`
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/ablak.gdshader")
			out = m
		"enamel":
			var m := StandardMaterial3D.new()
			m.albedo_texture = load("res://assets/textures/gear_enamel_col.png")
			m.roughness_texture = m.albedo_texture
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
			m.normal_enabled = true
			m.normal_texture = load("res://assets/textures/gear_enamel_nrm.png")
			m.vertex_color_use_as_albedo = true
			out = m
		"festes", "csigahaz", "tabla_bolt", "kocsi", "busz", "jelek":
			# the hand-painted snails on the wagon, and its number plate; the caravan's name; the buyer's van; the bus;
			# the signs of the ranch, the pumpkins, the water tower and the radio station (tools/jelek.py)
			out = _painted({"festes": "gear_festes", "csigahaz": "tabla_csigahaz"}.get(n, n))
		"busz_fel":
			# the lit board over the windscreen of the bus and the clocks on its dashboard
			out = _painted("busz")
			out.set_shader_parameter("dim", 0.55)
			out.set_shader_parameter("rough", 0.35)
			out.set_shader_parameter("glow", Color(1.0, 0.86, 0.62))
			out.set_shader_parameter("glow_k", 1.3)
		"jelek_fel":
			# ON AIR, lit from behind
			out = _painted("jelek")
			out.set_shader_parameter("dim", 0.6)
			out.set_shader_parameter("rough", 0.3)
			out.set_shader_parameter("glow", Color(1.0, 0.62, 0.5))
			out.set_shader_parameter("glow_k", 2.2)
		"jelzo":
			# the red lamps on whatever stands higher than the trees
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/jelzo.gdshader")
			out = m
		"busz_villogo":
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/villogo.gdshader")
			out = m
		"pecset":
			var m := StandardMaterial3D.new()
			m.albedo_texture = load("res://assets/textures/gear_pecset.png")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.95
			out = m
		"reflector":
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.8, 0.06, 0.04)
			m.roughness = 0.12
			m.emission_enabled = true
			m.emission = Color(0.5, 0.02, 0.01)
			m.emission_energy_multiplier = 0.35
			out = m
		"glass":
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(1.0, 0.93, 0.78, 0.22)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.06
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			out = m
		"jar":
			# jam jars and window panes: vertex colour, its alpha how much you see of the glass
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.07
			m.metallic_specular = 0.65
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			out = m
		"acryl":
			# the caravan's tinted panes: vertex colour, its alpha how dark they are
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.08
			m.metallic_specular = 0.8
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			out = m
		"lens":
			# a headlamp's glass while it is off: clear, with a sheen; light_lens() makes it glow
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.05
			m.metallic_specular = 0.9
			out = m
		"level":
			# leaves and stalks of what grows in the garden and the tanks
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/level.gdshader")
			m.set_shader_parameter("outdoor", 0.0 if dry else 1.0)
			out = m
		"kepek":
			# whatever hangs on a wall: tools/drawings.py puts them all on one sheet
			var m := StandardMaterial3D.new()
			m.albedo_texture = load("res://assets/textures/kepek.png")
			m.roughness = 0.6
			out = m
		"szinpad_kep":
			# the festival's painted boards (tools/szinpad_kepek.py); on the old ones the sun has been at them
			var m := StandardMaterial3D.new()
			m.albedo_texture = load("res://assets/textures/szinpad_kep.png")
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.72
			out = m
		"terkep":
			# grandpa's map and the papers pinned round it (tools/terkep.py)
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/terkep.gdshader")
			m.set_shader_parameter("painted", load("res://assets/textures/terkep.png"))
			m.set_shader_parameter("sketch", load("res://assets/textures/terkep_vazlat.png"))
			m.set_shader_parameter("places", load("res://assets/textures/terkep_maszk.png"))
			out = m
		"terkep2":
			# its second sheet, the lower valley: that has been open from the start
			var m := StandardMaterial3D.new()
			m.albedo_texture = load("res://assets/textures/terkep2.png")
			m.roughness = 0.92
			m.metallic_specular = 0.25
			out = m
		"erny":
			# a lampshade with the light on behind the cloth
			var m := MeshLib.std(Color.WHITE, 0.9, 0.0, Color(1.0, 0.60, 0.26), 0.42)
			m.vertex_color_use_as_albedo = true
			out = m
		"vilagit":
			# the snail buyer's big snail, with a lamp in it
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/vilagito.gdshader")
			m.set_shader_parameter("col_tex", load("res://assets/textures/oriascsiga_col.png"))
			m.set_shader_parameter("nrm_tex", load("res://assets/textures/oriascsiga_nrm.png"))
			out = m
		"izzosor":
			# and the bulbs on his board
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/izzosor.gdshader")
			out = m
		"izzo":
			# bulbs that are lit
			out = MeshLib.std(Color(1.0, 0.85, 0.6), 0.3, 0.0, Color(1.0, 0.72, 0.38), 5.0)
		"feny":
			# a light tube that is on
			out = MeshLib.std(Color(1.0, 0.98, 0.93), 0.3, 0.0, Color(1.0, 0.96, 0.86), 3.5)
		"reflective":
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/reflective.gdshader")
			out = m
		"parazs":
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/parazs.gdshader")
			out = m
		"tv_kep":
			# whatever is on just now
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/tv.gdshader")
			out = m
		"flame":
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(1.0, 0.72, 0.3)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.62, 0.22)
			m.emission_energy_multiplier = 5.0
			out = m
		_:
			var d: Array = MATS.get(n, MATS.plastic)
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/gear.gdshader")
			m.set_shader_parameter("col_tex", load("res://assets/textures/%s_col.png" % d[0]))
			m.set_shader_parameter("nrm_tex", load("res://assets/textures/%s_nrm.png" % d[1]))
			m.set_shader_parameter("wear_tex", load("res://assets/textures/gear_wear.png"))
			var g := 1.0 / float(d[2])
			m.set_shader_parameter("tint", Color(g, g, g).linear_to_srgb())
			m.set_shader_parameter("tiles", float(d[3]))
			m.set_shader_parameter("rough_mul", float(d[4]))
			m.set_shader_parameter("metal", float(d[5]))
			m.set_shader_parameter("bump", float(d[6]))
			if d.size() > 7:
				m.set_shader_parameter("bare", d[7])
				m.set_shader_parameter("bare_metal", float(d[8]))
				m.set_shader_parameter("bare_rough", float(d[9]))
			if d.size() > 10:
				m.set_shader_parameter("wear_tiles", float(d[10]))
			m.set_shader_parameter("outdoor", 0.0 if dry else 1.0)
			out = m
	_mats[key] = out
	return out

## The snails in a container: a heap of shells that starts as a handful on the bottom and then rises.
## lo and hi are the heights of its foot when nearly empty and when full, low how much narrower the
## container is down there.
static func _heap(n: Node3D, shape: String, lo: float, hi: float, low: Vector2, fine: bool, wide := 1.0) -> void:
	var f := Node3D.new()
	f.name = "Fill"
	n.add_child(f)
	var at: Array = Heaps.AT[shape]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = MeshLib.shell_mesh(72, 14) if fine else MeshLib.shell_mesh(40, 10)
	mm.instance_count = at.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in at.size():
		var p: Vector4 = at[i]
		# lying any way up
		var b := Basis(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf() * TAU)
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * p.w * 1.06), Vector3(p.x * wide, p.y, p.z * wide)))
		mm.set_instance_custom_data(i, Color(rng.randf() * 50.0, 0, 0, 0))
	var h := MultiMeshInstance3D.new()
	h.multimesh = mm
	h.material_override = MeshLib.shell_material()
	for q in [["tint", Vector3(1, 1, 1)], ["highlight", 0.0], ["seed", 0.0], ["bands", 0.0], ["sense", 0.0]]:
		h.set_instance_shader_parameter(q[0], q[1])
	f.add_child(h)
	# the dark mass under them once the level has left the bottom
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var ring: Array = Heaps.LEVEL[shape]
	var mid := Vector2.ZERO
	for v in ring:
		mid += v / float(ring.size())
	for i in ring.size():
		var a: Vector2 = ring[i] * wide
		var b: Vector2 = ring[(i + 1) % ring.size()] * wide
		st.add_vertex(Vector3(mid.x, 0, mid.y))
		st.add_vertex(Vector3(a.x, 0, a.y))
		st.add_vertex(Vector3(b.x, 0, b.y))
	var u := MeshLib.mi(st.commit(), MeshLib.std(Color(0.09, 0.055, 0.03), 0.8), Vector3(0, 0.004, 0))
	u.name = "Under"
	f.add_child(u)
	n.set_meta("heap", h)
	n.set_meta("fill", f)
	n.set_meta("under", u)
	n.set_meta("fill_lo", lo)
	n.set_meta("fill_hi", hi)
	n.set_meta("fill_low", low)

## A container; fine = close to the eyes, so its shells get more detail.
static func container_model(tier: int, fine := false) -> Node3D:
	var n := Node3D.new()
	var id: String = CONTAINERS[clampi(tier, 0, CONTAINERS.size() - 1)].id
	n.set_meta("id", id)
	n.set_meta("bar", "wood")
	match id:
		"vodor":
			n.add_child(part("vodor_test"))
			_handle(n, "vodor_ful", 0.2285)
			_heap(n, "round", 0.010, 0.105, Vector2(0.894, 0.894), fine)
			n.set_meta("grip", 0.415)
		"zomanc":
			n.add_child(part("zomanc_test"))
			n.add_child(part("zomanc_kek"))
			_handle(n, "zomanc_ful", 0.2425)
			_heap(n, "round", 0.011, 0.112, Vector2(0.906, 0.906), fine, 1.05)
			n.set_meta("grip", 0.44)
		"kosar":
			n.add_child(part("kosar_test"))
			_heap(n, "oval", 0.016, 0.080, Vector2(0.847, 0.847), fine)
			n.set_meta("grip", 0.4155)
		"zsak":
			var b := part("zsak_test")
			n.add_child(b)
			_heap(n, "sack", 0.045, 0.205, Vector2(0.68, 0.74), fine)
			n.set_meta("body", b)
			n.set_meta("grip", 0.507)
		"puttony":
			n.add_child(part("puttony_test"))
			_heap(n, "back", 0.03, 0.43, Vector2(0.624, 0.624), fine)
		"taska":
			n.add_child(part("taska_test", Vector3.ZERO, GLB2))
			_heap(n, "bag", 0.020, 0.215, Vector2(0.82, 0.70), fine)
		"kanna":
			n.add_child(part("kanna_test", Vector3.ZERO, GLB2))
			_heap(n, "can", 0.020, 0.330, Vector2.ONE, fine)
	return n

## A container the way a hand carries it. That is how it stands, but for the sack: nobody holds that by its open rim.
## Its neck is gathered in the fist (`grip` over its bottom, the origin), the mouth is a frill above it, and it hangs.
static func held_model(tier: int, fine := false) -> Node3D:
	if String(CONTAINERS[clampi(tier, 0, CONTAINERS.size() - 1)].id) != "zsak":
		return container_model(tier, fine)
	var n := Node3D.new()
	var b := part("zsak_kez" if fine else "zsak_kez_b", Vector3.ZERO, ZSAK)
	n.add_child(b)
	n.set_meta("id", "zsak")
	n.set_meta("bar", "neck")
	n.set_meta("body", b)
	n.set_meta("grip", 0.519)
	n.set_meta("open", 0.0)
	return n

## Half of how deep it is, front to back.
static func half_depth(n: Node3D) -> float:
	var r := 0.0
	for c in n.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh:
			r = maxf(r, (c as MeshInstance3D).mesh.get_aabb().size.z * 0.5)
	return clampf(r, 0.10, 0.19)

## A container set down somewhere. Nobody leaves a sack gaping: its neck is tied up with a cord, and it stands on what is in it.
static func tied_model(tier: int, fine := false) -> Node3D:
	if String(CONTAINERS[clampi(tier, 0, CONTAINERS.size() - 1)].id) != "zsak":
		return container_model(tier, fine)
	var n := held_model(tier, fine)
	var c := part("zsak_kotes", Vector3.ZERO, ZSAK)
	n.add_child(c)
	n.set_meta("cord", c)
	_sack_shape(n)
	return n

## The mouth of a sack held by its neck falls open towards its +x, 0..1; the fist keeps the other side.
static func open_mouth(n: Node3D, o: float) -> void:
	if not n.has_meta("open") or float(n.get_meta("open")) == o:
		return
	n.set_meta("open", o)
	_sack_shape(n)

static func _sack_shape(n: Node3D) -> void:
	var b := n.get_meta("body") as MeshInstance3D
	var f := float(n.get_meta("full", 0.0))
	var o := float(n.get_meta("open"))
	if n.has_meta("cord"):
		f = maxf(f, 0.55)
		b.position.y = -0.079 * f          # the fuller it is, the higher its bottom lies in the net
		(n.get_meta("cord") as Node3D).position.y = float(n.get_meta("grip")) + b.position.y
	b.set_blend_shape_value(0, f)
	b.set_blend_shape_value(1, o * (1.0 - f))
	b.set_blend_shape_value(2, o * f)
	if n.has_meta("bell"):
		# it lies on the cloth, which leans out the more the fuller it is
		var t := n.get_meta("bell") as Node3D
		t.position = Vector3(0.012, float(n.get_meta("grip")) - 0.052 + b.position.y, 0.040 + f * (0.015 + 0.010 * f))
		t.basis = Basis(Vector3.RIGHT, -deg_to_rad(18.0 + f * (4.5 + 15.0 * f))) * Basis(Vector3.UP, 0.25)

## Where it hangs on those that are worn: on the outside, from the leather rim of the bag, the basket's rim, the can's ear.
const BELL_AT := {"taska": [Vector3(0.120, 0.300, 0.118), 0.35], "puttony": [Vector3(0.158, 0.535, 0.150), 0.85], "kanna": [Vector3(0.150, 0.405, 0.075), 1.35]}

## Nell's cowbell on a bucket, beside where the hand goes: only on nights it was bought for.
static func bell_on(n: Node3D) -> void:
	var id := String(n.get_meta("id"))
	if not Game.kit.has("kolomp"):
		return
	if n.has_meta("open"):
		# tied round the sack's neck, under the fist
		var t := part("kolomp", Vector3.ZERO, KIS)
		n.add_child(t)
		n.set_meta("bell", t)
		_sack_shape(n)
		return
	if BELL_AT.has(id):
		var w := part("kolomp", BELL_AT[id][0], KIS)
		w.rotation.y = BELL_AT[id][1]
		n.add_child(w)
		return
	var on: Node3D = n.get_meta("handle") if n.has_meta("handle") else n
	var holder: MeshInstance3D = on if on is MeshInstance3D else n.get_child(0)
	var x := 0.078
	var top := -INF
	for s in holder.mesh.get_surface_count():
		for v: Vector3 in holder.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if absf(v.x - x) < 0.012 and v.y > top:
				top = v.y
	if top == -INF:
		return
	var z := 0.0
	var near := INF
	for s in holder.mesh.get_surface_count():
		for v: Vector3 in holder.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if absf(v.x - x) < 0.012 and top - v.y < near:
				near = top - v.y
				z = v.z
	var b := part("kolomp", Vector3(x, top - 0.007, z), KIS)
	b.rotation.y = 0.25
	holder.add_child(b)

## The handle on its hinges; it stands up in the hand and falls down when the bucket is put down.
static func _handle(n: Node3D, name: String, y: float) -> void:
	var h := part(name, Vector3(0, y, 0))
	n.add_child(h)
	n.set_meta("handle", h)

## Puts the container down: the handle flops over on the rim.
static func lay_handle(n: Node3D, side := 1.0) -> void:
	if n.has_meta("handle"):
		(n.get_meta("handle") as Node3D).rotation.x = side * 1.62

## The hand wagon. The body stands on its back wheels; the front axle (meta front) turns under the
## bed and carries the drawbar (meta handle), whose cross grip is handle_len from its bolt. Where the
## puller's own container hangs in front is meta hook.
static func cart_model(tier := 1) -> Node3D:
	var n := Node3D.new()
	n.set_meta("id", "kocsi")
	for k in ["kocsi_test", "kocsi_festes", "kocsi_tabla"]:
		n.add_child(part(k))
	var front := Node3D.new()
	front.name = "Front"
	front.position = Vector3(0, 0, -0.28)
	n.add_child(front)
	front.add_child(part("kocsi_elso"))
	var bar := part("kocsi_rud", Vector3(0, 0.132, -0.105))
	front.add_child(bar)
	var wheels: Array = []
	var tyre := "kocsi2_kerek_" if tier >= 2 else "kocsi_kerek_"
	var of := GLB2 if tier >= 2 else GLB
	for sx in [-1.0, 1.0]:
		var back := part(tyre + "h", Vector3(sx * 0.329, 0.155, 0.28), of)
		n.add_child(back)
		var fore := part(tyre + "e", Vector3(sx * 0.319, 0.130, 0), of)
		front.add_child(fore)
		wheels.append([back, 0.155])
		wheels.append([fore, 0.130])
	# a storm lantern on its hook at the back
	var lamp := part("kocsi_lampas", Vector3(0.265, 0.664, 0.584))
	n.add_child(lamp)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, -0.095, 0)
	glow.light_color = Color(1.0, 0.68, 0.34)
	glow.light_energy = 0.55
	glow.omni_range = 2.6
	glow.omni_attenuation = 1.4
	glow.shadow_enabled = false
	lamp.add_child(glow)
	n.set_meta("front", front)
	n.set_meta("handle", bar)
	n.set_meta("handle_len", 0.86)
	n.set_meta("wheels", wheels)
	n.set_meta("lamp", lamp)
	n.set_meta("glow", glow)
	var hook := Node3D.new()
	hook.position = CART_HOOK
	n.add_child(hook)
	n.set_meta("hook", hook)
	return n

const CART_HOOK := Vector3(0, 0.656, -0.617)

## The team's container the way it stands in the handcart (or hangs from its hook, `up`): a holder with
## meta "box", the model itself.
static func in_cart(tier: int, up := false) -> Node3D:
	var h := Node3D.new()
	var id: String = CONTAINERS[clampi(tier, 0, CONTAINERS.size() - 1)].id
	var how: Array = IN_CART[id]
	var c := held_model(tier) if up else tied_model(tier)
	var k: float = how[2] if up else how[0]
	c.scale = Vector3.ONE * k
	if up:
		c.position.y = -float(c.get_meta("grip", 0.4)) * k
	else:
		c.rotation.y = how[1]
		lay_handle(c)
	set_fill(c, 0.0, 0)
	h.add_child(c)
	h.set_meta("box", c)
	return h

## Shows how full a container is: k = 0..1 of what it holds, count = how many snails are in it.
static func set_fill(n: Node3D, k: float, count: int) -> void:
	k = clampf(k, 0.0, 1.0)
	if n.has_meta("open"):
		# nobody sees into this one: it swells
		n.set_meta("full", sqrt(k))
		_sack_shape(n)
		return
	var f: Node3D = n.get_meta("fill")
	var h: MultiMeshInstance3D = n.get_meta("heap")
	var all := h.multimesh.instance_count
	var lo: float = n.get_meta("fill_lo")
	var hi: float = n.get_meta("fill_hi")
	# the first snails lie on the bottom one by one; the level rises once they cover it
	var shown := clampi(maxi(count, int(ceil(k * all * 2.5))), 0, all) if count > 0 else 0
	var up := clampf((k - 0.3) / 0.7, 0.0, 1.0)
	f.visible = shown > 0
	f.position.y = lerpf(lo, hi, up)
	h.multimesh.visible_instance_count = shown
	(n.get_meta("under") as Node3D).visible = up > 0.03
	var low: Vector2 = n.get_meta("fill_low")
	f.scale = Vector3(lerpf(low.x, 1.0, up), 1.0, lerpf(low.y, 1.0, up))
	var body = n.get_meta("body") if n.has_meta("body") else null
	if body is MeshInstance3D and (body as MeshInstance3D).get_blend_shape_count() > 0:
		(body as MeshInstance3D).set_blend_shape_value(0, sqrt(k))

# --- tools ---------------------------------------------------------------------------------------
# Tool models hold the grip at the origin and reach out along -Z; meta "tip" is the working end.

const TONGS_HINGE := 0.078             # the tongs' pin, behind the grip
const TONGS_OPEN := 0.062              # how far each arm swings out when open
const JAW := Vector3(0.0095, 0, -0.838)   # the grabber's jaws on their pins ...
const JAW_OPEN := 0.42                 # ... and how far each stands open
const NET_BAG := 0.265                 # how long the net's bag is, along each of its blend shapes
const CAGE_AT := Vector3(0, -0.012, -0.965)      # the rolling cage's axle ...
const CAGE_R := 0.122                  # ... and how high that is over the ground
const ROLL_R := 0.42                   # how near to the middle of its track a snail has to be (m)

static func tool_model(tier: int) -> Node3D:
	var n := Node3D.new()
	var id: String = TOOLS[clampi(tier, 0, TOOLS.size() - 1)].id
	n.set_meta("id", id)
	n.set_meta("tip", Vector3.ZERO)
	match id:
		"csipesz":
			var hinge := Node3D.new()
			hinge.position = Vector3(0, 0, TONGS_HINGE)
			n.add_child(hinge)
			hinge.add_child(part("csipesz_zsaner"))
			var arms: Array = []
			for i in 2:
				var piv := Node3D.new()
				hinge.add_child(piv)
				var a := part("csipesz_kar")
				a.rotation.z = PI * i
				piv.add_child(a)
				arms.append(piv)
			n.set_meta("arms", arms)
			n.set_meta("tip", Vector3(0, 0, TONGS_HINGE - 0.535))
			squeeze(n, 0.0)
		"kanal":
			n.add_child(part("kanal_test"))
			n.set_meta("bowl", true)
			n.set_meta("tip", Vector3(0, -0.03, -0.752))
		"gereblye":
			n.add_child(part("gereblye_test"))
			n.set_meta("tip", Vector3(0, -0.12, -0.85))
		"fogo":
			n.add_child(part("fogo_test", Vector3.ZERO, GLB2))
			var jaws: Array = []
			for sx in [1.0, -1.0]:
				var piv := Node3D.new()
				piv.position = Vector3(JAW.x * sx, JAW.y, JAW.z)
				n.add_child(piv)
				var j := part("fogo_pofa", Vector3.ZERO, GLB2)
				j.scale.x = sx
				piv.add_child(j)
				jaws.append(piv)
			var pull := part("fogo_ravasz", Vector3(0, -0.020, -0.072), GLB2)
			n.add_child(pull)
			n.set_meta("jaws", jaws)
			n.set_meta("trigger", pull)
			n.set_meta("tip", Vector3(0, 0, -0.934))
			squeeze(n, 0.0)
		"halo":
			n.add_child(part("halo_test", Vector3.ZERO, GLB2))
			var bag := part("halo_szak", Vector3.ZERO, GLB2)
			n.add_child(bag)
			n.set_meta("net", bag)
			n.set_meta("tip", Vector3(0, -0.02, -0.90))
			net_hang(n, Vector3(0, -1, 0.10))
		"gurito":
			n.add_child(part("gurito_nyel", Vector3.ZERO, GLB2))
			var cage := part("gurito_kosar", CAGE_AT, GLB2)
			n.add_child(cage)
			n.set_meta("cage", cage)
			n.set_meta("tip", CAGE_AT + Vector3(0, -CAGE_R, 0))
			_cage_heap(cage)
	return n

## Which way the net's bag hangs or trails: `to` in the tool's own space, as long as the bag is full of it.
static func net_hang(n: Node3D, to: Vector3) -> void:
	if not n.has_meta("net"):
		return
	var b := n.get_meta("net") as MeshInstance3D
	for i in 3:
		b.set_blend_shape_value(i, to[i])

## The snails in the rolling cage: they tumble in its lowest part and do not go round with it.
static func _cage_heap(cage: Node3D) -> void:
	var f := Node3D.new()
	f.name = "Heap"
	cage.add_child(f)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var all: Array = []
	for i in 7:
		var s := MeshLib.mi(MeshLib.shell_mesh(40, 10), MeshLib.shell_material())
		for q in [["tint", Vector3(1, 1, 1)], ["highlight", 0.0], ["seed", rng.randf() * 50.0], ["bands", 0.0], ["sense", 0.0]]:
			s.set_instance_shader_parameter(q[0], q[1])
		var r := rng.randf_range(0.060, 0.070)
		s.basis = Basis(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf() * TAU).scaled(Vector3.ONE * r)
		s.position = Vector3(lerpf(-0.125, 0.125, float(i) / 6.0), -CAGE_R + 0.040 + 0.030 * float(i % 2), 0.030 * sin(i * 2.4))
		s.visible = false
		f.add_child(s)
		all.append(s)
	cage.set_meta("heap", f)
	cage.set_meta("shells", all)

## Turns the cage by `a`, with so many snails in it.
static func cage_turn(n: Node3D, a: float, inside: int) -> void:
	if not n.has_meta("cage"):
		return
	var c := n.get_meta("cage") as Node3D
	c.rotation.x = a
	var f := c.get_meta("heap") as Node3D
	# (carried up the side a little and sliding back)
	f.rotation.x = -a + 0.35 * sin(a * 1.7)
	var all: Array = c.get_meta("shells")
	for i in all.size():
		(all[i] as Node3D).visible = i < inside

## How a hand closes round a tool's grip (a pose in FpPoses).
static func tool_bar(tier: int) -> String:
	match String(TOOLS[clampi(tier, 0, TOOLS.size() - 1)].id):
		"csipesz":
			return "tongs"
		"kanal":
			return "rod"
	return "tool"

## Closes the tongs or the grabber: 0 = sprung open, 1 = the tips touch.
static func squeeze(n: Node3D, k: float) -> void:
	if n.has_meta("jaws"):
		k = clampf(k, 0.0, 1.0)
		var jaws: Array = n.get_meta("jaws")
		for i in 2:
			(jaws[i] as Node3D).rotation.y = (-1.0 if i == 0 else 1.0) * lerpf(JAW_OPEN, 0.0, k)
		(n.get_meta("trigger") as Node3D).rotation.x = -0.30 * k
		return
	if not n.has_meta("arms"):
		return
	var arms: Array = n.get_meta("arms")
	for i in 2:
		(arms[i] as Node3D).rotation.y = (-1.0 if i == 0 else 1.0) * lerpf(TONGS_OPEN, 0.0, clampf(k, 0.0, 1.0))

static func no_shadows(n: Node3D, layer := 0) -> void:
	for c in n.find_children("*", "GeometryInstance3D", true, false):
		if Konnyu.is_shade(c):
			c.get_parent().remove_child(c)
			c.free()
			continue
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if layer > 0:
			(c as GeometryInstance3D).layers = layer

# --- what the pickers wear ---------------------------------------------------------------------------

const STRAP_Y := 0.40                  # the strap's height in the head bone's space
const STRAP_Z := 0.187                 # and how far in front of the bone the lamp sits on it
const HUNG_Y := 0.315                  # from the peg down to the lamp when it is hung up

## A headlamp: worn (in the head bone's space) or hanging from a peg at the origin, facing +Z.
## Meta "lens" is the glass, with a material of its own so it can be lit.
static func headlamp(tier: int, hung := false) -> Node3D:
	var n := Node3D.new()
	var id := "lampa%d" % clampi(tier, 0, Game.LAMP.size() - 1)
	var strap := part(id + ("_log" if hung else "_pant"), Vector3.ZERO, WEAR)
	n.add_child(strap)
	var at := Vector3(0, -HUNG_Y, 0.014) if hung else Vector3(0, STRAP_Y, STRAP_Z)
	var body := part(id, at, WEAR)
	n.add_child(body)
	var lens := part(id + "_lencse", at, WEAR)
	var m := (mat("lens") as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.emission = Color(1.0, 0.94, 0.82)
	lens.material_override = m
	n.add_child(lens)
	n.set_meta("lens", lens)
	n.set_meta("strap", strap)
	n.set_meta("body", body)
	n.set_meta("tier", tier)
	return n

## A worn headlamp over a hat: its strap fit.x times as wide, fit.z times as long and fit.y higher.
static func fit_headlamp(n: Node3D, fit: Vector3) -> void:
	var strap := n.get_meta("strap") as Node3D
	strap.scale = Vector3(fit.x, 1.0, fit.z)
	strap.position.y = fit.y
	for k in ["body", "lens"]:
		(n.get_meta(k) as Node3D).position = Vector3(0, STRAP_Y + fit.y, STRAP_Z * fit.z)

static func light_lens(n: Node3D, on: bool, energy := 6.0) -> void:
	var m := (n.get_meta("lens") as MeshInstance3D).material_override as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if on else BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = on
	m.emission_energy_multiplier = energy if on else 0.0
