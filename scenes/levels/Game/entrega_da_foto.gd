extends Interactable

@export var persistent_id: String


func uses_persistence() -> bool:
	return true


func get_persistent_id() -> String:
	return persistent_id


func apply_persistent_state() -> void:
	has_interacted = GameState.get_flag(persistent_id)
	invalidate_requirements()


func _complete_interaction(_actor: Node2D) -> bool:
	GameState.set_flag(persistent_id, true)
	return true


func get_interaction_text() -> String:
	if not GameState.get_flag(persistent_id):
		return action_text
	if GameState.is_event_complete(ZahraEpilogue.COMPLETED_EVENT):
		return "Rever o final"
	return "Ver o final"
