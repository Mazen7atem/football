class_name MainMenu
extends Menu
## The first scene of the game. The title is the name of the project, so it is changed in one place:
## Project Settings > Application > Config > Name.

@onready var title_label: Label = %TitleLabel
@onready var match_setup: MatchSetup = $MatchSetup
@onready var controls_screen: ControlsScreen = $ControlsScreen
@onready var settings_screen: SettingsScreen = $SettingsScreen


func _ready() -> void:
	title_label.text = ProjectSettings.get_setting("application/config/name")
	open()


func _on_play_button_pressed() -> void:
	open_screen(match_setup)


func _on_controls_button_pressed() -> void:
	open_screen(controls_screen)


func _on_settings_button_pressed() -> void:
	open_screen(settings_screen)


func _on_quit_button_pressed() -> void:
	SceneChanger.quit_game()
