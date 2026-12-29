class_name CharRig
extends Node3D
## A player character built from the Blender export: shows the chosen parts, colours them,
## blinks, looks around, moves its mouth when the player talks, plays animations, wears a headlamp
## and holds the container and the tool in gloved hands (arm_rig.gd).

const GLB := "res://assets/characters/csigasz.glb"
const LOOPS := ["idle", "walk", "run", "crouch", "crouch_walk", "inspect", "inspect_walk"]
# the bones the inspect pose holds still while the legs walk on underneath
const OWN := ["top", "bot", "botl", "kant", "feet", "kapu", "gall", "hev", "csat", "ker", "kercs"]      # what one sees of oneself, looking down
const HOLD_BONES := ["spine", "head", "upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R", "hand.L", "hand.R"]

# every choice the customiser offers; the first entry is the default
const OPTIONS := {
	"hair": ["gondor", "oldalt", "copf", "konty", "tuske", "kopasz"],
	"eyes": ["almos", "nyugodt", "eber"],
	"nose": ["krumpli", "gomb", "hosszu"],
	"mouth": ["mosoly", "vigyor", "o"],
	"brows": ["vastag", "vekony", "nincs"],
	"fh": ["nincs", "bajusz", "szakall", "kecske"],
	"hat": ["kalap", "cowboy", "trucker", "baseball", "sapka", "eso", "svajci", "nincs"],
	"top": ["esokabat", "triko", "pulcsi", "ing", "melleny"],
	"bottom": ["farmer", "rovid", "kertesz"],
	"feet": ["gumicsizma", "szandal", "cipo"],
	"acc": ["nincs", "szemuveg", "hatizsak", "sal"],
}
## What only the people of the village wear; no picker can choose these.
const LOCAL := {"hat": ["kalauz"], "top": ["felolto", "kopeny", "otthonka", "polgi"], "feet": ["felcipo"], "mouth": ["szigoru"], "brows": ["szigoru"]}
const SKINS := [
	Color("f2d0b4"), Color("e8b894"), Color("d49a73"), Color("b97a52"),
	Color("8d5a3b"), Color("6b4128"), Color("4a2c1b"), Color("f0c9a8"),
]
const PALETTE := [
	Color("f2c230"), Color("e2672b"), Color("c53a2f"), Color("8e2f4f"), Color("3d6fb6"), Color("2f8f8a"),
	Color("4d7a32"), Color("2f3f2a"), Color("6b4b2e"), Color("b08a5a"), Color("d8d2c2"), Color("2b2b30"),
]
const HAIR_COLORS := [
	Color("1d1612"), Color("3b2618"), Color("6b4424"), Color("a3703c"), Color("d9b46a"),
	Color("b9442a"), Color("8c8c88"), Color("e6e2d8"),
]
# eyelid: how far the lid edge sits below (+) or above (-) the middle of the eye, in radians
const LID := {"almos": 0.12, "nyugodt": -0.42, "eber": -0.85}
const LID_SHUT := 1.0        # a shut eye: the lash line rests on the bottom of the eyeball
const LID_CAP := 0.3         # the eyelid mesh reaches this far below its equator (see characters.py)
# how far down (metres) the lower lip goes with the mouth wide open; it slides on the face, which leans out a little there
const JAW_MAX := {"mosoly": 0.040, "vigyor": 0.034, "o": 0.030, "szigoru": 0.030}
const JAW_OUT := 0.06

var look := {}
var skeleton: Skeleton3D
var anim: AnimationPlayer
var meshes := {}             # name -> MeshInstance3D
var lamp: SpotLight3D
var lamp_on := false
var fall: Fall                 # going down in the mud (its `t` is moved on by whoever this rig belongs to)
var arms: ArmRig               # what the hands do
var villager := false          # somebody who lives here (villager.gd): clothes of their own, no headlamp
## How far the front of each top stands out from the spine, for the bag on the chest; how big that is and how high it hangs.
const FRONT_AT := {"esokabat": 0.262, "pulcsi": 0.246, "ing": 0.236, "melleny": 0.238, "triko": 0.230, "kabat1": 0.262, "kabat2": 0.270, "kabat3": 0.270}
const BAG_K := 0.86
const BAG_Y := -0.165
const BACK_AT := {"esokabat": 0.350, "pulcsi": 0.334, "ing": 0.324, "melleny": 0.326, "triko": 0.318, "kabat1": 0.350, "kabat2": 0.358, "kabat3": 0.358}
# how the headlamp's strap goes round each hat: how much wider, how much higher, how much longer from
# front to back (tools/blender/hats.py measures them)
const LAMP_FIT := {"kalap": Vector3(1.03, -0.014, 1.03), "sapka": Vector3(1.226, -0.004, 1.228), "baseball": Vector3(0.974, 0.046, 1.038),
	"eso": Vector3(1.028, 0.047, 1.028), "svajci": Vector3(1.03, -0.006, 1.03),
	"cowboy": Vector3(1.03, -0.014, 1.03), "trucker": Vector3(0.984, 0.044, 1.075)}
# cloth: texture, its mean brightness, tiles in a metre, roughness, unevenness, relief, how much
# darker it gets when it is soaked
const CLOTHS := {
	"kabat": ["rubber", 0.612, 7.0, 0.72, 0.6, 0.75, 0.0],
	"filc": ["felt", 0.430, 9.0, 1.0, 0.8, 1.0, 0.3],
	"kotott": ["knit", 0.468, 10.0, 1.0, 1.0, 1.0, 0.35],
	"vaszon": ["twill", 0.333, 15.0, 1.0, 0.8, 0.8, 0.35],
	"viragos": ["twill", 0.333, 20.0, 0.8, 0.35, 0.4, 0.2, 1.0],      # with flowers printed on it
	"kockas": ["twill", 0.333, 18.0, 1.0, 0.7, 0.7, 0.35, 2.0],       # woven in checks
	"farmer": ["twill", 0.333, 21.0, 1.0, 0.9, 0.9, 0.3, 3.0],        # denim: a pale thread shows through
	"pamut": ["knit", 0.468, 27.0, 1.0, 0.55, 0.6, 0.35],             # cotton jersey
}
var gear := {"lamp": 0, "boots": 0, "coat": 0}    # what the team has bought that is worn (steps)
var headlamp: Node3D
var _first := false
var container: Node3D          # what they carry (none in hand when pulling a handcart)
var tool: Node3D
var fill_k := 0.0
var _rung := false                 # a cowbell on the bucket
var _gear := Vector2i(-1, 0)
var head_slot: Node3D
var back_slot: Node3D          # on the spine, turned so +Z is the picker's back; origin at the spine bone
var carry_back := false         # a basket on the back: straps on, the backpack accessory off
var carry_front := false        # a bag on the chest: its own straps, crossed on the back
var _ties: Array = []
var _straps := false            # the bucket hangs on the back for a moment (see ArmRig._on_shoulder): the straps alone
var tied := ""                  # what somebody in the valley is waiting for, tied on our back (errands.gd): which part of videk.glb
var _tied: Node3D
var tag: NameTag
var _lid_bone := -1
var _lid_rest := Quaternion.IDENTITY
var _blink_t := 2.0
var _blink := 0.0
var _blink_age := 9.0
var talk := 0.0                 # voice level of this player right now, 0..1 (set by main)
var mouth_force := -1.0         # test renders: hold the jaw this far open
var _jaw_bone := -1
var _jaw_rest := Vector3.ZERO
var _jaw := 0.0
var nod := 0.0                 # how far the head is tipped back by speaking (see ArmRig): the mouth opens above the collar
const TURN := 1.05             # so far a head goes round to the side
const TAG_AT := Vector3(0, 1.72, 0)     # the name over it
var turn := 0.0                # the head turned to the side (somebody who sits or leans on a counter looks at us)
var _said := 0.0
var _syl := 0.0
var _syl_t := 0.0
var _eye_bones: Array[int] = []
var _eye_rest: Array[Quaternion] = []
var _gaze := Vector2.ZERO        # x: turn to the side, y: down
var _gaze_to := Vector2.ZERO
var _gaze_t := 1.0
var _anim := ""
var _oneshot := false
var _picks := 0.0                      # so long the others still hear of it

