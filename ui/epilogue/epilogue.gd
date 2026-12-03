class_name ZahraEpilogue
extends CanvasLayer

const COMPLETED_EVENT := "rua/epilogo_concluido"
const MAIN_MENU := "res://ui/main_menu/main_menu.tscn"
const FINAL_MUSIC := preload("res://assets/audio/zahra/music/entrega.tres")

@export var ending_dialogue: DialogueData

@onready var photo_screen: ColorRect = $PhotoScreen
@onready var center: CenterContainer = $PhotoScreen/Center
@onready var card: PanelContainer = $PhotoScreen/Center/Card
@onready var continue_button: Button = %ContinueButton
@onready var credits := $Credits

var _owns_modal := false
var _leaving := false
var _save_pending := false


func _ready() -> void:
	DialogueManager.dialogue_completed.connect(_on_dialogue_completed)
	DialogueManager.inspection_finished.connect(_on_inspection_finished)
	continue_button.pressed.connect(_show_credits)
	credits.closed.connect(_return_to_street)
	credits.menu_requested.connect(_return_to_menu)
	credits.save_retry_requested.connect(_save_completion)
	MenuNavigation.link_vertical([continue_button])
	get_viewport().size_changed.connect(_fit_panel)
	center.sort_children.connect(_scale_card.call_deferred)
	_fit_panel()


func _fit_panel() -> void:
	SafeAreaLayout.fit_control(center, Vector2(22, 20))
	_scale_card.call_deferred()


func _scale_card() -> void:
	SafeAreaLayout.scale_centered(card, center.size)


func _on_dialogue_completed(dialogue: DialogueData) -> void:
	if dialogue != ending_dialogue or not AudioManager.scene_is_committed(self):
		return
	await _wait_for_next_input_frame()
	if not is_inside_tree() or not AudioManager.scene_is_committed(self):
		return
	if not DialogueManager.begin_inspection(self, self):
		return
	_owns_modal = true
	photo_screen.show()
	continue_button.grab_focus()
	InputDeviceManager.refresh_touch_controls()
	AudioManager.play_music(FINAL_MUSIC, 0.65)


func _show_credits() -> void:
	if not _owns_modal or not photo_screen.visible:
		return
	photo_screen.hide()
	_save_pending = false
	if not GameState.is_event_complete(COMPLETED_EVENT):
		_save_completion()
	credits.open_for_ending(_save_pending)


func _save_completion() -> void:
	if not _owns_modal or _leaving:
		return
	var previous := GameState.export_data()
	GameState.complete_event(COMPLETED_EVENT)
	_save_pending = not SaveManager.save_game()
	if _save_pending:
		GameState.import_data(previous)
	credits.set_save_pending(_save_pending)


func _return_to_street() -> void:
	if _owns_modal and not _leaving:
		DialogueManager.end_inspection()


func _return_to_menu() -> void:
	if not _owns_modal or _leaving:
		return
	_leaving = true
	DialogueManager.end_inspection()
	await _wait_for_next_input_frame()
	if not is_inside_tree():
		return
	if SceneTransition.travel_to(MAIN_MENU):
		return
	_leaving = false
	_owns_modal = DialogueManager.begin_inspection(self, self)
	if not _owns_modal:
		credits.close()


func _on_inspection_finished() -> void:
	if not _owns_modal:
		return
	_owns_modal = false
	AudioManager.stop_music(0.35)
	if not _leaving:
		photo_screen.hide()
		credits.close()


func _wait_for_next_input_frame() -> void:
	# O sinal process_frame também pode chegar no quadro que encerrou o modal.
	var tree := get_tree()
	var closed_frame := Engine.get_process_frames()
	while Engine.get_process_frames() == closed_frame:
		await tree.process_frame
