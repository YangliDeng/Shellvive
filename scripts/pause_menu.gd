extends ColorRect

signal escape_pressed

@onready var resume_button: Button = $Center/Content/Actions/Resume
@onready var main_menu_button: Button = $Center/Content/Actions/MainMenu


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		escape_pressed.emit()
