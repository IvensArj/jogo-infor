extends Node

const BEDROOM := "res://scenes/levels/Game/quarto.tscn"
const LIVING_ROOM := "res://scenes/levels/Game/sala.tscn"
const STREET := "res://scenes/levels/Game/rua.tscn"
const MAIN_MENU := "res://ui/main_menu/main_menu.tscn"
const MISSION_PATH := "PontoDoSebastiao/MissaoFoto"
const DELIVERY_FLAG := "rua/foto_entregue"
const LETTER_ID := "sala/carta_da_porta"
const THOUGHT_ID := "quarto/pensamento_do_varal"
const LARGE_PROFILE: PlayerMovementProfile = preload("res://gameplay/player/profiles/large.tres")
const WALK_MUSIC: AudioCue = preload("res://assets/audio/zahra/music/caminhada.tres")
const SEARCH_MUSIC: AudioCue = preload("res://assets/audio/zahra/music/busca.tres")
const DELIVERY_MUSIC: AudioCue = preload("res://assets/audio/zahra/music/entrega.tres")
const LETTER_CLOSE: AudioCue = preload("res://assets/audio/zahra/letter_close.tres")
const PANEL_CLOSE: AudioCue = preload("res://assets/audio/zahra/menu_close.tres")

var checks := 0
var failures := 0
var _save_dir: String


func _ready() -> void:
	get_tree().current_scene = null
	_run.call_deferred()


func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("INTERIORES: " + description)


func _physics_frames(count: int) -> void:
	for frame in range(count):
		await get_tree().physics_frame


func _tap(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_viewport().push_input(event)
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event)


func _plays(cue: AudioCue) -> bool:
	return cue != null and AudioManager._voices.any(func(voice: Node) -> bool: return voice.get_meta("cue") == cue)


func _wait_for_travel() -> void:
	for frame in range(150):
		if not SceneTransition.is_active():
			return
		await get_tree().physics_frame
	_check(false, "transição encerra dentro do tempo limite")


func _check_zahra_frames(frames: SpriteFrames) -> void:
	var counts := {
		&"idle": 4, &"walk": 8, &"run": 8, &"crouch": 4, &"crouch_walk": 12,
		&"grab": 3, &"push": 6, &"pull": 6, &"wall_slide": 5, &"wall_jump": 4,
		&"jump": 3, &"apex": 2, &"fall": 3, &"land": 3, &"double_jump": 3, &"dash": 3, &"drop_through": 3,
	}
	var row := 0
	for gait: StringName in counts:
		var n := frames.get_frame_count(gait)
		var valid: bool = n == counts[gait]
		for i in range(n):
			var cell := frames.get_frame_texture(gait, i) as AtlasTexture
			valid = valid and cell != null and cell.region == Rect2(i * 128, row * 128, 128, 128)
			valid = valid and cell.atlas != null and cell.atlas.resource_path.ends_with("/zahra_locomotion.png")
		_check(valid, "%s usa todos os quadros previstos na folha comum" % gait)
		row += 1
	var base := frames.get_frame_texture(&"idle", 0) as AtlasTexture
	if base != null and base.atlas != null:
		var atlas := base.atlas.get_image()
		_check(atlas.get_pixel(70, 39).to_html(false) == "fcfcfb", "o branco do olho no jogo conserva a cor da pose original")
		var brace := frames.get_frame_texture(&"wall_slide", 2) as AtlasTexture
		var launch := frames.get_frame_texture(&"wall_jump", 0) as AtlasTexture
		_check(atlas.get_region(Rect2i(brace.region)).get_data() == atlas.get_region(Rect2i(launch.region)).get_data(), "o impulso de parede começa no mesmo desenho de apoio")


func _check_capsule_clearance(player: CharacterBody2D, room: Node) -> void:
	var standing: Shape2D = player.standing_shape
	var crouching: Shape2D = player.crouching_shape
	var standing_bottom: float = player.standing_position.y + standing.get_rect().end.y
	var crouching_bottom: float = player.crouching_position.y + crouching.get_rect().end.y
	_check(standing is CapsuleShape2D and crouching is CapsuleShape2D and is_equal_approx(standing_bottom, crouching_bottom), "as cápsulas em pé e agachada têm a mesma base")
	Input.action_press(&"crouch")
	await _physics_frames(8)
	var obstacle := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	var block := RectangleShape2D.new()
	block.size = Vector2(85.0, 18.0)
	collision.shape = block
	obstacle.add_child(collision)
	room.add_child(obstacle)
	obstacle.global_position = player.global_position + Vector2(0.0, -142.0)
	await _physics_frames(2)
	Input.action_release(&"crouch")
	await _physics_frames(3)
	_check(player.is_crouching and player.collision_shape.shape == crouching, "a cápsula não levanta com um obstáculo no espaço da cabeça")
	obstacle.queue_free()
	await _physics_frames(4)
	_check(not player.is_crouching and player.collision_shape.shape == standing, "a cápsula volta à altura original quando o espaço fica livre")


func _check_jump_playback(player: CharacterBody2D, sprite: AnimatedSprite2D, hold_frames: int) -> void:
	var launch_ticks := [0, 0, 0]
	var air_ticks := 0
	var feet_ready_at := -1
	Input.action_press(&"jump")
	for i in range(90):
		await get_tree().physics_frame
		if i + 1 == hold_frames:
			Input.action_release(&"jump")
		if player.is_on_floor():
			if air_ticks > 0:
				break
			continue
		if sprite.animation == &"jump":
			launch_ticks[sprite.frame] += 1
		if sprite.animation == &"fall" and sprite.frame == 2 and feet_ready_at < 0:
			feet_ready_at = air_ticks
		air_ticks += 1
	Input.action_release(&"jump")
	_check(launch_ticks.min() >= 2, "as três poses da subida aparecem com o botão preso por %d quadros" % hold_frames)
	_check(feet_ready_at >= 0 and air_ticks - feet_ready_at <= 5 and sprite.animation == &"land", "os pés se estendem logo antes do contato com o piso")
	await _physics_frames(10)


