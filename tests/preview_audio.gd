extends Node

func _ready() -> void:
	get_tree().current_scene = null
	_preview.call_deferred()

func _preview() -> void:
	var tree := get_tree()
	var root := tree.root
	tree.change_scene_to_file("res://ui/main_menu/main_menu.tscn")
	for frame in range(12):
		await tree.process_frame
	var settings: AudioSettings = tree.current_scene.get_node("AudioSettings")
	settings.open()
	for size in [Vector2i(960, 720), Vector2i(640, 360), Vector2i(360, 640)]:
		root.size = size
		for frame in range(6):
			await tree.process_frame
		await RenderingServer.frame_post_draw
		var path := "res://.godot/audio-settings-%dx%d.png" % [size.x, size.y]
		root.get_texture().get_image().save_png(path)
		print("Preview: ", path)
		if size.y < 400:
			settings._focus_controls.back().grab_focus()
			for frame in range(6):
				await tree.process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/audio-settings-focus.png")
			settings._focus_controls.front().grab_focus()
	tree.quit()
