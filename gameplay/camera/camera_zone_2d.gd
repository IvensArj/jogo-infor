@tool
class_name CameraZone2D
extends Node2D

## Retângulos locais, sem rotação/escala. A ativação independe da colisão física.
@export var activation_rect: Rect2 = Rect2(-400, -300, 800, 600):
	set(value):
		activation_rect = value
		queue_redraw()
@export var view_bounds: Rect2 = Rect2(-400, -300, 800, 600):
	set(value):
		view_bounds = value
		queue_redraw()
@export var shot: CameraShot2D
@export var priority: int = 0
@export var enabled: bool = true
@export_range(0.0, 128.0) var exit_margin: float = 16.0

func _enter_tree() -> void:
	add_to_group("camera_zones")

func contains(point: Vector2, retained: bool = false) -> bool:
	return enabled and is_instance_valid(shot) and activation_rect.grow(exit_margin if retained else 0.0).has_point(to_local(point))

func world_bounds() -> Rect2:
	return Rect2(global_position + view_bounds.position, view_bounds.size)

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(activation_rect, Color(0.2, 0.8, 1, 0.12))
		draw_rect(view_bounds, Color(0.2, 1, 0.6), false, 2.0)

func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = []
	if shot == null:
		warnings.append("Arraste um CameraShot2D para Shot.")
	if view_bounds.size.x <= 0 or view_bounds.size.y <= 0:
		warnings.append("View Bounds precisa ter tamanho positivo.")
	if not is_zero_approx(global_rotation) or not global_scale.is_equal_approx(Vector2.ONE):
		warnings.append("Zonas usam retângulos alinhados: mantenha rotação zero e escala 1, inclusive nos pais.")
	return warnings
