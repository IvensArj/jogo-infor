@tool

extends CanvasLayer

@export_file("*.tscn") var main_menu_path: String

@onready var panel: ColorRect = $PausePanel
@onready var resume_button: Button = %ResumeButton
@onready var save_button: Button = %SaveButton
@onready var audio_button: Button = %AudioButton
@onready var controls_button: Button = %ControlsButton
@onready var main_menu_button: Button = %MainMenuButton
@onready var status_label: Label = %StatusLabel

var is_open: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	# Permite receber entradas mesmo com o jogo pausado.
	process_mode = Node.PROCESS_MODE_ALWAYS

	panel.hide()

	resume_button.pressed.connect(close_menu)
	save_button.pressed.connect(_on_save)
	main_menu_button.pressed.connect(_on_main_menu)
	audio_button.pressed.connect($AudioSettings.open)
	controls_button.pressed.connect($ControlsMenu.open)
	MenuNavigation.link_vertical([resume_button, save_button, audio_button, controls_button, main_menu_button])
	get_viewport().size_changed.connect(_fit_panel)
	$PausePanel/CenterContainer.sort_children.connect(func() -> void: _scale_card.call_deferred())
	_fit_panel()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		panel.visible = get_tree().edited_scene_root == self


func _fit_panel() -> void:
	SafeAreaLayout.fit_control($PausePanel/CenterContainer)
	_scale_card.call_deferred()


func _scale_card() -> void:
	SafeAreaLayout.scale_centered($PausePanel/CenterContainer/Card, $PausePanel/CenterContainer.size)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	var resume := is_open and event.is_action_pressed(&"ui_cancel")
	if event.is_echo() or not (resume or event.is_action_pressed(&"pause")):
		return

	get_viewport().set_input_as_handled()

	if is_open:
		close_menu()
	else:
		# Evita abrir a pausa durante uma conversa.
		if DialogueManager.is_active:
			return

		open_menu()


func open_menu() -> void:
	if is_open or DialogueManager.blocks_interaction() or SaveManager.is_loading() or SceneTransition.is_active():
		return

	is_open = true

	status_label.text = ""
	panel.show()
	$InterfaceAudio._play($InterfaceAudio.open_sound)

	get_tree().paused = true
	InputDeviceManager.refresh_touch_controls()

	resume_button.grab_focus()


func close_menu() -> void:
	if not is_open:
		return

	is_open = false
	$InterfaceAudio._play($InterfaceAudio.close_sound)
	$AudioSettings.close()
	$ControlsMenu.close()

	panel.hide()
	get_tree().paused = false
	InputDeviceManager.refresh_touch_controls()


func _on_save() -> void:
	if GameplayContext.has_camera_sequence(get_tree().current_scene):
		status_label.modulate = Color(1.0, 0.76, 0.44)
		status_label.text = "Aguarde a cutscene terminar para salvar."
		return
	if SaveManager.save_game():
		status_label.modulate = Color(0.97, 0.83, 0.58)
		status_label.text = "✓  Jogo salvo."
	else:
		status_label.modulate = Color(1.0, 0.76, 0.44)
		status_label.text = "Erro ao salvar o jogo."


func _on_main_menu() -> void:
	if SaveManager.is_loading():
		return

	if main_menu_path.is_empty():
		push_error("Configure Main Menu Path no Inspector.")
		return

	close_menu()

	get_tree().change_scene_to_file(main_menu_path)
