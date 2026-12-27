class_name Menu
extends MenuScreen
## A menu with a first screen that opens the other ones. Esc and the Back buttons return to it.
## The main menu and the pause menu are both made like this.

@export var first_screen: MenuScreen

@onready var current_screen: MenuScreen = first_screen


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()


func open_screen(screen: MenuScreen) -> void:
	# After the way back, the button that opened the screen has the focus again.
	first_screen.first_focus = get_viewport().gui_get_focus_owner()
	_switch_to(screen)


func go_back() -> void:
	if current_screen != first_screen:
		_switch_to(first_screen)


## The old screen fades out first, and then the new one fades in.
func _switch_to(screen: MenuScreen) -> void:
	current_screen.close()
	current_screen = screen
	current_screen.open(FADE_TIME)
