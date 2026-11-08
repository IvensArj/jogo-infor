@tool
extends Button

## Temporário: remover a instância do menu desativa todo o acesso de desenvolvimento.
@export var enabled: bool = true
@onready var overlay: CanvasLayer = $Overlay
@onready var entries: VBoxContainer = $Overlay/Screen/Margin/Column/Scroll/Entries
var _opening: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	# Restaurar a sessão antes de MainMenu._ready consultar Continuar.
	var previous := SystemsTestSession.current(get_tree())
	if previous != null:
		previous.finish()
	enabled = enabled and OS.is_debug_build()
	visible = enabled
	overlay.hide()
	pressed.connect(open_browser)
	$Overlay/Screen/Margin/Column/Close.pressed.connect(close_browser)
	for entry: Button in entries.get_children():
		entry.pressed.connect(launch_scene.bind(str(entry.get_meta("scene_path"))))


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		overlay.visible = get_tree().edited_scene_root == self
	elif overlay.visible:
		SafeAreaLayout.fit_control($Overlay/Screen/Margin)


func open_browser() -> void:
	if not enabled or _opening:
		return
	overlay.show()
	var focus_buttons: Array[Button] = []
	for entry: Button in entries.get_children():
		focus_buttons.append(entry)
	focus_buttons.append($Overlay/Screen/Margin/Column/Close)
	for index in range(focus_buttons.size()):
		var button := focus_buttons[index]
		button.focus_neighbor_top = button.get_path_to(focus_buttons[(index - 1 + focus_buttons.size()) % focus_buttons.size()])
		button.focus_neighbor_bottom = button.get_path_to(focus_buttons[(index + 1) % focus_buttons.size()])
	focus_buttons[0].grab_focus()


func close_browser() -> void:
	overlay.hide()
	grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not Engine.is_editor_hint() and overlay.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_browser()


func launch_scene(path: String) -> void:
	if not enabled or not OS.is_debug_build() or _opening or SaveManager.is_loading():
		return
	var paths: Array[String] = []
	for entry: Button in entries.get_children():
		paths.append(str(entry.get_meta("scene_path")))
	if path not in paths or not ResourceLoader.exists(path, "PackedScene"):
		return
	var session := SystemsTestSession.begin(get_tree())
	if session == null:
		return
	session.preview_scenes.assign(paths)
	var toolbar := preload("res://ui/development_scene_browser/return_toolbar.tscn").instantiate()
	session.add_child(toolbar)
	_opening = true
	var result := get_tree().change_scene_to_file(path)
	if result != OK:
		_opening = false
		session.finish()
		push_error("Não foi possível abrir a cena de teste: " + path)
