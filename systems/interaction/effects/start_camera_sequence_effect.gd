class_name StartCameraSequenceEffect
extends InteractionEffect

## Caminho relativo ao objeto que contém o efeito, não ao Resource.
@export var sequence_path: NodePath

func is_valid() -> bool:
	return not sequence_path.is_empty()

func validate_context(actor: Node2D, source: Node2D) -> bool:
	if not is_valid() or not GameplayContext.is_live(source) or not GameplayContext.is_live(actor):
		return false
	var camera := GameplayContext.camera_for(actor) as ModularCamera2D
	var sequence := source.get_node_or_null(sequence_path) as CameraSequence2D
	return camera != null and sequence != null and not is_instance_valid(camera.active_sequence) and not SaveManager.is_loading() and not source.get_tree().paused and not DialogueManager.blocks_interaction() and sequence.can_start(camera)

func execute(actor: Node2D, source: Node2D) -> bool:
	if not validate_context(actor, source):
		return false
	return GameplayContext.camera_for(actor).play_sequence(source.get_node(sequence_path))
