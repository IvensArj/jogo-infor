extends Node

var checks: int = 0
var failures: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene = null
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("SCENE BROWSER: " + message)


func settle() -> void:
	for frame in range(12):
		await get_tree().process_frame


func tap(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _run() -> void:
	get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")
	await settle()
	var menu := get_tree().current_scene
	menu.new_game_button.grab_focus()
	tap(&"ui_down")
	check(get_viewport().gui_get_focus_owner().name == &"AudioButton", "menu navega para Configurações")
	tap(&"ui_down")
	tap(&"ui_accept")
	var controls := menu.get_node("ControlsMenu")
	check(controls.screen.visible and controls.get_node("%Keyboard").has_focus(), "Controles abre na aba Teclado")
	tap(&"ui_right")
	tap(&"ui_accept")
	check(controls.get_node("%Controller").button_pressed and not controls.get_node("%Keyboard").button_pressed, "é possível escolher só a aba Controle pelo teclado")
	tap(&"ui_focus_next")
	tap(&"ui_accept")
	check(controls.get_node("%Touch").button_pressed, "é possível consultar os controles de toque no desktop")
	tap(&"ui_cancel")
	check(not controls.screen.visible and get_viewport().gui_get_focus_owner().name == &"ControlsButton", "Voltar restaura o foco no botão Controles")
	tap(&"ui_down")
	tap(&"ui_accept")
	var credits := menu.get_node("Credits")
	check(credits.screen.visible and credits.skip_button.has_focus(), "Créditos abre a rolagem e recebe foco")
	tap(&"ui_focus_next")
	check(credits.skip_button.has_focus(), "Tab mantém o foco nos Créditos")
	tap(&"ui_accept")
	check(credits.final_screen.visible and credits.close_button.has_focus(), "pular a rolagem mostra o agradecimento e dá foco a Voltar")
	tap(&"ui_cancel")
	check(not credits.screen.visible and get_viewport().gui_get_focus_owner().name == &"CreditsButton", "Voltar fecha os Créditos e restaura foco")
	var browser: Button = menu.get_node("CenterContainer/VBoxContainer/DevelopmentSceneBrowser")
	browser.open_browser()
	check(browser.overlay.visible, "seletor abre")
	var args := OS.get_cmdline_user_args()
	if args.size() == 1:
		await RenderingServer.frame_post_draw
		check(get_viewport().get_texture().get_image().save_png(args[0]) == OK, "captura gráfica do seletor")
	check(get_viewport().gui_get_focus_owner() == browser.entries.get_child(0), "foco começa na lista")
	browser.close_browser()
	check(not browser.overlay.visible and browser.has_focus(), "voltar restaura foco")
	var paths: Array[String] = []
	for entry: Button in browser.entries.get_children():
		paths.append(str(entry.get_meta("scene_path")))
	check(paths.size() == 8 and "res://scenes/levels/camera_demo.tscn" in paths and "res://scenes/levels/grab_demo.tscn" in paths, "oito cenas jogáveis, incluindo câmera e arrasto")
	var original_path: String = SaveManager.save_path
	var original_bytes := FileAccess.get_file_as_bytes(original_path) if FileAccess.file_exists(original_path) else PackedByteArray()
	var original_exists := FileAccess.file_exists(original_path)
	var original_world: Dictionary = GameState.export_data().duplicate(true)
	var original_touch: bool = InputDeviceManager.touch_test_mode
	for path: String in paths:
		menu = get_tree().current_scene
		browser = menu.get_node("CenterContainer/VBoxContainer/DevelopmentSceneBrowser")
		browser.launch_scene(path)
		await settle()
		var scene := get_tree().current_scene
		var session := SystemsTestSession.current(get_tree())
		check(scene != menu and session != null, "abre em sessão isolada: " + path)
		check(InputDeviceManager.touch_controls.scene_file_path == "res://ui/touch_controls/touch_controls_layout.tscn", "fase usa fonte canônica do HUD")
		check(get_tree().get_nodes_in_group("Player").size() == 1, "Player único: " + path)
		check(SaveManager.save_path != original_path and SaveManager.save_path.begins_with(session.directory), "save redirecionado: " + path)
		check(session.get_child_count() == 1, "retorno temporário único: " + path)
		if path.ends_with("test_level.tscn") and not path.ends_with("systems_test_level.tscn"):
			check(SaveManager.save_game(), "salva teste na pasta isolada")
		if path.ends_with("Cena1_test.tscn"):
			session._on_transition_finished(false)
			check(SystemsTestSession.current(get_tree()) == session and SaveManager.save_path != original_path, "transição recusada mantém isolamento da fase atual")
		var test_directory: String = session.directory
		get_tree().paused = true
		if path.ends_with("interaction_demo.tscn"):
			scene.get_node("PauseMenu").open_menu()
			scene.get_node("PauseMenu")._on_main_menu()
		else:
			session.get_node("DevelopmentReturn")._return_to_menu()
		await settle()
		check(get_tree().current_scene.scene_file_path == "res://ui/main_menu/main_menu.tscn" and not get_tree().paused, "retorna ao menu mesmo pausado")
		check(SystemsTestSession.current(get_tree()) == null and SaveManager.save_path == original_path, "restaura caminhos normais")
		check(GameState.export_data() == original_world and InputDeviceManager.touch_test_mode == original_touch, "restaura progresso e modo touch")
		check(not DirAccess.dir_exists_absolute(test_directory), "pasta temporária removida")
	check(FileAccess.file_exists(original_path) == original_exists, "preserva existência do save normal")
	if original_exists:
		check(FileAccess.get_file_as_bytes(original_path) == original_bytes, "preserva bytes do save normal")
	var plain_menu := preload("res://ui/main_menu/main_menu.tscn").instantiate()
	plain_menu.get_node("CenterContainer/VBoxContainer/DevelopmentSceneBrowser").free()
	add_child(plain_menu)
	check(plain_menu.menu_buttons.size() == 6 and plain_menu.get_node("CenterContainer/VBoxContainer/AudioButton") in plain_menu.menu_buttons, "menu com áudio funciona após remover componente temporário")
	plain_menu.free()
	print("Scene browser tests: %d verificações, %d falhas." % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
