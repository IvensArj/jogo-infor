extends Node

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("ESSENTIALS: " + label)

func frames() -> void:
	for frame in range(8):
		await get_tree().physics_frame
		await get_tree().process_frame

func _ready() -> void:
	get_tree().current_scene = null
	run.call_deferred()

func run() -> void:
	var marker := Marker2D.new()
	marker.position = Vector2(80, 120)
	add_child(marker)
	var actor = load("res://gameplay/player/player.tscn").instantiate()
	actor.spawn_point = marker
	add_child(actor)
	actor.set_physics_process(false)
	check(actor.safe_spawn == marker.global_position, "entrada explícita independe da posição do Player")
	check(actor.has_node("Visual") and actor.get_node("Visual").visible, "personagem base possui visual")
	actor.position = Vector2(5000, 5000)
	actor.restore_safe_position()
	check(actor.global_position == marker.global_position, "retorno usa entrada configurada")
	actor.free()
	marker.free()
	var previous_levels: Dictionary = AudioManager.levels.duplicate()
	AudioManager.set_volume(&"Music", 0.4)
	check(AudioManager.save_settings("user://missing_essentials_directory/settings.cfg") != OK, "simula falha de preferências")
	check(AudioManager._dirty_settings and AudioManager._save_remaining > 0, "falha mantém tentativa pendente com intervalo")
	AudioManager.levels = previous_levels
	# Finaliza a tentativa sem escrever no arquivo normal de preferências.
	var temporary := "user://essentials_%s.cfg" % OS.get_process_id()
	check(AudioManager.save_settings(temporary) == OK and not AudioManager._dirty_settings, "sucesso limpa pendência")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
	get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")
	await frames()
	var menu := get_tree().current_scene
	menu.first_level_path = "res://tests/broken_ready.tscn"
	menu._on_new_game()
	await frames()
	check(get_tree().current_scene == menu and not menu._busy, "falha tardia restaura menu disponível")
	check(not menu.status_label.text.is_empty() and not menu.new_game_button.disabled, "falha aparece na interface e permite recuperar")
	var legacy: Node = load("res://systems/pause_menu.tscn").instantiate()
	add_child(legacy)
	check(legacy.has_node("AudioSettings"), "menu legado herda implementação completa")
	legacy.free()
	print("Essentials: %d verificações, %d falhas." % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
