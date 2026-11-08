class_name ModularCamera2D
extends Camera2D

signal shot_changed(shot: CameraShot2D)
signal transition_finished
signal sequence_started(sequence: CameraSequence2D)
signal sequence_finished(sequence: CameraSequence2D, completed: bool)

@export_group("Acompanhamento")
@export var profile: CameraProfile2D
@export var target: Node2D
@export var default_shot: CameraShot2D
@export var phase_root: Node
## Compatibilidade com as cenas e ferramentas existentes.
@export var follow_speed: float = 8.0
@export var smooth_follow: bool = true
@export_group("Depuração")
@export var debug_draw: bool = false:
	set(value):
		debug_draw = value
		queue_redraw()

var active_zone: CameraZone2D
var active_shot: CameraShot2D
var active_sequence: CameraSequence2D
var desired_position: Vector2
var _follower := PlatformCameraFollow.new()
var _transition := CameraTransition2D.new()
var _base_bounds: Rect2
var _shown_bounds: Rect2
var _base_zoom: Vector2
var _requests: Dictionary = {}
var _next_handle: int = 1
var _previous_zone: CameraZone2D
var _selection: Node
var _initialized: bool = false
var _warned_target: bool = false

func _ready() -> void:
	add_to_group("game_cameras")
	process_physics_priority = 100
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	position_smoothing_enabled = false
	rotation_smoothing_enabled = false
	drag_horizontal_enabled = false
	drag_vertical_enabled = false
	offset = Vector2.ZERO
	_base_bounds = Rect2(Vector2(limit_left, limit_top), Vector2(float(limit_right) - limit_left, float(limit_bottom) - limit_top))
	_shown_bounds = _base_bounds
	_base_zoom = zoom
	# O controlador aplica os limites depois do blend, incluindo viewport e zoom.
	limit_left = -10000000
	limit_top = -10000000
	limit_right = 10000000
	limit_bottom = 10000000
	if profile == null:
		profile = CameraProfile2D.new()
	if phase_root == null:
		phase_root = GameplayContext.phase_root(self)
	get_target()
	snap_to_target()

func get_target() -> void:
	if _local_live(target):
		return
	var players: Array[Node2D] = []
	for node in get_tree().get_nodes_in_group("Player"):
		if node is Node2D and _local_live(node):
			players.append(node)
	set_target(players[0] if players.size() == 1 else null)
	if players.size() > 1 and not _warned_target:
		push_warning("Câmera: mais de um Player na fase; configure Target explicitamente.")
		_warned_target = true

func set_target(value: Node2D) -> void:
	if target == value:
		return
	if value != null and is_node_ready() and not _local_live(value):
		push_warning("Câmera: o alvo deve pertencer à fase.")
		return
	cancel_sequence()
	_initialized = false
	if is_instance_valid(target) and target.has_signal("camera_reposition_requested") and target.is_connected("camera_reposition_requested", snap_to_target):
		target.disconnect("camera_reposition_requested", snap_to_target)
	target = value
	_follower.initialized = false
	if is_instance_valid(target) and target.has_signal("camera_reposition_requested"):
		target.connect("camera_reposition_requested", snap_to_target)

func _bind_target_signal() -> void:
	if is_instance_valid(target) and target.has_signal("camera_reposition_requested") and not target.is_connected("camera_reposition_requested", snap_to_target):
		target.connect("camera_reposition_requested", snap_to_target)

func snap_to_target() -> void:
	if not is_node_ready() or not GameplayContext.is_live(target):
		return
	_bind_target_signal()
	if is_instance_valid(active_sequence):
		cancel_sequence()
	active_zone = null
	_follower.reset(target)
	_initialized = false
	_evaluate(0.0, true)
	reset_smoothing()
	reset_physics_interpolation()
	force_update_scroll()

func request_shot(shot: CameraShot2D, source: Node) -> int:
	if not _local_live(shot) or not _local_live(source):
		return 0
	var handle := _next_handle
	_next_handle += 1
	_requests[handle] = {"shot": weakref(shot), "source": weakref(source), "source_id": source.get_instance_id()}
	var cleanup := _on_request_owner_exiting.bind(source.get_instance_id())
	if not source.tree_exiting.is_connected(cleanup):
		source.tree_exiting.connect(cleanup, CONNECT_ONE_SHOT)
	return handle

func release_shot(handle: int) -> void:
	_requests.erase(handle)

func _on_request_owner_exiting(source_id: int) -> void:
	for handle in _requests.keys():
		if _requests[handle]["source_id"] == source_id:
			_requests.erase(handle)

func play_sequence(sequence: CameraSequence2D) -> bool:
	if is_instance_valid(active_sequence) or not _local_live(sequence) or not GameplayContext.is_live(target):
		return false
	if SaveManager.is_loading() or get_tree().paused or DialogueManager.blocks_interaction():
		return false
	if not sequence.can_start(self):
		return false
	active_sequence = sequence
	sequence.begin(self, target)
	sequence_started.emit(sequence)
	return true

func cancel_sequence() -> void:
	if is_instance_valid(active_sequence):
		active_sequence.finish(false)

func end_sequence(sequence: CameraSequence2D, completed: bool) -> void:
	if active_sequence != sequence:
		return
	active_sequence = null
	sequence_finished.emit(sequence, completed)

func _local_live(node: Variant) -> bool:
	return GameplayContext.is_live(node) and is_instance_valid(phase_root) and (node == phase_root or phase_root.is_ancestor_of(node))

func _choose_zone() -> void:
	var best: CameraZone2D = null
	if _local_live(active_zone) and active_zone.contains(target.global_position, true):
		best = active_zone
	# Grupo ordenado por árvore: empate inicial é estável; empate posterior retém a atual.
	for candidate in get_tree().get_nodes_in_group("camera_zones"):
		var zone := candidate as CameraZone2D
		if _local_live(zone) and zone.contains(target.global_position):
			if best == null or zone.priority > best.priority:
				best = zone
	active_zone = best

