extends "res://tests/platform_fixture.gd"


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	if "--tiles-only" in OS.get_cmdline_user_args():
		await _test_tiles()
		await finish("DESCER/TILES")
		return
	for hz in [60, 120]:
		Engine.physics_ticks_per_second = hz
		for jump_first in [false, true]:
			await reset_fixture()
			body(Vector2(0, 8), Vector2(400, 16), true)
			body(Vector2(0, 108), Vector2(400, 16), true)
			body(Vector2(0, 210), Vector2(800, 20))
			await tick(5)
			check(player.is_on_floor(), "apoio inicial atravessável")
			Input.action_press("crouch")
			await tick(5)
			check(player.is_on_floor() and not player.drop_controller.is_active(), "baixo sozinho agacha")
			if jump_first:
				Input.action_release("crouch")
				await tick(2)
				Input.action_press("jump")
				Input.action_press("crouch")
			else:
				Input.action_press("jump")
			await tick(2)
			check(player.velocity.y > 0 and player.drop_controller.is_active(), "combinação inicia queda sem salto")
			check(player.jump_buffer_timer == 0 and not player.floor_jump_available, "consome buffer e coyote")
			await tick(hz)
			check(player.is_on_floor() and absf(PlatformMotion.bounds(player).end.y - 100) < 0.5, "plataforma inferior segura Player")
			check(not player.drop_controller.is_active(), "restaura colisão após travessia")
			check(player.get_collision_exceptions().is_empty(), "nenhuma exceção restante")
			await tick(10)
			check(player.is_on_floor() and absf(PlatformMotion.bounds(player).end.y - 100) < 0.5, "botão mantido não atravessa próximo andar")
			Input.action_release("jump")
			await tick(2)
			Input.action_press("jump")
			await tick(hz)
			check(player.is_on_floor() and absf(PlatformMotion.bounds(player).end.y - 200) < 0.5, "novo aperto desce ao próximo andar")
	await _test_rejections()
	await _test_tiles()
	await _test_cleanup()
	await _test_jump_from_below()
	await finish("DESCER")


func _test_rejections() -> void:
	Engine.physics_ticks_per_second = 60
	for kind in ["solid", "mixed", "tight"]:
		await reset_fixture()
		if kind == "solid":
			body(Vector2(0, 10), Vector2(400, 20))
		else:
			body(Vector2(0, 8), Vector2(400, 16), true)
			if kind == "mixed":
				body(Vector2(12, 10), Vector2(12, 20))
			else:
				body(Vector2(0, 35), Vector2(400, 10))
		await tick(5)
		Input.action_press("crouch")
		await tick(2)
		Input.action_press("jump")
		await tick(6)
		check(not player.drop_controller.is_active() and player.is_on_floor(), "recusa descida: " + kind)
		check(player.get_collision_exceptions().is_empty(), "recusa sem exceções: " + kind)


func _test_tiles() -> void:
	await reset_fixture(Vector2(0, -16))
	var tiles := TileMapLayer.new()
	tiles.physics_quadrant_size = 1
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(32, 32)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, 16)
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = ImageTexture.create_from_image(image)
	atlas.texture_region_size = Vector2i(32, 32)
	atlas.create_tile(Vector2i.ZERO)
	tile_set.add_source(atlas, 0)
	var data := atlas.get_tile_data(Vector2i.ZERO, 0)
	data.set_collision_polygons_count(0, 1)
	data.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-16, -16), Vector2(16, -16), Vector2(16, 0), Vector2(-16, 0)]))
	data.set_collision_polygon_one_way(0, 0, true)
	tiles.tile_set = tile_set
	for x in range(-4, 5):
		tiles.set_cell(Vector2i(x, 0), 0, Vector2i.ZERO)
	tiles.position.y = 0
	fixture.add_child(tiles)
	body(Vector2(0, 110), Vector2(800, 20))
	await tick(8)
	Input.action_press("crouch")
	await tick(2)
	Input.action_press("jump")
	Input.action_press("move_right")
	await tick(2)
	check(player.drop_controller.exclusions().size() == 9, "emendas incluem toda superfície contínua")
	await tick(60)
	check(player.is_on_floor() and absf(PlatformMotion.bounds(player).end.y - 100) < 0.5, "descida diagonal não prende em célula vizinha")
	check(player.get_collision_exceptions().is_empty(), "emendas limpam todos os RIDs")
	# Valida as migrações reais sem adicionar as fases à árvore.
	for path in ["res://scenes/levels/test_level.tscn", "res://scenes/levels/Cena1_test.tscn", "res://scenes/levels/test_terrain.tscn"]:
		var scene := load(path).instantiate() as Node
		var layers := scene.find_children("*", "TileMapLayer", true, false)
		for layer: TileMapLayer in layers:
			for cell in layer.get_used_cells():
				var tile := layer.get_cell_tile_data(cell)
				check(tile != null, "tile preservado na migração")
				if tile == null:
					continue
				for polygon in tile.get_collision_polygons_count(0):
					var one_way := tile.is_collision_polygon_one_way(0, polygon)
					check(layer.tile_set.get_physics_layer_collision_layer(0) == (16 if one_way else 1), "tile usa camada correta")
		scene.free()


func _test_cleanup() -> void:
	for kind in ["removed", "recovery", "watchdog"]:
		await reset_fixture()
		var platform := body(Vector2(0, 8), Vector2(400, 16), true)
		body(Vector2(0, 210), Vector2(800, 20))
		await tick(5)
		Input.action_press("crouch")
		await tick(2)
		Input.action_press("jump")
		await tick(2)
		check(player.drop_controller.is_active(), "prepara limpeza: " + kind)
		match kind:
			"removed": platform.queue_free()
			"recovery": player.restore_safe_position()
			"watchdog":
				player.set_physics_process(false)
				player.drop_controller.update(1.1)
				player.set_physics_process(true)
		await tick(3)
		check(not player.drop_controller.is_active(), "limpa travessia: " + kind)
		check(player.get_collision_exceptions().is_empty(), "limpa exceções: " + kind)
		check(is_equal_approx(player.floor_snap_length, 4), "restaura snap: " + kind)


func _test_jump_from_below() -> void:
	await reset_fixture(Vector2(0, 54))
	body(Vector2(0, 8), Vector2(400, 16), true)
	body(Vector2(0, 80), Vector2(800, 20))
	await tick(5)
	Input.action_press("jump")
	await tick(18)
	check(PlatformMotion.bounds(player).end.y < 0, "salto atravessa plataforma por baixo")
	await tick(60)
	check(player.is_on_floor() and absf(PlatformMotion.bounds(player).end.y) < 0.5, "salto aterrissa sobre plataforma")
