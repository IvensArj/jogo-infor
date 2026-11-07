class_name AudioSettings
extends CanvasLayer

var _previous_focus: WeakRef
var _sliders: Dictionary = {}
var _mutes: Dictionary = {}
var _values: Dictionary = {}
var _focus_controls: Array[Control] = []
var _syncing := false
@onready var screen: ColorRect = $Screen
@onready var column: VBoxContainer = $Screen/Center/Panel/Margin/Scroll/Column

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	screen.hide()
	var names := ["Geral", "Música", "Efeitos", "Ambiente", "Interface"]
	for index in range(AudioManager.BUSES.size()):
		var bus: StringName = AudioManager.BUSES[index]
		var label := Label.new()
		label.text = names[index]
		column.add_child(label)
		var row := HBoxContainer.new()
		column.add_child(row)
		var slider := HSlider.new()
		slider.custom_minimum_size = Vector2(120, 44)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.max_value = 100
		slider.step = 1
		row.add_child(slider)
		var value := Label.new()
		value.custom_minimum_size.x = 45
		row.add_child(value)
		var mute := CheckButton.new()
		mute.text = "Mudo"
		mute.custom_minimum_size.y = 44
		row.add_child(mute)
		_sliders[bus] = slider
		_mutes[bus] = mute
		_values[bus] = value
		_focus_controls.append(slider)
		_focus_controls.append(mute)
		slider.value_changed.connect(_volume_changed.bind(bus))
		mute.toggled.connect(_mute_changed.bind(bus))
	var defaults := Button.new()
	defaults.text = "Restaurar padrões"
	defaults.custom_minimum_size.y = 44
	column.add_child(defaults)
	defaults.pressed.connect(AudioManager.restore_defaults)
	_focus_controls.append(defaults)
	var close_button := Button.new()
	close_button.text = "Voltar"
	close_button.custom_minimum_size.y = 44
	column.add_child(close_button)
	close_button.pressed.connect(close)
	_focus_controls.append(close_button)
	for index in range(_focus_controls.size()):
		var control := _focus_controls[index]
		control.focus_neighbor_top = control.get_path_to(_focus_controls[(index - 1 + _focus_controls.size()) % _focus_controls.size()])
		control.focus_neighbor_bottom = control.get_path_to(_focus_controls[(index + 1) % _focus_controls.size()])
	AudioManager.settings_changed.connect(_sync)
	_sync()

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
	$Screen/Center/Panel/Margin/Scroll.custom_minimum_size = Vector2(minf(420, maxf(240, area.size.x / factor - 64)), minf(510, maxf(140, area.size.y / factor - 64)))

func open() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	_previous_focus = weakref(focus) if focus != null else null
	screen.show()
	_fit_panel()
	_sync()
	_sliders[&"Master"].grab_focus()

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
	_syncing = true
	for bus in AudioManager.BUSES:
		_sliders[bus].value = AudioManager.get_volume(bus) * 100.0
		_mutes[bus].button_pressed = bool(AudioManager.muted.get(bus, false))
		_values[bus].text = "%d%%" % roundi(AudioManager.get_volume(bus) * 100.0)
	_syncing = false

func _volume_changed(value: float, bus: StringName) -> void:
	if not _syncing:
		AudioManager.set_volume(bus, value / 100.0)

func _mute_changed(value: bool, bus: StringName) -> void:
	if not _syncing:
		AudioManager.set_muted(bus, value)
