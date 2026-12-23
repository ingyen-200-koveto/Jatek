class_name Fur
extends RefCounted
## A coat of hair on a skinned animal (shaders/szor.gdshaderinc): the skin itself, and over it a few more
## copies of it, each showing the hairs a little further out. From far away the layers go and the skin
## carries on alone.

const NEAR := 9.0                  # up to here every hair is drawn...
const FAR := 17.0                  # ...and from here on none

var skin: ShaderMaterial
var over: ShaderMaterial
var layers: Array[MeshInstance3D] = []
var _fade := 1.0

func _init(on: MeshInstance3D, set_up: Dictionary) -> void:
	skin = MeshLib.own_shader_mat("res://shaders/szor.gdshader")
	over = MeshLib.own_shader_mat("res://shaders/szor_reteg.gdshader")
	on.material_override = skin
	for k: String in set_up:
		put(k, set_up[k])
	var n := how_many()
	for i in n:
		var m := MeshInstance3D.new()
		m.mesh = on.mesh
		m.skin = on.skin
		on.get_parent().add_child(m)
		m.skeleton = on.skeleton
		m.material_override = over
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.set_instance_shader_parameter("layer", float(i + 1) / n)
		layers.append(m)

## (the setting for thick grass is the one for thick fur, too)
static func how_many() -> int:
	var g := float(Game.settings.get("grass", 1.0))
	return 12 if g > 0.85 else (8 if g > 0.6 else 5)

func put(key: String, value: Variant) -> void:
	skin.set_shader_parameter(key, value)
	over.set_shader_parameter(key, value)

func seen_from(d: float) -> void:
	var f := clampf((FAR - d) / (FAR - NEAR), 0.0, 1.0)
	if absf(f - _fade) < 0.01 and (f > 0.0) == layers[0].visible:
		return
	_fade = f
	put("fade", f)
	for m in layers:
		m.visible = f > 0.0
