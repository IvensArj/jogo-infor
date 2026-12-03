extends AnimatedSprite2D

# Distância por volta completa na grade do atlas. Ver tools/art/zahra_locomotion/modelo.json.
const LOCOMOTION_STRIDE := {&"walk": 84.0, &"run": 120.0, &"crouch_walk": 42.0}
const OBJECT_STRIDE := {&"push": 58.0, &"pull": 56.0}
const ATLAS_ORIGIN := Vector2(64, 119)
const MIN_MOVING_SPEED := 5.0
const MOVEMENT_START_PHASE := 0.25
# Meio do quinto quadro, com os pés próximos da base da pose agachada.
const CROUCH_START_PHASE := 4.5 / 12.0
const CROUCH_CONTACT_WEIGHT := 0.5
const MIN_LANDING_SPEED := 75.0
const APEX_SPEED := 62.0
const JUMP_PUSH_TIME := 0.05
const JUMP_TUCK_TIME := 0.12
const JUMP_TUCK_SPEED_RATIO := 0.52
const FALL_EXTEND_SPEED := 190.0
const LANDING_PREP_TIME := 0.065
# Limites da mão, do apoio na parede e da bota de impulso na grade original.
const GRIP_EDGE_X := 104.0
const WALL_EDGE_X := 99.0
const KICK_EDGE_X := 18.0
const WALL_LOOP_START := 2

@onready var _actor: CharacterBody2D = get_parent() as CharacterBody2D
@onready var _rest_x := position.x

var _gait_phase := 0.0
var _cycle_weight := 0.0
var _landing_pending := false
var _landing_probe := KinematicCollision2D.new()
var _launch_pose: StringName
var _jump_rise_time := 0.0
var _jump_tuck_speed := 0.0
var _launch_wall_x := 0.0
var _launch_side := 0
var _grab_target: GrabbableBody2D
var _was_crouching := false


func _ready() -> void:
	if sprite_frames == null:
		push_warning("A biblioteca de poses da Zahra não pôde ser carregada.")
		set_physics_process(false)
		return
	_actor.jump_performed.connect(_on_jump_performed)
	_actor.landed.connect(_on_landed)
	_actor.camera_reposition_requested.connect(_reset_poses)
	frame_changed.connect(_on_frame_changed)
	offset = -ATLAS_ORIGIN
	play(&"idle")


func _physics_process(delta: float) -> void:
	var motion_x := _actor.get_real_velocity().x
	var speed := absf(motion_x)
	var dropping: bool = _actor.drop_controller.is_active()
	var grounded := _actor.is_on_floor() and not dropping
	var landing := _landing_pending
	_landing_pending = false
	if not _actor.is_grabbing():
		_grab_target = null

	position.x = _rest_x
	var previous_flip := flip_h
	flip_h = motion_x < 0.0 if speed > MIN_MOVING_SPEED else _actor.facing < 0
	if dropping:
		_launch_pose = &""
		_show(&"drop_through")
	elif _actor.is_dashing:
		_launch_pose = &""
		flip_h = _actor.dash_direction < 0.0
		var progress: float = 1.0 - _actor.dash_timer / maxf(_actor.dash_duration, 0.001)
		_sample_poses(&"dash", progress)
	elif _actor.is_grabbing():
		_launch_pose = &""
		_show_grab(motion_x, delta)
	elif grounded:
		_launch_pose = &""
		if landing and not _actor.is_crouching:
			_start_pose(&"land")
		elif animation != &"land" or not is_playing() or _actor.is_crouching:
			_update_ground_pose(speed, delta, flip_h != previous_flip)
	else:
		_update_air_pose(delta)

	_was_crouching = _actor.is_crouching


func _reset_poses() -> void:
	_landing_pending = false
	_launch_pose = &""
	_grab_target = null
	_gait_phase = 0.0
	_was_crouching = false
	_start_pose(&"idle")


func _on_jump_performed(action: StringName) -> void:
	_launch_pose = action
	if action == &"jump":
		_jump_rise_time = 0.0
		_jump_tuck_speed = _actor.velocity.y * JUMP_TUCK_SPEED_RATIO
		_sample_poses(action, 0.0)
		return
	if action == &"wall_jump":
		_launch_side = int(signf(_actor.get_wall_normal().x))
		_launch_wall_x = _wall_edge(_launch_side)
	_start_pose(action)


func _on_landed(impact_speed: float) -> void:
	_landing_pending = impact_speed >= MIN_LANDING_SPEED


