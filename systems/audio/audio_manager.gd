extends Node

signal settings_changed
signal scene_audio_applied
const SETTINGS_PATH := "user://audio_settings.cfg"
const BUSES: Array[StringName] = [&"Master", &"Music", &"SFX", &"Ambience", &"UI"]
const CUE_BUSES: Array[StringName] = [&"Music", &"SFX", &"Ambience", &"UI"]
const DEFAULT_FADE := 0.8
const MUSIC_SILENCE_DB := -80.0
const MUSIC_DUCK_DB := -10.0
const MUSIC_DUCK_ATTACK := 0.22
const MUSIC_DUCK_RELEASE := 0.65
const MUSIC_REPLACE_FADE := 0.12

var levels: Dictionary = {}
var muted: Dictionary = {}
var _voices: Array[Node] = []
var _local_loops: Array[Dictionary] = []
var _last_play: Dictionary = {}
var _warnings: Dictionary = {}
var _music: Array[AudioStreamPlayer] = []
var _music_cue: AudioCue
var _music_index: int = 0
var _music_slots: Array[AudioCue] = [null, null]
var _music_gains: Array[float] = [0.0, 0.0]
var _music_fades: Array[Tween] = [null, null]
var _music_duck_db := 0.0:
	set(value):
		_music_duck_db = value
		for index in range(_music.size()):
			_apply_music_gain(index)
var _music_duck_tween: Tween
var _ambience: AudioStreamPlayer
var _ambience_cue: AudioCue
var _ambience_tween: Tween
var _scene: Node
var _dirty_settings := false
var _save_remaining := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	load_settings()
	for index in range(2):
		var player := AudioStreamPlayer.new()
		player.bus = &"Music"
		player.volume_db = MUSIC_SILENCE_DB
		add_child(player)
		_music.append(player)
	DialogueManager.dialogue_started.connect(_update_music_duck)
	DialogueManager.dialogue_finished.connect(_update_music_duck)
	DialogueManager.inspection_started.connect(_update_music_duck)
	DialogueManager.inspection_finished.connect(_update_music_duck)
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = &"Ambience"
	_ambience.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_ambience)
	get_tree().scene_changed.connect(_apply_scene)
	SaveManager.transition_finished.connect(_on_transition_finished)
	_apply_scene.call_deferred()

func _process(delta: float) -> void:
	# play() de um emissor 2D começa no próximo passo de física; a pausa
	# pode ocorrer antes disso. Sincronizar também cobre esse primeiro quadro.
	for voice in _voices.duplicate():
		if not is_instance_valid(voice) or voice.is_queued_for_deletion():
			_voices.erase(voice)
			continue
		if not voice.get_meta("play_while_paused"):
			voice.stream_paused = get_tree().paused
	for entry in _local_loops.duplicate():
		var source: Node2D = entry.source.get_ref()
		var player: AudioStreamPlayer2D = entry.player
		if not is_instance_valid(player) or player.is_queued_for_deletion():
			_local_loops.erase(entry)
			continue
		if not is_instance_valid(source) or source.is_queued_for_deletion():
			_release_local_loop(player)
			continue
		if not source.is_inside_tree():
			player.stream_paused = true
			if not SaveManager.is_loading():
				_release_local_loop(player)
			continue
		player.global_position = source.global_position
		player.stream_paused = get_tree().paused or not scene_is_committed(source)
	if _dirty_settings:
		_save_remaining -= delta
		if _save_remaining <= 0.0:
			save_settings()
	# Evita reter recursos e IDs de cues já liberados indefinidamente.
	var now := Time.get_ticks_msec()
	for id in _last_play.keys():
		if now - int(_last_play[id]) > 10000:
			_last_play.erase(id)

func _exit_tree() -> void:
	if _dirty_settings:
		save_settings()

func warn_once(key: String, message: String) -> void:
	if not _warnings.has(key):
		_warnings[key] = true
		push_warning(message)

func _stream(cue: AudioCue) -> AudioStream:
	if cue == null:
		return null
	if cue.category < 0 or cue.category >= CUE_BUSES.size():
		warn_once("category/" + str(cue.get_instance_id()), "AudioCue com categoria inválida: " + cue.resource_path)
		return null
	var stream := cue.pick_stream()
	if stream == null:
		warn_once(str(cue.get_instance_id()), "AudioCue sem arquivos: " + cue.resource_path)
	return stream

func play_sound(cue: AudioCue) -> Node:
	return _play(cue, false, Vector2.ZERO, 2000.0, 1.0)

func play_sound_at(cue: AudioCue, position: Vector2, max_distance: float = 2000.0, attenuation: float = 1.0) -> Node:
	return _play(cue, true, position, max_distance, attenuation)

