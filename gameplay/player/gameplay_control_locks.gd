class_name GameplayControlLocks
extends Node

signal changed(blocked: bool)
var _owners: Dictionary = {}
var _next_handle: int = 1

func acquire(source: Node) -> int:
	if not GameplayContext.is_live(source):
		return 0
	var handle := _next_handle
	_next_handle += 1
	_owners[handle] = weakref(source)
	var cleanup := _on_owner_exiting.bind(source.get_instance_id())
	if not source.tree_exiting.is_connected(cleanup):
		source.tree_exiting.connect(cleanup, CONNECT_ONE_SHOT)
	changed.emit(true)
	return handle

func release(handle: int) -> void:
	if _owners.erase(handle):
		changed.emit(is_blocked())

func is_blocked() -> bool:
	for handle in _owners.keys():
		if not GameplayContext.is_live(_owners[handle].get_ref()):
			_owners.erase(handle)
	return not _owners.is_empty()

func _exit_tree() -> void:
	_owners.clear()


func _on_owner_exiting(source_id: int) -> void:
	for handle in _owners.keys():
		var source := _owners[handle].get_ref() as Node
		if not is_instance_valid(source) or source.get_instance_id() == source_id:
			_owners.erase(handle)
	changed.emit(is_blocked())