static var _scene: PackedScene
static var _mat: ShaderMaterial
static var _tuned := {}                    # meshes that have been seen to (_mark_seat, _stiff_boots, _full_arms)
static var _cloth := {}                # rubber, felt, wool and cotton in the wearer's colour

static func default_look() -> Dictionary:
	var l := {}
	for k in OPTIONS:
		l[k] = OPTIONS[k][0]
	l.skin = SKINS[2].to_html(false)
	l.hair_color = HAIR_COLORS[1].to_html(false)
	l.hat_color = Color("6b4b2e").to_html(false)
	l.top_color = Color("f2c230").to_html(false)
	l.bottom_color = Color("3d6fb6").to_html(false)
	l.feet_color = Color("2f5a2a").to_html(false)
	return l

## Twelve pickers one can take as they are (their pictures: assets/textures/szedok.png, made by tools/szedok.gd).
## Name, then hair, eyes, nose, mouth, brows, beard, hat, top, trousers, shoes, what else they wear;
## then skin, hair colour (places in SKINS, HAIR_COLORS) and the colours of hat, top, trousers, shoes (in PALETTE).
const READY := [
	["Hank", ["oldalt", "almos", "krumpli", "mosoly", "vastag", "szakall", "eso", "esokabat", "farmer", "gumicsizma", "nincs"], [1, 6, 0, 0, 4, 7]],
	["Sadie", ["copf", "eber", "gomb", "vigyor", "vekony", "nincs", "cowboy", "ing", "farmer", "cipo", "nincs"], [0, 5, 8, 2, 4, 8]],
	["Dale", ["oldalt", "nyugodt", "krumpli", "mosoly", "vastag", "bajusz", "trucker", "melleny", "farmer", "cipo", "nincs"], [1, 2, 2, 4, 11, 11]],
	["Hattie", ["konty", "nyugodt", "gomb", "mosoly", "vekony", "nincs", "kalap", "ing", "rovid", "cipo", "hatizsak"], [5, 0, 9, 6, 9, 8]],
	["Cody", ["tuske", "almos", "gomb", "vigyor", "vastag", "nincs", "nincs", "triko", "rovid", "szandal", "nincs"], [2, 4, 5, 5, 1, 8]],
	["Peggy", ["konty", "nyugodt", "krumpli", "mosoly", "vekony", "nincs", "nincs", "pulcsi", "farmer", "gumicsizma", "szemuveg"], [0, 7, 3, 3, 10, 2]],
	["Wade", ["kopasz", "eber", "hosszu", "o", "vastag", "kecske", "nincs", "melleny", "farmer", "cipo", "szemuveg"], [3, 6, 8, 7, 8, 11]],
	["June", ["gondor", "almos", "gomb", "mosoly", "vastag", "nincs", "sapka", "pulcsi", "rovid", "cipo", "nincs"], [4, 0, 1, 11, 9, 10]],
	["Buck", ["gondor", "eber", "krumpli", "vigyor", "vekony", "nincs", "kalap", "triko", "kertesz", "gumicsizma", "nincs"], [7, 3, 0, 10, 4, 8]],
	["Daisy", ["oldalt", "eber", "hosszu", "o", "vekony", "nincs", "svajci", "pulcsi", "farmer", "cipo", "sal"], [2, 1, 2, 10, 11, 2]],
	["Rusty", ["tuske", "eber", "gomb", "vigyor", "vekony", "nincs", "baseball", "triko", "farmer", "cipo", "hatizsak"], [7, 5, 4, 2, 9, 10]],
	["Travis", ["kopasz", "nyugodt", "krumpli", "mosoly", "vastag", "szakall", "sapka", "ing", "kertesz", "cipo", "nincs"], [6, 0, 6, 1, 8, 8]],
]

static func ready_look(i: int) -> Dictionary:
	var l := {}
	var keys := OPTIONS.keys()
	for k in keys.size():
		l[keys[k]] = READY[i][1][k]
	var c: Array = READY[i][2]
	l.skin = SKINS[c[0]].to_html(false)
	l.hair_color = HAIR_COLORS[c[1]].to_html(false)
	for k in 4:
		l[["hat_color", "top_color", "bottom_color", "feet_color"][k]] = PALETTE[c[2 + k]].to_html(false)
	return l

static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var l := default_look()
	for k in OPTIONS:
		var o: Array = OPTIONS[k]
		l[k] = o[rng.randi() % o.size()]
	l.skin = SKINS[rng.randi() % SKINS.size()].to_html(false)
	l.hair_color = HAIR_COLORS[rng.randi() % HAIR_COLORS.size()].to_html(false)
	for k in ["hat_color", "top_color", "bottom_color", "feet_color"]:
		l[k] = PALETTE[rng.randi() % PALETTE.size()].to_html(false)
	return l

const NAMES_M := ["Hank", "Rusty", "Buck", "Travis", "Dale", "Wade", "Cody"]
const NAMES_F := ["Daisy", "Peggy", "June", "Sadie", "Hattie", "Betsy", "Annie"]

## A name that suits the look: nobody with a moustache gets called Marika.
static func fitting_name(l: Dictionary, rng: RandomNumberGenerator) -> String:
	var bearded := String(l.get("fh", "nincs")) != "nincs"
	var pool: Array = NAMES_M if bearded or rng.randf() < 0.5 else NAMES_F
	return pool[rng.randi() % pool.size()]

## Where the trousers fold up tight (squatting, getting up out of the mud) the body's own seat and the tops of its
## legs may come through them: those take the trousers' colour. They are marked once in the vertex colours, see
## character.gdshader.
static func _mark_seat(mi: MeshInstance3D) -> void:
	var mesh := mi.mesh as ArrayMesh
	if mesh == null or mi.skin == null:
		return
	var a := mesh.surface_get_arrays(0)
	if a.is_empty() or a[Mesh.ARRAY_BONES] == null:
		return
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: Variant = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := w.size() / v.size()
	var under := _binds(mi.skin, ["hips", "thigh.L", "thigh.R"])
	var form := mesh.surface_get_format(0)
	var stride := RenderingServer.mesh_surface_get_format_attribute_stride(form, v.size())
	var off := RenderingServer.mesh_surface_get_format_offset(form, v.size(), Mesh.ARRAY_COLOR)
	var raw: PackedByteArray = RenderingServer.mesh_get_surface(mesh.get_rid(), 0).get("attribute_data", PackedByteArray())
	if under.is_empty() or raw.size() < stride * v.size():
		return
	for i in v.size():
		if i & 255 == 0:
			Game.breathe()
		if v[i].y > 0.447 or v[i].y < 0.236:      # (between the lowest waistband and the shortest hem)
			continue
		var own := 0.0
		for j in per:
			if int(bones[i * per + j]) in under:
				own += w[i * per + j]
		if own > 0.55:
			raw[i * stride + off + 3] = 76
	mesh.surface_update_attribute_region(0, 0, raw)

