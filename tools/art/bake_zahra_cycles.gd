extends SceneTree

const Gait = preload("res://gameplay/player/zahra_gait.gd")
const SOURCE := "res://assets/sprites/player/zahra_motion.png"
const OUTPUT := "res://assets/sprites/player/zahra_cycles.png"
const INK := Color("#251b18")
const SHIRT := Color("#bd842e")
const SHIRT_LIGHT := Color("#d69d43")
const SHIRT_SHADOW := Color("#87541d")
const SKIN := Color("#a76b44")

var _head: Image


func _initialize() -> void:
	var texture := load(SOURCE) as Texture2D
	var source := texture.get_image() if texture != null else null
	if source == null or source.is_empty():
		push_error("Não foi possível ler a folha original da Zahra.")
		quit(1)
		return
	_head = source.get_region(Rect2i(160, 696, 129, 107))
	_head.convert(Image.FORMAT_RGBA8)
	_head.resize(30, 25, Image.INTERPOLATE_NEAREST)

	var atlas := Image.create_empty(Gait.FRAME_SIZE.x * Gait.FRAME_COUNT, Gait.FRAME_SIZE.y * 2, false, Image.FORMAT_RGBA8)
	var frame_bounds := Rect2i(Vector2i.ZERO, Gait.FRAME_SIZE)
	for row in range(2):
		for index in range(Gait.FRAME_COUNT):
			var phase := float(index) / Gait.FRAME_COUNT
			var frame := _draw_pose(phase, row == 1)
			atlas.blit_rect(frame, frame_bounds, Vector2i(index, row) * Gait.FRAME_SIZE)

	var error := atlas.save_png(OUTPUT)
	if error != OK:
		push_error("Não foi possível salvar os ciclos da Zahra.")
	else:
		print("Caminhada e corrida exportadas em ", OUTPUT)
	quit(int(error))


func _draw_pose(phase: float, running: bool) -> Image:
	var frame := Image.create_empty(Gait.FRAME_SIZE.x, Gait.FRAME_SIZE.y, false, Image.FORMAT_RGBA8)
	var bob := cos((phase - 0.04) * TAU * 2.0) * 1.15
	if running:
		bob = -cos((phase - 0.46) * TAU * 2.0) * 2.0
	var hip := Vector2(Gait.ANCHOR.x, 44.0 + bob)
	var neck := hip + (Vector2(5.5, -13.0) if running else Vector2(1.5, -14.0))
	var swing := -cos(phase * TAU)

	_draw_arm(frame, neck + Vector2(0.5, 2.0), -swing, running, false)
	_draw_leg(frame, hip + Vector2(-1.5, -0.3), Gait.sample_foot(phase + 0.5, running), false)
	_draw_leg(frame, hip + Vector2(0.8, 0.0), Gait.sample_foot(phase, running), true)
	_draw_shirt(frame, neck, hip)
	_draw_arm(frame, neck + Vector2(-2.5, 2.0), swing, running, true)
	var head_origin := Vector2i((neck - Vector2(19.0, 24.0)).round())
	frame.blend_rect(_head, Rect2i(Vector2i.ZERO, _head.get_size()), head_origin)
	return frame


func _draw_leg(frame: Image, hip: Vector2, foot: Vector3, near: bool) -> void:
	var boot := [
		Vector2(-3.0, -5.0), Vector2(2.6, -5.2), Vector2(3.1, -2.3),
		Vector2(6.1, -0.8), Vector2(6.9, 1.7), Vector2(5.5, 3.3),
		Vector2(-3.1, 3.3), Vector2(-4.0, 0.7)
	]
	var sole := Vector2(Gait.ANCHOR.x + foot.x, Gait.ANCHOR.y + foot.y)
	var bottom := -INF
	for corner: Vector2 in boot:
		bottom = maxf(bottom, corner.rotated(foot.z).y)
	var ankle := sole - Vector2(0.0, bottom)
	var knee := _bend_knee(hip, ankle - Vector2(0.0, 2.0))

	_tube(frame, hip, knee, ankle - Vector2(0.0, 3.0), Vector3(5.5, 4.6, 3.6), INK)
	_tube(frame, hip, knee, ankle - Vector2(0.0, 4.0), Vector3(4.6, 3.7, 2.7), Color("#405253") if near else Color("#283639"))
	if near:
		_tube(frame, hip + Vector2(1.4, 0), knee + Vector2(1.4, 0), ankle + Vector2(0.8, -5.0), Vector3(1.5, 1.2, 0.7), Color("#53645e"))

	_paint(frame, _transform(boot, ankle, foot.z, 1.0), INK)
	_paint(frame, _transform(boot, ankle, foot.z, 0.76), Gait.NEAR_BOOT_COLOR if near else Gait.FAR_BOOT_COLOR)
	var upper := [Vector2(-2.2, -3.4), Vector2(1.8, -3.6), Vector2(2.5, -0.8), Vector2(-2.5, -0.6)]
	_paint(frame, _transform(upper, ankle, foot.z, 1.0), Color("#a97148") if near else Color("#6b4635"))


