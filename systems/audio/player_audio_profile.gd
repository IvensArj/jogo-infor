class_name PlayerAudioProfile
extends Resource

@export var footsteps: AudioCue
@export var jump: AudioCue
@export var double_jump: AudioCue
@export var wall_jump: AudioCue
@export var dash: AudioCue
@export var landing: AudioCue
@export_range(8, 200, 1) var step_distance: float = 64.0
@export_range(0, 1, 0.01) var step_interval: float = 0.16
