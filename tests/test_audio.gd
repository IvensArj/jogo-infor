extends Node

var checks := 0
var failures := 0
const ASSEMBLY = preload("res://gameplay/objects/assembly/assembly_object.tscn")
const PLAYER = preload("res://gameplay/player/player.tscn")
const MUSIC_A = preload("res://assets/audio/examples/music_a.tres")
const MUSIC_B = preload("res://assets/audio/examples/music_b.tres")
var _flag_events := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size = Vector2i(1152, 648)
	get_tree().current_scene = null
	_run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("AUDIO: " + label)

func settle(count: int = 4) -> void:
	for frame in range(count):
		await get_tree().process_frame
		await get_tree().physics_frame

func cue(category: AudioCue.Category = AudioCue.Category.SFX) -> AudioCue:
	var result := AudioCue.new()
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes := PackedByteArray()
	bytes.resize(22050 * 2 * 20)
	stream.data = bytes
	result.streams.append(stream)
	result.category = category
	result.max_instances = 32
	return result

func clear_voices() -> void:
	for voice in AudioManager._voices.duplicate():
		AudioManager._release(voice)
	AudioManager._last_play.clear()

func _run() -> void:
	await settle()
	var snapshot := GameState.export_data()
	var old_path: String = SaveManager.save_path
	SaveManager.save_path = "user://audio_test_save.json"
	check(AudioManager.play_sound(null) == null, "áudio opcional vazio não toca")
	var sound := cue()
	sound.minimum_interval = 1.0
	var first := AudioManager.play_sound(sound)
	check(first != null and first.bus == &"SFX", "efeito usa bus correto")
	check(AudioManager.play_sound(sound) == null, "intervalo mínimo evita repetição")
	clear_voices()
	sound.minimum_interval = 0.0
	var short_cue := cue()
	var short_stream := short_cue.streams[0] as AudioStreamWAV
	short_stream.data = short_stream.data.slice(0, 2205)
	var short_voice := AudioManager.play_sound(short_cue)
	await get_tree().create_timer(0.2).timeout
	check(not is_instance_valid(short_voice) and AudioManager._voices.is_empty(), "efeito terminado libera a voz automaticamente")
	sound.max_instances = 2
	first = AudioManager.play_sound(sound)
	AudioManager.play_sound(sound)
	AudioManager.play_sound(sound)
	check(first.is_queued_for_deletion() and AudioManager._voices.size() == 2, "limite do cue substitui o mais antigo")
	clear_voices()
	sound.max_instances = 32
	for index in range(30):
		AudioManager.play_sound(sound)
	check(AudioManager._voices.size() == 24, "efeitos do mundo limitados a 24 vozes")
	var ui_sound := cue(AudioCue.Category.UI)
	for index in range(10):
		AudioManager.play_sound(ui_sound)
	check(AudioManager._voices.size() == 32, "oito vozes reservadas à interface")
	clear_voices()
	sound.pitch_min = 1.2
	sound.pitch_max = 0.8
	for index in range(10):
		var pitch := sound.pick_pitch()
		check(pitch >= 0.8 and pitch <= 1.2, "pitch respeita extremos invertidos")
	var alternative := AudioStreamWAV.new()
	sound.streams.append(alternative)
	var selected := {}
	for index in range(100):
		selected[sound.pick_stream()] = true
	check(selected.size() == 2, "arquivos alternativos são utilizados")
	sound.streams.remove_at(1)
	var spatial := AudioManager.play_sound_at(sound, Vector2(123, 45), 450, 0.5)
	check(spatial is AudioStreamPlayer2D and spatial.global_position == Vector2(123, 45), "som espacial preserva origem")
	check(spatial.max_distance == 450 and spatial.attenuation == 0.5, "alcance e atenuação configuráveis")
	await settle()
	get_tree().paused = true
	await settle()
	check(spatial.stream_paused, "pausa suspende o efeito do mundo")
	check(AudioManager.play_sound(sound) == null, "não cria efeitos de mundo durante pausa")
	var ui_voice := AudioManager.play_sound(ui_sound)
	await settle()
	check(ui_voice != null and not ui_voice.stream_paused, "interface continua na pausa")
	get_tree().paused = false
	await settle()
	check(not spatial.stream_paused, "retomar continua o efeito suspenso")
	clear_voices()
	var immediate := AudioManager.play_sound_at(sound, Vector2.ZERO)
	get_tree().paused = true
	await settle()
	check(immediate.stream_paused or not immediate.get_stream_playback().is_playing(), "pausa também cobre efeito 2D recém-agendado")
	get_tree().paused = false
	await settle()
	check(immediate.has_stream_playback() and not immediate.stream_paused, "efeito agendado inicia após retomar")
	clear_voices()

	AudioManager.play_music(MUSIC_A, 0.0)
	await settle()
	var music_player: AudioStreamPlayer = AudioManager._music[AudioManager._music_index]
	check(music_player.playing and is_finite(music_player.volume_db), "música inicia com volume finito")
	var playback := music_player.get_stream_playback()
	var music_index: int = AudioManager._music_index
	AudioManager.play_music(MUSIC_A)
	check(AudioManager._music_index == music_index, "mesmo cue não reinicia a faixa")
	AudioManager.play_music(MUSIC_B, 0.2)
	AudioManager.stop_music(0.2)
	AudioManager.play_music(MUSIC_A, 0.0)
	await settle()
	check(AudioManager._music_cue == MUSIC_A and AudioManager._music[AudioManager._music_index].playing, "pedido recente vence transições rápidas")
	check(music_player.get_stream_playback() == playback, "retomar durante o fade preserva a posição da faixa")
	get_tree().paused = true
	await settle()
	check(not AudioManager._music[AudioManager._music_index].stream_paused, "música continua na pausa")
	get_tree().paused = false
	AudioManager.stop_music(0.0)
	await settle()
	check(not AudioManager._music[0].playing and not AudioManager._music[1].playing, "silêncio encerra ambos os reprodutores")

	var source := Node2D.new()
	add_child(source)
	var actor := Node2D.new()
	add_child(actor)
	var sound_effect := PlaySoundEffect.new()
	check(sound_effect.execute(actor, source), "efeito vazio não bloqueia interação")
	sound_effect.cue = sound
	sound_effect.spatial = true
	check(sound_effect.execute(actor, source) and AudioManager._voices.size() == 1, "efeito de interação solicita reprodução síncrona")
	source.free()
	check(AudioManager._voices[0].playing, "efeito pontual sobrevive à remoção da origem")
	clear_voices()

	GameState.flag_changed.connect(_flag_changed)
	GameState.import_data({})
	GameState.set_flag("audio/flag", false)
	check(_flag_events == 0, "false implícito não é mudança sonora")
	GameState.set_flag("audio/flag", true)
	GameState.set_flag("audio/flag", true)
	GameState.import_data({"flags": {"audio/flag": false}})
	check(_flag_events == 1, "restauração e repetição de flag não emitem evento")
	var lever: AssemblyObject = ASSEMBLY.instantiate()
	lever.kind = AssemblyObject.Kind.LEVER
	lever.lever_mode = AssemblyObject.LeverMode.TOGGLE
	lever.object_id = "audio/lever"
	add_child(lever)
	var door: AssemblyObject = ASSEMBLY.instantiate()
	door.kind = AssemblyObject.Kind.DOOR
	door.object_id = "audio/door"
	door.controlling_lever = lever
	door.open_sound = sound
	door.close_sound = sound
	add_child(door)
	check(lever.interact(actor) and AudioManager._voices.size() == 1, "porta controlada toca uma abertura")
	check(lever.interact(actor) and AudioManager._voices.size() == 2, "porta controlada toca um fechamento")
	clear_voices()
	GameState.import_data({"flags": {"audio/lever": true}})
	check(door.active and AudioManager._voices.is_empty(), "restaurar porta aberta não toca")
	var pickup: AssemblyObject = ASSEMBLY.instantiate()
	pickup.object_id = "audio/pickup"
	pickup.pickup_sound = sound
	add_child(pickup)
	check(pickup.interact(actor) and not pickup.interact(actor) and AudioManager._voices.size() == 1, "coleta toca somente no sucesso")
	clear_voices()
	var puzzle := SequencePuzzle.new()
	puzzle.permanent = false
	puzzle.ordered_switch_ids = ["a", "b"]
	puzzle.correct_sound = sound
	puzzle.incorrect_sound = sound
	puzzle.completed_sound = sound
	add_child(puzzle)
	puzzle.submit_switch("b", actor)
	check(AudioManager._voices.size() == 1, "puzzle incorreto toca feedback")
	puzzle.submit_switch("a", actor)
	puzzle.submit_switch("b", actor)
	check(puzzle.is_completed and AudioManager._voices.size() == 4, "puzzle correto toca entradas e conclusão")
	clear_voices()
	lever.free()
	door.free()
	pickup.free()
	puzzle.free()
	actor.free()
	GameState.flag_changed.disconnect(_flag_changed)

	await _test_player(sound)
	await _test_interfaces(sound)
	await _test_scenes(sound)
	await _test_settings()
	GameState.import_data(snapshot)
	SaveManager.save_path = old_path
	print("AUDIO: %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)

func _flag_changed(_id: String, _value: bool) -> void:
	_flag_events += 1

func _test_player(sound: AudioCue) -> void:
	var player = PLAYER.instantiate()
	add_child(player)
	player.set_physics_process(false)
	var profile := PlayerAudioProfile.new()
	profile.footsteps = sound
	profile.jump = sound
	profile.double_jump = sound
	profile.wall_jump = sound
	profile.dash = sound
	profile.landing = sound
	profile.step_distance = 32
	player.get_node("Audio").profile = profile
	player.audio_moved.emit(40.0, false, 0.2)
	player.audio_moved.emit(0.0, true, 0.2)
	check(AudioManager._voices.is_empty(), "sem passos no ar ou parado")
	player.audio_moved.emit(40.0, true, 0.2)
	check(AudioManager._voices.size() == 1, "passos pela distância percorrida")
	clear_voices()
	player.floor_jump_available = true
	player.jump_buffer_timer = 0.2
	check(player._try_jump(true) and AudioManager._voices.size() == 1, "pulo realizado toca uma vez")
	check(not player._try_jump(false) and AudioManager._voices.size() == 1, "sem som quando não há pulo pendente")
	clear_voices()
	GameState.set_flag("abilities/double_jump", true)
	player.floor_jump_available = false
	player.air_jumps_left = 1
	player.jump_buffer_timer = 0.2
	check(player._try_jump(false) and AudioManager._voices.size() == 1, "pulo duplo realizado produz efeito")
	clear_voices()
	player.is_crouching = true
	player.jump_buffer_timer = 0.2
	check(not player._try_jump(true) and AudioManager._voices.is_empty(), "pulo bloqueado não toca")
	player.is_crouching = false
	GameState.set_flag("abilities/dash", true)
	await get_tree().process_frame
	Input.action_press("dash")
	player._try_start_dash(1.0)
	Input.action_release("dash")
	check(player.is_dashing and AudioManager._voices.size() == 1, "dash realizado toca uma vez")
	Input.action_press("dash")
	player._try_start_dash(1.0)
	Input.action_release("dash")
	check(AudioManager._voices.size() == 1, "dash em cooldown não toca")
	player.restore_safe_position()
	check(AudioManager._voices.size() == 1, "reposicionamento não produz aterrissagem")
	player.free()
	clear_voices()

func _test_scenes(sound: AudioCue) -> void:
	check(SaveManager.new_game("res://tests/audio_level.tscn"), "carregamento de fase com perfil aceito")
	await settle(12)
	check(AudioManager._music_cue == MUSIC_A, "música aplicada após confirmar a cena")
	check(AudioManager._ambience.playing, "ambiente da cena inicia")
	check(SaveManager.save_game(), "salva fase sonora")
	check(SaveManager.continue_game(), "continua fase sonora")
	await settle(12)
	check(AudioManager._music_cue == MUSIC_A, "continuar preserva trilha sem reinício")
	var phase := get_tree().current_scene
	var rollback_emitter := AudioEmitter2D.new()
	rollback_emitter.cue = preload("res://assets/audio/examples/ambience.tres")
	phase.add_child(rollback_emitter)
	await settle()
	var rollback_player := rollback_emitter._player
	var index: int = AudioManager._music_index
	check(SaveManager.new_game("res://tests/audio_broken_level.tscn"), "cena candidata com outra trilha inicia validação")
	await settle(12)
	check(get_tree().current_scene == phase and AudioManager._music_cue == MUSIC_A and AudioManager._music_index == index, "rollback conserva cena e trilha anteriores")
	check(rollback_emitter._player == rollback_player and rollback_player.playing and not rollback_player.stream_paused, "rollback retoma o mesmo loop local")
	rollback_emitter.free()
	var emitter := AudioEmitter2D.new()
	emitter.cue = sound
	emitter.autoplay = true
	emitter.continuous = true
	phase.add_child(emitter)
	await settle()
	check(is_instance_valid(emitter._player) and emitter._player.playing, "emissor local inicia em cena confirmada")
	get_tree().paused = true
	await settle()
	check(emitter._player.stream_paused and AudioManager._ambience.stream_paused, "loops e ambiente suspendem na pausa")
	get_tree().paused = false
	await settle()
	check(not emitter._player.stream_paused, "loop retoma após pausa")
	var local_player := emitter._player
	emitter.free()
	await settle()
	check(not is_instance_valid(local_player), "loop termina com a origem")
	check(get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn") == OK, "retorno ao menu")
	await settle(12)
	check(AudioManager._music_cue == null and AudioManager._ambience_cue == null, "cena sem faixa encerra música e ambiente")
	var menu := get_tree().current_scene
	var settings: AudioSettings = menu.get_node("AudioSettings")
	menu.get_node("CenterContainer/VBoxContainer/AudioButton").grab_focus()
	settings.open()
	check(settings.screen.visible and settings.column.get_node("Master").has_focus(), "painel abre no canal Geral")
	settings.close()
	check(menu.get_node("CenterContainer/VBoxContainer/AudioButton").has_focus(), "fechar restaura foco")
	settings.open()
	AudioManager.set_volume(&"Music", 0.5)
	AudioManager.set_muted(&"Music", false)
	var event := InputEventAction.new()
	event.action = &"ui_down"
	event.pressed = true
	get_viewport().push_input(event, true)
	check(settings.column.get_node("Music").has_focus(), "direcional passa para o próximo canal")
	event = InputEventAction.new()
	event.action = &"ui_left"
	event.pressed = true
	get_viewport().push_input(event, true)
	check(is_equal_approx(AudioManager.get_volume(&"Music"), 0.45), "esquerda reduz o volume do canal selecionado")
	event = InputEventAction.new()
	event.action = &"ui_accept"
	event.pressed = true
	get_viewport().push_input(event, true)
	check(AudioManager.muted[&"Music"] and settings.column.get_node("Music").has_focus(), "confirmar silencia e mantém o canal selecionado")
	var mute_control: Control = settings._mutes[&"UI"]
	settings.column.get_node("UI").grab_focus()
	await settle()
	var motion := InputEventMouseMotion.new()
	motion.device = InputEvent.DEVICE_ID_EMULATION
	motion.position = mute_control.get_global_rect().get_center()
	get_viewport().push_input(motion, true)
	var touch_position := get_viewport().get_screen_transform() * mute_control.get_global_rect().get_center()
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 17
		touch.position = touch_position
		touch.pressed = down
		Input.parse_input_event(touch)
		Input.flush_buffered_events()
	await settle()
	check(AudioManager.muted[&"UI"], "botão Mudo responde ao toque")
	settings.close()
	check(AudioManager._music[0].stream == MUSIC_A.streams[0] or AudioManager._music[1].stream == MUSIC_A.streams[0], "stream de música preservado entre cenas")
	check((MUSIC_A.streams[0] as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "exemplo musical importado com repetição")
	check((preload("res://assets/audio/examples/ambience.tres").streams[0] as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "exemplo de ambiente importado com repetição")

func _test_interfaces(sound: AudioCue) -> void:
	var actor := Node2D.new()
	actor.add_to_group("Player")
	add_child(actor)
	var ui = preload("res://ui/dialogue/dialogue_ui.tscn").instantiate()
	var feedback: InterfaceAudio = ui.get_node("InterfaceAudio")
	var ui_cue := cue(AudioCue.Category.UI)
	feedback.open_sound = ui_cue
	feedback.advance_sound = ui_cue
	feedback.close_sound = ui_cue
	add_child(ui)
	var data := DialogueData.new()
	var line := DialogueLine.new()
	line.text = "Teste de áudio"
	data.lines.assign([line, line])
	AudioManager.play_music(MUSIC_A, 0.0)
	var music: AudioStreamPlayer = AudioManager._music[AudioManager._music_index]
	var slider := AudioManager.get_volume(&"Music")
	check(DialogueManager.start_dialogue(data, actor) and AudioManager._voices.size() == 1, "abertura do diálogo toca uma vez")
	await get_tree().create_timer(0.3).timeout
	check(music.playing and is_equal_approx(music.volume_db, MUSIC_A.volume_db - 10.0), "diálogo reduz a música em 10 dB sem interromper a faixa")
	check(AudioManager.get_volume(&"Music") == slider, "a redução temporária preserva o ajuste de Música")
	DialogueManager.next_line()
	check(AudioManager._voices.size() == 2, "avanço do diálogo toca uma vez")
	DialogueManager.end_dialogue()
	check(AudioManager._voices.size() == 3, "fechamento do diálogo toca uma vez")
	await get_tree().create_timer(0.75).timeout
	check(music.playing and is_equal_approx(music.volume_db, MUSIC_A.volume_db), "fechar diálogo devolve o volume da faixa")
	ui.free()
	clear_voices()
	await settle()
	var inspection = preload("res://ui/inspection/inspection_ui.tscn").instantiate()
	feedback = inspection.get_node("InterfaceAudio")
	feedback.open_sound = ui_cue
	feedback.close_sound = ui_cue
	add_child(inspection)
	var content := InspectionData.new()
	content.title = "Teste"
	content.body = "Inspeção"
	check(inspection.open_content(content, actor) and AudioManager._voices.size() == 1, "inspeção toca ao abrir")
	await get_tree().create_timer(0.3).timeout
	check(is_equal_approx(music.volume_db, MUSIC_A.volume_db - 10.0), "a inspeção também reduz a música")
	inspection.close()
	check(AudioManager._voices.size() == 2, "inspeção toca ao fechar")
	AudioManager.stop_music(0.0)
	inspection.free()
	clear_voices()
	await settle()
	var pickup: AssemblyObject = ASSEMBLY.instantiate()
	pickup.object_id = "audio/touch_pickup"
	pickup.collect_on_touch = true
	pickup.pickup_sound = sound
	add_child(pickup)
	pickup._on_body_entered(actor)
	pickup._on_body_entered(actor)
	check(pickup.active and AudioManager._voices.size() == 1, "coleta por contato toca uma vez")
	pickup.free()
	clear_voices()
	var key: AssemblyObject = ASSEMBLY.instantiate()
	key.object_id = "audio/uncollected_key"
	add_child(key)
	var door: AssemblyObject = ASSEMBLY.instantiate()
	door.kind = AssemblyObject.Kind.DOOR
	door.object_id = "audio/locked_door"
	door.required_key = key
	door.denied_sound = sound
	add_child(door)
	door.interact(actor)
	door.interact(actor)
	check(not door.active and AudioManager._voices.size() == 1, "tentativa bloqueada tem proteção contra repetição")
	door.free()
	key.free()
	actor.free()
	clear_voices()

func _test_settings() -> void:
	var path := "user://audio_test_settings.cfg"
	AudioManager.set_volume(&"Music", 0.37)
	AudioManager.set_volume(&"SFX", 0.0)
	AudioManager.set_muted(&"Ambience", true)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "volume zero silencia bus")
	check(AudioManager.save_settings(path) == OK, "preferências salvas separadamente")
	AudioManager.restore_defaults()
	AudioManager.load_settings(path)
	check(is_equal_approx(AudioManager.get_volume(&"Music"), 0.37) and AudioManager.muted[&"Ambience"], "preferências persistem")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[volume]\nMusic=\"inválido\"\nSFX=-10\n[ mute ]\n")
	file.close()
	AudioManager.load_settings(path)
	check(AudioManager.get_volume(&"Music") == 1.0 and AudioManager.get_volume(&"SFX") == 0.0, "configuração inválida usa padrão e limita extremos")
	AudioManager.load_settings("user://audio_missing_settings.cfg")
	check(AudioManager.get_volume(&"Music") == 1.0 and not AudioManager.muted[&"Ambience"], "arquivo ausente usa padrões")
	AudioManager.restore_defaults()
