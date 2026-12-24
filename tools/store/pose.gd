extends SkeletonModifier3D
## Posing a picker for a still or a film shot, on top of the animation: `turn` bends bones (radians, in
## the picker's own axes: x nods forward, y turns to its left, z leans to its left), `hand` puts a hand
## somewhere. Two of these per picker: one before the arms' own modifier (the body), one after (the hands).

const FROM_WRIST := Vector3(0.012, -0.018, -0.088)     # where a thing sits between the fingers

var rig: CharRig
var turn := {}                  # bone -> Vector3
var gone: Array = []            # bones that are not to be seen (with everything that hangs on them)
var hand := [null, null]        # {"grab": Vector3 world, "fingers": Vector3, "back": Vector3, "pose": String, "pole": Vector3}

static func on(r: CharRig) -> Array:
	var sc: GDScript = load("res://tools/store/pose.gd")
	var a = sc.new()
	var b = sc.new()
	a.rig = r
	b.rig = r
	r.skeleton.add_child(a)
	r.skeleton.move_child(a, r.arms.get_index())
	r.skeleton.add_child(b)
	return [a, b]

func _process_modification_with_delta(_dt: float) -> void:
	var sk := get_skeleton()
	if sk == null or rig == null:
		return
	var to := (sk.global_basis.inverse() * rig.global_basis).orthonormalized()
	for b: String in turn:
		var i := sk.find_bone(b)
		if i < 0:
			continue
		var e: Vector3 = turn[b]
		var g := sk.get_bone_global_pose(i)
		g.basis = to * Basis.from_euler(Vector3(-e.x, e.y, e.z)) * to.inverse() * g.basis
		sk.set_bone_global_pose(i, g)
	var gx := sk.global_transform.orthonormalized()
	for i in 2:
		var h = hand[i]
		if h == null:
			continue
		(rig.arms.hands[i] as FpHand).pose(String(h.get("pose", "rest")))
		var t := ArmRig._facing(h.fingers, h.back, Vector3.ZERO)
		t.origin = (h.grab as Vector3) - t.basis * FROM_WRIST
		rig.arms._place(sk, gx, i, t, 1.0, h.get("pole", rig.global_basis * Vector3([-1.0, 1.0][i], -0.8, 0.3)))
	for b: String in gone:
		var i := sk.find_bone(b)
		if i >= 0:
			var g := sk.get_bone_global_pose(i)
			g.basis = g.basis.scaled(Vector3.ONE * 0.001)
			sk.set_bone_global_pose(i, g)
