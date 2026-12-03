extends Node

var checks: int = 0
var failures: int = 0
var fixture: Node2D
var player: CharacterBody2D


func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("PLATAFORMAS: " + message)


func tick(frames: int = 1) -> void:
	for frame in frames:
		await get_tree().physics_frame
		await get_tree().process_frame


func reset_fixture(
	player_position: Vector2 = Vector2(0, -16),
	player_scene: PackedScene = preload("res://gameplay/player/player.tscn")
) -> void:
	for action in [&"grab", &"move_left", &"move_right", &"jump", &"dash", &"crouch"]:
		Input.action_release(action)
	if is_instance_valid(fixture):
		fixture.queue_free()
		await tick(2)
	fixture = Node2D.new()
	add_child(fixture)
	player = player_scene.instantiate()
	player.position = player_position
	fixture.add_child(player)
	player.get_node("GrabController").set_process(false)


func body(position: Vector2, size: Vector2, one_way: bool = false) -> StaticBody2D:
	var node := StaticBody2D.new()
	node.position = position
	node.collision_layer = 16 if one_way else 1
	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = size
	collision.shape = shape
	collision.one_way_collision = one_way
	node.add_child(collision)
	fixture.add_child(node)
	return node


func box(position: Vector2, kind: String = "light") -> GrabbableBody2D:
	var node := load("res://gameplay/objects/grabbable/%s_block.tscn" % kind).instantiate() as GrabbableBody2D
	node.position = position
	fixture.add_child(node)
	return node


func finish(label: String) -> void:
	for action in [&"grab", &"move_left", &"move_right", &"jump", &"dash", &"crouch"]:
		Input.action_release(action)
	if is_instance_valid(fixture):
		fixture.queue_free()
	await tick(2)
	print("%s: %d verificações, %d falhas" % [label, checks, failures])
	get_tree().quit(0 if failures == 0 else 1)