func _run() -> void:
	_save_dir = "user://interior_tests_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_absolute(_save_dir)
	SaveManager.save_path = _save_dir.path_join("save.json")
	SaveManager.temp_path = _save_dir.path_join("save.tmp")
	SaveManager.backup_path = _save_dir.path_join("save.bak")
	SaveManager.backup_temp_path = _save_dir.path_join("backup.tmp")
	get_tree().change_scene_to_file(MAIN_MENU)
	await get_tree().scene_changed
	var menu := get_tree().current_scene
	var interface: InterfaceAudio = menu.get_node("InterfaceAudio")
	menu.new_game_button.pressed.emit()
	_check(_plays(interface.confirm_sound), "confirmar Novo jogo toca o efeito da interface")
	await _physics_frames(6)
	var room := get_tree().current_scene
	_check(room.scene_file_path == BEDROOM, "Novo jogo abre o quarto")
	if room.scene_file_path != BEDROOM:
		_finish()
		return

	var player := room.get_node("Player") as CharacterBody2D
	var interactor := player.get_node("Interactor") as Interactor
	var camera := room.get_node("Camera") as Camera2D
	var art := room.get_node("Cenario/Fundo") as Sprite2D
	var pixels := art.material as ShaderMaterial
	var sprite := player.get_node("Zahra") as AnimatedSprite2D
	var sounds: PlayerAudioProfile = player.get_node("Audio").profile
	var view := get_viewport().get_visible_rect().size
	var framed_size := art.get_rect().size * art.scale * camera.zoom
	_check(framed_size.x <= view.x + 0.1 and framed_size.y <= view.y + 0.1, "câmera enquadra toda a arte")
	_check(art.texture.resource_path.ends_with("/quarto_pixel.png") and not room.has_node("Colisoes/Cama/Sprite"), "quarto usa o fundo com a cama desenhada")
	_check(pixels != null and pixels.get_shader_parameter("grid_width") < art.texture.get_width(), "fundo usa uma grade menor que a textura original")
	_check(sprite.visible and sprite.animation == &"idle", "sprite da Zahra aparece em repouso")
	_check_zahra_frames(sprite.sprite_frames)
	_check(player.scale == Vector2.ONE and player.is_on_floor(), "player proporcional em piso sem escala física")
	await _check_opening_thought(room, player)
	# Exercita as ações com uma cópia local, pois o perfil da fase é editável.
	var movement := player.movement_profile.duplicate() as PlayerMovementProfile
	movement.walk_enabled = true
	movement.run_enabled = true
	movement.jump_enabled = true
	movement.jump_height = 162.0
	movement.crouch_enabled = true
	movement.grab_enabled = false
	movement.advanced_abilities = AbilityProfile.new()
	movement.advanced_abilities.dash = false
	player.movement_profile = movement
	_check(not player._has_advanced_ability("dash") and GameState.has_ability("dash"), "perfil limita a fase e preserva o desbloqueio da partida")
	_check(LARGE_PROFILE.movement_speed(false) == 215.0 and LARGE_PROFILE.movement_speed(true) == 400.0, "perfil amplo caminha por padrão e corre sob comando")
	var right_trigger := InputEventJoypadMotion.new()
	right_trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	right_trigger.axis_value = 1.0
	_check(InputMap.event_is_action(right_trigger, &"run") and not InputMap.event_is_action(right_trigger, &"grab"), "RT corre sem acionar o arrasto")
	var left_trigger := InputEventJoypadMotion.new()
	left_trigger.axis = JOY_AXIS_TRIGGER_LEFT
	left_trigger.axis_value = 1.0
	_check(InputMap.event_is_action(left_trigger, &"grab") and not InputMap.event_is_action(left_trigger, &"run"), "LT agarra sem acionar corrida")
	var run_key := InputEventKey.new()
	run_key.physical_keycode = KEY_SHIFT
	_check(InputMap.event_is_action(run_key, &"run") and not InputMap.event_is_action(run_key, &"dash") and not InputMap.event_is_action(run_key, &"grab"), "Shift aciona somente a corrida")
	InputDeviceManager.set_touch_test_mode(true)
	InputDeviceManager.refresh_touch_controls()
	var hud: CanvasLayer = InputDeviceManager.touch_controls
	_check(hud.buttons[&"run"].available and not hud.buttons[&"dash"].available and not hud.buttons[&"grab"].available, "HUD mostra as ações do perfil")
	InputDeviceManager.set_touch_test_mode(false)

	Input.action_press(&"crouch")
	await _physics_frames(8)
	_check(player.is_crouching and sprite.animation == &"crouch", "agachar usa a pose baixa da Zahra")
	Input.action_press(&"move_right")
	for i in range(10):
		await get_tree().physics_frame
		if sprite.animation == &"crouch_walk":
			break
	_check(player.is_crouching and sprite.animation == &"crouch_walk" and sprite.frame == 4, "a caminhada agachada parte com a passada recolhida")
	var sampled_support := false
	var stable_support := true
	for i in range(14):
		var pose := sprite.frame
		var body_x := player.global_position.x
		var sprite_x := sprite.global_position.x
		await get_tree().physics_frame
		var travel := player.global_position.x - body_x
		if sprite.animation == &"crouch_walk" and sprite.frame == pose and travel > 0.8:
			sampled_support = true
			stable_support = stable_support and absf(sprite.global_position.x - sprite_x) <= travel * 0.65
	_check(sampled_support and stable_support, "a sola agachada acompanha o chão durante a exposição de uma pose")
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	for i in range(12):
		await get_tree().physics_frame
		if sprite.flip_h:
			break
	_check(sprite.flip_h and sprite.animation == &"crouch" and sprite.frame == 3, "a inversão espelha a pose com os dois pés apoiados")
	await _physics_frames(2)
	_check(sprite.animation == &"crouch_walk" and sprite.frame == 4, "depois da inversão a passada recomeça recolhida")
	Input.action_release(&"crouch")
	Input.action_release(&"move_left")
	await _physics_frames(2)
	_check(not player.is_crouching and sprite.animation == &"crouch" and sprite.get_playing_speed() < 0.0, "levantar reproduz o agachamento de trás para frente")
	await _check_capsule_clearance(player, room)
	await _check_jump_playback(player, sprite, 2)
	await _check_jump_playback(player, sprite, 42)
	var original_spawn: Vector2 = player.safe_spawn
	player.safe_spawn.x = 398.0
	player.restore_safe_position()
	player.safe_spawn = original_spawn
	await _physics_frames(4)

	Input.action_press(&"move_left")
	var played_step := false
	var walk_poses := {}
	for frame in range(48):
		await get_tree().physics_frame
		played_step = played_step or _plays(sounds.footsteps)
		if sprite.animation == &"walk":
			walk_poses[sprite.frame] = true
	_check(sprite.flip_h and played_step, "andar à esquerda vira o sprite e toca passos")
	_check(walk_poses.size() >= 5, "deslocamento faz a caminhada progredir pelas poses")
	_check(player.is_on_floor() and player.position.x > 250.0, "lateral da cama barra a caminhada pelo colchão")
	Input.action_press(&"jump")
	await _physics_frames(4)
	_check(sprite.animation == &"jump" and _plays(sounds.jump), "salto muda o sprite e toca seu efeito")
	await _physics_frames(60)
	Input.action_release(&"jump")
	Input.action_release(&"move_left")
	var mattress := room.get_node("Colisoes/Cama")
	var feet := sprite.global_position
	var foot_probe := PhysicsRayQueryParameters2D.create(
		feet + Vector2.UP * 2.0, feet + Vector2.DOWN * 2.0,
		player.collision_mask, [player.get_rid()]
	)
	var support := player.get_world_2d().direct_space_state.intersect_ray(foot_probe)
	_check(player.is_on_floor() and support.get("collider") == mattress, "um único salto apoia os pés no colchão")
	await _physics_frames(3)
	Input.action_press(&"jump")
	await _physics_frames(16)
	var head_screen := get_viewport().get_canvas_transform() * (player.global_position + Vector2(0.0, player.standing_position.y + player.standing_shape.get_rect().position.y))
	_check(head_screen.y >= -0.5, "teto mantém o jogador dentro do quadro ao pular na cama")
	Input.action_release(&"jump")
	await _physics_frames(32)

	player.restore_safe_position()
	await _physics_frames(4)
	Input.action_press(&"move_right")
	await _physics_frames(23)
	_check(is_equal_approx(player.velocity.x, movement.walk_speed) and sprite.animation == &"walk", "perfil de teste caminha por padrão")
	Input.action_press(&"run")
	await _physics_frames(16)
	_check(is_equal_approx(player.velocity.x, movement.run_speed) and sprite.animation == &"run", "segurar correr troca a velocidade e o ciclo (%.2f, %s, chão=%s)" % [player.velocity.x, sprite.animation, player.is_on_floor()])
	Input.action_release(&"run")
	await _physics_frames(12)
	_check(is_equal_approx(player.velocity.x, movement.walk_speed) and sprite.animation == &"walk", "soltar a corrida volta à caminhada sem soltar o direcional")
	for frame in range(180):
		if player.position.x >= 725.0:
			break
		await get_tree().physics_frame
	Input.action_release(&"move_right")
	await _physics_frames(10)
	_check(interactor.current_target == room.get_node("Interacoes/PortaDaSala"), "a porta desenhada oferece interação por proximidade")
	_tap(&"interact")
	_check(SceneTransition.is_active() and get_tree().paused, "interação inicia fade e bloqueia as entradas")
	_check(_plays(room.get_node("Interacoes/PortaDaSala").interaction_sound), "efeito da porta soa enquanto a cena está pausada pelo fade")
	_check(not SceneTransition.travel_to(BEDROOM), "uma transição ativa recusa outra")
	await _wait_for_travel()
	room = get_tree().current_scene
	_check(room.scene_file_path == LIVING_ROOM and not get_tree().paused, "fade encerra na sala e libera o jogo")
	if room.scene_file_path != LIVING_ROOM:
		_finish()
		return

	player = room.get_node("Player") as CharacterBody2D
	interactor = player.get_node("Interactor") as Interactor
	await _physics_frames(4)
	_check(player.global_position.x < 160.0 and player.is_on_floor(), "chega junto à porta pela qual entrou")
	var letter := room.get_node("Interacoes/Carta") as Inspectable
	var street_door := room.get_node("Interacoes/PortaDaRua") as SceneDoor
	player.position.x = 802.0
	await _physics_frames(4)
	_check(letter.visible and not street_door.can_interact(player) and interactor.current_target != street_door, "a saída fica indisponível antes da leitura")
	player.position.x = 754.0
	await _physics_frames(4)
	_check(interactor.current_target == letter, "carta está na área do envelope")
	_tap(&"interact")
	var inspection := room.get_node("InspectionUI") as InspectionUI
	_check(inspection.panel.visible and inspection.title_label.text == "Carta na porta", "interação abre conteúdo da carta")
	var paper_style := inspection.panel.get_theme_stylebox("panel") as StyleBoxTexture
	_check(paper_style != null and paper_style.texture == inspection.paper_texture and inspection.body_label.text == letter.content.body, "a mensagem é desenhada sobre o papel da carta")
	_check(_plays(letter.interaction_sound), "abrir carta toca o efeito de papel")
	_check(GameState.is_event_complete(LETTER_ID) and not letter.visible, "a carta desaparece quando a leitura é registrada")
	await _physics_frames(4)
	_check(inspection.panel.visible and DialogueManager.blocks_interaction(), "texto continua aberto e bloqueia a saída durante a leitura")
	_tap(&"ui_cancel")
	_check(_plays(LETTER_CLOSE) and not _plays(PANEL_CLOSE), "guardar carta toca a dobra de papel")
	await _physics_frames(4)
	_check(not inspection.panel.visible and not get_tree().paused and get_tree().current_scene == room, "fechar carta devolve o controle na sala")

	Input.action_press(&"move_right")
	await _physics_frames(32)
	Input.action_release(&"move_right")
	await _physics_frames(4)
	_check(interactor.current_target == room.get_node("Interacoes/PortaDaRua"), "avançar após o envelope seleciona a saída da rua")
	_tap(&"interact")
	await _wait_for_travel()
	var street := get_tree().current_scene
	_check(street.scene_file_path == STREET and not get_tree().paused, "porta da sala leva à rua")
	if street.scene_file_path != STREET:
		_finish()
		return

	player = street.get_node("Player") as CharacterBody2D
	interactor = player.get_node("Interactor") as Interactor
	sprite = player.get_node("Zahra") as AnimatedSprite2D
	var street_entrance := street.get_node("Entradas/DaSala") as Marker2D
	var mission_point := street.get_node("PontoDoSebastiao") as Marker2D
	await _physics_frames(8)
	_check(player.global_position.distance_to(street_entrance.global_position) < 2.0 and player.is_on_floor(), "Zahra chega diante de casa sobre a calçada")
	_check(AudioManager._music_cue == null, "a entrada da rua começa em silêncio")
	var works_barrier := street.get_node("InterdicaoDaCalcada") as StaticBody2D
	Input.action_press(&"move_left")
	await _physics_frames(150)
	Input.action_press(&"jump")
	await _physics_frames(56)
	Input.action_release(&"jump")
	Input.action_release(&"move_left")
	_check(absf(PlatformMotion.bounds(player).position.x - PlatformMotion.bounds(works_barrier).end.x) < 3.0, "o cavalete com fita barra a calçada e não deixa pular a interdição")
	await _check_street_interactions(street, player, interactor)
	Input.action_press(&"move_right")
	Input.action_press(&"run")
	for frame in range(820):
		if player.global_position.x >= mission_point.global_position.x:
			break
		await get_tree().physics_frame
	Input.action_release(&"move_right")
	Input.action_release(&"run")
	_check(player.global_position.x >= mission_point.global_position.x and player.is_on_floor() and not sprite.flip_h, "a rua é caminhável até o ponto da missão")
	_check(AudioManager._music_cue == WALK_MUSIC, "a caminhada pela rua aciona a primeira frase")
	await _check_photo_mission(player, interactor, mission_point.get_node("MissaoFoto"))
	Input.action_press(&"move_left")
	Input.action_press(&"run")
	for frame in range(820):
		if player.global_position.x <= street_entrance.global_position.x:
			break
		await get_tree().physics_frame
	Input.action_release(&"move_left")
	Input.action_release(&"run")
	await _physics_frames(8)
	_check(interactor.current_target == street.get_node("PortaDaZahra") and sprite.flip_h, "voltar pela calçada oferece a porta de casa")
	_tap(&"interact")
	await _wait_for_travel()
	room = get_tree().current_scene
	_check(room.scene_file_path == LIVING_ROOM, "porta de casa retorna à sala")
	if room.scene_file_path != LIVING_ROOM:
		_finish()
		return

	player = room.get_node("Player") as CharacterBody2D
	interactor = player.get_node("Interactor") as Interactor
	await _physics_frames(4)
	_check(player.safe_spawn == room.get_node("Entradas/DaRua").global_position and player.is_on_floor(), "retorno da rua usa entrada próxima da saída")
	_check(not room.get_node("Interacoes/Carta").visible and interactor.current_target == room.get_node("Interacoes/PortaDaRua"), "revisitar a sala preserva a carta recolhida e a saída liberada")
	_tap(&"interact")
	await _wait_for_travel()
	street = get_tree().current_scene
	_check(street.scene_file_path == STREET, "a saída pode ser usada novamente após a entrega")
	if street.scene_file_path != STREET:
		_finish()
		return
	var restored_mission := street.get_node("PontoDoSebastiao/MissaoFoto")
	var restored_gate := restored_mission.get_node("Portinhola") as StaticBody2D
	var restored_crate := restored_mission.get_node("Caixa") as GrabbableBody2D
	await _physics_frames(4)
	_check(PlatformMotion.bounds(restored_gate).end.y < PlatformMotion.bounds(restored_crate).position.y, "a porta continua aberta ao revisitar a rua")
	_check(restored_mission.get_node("InteriorDoGalpao").visible, "o galpão permanece visível com a porta aberta")
	_check(not restored_mission.get_node("InteriorDoGalpao/Envelope").visible and GameState.get_flag(DELIVERY_FLAG), "foto recolhida e entrega se mantêm ao revisitar a rua")
	await _physics_frames(30)
	_check(AudioManager._music_cue == null, "revisitar a rua após a entrega conserva o silêncio")
	_tap(&"interact")
	await _wait_for_travel()
	room = get_tree().current_scene
	_check(room.scene_file_path == LIVING_ROOM, "é possível voltar à sala depois da revisita")
	if room.scene_file_path != LIVING_ROOM:
		_finish()
		return
	player = room.get_node("Player") as CharacterBody2D
	interactor = player.get_node("Interactor") as Interactor
	player.position.x = 115.0
	await _physics_frames(4)
	_check(interactor.current_target == room.get_node("Interacoes/PortaDoQuarto"), "porta de retorno fica disponível depois da leitura")
	_tap(&"interact")
	await _wait_for_travel()
	room = get_tree().current_scene
	_check(room.scene_file_path == BEDROOM and room.get_node("Player").safe_spawn.x == 711.0, "retorno usa entrada junto à porta do quarto")
	_check(GameState.is_event_complete(LETTER_ID), "trocar de cena preserva a leitura")
	if room.scene_file_path == BEDROOM:
		player = room.get_node("Player") as CharacterBody2D
		Input.action_press(&"move_left")
		await _physics_frames(125)
		Input.action_release(&"move_left")
		_check(player.position.x < 425.0 and not DialogueManager.is_active, "voltar ao quarto e atravessar o gatilho não repete o pensamento")
		# Deixa o último efeito de passos terminar antes de fechar o runner.
		await _physics_frames(45)
	await _check_saved_epilogue()
	_finish()