## A beard is drawn over the collar under it (character.gdshader, `ahead`); the moustache above it stays under the
## nose. Its vertices are told apart by their colour too.
static func _mark_tash(mi: MeshInstance3D) -> void:
	var mesh := mi.mesh as ArrayMesh
	if mesh == null:
		return
	var v: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var form := mesh.surface_get_format(0)
	var stride := RenderingServer.mesh_surface_get_format_attribute_stride(form, v.size())
	var off := RenderingServer.mesh_surface_get_format_offset(form, v.size(), Mesh.ARRAY_COLOR)
	var raw: PackedByteArray = RenderingServer.mesh_get_surface(mesh.get_rid(), 0).get("attribute_data", PackedByteArray())
	if raw.size() < stride * v.size():
		return
	for i in v.size():
		if v[i].y > 0.905:
			raw[i * stride + off + 3] = 230
	mesh.surface_update_attribute_region(0, 0, raw)

## The shaft of a boot goes with the shin alone: what it had of the thigh pulled a corner of it up in a deep squat.
static func _stiff_boots(mi: MeshInstance3D) -> void:
	var mesh := mi.mesh as ArrayMesh
	if mesh == null or mi.skin == null:
		return
	var from := _binds(mi.skin, ["thigh.L", "thigh.R"])
	var to := _binds(mi.skin, ["shin.L", "shin.R"])
	if from.size() < 2 or to.size() < 2:
		return
	for s in mesh.get_surface_count():
		var d := RenderingServer.mesh_get_surface(mesh.get_rid(), s)
		var raw: PackedByteArray = d.get("skin_data", PackedByteArray())
		var count := int(d.get("vertex_count", 0))
		if raw.is_empty() or count == 0:
			continue
		var form := mesh.surface_get_format(s)
		var stride := RenderingServer.mesh_surface_get_format_skin_stride(form, count)
		var per := 8 if form & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS else 4
		for i in count:
			if i & 255 == 0:
				Game.breathe()
			for j in per:
				var at := i * stride + j * 2
				var k := from.find(raw.decode_u16(at))
				if k >= 0:
					raw.encode_u16(at, to[k])
		mesh.surface_update_skin_region(s, 0, raw)

const ARM_K := 0.15                    # how much fuller the arms are than they were modelled

