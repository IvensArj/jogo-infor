@tool
extends Button

const GOLD := Color(0.91, 0.70, 0.36)
@export var angled: bool = false


func _ready() -> void:
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func _draw() -> void:
	if disabled or Engine.is_editor_hint() or not (has_focus() or is_hovered()):
		return
	var extent := size - Vector2(1, 1)
	var color := GOLD if has_focus() else Color(GOLD, 0.50)
	var middle := size.y * 0.5
	var left := 24.0
	if angled:
		draw_polyline(PackedVector2Array([
			Vector2(16, 1), Vector2(extent.x - 16, 1), Vector2(extent.x, middle),
			Vector2(extent.x - 16, extent.y), Vector2(16, extent.y),
			Vector2(1, middle), Vector2(16, 1)
		]), color, 1.6, true)
		left = 29.0
	else:
		draw_rect(Rect2(Vector2(1, 1), extent - Vector2.ONE), color, false, 1.6, true)
	if has_focus():
		draw_set_transform(Vector2(left, middle), PI * 0.25)
		draw_rect(Rect2(-4.5, -4.5, 9.0, 9.0), GOLD)
		draw_set_transform(Vector2.ZERO)
