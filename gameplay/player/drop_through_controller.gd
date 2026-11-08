class_name DropThroughController
extends Node

var _actor: CharacterBody2D
var _surfaces: Array[Dictionary] = []
var _elapsed: float = 0.0
var _snap: float = 4.0
var _surface_bounds := Rect2()


func _ready() -> void:
	_actor = get_parent() as CharacterBody2D


func is_active() -> bool:
	return not _surfaces.is_empty()


func exclusions() -> Array[RID]:
	var result: Array[RID] = []
	for surface in _surfaces:
		if _is_live(surface):
			result.append(surface.rid)
	return result


func _is_live(surface: Dictionary) -> bool:
	var owner: Node = surface.owner.get_ref()
	if not GameplayContext.is_live(owner):
		return false
	if owner is TileMapLayer:
		return owner.has_body_rid(surface.rid)
	return owner is PhysicsBody2D and owner.get_rid() == surface.rid


func _hits(rect: Rect2, mask: int, exclude: Array[RID] = []) -> Array[Dictionary]:
	var shape := RectangleShape2D.new()
	shape.size = rect.size.max(Vector2(0.1, 0.1))
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0, rect.get_center())
	query.collision_mask = mask
	var excluded: Array[RID] = exclude.duplicate()
	excluded.append(_actor.get_rid())
	query.exclude = excluded
	return _actor.get_world_2d().direct_space_state.intersect_shape(query, 256)


func _append_surface(hit: Dictionary, list: Array[Dictionary]) -> void:
	for surface in list:
		if surface.rid == hit.rid:
			return
	var owner := hit.collider as Node
	# Uma superfície descendível tem exclusivamente colisões one-way, na camada 5.
	var movable_platform: bool = owner is GrabbableBody2D and owner.profile.one_way_platform and owner.grabber == null and owner.velocity.is_zero_approx()
	if owner == null or not (owner is TileMapLayer or owner is StaticBody2D or movable_platform) or owner is AnimatableBody2D:
		return
	var allowed_layers := PlatformMotion.ONE_WAY_MASK | (PlatformMotion.GRABBABLE_MASK if movable_platform else 0)
	if (PhysicsServer2D.body_get_collision_layer(hit.rid) & ~allowed_layers) != 0:
		return
	if owner is TileMapLayer:
		if owner.physics_quadrant_size != 1:
			return
		var tile := owner.get_cell_tile_data(owner.get_coords_for_body_rid(hit.rid)) as TileData
		if tile == null:
			return
		for layer in owner.tile_set.get_physics_layers_count():
			for polygon in tile.get_collision_polygons_count(layer):
				if not tile.is_collision_polygon_one_way(layer, polygon):
					return
	else:
		for shape_owner in owner.get_shape_owners():
			var source: Object = owner.shape_owner_get_owner(shape_owner)
			if not (source is CollisionShape2D or source is CollisionPolygon2D) or not source.one_way_collision:
				return
	var rect := PlatformMotion.body_bounds(hit.rid)
	if movable_platform:
		# O bloco é atravessável até o piso: só seu topo sustenta o personagem.
		rect.size.y = 1.0
	if not rect.size.is_zero_approx():
		list.append({"rid": hit.rid, "owner": weakref(owner), "rect": rect})


