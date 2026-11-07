class_name PlaySoundEffect
extends InteractionEffect

@export var cue: AudioCue
@export var spatial: bool = false
@export_range(1, 10000, 1) var max_distance: float = 1200.0

func execute(_actor: Node2D, source: Node2D) -> bool:
	if cue != null:
		if spatial:
			AudioManager.play_sound_at(cue, source.global_position, max_distance)
		else:
			AudioManager.play_sound(cue)
	return true
