extends Node

var checks: int = 0
var failures: int = 0
var hud: CanvasLayer
var player: CharacterBody2D
var interactor: Interactor
var target: Interactable
var interaction_count: int = 0
var action_count: int = 0
var dialogue_ui: CanvasLayer
var crouch_presses: int = 0
var crouch_releases: int = 0
var press_counts: Dictionary = {}

class ReleaseConsumer extends Node:
	func _input(event: InputEvent) -> void:
		if event is InputEventScreenTouch and not event.pressed:
			get_viewport().set_input_as_handled()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("TOUCH: " + message)


func _input(event: InputEvent) -> void:
	if event is InputEventAction and event.pressed:
		press_counts[event.action] = int(press_counts.get(event.action, 0)) + 1
	if event is InputEventAction and event.is_action_pressed("interact"):
		action_count += 1
	if event is InputEventAction and event.action == &"crouch":
		if event.pressed:
			crouch_presses += 1
		else:
			crouch_releases += 1


func touch(action: StringName, finger: int, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.pressed = pressed
	var button: TouchActionButton = hud.buttons[action]
	event.position = button.get_global_transform_with_canvas() * Vector2.ZERO
	get_viewport().push_input(event, true)
	# Drenagem de teste após retornar da árvore; nunca dentro dos callbacks.
	Input.flush_buffered_events()


func settle(frames: int = 2) -> void:
	for frame in range(frames):
		await get_tree().process_frame


func tap_control(control: Control) -> void:
	var motion := InputEventMouseMotion.new()
	motion.device = InputEvent.DEVICE_ID_EMULATION
	motion.position = control.get_global_rect().get_center()
	get_viewport().push_input(motion, true)
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 31
		event.position = get_viewport().get_screen_transform() * control.get_global_rect().get_center()
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _run() -> void:
	await settle()
	hud = InputDeviceManager.touch_controls
	check(hud != null and not hud.buttons_root.visible, "desktop começa sem HUD")
	player = preload("res://gameplay/player/player.tscn").instantiate()
	add_child(player)
	player.set_physics_process(false)
	interactor = player.get_node("Interactor")
	interactor.set_physics_process(false)
	target = Interactable.new()
	add_child(target)
	target.interacted.connect(func(_actor: Node2D): interaction_count += 1)
	interactor.nearby_interactables.assign([target])
	interactor._update_target()
	InputDeviceManager.set_touch_test_mode(true)
	await settle()
	check(hud.buttons_root.visible, "modo de teste mostra HUD em gameplay")
	check(hud.buttons[&"interact"].visible, "alvo habilita interação contextual")
	_test_shared_visual_source()
	_test_release_ownership_regressions()
	_test_buffered_multitouch()
	_test_overlapping_controls()
	_test_duplicate_and_emulated_contacts()
	await _test_direction_buttons()
	await _test_multiple_contacts_per_button()
	await _test_unflushed_pairs()
	await _test_release_permutations()
	var event_count_before := action_count
	var interactions_before := interaction_count
	touch(&"interact", 2, true)
	touch(&"interact", 2, false)
	check(interaction_count == interactions_before + 1 and action_count == event_count_before + 1, "um toque produz uma única ação e interação pela árvore")
	touch(&"move_right", 0, true)
	touch(&"jump", 1, true)
	check(Input.get_axis("move_left", "move_right") == 1.0 and Input.is_action_pressed("jump"), "dois dedos mantêm direção e pulo")
	player._update_jump_buffer(0.0)
	check(player.jump_buffer_timer > 0.0, "toque alimenta jump buffer original")
	player.floor_jump_available = true
	player.coyote_timer = player.coyote_time
	check(player._try_jump(false) and player.velocity.y < 0.0, "pulo touch usa coyote time original")
	var jump_velocity: float = player.velocity.y
	touch(&"jump", 1, false)
	player._apply_jump_cut()
	check(is_equal_approx(player.velocity.y, jump_velocity * player.jump_cut), "soltar toque mantém altura variável")
	check(Input.is_action_pressed("move_right") and not Input.is_action_pressed("jump"), "soltar um dedo preserva o outro")
	touch(&"dash", 3, true)
	player._try_start_dash(Input.get_axis("move_left", "move_right"))
	check(player.is_dashing, "direção e dash multitouch usam habilidade original")
	touch(&"dash", 3, false)
	player._finish_dash()
	touch(&"move_right", 0, false)
	check(not Input.is_action_pressed("move_right"), "soltar direção limpa ação")
	touch(&"crouch", 4, true)
	player._update_crouch(true)
	check(player.is_crouching, "agachamento touch usa colisão existente")
	touch(&"crouch", 4, false)
	player._update_crouch(true)
	check(not player.is_crouching, "soltar agachamento permite levantar")
	await settle()
	touch(&"jump", 1, true)
	touch(&"jump", 1, false)
	player._update_jump_buffer(0.0)
	check(player.jump_buffer_timer > 0.0 and not Input.is_action_pressed("jump"), "toque rápido preserva buffer após soltar")

	# Ocultar, foco e pausa devem limpar todos os contatos virtuais.
	for reason in ["hide", "focus", "pause"]:
		touch(&"move_left", 0, true)
		if reason == "hide":
			hud.hide()
		elif reason == "focus":
			hud._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		else:
			get_tree().paused = true
			hud.refresh_context()
		Input.flush_buffered_events()
		check(not Input.is_action_pressed("move_left") and hud.buttons[&"move_left"].finger_index == -1, "limpeza após " + reason)
		touch(&"move_left", 0, false)
		get_tree().paused = false
		hud.show()
		hud._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
		await settle()

	await _test_modals()
	await _test_layout_and_lifecycle()
	await _test_shared_physical_action()
	await _test_devices()
	# Substituir Player/cena não cria HUD adicional nem preserva comandos.
	touch(&"move_right", 0, true)
	player.free()
	await settle()
	check(not Input.is_action_pressed("move_right") and not hud.buttons_root.visible, "remoção do Player limpa HUD e entrada")
	InputDeviceManager._create_touch_controls()
	check(InputDeviceManager.touch_controls == hud and InputDeviceManager.get_child_count() == 1, "HUD único por sessão")
	await _test_scene_transitions()
	await _test_hud_teardown()
	InputDeviceManager.set_touch_test_mode(false)
	print("Touch tests: %d verificações, %d falhas." % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)


func _test_release_ownership_regressions() -> void:
	touch(&"jump", 101, true)
	hud.buttons[&"jump"].set_available(false)
	hud.buttons[&"jump"].set_available(true)
	touch(&"jump", 102, true)
	touch(&"jump", 101, false)
	check(Input.is_action_pressed("jump"), "release de captura desabilitada não cancela novo dedo do botão")
	touch(&"jump", 102, false)
	touch(&"jump", 101, true)
	touch(&"jump", 102, true)
	touch(&"jump", 101, false)
	check(Input.is_action_pressed("jump"), "dois dedos no mesmo botão: primeiro release preserva o segundo")
	touch(&"jump", 102, false)
	var consumer := ReleaseConsumer.new()
	add_child(consumer)
	queue_touch(&"jump", 101, true)
	queue_touch(&"dash", 102, true)
	Input.flush_buffered_events()
	queue_touch(&"jump", 101, false)
	queue_touch(&"dash", 102, false)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("jump") and not Input.is_action_pressed("dash"), "release físico libera fontes mesmo quando outra UI consome _input")
	consumer.free()
	hud.release_all()
	Input.flush_buffered_events()