func _play(cue: AudioCue, spatial: bool, position: Vector2, distance: float, attenuation: float) -> Node:
	if cue == null:
		return null
	var is_ui := cue.category == AudioCue.Category.UI
	var play_while_paused := is_ui or cue.play_while_paused
	if (get_tree().paused and not play_while_paused) or (SaveManager.is_loading() and not is_ui):
		return null
	var stream := _stream(cue)
	if stream == null:
		return null
	var now := Time.get_ticks_msec()
	var id := cue.get_instance_id()
	if _last_play.has(id) and now - int(_last_play[id]) < cue.minimum_interval * 1000.0:
		return null
	var family: Array[Node] = []
	var same_cue: Array[Node] = []
	for voice in _voices.duplicate():
		if not is_instance_valid(voice) or voice.is_queued_for_deletion():
			_voices.erase(voice)
			continue
		if voice.get_meta("category") == cue.category:
			family.append(voice)
		if voice.get_meta("cue") == cue:
			same_cue.append(voice)
	if same_cue.size() >= maxi(1, cue.max_instances):
		_release(same_cue[0])
	var ui_count := 0
	for voice in _voices:
		if voice.get_meta("category") == AudioCue.Category.UI:
			ui_count += 1
	var count := ui_count if cue.category == AudioCue.Category.UI else _voices.size() - ui_count
	var limit := 8 if cue.category == AudioCue.Category.UI else 24
	if count >= limit:
		var oldest: Node = null
		for voice in family:
			if voice in _voices:
				oldest = voice
				break
		if oldest == null:
			return null
		_release(oldest)
	var player: Node = AudioStreamPlayer2D.new() if spatial else AudioStreamPlayer.new()
	player.stream = stream
	player.bus = CUE_BUSES[cue.category]
	player.volume_db = cue.volume_db
	player.pitch_scale = cue.pick_pitch()
	player.process_mode = Node.PROCESS_MODE_ALWAYS if play_while_paused else Node.PROCESS_MODE_PAUSABLE
	player.set_meta("cue", cue)
	player.set_meta("category", cue.category)
	player.set_meta("play_while_paused", play_while_paused)
	add_child(player)
	if spatial:
		player.global_position = position
		player.max_distance = maxf(1.0, distance)
		player.attenuation = maxf(0.0, attenuation)
	_voices.append(player)
	player.finished.connect(_release.bind(player))
	_last_play[id] = now
	player.play()
	return player

func _release(player: Node) -> void:
	_voices.erase(player)
	if is_instance_valid(player):
		player.stop()
		player.queue_free()

func _track_local_loop(source: Node2D, player: AudioStreamPlayer2D) -> void:
	add_child(player)
	player.global_position = source.global_position
	_local_loops.append({"source": weakref(source), "player": player})

func _release_local_loop(player: AudioStreamPlayer2D) -> void:
	for entry in _local_loops.duplicate():
		if entry.player == player:
			_local_loops.erase(entry)
	_release(player)

func play_music(cue: AudioCue, fade_seconds: float = DEFAULT_FADE) -> void:
	if cue == null:
		stop_music(fade_seconds)
		return
	if cue == _music_cue and _music[_music_index].playing:
		return
	for index in range(_music.size()):
		if _music_slots[index] == cue and _music[index].playing:
			# Uma faixa que ainda está saindo pode voltar do mesmo ponto.
			_music_index = index
			_music_cue = cue
			_fade_music(1 - index, 0.0, fade_seconds)
			_fade_music(index, db_to_linear(cue.volume_db), fade_seconds)
			return
	var stream := _stream(cue)
	if stream == null:
		return
	var index := 1 - _music_index
	if _music[index].playing and (not _music[_music_index].playing or _music_gains[index] > _music_gains[_music_index]):
		index = _music_index
	_music_index = index
	_music_cue = cue
	_fade_music(1 - index, 0.0, fade_seconds)
	if fade_seconds > 0.0 and _music[index].playing and _music_gains[index] > 0.0:
		# Se ambos os reprodutores estão ocupados, libere primeiro o mais baixo.
		var release := _fade_music(index, 0.0, minf(MUSIC_REPLACE_FADE, fade_seconds))
		release.tween_callback(_start_music.bind(index, cue, stream, fade_seconds))
	else:
		_start_music(index, cue, stream, fade_seconds)

func stop_music(fade_seconds: float = DEFAULT_FADE) -> void:
	_music_cue = null
	for index in range(_music.size()):
		_fade_music(index, 0.0, fade_seconds)

func _start_music(index: int, cue: AudioCue, stream: AudioStream, fade_seconds: float) -> void:
	var player := _music[index]
	player.stop()
	player.stream = stream
	player.pitch_scale = cue.pick_pitch()
	_music_slots[index] = cue
	_set_music_gain(0.0, index)
	player.play()
	_fade_music(index, db_to_linear(cue.volume_db), fade_seconds)

func _fade_music(index: int, target_gain: float, seconds: float) -> Tween:
	if _music_fades[index] != null:
		_music_fades[index].kill()
		_music_fades[index] = null
	var player := _music[index]
	if seconds <= 0.0 or not player.playing:
		_set_music_gain(target_gain, index)
		if target_gain == 0.0:
			player.stop()
		return null
	var fade := create_tween()
	_music_fades[index] = fade
	# Seno na entrada e cosseno na saída, aplicados ao ganho linear.
	fade.tween_method(_set_music_gain.bind(index), _music_gains[index], target_gain, seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if target_gain > 0.0 else Tween.EASE_IN)
	if target_gain == 0.0:
		fade.tween_callback(player.stop)
	return fade