func try_drop(blocked: bool) -> bool:
	if blocked or is_active() or not _actor.is_on_floor() or _actor.is_dashing or not Input.is_action_pressed("crouch") or not Input.is_action_just_pressed("jump"):
		return false
	var rect := PlatformMotion.bounds(_actor)
	var supports: Array[Dictionary] = []
	var strip := Rect2(Vector2(rect.position.x + 0.5, rect.end.y - 0.2), Vector2(rect.size.x - 1.0, 1.4))
	var hits := _hits(strip, PlatformMotion.WORLD_MASK)
	for hit in hits:
		if (PhysicsServer2D.body_get_collision_layer(hit.rid) & PlatformMotion.ONE_WAY_MASK) == 0:
			return false
		_append_surface(hit, supports)
		# Uma colisão com configuração inválida não pode ser ignorada parcialmente.
		var accepted := false
		for support in supports:
			accepted = accepted or support.rid == hit.rid
		if not accepted:
			return false
	if supports.is_empty():
		return false
	# Expande pelas emendas da mesma superfície, sem ignorar os andares inferiores.
	var surface_rect: Rect2 = supports[0].rect
	var index := 0
	while index < supports.size():
		if supports.size() >= 256:
			return false
		var current: Rect2 = supports[index].rect
		for x in [current.position.x - 0.5, current.end.x + 0.5]:
			var hit := PlatformMotion.ray(_actor, Vector2(x, current.position.y - 1.0), Vector2(x, current.position.y + 2.0), PlatformMotion.ONE_WAY_MASK)
			if hit.is_empty():
				continue
			var adjacent := PlatformMotion.body_bounds(hit.rid)
			if absf(adjacent.position.y - surface_rect.position.y) < 0.5:
				_append_surface(hit, supports)
		surface_rect = surface_rect.merge(current)
		index += 1
	var ignored: Array[RID] = []
	for surface in supports:
		ignored.append(surface.rid)
	var crouch_shape: RectangleShape2D = _actor.crouching_shape
	var exit_rect := Rect2(Vector2(rect.get_center().x - crouch_shape.size.x * 0.5, surface_rect.end.y + 2.0), crouch_shape.size)
	if not _hits(exit_rect, PlatformMotion.WORLD_MASK, ignored).is_empty():
		return false
	# Verifica também o caminho, para não atravessar um sólido entre o apoio e a saída.
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = crouch_shape
	query.transform = _actor.global_transform * Transform2D(0, _actor.crouching_position)
	query.collision_mask = PlatformMotion.WORLD_MASK
	var excluded: Array[RID] = ignored.duplicate()
	excluded.append(_actor.get_rid())
	query.exclude = excluded
	query.motion = Vector2(0, exit_rect.get_center().y - query.transform.origin.y)
	var fractions := _actor.get_world_2d().direct_space_state.cast_motion(query)
	if fractions[0] < 1.0:
		return false
	_actor.get_node("GrabController").release(&"drop_through", true)
	_actor._set_crouching(true)
	_surface_bounds = surface_rect
	_surfaces = supports
	_elapsed = 0.0
	_snap = _actor.floor_snap_length
	_actor.floor_snap_length = 0.0
	_actor.jump_buffer_timer = 0.0
	_actor.coyote_timer = 0.0
	_actor.floor_jump_available = false
	_actor.velocity.y = 60.0
	for surface in _surfaces:
		PhysicsServer2D.body_add_collision_exception(_actor.get_rid(), surface.rid)
	return true


func update(delta: float) -> bool:
	if not is_active():
		return false
	_elapsed += delta
	var actor_rect := PlatformMotion.bounds(_actor)
	for index in range(_surfaces.size() - 1, -1, -1):
		var surface := _surfaces[index]
		if not _is_live(surface):
			PhysicsServer2D.body_remove_collision_exception(_actor.get_rid(), surface.rid)
			_surfaces.remove_at(index)
			continue
	# A superfície é uma unidade: não restaure tiles laterais durante uma queda diagonal.
	if actor_rect.position.y > _surface_bounds.end.y + 0.5 or actor_rect.end.x < _surface_bounds.position.x - 0.5 or actor_rect.position.x > _surface_bounds.end.x + 0.5:
		clear()
		return false
	if _surfaces.is_empty():
		_actor.floor_snap_length = _snap
	elif _elapsed > 1.0:
		_actor.restore_safe_position()
		return true
	return false


func clear() -> void:
	if _actor == null:
		return
	for surface in _surfaces:
		PhysicsServer2D.body_remove_collision_exception(_actor.get_rid(), surface.rid)
	if is_active():
		_actor.floor_snap_length = _snap
	_surfaces.clear()
	_elapsed = 0.0


func _exit_tree() -> void:
	clear()
