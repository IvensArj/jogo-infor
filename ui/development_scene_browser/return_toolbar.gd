extends CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	$Return.pressed.connect(_return_to_menu)


func _return_to_menu() -> void:
	if SaveManager.is_loading():
		return
	var tree := get_tree()
	DialogueManager.end_dialogue()
	DialogueManager.end_inspection()
	tree.paused = false
	var session := SystemsTestSession.current(tree)
	if session != null:
		session.finish()
	tree.change_scene_to_file("res://ui/main_menu/main_menu.tscn")