func _set_music_gain(gain: float, index: int) -> void:
	_music_gains[index] = gain
	_apply_music_gain(index)

func _apply_music_gain(index: int) -> void:
	var volume_db := linear_to_db(maxf(0.0001, _music_gains[index]))
	_music[index].volume_db = maxf(MUSIC_SILENCE_DB, volume_db + _music_duck_db)

func _update_music_duck() -> void:
	if _music_duck_tween != null:
		_music_duck_tween.kill()
	var duck := DialogueManager.is_active or DialogueManager.inspection_active
	_music_duck_tween = create_tween()
	_music_duck_tween.tween_property(self, "_music_duck_db", MUSIC_DUCK_DB if duck else 0.0,
		MUSIC_DUCK_ATTACK if duck else MUSIC_DUCK_RELEASE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _set_ambience(cue: AudioCue, fade: float) -> void:
	if cue == _ambience_cue:
		return
	_ambience_cue = cue
	if _ambience_tween != null:
		_ambience_tween.kill()
	_ambience_tween = create_tween()
	_ambience_tween.tween_property(_ambience, "volume_db", -80.0, maxf(0.0, fade) / 2.0)
	_ambience_tween.tween_callback(_start_ambience.bind(cue))
	_ambience_tween.tween_property(_ambience, "volume_db", cue.volume_db if cue != null else -80.0, maxf(0.0, fade) / 2.0)

func _start_ambience(cue: AudioCue) -> void:
	_ambience.stop()
	_ambience.stream = _stream(cue)
	if _ambience.stream != null:
		_ambience.play()

func _on_transition_finished(_success: bool) -> void:
	_apply_scene()

func _apply_scene() -> void:
	if SaveManager.is_loading() or get_tree().current_scene == null or get_tree().current_scene == _scene:
		return
	_scene = get_tree().current_scene
	for voice in _voices.duplicate():
		if not is_instance_valid(voice) or voice.get_meta("category") != AudioCue.Category.UI:
			_release(voice)
	var profile: SceneAudio = null
	for node in get_tree().get_nodes_in_group("scene_audio"):
		if node == _scene or _scene.is_ancestor_of(node):
			if profile == null:
				profile = node
			else:
				warn_once(_scene.scene_file_path, "Use apenas um SceneAudio por cena; o primeiro será utilizado.")
	var fade := profile.fade_seconds if profile != null else DEFAULT_FADE
	play_music(profile.music if profile != null else null, fade)
	_set_ambience(profile.ambience if profile != null else null, fade)
	scene_audio_applied.emit()

func scene_is_committed(node: Node) -> bool:
	return not SaveManager.is_loading() and is_instance_valid(_scene) and (_scene == node or _scene.is_ancestor_of(node)) and _scene == get_tree().current_scene

func get_volume(bus: StringName) -> float:
	return float(levels.get(bus, 1.0))

func set_volume(bus: StringName, value: float) -> void:
	if bus not in BUSES or not is_finite(value):
		return
	levels[bus] = clampf(value, 0.0, 1.0)
	_update_bus(bus)
	_settings_updated()

func set_muted(bus: StringName, value: bool) -> void:
	if bus not in BUSES:
		return
	muted[bus] = value
	_update_bus(bus)
	_settings_updated()

func _update_bus(bus: StringName) -> void:
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.0001, get_volume(bus))))
	AudioServer.set_bus_mute(index, bool(muted.get(bus, false)) or get_volume(bus) <= 0.0)

func _settings_updated() -> void:
	_dirty_settings = true
	_save_remaining = 0.3
	settings_changed.emit()

func restore_defaults() -> void:
	for bus in BUSES:
		levels[bus] = 1.0
		muted[bus] = false
		_update_bus(bus)
	_settings_updated()

func load_settings(path: String = SETTINGS_PATH) -> void:
	var config := ConfigFile.new()
	config.load(path)
	for bus in BUSES:
		var value: Variant = config.get_value("volume", bus, 1.0)
		levels[bus] = clampf(float(value), 0.0, 1.0) if (value is float or value is int) and is_finite(float(value)) else 1.0
		var silence: Variant = config.get_value("mute", bus, false)
		muted[bus] = silence if silence is bool else false
		_update_bus(bus)
	settings_changed.emit()

func save_settings(path: String = SETTINGS_PATH) -> Error:
	var config := ConfigFile.new()
	for bus in BUSES:
		config.set_value("volume", bus, get_volume(bus))
		config.set_value("mute", bus, bool(muted.get(bus, false)))
	var result := config.save(path)
	_dirty_settings = result != OK
	if _dirty_settings:
		_save_remaining = 5.0
	if result != OK:
		warn_once("settings", "Não foi possível salvar as preferências de áudio.")
	return result
