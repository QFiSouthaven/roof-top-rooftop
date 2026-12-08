extends CanvasLayer

@onready var panel: PanelContainer = $CenterPanel
@onready var walk_speed_label: Label = $CenterPanel/Margin/VBox/WalkSpeedLabel
@onready var walk_speed_slider: HSlider = $CenterPanel/Margin/VBox/WalkSpeedSlider
@onready var run_speed_label: Label = $CenterPanel/Margin/VBox/RunSpeedLabel
@onready var run_speed_slider: HSlider = $CenterPanel/Margin/VBox/RunSpeedSlider
@onready var walk_anim_label: Label = $CenterPanel/Margin/VBox/WalkAnimLabel
@onready var walk_anim_slider: HSlider = $CenterPanel/Margin/VBox/WalkAnimSlider
@onready var run_anim_label: Label = $CenterPanel/Margin/VBox/RunAnimLabel
@onready var run_anim_slider: HSlider = $CenterPanel/Margin/VBox/RunAnimSlider
@onready var walk_l_anim_label: Label = $CenterPanel/Margin/VBox/WalkLAnimLabel
@onready var walk_l_anim_slider: HSlider = $CenterPanel/Margin/VBox/WalkLAnimSlider
@onready var walk_r_anim_label: Label = $CenterPanel/Margin/VBox/WalkRAnimLabel
@onready var walk_r_anim_slider: HSlider = $CenterPanel/Margin/VBox/WalkRAnimSlider
@onready var run_l_anim_label: Label = $CenterPanel/Margin/VBox/RunLAnimLabel
@onready var run_l_anim_slider: HSlider = $CenterPanel/Margin/VBox/RunLAnimSlider
@onready var run_r_anim_label: Label = $CenterPanel/Margin/VBox/RunRAnimLabel
@onready var run_r_anim_slider: HSlider = $CenterPanel/Margin/VBox/RunRAnimSlider
@onready var back_anim_label: Label = $CenterPanel/Margin/VBox/BackAnimLabel
@onready var back_anim_slider: HSlider = $CenterPanel/Margin/VBox/BackAnimSlider

func _ready() -> void:
	panel.visible = false
	walk_speed_slider.value = GameSettings.walk_speed
	run_speed_slider.value = GameSettings.sprint_speed
	walk_anim_slider.value = GameSettings.anim_walk_mult
	run_anim_slider.value = GameSettings.anim_run_mult
	walk_l_anim_slider.value = GameSettings.anim_walk_l
	walk_r_anim_slider.value = GameSettings.anim_walk_r
	run_l_anim_slider.value = GameSettings.anim_run_l
	run_r_anim_slider.value = GameSettings.anim_run_r
	back_anim_slider.value = GameSettings.anim_back
	_refresh_labels()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		toggle_pause()

func toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	panel.visible = paused
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED)

func _refresh_labels() -> void:
	walk_speed_label.text = "Walk Speed: %.1f m/s" % walk_speed_slider.value
	run_speed_label.text = "Run Speed: %.1f m/s" % run_speed_slider.value
	walk_anim_label.text = "Walk Anim: %.2fx" % walk_anim_slider.value
	run_anim_label.text = "Run Anim: %.2fx" % run_anim_slider.value
	walk_l_anim_label.text = "Strafe L Walk: %.2fx" % walk_l_anim_slider.value
	walk_r_anim_label.text = "Strafe R Walk: %.2fx" % walk_r_anim_slider.value
	run_l_anim_label.text = "Strafe L Run: %.2fx" % run_l_anim_slider.value
	run_r_anim_label.text = "Strafe R Run: %.2fx" % run_r_anim_slider.value
	back_anim_label.text = "Backward: %.2fx" % back_anim_slider.value

func _on_walk_speed_changed(value: float) -> void:
	GameSettings.walk_speed = value
	_refresh_labels()

func _on_run_speed_changed(value: float) -> void:
	GameSettings.sprint_speed = value
	_refresh_labels()

func _on_walk_anim_changed(value: float) -> void:
	GameSettings.anim_walk_mult = value
	_refresh_labels()

func _on_run_anim_changed(value: float) -> void:
	GameSettings.anim_run_mult = value
	_refresh_labels()

func _on_walk_l_anim_changed(value: float) -> void:
	GameSettings.anim_walk_l = value
	_refresh_labels()

func _on_walk_r_anim_changed(value: float) -> void:
	GameSettings.anim_walk_r = value
	_refresh_labels()

func _on_run_l_anim_changed(value: float) -> void:
	GameSettings.anim_run_l = value
	_refresh_labels()

func _on_run_r_anim_changed(value: float) -> void:
	GameSettings.anim_run_r = value
	_refresh_labels()

func _on_back_anim_changed(value: float) -> void:
	GameSettings.anim_back = value
	_refresh_labels()

func _on_resume_pressed() -> void:
	toggle_pause()

func _on_quit_pressed() -> void:
	get_tree().quit()
