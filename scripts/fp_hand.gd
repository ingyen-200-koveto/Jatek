class_name FpHand
extends Node3D
## A hand in a garden glove whose fingers really close (31 bones, poses in fp_poses.gd). In the
## first-person view it comes with the outfit's sleeve, or the bare forearm under short sleeves;
## the characters wear a lighter copy of the same glove on their own arms (arm_rig.gd).
## This node's own space is the hand's: x to the little finger (right hand), y out of the back of
## the hand, -z to the fingertips, the wrist at the origin. The left hand is the same, mirrored.

const SCENE := "res://assets/characters/hands.glb"
const SCENE_LIGHT := "res://assets/characters/hands_light.glb"
const JOINTS := ["index_1", "index_2", "index_3", "middle_1", "middle_2", "middle_3", "ring_1", "ring_2", "ring_3",
	"little_1", "little_2", "little_3", "thumb_1", "thumb_2", "thumb_3"]
const LONG_SLEEVES := {"esokabat": "coat", "pulcsi": "knit", "kabat1": "coat", "kabat2": "coat2", "kabat3": "coat3"}
const DARK_CLOTH := Color(0.135, 0.165, 0.215)     # the long raincoat's sleeves (worn.py: NAVY)
const WAX_CLOTH := Color(0.300, 0.205, 0.115)      # the duster's (WAX)
const BAND := Vector2(66.0, 92.0)      # and its tape, millimetres from the cuff
const FAT := Vector2(0.0022, 0.0070)   # how much fuller than modelled: all round the hand, and the forearm (m)
# how far a wrist goes (radians): up and down, towards the little finger, towards the thumb
const BEND_UP := 1.0
const BEND_LITTLE := 0.72
const BEND_THUMB := 0.40

const UPPER := 0.36                     # the upper arm, as long as it is made (it is stretched to the shoulder)

static var _mats := {}                  # kind and colour -> material
static var _uppers := {}                # sleeve mesh -> the upper arm that goes on from it
static var shoulders: Array = []        # our own (world), left first, while we see our body (OwnBody); else none
static var _ours: Array = []            # all of these hands that we see from inside

var left := false
var quick := 11.0                      # how fast the fingers move to a new pose
var size := 1.0                        # drawn this much bigger than life
var _skel: Skeleton3D
var _arm: Node3D                       # the sleeve or the bare forearm, hinged at the wrist
var _upper: MeshInstance3D             # and on from its elbow to our shoulder, when that can be seen
var _rest := {}                        # bone -> [index, parent's rest turn undone, own rest turn]
var _now := {}                         # joint -> how far it is turned from its rest (hand space)
var _goal := {}
var _pose := ""
var _fore := Quaternion.IDENTITY       # the forearm's turn at the wrist
var _moving := false                   # the fingers are on their way to a new pose
var _dirty := true                     # the wrist's bend has changed

static func make(is_left: bool, look: Dictionary) -> FpHand:
	var h := FpHand.new()
	h.left = is_left
	h._build(look, false)
	return h

func _enter_tree() -> void:
	if _arm and not self in _ours:
		_ours.append(self)

func _exit_tree() -> void:
	_ours.erase(self)

## Is there a hand of ours to be seen on this side just now?
static func drawn(is_left: bool) -> bool:
	for h: FpHand in _ours:
		if h.left == is_left and h.is_visible_in_tree():
			return true
	return false

## The glove alone, for a character's arm.
static func make_light(is_left: bool) -> FpHand:
	var h := FpHand.new()
	h.left = is_left
	h._build({}, true)
	return h

## Other gloves than the garden ones: the same pair in another colour.
func dye(c: Color) -> void:
	for m in _skel.find_children("*", "MeshInstance3D", true, false):
		if String(m.name) == "glove":
			(m as MeshInstance3D).material_override = _mat("glove_light", c)

## Bare hands: the glove's shape in plain skin.
func bare(skin: Color) -> void:
	for m in _skel.find_children("*", "MeshInstance3D", true, false):
		if String(m.name) == "glove":
			var key := "bare|" + skin.to_html()
			if not _mats.has(key):
				var s := StandardMaterial3D.new()
				s.grow = true
				s.grow_amount = FAT.x
				s.albedo_color = skin
				s.roughness = 0.62
				s.rim_enabled = true
				s.rim = 0.25
				s.rim_tint = 0.7
				_mats[key] = s
			(m as MeshInstance3D).material_override = _mats[key]

