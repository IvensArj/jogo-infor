class_name GrabProfile
extends Resource

@export_range(1.0, 260.0) var speed: float = 100.0
@export_range(1.0, 2000.0) var acceleration: float = 600.0
@export_range(0.0, 32.0) var reach: float = 12.0
@export_range(0.0, 8.0) var base_tolerance: float = 4.0
@export var on_rail: bool = false


@export var one_way_platform: bool = false
