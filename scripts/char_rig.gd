class_name CharRig
extends Node3D
## A player character built from the Blender export: shows the chosen parts, colours them,
## blinks, looks around, moves its mouth when the player talks, plays animations, wears a headlamp
## and holds the container and the tool in gloved hands (arm_rig.gd).

const GLB := "res://assets/characters/csigasz.glb"
const LOOPS := ["idle", "walk", "run", "crouch", "crouch_walk", "inspect", "inspect_walk"]
# the bones the inspect pose holds still while the legs walk on underneath
const HOLD_BONES := ["spine", "head", "upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R", "hand.L", "hand.R"]

# every choice the customiser offers; the first entry is the default
const OPTIONS := {
	"hair": ["gondor", "oldalt", "copf", "konty", "tuske", "kopasz"],
	"eyes": ["almos", "nyugodt", "eber"],
	"nose": ["krumpli", "gomb", "hosszu"],
	"mouth": ["mosoly", "vigyor", "o"],
	"brows": ["vastag", "vekony", "nincs"],
	"fh": ["nincs", "bajusz", "szakall", "kecske"],
	"hat": ["kalap", "sapka", "baseball", "eso", "svajci", "nincs"],
	"top": ["esokabat", "triko", "pulcsi", "ing", "melleny"],
	"bottom": ["farmer", "rovid", "kertesz"],
	"feet": ["gumicsizma", "szandal", "cipo"],
	"acc": ["nincs", "szemuveg", "hatizsak", "sal"],
}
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
# how far the jaw bone turns (radians) at full voice; the hinge sits well behind the mouth
const JAW_MAX := {"mosoly": 0.12, "vigyor": 0.1, "o": 0.1}

var look := {}
var skeleton: Skeleton3D
var anim: AnimationPlayer
var meshes := {}             # name -> MeshInstance3D
var lamp: SpotLight3D
var lamp_on := false
var arms: ArmRig               # what the hands do
var container: Node3D          # what they carry (none in hand when pulling a handcart)
var tool: Node3D
var fill_k := 0.0
var _shells: Array = []
var _gear := Vector2i(-1, 0)
var head_slot: Node3D
var back_slot: Node3D          # on the spine, turned so +Z is the picker's back; origin at the spine bone
var carry_back := false         # a basket on the back: straps on, the backpack accessory off
var _straps: MeshInstance3D
var tag: Label3D
var _lid_bone := -1
var _lid_rest := Quaternion.IDENTITY
var _blink_t := 2.0
var _blink := 0.0
var _blink_age := 9.0
var talk := 0.0                 # voice level of this player right now, 0..1 (set by main)
var mouth_force := -1.0         # test renders: hold the jaw this far open
var _jaw_bone := -1
var _jaw_rest := Quaternion.IDENTITY
var _jaw := 0.0
var _syl := 0.0
var _syl_t := 0.0
var _eye_bones: Array[int] = []
var _eye_rest: Array[Quaternion] = []
var _gaze := Vector2.ZERO        # x: turn to the side, y: down
var _gaze_to := Vector2.ZERO
var _gaze_t := 1.0
var _anim := ""
var _oneshot := false

static var _scene: PackedScene
static var _mat: ShaderMaterial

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

const NAMES_M := ["Laci bá", "Pista", "Gergő", "Feri", "Jóska bá", "Tibi", "Bence"]
const NAMES_F := ["Marika", "Zsófi", "Erzsi", "Juci", "Kati", "Ilonka", "Panni"]

## A name that suits the look: nobody with a moustache gets called Marika.
static func fitting_name(l: Dictionary, rng: RandomNumberGenerator) -> String:
	var bearded := String(l.get("fh", "nincs")) != "nincs"
	var pool: Array = NAMES_M if bearded or rng.randf() < 0.5 else NAMES_F
	return pool[rng.randi() % pool.size()]

## Fills in anything missing or unknown, so looks from other players can never break the rig.
static func sanitize(l: Dictionary) -> Dictionary:
	var d := default_look()
	for k in d:
		if not l.has(k):
			continue
		if OPTIONS.has(k):
			if String(l[k]) in OPTIONS[k]:
				d[k] = String(l[k])
		elif typeof(l[k]) == TYPE_STRING and Color.html_is_valid(l[k]):
			d[k] = l[k]
	return d

