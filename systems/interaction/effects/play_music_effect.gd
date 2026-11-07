class_name PlayMusicEffect
extends InteractionEffect

## Cue vazio encerra a música.
@export var cue: AudioCue
@export_range(0, 10, 0.1) var fade_seconds: float = 0.8

func execute(_actor: Node2D, _source: Node2D) -> bool:
	AudioManager.play_music(cue, fade_seconds)
	return true
