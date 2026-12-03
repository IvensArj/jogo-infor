extends Node2D

enum Passage { SILENCE, WALK, SEARCH }

const REQUEST_EVENT := "rua/pedido_da_foto"
const PHOTO_EVENT := "rua/foto_da_primeira_roda"
const ENTRY_HOLD := 0.85
const SEARCH_APPROACH := 145.0
const EXIT_MARGIN := 85.0

@export var player: Node2D
@export var deposit_gate: Node2D
@export var walk_music: AudioCue
@export var search_music: AudioCue

var _passage := Passage.SILENCE
var _candidate := Passage.SILENCE
var _candidate_time := 0.0
var _walk_started := false


func _process(delta: float) -> void:
	if not AudioManager.scene_is_committed(self) or not is_instance_valid(player) or not is_instance_valid(deposit_gate):
		return
	var next := _choose_passage()
	var reading := DialogueManager.is_active or DialogueManager.inspection_active
	if next == _passage or (reading and next != Passage.SILENCE):
		_candidate = _passage
		_candidate_time = 0.0
		return
	if next == Passage.SILENCE:
		_set_passage(next)
		return
	if next != _candidate:
		_candidate = next
		_candidate_time = 0.0
	_candidate_time += delta
	if _candidate_time >= ENTRY_HOLD:
		_set_passage(next)


func _choose_passage() -> Passage:
	if GameState.is_event_complete(PHOTO_EVENT):
		return Passage.SILENCE
	if GameState.is_event_complete(REQUEST_EVENT):
		var entrance_x := deposit_gate.global_position.x - SEARCH_APPROACH
		if _passage == Passage.SEARCH:
			entrance_x -= EXIT_MARGIN
		return Passage.SEARCH if player.global_position.x >= entrance_x else Passage.SILENCE
	if _walk_started and _passage != Passage.WALK:
		return Passage.SILENCE
	var walk_x := global_position.x - (EXIT_MARGIN if _passage == Passage.WALK else 0.0)
	return Passage.WALK if player.global_position.x >= walk_x else Passage.SILENCE


func _set_passage(next: Passage) -> void:
	_passage = next
	_candidate = next
	_candidate_time = 0.0
	match next:
		Passage.WALK:
			_walk_started = true
			AudioManager.play_music(walk_music, 1.25)
		Passage.SEARCH:
			AudioManager.play_music(search_music, 1.6)
		Passage.SILENCE:
			AudioManager.stop_music(1.35)
