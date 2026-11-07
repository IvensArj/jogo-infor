class_name SceneAudio
extends Node

@export var music: AudioCue
@export var ambience: AudioCue
@export_range(0, 10, 0.1) var fade_seconds: float = 0.8

func _enter_tree() -> void:
	add_to_group("scene_audio")
