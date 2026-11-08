class_name GrabController
extends Node

signal grab_changed(target: GrabbableBody2D)
var target: GrabbableBody2D
var _actor: CharacterBody2D
var _offset: float
var _speed: float = 0.0
var _needs_release: bool = false
var _focused: bool = true
var _blocked: bool = false
var _prompt: Label
var _candidate: GrabbableBody2D


func _ready() -> void:
	_actor = get_parent() as CharacterBody2D
	process_mode = Node.PROCESS_MODE_ALWAYS
	_prompt = Label.new()
	_prompt.name = "GrabPrompt"
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.add_theme_font_size_override("font_size", 15)
	_prompt.add_theme_color_override("font_shadow_color", Color.BLACK)
	_prompt.add_theme_constant_override("shadow_offset_x", 1)
	_prompt.add_theme_constant_override("shadow_offset_y", 1)
	_actor.add_child.call_deferred(_prompt)


func _process(_delta: float) -> void:
	if not _focused or get_tree().paused or SaveManager.is_loading() or DialogueManager.blocks_interaction() or GameplayContext.controls_blocked(_actor):
		release(&"context_blocked", true)
		_prompt.hide()
		return
	if _needs_release and not Input.is_action_pressed("grab"):
		_needs_release = false
	# Consultas de espaço ficam no passo físico; a UI só apresenta o resultado.
	var candidate := target if GameplayContext.is_live(target) else _candidate
	if not GameplayContext.is_live(candidate):
		candidate = null
	_prompt.visible = candidate != null
	if candidate != null:
		var glyph := InputGlyphResolver.resolve(&"grab", InputDeviceManager.current_device, InputDeviceManager.get_controller_layout())
		var hint := "Segure Agarrar" if InputDeviceManager.current_device == "mobile" else "Segure %s para agarrar" % glyph.get("text", "F")
		if target == null and _needs_release:
			hint = "Solte para agarrar novamente"
		_prompt.text = "Caminho bloqueado" if _blocked else ("Solte para largar" if target != null else hint)
		_prompt.position = Vector2(-_prompt.get_minimum_size().x * 0.5, -80)


func find_candidate() -> GrabbableBody2D:
	if not GameplayContext.is_live(_actor):
		return null
	var rect := PlatformMotion.bounds(_actor).grow(32.0)
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, rect.get_center())
	query.collision_mask = PlatformMotion.GRABBABLE_MASK
	var best: GrabbableBody2D
	var best_distance := INF
	for hit in _actor.get_world_2d().direct_space_state.intersect_shape(query, 32):
		var body := hit.collider as GrabbableBody2D
		if body == null or not body.can_grab(_actor):
			continue
		var distance := absf(body.global_position.x - _actor.global_position.x)
		if distance < best_distance or (is_equal_approx(distance, best_distance) and (best == null or str(body.get_path()) < str(best.get_path()))):
			best = body
			best_distance = distance
	return best


func update_input(blocked: bool) -> void:
	if blocked or not _focused:
		_candidate = null
		release(&"context_blocked", true)
		return
	if not Input.is_action_pressed("grab"):
		release()
		_needs_release = false
	if _actor.is_crouching or _actor.is_dashing or Input.is_action_pressed("crouch") or Input.is_action_just_pressed("jump"):
		_candidate = null
		if target != null:
			release(&"movement_action", true)
		return
	if target != null and (not GameplayContext.is_live(target) or not _actor.is_on_floor()):
		release(&"lost_support", true)
	_candidate = find_candidate() if target == null else target
	if target == null and not _needs_release and Input.is_action_just_pressed("grab"):
		if _candidate != null:
			_candidate.try_grab(_actor)


func attach(body: GrabbableBody2D) -> bool:
	if target != null or _needs_release or not _focused:
		return false
	target = body
	_offset = body.global_position.x - _actor.global_position.x
	_speed = 0.0
	_actor.velocity.x = 0.0
	_actor.facing = 1 if _offset > 0 else -1
	grab_changed.emit(target)
	return true


func detach(body: GrabbableBody2D) -> void:
	if target != body:
		return
	target = null
	_speed = 0.0
	_blocked = false
	_needs_release = true
	grab_changed.emit(null)


func release(reason: StringName = &"released", require_release: bool = false) -> void:
	if require_release:
		_needs_release = true
	if is_instance_valid(target):
		target.release_grab(reason)
	target = null
	_speed = 0.0
	_blocked = false


## Retorna true somente se já resolveu o movimento do Player neste quadro.
func move_pair(direction: float, delta: float) -> bool:
	if not GameplayContext.is_live(target):
		return false
	if not PlatformMotion.has_flat_support(_actor) or (not target.profile.on_rail and not PlatformMotion.has_flat_support(target)) or (target.profile.on_rail and not target.rail_is_valid()):
		release(&"unsupported_terrain", true)
		return false
	_speed = move_toward(_speed, direction * target.profile.speed, target.profile.acceleration * delta)
	var intended := _speed * delta
	var dx := target.limit_to_rail(intended)
	dx = signf(dx) * minf(absf(dx), minf(absf(PlatformMotion.safe_horizontal(_actor, dx, target.get_rid())), absf(PlatformMotion.safe_horizontal(target, dx, _actor.get_rid()))))
	if not PlatformMotion.has_flat_support(_actor, dx) or (not target.profile.on_rail and not PlatformMotion.has_flat_support(target, dx)):
		dx = 0.0
	_blocked = absf(intended - dx) > 0.01
	if _blocked:
		_speed = 0.0
	var before := _actor.global_position.x
	var body := target
	_actor.velocity = Vector2(dx / delta, 10.0)
	if dx * _offset > 0:
		var actual := body.move_grabbed(dx, delta)
		_actor.velocity.x = actual / delta
		_actor.move_and_slide()
	else:
		_actor.move_and_slide()
		body.move_grabbed(_actor.global_position.x - before, delta)
	_actor.facing = 1 if _offset > 0 else -1
	if absf(body.global_position.x - _actor.global_position.x - _offset) > 4.0:
		release(&"separation", true)
	return true


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_PAUSED]:
		if what != NOTIFICATION_PAUSED:
			_focused = false
		release(&"suspended", true)
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		_focused = true


func _exit_tree() -> void:
	release(&"actor_removed", true)
