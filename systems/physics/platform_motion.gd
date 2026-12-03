class_name PlatformMotion
extends RefCounted

const WORLD_MASK := 1 | 16 | 32
const ONE_WAY_MASK := 16
const GRABBABLE_MASK := 32


static func bounds(body: CollisionObject2D) -> Rect2:
	var shape := body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape == null or shape.shape == null:
		return Rect2()
	return shape.global_transform * shape.shape.get_rect()


static func ray(body: CollisionObject2D, from: Vector2, to: Vector2, mask: int, exclusions: Array[RID] = []) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(from, to, mask)
	var excluded: Array[RID] = exclusions.duplicate()
	excluded.append(body.get_rid())
	query.exclude = excluded
	return body.get_world_2d().direct_space_state.intersect_ray(query)


static func is_static_floor(hit: Dictionary) -> bool:
	if hit.is_empty() or hit.normal.dot(Vector2.UP) < 0.999:
		return false
	var linear: Vector2 = PhysicsServer2D.body_get_state(hit.rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var angular: float = PhysicsServer2D.body_get_state(hit.rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	if not linear.is_zero_approx() or not is_zero_approx(angular):
		return false
	var collider: Object = hit.collider
	if collider is TileMapLayer:
		var tile := collider.get_cell_tile_data(collider.get_coords_for_body_rid(hit.rid)) as TileData
		if tile != null:
			for layer in collider.tile_set.get_physics_layers_count():
				if not tile.get_constant_linear_velocity(layer).is_zero_approx() or not is_zero_approx(tile.get_constant_angular_velocity(layer)):
					return false
		return true
	return collider is StaticBody2D and not collider is AnimatableBody2D and collider.constant_linear_velocity.is_zero_approx() and is_zero_approx(collider.constant_angular_velocity)


static func has_flat_support(body: CollisionObject2D, dx: float = 0.0, exclusions: Array[RID] = []) -> bool:
	var rect := bounds(body)
	if rect.size.is_zero_approx():
		return false
	for x in [rect.position.x + 1.0, rect.get_center().x, rect.end.x - 1.0]:
		var start := Vector2(x + dx, rect.end.y - 0.5)
		var hit := ray(body, start, start + Vector2(0, 3.0), WORLD_MASK, exclusions)
		if not is_static_floor(hit) or absf(hit.position.y - rect.end.y) > 1.0:
			return false
	return true


static func safe_horizontal(body: PhysicsBody2D, dx: float, exclude: RID) -> float:
	if is_zero_approx(dx):
		return 0.0
	var query := PhysicsShapeQueryParameters2D.new()
	var collider := body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collider != null and collider.shape is CapsuleShape2D:
		var capsule := collider.shape.duplicate() as CapsuleShape2D
		capsule.height = maxf(capsule.height - 0.4, 0.1)
		capsule.radius = maxf(capsule.radius - 0.08, 0.05)
		query.shape = capsule
		query.transform = collider.global_transform
	else:
		var rect := bounds(body)
		var shape := RectangleShape2D.new()
		shape.size = rect.size - Vector2(0.16, 0.4)
		query.shape = shape
		query.transform = Transform2D(0.0, rect.get_center())
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid(), exclude]
	query.motion = Vector2(dx, 0)
	var fractions := body.get_world_2d().direct_space_state.cast_motion(query)
	return dx * fractions[0]


static func body_bounds(rid: RID) -> Rect2:
	var result := Rect2()
	var body_transform := PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM) as Transform2D
	for index in PhysicsServer2D.body_get_shape_count(rid):
		var shape_rid := PhysicsServer2D.body_get_shape(rid, index)
		var shape_data: Variant = PhysicsServer2D.shape_get_data(shape_rid)
		var local_rect := Rect2()
		match PhysicsServer2D.shape_get_type(shape_rid):
			PhysicsServer2D.SHAPE_RECTANGLE:
				local_rect = Rect2(-shape_data, shape_data * 2.0)
			PhysicsServer2D.SHAPE_CONVEX_POLYGON:
				var points: PackedVector2Array = shape_data
				if points.is_empty():
					continue
				local_rect = Rect2(points[0], Vector2.ZERO)
				for point in points:
					local_rect = local_rect.expand(point)
			_:
				continue
		var world_rect: Rect2 = body_transform * PhysicsServer2D.body_get_shape_transform(rid, index) * local_rect
		result = world_rect if result.size.is_zero_approx() else result.merge(world_rect)
	return result

