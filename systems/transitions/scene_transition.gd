extends CanvasLayer

@export_range(0.05, 2.0, 0.05) var fade_duration: float = 0.35

@onready var curtain: ColorRect = $Curtain

var _destination: String
var _entrance: NodePath


func _ready() -> void:
	curtain.hide()
	set_process_input(false)


func is_active() -> bool:
	return not _destination.is_empty()


func entrance_for(scene_path: String) -> NodePath:
	return _entrance if scene_path == _destination else NodePath()


func travel_to(scene_path: String, entrance: NodePath = NodePath()) -> bool:
	var tree := get_tree()
	if is_active() or tree.paused or SaveManager.is_loading() or DialogueManager.blocks_interaction():
		return false
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path, "PackedScene"):
		return false
	_destination = scene_path
	_entrance = entrance
	tree.paused = true
	InputDeviceManager.refresh_touch_controls()
	set_process_input(true)
	curtain.show()
	_travel(tree.current_scene)
	return true


func _travel(origin: Node) -> void:
	var tree := get_tree()
	await _fade(1.0).finished
	if tree.current_scene == origin:
		var result := tree.change_scene_to_file(_destination)
		if result == OK:
			await tree.scene_changed
		else:
			push_error("Não foi possível abrir %s (%s)." % [_destination, error_string(result)])
	await _fade(0.0).finished
	curtain.hide()
	_destination = ""
	_entrance = NodePath()
	set_process_input(false)
	tree.paused = false
	InputDeviceManager.refresh_touch_controls()


func _fade(opacity: float) -> Tween:
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(curtain, "color:a", opacity, fade_duration).set_trans(Tween.TRANS_SINE)
	return tween


func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
