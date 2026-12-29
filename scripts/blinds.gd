class_name Blinds
extends RefCounted
## What cannot be seen is not drawn. The engine leaves out by itself what lies outside the picture; what
## stands behind a house it only leaves out if it is told where the walls are. These are the walls: plain
## flat pieces in the middle of the real ones, a hand under the roofs, never seen themselves.
## And small things are not drawn from so far away that they would be a pixel or two.

var quads := PackedVector3Array()

## A wall from one point to another (x, z), from y0 up to y1.
func wall(a: Vector2, b: Vector2, y0: float, y1: float) -> Blinds:
	return four(Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y))

## A wall with windows one can look out of: [where it begins, where it ends, its sill, its head], measured
## along the wall, in the order in which they come.
func pierced(a: Vector2, b: Vector2, y0: float, y1: float, holes: Array) -> Blinds:
	var along := (b - a).normalized()
	var at := a
	for h: Array in holes:
		var from := a + along * float(h[0])
		var to := a + along * float(h[1])
		wall(at, from, y0, y1).wall(from, to, y0, h[2]).wall(from, to, h[3], y1)
		at = to
	return wall(at, b, y0, y1)

## A wall of logs that have come apart a little, along x: [from, to] of every stretch without a crack to look through.
func logs(y0: float, y1: float, runs: Array) -> Blinds:
	for r: Array in runs:
		wall(Vector2(r[0], 0), Vector2(r[1], 0), y0, y1)
	return self

func four(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> Blinds:
	quads.append_array(PackedVector3Array([a, b, c, d]))
	return self

## A roof whose ridge runs along x: two slopes from the eaves (z = -deep and deep, at height low) up to the
## ridge (at height high), and the gables under them down to `foot`, at x = g0 and g1.
func roof(x0: float, x1: float, deep: float, low: float, high: float, g0 := INF, g1 := INF, foot := 0.0, wide := 0.0) -> Blinds:
	for s: float in [-1.0, 1.0]:
		four(Vector3(x0, low, s * deep), Vector3(x1, low, s * deep), Vector3(x1, high, 0), Vector3(x0, high, 0))
	for g: float in [g0, g1]:
		if g != INF:
			gable(g, deep, low, high, foot, wide)
	return self

## One gable of it, from `foot` up.
func gable(g: float, deep: float, low: float, high: float, foot: float, wide: float) -> Blinds:
	var at := low + (high - low) * (1.0 - wide / deep)       # where the wall meets the slope
	four(Vector3(g, foot, -wide), Vector3(g, foot, wide), Vector3(g, at, wide), Vector3(g, at, -wide))
	return four(Vector3(g, at, -wide), Vector3(g, at, wide), Vector3(g, high, 0), Vector3(g, high, 0))

## The sides of a block without a top or bottom.
func block(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> Blinds:
	wall(Vector2(x0, z0), Vector2(x1, z0), y0, y1)
	wall(Vector2(x1, z0), Vector2(x1, z1), y0, y1)
	wall(Vector2(x1, z1), Vector2(x0, z1), y0, y1)
	return wall(Vector2(x0, z1), Vector2(x0, z0), y0, y1)

func put(parent: Node, xf := Transform3D()) -> OccluderInstance3D:
	var idx := PackedInt32Array()
	for i in range(0, quads.size(), 4):
		idx.append_array(PackedInt32Array([i, i + 1, i + 2, i, i + 2, i + 3]))
	var o := ArrayOccluder3D.new()
	o.set_arrays(quads, idx)
	var n := OccluderInstance3D.new()
	n.occluder = o
	n.transform = xf
	n.add_to_group("blinds")
	parent.add_child(n)
	return n

## How many times its own size away a thing is still drawn: it is about five pixels then on a full HD picture.
const FAR_K := 140.0

## Gives everything under `root` that has no limit yet one that suits its size. Glowing bulbs and
## lit panes are left alone, they are seen from afar in the dark.
static func limits(root: Node, k := 1.0) -> int:
	var n := 0
	var view := FAR_K * k
	var todo: Array = [root]
	while todo.size():
		var x: Node = todo.pop_back()
		todo.append_array(x.get_children())
		if x is OmniLight3D or x is SpotLight3D:
			_lamp(x as Light3D)
			continue
		if not (x is MeshInstance3D or x is Label3D) or Konnyu.is_shade(x):
			continue
		var g := x as GeometryInstance3D
		if g.visibility_range_end > 0.0 or g.has_meta("far"):
			continue
		var s := (g.global_transform.basis * g.get_aabb().size).length()
		var far := maxf(8.0, s * view)
		if s <= 0.0 or far > 260.0 or _shines(g):
			continue
		Konnyu.end_at(g, far)
		n += 1
	return n

## A lamp that has no limit yet: the wider it shines, the further it is seen; its shadows only from close by.
static func _lamp(l: Light3D) -> void:
	if l.distance_fade_enabled:
		return
	var reach := (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
	l.distance_fade_enabled = true
	l.distance_fade_begin = 16.0 + reach * 6.0
	l.distance_fade_length = 8.0
	l.distance_fade_shadow = 16.0

static func _shines(g: GeometryInstance3D) -> bool:
	var m := g.material_override
	if m == null and g is MeshInstance3D:
		m = (g as MeshInstance3D).get_active_material(0)
	if m is StandardMaterial3D:
		return (m as StandardMaterial3D).emission_enabled or (m as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
	if not m is ShaderMaterial or (m as ShaderMaterial).shader == null:
		return false
	var s := (m as ShaderMaterial).shader.resource_path.get_file().get_basename()
	return s in ["ablak", "izzosor", "tavfeny", "parazs", "lang", "tv", "vilagito", "halo", "csigafeny", "villogo"] or (s == "festett" and (m as ShaderMaterial).get_shader_parameter("glow") != null)