## kind: glove, glove_light, arm (bare), knit, coat, coat2 (dark, with a reflecting band), coat3 (waxed cloth).
static func _mat(kind: String, tint: Color) -> ShaderMaterial:
	var key := "%s|%s" % [kind, tint.to_html()]
	if _mats.has(key):
		return _mats[key]
	# texture, gain, relief, folds, soak, beads
	var spec: Array = {
		"glove": ["glove", 1.0, 1.0, false, 0.4, 0.7],
		# seen from a few steps away they need to stand out a little more
		"glove_light": ["glove", 1.45, 1.0, false, 0.25, 0.0],
		"coat": ["sleeve_coat", 4.3, 1.0, true, 0.1, 1.0],
		"coat2": ["sleeve_coat", 7.0, 1.0, true, 0.1, 1.0],
		"coat3": ["sleeve_coat", 6.0, 1.0, true, 0.1, 1.0],
		"knit": ["sleeve_knit", 5.2, 1.0, true, 0.38, 0.0],
		"arm": ["sleeve_arm", 4.6, 0.8, true, 0.0, 0.8],
	}[kind]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fp_arm.gdshader")
	for t in ["col", "nrm", "orm"]:
		m.set_shader_parameter(t + "_tex", load("res://assets/characters/%s_%s.png" % [spec[0], t]))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("gain", spec[1])
	m.set_shader_parameter("relief", spec[2])
	m.set_shader_parameter("folds", spec[3])
	m.set_shader_parameter("soak", spec[4])
	m.set_shader_parameter("bead_k", spec[5])
	m.set_shader_parameter("span", Vector2(300, 300) if spec[0] == "glove" else Vector2(300, 480))
	m.set_shader_parameter("fat", Vector2(0.0, FAT.y) if kind == "arm" else FAT)      # (the arm stays inside the glove's cuff)
	if kind == "coat2":
		m.set_shader_parameter("band", BAND)
	_mats[key] = m
	return m

func _build(look: Dictionary, light: bool) -> void:
	var flip := Node3D.new()
	if left:
		flip.transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3.ZERO)
	add_child(flip)
	var root := (load(SCENE_LIGHT if light else SCENE) as PackedScene).instantiate() as Node3D
	flip.add_child(root)
	_skel = root.find_children("*", "Skeleton3D", true, false)[0]
	var sleeve: String = "" if light else String(LONG_SLEEVES.get(String(look.top), "arm"))
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var n := String(mi.name)
		if n == "glove":
			mi.material_override = _mat("glove_light" if light else "glove", Color.WHITE)
		elif n == sleeve.trim_suffix("2").trim_suffix("3"):
			var skin := Color.html(look.skin)
			skin = skin.lerp(Color.from_hsv(0.0, 0.0, skin.get_luminance()), 0.14).darkened(0.06)
			var cloth: Color = {"coat2": DARK_CLOTH, "coat3": WAX_CLOTH}.get(sleeve, Color.html(look.top_color))
			mi.material_override = _mat(sleeve, skin if sleeve == "arm" else cloth)
			_arm = mi
		else:
			mi.free()
			continue
		# the fingers move out of the box the mesh was measured in
		mi.extra_cull_margin = 0.2
		if not light:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.layers = 4
	for i in _skel.get_bone_count():
		var p := _skel.get_bone_parent(i)
		var pr := _skel.get_bone_global_rest(p).basis.get_rotation_quaternion() if p >= 0 else Quaternion.IDENTITY
		_rest[_skel.get_bone_name(i)] = [i, pr.inverse(), _skel.get_bone_global_rest(i).basis.get_rotation_quaternion()]
	for j in JOINTS:
		_now[j] = Quaternion.IDENTITY
		_goal[j] = Quaternion.IDENTITY
	pose("rest", true)

