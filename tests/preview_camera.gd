extends Node

# Captura reproduzível do laboratório. Executar com renderização, não --headless.
var directory: String = "res://.godot/camera-preview"
var failures: int = 0

func _ready() -> void:
	get_tree().current_scene = null
	run.call_deferred()

func settle(count: int = 30) -> void:
	for frame in range(count):
		await get_tree().physics_frame

func capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var error := get_viewport().get_texture().get_image().save_png(directory.path_join(name + ".png"))
	if error != OK:
		failures += 1
		push_error("Falha ao capturar câmera: " + name)

func run() -> void:
	Engine.max_fps = 60
	directory = directory.path_join("%dx%d" % [int(get_viewport().get_visible_rect().size.x), int(get_viewport().get_visible_rect().size.y)])
	print("Camera preview viewport: ", get_viewport().get_visible_rect().size)
	DirAccess.make_dir_recursive_absolute(directory)
	get_tree().change_scene_to_file("res://scenes/levels/camera_demo.tscn")
	await settle()
	var scene := get_tree().current_scene
	var camera := scene.get_node("Camera") as ModularCamera2D
	var actor := scene.get_node("Player") as CharacterBody2D
	actor.set_physics_process(false)
	await capture("01-fixed")
	actor.global_position = Vector2(2200, 510)
	camera.snap_to_target()
	await settle()
	await capture("02-follow")
	actor.global_position = Vector2(3600, -650)
	camera.snap_to_target()
	await settle()
	await capture("03-vertical")
	actor.global_position = Vector2(480, 510)
	camera.snap_to_target()
	var trigger := scene.get_node("TourTrigger") as GameplayEventTrigger
	if not trigger.interact(actor):
		failures += 1
		push_error("Efeito não iniciou a cutscene do laboratório.")
	for frame in range(600):
		await get_tree().physics_frame
		if DialogueManager.is_active:
			break
	if not DialogueManager.is_active:
		failures += 1
		push_error("A linha do tempo não chegou ao diálogo.")
	await settle(300)
	await capture("04-cutscene-dialogue")
	DialogueManager.end_dialogue()
	await settle(160)
	if is_instance_valid(camera.active_sequence) or GameplayContext.controls_blocked(actor):
		failures += 1
		push_error("Cutscene não devolveu o controle.")
	await capture("05-return")
	for fps in [30, 60, 120]:
		Engine.max_fps = fps
		actor.global_position = Vector2(1800, 510)
		camera.snap_to_target()
		for frame in range(60):
			actor.global_position.x += 260.0 / 60.0
			await get_tree().physics_frame
		if camera.global_position.distance_to(actor.global_position) > 600:
			failures += 1
		await capture("follow-%d-fps" % fps)
	print("Camera visual tests: %d falhas." % failures)
	get_tree().quit(0 if failures == 0 else 1)
