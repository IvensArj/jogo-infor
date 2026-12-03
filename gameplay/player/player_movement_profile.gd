class_name PlayerMovementProfile
extends Resource

@export_group("Movimento")
@export var walk_enabled: bool = true
@export var run_enabled: bool = true
@export_range(0.0, 2000.0, 1.0, "or_greater") var walk_speed: float = 180.0
@export_range(0.0, 2000.0, 1.0, "or_greater") var run_speed: float = 320.0
@export_range(0.0, 5000.0, 1.0, "or_greater") var acceleration: float = 1400.0
@export_range(0.0, 5000.0, 1.0, "or_greater") var friction: float = 1800.0

@export_group("Ações")
@export var jump_enabled: bool = true
@export_range(0.0, 500.0, 1.0, "or_greater") var jump_height: float = 85.0
@export var wall_slide_enabled: bool = true
@export var crouch_enabled: bool = true
@export var grab_enabled: bool = true
@export var drop_through_enabled: bool = true
## Limites da fase para dash, pulo duplo e pulo na parede.
## Com o campo vazio, vale apenas o desbloqueio da partida.
@export var advanced_abilities: AbilityProfile


func movement_speed(run_pressed: bool) -> float:
	if run_enabled and run_pressed:
		return run_speed
	return walk_speed if walk_enabled else 0.0
