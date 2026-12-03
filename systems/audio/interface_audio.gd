class_name InterfaceAudio
extends Node

@export var focus_sound: AudioCue
@export var confirm_sound: AudioCue
@export var open_sound: AudioCue
@export var advance_sound: AudioCue
@export var close_sound: AudioCue
@export_enum("Botões", "Diálogo", "Inspeção") var mode: int = 0
var _buttons: Array[BaseButton] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	match mode:
		0: _connect_buttons(get_parent())
		1:
			DialogueManager.dialogue_started.connect(_opened)
			DialogueManager.line_changed.connect(_line_changed)
			DialogueManager.dialogue_finished.connect(_closed)
		2:
			DialogueManager.inspection_started.connect(_opened)
			DialogueManager.inspection_finished.connect(_closed)

func _connect_buttons(root: Node) -> void:
	for child in root.get_children():
		if child is BaseButton:
			_buttons.append(child)
			child.focus_entered.connect(_focused)
			child.mouse_entered.connect(_hover.bind(child))
			child.pressed.connect(_confirmed)
		elif child is Slider:
			child.focus_entered.connect(_focused)
		_connect_buttons(child)

func _hover(button: BaseButton) -> void:
	if not button.disabled and not button.has_focus():
		_play(focus_sound)

func _opened() -> void:
	_play(open_sound)

func _closed() -> void:
	_play(close_sound)

func _focused() -> void:
	_play(focus_sound)

func _confirmed() -> void:
	_play(confirm_sound)

func _line_changed(_line: DialogueLine) -> void:
	if DialogueManager.current_index > 0:
		_play(advance_sound)

func _play(cue: AudioCue) -> void:
	if SaveManager.is_loading():
		return
	if get_parent() is Control:
		if not get_parent().is_visible_in_tree():
			return
	AudioManager.play_sound(cue)