func build() -> void:
	if _scene == null:
		_scene = load(GLB)
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/character.gdshader")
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
		var mi := m as MeshInstance3D
		meshes[String(mi.name)] = mi
		mi.material_override = _mat
		mi.set_instance_shader_parameter("tint", Vector3.ONE)
		mi.set_instance_shader_parameter("tint2", Vector3(0.2, 0.2, 0.2))
		mi.set_instance_shader_parameter("pattern", 0.0)
		mi.set_instance_shader_parameter("wet", 0.0)
	_lid_bone = skeleton.find_bone("lid")
	if _lid_bone >= 0:
		_lid_rest = skeleton.get_bone_rest(_lid_bone).basis.get_rotation_quaternion()
	_jaw_bone = skeleton.find_bone("jaw")
	if _jaw_bone >= 0:
		_jaw_rest = skeleton.get_bone_rest(_jaw_bone).basis.get_rotation_quaternion()
	for bn in ["eye.L", "eye.R"]:
		var bi := skeleton.find_bone(bn)
		if bi >= 0:
			_eye_bones.append(bi)
			_eye_rest.append(skeleton.get_bone_rest(bi).basis.get_rotation_quaternion())
	_blink_t = randf_range(0.5, 4.0)
	_gaze_t = randf_range(0.3, 2.0)
	arms = ArmRig.new()
	skeleton.add_child(arms)
	arms.setup(self)
	head_slot = _attach("head")
	back_slot = _attach("spine")
	back_slot.rotation.y = PI
	# headlamp beam from the lens, pointing where the face points
	lamp = SpotLight3D.new()
	lamp.position = Vector3(0, 0.40, 0.24)      # in head-bone space: up the bone, out the front
	lamp.rotation = Vector3(-PI / 2 + 0.25, 0, 0)
	lamp.spot_range = 16.0
	lamp.spot_angle = 26.0
	lamp.spot_attenuation = 0.8
	lamp.light_energy = 0.0
	lamp.light_color = Color(1.0, 0.95, 0.85)
	lamp.light_volumetric_fog_energy = 1.4
	lamp.shadow_enabled = false
	head_slot.add_child(lamp)
	tag = Label3D.new()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = false
	tag.fixed_size = false
	tag.pixel_size = 0.0021
	tag.font_size = 60
	tag.outline_size = 12
	tag.font = _tag_font()
	tag.modulate = Color(1, 1, 1, 1)
	tag.outline_modulate = Color(0.03, 0.03, 0.02, 0.9)
	tag.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	tag.position = Vector3(0, 1.72, 0)
	tag.visible = false
	add_child(tag)
	set_look(default_look())
	play("idle")

static var _font: FontVariation

static func _tag_font() -> Font:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = load("res://assets/fonts/Nunito.ttf")
		_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800}
	return _font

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
	look = sanitize(l)
	var skin := _lin(look.skin)
	var hair := _lin(look.hair_color)
	var hat_on: bool = look.hat != "nincs"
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
				pattern = 5.0
			"eyes", "headlamp", "lamp_lens":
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
					"hairx":
						show = look.hair == val and not hat_on
						tint = hair
						pattern = 6.0
					"hat":
						show = look.hat == val
						tint = _lin(look.hat_color)
						pattern = 3.0 if val == "sapka" else (4.0 if val == "eso" else 0.0)
					"top":
						show = look.top == val
						tint = _lin(look.top_color)
						if val == "ing":
							pattern = 1.0
							tint2 = tint * 0.25
						elif val == "esokabat" or val == "melleny":
							pattern = 4.0
						elif val == "pulcsi":
							pattern = 3.0
					"bot":
						show = look.bottom == val
						tint = _lin(look.bottom_color)
						pattern = 2.0
					"feet":
						show = look.feet == val
						tint = _lin(look.feet_color)
						pattern = 4.0 if val == "gumicsizma" else 0.0
					"acc":
						show = look.acc == val and not (val == "hatizsak" and carry_back)
		mi.visible = show
		mi.set_instance_shader_parameter("tint", tint)
		mi.set_instance_shader_parameter("tint2", tint2)
		mi.set_instance_shader_parameter("pattern", pattern)
	_apply_lid()

