class_name OwnBody
extends RefCounted
## What we see of ourselves when we look down: the clothes, trousers and boots the others see on us, moved by the same
## steps, but no head to look out of. Our eyes are at the front of the face, so the trunk stands a little behind them;
## and since nobody sees more than the front of their own belly from up there, it is drawn flatter than it is, or it
## would hide the boots. An arm that has something to do is FpView's (its hands go on to our shoulders then, see
## FpHand), the other one hangs at our side: that is the arm the others see.

const TRUNK := ["top", "kant", "hev", "csat", "ker", "kercs"]
const LEGS := ["bot", "botl", "feet"]
const BEHIND := 0.20                   # the trunk stands so far behind the eyes (m)
const SLIM := Vector3(0.90, 1.0, 0.50) # how much of its size is drawn: across, up, front to back
const LEAN := 0.35                     # the chest a little further back than the belly (radians)
const AHEAD := 0.10                    # and the legs so far out in front of it
const ASTRIDE := 0.22                  # on a bicycle: so far behind its place
const ROUND := 1.75                    # turned further round on a seat than this we look over our shoulder (radians)
# how far down the lower edge of what we see has to be for our body to come into view, and from where on all of it is
# in its place (radians): on our feet; with bent knees, which come out in front of us
const EDGE := [Vector2(-1.00, -1.15), Vector2(-0.70, -0.88)]

static var _cut := {}                  # mesh -> [the same without arms, the left one, the right one]

var rig: CharRig
var on := false                        # there to be seen just now
var k := 0.0                           # 0..1: how far it has gone into its place under our eyes
var _back := 1.0                       # 0..1: how far the whole figure stands behind them
var cycling := false                   # on a bicycle: the hips are on the saddle, the boots on the pedals, only the trunk goes back
var _of := {}                          # name -> our own MeshInstance3D
var _sleeves := [[], []]               # the arms' own, left first
var _free := [false, false]            # that arm is there to be seen
# our shoulders and hands, in the space the figure stands in
var _joints := [Vector3(-0.19, 0.74, 0.24), Vector3(0.19, 0.74, 0.24)]
var _hands := [Transform3D(Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP), Vector3(-0.31, 0.40, 0.22)), Transform3D(Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP), Vector3(0.31, 0.40, 0.22))]

func setup(r: CharRig) -> void:
	rig = r
	rig.arms.own = self

## Everything here that is not the figure itself: it has its own light (see Player._own_layers).
func has(m: Node) -> bool:
	return m.has_meta("own")

## The clothes have changed.
func dress() -> void:
	for n: String in _of.keys():
		if not (rig.meshes[n] as MeshInstance3D).visible:
			for c: Node in _of[n]:
				c.queue_free()
			_of.erase(n)
	for n: String in rig.meshes:
		var kind := n.get_slice("_", 0)
		var m: MeshInstance3D = rig.meshes[n]
		if not m.visible or not (kind in TRUNK or kind in LEGS or n == "body"):
			continue
		if not _of.has(n):
			var l: Array = []
			if kind in LEGS:
				l = [_make(m, m.mesh)]
			else:
				var c := pieces(m)
				# (of the skin only the arms: under a long sleeve there is nothing to see of those either)
				l = [null if n == "body" else _make(m, c[0]), _make(m, c[1]), _make(m, c[2])]
			_of[n] = l.filter(func(q): return q != null)
		for c: MeshInstance3D in _of[n]:
			for q: String in ["tint", "tint2", "pattern", "wet"]:
				c.set_instance_shader_parameter(q, m.get_instance_shader_parameter(q))
	_free = [false, false]
	_seen(on)

func _make(m: MeshInstance3D, mesh: Mesh) -> MeshInstance3D:
	if mesh == null:
		return null
	var c := MeshInstance3D.new()
	c.mesh = mesh
	c.skin = m.skin
	m.get_parent().add_child(c)
	c.skeleton = m.skeleton
	c.transform = m.transform
	c.material_override = m.material_override
	for s in mini(mesh.get_surface_count(), m.mesh.get_surface_count()):
		c.set_surface_override_material(s, m.get_surface_override_material(int(mesh.get_meta("of", range(9))[s])))
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.layers = FpView.LAYER
	c.extra_cull_margin = 0.5
	c.visible = false
	c.set_meta("own", int(mesh.get_meta("arm", -1)))
	return c

