class_name SnapOutline
extends MeshInstance3D

## The golden ghost of the piece in hand, where it will lie if it is let go of
## now. Only this machine's own player sees it.

const GOLD := Color(0.86, 0.60, 0.22, 0.3)
static var _paint: StandardMaterial3D

func _init() -> void:
	name = "SnapOutline"
	top_level = true
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.albedo_color = GOLD
		_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.cull_mode = BaseMaterial3D.CULL_BACK
	material_override = _paint

## Shows it for `item` at `at`; nothing with null.
func show_at(item: LooseItem, at: Variant) -> void:
	if item == null or not is_instance_valid(item) or at == null or item._mesh == null:
		visible = false
		return
	mesh = item._mesh.mesh
	global_transform = (at as Transform3D) * item._mesh.transform
	visible = true
