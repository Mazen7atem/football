extends CanvasLayer
## Changes the scene behind a short fade to black. This is an autoload, so it stays when the old
## scene goes. Every scene change of the game happens here, so none of them can forget to end the
## pause first.

const MAIN_MENU: String = "res://scenes/main_menu.tscn"
const MATCH: String = "res://scenes/main.tscn"

## Seconds to fade to black, and again to fade to the new scene.
@export var fade_time: float = 0.25

## True from the start of the fade until the old scene is gone.
var is_leaving: bool = false
var tween: Tween = null

@onready var cover: ColorRect = $Cover


## The old scene does not get any input during the fade, so a double click cannot start two
## scene changes and Esc cannot continue a match that is about to end.
func _input(_event: InputEvent) -> void:
	if is_leaving:
		get_viewport().set_input_as_handled()


func go_to_main_menu() -> void:
	_change_scene(MAIN_MENU)


## Starts a new match with the difficulty and the match length in the GameSettings.
func go_to_match() -> void:
	_change_scene(MATCH)


func quit_game() -> void:
	if is_leaving:
		return
	await _fade_out()
	# This is the same as closing the window. The SoundManager stops all sounds and quits.
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)


func _change_scene(path: String) -> void:
	if is_leaving:
		return
	await _fade_out()
	# A paused match stays frozen until it is out of sight.
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	await get_tree().scene_changed
	is_leaving = false
	# The first frames of a new scene take longer. The fade would jump if it started right away.
	await get_tree().process_frame
	await get_tree().process_frame
	_fade_to(0.0)


func _fade_out() -> void:
	is_leaving = true
	_fade_to(1.0)
	await tween.finished


func _fade_to(alpha: float) -> void:
	if tween:
		tween.kill()
	tween = create_tween()
	tween.tween_property(cover, "modulate:a", alpha, fade_time)
