@tool
extends CanvasLayer

@export_group("Layout compartilhado")
## No padrão, posição e escala dos nós são a fonte de verdade.
@export var automatic_layout: bool = false
@export var layout_reference_size: Vector2 = Vector2(1152, 648)
@export_group("Layout automático opcional")
@export_range(56.0, 140.0, 1.0) var button_size: float = 84.0
@export_range(1.0, 1.5, 0.05) var jump_size_multiplier: float = 1.2
@export_range(0.6, 1.5, 0.05) var direction_size_multiplier: float = 1.0
@export_range(8.0, 64.0, 1.0) var margin: float = 24.0
@export_range(16.0, 48.0, 1.0) var spacing: float = 24.0
@export var directions_offset: Vector2 = Vector2.ZERO
@export var actions_offset: Vector2 = Vector2.ZERO
@export var pause_offset: Vector2 = Vector2.ZERO
@export_group("Aparência e área segura")
@export_range(0.2, 1.0, 0.05) var opacity: float = 1.0
@export var respect_safe_area: bool = true
@export_group("Prévia no editor")
@export var editor_show_background: bool = true
@export var editor_background_position: Vector2 = Vector2.ZERO
@export var editor_preview_visible: bool = true
@export_group("Desenvolvimento")
@export var show_debug_values: bool = true

@onready var buttons_root: Node2D = $Controls
var buttons: Dictionary = {}
var _actor: Node2D
var _interactor: Interactor
var _scene: Node
var _active: bool = false
var _focused: bool = true
var _captures: Dictionary = {}
var _authored_transforms: Dictionary = {}
var _authored_modulate: Color
var _editor_background: Node2D
var _editor_geometry: Array = []
var _movement_contacts: Dictionary = {}
var _mouse_captured: bool = false
var _last_active_frame: int = -1
var _last_layout: Rect2
var _layout_settings: Array = []


func _ready() -> void:
	_authored_modulate = buttons_root.modulate
	if not Engine.is_editor_hint():
		process_mode = Node.PROCESS_MODE_ALWAYS
		buttons_root.hide()
	var controls: Array[Node] = $Controls/DirectionButtons.get_children()
	controls.append_array($Controls/ActionButtons.get_children())
	controls.append($Controls/PauseButton)
	for button: TouchActionButton in controls:
		buttons[button.input_action] = button
		_authored_transforms[button.input_action] = button.global_transform
		if not Engine.is_editor_hint():
			button.contacts_cleared.connect(_forget_component)
	if Engine.is_editor_hint():
		return
	# F6 nesta mesma cena abre o laboratório; a instância do autoload é única.
	if get_parent() == get_tree().root:
		if OS.is_debug_build():
			InputDeviceManager.set_touch_test_mode(true)
		get_tree().change_scene_to_file.call_deferred("res://scenes/levels/systems_test_entry.tscn")
		set_process(false)
		set_process_input(false)
		return
	# Este sinal precede _input: uma interface pode consumir o release na árvore.
	# Só libera contatos existentes; nunca inicia ações nem chama flush da fila.
	get_window().window_input.connect(_on_window_input)
	InputDeviceManager.presentation_changed.connect(refresh_context)
	DialogueManager.dialogue_started.connect(refresh_context)
	DialogueManager.dialogue_finished.connect(refresh_context)
	DialogueManager.inspection_started.connect(refresh_context)
	DialogueManager.inspection_finished.connect(refresh_context)
	get_tree().scene_changed.connect(refresh_context)
	get_viewport().size_changed.connect(_layout)
	visibility_changed.connect(refresh_context)
	_layout()
	refresh_context()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		buttons_root.visible = editor_preview_visible
		_update_editor_background()
		var geometry: Array = []
		for button: TouchActionButton in buttons.values():
			geometry.append([button.global_transform, button.base_diameter, button.touch_padding])
		if geometry != _editor_geometry:
			_editor_geometry = geometry
			update_configuration_warnings()
		# Nunca grave transformações calculadas sobre os nós editáveis.
		return
	refresh_context()
	if _safe_rect() != _last_layout or _settings() != _layout_settings:
		_layout()
	$Controls/Diagnostics.visible = _active and show_debug_values and InputDeviceManager.touch_test_mode
	if $Controls/Diagnostics.visible:
		var held: Array[String] = []
		for action: StringName in buttons:
			if buttons[action].is_pressed():
				held.append(str(action))
		$Controls/Diagnostics.text = "Touch: " + (", ".join(held) if not held.is_empty() else "neutro")