func _update_ground_pose(speed: float, delta: float, turned: bool) -> void:
	var crouching: bool = _actor.is_crouching
	var moving := speed > MIN_MOVING_SPEED
	if crouching != _was_crouching and (crouching or animation in [&"crouch", &"crouch_walk"]):
		_play_crouch(not crouching, moving)
		return
	if animation == &"crouch" and is_playing():
		var end_frame := sprite_frames.get_frame_count(&"crouch") - 1 if crouching else 0
		if not moving or frame != end_frame:
			return

	if crouching:
		var profile: PlayerMovementProfile = _actor.movement_profile
		var acceleration: float = _actor.acceleration if profile == null else profile.acceleration
		# Apoia os dois pés antes de espelhar a pose na inversão.
		var braking_to_turn: bool = flip_h != (_actor.facing < 0) and speed <= acceleration * delta
		if not moving or turned or braking_to_turn:
			if animation != &"crouch" or is_playing():
				_hold_last(&"crouch")
		else:
			_advance_locomotion(&"crouch_walk", speed, delta)
		return

	if moving:
		var gait := &"run" if _is_running(speed) else &"walk"
		_advance_locomotion(gait, speed, delta)
	else:
		_show(&"idle")


func _play_crouch(backwards: bool, moving: bool) -> void:
	var start_frame := frame
	var start_progress := frame_progress
	if animation != &"crouch":
		# As pontas da transição têm os dois pés juntos. Em movimento, entre pela flexão.
		var skip_rest := int(moving and animation in LOCOMOTION_STRIDE)
		var last_frame := sprite_frames.get_frame_count(&"crouch") - 1
		start_frame = last_frame - skip_rest if backwards else skip_rest
		start_progress = 1.0 if backwards else 0.0
	play(&"crouch", -1.0 if backwards else 1.0, backwards)
	set_frame_and_progress(start_frame, start_progress)


func _show_grab(motion_x: float, delta: float) -> void:
	var target: GrabbableBody2D = _actor.grab_controller.target
	var prop_bounds := PlatformMotion.bounds(target)
	var side := 1.0 if target.global_position.x > _actor.global_position.x else -1.0
	flip_h = side < 0.0
	if _grab_target != target:
		_grab_target = target
		_start_pose(&"grab")
	elif animation != &"grab" or not is_playing():
		if absf(motion_x) <= MIN_MOVING_SPEED:
			if animation != &"grab":
				_hold_last(&"grab")
		else:
			var gait := &"push" if motion_x * side > 0.0 else &"pull"
			_advance_cycle(gait, absf(motion_x), float(OBJECT_STRIDE[gait]) * scale.x, delta)

	var edge := prop_bounds.position.x if side > 0.0 else prop_bounds.end.x
	position.x = _edge_offset(edge, side, GRIP_EDGE_X)


func _update_air_pose(delta: float) -> void:
	var vertical := _actor.velocity.y
	if _launch_pose == &"jump":
		if vertical < -APEX_SPEED:
			_jump_rise_time += delta
			if _jump_rise_time >= JUMP_TUCK_TIME and vertical >= _jump_tuck_speed:
				frame = 2
			elif _jump_rise_time >= JUMP_PUSH_TIME and frame == 0:
				frame = 1
			return
		_launch_pose = &""
	if _launch_pose != &"" and animation == _launch_pose and is_playing() and vertical < APEX_SPEED:
		if _launch_pose == &"wall_jump":
			_place_wall_jump()
		return
	_launch_pose = &""
	if _actor.is_wall_sliding and _actor.is_on_wall():
		var side: int = _actor.slide_wall_side
		flip_h = side > 0
		if animation != &"wall_slide":
			_start_pose(&"wall_slide")
		elif not is_playing():
			play(&"wall_slide")
			set_frame_and_progress(WALL_LOOP_START, 0.0)
		position.x = _edge_offset(_wall_edge(side), -float(side), WALL_EDGE_X)
	elif vertical < -APEX_SPEED:
		if animation != &"jump" or is_playing():
			_hold_last(&"jump")
	elif vertical > APEX_SPEED:
		_show_fall(vertical)
	else:
		_sample_poses(&"apex", inverse_lerp(-APEX_SPEED, APEX_SPEED, vertical))


func _show_fall(vertical: float) -> void:
	var pose := 1 if vertical >= FALL_EXTEND_SPEED else 0
	# Consulta onde o corpo deve chegar antes de estender os pés para o apoio.
	var motion := _actor.velocity * LANDING_PREP_TIME
	if (_actor.test_move(_actor.global_transform, motion, _landing_probe)
			and _landing_probe.get_angle(_actor.up_direction) <= _actor.floor_max_angle):
		pose = 2
	if animation != &"fall":
		pause()
		animation = &"fall"
	frame = pose


func _wall_edge(side: int) -> float:
	for i in range(_actor.get_slide_collision_count()):
		var contact := _actor.get_slide_collision(i)
		if contact.get_normal().x * side >= 0.7:
			return contact.get_position().x
	var body := PlatformMotion.bounds(_actor)
	return body.get_center().x - float(side) * body.size.x * 0.5


