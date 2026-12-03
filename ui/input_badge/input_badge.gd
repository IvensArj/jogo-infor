class_name InputBadge
extends Label

const KEY_LABELS := {
	"Escape": "Esc",
	"Space": "Espaço",
	"Left": "←",
	"Right": "→",
	"Up": "↑",
	"Down": "↓",
}

@export var round_face: StyleBox

@onready var _key_face := get_theme_stylebox("normal")


func refresh(action: StringName) -> void:
	var device := InputDeviceManager.current_device
	var glyph := InputGlyphResolver.resolve(action, device, InputDeviceManager.get_controller_layout())
	var binding: String = glyph.text
	text = KEY_LABELS.get(binding, binding)
	var is_round := device == "mobile" or (device == "controller" and text.length() == 1)
	add_theme_stylebox_override("normal", round_face if is_round else _key_face)
