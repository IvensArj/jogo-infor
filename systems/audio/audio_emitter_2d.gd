@tool
class_name AudioEmitter2D
extends Node2D

@export var cue: AudioCue
@export var autoplay: bool = true
## Para ambientes contínuos. Ative também Loop no arquivo de áudio/importação.
@export var continuous: bool = true
@export_range(1, 10000, 1) var max_distance: float = 1200.0
@export_range(0, 4, 0.05) var attenuation: float = 1.0
@export_range(-60, 6, 0.5) var volume_db: float = 0.0
var _player: AudioStreamPlayer2D
var _transients: Array[Node] = []
var _wants_play := false

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	AudioManager.scene_audio_applied.connect(_on_scene_committed)
	_wants_play = autoplay
	_on_scene_committed.call_deferred()

func _on_scene_committed() -> void:
	if _wants_play and AudioManager.scene_is_committed(self):
		play()

func play() -> void:
	if Engine.is_editor_hint():
		return
	_wants_play = true
	if not AudioManager.scene_is_committed(self) or get_tree().paused:
		return
	if not continuous:
		var voice := AudioManager.play_sound_at(cue, global_position, max_distance, attenuation)
		_transients = _transients.filter(func(node): return is_instance_valid(node) and not node.is_queued_for_deletion())
		if voice != null:
			voice.volume_db += volume_db
			_transients.append(voice)
		_wants_play = false
		return
	if is_instance_valid(_player) and _player.playing:
		return
	var stream := AudioManager._stream(cue)
	if stream == null:
		return
	if not is_instance_valid(_player):
		_player = AudioStreamPlayer2D.new()
		_player.process_mode = Node.PROCESS_MODE_PAUSABLE
		AudioManager._track_local_loop(self, _player)
	_player.stream = stream
	_player.bus = AudioManager.CUE_BUSES[cue.category]
	_player.volume_db = cue.volume_db + volume_db
	_player.pitch_scale = cue.pick_pitch()
	_player.max_distance = max_distance
	_player.attenuation = attenuation
	_player.play()

func stop() -> void:
	_wants_play = false
	for voice in _transients:
		if is_instance_valid(voice):
			AudioManager._release(voice)
	_transients.clear()
	if is_instance_valid(_player):
		_player.stop()

func _exit_tree() -> void:
	# Desanexar a cena durante uma transição não perde a posição do loop.
	if is_instance_valid(_player):
		_player.stream_paused = true
		if not SaveManager.is_loading():
			AudioManager._release_local_loop(_player)

func _enter_tree() -> void:
	if is_instance_valid(_player):
		_player.stream_paused = false

func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray(["Escolha um AudioCue no campo Cue."]) if cue == null else PackedStringArray()
