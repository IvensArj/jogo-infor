extends FlagInteractable

enum GateState { INITIAL, LOWERED, OPENING, OPEN }

const ROLL_VISIBLE_HEIGHT := 11.0
const OPEN_TIME := 0.55

@export var curtain: Polygon2D
@export var barrier: CollisionShape2D
@export var interior: Node2D

@onready var _closed_door := PlatformMotion.bounds(barrier.get_parent() as StaticBody2D)
@onready var _rest_barrier := barrier.position
@onready var _full_lift := _closed_door.size.y - ROLL_VISIBLE_HEIGHT
@onready var _player := GameplayContext.phase_root(self).get_node_or_null("Player") as CharacterBody2D

var _state := GateState.INITIAL
var _inside := false
var _motion: Tween


func _physics_process(_delta: float) -> void:
	_refresh_interior()


func is_available(actor: Node2D) -> bool:
	return (
		super.is_available(actor) and actor is CharacterBody2D
		and PlatformMotion.bounds(actor).position.x >= _closed_door.end.x
	)


func _refresh_interior() -> void:
	if is_instance_valid(_player):
		var bounds := PlatformMotion.bounds(_player)
		# Revela o galpão antes que o desenho de Zahra alcance o batente direito.
		if bounds.get_center().x >= _closed_door.get_center().x:
			_inside = true
		elif bounds.end.x <= _closed_door.position.x:
			_inside = false
	interior.visible = _inside or _state == GateState.OPENING or _state == GateState.OPEN


func _apply_visual_state() -> void:
	if not activated:
		_stop_opening()
		_set_lift(0.0)
		_state = GateState.LOWERED
	elif _state == GateState.INITIAL or SaveManager.is_loading():
		_stop_opening()
		_set_lift(_full_lift)
		_state = GateState.OPEN
	elif _state == GateState.LOWERED:
		_state = GateState.OPENING
		_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_motion.tween_method(_set_lift, 0.0, _full_lift, OPEN_TIME)
		_motion.tween_callback(_finish_opening)
	_refresh_interior()


func _stop_opening() -> void:
	if _motion != null:
		_motion.kill()
		_motion = null


func _finish_opening() -> void:
	_motion = null
	_state = GateState.OPEN


func _set_lift(rise: float) -> void:
	curtain.position.y = -rise
	barrier.set_deferred("position", _rest_barrier + Vector2.UP * rise)
