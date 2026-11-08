class_name GameplayContext
extends RefCounted

# Validação compartilhada sem dependência de efeitos em Interactable.
static func is_live(node: Variant) -> bool:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return false
	var ancestor: Node = node
	while ancestor != null:
		if ancestor.is_queued_for_deletion():
			return false
		ancestor = ancestor.get_parent()
	return true


static func phase_root(node: Node) -> Node:
	if not is_live(node):
		return null
	var root := node
	while root.get_parent() != null and root.get_parent() != node.get_tree().root:
		root = root.get_parent()
	return root

static func camera_for(actor: Node) -> Node:
	if not is_live(actor):
		return null
	for camera in actor.get_tree().get_nodes_in_group("game_cameras"):
		if camera is ModularCamera2D and is_live(camera.phase_root) and (camera.phase_root == actor or camera.phase_root.is_ancestor_of(actor)):
			return camera
	return null

static func controls_blocked(actor: Node) -> bool:
	if not is_live(actor):
		return false
	var locks := actor.get_node_or_null("ControlLocks") as GameplayControlLocks
	return locks != null and locks.is_blocked()

static func has_camera_sequence(scene: Node) -> bool:
	if not is_live(scene):
		return false
	for camera in scene.get_tree().get_nodes_in_group("game_cameras"):
		if camera is ModularCamera2D and (camera == scene or scene.is_ancestor_of(camera)) and is_instance_valid(camera.active_sequence):
			return true
	return false