func _check_opening_thought(room: Node, player: CharacterBody2D) -> void:
	var dialogue_ui := room.get_node("DialogueUI")
	_check(not DialogueManager.is_active and not dialogue_ui.panel.visible, "quarto começa com o controle disponível")
	Input.action_press(&"move_right")
	for frame in range(45):
		if DialogueManager.is_active:
			break
		await get_tree().physics_frame
	_check(DialogueManager.is_active and dialogue_ui.panel.visible and dialogue_ui.speaker_name.text == "Zahra", "primeiros passos abrem o pensamento da Zahra")
	_check(dialogue_ui.portrait.position.x < dialogue_ui.panel.get_rect().get_center().x and dialogue_ui.portrait.size.y > dialogue_ui.panel.size.y, "retrato grande ocupa o lado esquerdo acima da caixa de fala")
	_check(GameState.is_event_complete(THOUGHT_ID), "o pensamento é marcado na partida")
	await _physics_frames(10)
	var stopped_at := player.position.x
	await _physics_frames(6)
	_check(is_equal_approx(player.position.x, stopped_at), "diálogo bloqueia o deslocamento")
	_tap(&"interact")
	await _physics_frames(3)
	_tap(&"interact")
	await _physics_frames(8)
	_check(not DialogueManager.is_active and not dialogue_ui.panel.visible and player.position.x > stopped_at, "fechar o pensamento devolve o controle")
	Input.action_release(&"move_right")
	player.restore_safe_position()
	await _physics_frames(5)


