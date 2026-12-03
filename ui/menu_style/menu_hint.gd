extends HBoxContainer

@export var action: StringName
@export var caption: String

@onready var _key: InputBadge = $Key


func _ready() -> void:
	$Caption.text = caption
	InputDeviceManager.presentation_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = InputDeviceManager.current_device != "mobile"
	_key.refresh(action)