## Puts a container (index in Gear.CONTAINERS, -1 = none) and a picking tool (0 = bare hands) in
## this character's hands. The handcart is not one of them: main.gd keeps it and sets `arms.pull`.
func equip(ct: int, tt: int) -> void:
	if _gear == Vector2i(ct, tt):
		return
	var was := _gear
	_gear = Vector2i(ct, tt)
	if ct != was.x:
		if container:
			container.queue_free()
		container = null
		arms.cont = null
		arms.reset()
		_shells = []
		var kind := String(Gear.CONTAINERS[ct].kind) if ct >= 0 else ""
		if kind == "hand" or kind == "sack":
			container = Gear.container_model(ct)
			var id := String(Gear.CONTAINERS[ct].id)
			arms.cont_scale = {"kosar": 0.62, "zsak": 0.68}.get(id, 0.67)
			arms.cont_out = 0.135 if id == "kosar" else 0.115
			arms.cont_bar = {"vodor": "wire", "zsak": "neck"}.get(id, "wood")
			container.top_level = true
			add_child(container)
			arms.cont = container
		elif kind == "back":
			# on the spine, its near side upright against the back, held by two straps
			container = Gear.container_model(ct)
			container.scale = Vector3.ONE * 0.95
			container.position = Vector3(0, -0.14, 0.324)
			container.rotation.x = 0.159
			back_slot.add_child(container)
		set_carry_back(kind == "back")
		if container:
			_shells = Gear.add_shells(container, 10, 17)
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
			arms.tool_bar = "tongs" if String(Gear.TOOLS[tt].id) == "csipesz" else "tool"
			arms.tool_len = (tool.get_meta("tip") as Vector3).length()
			arms.tool_sweeps = float(Gear.TOOLS[tt].sweep) > 0.0

## How full the container in hand or on the back is, 0..1.
func set_fill(k: float) -> void:
	fill_k = clampf(k, 0.0, 1.0)
	arms.cont_full = fill_k
	if container:
		Gear.set_fill(container, fill_k, 0 if fill_k < 0.01 else clampi(int(ceil(fill_k * _shells.size())), 1, _shells.size()), _shells)

## Holds a picked snail up to look at it, or stops doing so.
func show_snail(on: bool) -> void:
	arms.showing = on
	if on and arms.snail == null:
		var s := Snail.make_model(34.0, Snail.Species.ROMAN, randf() * 40.0)
		s.top_level = true
		add_child(s)
		Gear.no_shadows(s)
		var b := s.get_node("Body") as GeometryInstance3D
		b.set_instance_shader_parameter("retract", 0.72)
		b.set_instance_shader_parameter("crawl", 0.0)
		arms.snail = s

## Leather straps for a basket worn on the back, and the backpack accessory out of the way.
func set_carry_back(on: bool) -> void:
	carry_back = on
	if on and _straps == null:
		_straps = MeshLib.mi(_strap_mesh(), MeshLib.vc(0.75), Vector3.ZERO, Vector3.ZERO, false)
		back_slot.add_child(_straps)
	if _straps:
		_straps.visible = on
	set_look(look)

static var _strap_cache: ArrayMesh

