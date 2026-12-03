@tool
extends PanelContainer

const GOLD := Color(0.78, 0.57, 0.28)
const INK := Color(0.083, 0.132, 0.143, 0.99)

@export var medallion: bool = false


func _draw() -> void:
	if size.x < 38.0 or size.y < 38.0:
		return
	var w := size.x - 2.0
	var h := size.y - 2.0
	var edge := PackedVector2Array([
		Vector2(21, 2), Vector2(w - 19, 2), Vector2(w - 19, 11),
		Vector2(w - 10, 11), Vector2(w - 10, 20), Vector2(w, 20),
		Vector2(w, h - 18), Vector2(w - 10, h - 18), Vector2(w - 10, h - 9),
		Vector2(w - 19, h - 9), Vector2(w - 19, h), Vector2(21, h),
		Vector2(21, h - 9), Vector2(12, h - 9), Vector2(12, h - 18),
		Vector2(2, h - 18), Vector2(2, 20), Vector2(12, 20),
		Vector2(12, 11), Vector2(21, 11)
	])
	draw_set_transform(Vector2(0, 7))
	draw_colored_polygon(edge, Color(0, 0, 0, 0.38))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(edge, INK)
	edge.append(edge[0])
	draw_polyline(edge, GOLD, 2.8, true)
	if medallion:
		_draw_medallion(Vector2(size.x * 0.5, 42.0))


func _draw_medallion(center: Vector2) -> void:
	for y in range(4, 23, 4):
		draw_circle(Vector2(center.x, y), 1.3, GOLD)
	var hexagon := PackedVector2Array()
	for corner in range(7):
		var angle := -PI / 2.0 + TAU * corner / 6.0
		hexagon.append(center + Vector2.from_angle(angle) * 19.0)
	draw_polyline(hexagon, GOLD, 2.5, true)
	for petal in range(6):
		var angle := -PI / 2.0 + TAU * petal / 6.0
		draw_set_transform(center, angle)
		draw_colored_polygon(PackedVector2Array([
			Vector2(3, 0), Vector2(8, -2.8), Vector2(13, 0), Vector2(8, 2.8)
		]), GOLD)
	draw_set_transform(Vector2.ZERO)
	draw_circle(center, 2, GOLD)
