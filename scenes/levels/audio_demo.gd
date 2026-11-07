extends Node2D

## Somente a demo usa tons sintéticos. As cenas normais ficam sem áudio imposto.
const EXAMPLE_PROFILE = preload("res://assets/audio/examples/player.tres")
const MUSIC_A = preload("res://assets/audio/examples/music_a.tres")
const MUSIC_B = preload("res://assets/audio/examples/music_b.tres")
const UI_CUE = preload("res://assets/audio/examples/ui.tres")

func _ready() -> void:
	_reset_objects()
	$Player/Audio.profile = EXAMPLE_PROFILE
	for component in [$DialogueUI/InterfaceAudio, $PauseMenu/InterfaceAudio]:
		component.open_sound = UI_CUE
		component.close_sound = UI_CUE
		component.advance_sound = UI_CUE
		component.confirm_sound = UI_CUE
		component.focus_sound = UI_CUE

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_1: AudioManager.play_music(MUSIC_A)
		KEY_2: AudioManager.play_music(MUSIC_B)
		KEY_0: AudioManager.stop_music()
		KEY_R: _reset_objects()

func _reset_objects() -> void:
	var state := GameState.export_data()
	state.collected_items = state.collected_items.filter(func(id): return not id.begins_with("audio_demo/"))
	for id in state.flags.keys():
		if id.begins_with("audio_demo/"):
			state.flags.erase(id)
	GameState.import_data(state)