## Fuller arms: whatever goes with the bones of the arms (skin, sleeves) moves away from the middle of the arm.
## Not at the shoulder, where the rucksack's straps lie, nor where the glove closes on the wrist.
static func _full_arms(mi: MeshInstance3D) -> void:
	var mesh := mi.mesh as ArrayMesh
	if mesh == null or mi.skin == null:
		return
	for side: String in ["L", "R"]:
		var at := _binds(mi.skin, ["upper_arm." + side, "forearm." + side, "hand." + side])
		if at.size() < 3:
			continue
		var joint: Array = at.map(func(i: int) -> Vector3: return mi.skin.get_bind_pose(i).affine_inverse().origin)
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			if a.is_empty() or a[Mesh.ARRAY_BONES] == null:
				continue
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bones: Variant = a[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := w.size() / v.size()
			var d := RenderingServer.mesh_get_surface(mesh.get_rid(), s)
			var form := mesh.surface_get_format(s)
			var raw: PackedByteArray = d.get("vertex_data", PackedByteArray())
			var stride := RenderingServer.mesh_surface_get_format_vertex_stride(form, v.size())
			var packed := form & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES != 0
			var box: AABB = d.get("aabb", AABB())
			var some := false
			for i in v.size():
				if i & 255 == 0:
					Game.breathe()
				var own := 0.0
				for j in per:
					if int(bones[i * per + j]) in at:
						own += w[i * per + j]
				if own < 0.05:
					continue
				var p := v[i]
				var q0 := Geometry3D.get_closest_point_to_segment(p, joint[0], joint[1])
				var q1 := Geometry3D.get_closest_point_to_segment(p, joint[1], joint[2])
				var low := p.distance_squared_to(q1) < p.distance_squared_to(q0)
				var q := q1 if low else q0
				var u: float = q.distance_to(joint[1 if low else 0]) / (joint[1 if low else 0] as Vector3).distance_to(joint[2 if low else 1])
				var k := own * ARM_K * ((1.0 - 0.75 * smoothstep(0.62, 1.0, u)) if low else smoothstep(0.12, 0.60, u))
				p += (p - q) * k
				some = true
				var o := i * stride
				if packed:
					var e := (p - box.position) / box.size
					raw.encode_u16(o, int(clampf(e.x, 0.0, 1.0) * 65535.0))
					raw.encode_u16(o + 2, int(clampf(e.y, 0.0, 1.0) * 65535.0))
					raw.encode_u16(o + 4, int(clampf(e.z, 0.0, 1.0) * 65535.0))
				else:
					raw.encode_float(o, p.x)
					raw.encode_float(o + 4, p.y)
					raw.encode_float(o + 8, p.z)
			if some:
				mesh.surface_update_vertex_region(s, 0, raw)

static func _binds(skin: Skin, names: Array) -> Array:
	var out := []
	for n: String in names:
		for i in skin.get_bind_count():
			if skin.get_bind_name(i) == StringName(n):
				out.append(i)
	return out

## Fills in anything missing or unknown, so looks from other players can never break the rig.
static func sanitize(l: Dictionary, villager := false) -> Dictionary:
	var d := default_look()
	for k in d:
		if not l.has(k):
			continue
		if OPTIONS.has(k):
			if String(l[k]) in OPTIONS[k] or (villager and String(l[k]) in LOCAL.get(k, [])):
				d[k] = String(l[k])
		elif typeof(l[k]) == TYPE_STRING and Color.html_is_valid(l[k]):
			d[k] = l[k]
	return d

func build() -> void:
	Game.breathe()
	if _scene == null:
		_scene = load(GLB)
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/character.gdshader")
		for c in CLOTHS:
			var spec: Array = CLOTHS[c]
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/coat.gdshader")
			m.set_shader_parameter("col_tex", load("res://assets/textures/%s_col.png" % spec[0]))
			m.set_shader_parameter("nrm_tex", load("res://assets/textures/%s_nrm.png" % spec[0]))
			m.set_shader_parameter("mean", spec[1])
			m.set_shader_parameter("tiles", spec[2])
			m.set_shader_parameter("rough_mul", spec[3])
			m.set_shader_parameter("grain", spec[4])
			m.set_shader_parameter("relief", spec[5])
			m.set_shader_parameter("soak", spec[6])
			m.set_shader_parameter("printed", spec[7] if spec.size() > 7 else 0.0)
			_cloth[c] = m
		var hm := ShaderMaterial.new()
		hm.shader = load("res://shaders/haj.gdshader")
		hm.set_shader_parameter("nrm_tex", load("res://assets/textures/wood_fine_nrm.png"))
		_cloth["haj"] = hm
	Game.breathe()
	var inst := _scene.instantiate()
	inst.rotation.y = PI       # the export faces +Z, the game's forward is -Z
	add_child(inst)
	skeleton = inst.find_children("*", "Skeleton3D", true, false)[0]
	anim = inst.find_children("*", "AnimationPlayer", true, false)[0]
	_make_inspect_walk()
	for n in LOOPS:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	anim.animation_finished.connect(func(_n): _oneshot = false)
	for m in skeleton.find_children("*", "MeshInstance3D", true, false):
		Game.breathe()
		var mi := m as MeshInstance3D
		meshes[String(mi.name)] = mi
		var kind := String(mi.name).get_slice("_", 0)
		mi.visibility_range_end = maxf(12.0, mi.get_aabb().size.length() * Blinds.FAR_K)
		if kind in SMALL:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind in ["body", "feet", "top"] and not _tuned.has(mi.name):
			_tuned[mi.name] = true
			if kind == "body":
				_mark_seat(mi)
			elif kind == "feet":
				_stiff_boots(mi)
			if kind != "feet":
				_full_arms(mi)
		if kind in ["hev", "ker"]:
			mi.material_override = Gear.mat("leather")
		elif kind in ["csat", "kercs"]:
			mi.material_override = Gear.mat("steel")
		elif _named(mi.mesh, 0) != "":
			# the hats, raincoats and boots come with several materials, named in Blender
			for s in mi.mesh.get_surface_count():
				var mn := _named(mi.mesh, s)
				mi.set_surface_override_material(s, _cloth[mn] if _cloth.has(mn) else Gear.mat(mn))
		else:
			mi.material_override = _mat
		mi.set_instance_shader_parameter("tint", Vector3.ONE)
		mi.set_instance_shader_parameter("tint2", Vector3(0.2, 0.2, 0.2))
		mi.set_instance_shader_parameter("pattern", 0.0)
		mi.set_instance_shader_parameter("wet", 0.0)
		if String(mi.name) in ["fh_szakall", "fh_kecske"]:
			mi.set_instance_shader_parameter("ahead", 0.075)
			if not _tuned.has(mi.name):
				_tuned[mi.name] = true
				_mark_tash(mi)
	_lid_bone = skeleton.find_bone("lid")
	if _lid_bone >= 0:
		_lid_rest = skeleton.get_bone_rest(_lid_bone).basis.get_rotation_quaternion()
	_jaw_bone = skeleton.find_bone("jaw")
	if _jaw_bone >= 0:
		_jaw_rest = skeleton.get_bone_rest(_jaw_bone).origin
	for bn in ["eye.L", "eye.R"]:
		var bi := skeleton.find_bone(bn)
		if bi >= 0:
			_eye_bones.append(bi)
			_eye_rest.append(skeleton.get_bone_rest(bi).basis.get_rotation_quaternion())
	_blink_t = randf_range(0.5, 4.0)
	_gaze_t = randf_range(0.3, 2.0)
	fall = Fall.new()
	skeleton.add_child(fall)
	fall.setup(self)
	arms = ArmRig.new()
	arms.fall = fall
	skeleton.add_child(arms)
	arms.setup(self)
	head_slot = _attach("head")
	back_slot = _attach("spine")
	back_slot.rotation.y = PI
	# headlamp beam from the lens, pointing where the face points
	lamp = SpotLight3D.new()
	lamp.position = Vector3(0, 0.40, 0.24)      # in head-bone space: up the bone, out the front
	lamp.rotation.x = -PI + LAMP_DOWN
	lamp.spot_range = 16.0
	lamp.spot_angle = 26.0
	lamp.spot_attenuation = 0.8
	lamp.light_energy = 0.0
	lamp.light_color = Color(1.0, 0.95, 0.85)
	lamp.light_volumetric_fog_energy = 1.4
	lamp.light_specular = 0.22                  # (wet ground between us and somebody who comes towards us would glare)
	lamp.shadow_enabled = false
	head_slot.add_child(lamp)
	add_to_group("figure")
	_put_on_lamp()
	tag = NameTag.new()
	tag.position = TAG_AT
	tag.visible = false
	add_child(tag)
	set_look(default_look())
	play("idle")


func _attach(bone: String) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skeleton.add_child(ba)
	var holder := Node3D.new()
	ba.add_child(holder)
	return holder

## Walking along with a snail held up in both hands: the hips and legs from the walk, the spine,
## head and arms from the inspect pose.
func _make_inspect_walk() -> void:
	if anim.has_animation("inspect_walk") or not anim.has_animation("walk") or not anim.has_animation("inspect"):
		return
	var insp := anim.get_animation("inspect")
	var mix := anim.get_animation("walk").duplicate(true) as Animation
	for t in range(mix.get_track_count() - 1, -1, -1):
		if mix.track_get_path(t).get_concatenated_subnames() in HOLD_BONES:
			mix.remove_track(t)
	for t in insp.get_track_count():
		if not (insp.track_get_path(t).get_concatenated_subnames() in HOLD_BONES) or insp.track_get_key_count(t) == 0:
			continue
		var n := mix.add_track(insp.track_get_type(t))
		mix.track_set_path(n, insp.track_get_path(t))
		mix.track_insert_key(n, 0.0, insp.track_get_key_value(t, 0))
	mix.loop_mode = Animation.LOOP_LINEAR
	var lib := anim.get_animation_library(anim.get_animation_library_list()[0])
	if not lib.has_animation("inspect_walk"):
		lib.add_animation("inspect_walk", mix)

func set_name_tag(text: String) -> void:
	tag.text = text
	tag.visible = text != ""

func set_look(l: Dictionary) -> void:
	look = sanitize(l, villager)
	var skin := _lin(look.skin)
	var hair := _lin(look.hair_color)
	var hat_on: bool = look.hat != "nincs"
	var deep_hat: bool = look.hat in ["sapka", "baseball", "trucker", "eso"]      # these come down over the temples
	# what has been bought goes on over the picker's own clothes, in the picker's own colour
	var top := worn_top(look, gear)
	var bottom := String(look.bottom)
	if top in ["esokabat", "kabat1", "kabat2", "kabat3", "melleny", "felolto", "kopeny", "otthonka", "polgi"] and bottom == "kertesz":
		bottom = "farmer"                # the bib is under the coat or the vest
	var feet := String(look.feet) if int(gear.boots) == 0 else "csizma%d" % int(gear.boots)
	var pack: bool = carry_back or look.acc == "hatizsak"
	fall.pack = 0.25 if carry_back else (0.13 if pack else 0.0)
	var low: bool = feet in ["szandal", "cipo", "felcipo"]       # trouser legs hang over these, boots go over them
	var scarf := "vastag" if top in ["esokabat", "kabat1", "kabat2", "kabat3", "felolto", "kopeny", "ing", "pulcsi", "melleny"] else "vekony"
	for n in meshes:
		var mi: MeshInstance3D = meshes[n]
		var show := false
		var tint := Vector3.ONE
		var pattern := 0.0
		var tint2 := Vector3(0.1, 0.1, 0.1)
		match n:
			"body", "eyelids":
				show = true
				tint = skin
				tint2 = _lin(look.bottom_color)
				pattern = 5.0
			"eyes":
				show = true
			_:
				var p: PackedStringArray = n.split("_", true, 1)
				if p.size() < 2:
					continue
				var kind := p[0]
				var val := p[1]
				match kind:
					"nose":
						show = look.nose == val
						tint = skin
						pattern = 5.0
					"mouth":
						show = look.mouth == val
						tint = skin
						pattern = 5.0
					"brows":
						show = look.brows == val
						tint = hair
						pattern = 6.0
					"fh":
						show = look.fh == val
						tint = hair
						pattern = 6.0
					"hair":
						show = look.hair == val
						tint = hair
						pattern = 6.0
					"hairm":
						show = look.hair == val and not deep_hat
						tint = hair
						pattern = 6.0
					"hairx":
						show = look.hair == val and not hat_on
						tint = hair
						pattern = 6.0
					"hat":
						show = look.hat == val
						tint = _lin(look.hat_color)
						pattern = 3.0 if val == "sapka" else (4.0 if val == "eso" else 0.0)
					"top":
						show = top == val
						tint = _lin(look.top_color)
					"bot", "botl":
						show = bottom == val and low == (kind == "botl")
						tint = _lin(look.bottom_color)
					"kant":
						show = bottom == "kertesz" and top == val
						tint = _lin(look.bottom_color)
					"feet":
						show = feet == val
						tint = _lin(look.feet_color)
					"kapu":
						show = top == val and not pack
						tint = _lin(look.top_color)
					"gall":
						show = top == val and pack
						tint = _lin(look.top_color)
					"acc":
						show = look.acc == val and not (val == "hatizsak" and carry_back)
						if val == "hatizsak":              # as far out as the coat under it is thick
							mi.position.z = 0.318 - float(BACK_AT.get(top, 0.34))
					"sal":
						show = look.acc == "sal" and val == scarf
						mi.position.z = 0.009 if top in ["kabat2", "kabat3"] else 0.0        # out over the storm coat's cape
					"hev", "csat":
						show = (pack or _straps) and top == val
					"ker", "kercs":
						show = carry_front and not pack and top == val
		mi.visible = show
		mi.set_instance_shader_parameter("tint", tint)
		mi.set_instance_shader_parameter("tint2", tint2)
		mi.set_instance_shader_parameter("pattern", pattern)
	if carry_back and not carry_front and container and container.get_parent() == back_slot:
		# a thick coat pushes the basket out a little, a vest lets it lie right against the back
		container.position = Vector3(0, -0.155, BACK_AT.get(top, 0.34))
	elif carry_front and container and container.get_parent() == back_slot:
		container.position = Vector3(0, BAG_Y, -(float(FRONT_AT.get(top, 0.25)) + 0.074 * BAG_K))
	_fit_lamp()
	_apply_lid()

## The gear or cloth material a surface was given in Blender, "" for the painted parts.
static func _named(m: Mesh, s: int) -> String:
	var sm := m.surface_get_material(s)
	var mn := sm.resource_name if sm else ""
	return mn if _cloth.has(mn) or Gear.MATS.has(mn) or mn == "reflective" else ""

## The top that shows: the raincoat once the team has bought one, else what the picker chose.
static func worn_top(l: Dictionary, g: Dictionary) -> String:
	var c := clampi(int(g.get("coat", 0)), 0, 3)
	return "kabat%d" % c if c > 0 else String(l.top)

## Puts on what the team has bought (steps of Game.lv: lamp, boots, coat); {} is the picker's own things.
func wear(lv: Dictionary) -> void:
	var g := {}
	for k in ["lamp", "boots", "coat"]:
		g[k] = clampi(int(lv.get(k, 0)), 0, 3)
	if g == gear:
		return
	var lamp_was := int(gear.lamp)
	gear = g
	if int(g.lamp) != lamp_was:
		_put_on_lamp()
	set_look(look)

func _put_on_lamp() -> void:
	if headlamp:
		headlamp.queue_free()
	headlamp = Gear.headlamp(int(gear.lamp))
	head_slot.add_child(headlamp)
	Gear.light_lens(headlamp, lamp_on)
	_fit_lamp()
	if _first:
		set_first_person(true)

## The strap goes round whatever is on the head, and the lamp sits on the strap. Its light begins this much before it.
const LAMP_OUT := 0.075

func _fit_lamp() -> void:
	if headlamp and not look.is_empty():
		var f: Vector3 = LAMP_FIT.get(look.hat, Vector3(1.03, 0.0, 1.03))
		Gear.fit_headlamp(headlamp, f)
		lamp.position = Vector3(0, Gear.STRAP_Y + f.y, Gear.STRAP_Z * f.z + LAMP_OUT)

## Puts a container (index in Gear.CONTAINERS, -1 = none) and a picking tool (0 = bare hands) in
## this character's hands. The handcart is not one of them: it rolls behind and sets `arms.pull`.
func equip(ct: int, tt: int) -> void:
	var rung := Game.kit.has("kolomp")
	if _gear == Vector2i(ct, tt) and rung == _rung:
		return
	var was := _gear
	_gear = Vector2i(ct, tt)
	var other := ct != was.x or rung != _rung
	_rung = rung
	if other:
		if container:
			container.queue_free()
		container = null
		arms.cont = null
		arms.reset()
		var kind := String(Gear.CONTAINERS[ct].kind) if ct >= 0 else ""
		if kind == "hand" or kind == "sack":
			container = Gear.held_model(ct)
			Gear.bell_on(container)
			var id := String(Gear.CONTAINERS[ct].id)
			arms.cont_scale = {"kosar": 0.62, "zsak": 0.68}.get(id, 0.67)
			arms.cont_out = {"kosar": 0.135, "zsak": 0.100}.get(id, 0.115)
			arms.cont_bar = String(container.get_meta("bar", "wood"))
			arms.cont_deep = Gear.half_depth(container) * arms.cont_scale
			container.top_level = true
			add_child(container)
			arms.cont = container
		elif kind == "back":
			# on the spine, its near side upright against the back, held by two straps
			container = Gear.container_model(ct)
			Gear.bell_on(container)
			container.scale = Vector3.ONE * 0.95
			back_slot.add_child(container)
		elif kind == "front":
			# the orchard bag, on the chest
			container = Gear.container_model(ct)
			Gear.bell_on(container)
			container.scale = Vector3.ONE * BAG_K
			container.rotation.y = PI
			back_slot.add_child(container)
		set_carry_front(kind == "front")
		set_carry_back(kind == "back" or tied != "")
		if container:
			Gear.no_shadows(container)
			set_fill(fill_k)
	if tt != was.y:
		if tool:
			tool.queue_free()
		tool = null
		arms.tool = null
		if tt > 0:
			tool = Gear.tool_model(tt)
			tool.top_level = true
			tool.scale = Vector3.ONE * 1.12
			add_child(tool)
			Gear.no_shadows(tool)
			arms.tool = tool
			arms.tool_bar = Gear.tool_bar(tt)
			arms.tool_len = (tool.get_meta("tip") as Vector3).length()
			arms.tool_sweeps = float(Gear.TOOLS[tt].sweep) > 0.0
			arms.tool_move = {"kanal": "pull", "gereblye": "pull", "halo": "swing", "gurito": "roll"}.get(String(Gear.TOOLS[tt].id), "")
			arms.tool_low = maxf(0.0, -(tool.get_meta("tip") as Vector3).y) * 1.12 if arms.tool_move == "roll" else 0.0
			arms._bag.reset()

## How full the container in hand or on the back is, 0..1.
func set_fill(k: float) -> void:
	fill_k = clampf(k, 0.0, 1.0)
	arms.cont_full = fill_k
	if container:
		Gear.set_fill(container, fill_k, 0 if fill_k < 0.01 else maxi(1, int(fill_k * 60.0)))

## Somebody else's bucket in the right hand, on its way there from `from` (world); or put away.
func hold_second(on: bool, from := Vector3.INF, fill := 0.0) -> void:
	if arms.second:
		arms.second.queue_free()
		arms.second = null
	arms.came[1] = null
	if not on:
		return
	var tier := Gear.container_tier()
	var m := Gear.held_model(tier)
	if String(Gear.CONTAINERS[tier].kind) in ["back", "front"]:
		arms.cont_scale = 0.95 if String(Gear.CONTAINERS[tier].kind) == "back" else BAG_K
		arms.cont_out = 0.17
		arms.cont_bar = "wood"
	Gear.bell_on(m)
	Gear.set_fill(m, fill, 0 if fill < 0.01 else maxi(1, int(fill * 60.0)))
	m.top_level = true
	add_child(m)
	Gear.no_shadows(m)
	arms.second = m
	arms._hang2.reset()
	if from != Vector3.INF:
		arms.came[1] = [from, 1.0]

## What has just been put into our own hands only throws a shadow, like the rest of us.
func _own_first() -> void:
	if _first and arms.second:
		_only_shade(arms.second)

func _only_shade(n: Node3D) -> void:
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		g.layers = 0 if g is CPUParticles3D else 2

## Where a hand would take hold of the bucket this one carries (world).
func grip_at() -> Vector3:
	if container and container.visible:
		if arms.cont:
			return container.global_transform * Vector3(0, float(container.get_meta("grip", 0.4)), 0)
		return container.global_transform * Vector3(0, 0.42, 0)
	return global_transform * Vector3(-0.30, 0.40, -0.02)

## And of the other one, in the right hand.
func grip2_at() -> Vector3:
	if arms.second:
		return arms.second.global_transform * Vector3(0, float(arms.second.get_meta("grip", 0.4)), 0)
	return global_transform * Vector3(0.30, 0.40, -0.02)

var shows_gold := false                # the snail in the hand is the golden one

## Holds a picked snail up to look at it, or stops doing so.
func show_snail(on: bool, gold := false) -> void:
	arms.showing = on
	if on:
		arms.gold = gold
	if on and arms.snail and gold != shows_gold:
		arms.snail.queue_free()
		arms.snail = null
	if on and arms.snail == null:
		shows_gold = gold
		var s := Snail.make_model(45.0 if gold else 34.0, Snail.Species.GOLDEN if gold else Snail.Species.ROMAN, randf() * 40.0)
		s.top_level = true
		add_child(s)
		Gear.no_shadows(s)
		var b := s.get_node("Body") as GeometryInstance3D
		b.set_instance_shader_parameter("retract", 0.0 if gold else 0.72)
		b.set_instance_shader_parameter("crawl", 0.6 if gold else 0.0)
		arms.snail = s

## A basket on the back: its straps go on over the coat, the backpack accessory comes off.
## Grandpa's map held open in both hands (or put away again).
func read_map(on: bool) -> void:
	if on == arms.reading:
		return
	arms.reading = on
	if arms.sheet == null and on:
		arms.sheet = PaperMap.prop()
		arms.sheet.top_level = true
		arms.sheet.visible = false
		add_child(arms.sheet)

## Waters the grass in front of them from the little green can.
func pour() -> void:
	if arms.can == null:
		arms.can = FpGarden.can_model()
		arms.can.top_level = true
		add_child(arms.can)
		Gear.no_shadows(arms.can)
		if _first:
			_only_shade(arms.can)          # (the one we see ourselves is in our own hand: FpGarden)
	arms.can_t = 0.0

## How a thing hangs there: turned like this, its middle so high above the spine bone. What is longer than the
## back is wide goes across it aslant.
const TIE := {
	"t_antenna": [Vector3(PI / 2, 0, 0.35), 0.10], "t_varsa": [Vector3(0, 0, 1.15), 0.12], "t_agancs": [Vector3(0, 0, 0.75), 0.12],
	"t_csomag": [Vector3(PI / 2, 0, 0), 0.08], "t_konyv": [Vector3(PI / 2, 0, PI / 2), 0.09], "t_ing": [Vector3(PI / 2, 0, 0), 0.08],
}

## Ties something on this picker's back, or takes it off again ("").
func tie(part: String) -> void:
	if part == tied:
		return
	tied = part
	if _tied:
		_tied.queue_free()
		_tied = null
	var basket: bool = container != null and container.get_parent() == back_slot and not carry_front
	if part != "":
		var m := Gear.part(part, Vector3.ZERO, Gear.VIDEK)
		var how: Array = TIE.get(part, [Vector3.ZERO, 0.08])
		var b := Basis.from_euler(how[0])
		var box := Transform3D(b, Vector3.ZERO) * m.mesh.get_aabb()
		var mid := box.get_center()
		var out := float(BACK_AT.get(worn_top(look, gear), 0.34)) - 0.092 + (0.205 if basket else 0.0)
		m.transform = Transform3D(b, Vector3(-mid.x, float(how[1]) - mid.y, out + box.size.z * 0.5 - mid.z))
		_tied = Node3D.new()
		_tied.add_child(m)
		_cords(m, Vector3(0, float(how[1]), out), box.size)
		back_slot.add_child(_tied)
		if _first:
			for g: GeometryInstance3D in _tied.find_children("*", "GeometryInstance3D", true, false):
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	set_carry_back(basket or tied != "")

## The cords round what is tied there: pulled taut over it from the back on one side to the back on the other,
## one across and one down, or two down where it is wider than we are.
func _cords(m: MeshInstance3D, at: Vector3, size: Vector3) -> void:
	var all := PackedVector3Array()
	for s in m.mesh.get_surface_count():
		all.append_array(m.transform * (m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := size.x > 0.36
	var loops: Array = [[1, 0, -0.085], [1, 0, 0.085]] if wide else [[0, 1, 0.0], [1, 0, 0.0]]
	for q: Array in loops:
		# in the plane of this loop: how far along (x for the one across, y for the one down), how far out
		var a: int = q[0]
		var o: int = q[1]
		var pts := PackedVector2Array()
		var reach := 0.05
		for v in all:
			if absf(v[o] - at[o] - float(q[2])) < 0.03:
				pts.append(Vector2(v[a] - at[a], v.z - at.z))
				reach = maxf(reach, absf(v[a] - at[a]))
		reach = minf(reach + 0.035, 0.21)
		var in_ := 0.27 - sqrt(0.27 * 0.27 - reach * reach) if a == 0 else 0.012
		var kept := PackedVector2Array()
		for p in pts:
			if absf(p.x) < reach:
				kept.append(p)
		kept.append(Vector2(-reach, -in_))
		kept.append(Vector2(reach, -in_))
		var hull := Geometry2D.convex_hull(kept)
		var path: Array = []
		for p in hull:
			if p.y > -in_ + 0.0005 or absf(absf(p.x) - reach) < 0.0005:
				var w := at
				w[a] += p.x
				w[o] += float(q[2])
				w.z += p.y + 0.002
				if path.is_empty() or w.distance_to(path[-1]) > 0.006:
					path.append(w)
		# from one end to the other, not across the back
		path.sort_custom(func(g: Vector3, h: Vector3) -> bool: return atan2(g.z - at.z + in_ + 0.001, g[a] - at[a]) < atan2(h.z - at.z + in_ + 0.001, h[a] - at[a]))
		var side := Vector3.ZERO
		side[o] = 1.0
		for i in path.size() - 1:
			var e: Vector3 = (path[i + 1] - path[i]).normalized()
			var up := e.cross(side).normalized()
			for k in 6:
				var n0 := side * cos(TAU * k / 6.0) + up * sin(TAU * k / 6.0)
				var n1 := side * cos(TAU * (k + 1) / 6.0) + up * sin(TAU * (k + 1) / 6.0)
				var c: Array = [[path[i], n0], [path[i], n1], [path[i + 1], n1], [path[i + 1], n0]]
				for v: int in [0, 1, 2, 0, 2, 3]:
					st.set_normal(c[v][1])
					st.add_vertex(c[v][0] + (c[v][1] as Vector3) * 0.0042)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MeshLib.std(Color(0.52, 0.40, 0.25), 0.95)
	(mi.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	_tied.add_child(mi)

func set_carry_front(on: bool) -> void:
	carry_front = on

func set_carry_back(on: bool) -> void:
	carry_back = on
	set_look(look)

## The straps the container hangs on while both hands are needed: a basket's, and from where they end on the
## back four more pieces to its handle.
func straps(on: bool) -> void:
	if on == _straps:
		return
	_straps = on
	set_look(look)
	if on and _ties.is_empty():
		var bm := BoxMesh.new()
		bm.size = Vector3(0.026, 1.0, 0.006)
		for i in 4:
			var mi := MeshInstance3D.new()
			mi.mesh = bm
			mi.material_override = MeshLib.std(Color(0.115, 0.052, 0.024).linear_to_srgb(), 0.6)
			mi.top_level = true
			add_child(mi)
			_ties.append(mi)
	for mi: MeshInstance3D in _ties:
		mi.visible = on
		mi.cast_shadow = (meshes["body"] as MeshInstance3D).cast_shadow

## Pulls those taut between the back and the handle (at, world; the bar goes along x).
func pull_straps(trunk: Transform3D, hips: Transform3D, at: Vector3, bar: Vector3) -> void:
	if not _straps:
		return
	var out := float(BACK_AT.get(worn_top(look, gear), 0.34)) - 0.092
	for i in 4:
		var o := -1.0 if i % 2 == 0 else 1.0
		var a := trunk * Vector3(o * 0.108, 0.828, out + 0.004) if i < 2 else trunk.interpolate_with(hips, 0.6) * Vector3(o * 0.112, 0.442, out + 0.006)
		var b := at + bar * o * (0.034 if i < 2 else 0.020)
		(_ties[i] as MeshInstance3D).visible = i < 2 or tied == ""      # (over what is tied there already, not through it)
		var d := b - a
		var y := d.normalized()
		var x := (bar - y * bar.dot(y)).normalized()
		(_ties[i] as MeshInstance3D).global_transform = Transform3D(Basis(x, d, x.cross(y)), (a + b) * 0.5)

## The beam goes where they look (pitch: up is more than 0), a little below it, however the head hangs just now.
## Never steeper than STEEP from the face: their own nose would glare in it.
const LAMP_DOWN := 0.40
const STEEP := 0.85

func aim_lamp(pitch: float) -> void:
	if not head_slot.is_inside_tree():
		return
	var a := LAMP_DOWN - pitch * (0.7 if pitch < 0.0 else 1.0)
	var q := head_slot.global_basis.orthonormalized().inverse() * (global_basis.orthonormalized() * Vector3(0, -sin(a), -cos(a)))
	var down := clampf(atan2(-q.y, q.z), -0.8, STEEP)          # (in the head's own space the face is towards +z)
	lamp.basis = Basis.looking_at(Vector3(clampf(q.x, -0.5, 0.5), -sin(down), cos(down)), Vector3.UP)

func set_lamp(on: bool, energy := 2.2, angle := 26.0, reach := 16.0, shadows := false) -> void:
	lamp_on = on
	_lamp_full = energy
	lamp.light_energy = energy * _lamp_left if on else 0.0
	lamp.spot_angle = angle
	lamp.spot_range = reach
	lamp.shadow_enabled = shadows and on
	Gear.light_lens(headlamp, on)

## So much of a headlamp's light may fall on somebody (its energy as it gets there): any more burns a face white.
const FACE_LIGHT := 0.9
## Whoever stands nearer to our own headlamp than that is in this layer, where a gentler light takes the beam's place
## (see Player._light_faces); all others are in the first one, like the rest of the world.
const NEAR_LAYER := 1 << 18

var _lamp_full := 0.0
var _lamp_left := 1.0
var _near := false
var _near_n := 0

## How near one has to be to such a lamp to be burnt by it (m).
static func burns_at(energy: float, falloff: float) -> float:
	return pow(energy / FACE_LIGHT, 1.0 / falloff)

## Into that layer, and back. (Called again and again while they are near: now and then it looks whether they
## have something new in their hands.)
func near_lamp(on: bool) -> void:
	_near_n = _near_n + 1 if on else 0
	if (not on and not _near) or (on and _near and _near_n % 5 != 0):
		return
	_near = on
	var from := 1 if on else NEAR_LAYER
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if g.layers == from:
			g.layers = NEAR_LAYER if on else 1

## A friend's headlamp, on somebody who stands right before them, is turned down itself.
func tone_lamp(dt: float) -> void:
	if not lamp_on:
		return
	var x := lamp.global_transform
	var cone := cos(deg_to_rad(lamp.spot_angle))
	var near := burns_at(_lamp_full, lamp.spot_attenuation)
	var left := 1.0
	for f: CharRig in get_tree().get_nodes_in_group("figure"):
		if f == self:
			continue
		var to := f.global_position + Vector3(0, 0.85, 0) - x.origin
		var d := maxf(to.length(), 0.3)
		if d < near and f.is_visible_in_tree():
			left = minf(left, lerpf(1.0, pow(d / near, lamp.spot_attenuation), smoothstep(cone - 0.08, cone + 0.10, -x.basis.z.normalized().dot(to / d))))
	_lamp_left = lerpf(_lamp_left, left, 1.0 - exp(-dt * 5.0))
	lamp.light_energy = _lamp_full * _lamp_left

## What is too small, or too close to the skin, to be seen in a shadow.
const SMALL := ["eyes", "eyelids", "brows", "mouth", "nose", "csat", "kercs"]

## Shows this rig only to other people: the first-person player hides their own body
## but keeps casting its shadow.
func set_first_person(on: bool) -> void:
	_first = on
	for n in meshes:
		var mi: MeshInstance3D = meshes[n]
		if String(n).get_slice("_", 0) in SMALL:
			mi.layers = 0 if on else 1
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for h in arms.hands + [headlamp]:
		for m: GeometryInstance3D in (h as Node).find_children("*", "GeometryInstance3D", true, false):
			if Konnyu.is_shade(m):
				m.visible = not on
			elif on:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			else:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if m.has_node("arnyek") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	tag.visible = tag.text != "" and not on

## The small things on our own face are not there at all for our own eyes.
func unseen(m: Node) -> bool:
	return _first and meshes.get(String(m.name)) == m and String(m.name).get_slice("_", 0) in SMALL

## What we see of ourselves flat on our back: the clothes, the boots and the gloves, not the head we look out of.
func show_own(on: bool) -> void:
	var see := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for n: String in meshes:
		if n.get_slice("_", 0) in OWN:
			(meshes[n] as MeshInstance3D).cast_shadow = see
	for h: MeshInstance3D in _ties:
		h.cast_shadow = see
	for h in arms.hands + [container, tool]:
		if h:
			for m: GeometryInstance3D in (h as Node).find_children("*", "GeometryInstance3D", true, false):
				if not Konnyu.is_shade(m):
					m.cast_shadow = see

## And climbing, only the trousers and the boots: from up here we would look down into an empty collar.
func show_legs(on: bool) -> void:
	for n: String in meshes:
		if n.get_slice("_", 0) in ["bot", "botl", "feet"]:
			(meshes[n] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

## "pick" is no animation: how somebody bends down for something is Stoop's. (Our own figure only tells the others.)
func play(n: String, blend := 0.2, speed := 1.0) -> void:
	if n == "pick":
		_picks = 0.35
		if not _first:
			arms.stoop.begin()
		return
	if anim == null or not anim.has_animation(n):
		return
	if _oneshot and n in LOOPS:
		return
	if n == _anim and anim.is_playing():
		anim.speed_scale = speed
		return
	_anim = n
	_oneshot = not (n in LOOPS)
	arms.set_action(n)
	anim.play(n, blend)
	anim.speed_scale = speed

## They bend down to that place (world), seen from outside: a hand has something of its own to do there. Says how long
## it takes them to get there.
func bend_to(at: Vector3, floor_y: Callable, left := false) -> float:
	if _first:
		return 0.0
	arms.stoop.ground = floor_y
	arms.stoop.begin(at, "bow_left" if left else "bow")
	return float(Stoop.PLAN.bow.down)

func current_anim() -> String:
	return "pick" if _picks > 0.0 else _anim

## What the legs do.
func gait() -> String:
	return _anim

func _lin(html: String) -> Vector3:
	var c := Color.html(html).srgb_to_linear()
	return Vector3(c.r, c.g, c.b)

func _apply_lid() -> void:
	if _lid_bone < 0:
		return
	var base: float = LID.get(look.get("eyes", "almos"), 0.0) + _gaze.y * 0.6   # the lid follows the eye
	var a: float = lerpf(base, LID_SHUT, _blink) - LID_CAP
	skeleton.set_bone_pose_rotation(_lid_bone, _lid_rest * Quaternion(Vector3.RIGHT, a))

## A blink: shuts quickly, stays shut for a moment, opens a little slower.
static func blink_amount(t: float) -> float:
	if t < 0.06:
		return smoothstep(0.0, 0.06, t)
	if t < 0.1:
		return 1.0
	return 1.0 - smoothstep(0.1, 0.26, t)

## Somebody who only stands about: while nobody sees them they are not moved, they stay the way they stood last.
var rests := false
var _seen: VisibleOnScreenNotifier3D
var _awake := true
var _age := 0.0

func _dozing(dt: float) -> bool:
	if not rests or DisplayServer.get_name() == "headless":
		return false
	if _seen == null:
		_seen = VisibleOnScreenNotifier3D.new()
		_seen.aabb = AABB(Vector3(-0.9, -0.2, -0.9), Vector3(1.8, 2.0, 1.8))
		add_child(_seen)
	_age += dt
	var up := _age < 1.0 or _seen.is_on_screen()
	if up != _awake:
		_awake = up
		anim.active = up
		arms.active = up
	return not up

func _process(dt: float) -> void:
	_picks -= dt
	if _dozing(dt):
		return
	_blink_t -= dt
	if _blink_t <= 0.0:
		# now and then a quick double blink
		_blink_t = 0.34 if randf() < 0.15 else randf_range(2.0, 5.5)
		_blink_age = 0.0
	_blink_age += dt
	_blink = maxf(blink_amount(_blink_age), fall.shut())
	_look_around(dt)
	_apply_lid()
	_talk(dt)

## Small, quick eye movements: glance aside, back to the middle, sometimes with a blink.
func _look_around(dt: float) -> void:
	if _eye_bones.is_empty():
		return
	_gaze_t -= dt
	if _gaze_t <= 0.0:
		_gaze_t = randf_range(0.5, 2.6)
		var r := randf()
		if r < 0.3:
			_gaze_to = Vector2.ZERO
		elif r < 0.75:
			_gaze_to = Vector2(randf_range(-0.14, 0.14), randf_range(-0.05, 0.08))
		else:
			_gaze_to = Vector2(randf_range(-0.3, 0.3), randf_range(-0.08, 0.14))
			if randf() < 0.35 and _blink_age > 0.4:
				_blink_age = 0.0
	_gaze = _gaze.lerp(_gaze_to, minf(1.0, dt * 24.0))
	for i in _eye_bones.size():
		var q := Quaternion(Vector3.UP, _gaze.x) * Quaternion(Vector3.RIGHT, _gaze.y)
		skeleton.set_bone_pose_rotation(_eye_bones[i], _eye_rest[i] * q)

## The mouth follows the voice: as wide as what is just being heard of it, and a new "syllable" every tenth
## of a second or so, so that it never stands open.
func _talk(dt: float) -> void:
	if _jaw_bone < 0:
		return
	var want := 0.0
	if mouth_force >= 0.0:
		want = mouth_force
	elif fall.down():
		want = fall.gape() * 0.6
	elif talk > 0.02:
		_syl_t -= dt
		if _syl_t <= 0.0:
			_syl_t = randf_range(0.08, 0.18)
			_syl = randf_range(0.10, 0.35) if _syl > 0.6 else randf_range(0.7, 1.0)
		want = _syl * clampf(0.35 + talk * 0.9, 0.0, 1.0)
	var rate := 34.0 if want > _jaw else 24.0
	_jaw = lerpf(_jaw, want, minf(1.0, dt * rate)) if mouth_force < 0.0 else want
	# the head goes up with the voice: a little for as long as they speak, a little with every syllable
	_said = move_toward(_said, 1.0 if want > 0.0 and not fall.down() else 0.0, dt * (7.0 if want > 0.0 else 3.0))
	nod = _said * (0.05 + 0.12 * _jaw)
	var down: float = JAW_MAX.get(look.get("mouth", "mosoly"), 0.03) * _jaw
	skeleton.set_bone_pose_position(_jaw_bone, _jaw_rest + Vector3(0, -down, down * JAW_OUT))

## The whole mouth gets bigger as it opens to speak, and goes up under the nose, where the collar does not hide
## it. `head`: where the head has just been put (called by ArmRig).
func mouth_wide(head: Transform3D) -> void:
	var m: MeshInstance3D = meshes.get("mouth_" + String(look.get("mouth", "mosoly")))
	if m == null:
		return
	var k := _said * _jaw
	var beard: MeshInstance3D = meshes.get("fh_" + String(look.get("fh", "nincs")))
	if beard and look.fh != "bajusz":
		beard.position = head.basis.orthonormalized().y * -0.018 * k        # it goes down with the chin
	if k < 0.01:
		m.transform = Transform3D.IDENTITY
		return
	var at := head * (skeleton.get_bone_global_rest(skeleton.get_bone_parent(_jaw_bone)).affine_inverse() * m.mesh.get_aabb().get_center())
	var big := Basis.from_scale(Vector3(1.0 + 0.30 * k, 1.0 + 0.45 * k, 1.0 + 0.30 * k))
	m.transform = Transform3D(big, at - big * at + head.basis.orthonormalized() * Vector3(0, 0.010 * k, 0.001 * k))
