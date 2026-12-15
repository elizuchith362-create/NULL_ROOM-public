extends RefCounted

const LIDS: = preload("res://wake_eyelids.gdshader")

static func pose(point: Vector3, facing: Vector3, roll_deg: = 0.0) -> Transform3D:
	var axes: = Basis.looking_at(facing.normalized(), Vector3.UP)
	axes = axes * Basis(Vector3.FORWARD, deg_to_rad(roll_deg))
	return Transform3D(axes, point)

static func make_lids(world: Node) -> ShaderMaterial:
	var layer: = CanvasLayer.new()
	layer.name = "WakeLids"
	layer.layer = 210
	world.add_child(layer)
	var mask: = ColorRect.new()
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material: = ShaderMaterial.new()
	material.shader = LIDS
	mask.material = material
	layer.add_child(mask)
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return material
