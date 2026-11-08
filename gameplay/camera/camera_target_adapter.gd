class_name CameraTargetAdapter
extends RefCounted

static func velocity_of(target: Node2D) -> Vector2:
	return target.velocity if target is CharacterBody2D else Vector2.ZERO

static func grounded(target: Node2D) -> bool:
	return target.is_on_floor() if target is CharacterBody2D else true
