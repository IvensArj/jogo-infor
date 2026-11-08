extends Node

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("DEMO FIXES: " + label)

func frames(count: int = 4) -> void:
	for frame in range(count):
		await get_tree().physics_frame
		await get_tree().process_frame

func _ready() -> void:
	get_tree().current_scene = null
	run.call_deferred()

func run() -> void:
	var original := GameState.export_data()
	var fixture := Node2D.new()
	add_child(fixture)
	var actor = load("res://gameplay/player/player.tscn").instantiate()
	actor.position = Vector2.ZERO
	fixture.add_child(actor)
	actor.set_physics_process(false)
	var shape: CollisionShape2D = actor.get_node("CollisionShape2D")
	var feet: float = shape.position.y + shape.shape.size.y / 2
	actor._set_crouching(true)
	check(is_equal_approx(feet, shape.position.y + shape.shape.size.y / 2), "agachar preserva os pés")
	check(shape.scale == Vector2.ONE, "escala incorporada ao tamanho físico")
	var roof := StaticBody2D.new()
	roof.position = Vector2(0, -29)
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(100, 4)
	collision.shape = rectangle
	roof.add_child(collision)
	fixture.add_child(roof)
	await frames()
	check(not actor._can_stand(), "teto bloqueia levantar")
	actor._update_crouch(true)
	check(actor.is_crouching, "soltar botão sob teto mantém postura")
	roof.free()
	await frames()
	actor._update_crouch(true)
	check(not actor.is_crouching, "levanta ao liberar o espaço")
	actor.position = Vector2(5000, 5000)
	actor.is_dashing = true
	actor.velocity = Vector2(700, 700)
	actor._physics_process(1.0 / 60)
	check(actor.global_position == actor.safe_spawn, "sair dos limites recupera entrada")
	check(actor.velocity == Vector2.ZERO and not actor.is_dashing, "retorno limpa movimento")
	var first = load("res://gameplay/objects/door/flag_door.tscn").instantiate()
	var second = load("res://gameplay/objects/door/flag_door.tscn").instantiate()
	first.persistent_id = "demo_fixes/door_a"
	second.persistent_id = "demo_fixes/door_b"
	fixture.add_child(first)
	fixture.add_child(second)
	check(first.interact(actor), "porta genérica abre sem efeitos duplicados")
	check(first.activated and not second.activated, "IDs diferentes têm estado independente")
	check(not first.interact(actor), "porta aberta não repete interação")
	fixture.free()
	await frames()
	get_tree().change_scene_to_file(SystemsTestSession.ENTRY)
	await frames(12)
	var lab := get_tree().current_scene
	actor = lab.get_node("Player")
	actor.set_physics_process(false)
	actor.global_position = Vector2(5000, 5000)
	GameState.collect_item("demo_fixes/reward")
	check(SaveManager.save_game(), "save isolado aceita progresso")
	var data := SaveManager.read_save()
	check(Vector2(data.player.position.x, data.player.position.y) == actor.safe_spawn, "save grava entrada, não queda")
	# Simula também coordenadas legadas inseguras, sem mudar a versão do JSON.
	data.player.position = {"x": 5000.0, "y": 5000.0}
	check(SaveManager._write_validated(SaveManager.save_path, data), "prepara save legado")
	var positions: Array[Vector2] = []
	var on_load := func(): positions.append(get_tree().current_scene.get_node("Player").global_position)
	SaveManager.game_loaded.connect(on_load)
	check(SaveManager.continue_game(), "aceita carga legada")
	await frames(8)
	SaveManager.game_loaded.disconnect(on_load)
	lab = get_tree().current_scene
	actor = lab.get_node("Player")
	actor.set_physics_process(false)
	check(not positions.is_empty() and positions[0] == actor.safe_spawn, "carga legada usa entrada segura")
	check(GameState.has_item("demo_fixes/reward"), "retorno conserva progresso")
	actor.global_position = Vector2(2400, 420)
	await frames()
	check(DialogueManager.is_active, "gatilho real inicia conversa automática")
	lab._exit_test()
	await frames()
	check(not DialogueManager.is_active and not DialogueManager.inspection_active, "saída encerra interfaces")
	get_tree().current_scene._on_new_game()
	await frames()
	check(not DialogueManager.blocks_interaction(), "nova partida não herda bloqueio")
	GameState.import_data(original)
	print("Demo fixes: %d verificações, %d falhas." % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
