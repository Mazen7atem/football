class_name MenuScreen
extends Control
## One screen of a menu. It fades in and out, and it only reacts to the mouse and the keyboard
## while it is open.

## The Back button of this screen was pressed. The first screen of a menu does not have one.
signal back_pressed

## Seconds to fade in, and to fade out.
const FADE_TIME: float = 0.12

## This control has the keyboard focus when the screen opens.
@export var first_focus: Control
## Seconds between the end of the fade and the moment the screen starts to react.
@export var input_delay: float = 0.0

var is_open: bool = false
var tween: Tween = null


## Fades in after wait_time seconds. The screen does not react before it is completely there, so
## the second click of a double click cannot press a button that has only just appeared.
func open(wait_time: float = 0.0) -> void:
	is_open = true
	_stop_input()
	if not visible:
		modulate.a = 0.0
		show()
	_start_tween()
	tween.tween_interval(wait_time)
	tween.tween_property(self, "modulate:a", 1.0, FADE_TIME)
	tween.tween_interval(input_delay)
	tween.tween_callback(_start_input)


func close() -> void:
	is_open = false
	_stop_input()
	_start_tween()
	tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	tween.tween_callback(hide)


func _start_tween() -> void:
	if tween:
		tween.kill()
	tween = create_tween()


func _start_input() -> void:
	mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	# The menu around this screen may already be closed again.
	if first_focus.get_focus_mode_with_override() != FOCUS_NONE:
		first_focus.grab_focus()


func _stop_input() -> void:
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED


func _on_back_button_pressed() -> void:
	back_pressed.emit()
