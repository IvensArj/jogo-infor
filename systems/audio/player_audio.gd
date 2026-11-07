extends Node

@export var profile: PlayerAudioProfile
var _distance := 0.0
var _cooldown := 0.0

func _ready() -> void:
	get_parent().audio_action.connect(_on_action)
	get_parent().audio_moved.connect(_on_moved)

func _on_action(action: StringName) -> void:
	if profile == null:
		return
	match action:
		&"jump": AudioManager.play_sound(profile.jump)
		&"double_jump": AudioManager.play_sound(profile.double_jump)
		&"wall_jump": AudioManager.play_sound(profile.wall_jump)
		&"dash": AudioManager.play_sound(profile.dash)
		&"landing": AudioManager.play_sound(profile.landing)
	_distance = 0.0

func _on_moved(distance: float, can_step: bool, delta: float) -> void:
	if profile == null:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	if not can_step or SaveManager.is_loading():
		_distance = 0.0
		return
	_distance += absf(distance)
	if _distance >= maxf(8.0, profile.step_distance) and _cooldown <= 0.0:
		AudioManager.play_sound(profile.footsteps)
		_distance = 0.0
		_cooldown = profile.step_interval
