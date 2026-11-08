@tool
class_name CameraSequence2D
extends Node2D

signal finished(completed: bool)
@export var animation_name: StringName = &"cutscene"
@export var block_player: bool = true
@export var respect_bounds: bool = false
@export_range(0.05, 8.0) var camera_zoom: float = 1.0
@export var cinematic_target: Node2D
@export var path: Path2D
@export_range(0.0, 1.0) var path_progress: float = 0.0
@export var use_path: bool = false
@export var motion_transition: Tween.TransitionType = Tween.TRANS_SINE
@export var motion_ease: Tween.EaseType = Tween.EASE_IN_OUT
@export var dialogue: DialogueData
## Opcional: registrado somente ao terminar com sucesso.
@export var completion_event: String = ""

var _camera: ModularCamera2D
var _locks: GameplayControlLocks
var _lock_handle: int = 0
var _running: bool = false
var _waiting_dialogue: bool = false
var _motion: Tween
var _follow_target: Node2D
var _follow_offset: Vector2

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var player := animation_player()
	if player != null:
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
		player.animation_finished.connect(_on_animation_finished)

func animation_player() -> AnimationPlayer:
	return get_node_or_null("AnimationPlayer") as AnimationPlayer

func can_start(camera: ModularCamera2D) -> bool:
	var player := animation_player()
	if not completion_event.is_empty() and not GameState.is_valid_id(completion_event):
		return false
	if block_player and (not GameplayContext.is_live(camera.target) or camera.target.get_node_or_null("ControlLocks") == null):
		return false
	return not _running and player != null and player.has_animation(animation_name) and camera._local_live(cinematic_target) and (path == null or camera._local_live(path))

func begin(camera: ModularCamera2D, actor: Node2D) -> void:
	_camera = camera
	_running = true
	_waiting_dialogue = false
	use_path = false
	_follow_target = null
	cinematic_target.global_position = camera.global_position
	camera_zoom = camera.zoom.x
	_locks = actor.get_node_or_null("ControlLocks") as GameplayControlLocks
	if block_player and _locks != null:
		_lock_handle = _locks.acquire(self)
	animation_player().play(animation_name)

func camera_position() -> Vector2:
	if use_path and is_instance_valid(path) and path.curve != null:
		return path.to_global(path.curve.sample_baked(clampf(path_progress, 0.0, 1.0) * path.curve.get_baked_length(), true))
	if GameplayContext.is_live(_follow_target):
		return _follow_target.global_position + _follow_offset
	return cinematic_target.global_position if is_instance_valid(cinematic_target) else _camera.global_position

## Métodos para trilhas de chamada do AnimationPlayer ou scripts de gameplay.
func move_to(marker: Node2D, seconds: float = 0.4, curve: Curve = null) -> void:
	if not _running or not _camera._local_live(marker):
		return
	var start := camera_position()
	var destination := marker.global_position
	use_path = false
	_follow_target = null
	_stop_motion()
	if seconds <= 0.0:
		cinematic_target.global_position = destination
		return
	_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_motion.tween_method(_apply_motion.bind(start, destination, curve), 0.0, 1.0, seconds).set_trans(motion_transition).set_ease(motion_ease)

func move_to_path(marker_path: NodePath, seconds: float = 0.4) -> void:
	move_to(get_node_or_null(marker_path) as Node2D, seconds)

func _apply_motion(progress: float, start: Vector2, destination: Vector2, curve: Curve) -> void:
	if is_instance_valid(cinematic_target):
		cinematic_target.global_position = start.lerp(destination, curve.sample(progress) if curve != null else progress)

func follow(actor: Node2D, framing: Vector2 = Vector2.ZERO) -> void:
	if not _running or not _camera._local_live(actor):
		return
	_stop_motion()
	use_path = false
	_follow_target = actor
	_follow_offset = framing

func hold() -> void:
	if not _running:
		return
	var point := camera_position()
	_stop_motion()
	use_path = false
	_follow_target = null
	cinematic_target.global_position = point

func travel_path(seconds: float = 1.0) -> void:
	if not _running or not is_instance_valid(path) or path.curve == null:
		return
	_stop_motion()
	_follow_target = null
	use_path = true
	path_progress = 0.0
	_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_motion.tween_property(self, "path_progress", 1.0, maxf(seconds, 0.001)).set_trans(motion_transition).set_ease(motion_ease)

func zoom_to(value: float) -> void:
	camera_zoom = maxf(value, 0.05)

func wait_for_dialogue() -> void:
	if not _running or _waiting_dialogue or dialogue == null:
		return
	if not DialogueManager.start_dialogue(dialogue, self):
		push_warning("Cutscene: diálogo não pôde iniciar.")
		finish(false)
		return
	_waiting_dialogue = true
	animation_player().pause()
	if _motion != null and _motion.is_valid():
		_motion.pause()
	DialogueManager.dialogue_finished.connect(_resume_after_dialogue, CONNECT_ONE_SHOT)

func _resume_after_dialogue() -> void:
	_waiting_dialogue = false
	if _running:
		animation_player().play()
		if _motion != null and _motion.is_valid():
			_motion.play()

func return_to_gameplay() -> void:
	finish(true)

func finish(completed: bool) -> void:
	if not _running:
		return
	_running = false
	_stop_motion()
	var player := animation_player()
	if player != null:
		player.stop(true)
	if DialogueManager.dialogue_finished.is_connected(_resume_after_dialogue):
		DialogueManager.dialogue_finished.disconnect(_resume_after_dialogue)
	if _waiting_dialogue and DialogueManager.get_dialogue_source() == self:
		DialogueManager.end_dialogue()
	_waiting_dialogue = false
	if is_instance_valid(_locks):
		_locks.release(_lock_handle)
	_lock_handle = 0
	if completed and not completion_event.is_empty() and not SaveManager.is_loading():
		GameState.complete_event(completion_event)
	var host := _camera
	_camera = null
	if is_instance_valid(host):
		host.end_sequence(self, completed)
	finished.emit(completed)

func _stop_motion() -> void:
	if _motion != null and _motion.is_valid():
		_motion.kill()
	_motion = null

func _on_animation_finished(name: StringName) -> void:
	if name == animation_name:
		finish(true)

func _exit_tree() -> void:
	if not Engine.is_editor_hint():
		finish(false)

func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = []
	if cinematic_target == null:
		warnings.append("Configure Cinematic Target (Marker2D animado pela sequência).")
	if animation_player() == null or not animation_player().has_animation(animation_name):
		warnings.append("Adicione AnimationPlayer e a animação indicada em Animation Name.")
	return warnings
