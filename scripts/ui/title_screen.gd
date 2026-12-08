extends Control
## Boot screen: title, start, quit. Main scene; the arena loads on Start.

const ARENA_SCENE := "res://scenes/world/arena_world.tscn"

@onready var start_btn: Button = $Center/VBox/StartBtn

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	start_btn.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_start()

func _start() -> void:
	get_tree().change_scene_to_file(ARENA_SCENE)

func _on_bot_passive_toggled(pressed: bool) -> void:
	GameSettings.bot_passive = pressed

func _on_start_pressed() -> void:
	_start()

func _on_quit_pressed() -> void:
	get_tree().quit()