func queue_touch(action: StringName, finger: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.pressed = down
	var point: Vector2 = hud.buttons[action].get_global_transform_with_canvas() * Vector2.ZERO
	event.position = get_viewport().get_screen_transform() * point
	Input.parse_input_event(event)


func _test_buffered_multitouch() -> void:
	var actions: Array[StringName] = [&"move_right", &"jump", &"dash"]
	for order in [[0, 1, 2], [2, 1, 0], [1, 0, 2]]:
		for index in range(3):
			queue_touch(actions[index], index + 40, true)
		for index: int in order:
			queue_touch(actions[index], index + 40, false)
		Input.flush_buffered_events()
		check(not Input.is_action_pressed("move_right") and not Input.is_action_pressed("jump") and not Input.is_action_pressed("dash"), "lote multitoque termina neutro na ordem " + str(order))
		check(hud.buttons[&"move_right"].finger_index == -1 and not hud.buttons[&"jump"].is_pressed() and not hud.buttons[&"dash"].is_pressed(), "componentes do lote também ficam neutros " + str(order))
		hud.release_all()


func _test_unflushed_pairs() -> void:
	# Fila real da engine, sem flush manual entre eventos ou antes de consultar.
	var actions: Array[StringName] = [&"move_left", &"move_right", &"jump", &"dash", &"crouch", &"interact", &"grab"]
	var accumulated := Input.is_using_accumulated_input()
	for mode in [true, false]:
		Input.set_use_accumulated_input(mode)
		for first in range(actions.size()):
			for second in range(first + 1, actions.size()):
				for reverse in [false, true]:
					var a: StringName = actions[first]
					var b: StringName = actions[second]
					queue_touch(a, 120, true)
					queue_touch(b, 121, true)
					await settle()
					check(Input.is_action_pressed(a) and Input.is_action_pressed(b), "par sustentado entre frames: " + str([a, b, mode]))
					queue_touch(b if reverse else a, 121 if reverse else 120, false)
					await settle()
					check(Input.is_action_pressed(a) == reverse and Input.is_action_pressed(b) != reverse, "release independente sem flush: " + str([a, b, reverse, mode]))
					queue_touch(a if reverse else b, 120 if reverse else 121, false)
					await settle()
					check(not Input.is_action_pressed(a) and not Input.is_action_pressed(b), "par encerra neutro sem flush: " + str([a, b, reverse, mode]))
	Input.set_use_accumulated_input(accumulated)
	_assert_neutral("todos os pares em ambas as ordens e modos da fila")


func _test_overlapping_controls() -> void:
	var jump: TouchActionButton = hud.buttons[&"jump"]
	var crouch: TouchActionButton = hud.buttons[&"crouch"]
	var original := crouch.position
	crouch.position = jump.position
	touch(&"jump", 50, true)
	check(not (Input.is_action_pressed("jump") and Input.is_action_pressed("crouch")), "um contato sobre shapes sobrepostas tem um único dono")
	touch(&"jump", 50, false)
	check(not Input.is_action_pressed("jump") and not Input.is_action_pressed("crouch"), "release do contato sobreposto não deixa fonte órfã")
	hud.release_all()
	crouch.position = original
	var jump_original := jump.position
	touch(&"crouch", 51, true)
	jump.position = crouch.position
	touch(&"jump", 52, true)
	touch(&"jump", 52, false)
	check(Input.is_action_pressed("crouch") and not Input.is_action_pressed("jump"), "sobreposição não solta componente que pertence a outro dedo")
	touch(&"crouch", 51, false)
	jump.position = jump_original


func _test_duplicate_and_emulated_contacts() -> void:
	var before: int = press_counts.get(&"jump", 0)
	touch(&"jump", 90, true)
	touch(&"jump", 90, true)
	check(Input.is_action_pressed("jump") and int(press_counts.get(&"jump", 0)) == before + 1, "press duplicado do mesmo contato não repete pulo")
	touch(&"jump", 90, false)
	for release_emulated_first in [true, false]:
		touch(&"move_right", 90, true)
		var emulated := InputEventScreenTouch.new()
		emulated.index = 90
		emulated.device = InputEvent.DEVICE_ID_EMULATION
		emulated.pressed = true
		emulated.position = hud.buttons[&"jump"].position
		get_viewport().push_input(emulated, true)
		Input.flush_buffered_events()
		check(Input.is_action_pressed("move_right") and Input.is_action_pressed("jump"), "índices iguais de touchscreen e mouse emulado têm origens distintas")
		var foreign_drag := InputEventScreenDrag.new()
		foreign_drag.index = 90
		foreign_drag.device = InputEvent.DEVICE_ID_EMULATION
		foreign_drag.position = hud.buttons[&"jump"].position
		get_viewport().push_input(foreign_drag, true)
		Input.flush_buffered_events()
		check(Input.get_axis("move_left", "move_right") == 1.0, "arraste emulado não altera direção física de mesmo índice")
		emulated = emulated.duplicate()
		emulated.pressed = false
		if release_emulated_first:
			get_viewport().push_input(emulated, true)
			Input.flush_buffered_events()
		else:
			touch(&"move_right", 90, false)
		check(Input.is_action_pressed("move_right") == release_emulated_first and Input.is_action_pressed("jump") != release_emulated_first, "liberar uma origem não solta a outra origem de índice igual")
		if release_emulated_first:
			touch(&"move_right", 90, false)
		else:
			get_viewport().push_input(emulated, true)
			Input.flush_buffered_events()
	_assert_neutral("origens e press duplicado")


func drag_contact(finger: int, point: Vector2, device: int = 0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.device = device
	event.position = point
	get_viewport().push_input(event, true)
	Input.flush_buffered_events()


func _test_direction_buttons() -> void:
	touch(&"move_left", 10, true)
	check(Input.get_axis("move_left", "move_right") == -1.0, "botão esquerdo usa eixo original")
	drag_contact(10, hud.buttons[&"move_right"].position)
	check(Input.get_axis("move_left", "move_right") == 1.0 and not Input.is_action_pressed("move_left"), "deslizar entre direções transfere somente este dedo")
	touch(&"jump", 11, true)
	drag_contact(10, Vector2(-1000, -1000))
	check(Input.get_axis("move_left", "move_right") == 0.0 and Input.is_action_pressed("jump"), "sair da área direcional neutraliza movimento e preserva outro dedo")
	drag_contact(10, hud.buttons[&"move_left"].position)
	check(Input.is_action_pressed("move_left"), "dedo direcional pode voltar à área enquanto ainda está na tela")
	drag_contact(10, hud.buttons[&"dash"].position)
	check(not Input.is_action_pressed("move_left") and not Input.is_action_pressed("dash"), "arraste direcional nunca dispara habilidades")
	touch(&"move_left", 10, false)
	drag_contact(10, hud.buttons[&"move_right"].position)
	check(not Input.is_action_pressed("move_right"), "arraste após soltar não reativa direção")
	touch(&"jump", 11, false)
	touch(&"move_left", 10, true)
	touch(&"move_right", 11, true)
	check(Input.get_axis("move_left", "move_right") == 0.0, "direções opostas simultâneas se neutralizam")
	touch(&"move_left", 10, false)
	check(Input.get_axis("move_left", "move_right") == 1.0, "soltar esquerda preserva direita de outro dedo")
	touch(&"crouch", 12, true)
	player._update_crouch(true)
	player.velocity = Vector2.ZERO
	player._apply_horizontal_movement(1.0, Input.get_axis("move_left", "move_right"), true, false)
	check(player.is_crouching and is_equal_approx(player.velocity.x, player.max_speed * player.crouch_speed_multiplier), "direção mais Agachar preserva colisão e velocidade original")
	touch(&"crouch", 12, false)
	player._update_crouch(true)
	touch(&"move_right", 11, false)
	for action: StringName in [&"jump", &"dash", &"crouch", &"interact", &"grab"]:
		touch(action, 10, true)
		drag_contact(10, Vector2(-1000, -1000))
		check(not Input.is_action_pressed(action), "arrastar para fora cancela apenas " + str(action))
		drag_contact(10, hud.buttons[action].position)
		check(not Input.is_action_pressed(action), "voltar não repete ação discreta " + str(action))
		touch(action, 10, false)
	var canceled := InputEventScreenTouch.new()
	canceled.index = 23
	canceled.pressed = true
	canceled.canceled = true
	canceled.position = hud.buttons[&"jump"].position
	get_viewport().push_input(canceled, true)
	check(not Input.is_action_pressed("jump"), "cancelamento não capturado não cria pulo")
	_assert_neutral("direcionais e arrastes")
	player.velocity = Vector2.ZERO
	await settle()


func _assert_neutral(label: String) -> void:
	Input.flush_buffered_events()
	for action in [&"move_left", &"move_right", &"jump", &"dash", &"crouch", &"interact", &"grab", &"pause"]:
		check(not Input.is_action_pressed(action), label + ": " + str(action) + " neutro")
	for button: TouchActionButton in hud.buttons.values():
		check(button.finger_index == -1 and not button.is_pressed(), label + ": botão " + str(button.input_action) + " neutro")


func _test_multiple_contacts_per_button() -> void:
	for first in [10, 11]:
		for action: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"crouch", &"interact", &"grab"]:
			var before: int = press_counts.get(action, 0)
			touch(action, 10, true)
			touch(action, 11, true)
			await settle()
			touch(action, first, false)
			check(Input.is_action_pressed(action) and not Input.is_action_just_released(action), "primeiro release de dois contatos mantém " + str(action))
			check(int(press_counts.get(action, 0)) == before + 1, "dois contatos produzem um único press de " + str(action))
			touch(action, 21 - first, false)
			check(not Input.is_action_pressed(action), "último contato libera " + str(action))
	_assert_neutral("dois contatos por botão nas duas ordens")
	await settle()


func _test_release_permutations() -> void:
	var actions: Array[StringName] = [&"move_right", &"jump", &"dash"]
	for order in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]:
		for index in range(3):
			touch(actions[index], 70 + index, true)
		var held := [true, true, true]
		for index: int in order:
			touch(actions[index], 70 + index, false)
			held[index] = false
			for other in range(3):
				check(Input.is_action_pressed(actions[other]) == held[other], "release " + str(order) + " preserva estado de " + str(actions[other]))
		_assert_neutral("fim da ordem " + str(order))
	for iteration in range(20):
		queue_touch(&"jump", 70, true)
		queue_touch(&"dash", 71, true)
		queue_touch(&"jump", 70, false)
		queue_touch(&"dash", 71, false)
	Input.flush_buffered_events()
	_assert_neutral("20 pares rápidos no mesmo lote")
	touch(&"jump", 70, true)
	touch(&"dash", 71, true)
	var canceled := InputEventScreenTouch.new()
	canceled.index = 70
	canceled.canceled = true
	canceled.position = Vector2(-1000, -1000)
	get_viewport().push_input(canceled, true)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("jump") and Input.is_action_pressed("dash"), "cancelar pulo fora da área preserva dash do outro dedo")
	touch(&"dash", 71, false)
	for action in [&"jump", &"dash", &"crouch", &"interact", &"grab"]:
		touch(action, 70, true)
		hud.hide()
		_assert_neutral("ocultar HUD segurando " + str(action))
		hud.show()
		touch(action, 70, false)
		check(not Input.is_action_pressed(action), "reabrir não restaura " + str(action))
	touch(&"jump", 70, true)
	hud.buttons[&"jump"].set_available(false)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("jump"), "desabilitar botão libera sua fonte")
	hud.buttons[&"jump"].set_available(true)
	touch(&"jump", 70, false)
	_assert_neutral("cancelamento e disponibilidade")
	await settle()


