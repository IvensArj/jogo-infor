@tool
extends Node


func _enter_tree() -> void:
	if not Engine.is_editor_hint() and has_node("LevelPreview"):
		get_node("LevelPreview").free()


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var session := SystemsTestSession.begin(get_tree())
	if session != null and not session.restart_progress():
		session.finish()
		push_error("Não foi possível abrir o laboratório de sistemas.")