## Shows what there is to be seen now, or none of it.
func _seen(yes: bool) -> void:
	on = yes
	var long: bool = FpHand.LONG_SLEEVES.has(CharRig.worn_top(rig.look, rig.gear))
	for n: String in _of:
		for c: MeshInstance3D in _of[n]:
			var arm := int(c.get_meta("own"))
			c.visible = yes and (arm < 0 or (bool(_free[arm]) and not (n == "body" and long)))

## The gloves on the figure's own hands: seen by us as well, or only by the lamps.
func _glove(i: int, yes: bool) -> void:
	for g: GeometryInstance3D in (rig.arms.hands[i] as Node).find_children("*", "GeometryInstance3D", true, false):
		if not Konnyu.is_shade(g):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if yes else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			g.layers = FpView.LAYER if yes else 2

## Every frame, once the eyes are where they go and both hands have something to do or not.
func follow(p: Player, dt: float) -> void:
	# lying in the mud, climbing and standing on somebody's hands we are seen in full or not at all (Player)
	cycling = p.pair_lock == "bike"
	var there: bool = rig._first and p.visible and p.slip_t < 0.0 and (p.pair_body == null or cycling) and not p.pair_lock in ["hold", "up"]
	_back = move_toward(_back, 1.0 if there and not cycling else 0.0, dt * 7.0)
	# (behind the eyes, wherever they look: the seat keeps the figure itself turned its own way)
	rig.position = Vector3(0, 0, BEHIND * _back)
	var bent := 1.0 if p.riding() else inverse_lerp(Player.EYE, Player.EYE_CROUCH, p._eye - p.lean.at.y)
	var e: Vector2 = (EDGE[0] as Vector2).lerp(EDGE[1], clampf(bent, 0.0, 1.0))
	var want := smoothstep(e.x, e.y, p.camera.rotation.x - deg_to_rad(p.camera.fov) * 0.5) if there else 0.0
	k = move_toward(k, want, dt * 8.0)
	var now := there and k > 0.0 and absf(wrapf(rig.rotation.y, -PI, PI)) < ROUND
	var free := [false, false]
	if now:
		for i in 2:
			free[i] = not FpHand.drawn(i == 0)
	if now != on or free != _free:
		for i in 2:
			if free[i] != _free[i]:
				_glove(i, free[i])
		_free = free
		_seen(now)
	FpHand.shoulders = _shoulders() if on else []

## Out of sight at once: a menu covers the world.
func hide() -> void:
	k = 0.0
	for i in 2:
		if _free[i]:
			_glove(i, false)
	_free = [false, false]
	_seen(false)
	FpHand.shoulders = []

## The figure's layers have been set anew.
func again() -> void:
	for i in 2:
		if _free[i]:
			_glove(i, true)

func _stand() -> Transform3D:
	return (rig.get_parent() as Node3D).global_transform

func _shoulders() -> Array:
	var x := _stand()
	return [x * (_joints[0] as Vector3), x * (_joints[1] as Vector3)]

func shoulder(i: int) -> Vector3:
	return _stand() * (_joints[i] as Vector3)

## Where our hand hangs when it has nothing to do (world).
func hand(i: int) -> Transform3D:
	return _stand() * (_hands[i] as Transform3D)

