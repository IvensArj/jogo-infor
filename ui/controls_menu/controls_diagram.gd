extends Control

const ART_SIZE := Vector2(580, 330)
const WIDE_SIZE := Vector2(1140, 352)
const COMPACT_SIZE := Vector2(580, 563)
const GOLD := Color("#e0ba73")
const INK := Color("#f5ead1")
const LINE := Color("#7099a4")
const FAINT := Color("#36545e")
const SHELL := Color("#183039")
const WELL := Color("#0d202b")
const CHIP := Color("#24424b")
const KEY_ROWS := [
	["Esc", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "−"],
	["Tab", "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P"],
	["Caps", "A", "S", "D", "F", "G", "H", "J", "K", "L"],
]
const LEFT_ACTIONS := {
	"keyboard": [&"pause", &"move", &"run", &"grab"],
	"controller": [&"grab", &"move", &"crouch"],
	"mobile": [&"move", &"grab", &"run"],
}
const RIGHT_ACTIONS := {
	"keyboard": [&"interact", &"dash", &"crouch", &"jump"],
	"controller": [&"pause", &"run", &"dash", &"interact", &"jump"],
	"mobile": [&"pause", &"dash", &"interact", &"crouch", &"jump"],
}
const COMPACT_ACTIONS := [
	&"move", &"run", &"crouch", &"grab",
	&"jump", &"dash", &"interact", &"pause",
]
const LEFT_TRIGGER := Vector2(174, 66)
const RIGHT_TRIGGER := Vector2(406, 66)
const RIGHT_BUMPER := Vector2(426, 99)
const MENU_BUTTON := Vector2(305, 112)
const DIRECTION_PAD := Vector2(149, 153)
const FACE_BUTTONS := Vector2(442, 156)
const GAMEPAD_EDGE := [
	Vector2(122, 96), Vector2(158, 70), Vector2(210, 68), Vector2(370, 68),
	Vector2(422, 70), Vector2(458, 96), Vector2(482, 129), Vector2(510, 212),
	Vector2(513, 255), Vector2(500, 277), Vector2(478, 282), Vector2(449, 266),
	Vector2(402, 228), Vector2(365, 224), Vector2(215, 224), Vector2(178, 228),
	Vector2(131, 266), Vector2(102, 282), Vector2(80, 277), Vector2(67, 255),
	Vector2(70, 212), Vector2(98, 129),
]

var _device := "keyboard"
var _controller_layout := "xbox"
var _titles: Dictionary
var _bindings: Dictionary
var _touch_buttons: Dictionary
var _active_keys: Dictionary
var _compact := false


func show_device(device: String, layout: String, titles: Dictionary, bindings: Dictionary, touch_buttons: Dictionary) -> void:
	_device = device
	_controller_layout = layout
	_titles = titles
	_bindings = bindings
	_touch_buttons = touch_buttons
	_active_keys.clear()
	if device == "keyboard":
		for binding: String in bindings.values():
			for key in binding.replace("·", "/").split("/", false):
				_active_keys[key.strip_edges()] = true
	queue_redraw()


func set_compact(compact: bool) -> void:
	_compact = compact
	custom_minimum_size = COMPACT_SIZE if compact else WIDE_SIZE
	queue_redraw()


func _draw() -> void:
	if _titles.is_empty():
		return
	var art_origin := Vector2((size.x - ART_SIZE.x) * 0.5, 10.0)
	draw_set_transform(art_origin)
	_draw_grid()
	if not _compact and _device != "controller":
		_draw_leaders(-1, LEFT_ACTIONS[_device].size())
		_draw_leaders(1, RIGHT_ACTIONS[_device].size())
	match _device:
		"keyboard": _draw_keyboard()
		"controller": _draw_gamepad()
		"mobile": _draw_touchscreen()
	draw_set_transform(Vector2.ZERO)
	_draw_callouts(LEFT_ACTIONS[_device], RIGHT_ACTIONS[_device])


func _draw_grid() -> void:
	var frame := Rect2(0, 0, ART_SIZE.x, ART_SIZE.y)
	draw_rect(frame, Color("#102a37"))
	for x in range(18, int(ART_SIZE.x), 24):
		draw_line(Vector2(x, 1), Vector2(x, ART_SIZE.y - 1), Color(FAINT, 0.4), 1)
	for y in range(22, int(ART_SIZE.y), 24):
		draw_line(Vector2(1, y), Vector2(ART_SIZE.x - 1, y), Color(FAINT, 0.4), 1)
	draw_rect(frame, FAINT, false, 1)
	for corner in [Vector2.ZERO, Vector2(ART_SIZE.x, 0), Vector2(0, ART_SIZE.y), ART_SIZE]:
		var direction: Vector2 = (ART_SIZE * 0.5 - corner).sign()
		draw_polyline(PackedVector2Array([
			corner + Vector2(14 * direction.x, 0), corner, corner + Vector2(0, 14 * direction.y)
		]), LINE, 2, true)