func _test_modals() -> void:
	dialogue_ui = preload("res://ui/dialogue/dialogue_ui.tscn").instantiate()
	add_child(dialogue_ui)
	var data := DialogueData.new()
	var line := DialogueLine.new()
	line.text = "Teste de diálogo touch."
	data.lines.append(line)
	touch(&"move_left", 0, true)
	touch(&"jump", 1, true)
	check(DialogueManager.start_dialogue(data), "diálogo abre")
	Input.flush_buffered_events()
	check(not hud.buttons_root.visible and not Input.is_action_pressed("move_left"), "diálogo oculta gameplay e solta movimento imediatamente")
	_assert_neutral("diálogo com dois dedos")
	touch(&"jump", 1, false)
	await settle()
	check(dialogue_ui.advance_button.visible, "diálogo oferece botão de toque")
	tap_control(dialogue_ui.advance_button)
	check(not dialogue_ui.is_typing and DialogueManager.is_active, "toque completa digitação")
	tap_control(dialogue_ui.advance_button)
	check(not DialogueManager.is_active and DialogueManager.blocks_interaction(), "toque final bloqueia interação no mesmo frame")
	await settle()
	var cancelled_drag := InputEventScreenDrag.new()
	cancelled_drag.index = 0
	cancelled_drag.position = hud.buttons[&"move_left"].position
	get_viewport().push_input(cancelled_drag, true)
	check(not Input.is_action_pressed("move_left"), "dedo mantido durante diálogo não reativa movimento ao retornar")
	touch(&"move_left", 0, false)
	var inspection: InspectionUI = preload("res://ui/inspection/inspection_ui.tscn").instantiate()
	add_child(inspection)
	var content := InspectionData.new()
	content.title = "Teste"
	content.body = "Texto longo\n".repeat(200)
	check(inspection.open_content(content, target), "inspeção abre")
	check(not hud.buttons_root.visible and inspection.close_button.visible, "inspeção oferece fechamento e esconde gameplay")
	await settle()
	tap_control(inspection.close_button)
	check(not DialogueManager.inspection_active and DialogueManager.blocks_interaction(), "fechar inspeção bloqueia mesma entrada")
	await settle()
	var pause: CanvasLayer = preload("res://ui/pause_menu/pause_menu.tscn").instantiate()
	add_child(pause)
	touch(&"move_left", 0, true)
	touch(&"jump", 1, true)
	touch(&"crouch", 2, true)
	touch(&"pause", 5, true)
	check(get_tree().paused and pause.is_open and not hud.buttons_root.visible, "ação touch abre pausa existente")
	check(not Input.is_action_pressed("move_left") and not Input.is_action_pressed("pause"), "pausa solta todos os comandos")
	_assert_neutral("pausa com quatro contatos")
	touch(&"move_left", 0, false)
	touch(&"jump", 1, false)
	touch(&"crouch", 2, false)
	touch(&"pause", 5, false)
	await settle(4)
	tap_control(pause.resume_button)
	check(not get_tree().paused, "botão de UI retoma por toque")
	await settle()
	check(hud.buttons_root.visible, "HUD retorna após pausa")
	queue_touch(&"move_right", 0, true)
	queue_touch(&"jump", 1, true)
	queue_touch(&"pause", 5, true)
	queue_touch(&"pause", 5, false)
	queue_touch(&"jump", 1, false)
	queue_touch(&"move_right", 0, false)
	Input.flush_buffered_events()
	check(pause.is_open and get_tree().paused, "pause em lote abre uma vez sem fechar instantaneamente")
	_assert_neutral("pause e release no mesmo lote")
	await settle(4)
	tap_control(pause.resume_button)
	await settle()
	check(not get_tree().paused and hud.buttons_root.visible, "retomar lote de pause não restaura toques antigos")
	pause.free()
	inspection.free()
	dialogue_ui.free()


