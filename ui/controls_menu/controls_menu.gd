extends CanvasLayer

const TOUCH_LAYOUT := preload("res://ui/touch_controls/touch_controls_layout.tscn")
const DEVICES := ["keyboard", "controller", "mobile"]
const TITLES := {
	&"move": "Mover",
	&"run": "Correr",
	&"crouch": "Agachar",
	&"grab": "Agarrar e arrastar",
	&"jump": "Pular",
	&"dash": "Dash",
	&"interact": "Interagir",
	&"pause": "Pausar",
}

@onready var screen: Control = $Screen
@onready var _page: VBoxContainer = %Page
@onready var _header: BoxContainer = %Header
@onready var _diagram: Control = %Diagram
@onready var _footer: BoxContainer = %Footer
@onready var _tabs: Array[Button] = [%Keyboard, %Controller, %Touch]
@onready var _back: Button = %Back
@onready var _combo: Label = %Combo

var _previous_focus: WeakRef
var _touch_buttons: Dictionary
var _device := "keyboard"


func _ready() -> void:
	_touch_buttons = _read_touch_buttons()
	for index in _tabs.size():
		var tab := _tabs[index]
		tab.pressed.connect(_show_device.bind(DEVICES[index]))
		tab.focus_neighbor_left = tab.get_path_to(_tabs[posmod(index - 1, _tabs.size())])
		tab.focus_neighbor_right = tab.get_path_to(_tabs[(index + 1) % _tabs.size()])
		tab.focus_neighbor_top = tab.get_path_to(_back)
		tab.focus_neighbor_bottom = tab.focus_neighbor_top
	_back.pressed.connect(close)
	var focus_order: Array[Button] = [_tabs[0], _tabs[1], _tabs[2], _back]
	for index in focus_order.size():
		var control := focus_order[index]
		control.focus_previous = control.get_path_to(focus_order[posmod(index - 1, focus_order.size())])
		control.focus_next = control.get_path_to(focus_order[(index + 1) % focus_order.size()])
	_back.focus_neighbor_left = NodePath(".")
	_back.focus_neighbor_right = NodePath(".")
	InputDeviceManager.presentation_changed.connect(_refresh_controller)
	get_viewport().size_changed.connect(_fit_page)
	_page.resized.connect(_position_page)


func open() -> void:
	if screen.visible:
		return
	var focus := get_viewport().gui_get_focus_owner()
	_previous_focus = weakref(focus) if focus != null else null
	screen.show()
	_show_device(InputDeviceManager.current_device)
	_fit_page()
	_tabs[DEVICES.find(_device)].grab_focus()


func close() -> void:
	if not screen.visible:
		return
	screen.hide()
	var focus := _previous_focus.get_ref() as Control if _previous_focus != null else null
	_previous_focus = null
	if is_instance_valid(focus) and focus.is_visible_in_tree():
		focus.grab_focus()


func _input(event: InputEvent) -> void:
	if screen.visible and not event.is_echo() and (
		event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")
	):
		get_viewport().set_input_as_handled()
		close()


func _show_device(device: String) -> void:
	_device = device
	var selected := _tabs[DEVICES.find(device)]
	for tab in _tabs:
		tab.set_pressed_no_signal(tab == selected)
	_back.focus_neighbor_top = _back.get_path_to(selected)
	_back.focus_neighbor_bottom = _back.focus_neighbor_top
	var layout := InputDeviceManager.get_controller_layout()
	var bindings := {
		&"move": _movement_binding(),
	}
	for action: StringName in TITLES:
		if action != &"move":
			bindings[action] = " / ".join(_bindings(action))
	_diagram.show_device(device, layout, TITLES, bindings, _touch_buttons)
	var crouch := _bindings(&"crouch")
	var jump := _bindings(&"jump")
	_combo.text = "Segure %s e pressione %s" % [crouch[0], jump[0]] if not crouch.is_empty() and not jump.is_empty() else ""
	_footer.get_node("Combination").visible = not _combo.text.is_empty()