func _check_street_interactions(street: Node2D, player: CharacterBody2D, interactor: Interactor) -> void:
	var phone := street.get_node("Orelhao") as Interactable
	var poster := street.get_node("CartazDaRoda") as Inspectable
	var inspection := street.get_node("PontoDoSebastiao/MissaoFoto/InspectionUI") as InspectionUI
	var progress := GameState.export_data()

	Input.action_press(&"run")
	await _walk_to_x(player, phone.global_position.x)
	Input.action_release(&"run")
	await _physics_frames(4)
	_check(interactor.current_target == phone and not _plays(phone.interaction_sound), "o orelhão aparece na aproximação e aguarda a interação")
	_tap(&"interact")
	var voices := AudioManager._voices.filter(
		func(voice: Node) -> bool: return voice.get_meta("cue") == phone.interaction_sound
	)
	var tone := voices[0] as AudioStreamPlayer2D if voices.size() == 1 else null
	_check(tone != null and tone.bus == &"SFX" and is_equal_approx(tone.stream.get_length(), 1.0), "interagir com o orelhão toca um segundo de áudio espacial")
	_check(not GameplayContext.controls_blocked(player) and not DialogueManager.blocks_interaction(), "testar o orelhão mantém os controles livres")
	_tap(&"interact")
	_check(tone != null and AudioManager._voices.has(tone), "apertar de novo durante o tom não reinicia o som")

	Input.action_press(&"run")
	await _walk_to_x(player, poster.global_position.x, 320)
	Input.action_release(&"run")
	await _physics_frames(6)
	_check(interactor.current_target == poster and not inspection.panel.visible, "o cartaz aparece na aproximação e aguarda a leitura")
	_tap(&"interact")
	_check(inspection.panel.visible and inspection.title_label.text == "Roda de samba", "interagir com o cartaz abre o painel de leitura da rua")
	_check(inspection.body_label.text == "Domingo, às quatro.\nDona Lúcia abre a roda de samba.\nPode trazer cadeira.", "o cartaz apresenta o convite de Dona Lúcia")
	var poster_art := poster.get_node("Arte") as Sprite2D
	_check(poster_art.texture != null and inspection.image_view.visible and inspection.image_view.texture == poster_art.texture, "o cartaz usa a mesma ilustração no poste e na leitura")
	_check(inspection.veil.visible and inspection.close_button.has_focus() and inspection.close_button.text == "Fechar", "ler o cartaz destaca o painel e oferece o botão Fechar")
	await _physics_frames(2)
	_tap(&"ui_cancel")
	_check(_plays(PANEL_CLOSE), "fechar o cartaz toca o efeito de interface")
	await _physics_frames(4)
	_check(not inspection.panel.visible and not GameplayContext.controls_blocked(player) and interactor.current_target == poster, "fechar o cartaz devolve o controle e permite reler")
	_tap(&"interact")
	_check(inspection.panel.visible and GameState.export_data() == progress, "reler o cartaz não altera o progresso da foto")
	await _physics_frames(2)
	_tap(&"ui_cancel")
	await _physics_frames(4)