func _choose_shot() -> CameraShot2D:
	var best: CameraShot2D = null
	for handle in _requests.keys():
		var request: Dictionary = _requests[handle]
		var shot := request["shot"].get_ref() as CameraShot2D
		var source := request["source"].get_ref() as Node
		if not _local_live(shot) or not _local_live(source):
			_requests.erase(handle)
		elif best == null or shot.priority > best.priority:
			best = shot
	if best != null:
		return best
	return active_zone.shot if is_instance_valid(active_zone) else default_shot

func _physics_process(delta: float) -> void:
	if not GameplayContext.is_live(target):
		cancel_sequence()
		get_target()
		if not GameplayContext.is_live(target):
			return
		snap_to_target()
	_evaluate(delta)
	if debug_draw:
		queue_redraw()

func _evaluate(delta: float, snap: bool = false) -> void:
	_choose_zone()
	var shot := _choose_shot()
	var selection: Node = active_sequence if is_instance_valid(active_sequence) else shot as Node
	var selected_profile := shot.profile if shot != null and shot.profile != null else profile
	var bounds := active_zone.world_bounds() if is_instance_valid(active_zone) else _base_bounds
	var wanted_zoom := Vector2.ONE * maxf(shot.camera_zoom, 0.05) if shot != null else _base_zoom
	var seconds := shot.transition_duration if shot != null else 0.4
	var trans := shot.transition_type if shot != null else Tween.TRANS_SINE
	var ease := shot.ease_type if shot != null else Tween.EASE_IN_OUT
	var fixed := shot != null and shot.mode == CameraShot2D.Mode.FIXED
	var followed := shot.target if shot != null and _local_live(shot.target) else target
	var changed_selection := selection != _selection or (active_zone != _previous_zone and not is_instance_valid(active_sequence)) or not _initialized
	if changed_selection:
		_previous_zone = active_zone
		_selection = selection
		active_shot = shot
		_follower.reset(followed)
		_transition.begin(global_position, zoom, _shown_bounds, 0.0 if snap or not _initialized else seconds, trans, ease)
		shot_changed.emit(shot)
	var anchor := followed.global_position + selected_profile.framing_offset
	if is_instance_valid(active_sequence):
		anchor = active_sequence.camera_position()
		wanted_zoom = Vector2.ONE * maxf(active_sequence.camera_zoom, 0.05)
		bounds = _base_bounds if active_sequence.respect_bounds else Rect2(-10000000, -10000000, 20000000, 20000000)
		fixed = true
	elif fixed:
		anchor = shot.global_position
	elif not snap and _initialized:
		anchor = _follower.desired(followed, selected_profile, global_position, delta)
	desired_position = clamp_center(anchor, bounds, get_viewport_rect().size, wanted_zoom)
	var was_running := _transition.running()
	if was_running:
		var weight := _transition.advance(delta)
		zoom = _transition.from_zoom.lerp(wanted_zoom, weight)
		_shown_bounds = Rect2(_transition.from_bounds.position.lerp(bounds.position, weight), _transition.from_bounds.size.lerp(bounds.size, weight))
		global_position = _transition.from_position.lerp(desired_position, weight)
	else:
		zoom = wanted_zoom
		_shown_bounds = bounds
		if fixed or snap or not smooth_follow or not _initialized:
			global_position = desired_position
		else:
			var rates := selected_profile.follow_speed * (follow_speed / 8.0)
			global_position = Vector2(lerpf(global_position.x, desired_position.x, 1.0 - exp(-rates.x * delta)), lerpf(global_position.y, desired_position.y, 1.0 - exp(-rates.y * delta)))
	if not fixed and not was_running:
		var safe_half := get_viewport_rect().size / zoom * (0.5 - selected_profile.safety_margin)
		global_position.x = clampf(global_position.x, followed.global_position.x - safe_half.x, followed.global_position.x + safe_half.x)
		global_position.y = clampf(global_position.y, followed.global_position.y - safe_half.y, followed.global_position.y + safe_half.y)
	global_position = clamp_center(global_position, _shown_bounds, get_viewport_rect().size, zoom)
	_initialized = true
	if (was_running or changed_selection) and not _transition.running():
		transition_finished.emit()

static func clamp_center(point: Vector2, bounds: Rect2, viewport_size: Vector2, camera_zoom: Vector2) -> Vector2:
	var half := viewport_size / camera_zoom.max(Vector2(0.05, 0.05)) * 0.5
	var low := bounds.position + half
	var high := bounds.end - half
	return Vector2(bounds.get_center().x if low.x > high.x else clampf(point.x, low.x, high.x), bounds.get_center().y if low.y > high.y else clampf(point.y, low.y, high.y))

func _draw() -> void:
	if not debug_draw or not _initialized:
		return
	draw_circle(to_local(desired_position), 6.0, Color.YELLOW)
	draw_rect(Rect2(to_local(_shown_bounds.position), _shown_bounds.size), Color.GREEN, false, 2.0)
	var used_profile := active_shot.profile if is_instance_valid(active_shot) and active_shot.profile != null else profile
	draw_rect(Rect2(-used_profile.dead_zone, used_profile.dead_zone * 2), Color.CYAN, false, 2.0)
	if is_instance_valid(active_zone):
		draw_rect(Rect2(to_local(active_zone.global_position + active_zone.activation_rect.position), active_zone.activation_rect.size), Color.ORANGE, false, 3.0)

func _exit_tree() -> void:
	cancel_sequence()
	_requests.clear()
	_selection = null
	_initialized = false
