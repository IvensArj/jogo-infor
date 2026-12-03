extends CanvasLayer

signal closed
signal menu_requested
signal save_retry_requested

const SCROLL_SPEED := 68.0
const TEAM_CREDITS := [
	["Game Design", "Dafny\nWilson\nEduarda"],
	["Desenvolvimento", "Ivens"],
	["Design", "Gabriel"],
	["Áudio", "Luna\nArthur"],
	["Gestão", "Clarice"],
]

@onready var screen: ColorRect = $Screen
@onready var safe_area: Control = $Screen/SafeArea
@onready var roll_frame: Control = %RollFrame
@onready var roll: VBoxContainer = %Roll
@onready var skip_footer: CenterContainer = %SkipFooter
@onready var skip_button: Button = %SkipButton
@onready var final_screen: CenterContainer = %FinalScreen
@onready var final_column: VBoxContainer = %FinalColumn
@onready var close_button: Button = %CloseButton
@onready var menu_button: Button = %MenuButton
@onready var retry_button: Button = %RetryButton
@onready var save_status: Label = %SaveStatus

var _previous_focus: WeakRef
var _ending := false
var _scroll_progress := 0.0
var _final_fade: Tween


func _ready() -> void:
	for team in TEAM_CREDITS:
		var gap := Control.new()
		gap.custom_minimum_size.y = 46.0
		roll.add_child(gap)
		var heading := _add_credit_label(team[0], 19)
		heading.add_theme_color_override("font_color", Color(0.82, 0.67, 0.47))
		var names := _add_credit_label(team[1], 26)
		names.add_theme_constant_override("line_spacing", 6)
	skip_button.pressed.connect(_finish_roll)
	close_button.pressed.connect(close)
	menu_button.pressed.connect(menu_requested.emit)
	retry_button.pressed.connect(save_retry_requested.emit)
	MenuNavigation.link_vertical([skip_button])
	MenuNavigation.link_vertical([close_button])
	get_viewport().size_changed.connect(_fit_screen)
	roll.minimum_size_changed.connect(_fit_roll_height)
	skip_footer.sort_children.connect(_scale_skip.call_deferred)
	final_screen.sort_children.connect(_scale_final.call_deferred)
	_fit_screen()
	set_process(false)


func _add_credit_label(value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	roll.add_child(label)
	return label


func _fit_screen() -> void:
	SafeAreaLayout.fit_control(safe_area, Vector2(24, 16))
	_layout.call_deferred()


func _layout() -> void:
	if not is_inside_tree():
		return
	var scale_factor := 1.0
	var viewport := get_viewport()
	if viewport.get_visible_rect().size.aspect() < 1.25:
		var pixel_scale := viewport.get_screen_transform().get_scale().abs().x
		scale_factor = clampf(1.0 / maxf(0.1, pixel_scale), 1.0, 2.5)
	var footer_height := 48.0 * scale_factor + 12.0
	roll_frame.offset_bottom = -footer_height
	skip_footer.offset_top = -footer_height
	%FadeTop.offset_bottom = 36.0 * scale_factor
	%FadeBottom.offset_top = -36.0 * scale_factor
	_scale_skip()
	roll.scale = Vector2.ONE * scale_factor
	roll.size.x = minf(620.0, roll_frame.size.x / scale_factor)
	_fit_roll_height()
	_scale_final()


func _fit_roll_height() -> void:
	roll.size.y = 0.0
	_position_roll()


func _scale_skip() -> void:
	if is_inside_tree():
		SafeAreaLayout.scale_centered(skip_button, skip_footer.size)


func _scale_final() -> void:
	if is_inside_tree():
		SafeAreaLayout.scale_centered(final_column, final_screen.size)


func _process(delta: float) -> void:
	var distance := roll_frame.size.y + roll.size.y * roll.scale.y
	_scroll_progress = minf(1.0, _scroll_progress + delta * SCROLL_SPEED * roll.scale.y / maxf(1.0, distance))
	_position_roll()
	if _scroll_progress >= 1.0:
		_finish_roll()


func _position_roll() -> void:
	roll.position.x = (roll_frame.size.x - roll.size.x * roll.scale.x) * 0.5
	roll.position.y = lerpf(roll_frame.size.y, -roll.size.y * roll.scale.y, _scroll_progress)


func open() -> void:
	if screen.visible:
		return
	var focus := get_viewport().gui_get_focus_owner()
	_previous_focus = weakref(focus) if focus != null else null
	_scroll_progress = 0.0
	final_screen.hide()
	roll_frame.show()
	skip_footer.show()
	screen.show()
	_layout()
	skip_button.grab_focus()
	set_process(true)


func open_for_ending(save_pending: bool) -> void:
	_ending = true
	close_button.text = "Voltar à rua"
	menu_button.show()
	set_save_pending(save_pending)
	open()


func _finish_roll() -> void:
	if not screen.visible or final_screen.visible:
		return
	set_process(false)
	roll_frame.hide()
	skip_footer.hide()
	final_screen.modulate.a = 0.0
	final_screen.show()
	_focus_first_action()
	_final_fade = create_tween()
	_final_fade.tween_property(final_screen, "modulate:a", 1.0, 0.55)


func set_save_pending(pending: bool) -> void:
	if not _ending:
		return
	var retry_focused := retry_button.has_focus()
	save_status.visible = pending
	retry_button.visible = pending
	var choices: Array[Control] = [close_button, menu_button]
	if pending:
		choices.push_front(retry_button)
	MenuNavigation.link_vertical(choices)
	if retry_focused and not pending:
		close_button.grab_focus()


func _focus_first_action() -> void:
	var first := retry_button if retry_button.visible else close_button
	first.grab_focus()


func close() -> void:
	if not screen.visible:
		return
	set_process(false)
	if _final_fade != null:
		_final_fade.kill()
	screen.hide()
	var focus := _previous_focus.get_ref() as Control if _previous_focus != null else null
	_previous_focus = null
	if is_instance_valid(focus) and focus.is_visible_in_tree():
		focus.grab_focus()
	closed.emit()


func _input(event: InputEvent) -> void:
	if not screen.visible or event.is_echo() or not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if not _ending:
		close()
	elif roll_frame.visible:
		_finish_roll()