func _check_photo_mission(player: CharacterBody2D, interactor: Interactor, mission: Node2D) -> void:
	var npc := mission.get_node("SeuSebastiao") as Interactable
	var grandfather := mission.get_node("Vo") as Interactable
	var gate := mission.get_node("Portinhola") as StaticBody2D
	var depot := mission.get_node("InteriorDoGalpao") as Node2D
	var chain := depot.get_node("Corrente") as FlagInteractable
	var crate := mission.get_node("Caixa") as GrabbableBody2D
	var ceiling := depot.get_node("Teto") as StaticBody2D
	var shelf := depot.get_node("Estante") as StaticBody2D
	var envelope := depot.get_node("Envelope") as Inspectable
	var inspection := mission.get_node("InspectionUI") as InspectionUI
	var crate_start := crate.global_position.x
	var crate_goal := crate.rail_end.global_position.x
	var crate_height := PlatformMotion.bounds(crate).size.y
	var gate_bounds := PlatformMotion.bounds(gate)
	var player_half_width := PlatformMotion.bounds(player).size.x * 0.5
	var crate_approach := player_half_width + PlatformMotion.bounds(crate).size.x * 0.5 + 4.0
	var shelf_left := PlatformMotion.bounds(shelf).position.x
	var ground_y := player.global_position.y
	await _physics_frames(4)
	_check(interactor.current_target == npc and not grandfather.can_interact(player), "Seu Sebastião apresenta a missão e o vô espera a foto")
	_check(not depot.visible and not chain.can_select(player), "o interior e a corrente ficam escondidos do lado de fora")
	_check(crate_height < PlatformMotion.bounds(player).size.y, "o caixote é mais baixo que Zahra")
	_tap(&"interact")
	_check(DialogueManager.is_active and GameState.is_event_complete("rua/pedido_da_foto"), "a conversa registra o pedido")
	await _finish_conversation()
	_check(not DialogueManager.is_active, "concluir as falas devolve o controle")
	_check(AudioManager._music_cue == null, "o pedido encerra a caminhada antes da aproximação do depósito")

	await _walk_to_x(player, crate_start - crate_approach)
	await _physics_frames(5)
	Input.action_press(&"grab")
	Input.action_press(&"move_right")
	await _physics_frames(90)
	Input.action_release(&"move_right")
	_check(player.is_grabbing() and crate.global_position.x > crate_start, "Zahra pode testar o caixote junto à porta")
	_check(PlatformMotion.bounds(crate).end.x <= PlatformMotion.bounds(gate).position.x + 1.0 and interactor.current_target != chain, "porta baixa barra o caixote e a corrente fica fora de alcance")
	Input.action_release(&"grab")
	await _physics_frames(5)
	Input.action_press(&"grab")
	Input.action_press(&"move_left")
	await _physics_frames(90)
	Input.action_release(&"move_left")
	Input.action_release(&"grab")
	await _physics_frames(6)
	_check(absf(crate.global_position.x - crate_start) < 1.0, "o caixote pode ser puxado de volta para liberar o acesso")

	Input.action_press(&"jump")
	Input.action_press(&"move_right")
	await _physics_frames(72)
	Input.action_release(&"jump")
	Input.action_release(&"move_right")
	_check(player.is_on_floor() and player.global_position.x > crate_start + 30.0 and player.global_position.x < gate.global_position.x, "a Zahra passa pelo caixote e a porta bloqueia tanto em pé quanto no salto")
	Input.action_press(&"crouch")
	var inside_x := gate_bounds.end.x + player_half_width + 4.0
	await _walk_to_x(player, gate_bounds.get_center().x + 4.0)
	_check(depot.visible and PlatformMotion.bounds(player).position.x < gate_bounds.end.x, "o interior aparece durante a travessia do batente")
	await _walk_to_x(player, inside_x, 120)
	Input.action_release(&"crouch")
	await _physics_frames(8)
	_check(player.global_position.x > gate.global_position.x and not player.is_crouching, "Zahra entra agachada e consegue levantar")
	_check(depot.visible and not chain.activated, "passar pela fresta revela o interior com a porta ainda baixa")

	Input.action_press(&"crouch")
	await _walk_to_x(player, gate_bounds.get_center().x)
	Input.action_release(&"crouch")
	await _physics_frames(8)
	_check(depot.visible and player.is_crouching, "ao voltar pela fresta o galpão segue visível e Zahra continua agachada")
	Input.action_press(&"crouch")
	await _walk_to_x(player, gate_bounds.position.x - player_half_width - 4.0)
	Input.action_release(&"crouch")
	await _physics_frames(8)
	_check(not depot.visible and not player.is_crouching, "o galpão escurece depois de Zahra sair por inteiro")
	Input.action_press(&"crouch")
	await _walk_to_x(player, inside_x, 120)
	Input.action_release(&"crouch")
	await _walk_to_x(player, chain.global_position.x - 18.0)
	await _physics_frames(6)
	_check(interactor.current_target == chain, "a corrente se torna utilizável do lado de dentro")
	_tap(&"interact")
	await _physics_frames(14)
	var shutter := gate.get_node("Vao/Cortina") as Polygon2D
	var moving_gate_y := PlatformMotion.bounds(gate).end.y
	_check(moving_gate_y < gate_bounds.end.y and moving_gate_y > gate.global_position.y + 11.0, "a porta passa por posições intermediárias ao abrir")
	_check(absf(shutter.global_position.y + gate_bounds.size.y - moving_gate_y) < 1.0, "a colisão sobe junto com os frisos")
	await _physics_frames(29)
	_check(chain.activated and PlatformMotion.bounds(gate).end.y < PlatformMotion.bounds(crate).position.y, "acionar a corrente levanta a porta acima do caixote")

	await _walk_to_x(player, shelf_left - 18.0)
	await _physics_frames(5)
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	var offered_in_air := false
	for frame in range(60):
		await get_tree().physics_frame
		offered_in_air = offered_in_air or interactor.current_target == envelope
	Input.action_release(&"jump")
	Input.action_release(&"move_right")
	_check(not offered_in_air and player.global_position.x < shelf_left, "o salto direto do chão não oferece a foto")

	await _walk_to_x(player, crate_start + crate_approach, 180)
	await _physics_frames(5)
	Input.action_press(&"jump")
	await _walk_to_x(player, crate_start - crate_approach, 55)
	await _physics_frames(48)
	Input.action_release(&"jump")
	await _walk_to_x(player, crate_start - crate_approach, 32)
	await _physics_frames(6)
	_check(depot.visible, "o interior fica visível da rua depois de levantar a porta")
	Input.action_press(&"grab")
	Input.action_press(&"move_right")
	await _physics_frames(340)
	_check(player.is_grabbing() and absf(crate.global_position.x - crate_goal) < 1.0, "o caixote cruza a porta aberta e chega à estante")
	Input.action_release(&"grab")
	Input.action_release(&"move_right")
	await _physics_frames(6)

	Input.action_press(&"jump")
	await _walk_to_x(player, crate_goal - 10.0, 32)
	await _physics_frames(48)
	Input.action_release(&"jump")
	await _physics_frames(5)
	_check(player.is_on_floor() and absf(player.global_position.y - (ground_y - crate_height)) < 2.0, "o salto aterrissa sobre o caixote")
	_check(interactor.current_target == envelope, "a foto fica ao alcance das mãos a partir do caixote")
	var music_player: AudioStreamPlayer = AudioManager._music[AudioManager._music_index]
	var search_stream := music_player.stream as AudioStreamOggVorbis
	_check(AudioManager._music_cue == SEARCH_MUSIC and music_player.playing and search_stream != null and search_stream.loop, "a busca no depósito mantém um loop discreto")
	_tap(&"interact")
	await _physics_frames(4)
	_check(inspection.panel.visible and inspection.title_label.text == "A primeira roda da nossa rua", "pegar a foto abre a inspeção")
	_check(inspection.copy.theme_type_variation == &"ReadingPaper" and not inspection.image_view.visible and inspection.close_button.text == "Guardar foto", "a inspeção mostra o verso anotado e oferece Guardar foto")
	_check(envelope.has_read and not envelope.visible and GameState.is_event_complete("rua/foto_da_primeira_roda"), "a foto sai de cima da estante e fica com Zahra")
	_check(AudioManager._music_cue == null and music_player.playing, "pegar a foto inicia a saída gradual da música da busca")
	_tap(&"ui_cancel")
	await _physics_frames(4)

	var highest_head := PlatformMotion.bounds(player).position.y
	Input.action_press(&"jump")
	for frame in range(55):
		await get_tree().physics_frame
		highest_head = minf(highest_head, PlatformMotion.bounds(player).position.y)
	Input.action_release(&"jump")
	var ceiling_y := PlatformMotion.bounds(ceiling).end.y
	_check(absf(highest_head - ceiling_y) < 1.0 and player.is_on_floor(), "o forro segura o salto acima do caixote e permite voltar para ele")

	await _walk_to_x(player, grandfather.global_position.x + 25.0, 180)
	await _physics_frames(5)
	_check(interactor.current_target == grandfather, "voltar pela porta alta oferece entregar a foto ao vô")
	_tap(&"interact")
	_check(DialogueManager.is_active and GameState.get_flag(DELIVERY_FLAG), "a entrega abre a conversa final e registra a entrega")
	_check(AudioManager._music_cue == null and not music_player.playing, "a conversa final começa depois da saída da trilha de busca")
	DialogueManager.next_line()
	var dialogue_ui := mission.get_node("DialogueUI")
	_check(dialogue_ui.speaker_name.text == "Vô" and dialogue_ui.portrait.visible, "o vô também tem retrato na conversa final")
	await _finish_conversation()
	var epilogue := mission.get_node("Epilogue") as ZahraEpilogue
	_check(epilogue.photo_screen.visible and DialogueManager.inspection_active and epilogue.continue_button.has_focus(), "encerrar a conversa revela a foto e dá foco ao botão Continuar")
	_check(AudioManager._music_cue == DELIVERY_MUSIC and not (DELIVERY_MUSIC.streams[0] as AudioStreamOggVorbis).loop, "a revelação toca a frase final uma vez")
	_check(not GameState.is_event_complete(ZahraEpilogue.COMPLETED_EVENT) and not SaveManager.has_save(), "a foto pode ser vista antes de confirmar a conclusão")
	var ending_position := player.position
	Input.action_press(&"move_left")
	_tap(&"pause")
	await _physics_frames(6)
	Input.action_release(&"move_left")
	_check(player.position.is_equal_approx(ending_position) and not get_tree().paused, "a foto bloqueia movimento e impede o menu de pausa")

	var temp_path: String = SaveManager.temp_path
	SaveManager.temp_path = _save_dir.path_join("inexistente/save.tmp")
	_tap(&"ui_accept")
	await _physics_frames(4)
	var credits: CanvasLayer = epilogue.credits
	_check(credits.screen.visible and credits.screen.color == Color.BLACK and not epilogue.photo_screen.visible, "Continuar abre os créditos em tela preta")
	var roll_top: float = credits.roll.position.y
	await _physics_frames(8)
	_check(credits.roll.position.y < roll_top and credits.skip_button.has_focus() and not credits.final_screen.visible, "nomes sobem antes de mostrar a mensagem final")
	_tap(&"ui_accept")
	_check(credits.final_screen.visible and credits.retry_button.has_focus() and not SaveManager.has_save() and not GameState.is_event_complete(ZahraEpilogue.COMPLETED_EVENT), "pular a rolagem mantém a nova tentativa disponível")
	SaveManager.temp_path = temp_path
	_tap(&"ui_accept")
	await _physics_frames(4)
	var save: Dictionary = SaveManager.read_save()
	_check(save.get("scene") == STREET and _save_contains_ending(save), "nova tentativa grava a conclusão na rua")
	_check(not credits.retry_button.visible and credits.close_button.has_focus(), "salvar remove a mensagem de erro e devolve o foco à saída")
	_tap(&"ui_accept")
	await _physics_frames(5)
	_check(not credits.screen.visible and not DialogueManager.inspection_active and not get_tree().paused, "Voltar à rua devolve o controle e fecha os créditos")
	_check(player.position.distance_to(ending_position) < 0.1 and grandfather.get_prompt_text(player) == "Rever o final", "é possível rever o final em frente ao vô")
	_check(not npc.can_select(player), "Seu Sebastião deixa de oferecer o pedido depois da entrega")