func _draw_leaders(side: int, count: int) -> void:
	var edge := 0.0 if side < 0 else ART_SIZE.x
	var outer := edge + 46.0 * side
	for index in count:
		var y := _row_center(index, count)
		var inner_y := lerpf(101, 237, float(index) / float(count - 1))
		var elbow := edge - 12.0 * side
		draw_polyline(PackedVector2Array([
			Vector2(outer, y), Vector2(elbow, y), Vector2(elbow - absf(y - inner_y) * side, inner_y),
			Vector2(75.0 if side < 0 else ART_SIZE.x - 75.0, inner_y)
		]), Color(LINE, 0.73), 1.3, true)
		draw_circle(Vector2(outer, y), 2.7, GOLD, true, -1, true)


func _row_center(index: int, count: int) -> float:
	return lerpf(36, 294, float(index) / float(count - 1))


func _draw_callouts(left: Array, right: Array) -> void:
	var font := get_theme_default_font()
	if _compact:
		for index in COMPACT_ACTIONS.size():
			var x := 8.0 + floorf(index / 4.0) * (size.x * 0.5)
			_draw_callout(font, COMPACT_ACTIONS[index], x, 371.0 + (index % 4) * 54.0, size.x * 0.5 - 16, false)
		return
	var width := (size.x - ART_SIZE.x) * 0.5 - 62
	for index in left.size():
		_draw_callout(font, left[index], 0, 10 + _row_center(index, left.size()), width, true)
	for index in right.size():
		_draw_callout(font, right[index], size.x - width, 10 + _row_center(index, right.size()), width, false)