func _test_layout_and_lifecycle() -> void:
	# O modo automático continua oferecendo um arranjo gerado sem sobreposição.
	hud.automatic_layout = true
	for resolution in [Vector2i(640, 360), Vector2i(1920, 1080), Vector2i(2400, 1080), Vector2i(648, 1152)]:
		get_window().size = resolution
		await settle()
		hud._layout()
		var area: Rect2 = hud._safe_rect()
		var fits := true
		var distinct := true
		var list: Array = hud.buttons.values()
		for index in range(list.size()):
			var button: TouchActionButton = list[index]
			var radius: float = (button.base_diameter * 0.5 + button.touch_padding) * button.scale.x
			fits = fits and area.encloses(Rect2(button.position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
			for other: TouchActionButton in list.slice(index + 1):
				distinct = distinct and button.position.distance_to(other.position) > radius + (other.base_diameter * 0.5 + other.touch_padding) * other.scale.x
		check(fits and distinct, "botões dentro da viewport e separados em " + str(resolution))
		touch(&"move_right", 0, true)
		hud._layout()
		Input.flush_buffered_events()
		check(not Input.is_action_pressed("move_right") and hud.buttons[&"move_right"].finger_index == -1, "recalcular layout não conserva deslocamento em " + str(resolution))
		touch(&"move_right", 0, false)
	get_window().size = Vector2i(1152, 648)
	hud.automatic_layout = false
	await settle()
	touch(&"move_right", 0, true)
	check(Input.is_action_pressed("move_right"), "prepara entrada para troca de cena")
	var previous := get_tree().current_scene
	get_tree().current_scene = null
	hud.refresh_context()
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("move_right") and not hud.buttons_root.visible, "intervalo entre cenas oculta HUD e limpa ação")
	get_tree().current_scene = previous
	touch(&"move_right", 0, false)
	await settle()
	interactor.nearby_interactables.clear()
	interactor._update_target()
	check(not hud.buttons[&"interact"].visible, "sem alvo botão contextual fica oculto")
	interactor.nearby_interactables.assign([target])
	interactor._update_target()
	# Remapeamento altera prompts físicos e mantém botão touch na ação original.
	var mappings := InputMap.action_get_events("jump")
	InputMap.action_erase_events("jump")
	touch(&"jump", 1, true)
	check(Input.is_action_pressed("jump"), "touch independe de atalhos físicos cadastrados")
	touch(&"jump", 1, false)
	for mapping in mappings:
		InputMap.action_add_event("jump", mapping)
	var behind_layer := CanvasLayer.new()
	var behind := Button.new()
	behind_layer.add_child(behind)
	add_child(behind_layer)
	behind.size = Vector2(100, 100)
	behind.position = hud.buttons[&"jump"].position - behind.size * 0.5
	var clicks: Array[int] = [0]
	behind.pressed.connect(func(): clicks[0] += 1)
	await settle()
	tap_control(behind)
	check(clicks[0] == 0 and not Input.is_action_pressed("jump"), "toque sobre gameplay não aciona Button atrás nem prende pulo")
	behind_layer.free()
	var requirement := FlagRequirement.new()
	requirement.flag_id = "touch_tests/locked"
	requirement.failure_message = "Precisa da chave"
	target.requirements.assign([requirement])
	target.invalidate_requirements()
	interactor._update_target()
	var before := interaction_count
	touch(&"interact", 2, true)
	touch(&"interact", 2, false)
	check(interaction_count == before and player.get_node("InteractionPrompt").action_label.text == "Precisa da chave", "interação touch bloqueada preserva requisito sem executar efeitos")
	target.requirements.clear()
	target.invalidate_requirements()


func _test_shared_physical_action() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	touch(&"jump", 1, true)
	await settle()
	touch(&"jump", 1, false)
	check(Input.is_action_pressed("jump"), "soltar touch preserva tecla física da mesma ação")
	check(not Input.is_action_just_pressed("jump"), "soltar touch não cria novo pulo com tecla física segurada")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("jump"), "última fonte física solta ação compartilhada")
	await settle()
	touch(&"jump", 1, true)
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await settle()
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	check(Input.is_action_pressed("jump"), "soltar tecla física preserva dedo da mesma ação")
	touch(&"jump", 1, false)
	check(not Input.is_action_pressed("jump"), "último dedo solta ação compartilhada")
	for binding in [[&"move_right", KEY_D], [&"crouch", KEY_S]]:
		var action: StringName = binding[0]
		key = InputEventKey.new()
		key.physical_keycode = binding[1]
		key.pressed = true
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		touch(action, 1, true)
		touch(action, 2, true)
		await settle()
		hud.release_all()
		hud.release_all()
		Input.flush_buffered_events()
		check(Input.is_action_pressed(action) and not Input.is_action_just_released(action) and not Input.is_action_just_pressed(action), "limpeza dupla com dois dedos preserva tecla e bordas de " + str(action))
		key = key.duplicate()
		key.pressed = false
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		check(not Input.is_action_pressed(action), "última tecla libera " + str(action))
		touch(action, 1, false)
		touch(action, 2, false)


