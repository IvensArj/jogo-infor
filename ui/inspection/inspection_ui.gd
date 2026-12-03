class_name InspectionUI
extends CanvasLayer

## Tamanho máximo opcional para inspeções curtas.
@export var maximum_panel_size: Vector2 = Vector2.ZERO
@export var paper_texture: Texture2D
@export var use_reading_card := false

const PAPER_INK := Color(0.23, 0.13, 0.082)
const PAPER_THEME := preload("res://ui/menu_style/zahra_theme.tres")
const READING_THEME := preload("res://ui/inspection/reading_theme.tres")
const SAFE_MARGIN := Vector2(24, 20)

@onready var veil: ColorRect = $Veil
@onready var panel: PanelContainer = $Panel
@onready var margin: MarginContainer = $Panel/Margin
@onready var column: VBoxContainer = $Panel/Margin/Column
@onready var title_label: Label = column.get_node("Title")
@onready var scroll: ScrollContainer = column.get_node("Scroll")
@onready var contents: BoxContainer = scroll.get_node("Contents")
@onready var copy: PanelContainer = contents.get_node("Copy")
@onready var body_label: RichTextLabel = copy.get_node("Text/Body")
@onready var image_view: TextureRect = contents.get_node("Image")
@onready var footer: HBoxContainer = column.get_node("Footer")
@onready var close_button: Button = footer.get_node("Close")
@onready var close_key: InputBadge = footer.get_node("Key")

var opened_frame: int = -1
var _previous_focus: WeakRef
var _owns_modal: bool = false
var _reading_card := false


func _ready() -> void:
	add_to_group("InspectionUI")
	panel.hide()
	if paper_texture != null:
		_apply_letter_paper()
	elif use_reading_card:
		_reading_card = true
		_apply_reading_card()
	close_button.pressed.connect(close)
	DialogueManager.inspection_finished.connect(_on_closed)


func _apply_letter_paper() -> void:
	var paper := StyleBoxTexture.new()
	paper.texture = paper_texture
	panel.add_theme_stylebox_override("panel", paper)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	margin.add_theme_constant_override("margin_left", 55)
	margin.add_theme_constant_override("margin_right", 55)
	margin.add_theme_constant_override("margin_top", 54)
	margin.add_theme_constant_override("margin_bottom", 35)
	title_label.hide()
	body_label.add_theme_font_override("normal_font", PAPER_THEME.default_font)
	body_label.add_theme_font_size_override("normal_font_size", 24)
	body_label.add_theme_color_override("default_color", PAPER_INK)
	body_label.add_theme_constant_override("line_separation", 8)
	close_button.flat = true
	close_button.add_theme_color_override("font_color", PAPER_INK)
	close_button.add_theme_color_override("font_hover_color", PAPER_INK)
	close_button.add_theme_color_override("font_focus_color", PAPER_INK)
	close_button.add_theme_color_override("font_pressed_color", PAPER_INK)
	close_button.text = "Guardar carta"


func _apply_reading_card() -> void:
	panel.remove_theme_stylebox_override("panel")
	panel.theme = READING_THEME
	copy.remove_theme_stylebox_override("panel")
	contents.add_theme_constant_override("separation", 24)
	column.add_theme_constant_override("separation", 20)
	var text := body_label.get_parent() as VBoxContainer
	title_label.reparent(text, false)
	text.move_child(title_label, 0)
	title_label.add_theme_font_override("font", PAPER_THEME.default_font)
	image_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	close_button.custom_minimum_size = Vector2(100, 46)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_key.add_theme_font_override("font", READING_THEME.default_font)
	MenuNavigation.link_vertical([scroll, close_button])
	InputDeviceManager.presentation_changed.connect(_refresh_close_key)
	_refresh_close_key()


func _refresh_close_key() -> void:
	close_key.visible = InputDeviceManager.current_device != "mobile"
	if close_key.visible:
		close_key.refresh(&"ui_cancel")


func _process(_delta: float) -> void:
	if _owns_modal:
		_fit_panel()


func _fit_panel() -> void:
	if not _reading_card:
		SafeAreaLayout.fit_control(panel, SAFE_MARGIN, maximum_panel_size)
		return

	var viewport := get_viewport()
	var available := SafeAreaLayout.viewport_rect(viewport).size - SAFE_MARGIN * 2
	var pixel_scale := viewport.get_screen_transform().get_scale().abs().x
	var target_scale := 1.0 if available.aspect() < 1.25 else 0.8
	var factor := clampf(target_scale / maxf(0.1, pixel_scale), 1.0, 2.5)
	available /= factor
	var illustrated := image_view.visible
	var side_by_side := illustrated and available.x >= 590.0 and available.y >= 310.0
	contents.vertical = not side_by_side
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER if side_by_side else Control.SIZE_FILL
	if illustrated:
		var image_height := minf(224.0, available.y * 0.42)
		image_view.custom_minimum_size = Vector2(196, 270) if side_by_side else Vector2(0, image_height)

	var width := 662.0
	if illustrated:
		width = 676.0 if side_by_side else 460.0
	var title_size := 28 if not illustrated and available.x < 550.0 else 33
	if title_label.get_theme_font_size("font_size") != title_size:
		title_label.add_theme_font_size_override("font_size", title_size)
	var frame_height := panel.get_theme_stylebox("panel").get_minimum_size().y
	frame_height += margin.get_theme_constant("margin_top") + margin.get_theme_constant("margin_bottom")
	frame_height += column.get_theme_constant("separation") + footer.get_combined_minimum_size().y
	var height := contents.get_combined_minimum_size().y + frame_height
	SafeAreaLayout.fit_control(panel, SAFE_MARGIN, Vector2(width, height).min(available))
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2.ONE * factor


func open_content(data: InspectionData, source: Node) -> bool:
	if data == null or not DialogueManager.begin_inspection(source, self):
		return false
	_owns_modal = true
	var focus := get_viewport().gui_get_focus_owner()
	_previous_focus = weakref(focus) if focus != null else null
	opened_frame = Engine.get_process_frames()
	title_label.text = data.title
	body_label.text = data.body
	image_view.texture = data.image
	image_view.visible = data.image != null
	if paper_texture == null:
		close_button.text = data.close_label
	if _reading_card:
		var illustrated := image_view.visible
		copy.theme_type_variation = &"ReadingCopy" if illustrated else &"ReadingPaper"
		title_label.theme_type_variation = &"Label" if illustrated else &"ReadingPaperTitle"
		body_label.theme_type_variation = &"RichTextLabel" if illustrated else &"ReadingPaperBody"
		veil.show()
	_fit_panel()
	panel.show()
	scroll.scroll_vertical = 0
	if _reading_card:
		close_button.grab_focus()
	else:
		scroll.grab_focus()
	return true


func _input(event: InputEvent) -> void:
	if not _owns_modal or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if Engine.get_process_frames() != opened_frame:
			close()
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
		var direction := 1 if event.is_action_pressed("ui_down") else -1
		scroll.scroll_vertical += direction * 90
		get_viewport().set_input_as_handled()


func close() -> void:
	if _owns_modal:
		DialogueManager.end_inspection()


func _on_closed() -> void:
	if not _owns_modal:
		return
	_owns_modal = false
	veil.hide()
	panel.hide()
	var focus := _previous_focus.get_ref() as Control if _previous_focus != null else null
	_previous_focus = null
	if is_instance_valid(focus) and focus.is_inside_tree() and focus.is_visible_in_tree():
		focus.grab_focus()


func _exit_tree() -> void:
	close()