func _edge_offset(world_edge: float, direction: float, pixel_edge: float) -> float:
	var local_edge := _actor.to_local(Vector2(world_edge, global_position.y)).x
	return local_edge - direction * (pixel_edge - ATLAS_ORIGIN.x) * scale.x


func _on_frame_changed() -> void:
	# O AnimatedSprite2D pode trocar o quadro entre dois passos físicos.
	if animation == &"wall_jump" and _launch_pose == &"wall_jump":
		_place_wall_jump()


func _place_wall_jump() -> void:
	flip_h = _launch_side < 0
	if frame == 0:
		# A primeira pose é o mesmo apoio do deslize, virada para a parede.
		flip_h = _launch_side > 0
		position.x = _edge_offset(_launch_wall_x, -float(_launch_side), WALL_EDGE_X)
	elif frame == 1:
		var contact := _edge_offset(_launch_wall_x, float(_launch_side), KICK_EDGE_X)
		var blended := lerpf(contact, _rest_x, frame_progress)
		position.x = maxf(blended, contact) if _launch_side > 0 else minf(blended, contact)
	else:
		position.x = _rest_x


func _start_pose(pose: StringName) -> void:
	play(pose)
	set_frame_and_progress(0, 0.0)


func _hold_last(pose: StringName) -> void:
	pause()
	animation = pose
	set_frame_and_progress(sprite_frames.get_frame_count(pose) - 1, 1.0)


func _sample_poses(pose: StringName, phase: float) -> void:
	if is_playing():
		pause()
	if animation != pose:
		animation = pose
	var count := sprite_frames.get_frame_count(pose)
	var progress := clampf(phase, 0.0, 0.99999) * count
	set_frame_and_progress(floori(progress), fposmod(progress, 1.0))


func _show(pose: StringName) -> void:
	if animation != pose:
		play(pose)


func _is_running(speed: float) -> bool:
	var profile: PlayerMovementProfile = _actor.movement_profile
	if profile == null or not profile.run_enabled:
		return false
	var was_running := animation == &"run"
	if not Input.is_action_pressed(&"run") and not was_running:
		return false
	if not profile.walk_enabled:
		return true
	var threshold := 0.36 if was_running else 0.48
	return speed >= lerpf(profile.walk_speed, profile.run_speed, threshold)


func _advance_locomotion(gait: StringName, speed: float, delta: float) -> void:
	var distance := float(LOCOMOTION_STRIDE[gait]) * scale.x
	_advance_cycle(gait, speed, distance, delta)
	if gait == &"crouch_walk":
		# Distribui o deslocamento entre o corpo e a troca do desenho da sola.
		var frame_distance := distance * sprite_frames.get_frame_duration(gait, frame) / _cycle_weight
		var direction := -1.0 if flip_h else 1.0
		position.x -= direction * (frame_progress - 0.5) * frame_distance * CROUCH_CONTACT_WEIGHT


func _advance_cycle(gait: StringName, speed: float, distance: float, delta: float) -> void:
	if animation != gait:
		var previous := animation
		pause()
		animation = gait
		_cycle_weight = _total_exposure(gait)
		if gait == &"crouch_walk":
			_gait_phase = CROUCH_START_PHASE
			_set_weighted_frame(gait, _gait_phase, _cycle_weight)
			return
		if gait in LOCOMOTION_STRIDE and previous not in [&"walk", &"run"]:
			_gait_phase = MOVEMENT_START_PHASE
		elif gait in OBJECT_STRIDE and previous not in OBJECT_STRIDE:
			_gait_phase = 0.0
	var cycles_per_second := minf(speed / maxf(distance, 1.0), 2.75)
	_gait_phase = fposmod(_gait_phase + cycles_per_second * delta, 1.0)
	_set_weighted_frame(gait, _gait_phase, _cycle_weight)


func _total_exposure(clip: StringName) -> float:
	var exposure := 0.0
	for i in range(sprite_frames.get_frame_count(clip)):
		exposure += sprite_frames.get_frame_duration(clip, i)
	return exposure


func _set_weighted_frame(clip: StringName, phase: float, total_exposure: float) -> void:
	# A passagem do pé e o voo têm exposições próprias, dentro da mesma fase.
	var count := sprite_frames.get_frame_count(clip)
	var pose := clampf(phase, 0.0, 1.0) * total_exposure
	for i in range(count):
		var duration := sprite_frames.get_frame_duration(clip, i)
		if pose < duration or i == count - 1:
			set_frame_and_progress(i, minf(pose / duration, 1.0))
			return
		pose -= duration
