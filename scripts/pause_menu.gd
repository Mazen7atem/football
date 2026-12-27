class_name PauseMenu
extends Menu
## Stops the match and shows a menu over it. The pause freezes everything except the UI, and the
## SoundManager makes the crowd quieter by itself.

@onready var controls_screen: ControlsScreen = $ControlsScreen
@onready var settings_screen: SettingsScreen = $SettingsScreen


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause"):
		super(event)
		return
	get_viewport().set_input_as_handled()
	if is_open:
		go_back()
	elif not get_tree().paused:  # The match is also stopped on the results screen.
		get_tree().paused = true
		open()


## Going back from the first screen continues the match.
func go_back() -> void:
	if current_screen == first_screen:
		_resume()
	else:
		super()


func _resume() -> void:
	get_tree().paused = false
	close()


func _on_resume_button_pressed() -> void:
	_resume()


func _on_restart_button_pressed() -> void:
	SceneChanger.go_to_match()


func _on_controls_button_pressed() -> void:
	open_screen(controls_screen)


func _on_settings_button_pressed() -> void:
	open_screen(settings_screen)


func _on_main_menu_button_pressed() -> void:
	SceneChanger.go_to_main_menu()