func _draw_callout(font: Font, action: StringName, x: float, y: float, width: float, align_right: bool) -> void:
	var alignment := HORIZONTAL_ALIGNMENT_RIGHT if align_right else HORIZONTAL_ALIGNMENT_LEFT
	var binding: String = _bindings[action]
	if binding.is_empty():
		binding = "Sem atalho"
	var display_size := 18 if font.get_string_size(binding, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x <= width else 15
	draw_string(font, Vector2(x, y - 5), _titles[action], alignment, width, 23, INK)
	draw_string(font, Vector2(x, y + 20), binding, alignment, width, display_size, GOLD)


func _draw_keyboard() -> void:
	var deck := Rect2(36, 76, 508, 180)
	_panel(deck, 11, SHELL, LINE, 2)
	draw_line(Vector2(50, 246), Vector2(530, 246), FAINT, 1, true)
	for row in KEY_ROWS.size():
		for column in KEY_ROWS[row].size():
			var key: String = KEY_ROWS[row][column]
			var rect := Rect2(53 + row * 8 + column * 39, 94 + row * 35, 34, 29)
			_draw_key(rect, key)
	_draw_key(Rect2(52, 199, 58, 31), "Shift")
	_draw_key(Rect2(116, 199, 40, 31), "Ctrl")
	_draw_key(Rect2(162, 199, 215, 31), "Espaço")
	_draw_key(Rect2(414, 198, 33, 32), "←")
	_draw_key(Rect2(451, 181, 33, 23), "↑")
	_draw_key(Rect2(451, 208, 33, 22), "↓")
	_draw_key(Rect2(488, 198, 34, 32), "→")


func _draw_key(rect: Rect2, label: String) -> void:
	var in_use := _active_keys.has(label)
	_panel(rect, 3, CHIP if in_use else WELL, GOLD if in_use else FAINT, 1)
	_center_text(label, rect.get_center(), 13, GOLD if in_use else LINE)


func _draw_gamepad() -> void:
	var curve := Curve2D.new()
	for index in GAMEPAD_EDGE.size():
		var point: Vector2 = GAMEPAD_EDGE[index]
		var tangent: Vector2 = (GAMEPAD_EDGE[(index + 1) % GAMEPAD_EDGE.size()] - GAMEPAD_EDGE[posmod(index - 1, GAMEPAD_EDGE.size())]) * 0.15
		curve.add_point(point, -tangent, tangent)
	curve.add_point(curve.get_point_position(0), curve.get_point_in(0), curve.get_point_out(0))
	var outline := curve.tessellate()
	draw_colored_polygon(outline, SHELL)
	draw_polyline(outline, LINE, 2.2, true)
	if not _compact:
		_draw_gamepad_leaders()
	_draw_gamepad_key(LEFT_TRIGGER, Vector2(70, 28), _bindings[&"grab"])
	_draw_gamepad_key(RIGHT_TRIGGER, Vector2(70, 28), _bindings[&"run"])
	_draw_gamepad_key(RIGHT_BUMPER, Vector2(52, 26), _bindings[&"dash"])
	_draw_gamepad_key(Vector2(154, 99), Vector2(52, 26), "", false)
	_draw_gamepad_key(MENU_BUTTON, Vector2(76, 28), _bindings[&"pause"])

	for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var active: bool = direction != Vector2.UP
		var center: Vector2 = DIRECTION_PAD + direction * 20
		_panel(Rect2(center - Vector2(9, 9), Vector2(18, 18)), 3, WELL, GOLD if active else FAINT, 1)
	draw_circle(DIRECTION_PAD, 5, FAINT, true, -1, true)
	_draw_stick(Vector2(226, 187), "↔", true)
	_draw_stick(Vector2(354, 187), "", false)
	var button_order := [JOY_BUTTON_Y, JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_X]
	var directions := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
	for index in button_order.size():
		var event := InputEventJoypadButton.new()
		event.button_index = button_order[index]
		var glyph := InputGlyphResolver.describe_event(event, "controller", _controller_layout)
		var active := InputMap.event_is_action(event, &"jump") or InputMap.event_is_action(event, &"interact")
		_draw_round_button(FACE_BUTTONS + directions[index] * 24, 10, glyph.text, active, 13)


func _draw_gamepad_leaders() -> void:
	_gamepad_leader(-46, 36, 136, LEFT_TRIGGER)
	_gamepad_leader(-46, 165, 107, DIRECTION_PAD + Vector2.LEFT * 20)
	_gamepad_leader(-46, 294, 110, DIRECTION_PAD + Vector2.DOWN * 20)
	draw_polyline(PackedVector2Array([
		Vector2(626, 36), Vector2(MENU_BUTTON.x, 36), MENU_BUTTON,
	]), Color(LINE, 0.73), 1.3, true)
	draw_circle(Vector2(626, 36), 2.7, GOLD, true, -1, true)
	_gamepad_leader(626, _row_center(1, 5), 473, RIGHT_TRIGGER)
	_gamepad_leader(626, _row_center(2, 5), 474, RIGHT_BUMPER)
	_gamepad_leader(626, _row_center(3, 5), 491, FACE_BUTTONS + Vector2.UP * 24)
	_gamepad_leader(626, _row_center(4, 5), 511, FACE_BUTTONS + Vector2.DOWN * 24)


func _gamepad_leader(start_x: float, y: float, elbow: float, target: Vector2) -> void:
	var initial_x := 35.0 if start_x < 0 else ART_SIZE.x - 35.0
	draw_polyline(PackedVector2Array([
		Vector2(start_x, y), Vector2(initial_x, y), Vector2(elbow, target.y), target,
	]), Color(LINE, 0.73), 1.3, true)
	draw_circle(Vector2(start_x, y), 2.7, GOLD, true, -1, true)


func _draw_gamepad_key(center: Vector2, extent: Vector2, label: String, active := true) -> void:
	_panel(Rect2(center - extent * 0.5, extent), 9, WELL, GOLD if active else FAINT, 1)
	_center_text(label, center, 14, GOLD)


func _draw_stick(center: Vector2, label: String, active: bool) -> void:
	draw_circle(center, 26, FAINT, false, 1.4, true)
	_draw_round_button(center, 19, label, active, 14)


func _draw_touchscreen() -> void:
	var screen_rect := Rect2(58, 36, 464, 261)
	_panel(screen_rect.grow(10), 25, SHELL, LINE, 2)
	_panel(screen_rect, 16, WELL, FAINT, 1)
	for button: Dictionary in _touch_buttons.values():
		var position: Vector2 = button.get("position", Vector2.ZERO)
		var center := screen_rect.position + position / Vector2(1152, 648) * screen_rect.size
		var label: String = button.caption
		_draw_round_button(center, 24, label, true, 11 if label.length() > 1 else 17)
	draw_line(Vector2(264, 286), Vector2(316, 286), LINE, 2, true)


func _draw_round_button(center: Vector2, radius: float, label: String, active: bool, font_size: int) -> void:
	draw_circle(center, radius, CHIP if active else WELL, true, -1, true)
	draw_circle(center, radius, GOLD if active else LINE, false, 1.2, true)
	_center_text(label, center, font_size, GOLD if active else LINE)


func _center_text(value: String, center: Vector2, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	var bounds := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var baseline := (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	draw_string(font, center + Vector2(-bounds.x * 0.5, baseline), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _panel(rect: Rect2, radius: int, fill: Color, stroke: Color, stroke_width: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = stroke
	style.set_border_width_all(stroke_width)
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)