func _check_saved_epilogue() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)
	await get_tree().scene_changed
	var street := await _continue_to_street()
	if street == null:
		return
	var player := street.get_node("Player") as CharacterBody2D
	var entrance := street.get_node("Entradas/DaSala") as Marker2D
	_check(player.position.distance_to(entrance.position) < 2.0, "Continuar carrega a entrada segura da rua após o final")
	var grandfather := street.get_node(MISSION_PATH + "/Vo") as Interactable
	var epilogue := street.get_node(MISSION_PATH + "/Epilogue") as ZahraEpilogue
	_check(not epilogue.photo_screen.visible and grandfather.get_prompt_text(player) == "Rever o final", "carregar a partida concluída permite rever o final")
	player.position.x = grandfather.global_position.x + 25.0
	await _physics_frames(8)
	_tap(&"interact")
	_check(DialogueManager.is_active, "Rever o final inicia novamente a conversa")
	DialogueManager.end_dialogue()
	await _physics_frames(4)
	_check(not epilogue.photo_screen.visible, "interromper a conversa não abre o epílogo")
	_tap(&"interact")
	await _finish_conversation()
	_tap(&"ui_accept")
	await _physics_frames(4)
	var credits: CanvasLayer = epilogue.credits
	_check(credits.screen.visible and not FileAccess.file_exists(SaveManager.backup_path), "rever os créditos não regrava a conclusão")
	credits._process(120.0)
	_check(credits.final_screen.visible and credits.close_button.has_focus(), "ao terminar a rolagem aparece o agradecimento e a opção Voltar à rua")
	_tap(&"ui_down")
	_check(credits.menu_button.has_focus(), "a navegação chega à opção Menu principal")
	_tap(&"ui_accept")
	await _physics_frames(3)
	_check(SceneTransition.is_active(), "sair pelos créditos usa a transição do jogo")
	await _wait_for_travel()
	_check(get_tree().current_scene.scene_file_path == MAIN_MENU, "Menu principal retorna ao menu e libera a pausa")
	if get_tree().current_scene.scene_file_path != MAIN_MENU:
		return

	street = await _continue_to_street()
	if street == null:
		return
	var legacy := GameState.export_data()
	legacy["completed_events"].erase(ZahraEpilogue.COMPLETED_EVENT)
	GameState.import_data(legacy)
	_check(SaveManager.save_game(), "prepara save antigo com a entrega e sem a conclusão")
	get_tree().change_scene_to_file(MAIN_MENU)
	await get_tree().scene_changed
	street = await _continue_to_street()
	if street == null:
		return
	player = street.get_node("Player")
	grandfather = street.get_node(MISSION_PATH + "/Vo")
	epilogue = street.get_node(MISSION_PATH + "/Epilogue")
	_check(grandfather.get_prompt_text(player) == "Ver o final", "save antigo com foto entregue oferece Ver o final")
	player.position.x = grandfather.global_position.x + 25.0
	await _physics_frames(8)
	_tap(&"interact")
	await _finish_conversation()
	_tap(&"ui_accept")
	await _physics_frames(4)
	var upgraded: Dictionary = SaveManager.read_save()
	_check(epilogue.credits.screen.visible and _save_contains_ending(upgraded), "partida antiga pode concluir e gravar o epílogo")
	if epilogue.credits.screen.visible:
		_tap(&"ui_cancel")
		_tap(&"ui_accept")
		await _physics_frames(24)