static func _turn(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion(v / a, a) if a > 0.0001 else Quaternion.IDENTITY

## Moves the fingers towards a pose (see FpPoses). `mix` blends a second pose in by k.
func pose(n: String, at_once := false, mix := "", k := 0.0) -> void:
	var key := "%s/%s/%.2f" % [n, mix, k]
	if key == _pose and not at_once:
		return
	_pose = key
	var a: Dictionary = FpPoses.POSES[n]
	var b: Dictionary = FpPoses.POSES.get(mix, {})
	for j in JOINTS:
		var q := _turn(a.get(j, Vector3.ZERO))
		if not b.is_empty():
			q = q.slerp(_turn(b.get(j, Vector3.ZERO)), k)
		_goal[j] = q
		if at_once:
			_now[j] = q
	_moving = not at_once
	if at_once:
		_apply()

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	if _moving:
		var k := 1.0 - exp(-quick * dt)
		_moving = false
		for j in JOINTS:
			var n: Quaternion = _now[j]
			var g: Quaternion = _goal[j]
			if absf(n.dot(g)) < 0.999999:
				_now[j] = n.slerp(g, k)
				_moving = true
		_bend_fingers()
	if _dirty:
		_bend_wrist()
	if _arm:
		_join()

## The arm goes on to the shoulder of the body we look down on.
func _join() -> void:
	if shoulders.is_empty():
		if _upper:
			_upper.visible = false
		return
	if _upper == null:
		_upper = MeshInstance3D.new()
		_upper.mesh = _upper_mesh((_arm as MeshInstance3D).mesh)
		_upper.material_override = (_arm as MeshInstance3D).material_override
		_upper.extra_cull_margin = 0.6
		_upper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_upper.layers = (_arm as MeshInstance3D).layers
		_arm.add_child(_upper)
	_upper.visible = true
	var to: Vector3 = _arm.global_transform.affine_inverse() * (shoulders[0 if left else 1] as Vector3)
	_upper.set_instance_shader_parameter("bend", Vector4(to.x, to.y, to.z, UPPER))

## A tube that begins as the open end of this sleeve and rounds out, straight on (the shader bends it). Its cloth is
## the sleeve's, mirrored at the elbow; CUSTOM0 says how far along it each point is.
static func _upper_mesh(sleeve: Mesh) -> ArrayMesh:
	if _uppers.has(sleeve):
		return _uppers[sleeve]
	var a := sleeve.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var vn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var vc: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var end := -INF
	for p in v:
		end = maxf(end, p.z)
	var ring: Array = []
	for i in v.size():
		if v[i].z > end - 0.0015:
			ring.append([uv[i].x, v[i], uv[i].y, vn[i], vc[i].r if i < vc.size() else 0.75])
	ring.sort_custom(func(p, q): return p[0] < q[0])
	var n := ring.size()
	var r := 0.0
	for q: Array in ring:
		r += Vector2(q[1].x, q[1].y).length() / n
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var pts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var tan_ := PackedFloat32Array()
	var tex := PackedVector2Array()
	var col := PackedColorArray()
	var far := PackedFloat32Array()
	var idx := PackedInt32Array()
	var steps := [0.0, 0.05, 0.11, 0.18, 0.26, 0.36, 0.48, 0.62, 0.78, 0.86, 0.92, 0.96, 0.99, 1.0]
	for j in steps.size():
		var t: float = steps[j]
		var k := smoothstep(0.0, 0.4, t)
		# (round at the shoulder)
		var big := r * (1.0 + 0.16 * smoothstep(0.1, 0.7, t)) * sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, t - 0.78) / 0.22, 2.0)))
		for q: Array in ring:
			var p := Vector2(q[1].x, q[1].y)
			var d := p.normalized()
			p = p.lerp(d * big, k)
			pts.append(Vector3(p.x, p.y, end + t * UPPER))
			# (it takes over from the sleeve exactly as that ends, light and folds too)
			nrm.append((q[3] as Vector3).slerp(Vector3(d.x, d.y, 0.0), smoothstep(0.0, 0.3, t)).normalized())
			tan_.append_array([-d.y, d.x, 0.0, 1.0])
			tex.append(Vector2(q[0], float(q[2]) + t * UPPER * 2.2))
			col.append(Color(lerpf(float(q[4]), 0.75, smoothstep(0.0, 0.3, t)), 0.0, 0.0))
			far.append(t)
	for j in steps.size() - 1:
		for i in n - 1:
			var p := j * n + i
			idx.append_array([p, p + 1, p + n, p + 1, p + n + 1, p + n])
	out[Mesh.ARRAY_VERTEX] = pts
	out[Mesh.ARRAY_NORMAL] = nrm
	out[Mesh.ARRAY_TANGENT] = tan_
	out[Mesh.ARRAY_TEX_UV] = tex
	out[Mesh.ARRAY_COLOR] = col
	out[Mesh.ARRAY_CUSTOM0] = far
	out[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_uppers[sleeve] = m
	return m

func _apply() -> void:
	_bend_fingers()
	_bend_wrist()

func _bend_fingers() -> void:
	for j in JOINTS:
		var d: Quaternion = _now[j]
		var r: Array = _rest[j]
		_skel.set_bone_pose_rotation(r[0], (r[1] as Quaternion) * d * (r[2] as Quaternion))
		# the skin over a joint follows it half way
		var h: Array = _rest[j + "h"]
		_skel.set_bone_pose_rotation(h[0], (h[1] as Quaternion) * Quaternion.IDENTITY.slerp(d, 0.5) * (h[2] as Quaternion))

## The forearm (and the glove's cuff) turns about the wrist while the hand stays put.
func _bend_wrist() -> void:
	_dirty = false
	var fb := Basis(_fore)
	var fi: int = _rest["forearm"][0]
	var hi: int = _rest["hand"][0]
	var fg := Transform3D(fb, Vector3.ZERO) * _skel.get_bone_global_rest(fi)
	_skel.set_bone_pose(fi, fg)
	_skel.set_bone_pose(hi, fg.affine_inverse() * _skel.get_bone_global_rest(hi))
	if _arm:
		_arm.transform = Transform3D(fb, Vector3.ZERO)

## Points the forearm at the elbow (global space).
func aim(elbow: Vector3) -> void:
	var d := global_transform.affine_inverse() * elbow
	if left:
		d.x = -d.x
	if d.length() < 0.001:
		return
	d = d.normalized()
	var a := Vector3.BACK.angle_to(d)
	if a > 0.001:
		# no wrist bends farther than wrists do; the forearm misses the elbow a little then
		var n := Vector2(d.x, d.y).normalized()
		var side := BEND_LITTLE if n.x > 0.0 else BEND_THUMB
		var most := 1.0 / sqrt(n.x * n.x / (side * side) + n.y * n.y / (BEND_UP * BEND_UP))
		if a > most:
			d = Vector3(n.x * sin(most), n.y * sin(most), cos(most))
	var q := Quaternion(Vector3.BACK, d)
	if (q - _fore).length_squared() > 1e-11:        # (any coarser, and the arm creeps in steps one can see)
		_fore = q
		_dirty = true

## Bends the wrist now instead of on the next frame.
func settle() -> void:
	if _dirty:
		_bend_wrist()

## Closes the hand round a bar: `grip` is the middle of the grip, `axis` the bar's direction
## (towards the little finger for a handle, towards the working end for a tool), `elbow` where the
## arm comes from. All global. `bar` names the pose. The hand turns about the bar to face the elbow, or
## with its thumb side towards `up` if that is given (a tool held like a person would, thumb on top).
func hold(grip: Vector3, axis: Vector3, elbow: Vector3, bar: String, up_to := Vector3.ZERO) -> void:
	var b: Array = FpPoses.BARS[bar]
	var c: Vector3 = b[0]
	var d: Vector3 = b[1]
	if left:
		c.x = -c.x
		d.x = -d.x
	var zp := (Vector3.BACK - d * d.z).normalized()
	var own := Basis(d, zp, d.cross(zp))
	var ax := axis.normalized()
	var org := grip
	var bs := Basis()
	for i in 3:
		var u := elbow - org if up_to == Vector3.ZERO else up_to
		var up := u - ax * ax.dot(u)
		if up.length() < 0.001:
			up = Vector3.UP
		up = up.normalized()
		bs = Basis(ax, up, ax.cross(up)) * own.transposed()
		org = grip - bs * c * size
	global_transform = Transform3D(bs.orthonormalized().scaled(Vector3.ONE * size), org)
	aim(elbow)

## Across the palm at right angles to the bar, towards the wrist: thumb and fingers squeeze along
## this line, so this is how tongs open.
func palm_side(n: String) -> Vector3:
	var d: Vector3 = FpPoses.BARS[n][1]
	if left:
		d.x = -d.x
	return (global_basis * (Vector3.BACK - d * d.z)).normalized()

## Where a bar lies in the closed hand right now: [point, direction], global.
func bar(n: String) -> Array:
	var b: Array = FpPoses.BARS[n]
	var c: Vector3 = b[0]
	var d: Vector3 = b[1]
	if left:
		c.x = -c.x
		d.x = -d.x
	return [global_transform * c, (global_basis * d).normalized()]
