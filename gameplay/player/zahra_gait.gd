extends RefCounted

const FRAME_SIZE := Vector2i(72, 80)
const FRAME_COUNT := 16
const ANCHOR := Vector2(36, 76)
const PIXEL_SCALE := 3.0
const WALK_DISTANCE := 120.0
const RUN_DISTANCE := 168.0
const NEAR_BOOT_COLOR := Color("#845437")
const FAR_BOOT_COLOR := Color("#51362b")


static func cycle_distance(running: bool) -> float:
	return RUN_DISTANCE if running else WALK_DISTANCE


# The third component is boot rotation. During support, the foot moves
# backward by the exact distance the character travels over that interval.
static func sample_foot(phase: float, running: bool) -> Vector3:
	var support := 0.62 if not running else 0.41
	var travel := cycle_distance(running) / PIXEL_SCALE
	var span := travel * support
	var front := span * (0.54 if not running else 0.46)
	var back := front - span
	var time := fposmod(phase, 1.0)
	if time < support:
		var planted := time / support
		var heel := -0.18 * (1.0 - smoothstep(0.0, 0.24, planted))
		var toe := 0.26 * smoothstep(0.62, 1.0, planted)
		return Vector3(front - travel * time, 0.0, heel + toe)

	var swing := (time - support) / (1.0 - support)
	var eased := swing * swing * (3.0 - 2.0 * swing)
	var tangent := -travel * (1.0 - support)
	var x := lerpf(back, front, eased) + tangent * swing * (1.0 - swing) * (1.0 - 2.0 * swing)
	var lift := 5.0 if not running else 11.0
	var y := -pow(sin(PI * swing), 1.25) * lift
	return Vector3(x, y, lerpf(0.26, -0.18, swing))