func _save_contains_ending(save: Dictionary) -> bool:
	var world: Dictionary = save.get("world", {})
	return ZahraEpilogue.COMPLETED_EVENT in world.get("completed_events", [])


func _continue_to_street() -> Node:
	var menu := get_tree().current_scene
	_check(not menu.continue_button.disabled, "o menu oferece Continuar com o save da rua")
	menu.continue_button.pressed.emit()
	await _physics_frames(8)
	var scene := get_tree().current_scene
	_check(scene.scene_file_path == STREET, "Continuar retorna à rua")
	return scene if scene.scene_file_path == STREET else null


func _walk_to_x(player: CharacterBody2D, target_x: float, frame_limit: int = 130) -> void:
	var direction := 1.0 if player.global_position.x < target_x else -1.0
	var action := &"move_right" if direction > 0.0 else &"move_left"
	Input.action_press(action)
	for frame in range(frame_limit):
		if (target_x - player.global_position.x) * direction <= 0.0:
			break
		await get_tree().physics_frame
	Input.action_release(action)


func _finish_conversation() -> void:
	for step in range(12):
		if not DialogueManager.is_active:
			break
		await _physics_frames(2)
		_tap(&"interact")
	await _physics_frames(4)


func _finish() -> void:
	for path in [SaveManager.save_path, SaveManager.temp_path, SaveManager.backup_path, SaveManager.backup_temp_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(_save_dir)
	print("Interiores: %d verificações, %d falhas." % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