func _bend_knee(hip: Vector2, ankle: Vector2) -> Vector2:
	var segment := ankle - hip
	var direction := segment.normalized()
	var forward := Vector2(direction.y, -direction.x)
	var half_length := maxf(segment.length() * 0.5, 1.0)
	var bend := sqrt(maxf(0.8, 14.8 * 14.8 - half_length * half_length))
	return (hip + ankle) * 0.5 + forward * bend


func _draw_shirt(frame: Image, neck: Vector2, hip: Vector2) -> void:
	var outline := [
		neck + Vector2(-3, -2), neck + Vector2(4, -0.5), neck + Vector2(7.5, 5),
		hip + Vector2(5.1, 0.7), hip + Vector2(-5.6, 0.8), neck + Vector2(-7, 5.5)
	]
	_paint(frame, PackedVector2Array(outline), INK)
	var fabric := [
		neck + Vector2(-2.6, -0.8), neck + Vector2(3.4, 0.4), neck + Vector2(6.4, 5.3),
		hip + Vector2(4.2, -0.4), hip + Vector2(-4.8, -0.4), neck + Vector2(-5.9, 5.9)
	]
	_paint(frame, PackedVector2Array(fabric), SHIRT)
	_paint(frame, PackedVector2Array([
		neck + Vector2(1, 2), neck + Vector2(4, 2.5), neck + Vector2(6, 6),
		hip + Vector2(4.3, -3), hip + Vector2(2.2, -4)
	]), SHIRT_LIGHT)
	_paint(frame, PackedVector2Array([
		hip + Vector2(-5, -2.6), hip + Vector2(4.8, -2.3),
		hip + Vector2(4.6, -0.3), hip + Vector2(-4.8, -0.4)
	]), SHIRT_SHADOW)
	var pendant := Vector2i((neck + Vector2(4.7, 6.1)).round())
	frame.fill_rect(Rect2i(pendant - Vector2i(1, 1), Vector2i(3, 4)), INK)
	frame.fill_rect(Rect2i(pendant, Vector2i(2, 2)), Color("#54877a"))


func _draw_arm(frame: Image, shoulder: Vector2, swing: float, running: bool, near: bool) -> void:
	var elbow := shoulder + Vector2(swing * (7.0 if running else 4.8), 7.5 if running else 9.5)
	var wrist := elbow + Vector2(5.5 + swing * 5.5 if running else 1.0 + swing * 3.9, 3.0 if running else 7.0)
	_tube(frame, shoulder, elbow, wrist, Vector3(3.7, 3.1, 2.45), INK)
	_tube(frame, shoulder, elbow, wrist - Vector2(0.0, 0.6), Vector3(2.9, 2.35, 1.7), SHIRT if near else SHIRT_SHADOW)
	var mitten := [Vector2(-2, -1.1), Vector2(1.2, -1.6), Vector2(2.4, 0.3), Vector2(1.3, 3.6), Vector2(-1.4, 3.2), Vector2(-2.6, 1.2)]
	var angle := (wrist - elbow).angle() - PI * 0.5
	_paint(frame, _transform(mitten, wrist, angle, 1.0), INK)
	_paint(frame, _transform(mitten, wrist, angle, 0.72), SKIN if near else Color("#764a34"))


func _tube(frame: Image, start: Vector2, joint: Vector2, end: Vector2, radius: Vector3, color: Color) -> void:
	var upper := (joint - start).normalized().orthogonal() * radius.x
	var middle := (end - start).normalized().orthogonal() * radius.y
	var lower := (end - joint).normalized().orthogonal() * radius.z
	_paint(frame, PackedVector2Array([
		start + upper, joint + middle, end + lower, end - lower, joint - middle, start - upper
	]), color)


func _transform(points: Array, anchor: Vector2, angle: float, scale: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point: Vector2 in points:
		result.append(anchor + point.rotated(angle) * scale)
	return result


func _paint(frame: Image, points: PackedVector2Array, color: Color) -> void:
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var left := maxi(0, floori(bounds.position.x))
	var top := maxi(0, floori(bounds.position.y))
	var right := mini(frame.get_width(), ceili(bounds.end.x))
	var bottom := mini(frame.get_height(), ceili(bounds.end.y))
	for y in range(top, bottom):
		for x in range(left, right):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), points):
				frame.set_pixel(x, y, color)
