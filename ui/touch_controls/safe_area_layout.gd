class_name SafeAreaLayout
extends RefCounted


static func viewport_rect(viewport: Viewport) -> Rect2:
	var full := viewport.get_visible_rect()
	if not OS.has_feature("mobile"):
		return full
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return full
	var window_position := Vector2(DisplayServer.window_get_position())
	var inverse := viewport.get_screen_transform().affine_inverse()
	var begin := inverse * (Vector2(safe.position) - window_position)
	var end := inverse * (Vector2(safe.end) - window_position)
	var result := full.intersection(Rect2(begin, end - begin))
	return result if result.has_area() else full


static func fit_control(control: Control, margin: Vector2 = Vector2(24, 20), maximum_size: Vector2 = Vector2.ZERO) -> void:
	var area := viewport_rect(control.get_viewport()).grow_individual(-margin.x, -margin.y, -margin.x, -margin.y)
	if maximum_size.x > 0.0 and maximum_size.y > 0.0:
		var fitted := area.size.min(maximum_size)
		area = Rect2(area.get_center() - fitted * 0.5, fitted)
	var full := control.get_viewport().get_visible_rect()
	control.offset_left = area.position.x
	control.offset_top = area.position.y
	control.offset_right = area.end.x - full.end.x
	control.offset_bottom = area.end.y - full.end.y


static func scale_centered(control: Control, available: Vector2) -> void:
	var viewport := control.get_viewport()
	if viewport == null:
		return
	var factor := 1.0
	if viewport.get_visible_rect().size.aspect() < 1.25:
		var pixel_scale := maxf(0.1, viewport.get_screen_transform().get_scale().abs().x)
		var fit := available / control.size.max(Vector2.ONE)
		factor = minf(clampf(1.0 / pixel_scale, 1.0, 2.5), minf(fit.x, fit.y))
	control.pivot_offset = control.size * 0.5
	control.scale = Vector2.ONE * factor