func refresh_context() -> void:
	if Engine.is_editor_hint() or not is_node_ready():
		return
	var scene := get_tree().current_scene
	var actor := get_tree().get_first_node_in_group("Player") as Node2D
	if not GameplayContext.is_live(actor) or scene == null or not (actor == scene or scene.is_ancestor_of(actor)):
		actor = null
	if actor != _actor or scene != _scene:
		release_all()
		_bind_actor(actor)
		_scene = scene
	var should_show := (
		visible and _focused and actor != null and InputDeviceManager.wants_touch_controls()
		and not get_tree().paused and not SaveManager.is_loading()
		and not DialogueManager.blocks_interaction() and not GameplayContext.controls_blocked(actor)
	)
	if should_show != _active:
		if not should_show:
			release_all()
		_active = should_show
		buttons_root.visible = _active
	if _active:
		_last_active_frame = Engine.get_process_frames()
		_update_movement_buttons()
		_update_interaction()


func _update_movement_buttons() -> void:
	var has_action_filter := _actor.has_method("has_touch_action")
	for action: StringName in [&"move_left", &"move_right", &"jump", &"run", &"dash", &"crouch", &"grab"]:
		var available: bool = _actor.has_touch_action(action) if has_action_filter else action != &"run"
		buttons[action].set_available(available)


func _bind_actor(actor: Node2D) -> void:
	if is_instance_valid(_interactor) and _interactor.target_changed.is_connected(_on_target_changed):
		_interactor.target_changed.disconnect(_on_target_changed)
	if is_instance_valid(_actor) and _actor.tree_exiting.is_connected(_on_actor_exiting):
		_actor.tree_exiting.disconnect(_on_actor_exiting)
	_actor = actor
	_interactor = null
	if actor == null:
		return
	_actor.tree_exiting.connect(_on_actor_exiting)
	for candidate in get_tree().get_nodes_in_group("input_interactors"):
		if actor.is_ancestor_of(candidate):
			_interactor = candidate as Interactor
			_interactor.target_changed.connect(_on_target_changed)
			break


func _on_actor_exiting() -> void:
	release_all()
	buttons_root.hide()
	_active = false


func _on_target_changed(_target: Interactable) -> void:
	_update_interaction()


func _update_interaction() -> void:
	var has_target := is_instance_valid(_interactor) and _interactor.interaction_enabled and GameplayContext.is_live(_interactor.current_target)
	buttons[&"interact"].set_available(has_target)


func release_all() -> void:
	if Engine.is_editor_hint():
		return
	# Mantém a posse de contatos antigos apenas para consumir seus arrastes.
	# Um novo press com o mesmo índice inicia outra vida de toque.
	for contact: Vector2i in _captures:
		_captures[contact] = null
	_movement_contacts.clear()
	for button: TouchActionButton in buttons.values():
		if is_instance_valid(button):
			button.release_touch()


func _release_finger(index: int, device: int = 0) -> void:
	var key := Vector2i(device, index)
	var component: Variant = _captures.get(key)
	_captures.erase(key)
	_movement_contacts.erase(key)
	if is_instance_valid(component):
		component.end_touch(key)


func _forget_component(component: TouchActionButton) -> void:
	for key: Vector2i in _captures:
		if _captures[key] == component:
			_captures[key] = null
			_movement_contacts.erase(key)


func _on_window_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (event.canceled or not event.pressed):
		var key := Vector2i(event.device, event.index)
		if _captures.has(key):
			var component: Variant = _captures[key]
			# Mantém um marcador até _input consumir este release. Caso outra UI
			# o consuma primeiro, o próximo press substitui o marcador sem ação.
			_captures[key] = null
			_movement_contacts.erase(key)
			if is_instance_valid(component):
				component.end_touch(key)


