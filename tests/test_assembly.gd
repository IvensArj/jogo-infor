extends Node

var checks := 0
var failures := 0
const OBJECT = preload("res://gameplay/objects/assembly/assembly_object.tscn")


func check(result: bool, message: String) -> void:
	checks += 1
	if not result:
		failures += 1
		push_error(message)


func make_object(kind: AssemblyObject.Kind, id: String) -> AssemblyObject:
	var object: AssemblyObject = OBJECT.instantiate()
	object.kind = kind
	object.object_id = id
	add_child(object)
	return object


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var original := GameState.export_data()
	GameState.reset_progress()
	var actor := Node2D.new()
	add_child(actor)
	var key := make_object(AssemblyObject.Kind.PICKUP, "assembly/key")
	var door := make_object(AssemblyObject.Kind.DOOR, "assembly/door")
	door.required_key = key
	check(not door.interact(actor), "porta bloqueia sem chave")
	check(door.get_prompt_text(actor) == door.locked_message, "mensagem da chave")
	check(key.interact(actor), "coleta por interação")
	check(key.active and not key.get_node("Visual").visible, "coleta oculta visual")
	check(not key.interact(actor), "coleta não repete")
	check(door.interact(actor) and door.active, "referência da chave libera porta")
	check(GameState.has_item(key.object_id), "porta conserva chave")
	await get_tree().process_frame
	check(door.get_node("Solid/CollisionShape2D").disabled, "porta aberta libera colisão")
	var lever := make_object(AssemblyObject.Kind.LEVER, "assembly/lever")
	var controlled := make_object(AssemblyObject.Kind.DOOR, "assembly/controlled")
	controlled.controlling_lever = lever
	lever.lever_mode = AssemblyObject.LeverMode.TOGGLE
	check(not controlled.can_select(actor), "porta controlada não pede interação")
	check(lever.interact(actor) and controlled.active, "alavanca abre porta")
	check(lever.get_interaction_text() == "Desligar", "legenda acompanha estado")
	check(lever.interact(actor) and not controlled.active, "alavanca fecha porta")
	await get_tree().process_frame
	check(not controlled.get_node("Solid/CollisionShape2D").disabled, "fechar restaura colisão")
	lever.lever_mode = AssemblyObject.LeverMode.ONCE
	check(lever.interact(actor) and not lever.interact(actor), "modo só liga")
	var snapshot := GameState.export_data()
	GameState.reset_progress()
	check(not key.active and not door.active and not lever.active and not controlled.active, "reset sincroniza todos")
	GameState.import_data(snapshot)
	check(key.active and door.active and lever.active and controlled.active, "restauração sincroniza todos")
	var restored := make_object(AssemblyObject.Kind.PICKUP, key.object_id)
	check(restored.active, "nova instância restaura coleta")
	var touch := make_object(AssemblyObject.Kind.PICKUP, "assembly/touch")
	touch.collect_on_touch = true
	check(not touch.can_select(actor), "coleta por contato não exibe prompt")
	actor.add_to_group("Player")
	touch._on_body_entered(actor)
	check(touch.active, "contato usa mesma interação")
	var invalid := make_object(AssemblyObject.Kind.PICKUP, "")
	check(not invalid.interact(actor), "ID ausente bloqueia")
	var npc := make_object(AssemblyObject.Kind.NPC, "")
	check(not npc.interact(actor), "NPC sem falas bloqueia")
	npc.dialogue = DialogueData.new()
	var line := DialogueLine.new()
	line.text = "Olá!"
	npc.dialogue.lines.append(line)
	check(npc.interact(actor) and DialogueManager.get_dialogue_source() == npc, "NPC abre diálogo com origem")
	check(not lever.interact(actor), "diálogo bloqueia outras interações")
	npc.enabled = false
	await get_tree().process_frame
	await get_tree().process_frame
	check(not DialogueManager.is_active, "desativar NPC encerra conversa")
	# Exercita as referências serializadas e o Interactor real da cena montada.
	GameState.reset_progress()
	var demo := load("res://scenes/levels/assembly_demo.tscn").instantiate() as Node2D
	demo.position = Vector2(3000, 0)
	add_child(demo)
	var player := demo.get_node("Player") as CharacterBody2D
	player.set_physics_process(false)
	player.global_position = demo.get_node("Key").global_position
	for frame in range(3):
		await get_tree().physics_frame
		await get_tree().process_frame
	var interactor := player.get_node("Interactor") as Interactor
	interactor.try_interact()
	check(GameState.has_item("assembly_demo/key"), "Interactor real coleta chave da demo")
	player.global_position = demo.get_node("KeyDoor").global_position
	for frame in range(3):
		await get_tree().physics_frame
		await get_tree().process_frame
	interactor.try_interact()
	check(demo.get_node("KeyDoor").active, "referência serializada da chave abre porta")
	var demo_lever := demo.get_node("ToggleLever") as AssemblyObject
	check(demo_lever.interact(player) and demo.get_node("ControlledDoor").active, "referência serializada da alavanca controla porta")
	demo.free()
	GameState.import_data(original)
	print("Assembly tests: %d verificações, %d falhas." % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