## Two straps that run from the basket's rim round the sides of the body above the arms, down the
## front and back under the arms to the basket's foot, just outside the clothes. Built in the
## back slot's frame: the rig's frame moved down to the spine bone (0, 0.52, 0).
static func _strap_mesh() -> ArrayMesh:
	if _strap_cache:
		return _strap_cache
	# how deep the body is (centre to skin) at a few heights, plus room for a coat
	var depth := [[0.35, 0.142], [0.45, 0.195], [0.55, 0.221], [0.65, 0.23], [0.75, 0.227], [0.85, 0.221], [0.95, 0.216]]
	var radius := func(y: float) -> float:
		var r: float = depth[0][1]
		for i in depth.size() - 1:
			var a: Array = depth[i]
			var b: Array = depth[i + 1]
			if y >= float(a[0]) and y <= float(b[0]):
				r = lerpf(a[1], b[1], (y - float(a[0])) / (float(b[0]) - float(a[0])))
			elif y > float(b[0]):
				r = b[1]
		return r + 0.045
	# (angle from the middle of the back, height): over the side, down the front, back under the arm
	var path := [[0.42, 0.88], [1.0, 0.86], [1.57, 0.8], [2.2, 0.7], [2.62, 0.6], [2.7, 0.5], [2.3, 0.44], [1.57, 0.42], [0.8, 0.42], [0.42, 0.44]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx in [-1.0, 1.0]:
		var pts: Array = []
		for i in path.size() - 1:
			var a: Array = path[i]
			var b: Array = path[i + 1]
			for k in 6:
				var t := float(k) / 6.0
				var ang := lerpf(a[0], b[0], t)
				var y := lerpf(a[1], b[1], t)
				var r: float = radius.call(y)
				pts.append(Vector3(sx * sin(ang) * r, y - 0.52, cos(ang) * r))
		var last: Array = path[-1]
		var rl: float = radius.call(float(last[1]))
		pts.append(Vector3(sx * sin(float(last[0])) * rl, float(last[1]) - 0.52, cos(float(last[0])) * rl))
		MeshLib.tube_into(st, pts, 0.013, 0.013, Color(0.3, 0.17, 0.08), 6, false, false)
		# a buckle on the front
		var bk: Vector3 = pts[int(pts.size() * 0.42)]
		MeshLib.ellipsoid_into(st, bk + Vector3(0, 0, -0.008), Vector3(0.022, 0.026, 0.008), Color(0.55, 0.5, 0.4), 8)
	st.generate_normals()
	_strap_cache = st.commit()
	return _strap_cache

func set_wet(w: float) -> void:
	for n in meshes:
		(meshes[n] as MeshInstance3D).set_instance_shader_parameter("wet", w)

func set_lamp(on: bool, energy := 2.2, angle := 26.0, reach := 16.0, shadows := false) -> void:
	lamp_on = on
	lamp.light_energy = energy if on else 0.0
	lamp.spot_angle = angle
	lamp.spot_range = reach
	lamp.shadow_enabled = shadows and on
	var lens: MeshInstance3D = meshes.get("lamp_lens")
	if lens:
		lens.set_instance_shader_parameter("tint", Vector3(6, 5.5, 4.5) if on else Vector3.ONE)
		lens.set_instance_shader_parameter("pattern", 0.0)

## Shows this rig only to other people: the first-person player hides their own body
## but keeps casting its shadow.
func set_first_person(on: bool) -> void:
	for n in meshes:
		var mi: MeshInstance3D = meshes[n]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for h in arms.hands:
		for m in (h as Node).find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	tag.visible = tag.text != "" and not on

func play(n: String, blend := 0.2, speed := 1.0) -> void:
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

func current_anim() -> String:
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

func _process(dt: float) -> void:
	_blink_t -= dt
	if _blink_t <= 0.0:
		# now and then a quick double blink
		_blink_t = 0.34 if randf() < 0.15 else randf_range(2.0, 5.5)
		_blink_age = 0.0
	_blink_age += dt
	_blink = blink_amount(_blink_age)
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

## The jaw follows the voice: a new "syllable" every tenth of a second or so, opening wider
## the louder the player speaks, and closing between words.
func _talk(dt: float) -> void:
	if _jaw_bone < 0:
		return
	var want := 0.0
	if mouth_force >= 0.0:
		want = mouth_force
	elif talk > 0.02:
		_syl_t -= dt
		if _syl_t <= 0.0:
			_syl_t = randf_range(0.07, 0.17)
			_syl = 0.12 if randf() < 0.2 else randf_range(0.35, 1.0)
		want = _syl * clampf(0.4 + talk * 1.3, 0.0, 1.0)
	var rate := 22.0 if want > _jaw else 14.0
	_jaw = lerpf(_jaw, want, minf(1.0, dt * rate)) if mouth_force < 0.0 else want
	var a: float = JAW_MAX.get(look.get("mouth", "mosoly"), 0.1) * _jaw
	skeleton.set_bone_pose_rotation(_jaw_bone, _jaw_rest * Quaternion(Vector3.RIGHT, a))