## Called when the steps and the arms are done with the skeleton: the trunk goes back and flat, the legs come forward,
## the arms go along with their shoulders.
func pose(sk: Skeleton3D) -> void:
	var gx := sk.global_transform
	var inv := (gx.affine_inverse() * rig.global_transform).orthonormalized()       # from the figure's space (it faces -z) to the skeleton's
	var out := inv.affine_inverse()
	var head := sk.find_bone("head")
	var spine := sk.find_bone("spine")
	var was_head := sk.get_bone_global_pose(head)
	var arm := [sk.find_bone("upper_arm.L"), sk.find_bone("upper_arm.R")]
	var was := [sk.get_bone_global_pose(arm[0]), sk.get_bone_global_pose(arm[1])]
	var legs := []
	for s: String in [".L", ".R"]:
		for n: String in ["thigh", "shin", "foot"]:
			var b := sk.find_bone(n + s)
			legs.append([b, sk.get_bone_global_pose(b)])
	var flat := Vector3.ONE.lerp(SLIM, k)
	for q: Array in [["hips", 0.0, 0.0], ["spine", LEAN * k, 0.52]]:
		var b := sk.find_bone(q[0])
		var base := Vector3(0, q[2], 0)
		var at := out * sk.get_bone_global_pose(b)
		if cycling:
			base = Vector3(at.origin.x, at.origin.y, 0)
		var t := Transform3D(Basis(Vector3.RIGHT, float(q[1])) * Basis.from_scale(flat), base + Vector3(0, 0, ASTRIDE * k if cycling else 0.0)) * Transform3D(Basis(), -base)
		sk.set_bone_global_pose(b, inv * t * at)
	var fore := Transform3D(Basis(), Vector3(0, 0, 0.0 if cycling else -AHEAD * k))
	for q: Array in legs:
		sk.set_bone_global_pose(q[0], inv * fore * out * (q[1] as Transform3D))
	sk.set_bone_global_pose(head, was_head)
	var trunk := sk.get_bone_global_pose(spine) * sk.get_bone_global_rest(spine).affine_inverse()
	var stand := _stand().affine_inverse()
	for i in 2:
		var a: Transform3D = was[i]
		var to := trunk * sk.get_bone_global_rest(arm[i]).origin
		var move := (to - a.origin) * k
		a.origin += move
		sk.set_bone_global_pose(arm[i], a)
		var h := rig.arms.hands[i] as Node3D
		h.global_position += gx.basis * move
		_joints[i] = stand * (gx * trunk * (sk.get_bone_global_rest(arm[i]).origin * Vector3(0.9, 1.0, 1.0)))
		_hands[i] = stand * h.global_transform

## A garment in three pieces: what goes with the trunk, and either arm (null: it has none). They lie over each other
## a little at the shoulder.
static func pieces(mi: MeshInstance3D) -> Array:
	var mesh := mi.mesh as ArrayMesh
	if mesh == null or mi.skin == null:
		return [mi.mesh, null, null]
	if _cut.has(mesh):
		return _cut[mesh]
	var spine: Array = CharRig._binds(mi.skin, ["spine"])
	if spine.is_empty():
		return [mi.mesh, null, null]
	var kind := PackedByteArray()
	kind.resize(mi.skin.get_bind_count())
	for i in 2:
		for b: int in CharRig._binds(mi.skin, ArmRig.BONES[i]):
			kind[b] = i + 1
	for b: int in CharRig._binds(mi.skin, ["head"]):
		kind[b] = 3
	var out := [ArrayMesh.new(), ArrayMesh.new(), ArrayMesh.new()]
	var of := [[], [], []]
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var n := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var bones: Variant = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var per := w.size() / n
		var body: Variant = bones.duplicate()          # the trunk's: what is left of the shoulders and the collar goes with it
		var part := PackedByteArray()                  # bit 0: belongs to the trunk, 1: to the left arm, 2: to the right one
		part.resize(n)
		for i in n:
			if i & 511 == 0:
				Game.breathe()
			var l := 0.0
			var r := 0.0
			for j in range(i * per, i * per + per):
				var q: int = kind[bones[j]]
				if q > 0:
					body[j] = spine[0]
					if q == 1:
						l += w[j]
					elif q == 2:
						r += w[j]
					else:
						bones[j] = spine[0]
			part[i] = int(l + r <= 0.62) | int(l > 0.30) << 1 | int(r > 0.30) << 2
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for c in 3:
			var bit := 1 << c
			var keep := PackedInt32Array()
			keep.resize(idx.size())
			var m := 0
			for t in range(0, idx.size(), 3):
				if t & 1023 == 0:
					Game.breathe()
				if part[idx[t]] & part[idx[t + 1]] & part[idx[t + 2]] & bit:
					keep[m] = idx[t]
					keep[m + 1] = idx[t + 1]
					keep[m + 2] = idx[t + 2]
					m += 3
			if m == 0:
				continue
			keep.resize(m)
			a[Mesh.ARRAY_INDEX] = keep
			a[Mesh.ARRAY_BONES] = body if c == 0 else bones
			var o := out[c] as ArrayMesh
			o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mesh.surface_get_format(s) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES))
			o.surface_set_material(o.get_surface_count() - 1, mesh.surface_get_material(s))
			(of[c] as Array).append(s)
	for c in 3:
		(out[c] as ArrayMesh).set_meta("of", of[c])
		(out[c] as ArrayMesh).set_meta("arm", c - 1)
		if (of[c] as Array).is_empty():
			out[c] = null
	_cut[mesh] = out
	return out
