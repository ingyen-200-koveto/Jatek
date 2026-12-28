class_name Konnyu
extends Resource
## A model file made ready for the game by tools/konnyu.sh: its parts with simpler versions for a
## distance, and for each part a plain shape that throws the shadow in its stead ("shade").

const DIR := "res://assets/konnyu/"

@export var meshes := {}            # part -> ArrayMesh; each surface is named after its material
@export var shades := {}            # part -> ArrayMesh, points only
@export var source := ""            # md5 of the model file it was made from

static var _mat: StandardMaterial3D

## The light version of a model file, or null if there is none (then the model file itself does, but not in
## an exported game: assets/props stays out of that).
static func of(glb: String) -> Konnyu:
	var p := DIR + glb.get_file().get_basename() + ".res"
	if not ResourceLoader.exists(p):
		if OS.is_debug_build() and glb.begins_with("res://assets/props/"):
			printerr("[konnyu] %s has no light version, the exported game would not have it: run tools/konnyu.sh %s" % [glb, glb.get_file().get_basename()])
		return null
	var k := load(p) as Konnyu
	if k and OS.is_debug_build() and FileAccess.file_exists(glb) and FileAccess.get_md5(glb) != k.source:
		printerr("[konnyu] %s is older than its model: run tools/konnyu.sh %s" % [p, glb.get_file().get_basename()])
	return k

## Hangs a shade under a mesh and stops the mesh itself from throwing a shadow.
static func shadow_by(mi: GeometryInstance3D, shade: Mesh) -> void:
	if shade == null:
		return
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var c := MeshInstance3D.new()
	c.name = "arnyek"
	c.mesh = shade
	c.material_override = _mat
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(c)

static func is_shade(n: Node) -> bool:
	return n.name == &"arnyek"

## How far away it is still drawn, and its shadow with it.
static func end_at(mi: GeometryInstance3D, far: float, margin := 0.0) -> void:
	mi.visibility_range_end = far
	mi.visibility_range_end_margin = margin
	var c := mi.get_node_or_null("arnyek") as GeometryInstance3D
	if c:
		c.visibility_range_end = far
		c.visibility_range_end_margin = margin

## No shadow at all from this one.
static func no_shadow(mi: GeometryInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := mi.get_node_or_null("arnyek")
	if c:
		mi.remove_child(c)
		c.free()
