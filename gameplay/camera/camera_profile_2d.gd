class_name CameraProfile2D
extends Resource

## Dimensões em unidades do mundo; janela é a distância tolerada em cada eixo.
@export var follow_speed: Vector2 = Vector2(8, 6)
@export var dead_zone: Vector2 = Vector2(24, 100)
@export var framing_offset: Vector2 = Vector2(0, -40)
@export var look_ahead_time: float = 0.35
@export var look_ahead_limit: float = 100.0
@export var look_ahead_speed: float = 5.0
@export var stabilize_jumps: bool = true
@export_range(0.05, 0.45) var safety_margin: float = 0.15
