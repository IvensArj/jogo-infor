extends Node

var checks: int = 0
var failures: int = 0
var phase: Node2D
var actor: CharacterBody2D
var camera: ModularCamera2D

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("CAMERA TEST: " + label)

func frames(count: int = 3) -> void:
	for frame in range(count):
		await get_tree().physics_frame
		await get_tree().process_frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene = null
	run.call_deferred()

func zone(rect: Rect2, priority: int = 0) -> CameraZone2D:
	var shot := CameraShot2D.new()
	phase.add_child(shot)
	var area := CameraZone2D.new()
	area.activation_rect = rect
	area.view_bounds = rect
	area.priority = priority
	area.shot = shot
	phase.add_child(area)
	return area

func sequence(seconds: float = 2.0) -> CameraSequence2D:
	var result := preload("res://gameplay/camera/camera_sequence_2d.tscn").instantiate() as CameraSequence2D
	phase.add_child(result)
	result.animation_player().get_animation(&"cutscene").length = seconds
	return result

func run() -> void:
	var original_world := GameState.export_data()
	phase = Node2D.new()
	get_tree().root.add_child(phase)
	get_tree().current_scene = phase
	actor = preload("res://gameplay/player/player.tscn").instantiate()
	actor.position = Vector2(300, 300)
	phase.add_child(actor)
	actor.set_physics_process(false)
	camera = preload("res://gameplay/camera/camera.tscn").instantiate()
	camera.phase_root = phase
	phase.add_child(camera)
	camera.set_physics_process(false)
	check(camera.target == actor, "alvo descoberto apenas na fase")
	check(not camera.position_smoothing_enabled and not camera.drag_horizontal_enabled, "apenas um responsável pela suavização")
	for preset in ["platform", "corridor", "vertical", "fixed"]:
		check(load("res://gameplay/camera/profiles/%s.tres" % preset) is CameraProfile2D, "preset carregável: " + preset)
	var first := zone(Rect2(0, 0, 1000, 1000))
	var second := zone(Rect2(500, 0, 1000, 1000))
	camera.snap_to_target()
	check(camera.active_zone == first, "nascimento dentro da zona")
	actor.position.x = 700
	camera._physics_process(1.0 / 60)
	check(camera.active_zone == first, "empate mantém a zona atual")
	second.priority = 1
	camera._physics_process(1.0 / 60)
	check(camera.active_zone == second, "maior prioridade vence")
	actor.position.x = 1510
	camera._physics_process(1.0 / 60)
	check(camera.active_zone == second, "margem evita alternância na borda")
	actor.position.x = 1530
	camera._physics_process(1.0 / 60)
	check(camera.active_zone == null, "sair da margem volta ao padrão")
	actor.position = Vector2(700, 300)
	camera.snap_to_target()
	check(camera.active_zone == second and not camera._transition.running(), "teleporte reavalia zona sem arrasto")
	var viewport := Vector2(800, 600)
	check(ModularCamera2D.clamp_center(Vector2.ZERO, Rect2(0, 0, 2000, 1000), viewport, Vector2.ONE) == Vector2(400, 300), "limites usam meia viewport")
	check(ModularCamera2D.clamp_center(Vector2.ZERO, Rect2(0, 0, 2000, 1000), viewport, Vector2(2, 2)) == Vector2(200, 150), "zoom altera limites")
	check(ModularCamera2D.clamp_center(Vector2(999, 999), Rect2(0, 0, 200, 100), viewport, Vector2.ONE) == Vector2(100, 50), "sala pequena centraliza sem zoom automático")
	check(ModularCamera2D.clamp_center(Vector2.ZERO, Rect2(0, 0, 3000, 1200), Vector2(2400, 1080), Vector2.ONE) == Vector2(1200, 540), "ultrawide respeita limites")

	var outsider := Node2D.new()
	get_tree().root.add_child(outsider)
	var foreign_shot := CameraShot2D.new()
	outsider.add_child(foreign_shot)
	check(camera.request_shot(foreign_shot, actor) == 0, "solicitação de outra fase recusada")
	var requester := Node.new()
	phase.add_child(requester)
	var shot := CameraShot2D.new()
	shot.mode = CameraShot2D.Mode.FIXED
	shot.position = Vector2(1100, 600)
	phase.add_child(shot)
	var root_handle := camera.request_shot(shot, phase)
	check(root_handle > 0, "script da raiz da fase pode solicitar enquadramento")
	camera.release_shot(root_handle)
	var handle := camera.request_shot(shot, requester)
	check(handle > 0, "solicitação devolve identificador")
	camera._physics_process(0.1)
	check(camera.active_shot == shot, "solicitação vence zona")
	var displayed := camera.global_position
	camera.release_shot(handle)
	camera._physics_process(0.0)
	check(camera.global_position.is_equal_approx(displayed), "interrupção parte da posição exibida")
	handle = camera.request_shot(shot, requester)
	var second_handle := camera.request_shot(shot, requester)
	requester.free()
	check(not camera._requests.has(second_handle), "saída libera múltiplos handles do proprietário")
	camera._physics_process(0.1)
	check(not camera._requests.has(handle), "saída do proprietário libera solicitação")
	outsider.free()

	var profile := CameraProfile2D.new()
	var follower := PlatformCameraFollow.new()
	actor.position = Vector2(700, 300)
	follower.reset(actor)
	actor.position.y -= 70
	var position := follower.desired(actor, profile, Vector2(700, 260), 1.0 / 60)
	check(is_equal_approx(position.y, 260), "salto curto mantém altura de câmera")
	actor.position.y -= 150
	position = follower.desired(actor, profile, position, 1.0 / 60)
	check(position.y < 260, "salto alto ultrapassa janela vertical")
	actor.velocity.x = 800
	for frame in range(60):
		follower.desired(actor, profile, position, 1.0 / 60)
	check(absf(follower.look_ahead) <= profile.look_ahead_limit, "dash não excede antecipação máxima")
	var previous := follower.look_ahead
	actor.velocity.x = -800
	follower.desired(actor, profile, position, 1.0 / 60)
	check(follower.look_ahead > -profile.look_ahead_limit and follower.look_ahead < previous, "inversão de antecipação é gradual")
	actor.velocity = Vector2.ZERO
	actor.position = Vector2(700, 300)
	camera.snap_to_target()

	actor.position = Vector2(5000, 300)
	camera.snap_to_target()
	actor.velocity.x = 260
	for frame in range(120):
		actor.position.x += 260.0 / 60.0
		camera._physics_process(1.0 / 60)
	check(camera.global_position.x > actor.global_position.x, "antecipação efetiva supera atraso do amortecimento ao caminhar")
	actor.position = Vector2(700, 300)
	actor.velocity = Vector2.ZERO
	camera.snap_to_target()

	var tour := sequence()
	var locks := actor.get_node("ControlLocks") as GameplayControlLocks
	var other_owner := Node.new()
	phase.add_child(other_owner)
	var other_lock := locks.acquire(other_owner)
	check(camera.play_sequence(tour), "sequência inicia")
	check(GameplayContext.controls_blocked(actor), "cutscene bloqueia comandos")
	check(not camera.play_sequence(sequence()), "segunda sequência é recusada")
	await frames()
	actor.velocity = Vector2.ZERO
	Input.action_press("move_right")
	Input.action_press("jump")
	actor._physics_process(1.0 / 60)
	Input.action_release("move_right")
	Input.action_release("jump")
	check(is_zero_approx(actor.velocity.x) and actor.velocity.y > 0.0, "bloqueio impede comandos mantendo gravidade")
	check(is_zero_approx(actor.jump_buffer_timer), "bloqueio limpa salto pendente")
	var touch_mode := InputDeviceManager.touch_test_mode
	InputDeviceManager.set_touch_test_mode(true)
	InputDeviceManager.refresh_touch_controls()
	check(not InputDeviceManager.touch_controls.buttons_root.visible, "HUD touch é ocultado durante bloqueio")
	InputDeviceManager.set_touch_test_mode(touch_mode)
	check(not SaveManager.save_game(), "save durante cutscene é recusado antes de IO")
	var results: Array[bool] = []
	tour.finished.connect(func(completed: bool): results.append(completed))
	camera.cancel_sequence()
	check(results == [false] and camera.active_sequence == null, "cancelamento distinto de conclusão")
	check(locks.is_blocked(), "cancelar cutscene preserva bloqueio de outra fonte")
	locks.release(other_lock)
	check(not locks.is_blocked(), "último proprietário libera comandos")

	check(camera.play_sequence(tour), "sequência pode ser repetida")
	var data := DialogueData.new()
	var line := DialogueLine.new()
	line.text = "Teste de diálogo cinematográfico"
	data.lines.append(line)
	tour.dialogue = data
	tour.wait_for_dialogue()
	check(DialogueManager.is_active and not tour.animation_player().is_playing(), "diálogo pausa a linha do tempo")
	DialogueManager.end_dialogue()
	check(tour.animation_player().is_playing(), "fim do diálogo retoma sequência")
	get_tree().paused = true
	var time := tour.animation_player().current_animation_position
	await frames(5)
	check(is_equal_approx(time, tour.animation_player().current_animation_position), "pausa congela animação")
	get_tree().paused = false
	tour.finish(true)
	check(results == [false, true] and not locks.is_blocked(), "conclusão libera seu bloqueio")
	await frames()
	check(camera.play_sequence(tour), "sequência após diálogo pode iniciar")
	actor.restore_safe_position()
	check(camera.active_sequence == null and not locks.is_blocked(), "respawn cancela sequência e libera controle")
	check(not camera._transition.running(), "respawn reenquadra imediatamente")
	check(camera.play_sequence(tour), "reinício para teste de remoção")
	camera._physics_process(0.1)
	tour.free()
	camera._physics_process(0.1)
	check(camera.active_sequence == null and not locks.is_blocked(), "destruir sequência limpa câmera e bloqueios")

	var path_tour := sequence()
	var path := Path2D.new()
	path.curve = Curve2D.new()
	path.curve.add_point(Vector2(10, 20))
	path.curve.add_point(Vector2(210, 120))
	path_tour.add_child(path)
	path_tour.path = path
	check(camera.play_sequence(path_tour), "sequência com caminho inicia")
	path_tour.travel_path(1.0)
	path_tour.path_progress = 1.0
	check(path_tour.camera_position().is_equal_approx(path.to_global(Vector2(210, 120))), "caminho amostra coordenadas globais")
	camera.cancel_sequence()
	path_tour.block_player = false
	check(camera.play_sequence(path_tour) and not locks.is_blocked(), "sequência sem bloqueio mantém controles")
	camera.cancel_sequence()
	# Uma zona trocada durante sequência livre não deve reiniciar seu blend.
	path_tour.block_player = false
	check(camera.play_sequence(path_tour), "sequência livre para cruzar zonas")
	camera._physics_process(0.1)
	camera._physics_process(0.4)
	actor.position = Vector2(100, 300)
	camera._physics_process(0.1)
	check(not camera._transition.running(), "zona não disputa enquadramento cinematográfico")
	camera.cancel_sequence()
	actor.position = Vector2(700, 300)
	var natural := sequence(0.05)
	check(camera.play_sequence(natural), "sequência curta inicia")
	await frames(12)
	check(camera.active_sequence == null, "AnimationPlayer conclui automaticamente")
	var dying := sequence()
	check(camera.play_sequence(dying), "sequência para remoção do alvo")
	actor.free()
	camera._physics_process(1.0 / 60)
	check(camera.active_sequence == null and not dying._running, "alvo removido cancela sequência")
	phase.free()
	get_tree().current_scene = null
	await frames()

	# Integração com carga e rollback mantendo a fase anterior viva.
	var manager := preload("res://tests/failing_manager.gd").new()
	add_child(manager)
	check(manager.new_game("res://scenes/levels/camera_demo.tscn"), "carga do laboratório aceita")
	await frames(8)
	var loaded := get_tree().current_scene
	var loaded_camera := loaded.get_node("Camera") as ModularCamera2D
	check(loaded_camera.target == loaded.get_node("Player") and loaded_camera.active_zone == loaded.get_node("FixedZone"), "carga seleciona alvo e cômodo da candidata")
	check(loaded_camera.play_sequence(loaded.get_node("Tour")), "sequência antes do rollback inicia")
	manager.fail_root_deferred = true
	check(manager.new_game("res://scenes/levels/camera_demo.tscn"), "carga que falhará aceita")
	await frames(8)
	check(get_tree().current_scene == loaded and loaded_camera.is_inside_tree(), "rollback restaura instância anterior")
	check(loaded_camera.active_sequence == null and not GameplayContext.controls_blocked(loaded.get_node("Player")), "rollback restaura acompanhamento sem bloqueios")
	check(loaded_camera.target == loaded.get_node("Player"), "rollback não adota alvo da candidata")
	loaded.free()
	get_tree().current_scene = null
	manager.free()
	GameState.import_data(original_world)
	print("Camera tests: %d verificações, %d falhas." % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