func _refresh_controller() -> void:
	if screen.visible and _device == "controller":
		_show_device(_device)


func _bindings(action: StringName) -> PackedStringArray:
	if _device == "mobile":
		var button: Dictionary = _touch_buttons.get(action, {})
		return PackedStringArray([button.caption]) if not button.is_empty() else PackedStringArray()
	var bindings := PackedStringArray()
	for event in InputMap.action_get_events(action):
		var label := _binding_label(event)
		if not label.is_empty() and not bindings.has(label):
			bindings.append(label)
	return bindings


func _binding_label(event: InputEvent) -> String:
	if _device == "controller":
		if event is InputEventJoypadMotion:
			if event.axis == JOY_AXIS_LEFT_X:
				return "Analógico E " + ("←" if event.axis_value < 0 else "→")
			if event.axis == JOY_AXIS_LEFT_Y:
				return "Analógico E " + ("↑" if event.axis_value < 0 else "↓")
		if event is InputEventJoypadButton:
			match event.button_index:
				JOY_BUTTON_DPAD_LEFT: return "Direcional ←"
				JOY_BUTTON_DPAD_RIGHT: return "Direcional →"
				JOY_BUTTON_DPAD_UP: return "Direcional ↑"
				JOY_BUTTON_DPAD_DOWN: return "Direcional ↓"
	var glyph := InputGlyphResolver.describe_event(event, _device, InputDeviceManager.get_controller_layout())
	var label: String = glyph.get("text", "")
	return InputBadge.KEY_LABELS.get(label, label)


func _movement_binding() -> String:
	var left := _bindings(&"move_left")
	var right := _bindings(&"move_right")
	if left.size() != right.size():
		return " / ".join(left + right)
	var alternatives := PackedStringArray()
	for index in left.size():
		var a := left[index]
		var b := right[index]
		if a.ends_with(" ←") and b.ends_with(" →") and a.get_slice(" ←", 0) == b.get_slice(" →", 0):
			alternatives.append(a.get_slice(" ←", 0) + " ↔")
		else:
			var separator := "  " if _device == "mobile" else " / "
			alternatives.append(a + separator + b)
	return "   ·   ".join(alternatives)


func _read_touch_buttons() -> Dictionary:
	var buttons := {}
	var state := TOUCH_LAYOUT.get_state()
	for index in state.get_node_count():
		var properties := {}
		for property_index in state.get_node_property_count(index):
			var key := state.get_node_property_name(index, property_index)
			if key in [&"action", &"caption", &"position"]:
				properties[key] = state.get_node_property_value(index, property_index)
		if properties.has(&"action"):
			buttons[properties.action] = properties
	return buttons


func _fit_page() -> void:
	if not screen.visible:
		return
	var area := SafeAreaLayout.viewport_rect(get_viewport())
	var compact := area.size.aspect() < 1.25
	_header.vertical = compact
	_footer.vertical = compact
	var button_height := 60.0 if compact else 46.0
	for tab in _tabs:
		tab.custom_minimum_size.y = button_height
	_back.custom_minimum_size.y = button_height
	_diagram.set_compact(compact)
	_page.reset_size()
	_position_page()


func _position_page() -> void:
	if not screen.visible:
		return
	var area := SafeAreaLayout.viewport_rect(get_viewport())
	var fit := (area.size * Vector2(0.91, 0.92)) / _page.size.max(Vector2.ONE)
	var pixel_scale := get_viewport().get_screen_transform().get_scale().abs()
	var scale_limit := maxf(1.0, 1.0 / maxf(0.1, minf(pixel_scale.x, pixel_scale.y)))
	var factor := minf(scale_limit, minf(fit.x, fit.y))
	_page.scale = Vector2.ONE * factor
	_page.position = area.get_center() - _page.size * factor * 0.5