func guard_input(event: InputEvent) -> void:
	# Um único receptor inicia, move e encerra cada contato. Botões não recebem
	# _input e não há captura nativa paralela ou dependência da ordem dos filhos.
	if event is InputEventScreenTouch:
		if event.device == InputEvent.DEVICE_ID_EMULATION and not InputDeviceManager.touch_test_mode:
			return
		if event.index < 0:
			return
		var key := Vector2i(event.device, event.index)
		if event.canceled:
			if _captures.has(key):
				_release_finger(event.index, event.device)
			get_viewport().set_input_as_handled()
			return
		if event.pressed:
			var existing: Variant = _captures.get(key)
			if is_instance_valid(existing) and existing.has_touch(key):
				# Press duplicado na mesma vida de contato não recria a ação.
				get_viewport().set_input_as_handled()
				return
			_release_finger(event.index, event.device)
			InputDeviceManager.use_touch(event.device == InputEvent.DEVICE_ID_EMULATION)
			refresh_context()
			if not _active:
				return
			var component := _component_at(event.position)
			if component == null:
				return
			_captures[key] = component
			if component.input_action in [&"move_left", &"move_right"]:
				_movement_contacts[key] = true
			component.begin_touch(key)
			get_viewport().set_input_as_handled()
		elif _captures.has(key):
			_release_finger(event.index, event.device)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var key := Vector2i(event.device, event.index)
		if _captures.has(key):
			var current: Variant = _captures[key]
			if _active and _movement_contacts.has(key):
				var next := _direction_at(event.position)
				if current != next:
					_captures[key] = next
					if is_instance_valid(current):
						current.end_touch(key)
					if is_instance_valid(next):
						next.begin_touch(key)
			elif is_instance_valid(current) and not current.contains_point(event.position):
				# Sair de uma ação cancela só este contato, sem ativar a vizinha.
				_captures[key] = null
				current.end_touch(key)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouse:
		_guard_mouse(event)


func _guard_mouse(event: InputEventMouse) -> void:
	# Não confundir algum dedo capturado com a origem desta sequência de mouse.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_mouse_captured = _over_controls(event.position)
		var consume := _mouse_captured
		if not event.pressed:
			_mouse_captured = false
		if consume:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _mouse_captured:
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if not Engine.is_editor_hint():
		guard_input(event)


func _component_at(point: Vector2) -> Node2D:
	for button: TouchActionButton in buttons.values():
		if button.available and button.contains_point(point):
			return button
	return null


func _direction_at(point: Vector2) -> TouchActionButton:
	for action: StringName in [&"move_left", &"move_right"]:
		var button: TouchActionButton = buttons[action]
		if button.contains_point(point):
			return button
	return null


func _over_controls(point: Vector2) -> bool:
	return (_active or _last_active_frame == Engine.get_process_frames()) and _component_at(point) != null


func _notification(what: int) -> void:
	if Engine.is_editor_hint():
		return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_focused = false
		_mouse_captured = false
		if is_node_ready():
			release_all()
			refresh_context()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		_focused = true
		refresh_context()
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_PAUSED]:
		if is_node_ready():
			release_all()


func _update_editor_background() -> void:
	if editor_show_background and not is_instance_valid(_editor_background):
		# Ajuda visual sem owner: nunca é salva no HUD nem carregada no jogo.
		var packed := load("res://scenes/levels/systems_test_level.tscn") as PackedScene
		_editor_background = packed.instantiate() as Node2D
		add_child(_editor_background)
		move_child(_editor_background, 0)
	if is_instance_valid(_editor_background):
		_editor_background.visible = editor_show_background
		_editor_background.position = editor_background_position


func _safe_rect() -> Rect2:
	if Engine.is_editor_hint():
		return Rect2(Vector2.ZERO, layout_reference_size.max(Vector2(320, 180)))
	return SafeAreaLayout.viewport_rect(get_viewport()) if respect_safe_area else get_viewport().get_visible_rect()


func _settings() -> Array:
	var settings: Array = [automatic_layout, layout_reference_size, button_size, jump_size_multiplier, direction_size_multiplier, opacity, margin, spacing, directions_offset, actions_offset, pause_offset]
	for button: TouchActionButton in buttons.values():
		settings.append(Vector2(button.base_diameter, button.touch_padding))
		settings.append(button.screen_anchor)
	return settings


