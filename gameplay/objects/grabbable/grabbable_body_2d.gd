class_name GrabbableBody2D
extends CharacterBody2D

signal grab_started(actor: CharacterBody2D)
signal grab_finished(actor: CharacterBody2D, reason: StringName)

@export var profile: GrabProfile
@export var rail_start: Marker2D
@export var rail_end: Marker2D
@export var recovery_distance: float = 4096.0
var grabber: CharacterBody2D
var _spawn: Vector2
var _last_step: int = -1
var _rail_limits := Vector2.ZERO


func _ready() -> void:
	if profile == null:
		profile = GrabProfile.new()
	collision_layer = PlatformMotion.GRABBABLE_MASK | (PlatformMotion.ONE_WAY_MASK if profile.one_way_platform else 0)
	$CollisionShape2D.one_way_collision = profile.one_way_platform
	collision_mask = PlatformMotion.WORLD_MASK
	floor_snap_length = 2.0
	platform_floor_layers = 1 | 16
	_spawn = global_position
	if rail_is_valid():
		_rail_limits = Vector2(minf(rail_start.global_position.x, rail_end.global_position.x), maxf(rail_start.global_position.x, rail_end.global_position.x))
	add_to_group("grabbables")
	process_physics_priority = 10
	if profile.on_rail and not rail_is_valid():
		push_warning("[GRAB] Trilho exige dois marcadores horizontais distintos: " + str(get_path()))


func rail_is_valid() -> bool:
	return is_instance_valid(rail_start) and is_instance_valid(rail_end) and absf(rail_start.global_position.y - rail_end.global_position.y) < 0.1 and absf(rail_start.global_position.x - rail_end.global_position.x) > 0.1


func can_grab(actor: CharacterBody2D) -> bool:
	if not GameplayContext.is_live(actor) or not GameplayContext.is_live(self) or not actor.has_method("is_grabbing"):
		return false
	if actor.has_method("can_grab_objects") and not actor.can_grab_objects():
		return false
	if grabber != null or actor.is_grabbing() or actor.is_crouching or actor.is_dashing or not actor.is_on_floor():
		return false
	if get_tree().paused or SaveManager.is_loading() or DialogueManager.blocks_interaction() or GameplayContext.controls_blocked(actor):
		return false
	if not is_zero_approx(global_rotation) or not is_zero_approx(actor.global_rotation):
		return false
	if not actor.is_physics_processing() or (profile.on_rail and not rail_is_valid()):
		return false
	if not PlatformMotion.has_flat_support(actor) or (not profile.on_rail and not PlatformMotion.has_flat_support(self)):
		return false
	var actor_rect := PlatformMotion.bounds(actor)
	var rect := PlatformMotion.bounds(self)
	var gap := maxf(rect.position.x - actor_rect.end.x, actor_rect.position.x - rect.end.x)
	if gap < -0.2 or gap > profile.reach or absf(actor_rect.end.y - rect.end.y) > profile.base_tolerance:
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(maxf(gap, 0.1), minf(actor_rect.size.y, rect.size.y) - 2.0)
	query.shape = shape
	var left := minf(actor_rect.end.x, rect.end.x)
	query.transform = Transform2D(0, Vector2(left + gap * 0.5, maxf(actor_rect.position.y, rect.position.y) + shape.size.y * 0.5 + 1.0))
	query.collision_mask = PlatformMotion.WORLD_MASK
	query.exclude = [get_rid(), actor.get_rid()]
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func try_grab(actor: CharacterBody2D) -> bool:
	if not can_grab(actor):
		return false
	var controller := actor.get_node_or_null("GrabController") as GrabController
	if controller == null:
		return false
	grabber = actor
	if not controller.attach(self):
		grabber = null
		return false
	# Um observador pode cancelar/remover o par durante grab_changed.
	if not GameplayContext.is_live(self) or not GameplayContext.is_live(actor) or not is_instance_valid(controller) or controller.target != self:
		return false
	velocity = Vector2.ZERO
	grab_started.emit(actor)
	return GameplayContext.is_live(self) and GameplayContext.is_live(actor) and grabber == actor


func release_grab(reason: StringName = &"released") -> void:
	var previous := grabber
	grabber = null
	velocity.x = 0.0
	if is_instance_valid(previous):
		var controller := previous.get_node_or_null("GrabController") as GrabController
		if controller != null:
			controller.detach(self)
		grab_finished.emit(previous, reason)


func _physics_process(delta: float) -> void:
	if _last_step == Engine.get_physics_frames():
		return
	if grabber != null:
		if GameplayContext.is_live(grabber):
			return
		release_grab(&"actor_removed")
	if global_position.distance_to(_spawn) > recovery_distance:
		global_position = _spawn
		velocity = Vector2.ZERO
		reset_physics_interpolation()
	if profile.on_rail:
		return
	velocity.x = 0.0
	velocity.y = minf(velocity.y + get_gravity().y * delta, 700.0)
	if profile.one_way_platform:
		# Passageiros não sustentam nem deslocam o bloco quando estão dentro dele.
		# A exclusão existe apenas durante a resolução do próprio bloco.
		var ignored: Array[PhysicsBody2D] = []
		for actor in get_tree().get_nodes_in_group("Player"):
			if actor is PhysicsBody2D and not get_collision_exceptions().has(actor):
				add_collision_exception_with(actor)
				ignored.append(actor)
		move_and_slide()
		for actor in ignored:
			if is_instance_valid(actor):
				remove_collision_exception_with(actor)
	else:
		move_and_slide()
	_last_step = Engine.get_physics_frames()


func move_grabbed(dx: float, delta: float) -> float:
	var before := global_position.x
	velocity = Vector2(dx / delta, 0.0 if profile.on_rail else 10.0)
	move_and_slide()
	_last_step = Engine.get_physics_frames()
	return global_position.x - before


func limit_to_rail(dx: float) -> float:
	if not profile.on_rail:
		return dx
	if not rail_is_valid():
		return 0.0
	return clampf(global_position.x + dx, _rail_limits.x, _rail_limits.y) - global_position.x


func _exit_tree() -> void:
	release_grab(&"object_removed")

