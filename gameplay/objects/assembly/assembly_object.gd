@tool
class_name AssemblyObject
extends Interactable

## Componente de montagem: referências entre objetos, sem repetir IDs em efeitos.
enum Kind { PICKUP, DOOR, LEVER, NPC }
enum LeverMode { ONCE, TOGGLE }

@export_group("Montagem")
@export_enum("Coletável", "Porta", "Alavanca", "NPC") var kind: int = Kind.PICKUP:
	set(value):
		kind = value
		notify_property_list_changed()
		update_configuration_warnings()
@export var object_id: String = "":
	set(value):
		object_id = value
		update_configuration_warnings()
@export var collect_on_touch: bool = false

@export_group("Porta")
@export var required_key: AssemblyObject
@export var controlling_lever: AssemblyObject
@export_multiline var locked_message: String = "Encontre a chave primeiro."

@export_group("Alavanca")
@export_enum("Só liga", "Liga e desliga") var lever_mode: int = LeverMode.ONCE

@export_group("Conversa")
@export var dialogue: DialogueData
@export_range(1, 500, 1) var conversation_distance: float = 110.0

@export_group("Sons do objeto")
@export var pickup_sound: AudioCue
@export var open_sound: AudioCue
@export var close_sound: AudioCue
@export var activation_sound: AudioCue
@export var deactivation_sound: AudioCue

var active: bool = false
var _actor: WeakRef


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if kind != Kind.NPC and object_id.is_empty():
		warnings.append("Preencha Object ID com um identificador exclusivo, por exemplo fase_01/chave.")
	return warnings


func _validate_property(property: Dictionary) -> void:
	# O Inspector mostra somente os campos necessários ao tipo escolhido.
	var hidden := ["one_shot"]
	if kind == Kind.NPC:
		hidden.append("object_id")
	if kind != Kind.PICKUP:
		hidden.append("collect_on_touch")
	if kind != Kind.DOOR:
		hidden.append_array(["required_key", "controlling_lever", "locked_message"])
	if kind != Kind.LEVER:
		hidden.append("lever_mode")
	if kind != Kind.NPC:
		hidden.append_array(["dialogue", "conversation_distance"])
	if kind != Kind.PICKUP:
		hidden.append("pickup_sound")
	if kind != Kind.DOOR:
		hidden.append_array(["open_sound", "close_sound"])
	if kind != Kind.LEVER:
		hidden.append_array(["activation_sound", "deactivation_sound"])
	if property.name in hidden:
		property.usage = property.usage & ~PROPERTY_USAGE_EDITOR


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	super._ready()
	body_entered.connect(_on_body_entered)
	GameState.progress_changed.connect(apply_persistent_state)
	GameState.flag_changed.connect(_on_audio_flag_changed)
	apply_persistent_state()


func _on_audio_interacted(actor: Node2D) -> void:
	super._on_audio_interacted(actor)
	if kind == Kind.PICKUP:
		play_audio(pickup_sound)


func _on_audio_flag_changed(flag_id: String, value: bool) -> void:
	if not is_live(self):
		return
	if kind == Kind.DOOR:
		var expected := controlling_lever.object_id if is_instance_valid(controlling_lever) else object_id
		if flag_id == expected:
			play_audio(open_sound if value else close_sound)
	elif kind == Kind.LEVER and flag_id == object_id:
		play_audio(activation_sound if value else deactivation_sound)


func uses_persistence() -> bool:
	return kind != Kind.NPC


func get_persistent_id() -> String:
	return object_id