func _test_devices() -> void:
	InputDeviceManager.set_touch_test_mode(false)
	check(not InputDeviceManager.touch_test_mode and not hud.buttons_root.visible and not Input.is_emulating_touch_from_mouse(), "desativar teste restaura desktop e emulação original")
	InputDeviceManager._use_controller(99)
	var motion := InputEventJoypadMotion.new()
	motion.axis_value = 0.1
	InputDeviceManager._input(motion)
	check(InputDeviceManager.controller_id == 99, "ruído de eixo não troca controle ativo")
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(10, 0)
	InputDeviceManager._input(mouse)
	check(InputDeviceManager.current_device == "keyboard", "mouse físico restaura apresentação desktop")
	check(InputGlyphResolver.resolve(&"interact", "keyboard").texture != null, "atalho físico continua com ícone")
	InputDeviceManager.touchscreen_available = true
	InputDeviceManager._set_device("mobile")
	hud.refresh_context()
	check(hud.buttons_root.visible, "touch disponível sem controle")
	var fake_touch := InputEventScreenTouch.new()
	fake_touch.device = InputEvent.DEVICE_ID_EMULATION
	fake_touch.index = 19
	fake_touch.pressed = true
	fake_touch.position = hud.buttons[&"jump"].position
	get_viewport().push_input(fake_touch, true)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("jump"), "touch emulado fora do teste debug não duplica toque físico")
	fake_touch = fake_touch.duplicate()
	fake_touch.pressed = false
	get_viewport().push_input(fake_touch, true)
	var bindings := InputMap.action_get_events("interact")
	touch(&"move_right", 15, true)
	touch(&"jump", 16, true)
	var joy := InputEventJoypadMotion.new()
	joy.device = 0
	joy.axis = JOY_AXIS_LEFT_X
	joy.axis_value = -0.8
	Input.parse_input_event(joy)
	Input.flush_buffered_events()
	check(not hud.buttons_root.visible and hud.buttons[&"move_right"].finger_index == -1 and Input.is_action_pressed("move_left") and not Input.is_action_pressed("move_right") and not Input.is_action_pressed("jump"), "usar gamepad solta direção e botão preservando somente entrada física")
	joy = joy.duplicate()
	joy.axis_value = 0.0
	Input.parse_input_event(joy)
	Input.flush_buffered_events()
	InputDeviceManager.use_touch()
	touch(&"move_right", 15, false)
	touch(&"jump", 16, false)
	InputDeviceManager._use_controller(99)
	check(not hud.buttons_root.visible and InputDeviceManager.current_device == "controller", "gamepad em uso oculta HUD")
	InputDeviceManager.set_layout_override("nintendo")
	check(InputDeviceManager.get_controller_layout() == "nintendo", "layout manual preservado")
	var emulated_mouse := InputEventMouseButton.new()
	emulated_mouse.device = InputEvent.DEVICE_ID_EMULATION
	emulated_mouse.pressed = true
	InputDeviceManager._input(emulated_mouse)
	check(InputDeviceManager.current_device == "controller", "mouse emulado não muda dispositivo")
	var screen := InputEventScreenTouch.new()
	screen.pressed = true
	InputDeviceManager._input(screen)
	check(hud.buttons_root.visible and InputDeviceManager.current_device == "mobile", "novo toque restaura HUD")
	InputDeviceManager._use_controller(99)
	InputDeviceManager._on_joy_connection_changed(99, false)
	check(hud.buttons_root.visible, "desconectar controle restaura touch")
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_A
	InputDeviceManager._input(key)
	check(InputDeviceManager.current_device == "keyboard" and not hud.buttons_root.visible, "teclado físico no desktop recupera apresentação após touch")
	check(InputGlyphResolver.resolve(&"interact", "mobile").text == "Toque", "glyph touch preservado")
	check(InputMap.action_get_events("interact") == bindings, "alternância não altera Input Map")
	InputDeviceManager.set_layout_override("auto")
	InputDeviceManager.use_touch()


