
extends Control

@export_group("Cenas")
@export_file("*.tscn") var first_level_path: String

@onready var new_game_button: Button = $CenterContainer/VBoxContainer/NewGameButton
@onready var continue_button: Button = $CenterContainer/VBoxContainer/ContinueButton
@onready var exit_button: Button = $CenterContainer/VBoxContainer/ExitButton

var menu_buttons: Array[Button] = []
var _busy := false
@onready var status_label: Label = $CenterContainer/VBoxContainer/StatusLabel


func _ready() -> void:
	get_tree().paused = false
	SaveManager.save_failed.connect(_on_load_failed)
	SaveManager.transition_finished.connect(_on_transition_finished)

	# Conecta os botões.
	new_game_button.pressed.connect(_on_new_game)
	continue_button.pressed.connect(_on_continue)
	exit_button.pressed.connect(_on_exit)
	$CenterContainer/VBoxContainer/AudioButton.pressed.connect($AudioSettings.open)

	# Verifica a existência de um save.
	continue_button.disabled = not SaveManager.has_save()

	# Inclui botões opcionais sem depender do seletor temporário.
	for child in $CenterContainer/VBoxContainer.get_children():
		if child is Button:
			menu_buttons.append(child)

	# Esconder antes de calcular vizinhos mantém navegação circular no mobile.
	exit_button.visible = not OS.has_feature("mobile")
	_setup_navigation()

	# Aplica o foco depois que a interface estiver pronta.
	_focus_first_button.call_deferred()


# ==========================================
# NAVEGAÇÃO
# ==========================================

func _process(_delta: float) -> void:
	SafeAreaLayout.fit_control($CenterContainer)


func _setup_navigation() -> void:
	for button in menu_buttons:
		button.focus_mode = Control.FOCUS_ALL

	# Define os vizinhos de foco explicitamente.
	# Botões desabilitados são ignorados.
	var available_buttons: Array[Button] = []

	for button in menu_buttons:
		if not button.disabled and button.visible:
			available_buttons.append(button)

	if available_buttons.is_empty():
		return

	for i in range(available_buttons.size()):
		var button := available_buttons[i]

		var previous := available_buttons[
			(i - 1 + available_buttons.size())
			% available_buttons.size()
		]

		var next := available_buttons[
			(i + 1) % available_buttons.size()
		]

		button.focus_neighbor_top = button.get_path_to(previous)
		button.focus_neighbor_bottom = button.get_path_to(next)


func _focus_first_button() -> void:
	for button in menu_buttons:
		if not button.disabled and button.is_visible_in_tree():
			button.grab_focus()
			return


# ==========================================
# BOTÕES
# ==========================================


func _on_new_game() -> void:
	if _busy:
		return
	if first_level_path.is_empty():
		_on_load_failed("A fase inicial não está configurada.")
		return
	_set_busy(true)
	if not SaveManager.new_game(first_level_path):
		_on_load_failed("Não foi possível iniciar a partida. Tente novamente.")


func _on_continue() -> void:
	if _busy:
		return
	_set_busy(true)
	if not SaveManager.continue_game():
		_on_load_failed("Não foi possível carregar. Tente novamente ou inicie uma partida.")


func _set_busy(value: bool) -> void:
	_busy = value
	for button in menu_buttons:
		button.disabled = value or (button == continue_button and not SaveManager.has_save())
	status_label.text = "Carregando…" if value else ""
	_setup_navigation()


func _on_load_failed(_message: String) -> void:
	_set_busy(false)
	status_label.text = "Não foi possível carregar a partida. Tente novamente ou escolha Novo jogo."
	_focus_first_button.call_deferred()


func _on_transition_finished(success: bool) -> void:
	if not success:
		_on_load_failed("")


func _on_exit() -> void:
	get_tree().quit()
