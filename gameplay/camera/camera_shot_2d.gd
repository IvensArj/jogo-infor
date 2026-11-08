@tool
class_name CameraShot2D
extends Node2D

enum Mode { FOLLOW, FIXED }
@export var mode: Mode = Mode.FOLLOW
@export var profile: CameraProfile2D
@export var target: Node2D
@export_range(0.05, 8.0) var camera_zoom: float = 1.0
@export var priority: int = 0
@export_range(0.0, 10.0) var transition_duration: float = 0.4
@export var transition_type: Tween.TransitionType = Tween.TRANS_SINE
@export var ease_type: Tween.EaseType = Tween.EASE_IN_OUT

func _get_configuration_warnings() -> PackedStringArray:
	if camera_zoom <= 0.0:
		return ["Camera Zoom deve ser maior que zero."]
	return []