func _layout() -> void:
	if not is_node_ready():
		return
	release_all()
	_last_layout = _safe_rect()
	_layout_settings = _settings()
	if not automatic_layout:
		_layout_authored()
		return
	var normal_extent := 0.0
	for button: TouchActionButton in buttons.values():
		normal_extent = maxf(normal_extent, (0.5 + button.touch_padding / button.base_diameter) * button_size)
	var direction_extent := normal_extent * direction_size_multiplier
	var jump_extent := normal_extent * jump_size_multiplier
	var step := maxf(button_size, 2.0 * normal_extent) + spacing
	var direction_step := 2.0 * direction_extent + spacing
	var required := Vector2(2.0 * margin + 2.0 * direction_extent + direction_step + 2.0 * jump_extent + 2.45 * step + spacing, 2.0 * margin + 2.0 * jump_extent + 2.65 * step)
	var factor := minf(1.0, minf(_last_layout.size.x / required.x, _last_layout.size.y / required.y))
	var right: float = _last_layout.end.x - (margin + jump_extent) * factor
	var bottom: float = _last_layout.end.y - (margin + jump_extent) * factor
	var positions := {
		&"move_left": Vector2(_last_layout.position.x + (margin + direction_extent) * factor, _last_layout.end.y - (margin + direction_extent) * factor),
		&"move_right": Vector2(_last_layout.position.x + (margin + direction_extent + direction_step) * factor, _last_layout.end.y - (margin + direction_extent) * factor),
		&"jump": Vector2(right, bottom),
		&"run": Vector2(right - 2.4 * step * factor, bottom),
		&"crouch": Vector2(right - 1.2 * step * factor, bottom),
		&"dash": Vector2(right - 0.9 * step * factor, bottom - 1.1 * step * factor),
		&"interact": Vector2(right, bottom - 1.85 * step * factor),
		&"grab": Vector2(right - 2.25 * step * factor, bottom - 0.9 * step * factor),
		&"pause": Vector2(right, _last_layout.position.y + (margin + jump_extent) * factor)
	}
	for action: StringName in buttons:
		var button: TouchActionButton = buttons[action]
		var multiplier := jump_size_multiplier if action == &"jump" else 1.0
		if action in [&"move_left", &"move_right"]:
			multiplier = direction_size_multiplier
		button.scale = Vector2.ONE * button_size / button.base_diameter * multiplier * factor
		var offset := pause_offset if action == &"pause" else actions_offset
		if action in [&"move_left", &"move_right"]:
			offset = directions_offset
		var extent := (button.base_diameter * 0.5 + button.touch_padding) * button.scale.x
		button.position = _clamp_center(positions[action] + offset * factor, extent)
	_layout_diagnostics()


func _layout_diagnostics() -> void:
	$Controls/Diagnostics.position = Vector2(_last_layout.get_center().x - 220.0, _last_layout.end.y - 44.0)
	$Controls/Diagnostics.size = Vector2(440, 24)
	buttons_root.modulate = _authored_modulate * Color(1, 1, 1, opacity)


func _layout_authored() -> void:
	var reference := layout_reference_size.max(Vector2(1, 1))
	var factor := minf(1.0, minf(_last_layout.size.x / reference.x, _last_layout.size.y / reference.y))
	for action: StringName in buttons:
		var button: TouchActionButton = buttons[action]
		var authored: Transform2D = _authored_transforms[action]
		var anchor := button.screen_anchor.clamp(Vector2.ZERO, Vector2.ONE)
		var center := _last_layout.position + _last_layout.size * anchor + (authored.origin - reference * anchor) * factor
		var scale_value := authored.get_scale() * factor
		var extent := (button.base_diameter * 0.5 + button.touch_padding) * maxf(absf(scale_value.x), absf(scale_value.y))
		button.global_transform = Transform2D(authored.get_rotation(), scale_value, authored.get_skew(), _clamp_center(center, extent))
	_layout_diagnostics()


func _clamp_center(center: Vector2, extent: float) -> Vector2:
	return center.clamp(_last_layout.position + Vector2.ONE * extent, _last_layout.end - Vector2.ONE * extent)


func _exit_tree() -> void:
	release_all()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	var list: Array = buttons.values()
	for index in range(list.size()):
		var button: TouchActionButton = list[index]
		var radius := (button.base_diameter * 0.5 + button.touch_padding) * maxf(absf(button.global_scale.x), absf(button.global_scale.y))
		for other: TouchActionButton in list.slice(index + 1):
			var other_radius := (other.base_diameter * 0.5 + other.touch_padding) * maxf(absf(other.global_scale.x), absf(other.global_scale.y))
			if button.global_position.distance_to(other.global_position) < radius + other_radius - 0.1:
				warnings.append("Áreas de toque sobrepostas: %s / %s. Ajuste as posições na cena compartilhada." % [button.name, other.name])
	return warnings
