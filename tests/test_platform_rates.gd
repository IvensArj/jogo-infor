extends "res://tests/platform_fixture.gd"

var frame: int = 0
var hz: int = 60
var crate: GrabbableBody2D
var move_end: int
var drop_start: int


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		hz = int(args[0])
	Engine.physics_ticks_per_second = hz
	process_physics_priority = -100
	fixture = Node2D.new()
	add_child(fixture)
	player = preload("res://gameplay/player/player.tscn").instantiate()
	player.position = Vector2(0, -16)
	fixture.add_child(player)
	body(Vector2(0, 10), Vector2(2000, 20))
	body(Vector2(300, -92), Vector2(160, 16), true)
	crate = box(Vector2(46, 0))
	move_end = 12 + hz
	drop_start = move_end + 16


func _physics_process(_delta: float) -> void:
	frame += 1
	if frame == 10:
		Input.action_press("grab")
	elif frame == 12:
		Input.action_press("move_right")
	elif frame == move_end:
		Input.action_release("move_right")
		check(player.is_grabbing(), "vínculo permanece em FPS variável")
		check(crate.position.x > 116 and crate.position.x < 156, "velocidade independe de renderização")
		check(absf(crate.position.x - player.position.x - 46) < 4, "separação limitada em FPS variável")
	elif frame == move_end + 3:
		Input.action_release("grab")
	elif frame == move_end + 6:
		player.position = Vector2(300, -116)
		player.velocity = Vector2.ZERO
	elif frame == drop_start - 2:
		Input.action_press("crouch")
	elif frame == drop_start:
		Input.action_press("jump")
	elif frame == drop_start + 2:
		check(player.drop_controller.is_active() and player.velocity.y > 0, "descida inicia em FPS variável")
	elif frame == drop_start + hz:
		check(player.is_on_floor() and absf(PlatformMotion.bounds(player).end.y) < 0.5, "descida alcança piso em FPS variável")
		check(not player.drop_controller.is_active() and player.get_collision_exceptions().is_empty(), "descida limpa exceções em FPS variável")
		set_physics_process(false)
		finish.call_deferred("MATRIZ %d Hz / %d FPS" % [hz, Engine.max_fps])