func _test_scene_transitions() -> void:
	# O runner permanece na raiz durante transições reais, sem gravar saves.
	get_tree().current_scene = null
	check(SaveManager.new_game("res://scenes/levels/interaction_demo.tscn"), "transição real aceita pela arquitetura de save")
	await settle(6)
	check(not SaveManager.is_loading() and hud.buttons_root.visible, "HUD acompanha nova fase após carregamento")
	touch(&"move_right", 0, true)
	touch(&"jump", 1, true)
	touch(&"crouch", 2, true)
	check(SaveManager.new_game("res://scenes/levels/interaction_demo.tscn"), "recarga real aceita")
	await settle(6)
	check(not Input.is_action_pressed("move_right") and InputDeviceManager.touch_controls == hud, "recarga solta entrada e reutiliza HUD")
	_assert_neutral("troca de cena com três contatos")
	touch(&"move_right", 0, false)
	touch(&"jump", 1, false)
	touch(&"crouch", 2, false)
	check(get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn") == OK, "menu principal carrega")
	await settle(6)
	check(not hud.buttons_root.visible, "menu principal oculta HUD após transição")
	var menu := get_tree().current_scene
	tap_control(menu.new_game_button)
	await settle(6)
	check(get_tree().current_scene != menu and not SaveManager.is_loading() and hud.buttons_root.visible, "novo jogo pelo menu funciona com toque em Button nativo")


func _test_hud_teardown() -> void:
	touch(&"move_right", 0, true)
	touch(&"jump", 1, true)
	touch(&"crouch", 2, true)
	hud.free()
	Input.flush_buffered_events()
	for action in [&"move_left", &"move_right", &"jump", &"dash", &"crouch", &"interact", &"grab", &"pause"]:
		check(not Input.is_action_pressed(action), "destruir HUD encerra fonte " + str(action))
	InputDeviceManager._create_touch_controls()
	hud = InputDeviceManager.touch_controls
	await settle()
	check(InputDeviceManager.get_child_count() == 1 and hud.buttons_root.visible, "nova sessão do HUD é única e disponível")
	_assert_neutral("HUD reconstruído sem pressionamentos anteriores")


func _test_shared_visual_source() -> void:
	check(hud.scene_file_path == "res://ui/touch_controls/touch_controls_layout.tscn", "autoload usa a própria cena editada na prévia")
	check(not hud.has_node("LevelPreview"), "HUD em runtime não instancia cenário ilustrativo")
	var original := preload("res://ui/touch_controls/touch_controls_layout.tscn").instantiate()
	var legacy := preload("res://ui/touch_controls/touch_controls.tscn").instantiate()
	for action: StringName in hud.buttons:
		var button: TouchActionButton = hud.buttons[action]
		var source: TouchActionButton = original.find_child(str(button.name), true, false)
		var compatible: TouchActionButton = legacy.find_child(str(button.name), true, false)
		check(source.transform == compatible.transform and source.caption == compatible.caption, "caminho antigo herda definição compartilhada de " + str(action))
		check(hud._authored_transforms[action] == source.transform, "transformação editada chega intacta ao HUD: " + str(action))
	original.free()
	legacy.free()
	# Empacota uma edição em memória e verifica que _ready/_layout não a desfazem.
	var edited := preload("res://ui/touch_controls/touch_controls_layout.tscn").instantiate()
	var edited_jump: TouchActionButton = edited.get_node("Controls/ActionButtons/JumpButton")
	edited_jump.position = Vector2(900, 480)
	edited_jump.scale = Vector2(1.25, 1.25)
	edited_jump.caption = "Pulo compartilhado"
	var packed := PackedScene.new()
	check(packed.pack(edited) == OK, "empacota edição de posição, escala e legenda")
	edited.free()
	for copy in range(2):
		var instance := packed.instantiate()
		add_child(instance)
		var jump: TouchActionButton = instance.buttons[&"jump"]
		check(instance._authored_transforms[&"jump"].origin == Vector2(900, 480) and jump.caption == "Pulo compartilhado", "instância reutiliza posição e legenda editadas")
		for size in [Vector2(1152, 648), Vector2(640, 360), Vector2(2400, 1080)]:
			instance._last_layout = Rect2(Vector2.ZERO, size)
			instance._layout_authored()
			var factor := minf(1.0, minf(size.x / 1152.0, size.y / 648.0))
			check(jump.scale.is_equal_approx(Vector2.ONE * 1.25 * factor), "escala editada sobrevive ao layout responsivo")
			check(jump.position.is_equal_approx(size + (Vector2(900, 480) - Vector2(1152, 648)) * factor), "posição editada mantém âncora na resolução " + str(size))
		instance.free()
