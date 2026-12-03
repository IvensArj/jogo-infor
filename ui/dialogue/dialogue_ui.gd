@tool

extends CanvasLayer

@export_group("Digitação")
@export var characters_per_second: float = 45.0

@onready var panel: PanelContainer = $DialoguePanel
@onready var portrait: TextureRect = %Portrait
@onready var speaker_name: Label = %SpeakerName
@onready var dialogue_text: RichTextLabel = %DialogueText
@onready var continue_indicator: Control = %ContinueIndicator
@onready var advance_button: Button = %Advance

var is_typing: bool = false
var character_progress: float = 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	panel.hide()
	portrait.hide()
	get_viewport().size_changed.connect(_fit_panel)
	advance_button.pressed.connect(advance)
	InputDeviceManager.presentation_changed.connect(_refresh_advance_button)
	_refresh_advance_button()

	DialogueManager.dialogue_started.connect(_on_dialogue_started)
	DialogueManager.line_changed.connect(_on_line_changed)
	DialogueManager.dialogue_finished.connect(_on_dialogue_finished)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		panel.visible = get_tree().edited_scene_root == self
		return
	if not is_typing:
		return

	character_progress += characters_per_second * delta

	var total := dialogue_text.get_total_character_count()
	var visible_count := mini(
		int(character_progress),
		total
	)

	dialogue_text.visible_characters = visible_count

	if visible_count >= total:
		_finish_typing()


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if not DialogueManager.is_active:
		return

	if event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		advance()


func advance() -> void:
	if not DialogueManager.is_active or get_tree().paused or Engine.get_process_frames() == DialogueManager.started_frame:
		return
	if is_typing:
		_finish_typing()
	else:
		DialogueManager.next_line()


func _refresh_advance_button() -> void:
	advance_button.visible = InputDeviceManager.wants_touch_controls()


func _on_dialogue_started() -> void:
	_refresh_advance_button()
	_fit_panel()
	panel.show()


func _fit_panel() -> void:
	var area := SafeAreaLayout.viewport_rect(get_viewport()).grow(-16.0)
	SafeAreaLayout.fit_control(panel, Vector2(16, 16), Vector2(1040, area.size.y))
	panel.offset_top = area.end.y - minf(area.size.y, clampf(area.size.y * 0.31, 176.0, 226.0))
	if not portrait.visible or portrait.texture == null:
		return

	var panel_rect := panel.get_rect()
	var portrait_bottom := panel_rect.position.y + 32.0
	var available := Vector2(minf(384.0, panel_rect.size.x * 0.58), portrait_bottom - area.position.y)
	var texture_size := portrait.texture.get_size()
	var portrait_scale := minf(available.x / texture_size.x, available.y / texture_size.y)
	portrait.size = (texture_size * portrait_scale).floor()
	portrait.position = Vector2(panel_rect.position.x + 18.0, portrait_bottom - portrait.size.y)


func _on_line_changed(line: DialogueLine) -> void:
	portrait.texture = line.portrait
	portrait.visible = line.portrait != null
	_fit_panel()
	speaker_name.text = line.speaker
	dialogue_text.text = line.text

	dialogue_text.visible_characters = 0
	character_progress = 0.0
	is_typing = true

	continue_indicator.hide()


func _finish_typing() -> void:
	is_typing = false
	dialogue_text.visible_characters = -1
	continue_indicator.show()


func _on_dialogue_finished() -> void:
	is_typing = false
	character_progress = 0.0

	panel.hide()
	portrait.hide()
	portrait.texture = null
