extends Node2D

@onready var _artwork: Sprite2D = $Cenario/Fundo
@onready var _camera: Camera2D = $Camera


func _enter_tree() -> void:
	var entry_path := SceneTransition.entrance_for(scene_file_path)
	if entry_path.is_empty():
		return
	var entry := get_node_or_null(entry_path) as Marker2D
	if entry == null:
		push_warning("Entrada da cena não encontrada: %s" % entry_path)
		return
	$Player.spawn_point = entry


func _ready() -> void:
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()


func _fit_camera() -> void:
	if _artwork.texture == null:
		return
	var artwork := _artwork.get_rect()
	var frame_size := artwork.size * _artwork.global_scale.abs()
	var fit := get_viewport_rect().size / frame_size
	_camera.global_position = _artwork.to_global(artwork.get_center())
	_camera.zoom = Vector2.ONE * minf(fit.x, fit.y)
	_camera.force_update_scroll()
