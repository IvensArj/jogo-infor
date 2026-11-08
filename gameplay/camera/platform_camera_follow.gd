class_name PlatformCameraFollow
extends RefCounted

var anchor_y: float = 0.0
var look_ahead: float = 0.0
var initialized: bool = false

func reset(target: Node2D) -> void:
	anchor_y = target.global_position.y
	look_ahead = 0.0
	initialized = true

func desired(target: Node2D, profile: CameraProfile2D, current: Vector2, delta: float) -> Vector2:
	if not initialized:
		reset(target)
	var point := target.global_position
	var speed := CameraTargetAdapter.velocity_of(target)
	var anticipation := clampf(speed.x * profile.look_ahead_time, -profile.look_ahead_limit, profile.look_ahead_limit)
	look_ahead = lerpf(look_ahead, anticipation, 1.0 - exp(-profile.look_ahead_speed * delta))
	if not profile.stabilize_jumps or CameraTargetAdapter.grounded(target):
		anchor_y = point.y
	else:
		anchor_y = clampf(anchor_y, point.y - profile.dead_zone.y, point.y + profile.dead_zone.y)
	var focus := point + profile.framing_offset + Vector2(look_ahead, 0)
	return Vector2(clampf(current.x, focus.x - profile.dead_zone.x, focus.x + profile.dead_zone.x), anchor_y + profile.framing_offset.y)
