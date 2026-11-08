class_name CameraTransition2D
extends RefCounted

var from_position: Vector2
var from_zoom: Vector2
var from_bounds: Rect2
var duration: float = 0.0
var elapsed: float = 0.0
var transition_type: Tween.TransitionType = Tween.TRANS_SINE
var ease_type: Tween.EaseType = Tween.EASE_IN_OUT

func begin(position: Vector2, zoom: Vector2, bounds: Rect2, seconds: float, trans: Tween.TransitionType, ease: Tween.EaseType) -> void:
	from_position = position
	from_zoom = zoom
	from_bounds = bounds
	duration = seconds
	elapsed = 0.0
	transition_type = trans
	ease_type = ease

func advance(delta: float) -> float:
	elapsed = minf(elapsed + delta, duration)
	if duration <= 0.0:
		return 1.0
	return Tween.interpolate_value(0.0, 1.0, elapsed, duration, transition_type, ease_type)

func running() -> bool:
	return elapsed < duration
