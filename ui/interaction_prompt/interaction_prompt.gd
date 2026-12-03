
class_name InteractionPrompt
extends Control

const SCREEN_MARGIN := 12.0
const ANCHOR_GAP := 4.0
const MAX_MESSAGE_WIDTH := 270.0


@export_group("Configuração")
@export var input_action: StringName = &"interact"

@export_group("Posicionamento")
@export var world_offset: Vector2 = Vector2(0, -55)

@onready var panel: PanelContainer = $PanelContainer
@onready var key_badge: InputBadge = $PanelContainer/HBoxContainer/KeyBadge
@onready var lock_icon: Control = $PanelContainer/HBoxContainer/LockIcon
@onready var action_label: Label = $PanelContainer/HBoxContainer/ActionLabel

var current_target: Interactable = null
var current_interactor: Node2D = null


func _ready() -> void:
	set_process(false)
	panel.minimum_size_changed.connect(panel.reset_size)
	InputDeviceManager.presentation_changed.connect(refresh_binding)
	_set_message(action_label.text)
	refresh_binding()


func _process(_delta: float) -> void:
	if not Interactable.is_live(current_interactor) or not Interactable.is_live(current_target) or not current_target.can_select(current_interactor):
		hide_prompt()
		return

	_update_position()


func show_target(target: Interactable, interactor: Node2D = null) -> void:
	if not is_inside_tree() or not is_instance_valid(target):
		hide_prompt()
		return

	hide_prompt()
	current_target = target
	current_interactor = interactor if interactor != null else get_parent() as Node2D
	current_target.availability_changed.connect(_refresh_text)
	_refresh_text()
	if current_target == null:
		return

	refresh_binding()

	visible = true
	set_process(true)

	_update_position()


func show_hint(message: String, anchor_position: Vector2, with_binding: bool) -> void:
	if current_target != null:
		hide_prompt()
	if action_label.text != message:
		_set_message(message)
	lock_icon.hide()
	if with_binding and (not visible or not key_badge.visible):
		refresh_binding()
	key_badge.visible = with_binding
	show()
	_place_prompt(anchor_position + world_offset)


func hide_prompt() -> void:
	if is_instance_valid(current_target) and current_target.availability_changed.is_connected(_refresh_text):
		current_target.availability_changed.disconnect(_refresh_text)
	current_target = null
	current_interactor = null

	visible = false
	set_process(false)


func _refresh_text() -> void:
	if not Interactable.is_live(current_interactor) or not Interactable.is_live(current_target) or not current_target.can_select(current_interactor):
		hide_prompt()
		return
	var locked := not current_target.get_block_reason(current_interactor).is_empty()
	lock_icon.visible = locked
	key_badge.visible = not locked
	_set_message(current_target.get_prompt_text(current_interactor))


func set_input_action(action: StringName) -> void:
	input_action = action
	refresh_binding()


func refresh_binding() -> void:
	if is_node_ready():
		key_badge.refresh(input_action)


func _set_message(message: String) -> void:
	action_label.text = message
	var font := action_label.get_theme_font("font")
	var font_size := action_label.get_theme_font_size("font_size")
	var text_width := font.get_multiline_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	action_label.custom_minimum_size.x = minf(ceilf(text_width), MAX_MESSAGE_WIDTH)
	panel.reset_size()



func _update_position() -> void:
	_place_prompt(current_target.get_prompt_position() + world_offset)


func _place_prompt(world_position: Vector2) -> void:
	var canvas := get_canvas_transform()
	var anchor := canvas * world_position
	var bounds := get_viewport_rect().grow(-SCREEN_MARGIN)
	var panel_size := panel.size
	var screen_position := (anchor - Vector2(panel_size.x * 0.5, panel_size.y + ANCHOR_GAP)).round()
	if screen_position.y < bounds.position.y:
		screen_position.y = roundf(anchor.y + ANCHOR_GAP)
	screen_position = screen_position.clamp(bounds.position, bounds.position.max(bounds.end - panel_size))

	# A indicação acompanha o alvo com tamanho fixo na tela.
	scale = Vector2.ONE / canvas.get_scale().abs()
	global_position = canvas.affine_inverse() * screen_position
