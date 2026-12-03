class_name AudioCue
extends Resource

## Arraste um ou mais arquivos. Alternativas são sorteadas a cada reprodução.
enum Category { MUSIC, SFX, AMBIENCE, UI }
@export var streams: Array[AudioStream] = []
@export var category: Category = Category.SFX
@export_range(-60, 6, 0.5) var volume_db: float = 0.0
@export_range(0.25, 4, 0.01) var pitch_min: float = 1.0
@export_range(0.25, 4, 0.01) var pitch_max: float = 1.0
@export_range(0, 10, 0.01) var minimum_interval: float = 0.0
@export_range(1, 32, 1) var max_instances: int = 4
## Para efeitos da transição de cena que precisam soar durante o fade.
@export var play_while_paused: bool = false

func pick_stream() -> AudioStream:
	var valid: Array[AudioStream] = []
	for stream in streams:
		if stream != null:
			valid.append(stream)
	return valid.pick_random() if not valid.is_empty() else null

func pick_pitch() -> float:
	return randf_range(maxf(0.01, minf(pitch_min, pitch_max)), maxf(0.01, maxf(pitch_min, pitch_max)))