func _configuration_error() -> String:
	if uses_persistence() and not GameState.is_valid_id(object_id):
		return "Preencha um ID exclusivo para este objeto."
	if kind == Kind.DOOR:
		if required_key != null and controlling_lever != null:
			return "Escolha chave ou alavanca para controlar a porta."
		if required_key != null and (required_key.kind != Kind.PICKUP or not GameState.is_valid_id(required_key.object_id)):
			return "A chave precisa ser um coletável com ID válido."
		if controlling_lever != null and (controlling_lever.kind != Kind.LEVER or not GameState.is_valid_id(controlling_lever.object_id)):
			return "O controle precisa ser uma alavanca com ID válido."
	if kind == Kind.NPC:
		if dialogue == null or dialogue.lines.is_empty():
			return "Preencha o diálogo do NPC."
		for line in dialogue.lines:
			if line == null:
				return "O diálogo contém uma fala vazia."
	return ""


func get_block_reason(actor: Node2D) -> String:
	var error := _configuration_error()
	if not error.is_empty():
		return error
	if kind == Kind.DOOR and required_key != null and not GameState.has_item(required_key.object_id):
		return locked_message if not locked_message.is_empty() else "Encontre a chave primeiro."
	return super.get_block_reason(actor)


func is_available(actor: Node2D) -> bool:
	if not super.is_available(actor):
		return false
	match kind:
		Kind.PICKUP, Kind.DOOR:
			return not active
		Kind.LEVER:
			return lever_mode == LeverMode.TOGGLE or not active
	return true


func can_select(actor: Node2D) -> bool:
	if (kind == Kind.PICKUP and collect_on_touch) or (kind == Kind.DOOR and controlling_lever != null):
		return false
	return super.can_select(actor)


func can_interact(actor: Node2D) -> bool:
	if not super.can_interact(actor):
		return false
	if DialogueManager.blocks_interaction() or get_tree().paused:
		return false
	if kind == Kind.DOOR and controlling_lever != null:
		return false
	if kind == Kind.NPC and global_position.distance_to(actor.global_position) > conversation_distance:
		return false
	return true


func _complete_interaction(actor: Node2D) -> bool:
	match kind:
		Kind.PICKUP:
			GameState.collect_item(object_id)
		Kind.DOOR:
			GameState.set_flag(object_id, true)
		Kind.LEVER:
			GameState.set_flag(object_id, not active if lever_mode == LeverMode.TOGGLE else true)
		Kind.NPC:
			_actor = weakref(actor)
			return DialogueManager.start_dialogue(dialogue, self)
	return true


func apply_persistent_state() -> void:
	if not is_live(self):
		return
	match kind:
		Kind.PICKUP:
			active = GameState.has_item(object_id)
		Kind.DOOR:
			active = GameState.get_flag(controlling_lever.object_id) if is_instance_valid(controlling_lever) else GameState.get_flag(object_id)
		Kind.LEVER:
			active = GameState.get_flag(object_id)
		Kind.NPC:
			active = false
	# A disponibilidade é definida pelo tipo; toggle nunca deve virar one-shot.
	has_interacted = false
	var visual := get_node_or_null("Visual") as CanvasItem
	if visual != null:
		visual.visible = not active if kind in [Kind.PICKUP, Kind.DOOR] else true
		if kind == Kind.LEVER:
			visual.modulate = Color(0.3, 1.0, 0.5) if active else Color.WHITE
	var solid := get_node_or_null("Solid/CollisionShape2D") as CollisionShape2D
	if solid != null:
		solid.set_deferred("disabled", kind != Kind.DOOR or active)
	invalidate_requirements()


func get_interaction_text() -> String:
	if action_text != "Interagir":
		return action_text
	match kind:
		Kind.PICKUP: return "Pegar"
		Kind.DOOR: return "Abrir porta"
		Kind.LEVER: return "Desligar" if active else "Ligar"
		Kind.NPC: return "Conversar"
	return action_text


func is_dialogue_source_valid() -> bool:
	var actor := _actor.get_ref() as Node2D if _actor != null else null
	return is_live(actor) and enabled and global_position.distance_to(actor.global_position) <= conversation_distance + 8.0


func _on_body_entered(body: Node2D) -> void:
	if kind == Kind.PICKUP and collect_on_touch and body.is_in_group("Player"):
		interact(body)
