class_name MenuNavigation
extends RefCounted


static func link_vertical(controls: Array[Control]) -> void:
	for index in range(controls.size()):
		var control := controls[index]
		var previous := controls[posmod(index - 1, controls.size())]
		var next := controls[(index + 1) % controls.size()]
		control.focus_neighbor_top = control.get_path_to(previous)
		control.focus_neighbor_bottom = control.get_path_to(next)
		control.focus_previous = control.focus_neighbor_top
		control.focus_next = control.focus_neighbor_bottom
		control.focus_neighbor_left = NodePath(".")
		control.focus_neighbor_right = NodePath(".")
