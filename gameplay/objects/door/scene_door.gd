class_name SceneDoor
extends Interactable

@export_file("*.tscn") var destination_scene: String
## Caminho até um Marker2D relativo à raiz da cena de destino.
@export var destination_entrance: NodePath


func can_interact(actor: Node2D) -> bool:
	return not SceneTransition.is_active() and not destination_scene.is_empty() and super.can_interact(actor)


func _complete_interaction(_actor: Node2D) -> bool:
	return SceneTransition.travel_to(destination_scene, destination_entrance)
