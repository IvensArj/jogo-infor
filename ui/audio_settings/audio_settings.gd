class_name AudioSettings
extends CanvasLayer

const KEY_STEP := 5.0

var _previous_focus: WeakRef
var _sliders: Dictionary = {}
var _mutes: Dictionary = {}
var _values: Dictionary = {}
var _focus_controls: Array[Control] = []
@onready var screen: ColorRect = $Screen
@onready var column: VBoxContainer = %Column
@onready var _scroll: ScrollContainer = %Scroll

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	screen.hide()
	var names := ["Geral", "Música", "Efeitos", "Ambiente", "Interface"]
	var row_style := StyleBoxFlat.new()
	row_style.bg_color = Color(0.07, 0.12, 0.13)
	row_style.set_content_margin(SIDE_LEFT, 12.0)
	row_style.set_content_margin(SIDE_RIGHT, 12.0)
	row_style.set_content_margin(SIDE_TOP, 4.0)
	row_style.set_content_margin(SIDE_BOTTOM, 4.0)
	var selected := row_style.duplicate() as StyleBoxFlat
	selected.bg_color = Color(0.12, 0.23, 0.23)
	selected.border_color = Color(0.85, 0.65, 0.33)
	selected.set_border_width_all(2)
	for index in range(AudioManager.BUSES.size()):
		var bus: StringName = AudioManager.BUSES[index]
		_add_bus_row(bus, names[index], row_style, selected)
	var defaults: Button = %Defaults
	defaults.pressed.connect(AudioManager.restore_defaults)
	_focus_controls.append(defaults)
	var close_button: Button = %Close
	close_button.pressed.connect(close)
	_focus_controls.append(close_button)
	MenuNavigation.link_vertical(_focus_controls)
	defaults.focus_neighbor_right = defaults.get_path_to(close_button)
	close_button.focus_neighbor_left = close_button.get_path_to(defaults)
	defaults.focus_neighbor_bottom = defaults.get_path_to(_focus_controls.front())
	close_button.focus_neighbor_top = close_button.get_path_to(_focus_controls[-3])
	AudioManager.settings_changed.connect(_sync)
	_sync()


func _add_bus_row(bus: StringName, title: String, normal: StyleBox, selected: StyleBox) -> void:
	var row := PanelContainer.new()
	row.name = bus
	row.focus_mode = Control.FOCUS_ALL
	row.add_theme_stylebox_override(&"panel", normal)
	row.focus_entered.connect(row.add_theme_stylebox_override.bind(&"panel", selected))
	row.focus_exited.connect(row.add_theme_stylebox_override.bind(&"panel", normal))
	row.gui_input.connect(_on_bus_input.bind(bus))
	column.add_child(row)
	_focus_controls.append(row)

	var contents := VBoxContainer.new()
	contents.add_theme_constant_override(&"separation", 0)
	row.add_child(contents)
	var header := HBoxContainer.new()
	contents.add_child(header)
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override(&"font_size", 20)
	header.add_child(label)
	var mute := CheckButton.new()
	mute.text = "Mudo"
	mute.focus_mode = Control.FOCUS_NONE
	mute.custom_minimum_size.y = 36
	mute.add_theme_font_size_override(&"font_size", 16)
	header.add_child(mute)

	var level := HBoxContainer.new()
	contents.add_child(level)
	var slider := HSlider.new()
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(100, 30)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.max_value = 100
	slider.step = 1
	level.add_child(slider)
	var value := Label.new()
	value.custom_minimum_size.x = 54
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_font_size_override(&"font_size", 17)
	level.add_child(value)

	_sliders[bus] = slider
	_mutes[bus] = mute
	_values[bus] = value
	slider.value_changed.connect(_volume_changed.bind(bus))
	mute.toggled.connect(_mute_changed.bind(bus))
	slider.gui_input.connect(_focus_clicked_row.bind(row))
	mute.gui_input.connect(_focus_clicked_row.bind(row))


func _focus_clicked_row(event: InputEvent, row: Control) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		row.grab_focus()


func _on_bus_input(event: InputEvent, bus: StringName) -> void:
	var slider: HSlider = _sliders[bus]
	if event.is_action_pressed(&"ui_left", true):
		slider.value -= KEY_STEP
	elif event.is_action_pressed(&"ui_right", true):
		slider.value += KEY_STEP
	elif event.is_action_pressed(&"ui_accept"):
		var mute: CheckButton = _mutes[bus]
		mute.button_pressed = not mute.button_pressed
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if screen.visible:
		_fit_panel()

func _fit_panel() -> void:
	SafeAreaLayout.fit_control($Screen/Center)
	var area := SafeAreaLayout.viewport_rect(get_viewport())
	# O projeto expande um canvas lógico amplo no retrato. Compensar a
	# redução da janela mantém texto e alvos touch legíveis em pixels reais.
	var screen_scale := get_viewport().get_screen_transform().get_scale().abs()
	var factor := maxf(1.0, 1.0 / maxf(0.1, minf(screen_scale.x, screen_scale.y)))
	var panel: PanelContainer = $Screen/Center/Panel
	panel.scale = Vector2.ONE * factor
	panel.pivot_offset = panel.size * 0.5
	_scroll.custom_minimum_size = Vector2(minf(460, maxf(240, area.size.x / factor - 64)), minf(402, maxf(140, area.size.y / factor - 215)))

func open() -> void:
	if screen.visible:
		return
	var focus := get_viewport().gui_get_focus_owner()
	_previous_focus = weakref(focus) if focus != null else null
	screen.show()
	_fit_panel()
	_sync()
	_focus_controls.front().grab_focus()

func close() -> void:
	if not screen.visible:
		return
	screen.hide()
	AudioManager.save_settings()
	var focus: Control = _previous_focus.get_ref() if _previous_focus != null else null
	if is_instance_valid(focus) and focus.is_inside_tree() and focus.is_visible_in_tree():
		focus.grab_focus()
	_previous_focus = null

func _input(event: InputEvent) -> void:
	if screen.visible and not event.is_echo() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		close()

func _sync() -> void:
	for bus in AudioManager.BUSES:
		var volume := AudioManager.get_volume(bus) * 100.0
		_sliders[bus].set_value_no_signal(volume)
		_mutes[bus].set_pressed_no_signal(bool(AudioManager.muted.get(bus, false)))
		_values[bus].text = "%d%%" % roundi(volume)

func _volume_changed(value: float, bus: StringName) -> void:
	AudioManager.set_volume(bus, value / 100.0)

func _mute_changed(value: bool, bus: StringName) -> void:
	AudioManager.set_muted(bus, value)
