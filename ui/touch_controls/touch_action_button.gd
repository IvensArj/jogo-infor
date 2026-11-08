@tool
class_name TouchActionButton
extends Node2D

## Somente o roteador recebe eventos. O visual não mantém uma segunda captura.
signal pressed
signal released
signal contacts_cleared(button: TouchActionButton)

## Âncora usada para adaptar a posição editada à área segura de outras telas.
@export var screen_anchor: Vector2 = Vector2(1, 1)
@export var action: StringName
@export var caption: String = ""
@export var base_diameter: float = 80.0
@export_range(0.0, 24.0, 1.0) var touch_padding: float = 8.0
var available: bool = true
var input_action: StringName:
	get:
		return action
var finger_index: int:
	get:
		return _contacts.keys()[0].y if not _contacts.is_empty() else -1
var finger_device: int:
	get:
		return _contacts.keys()[0].x if not _contacts.is_empty() else 0
var _contacts: Dictionary = {}
var _source: TouchActionSource


func _ready() -> void:
	if not Engine.is_editor_hint():
		_source = TouchActionSource.new()
	visibility_changed.connect(_on_visibility_changed)
	queue_redraw()


func begin_touch(contact: Vector2i) -> void:
	if Engine.is_editor_hint() or not available or not is_visible_in_tree() or _contacts.has(contact):
		return
	var first := _contacts.is_empty()
	_contacts[contact] = true
	_source.set_strength(action, 1.0)
	if first:
		pressed.emit()
	queue_redraw()


func end_touch(contact: Vector2i) -> void:
	if not _contacts.erase(contact):
		return
	if _contacts.is_empty():
		_source.release_all()
		released.emit()
	queue_redraw()


func is_pressed() -> bool:
	return not _contacts.is_empty()


func has_touch(contact: Vector2i) -> bool:
	return _contacts.has(contact)


func release_touch() -> void:
	if Engine.is_editor_hint() or _source == null:
		return
	var was_pressed := is_pressed()
	_contacts.clear()
	_source.release_all()
	contacts_cleared.emit(self)
	if was_pressed:
		released.emit()
	queue_redraw()


func set_available(value: bool) -> void:
	if available == value and visible == value:
		return
	available = value
	if not value:
		release_touch()
	visible = value
	queue_redraw()


func contains_point(point: Vector2) -> bool:
	if Engine.is_editor_hint() or not available or not is_visible_in_tree():
		return false
	var local := get_global_transform_with_canvas().affine_inverse() * point
	return local.length() <= base_diameter * 0.5 + touch_padding


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		release_touch()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_PAUSED]:
		release_touch()


func _exit_tree() -> void:
	release_touch()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()


func _draw() -> void:
	var radius := base_diameter * 0.5
	var fill := Color(0.08, 0.13, 0.20, 0.75)
	if is_pressed():
		fill = Color(0.25, 0.65, 0.90, 0.95)
	if not available:
		fill.a = 0.25
	draw_circle(Vector2.ZERO, radius, fill)
	draw_arc(Vector2.ZERO, radius - 2.0, 0.0, TAU, 48, Color(0.85, 0.95, 1.0, 0.8), 2.0, true)
	var font := ThemeDB.fallback_font
	var font_size := 17
	var text_size := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	draw_string(font, Vector2(-text_size.x * 0.5, font_size * 0.32), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
