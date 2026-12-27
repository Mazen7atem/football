class_name SettingsScreen
extends MenuScreen
## The sound and screen settings. A change goes to the GameSettings right away, which save it.

@onready var master_slider: HSlider = %MasterSlider
@onready var master_value: Label = %MasterValue
@onready var sfx_slider: HSlider = %SfxSlider
@onready var sfx_value: Label = %SfxValue
@onready var crowd_slider: HSlider = %CrowdSlider
@onready var crowd_value: Label = %CrowdValue
@onready var mute_button: CheckButton = %MuteButton
@onready var fullscreen_button: CheckButton = %FullscreenButton


func _ready() -> void:
	if Engine.is_embedded_in_editor():
		fullscreen_button.disabled = true
		fullscreen_button.text += " (not in the Game tab of the editor)"
	GameSettings.changed.connect(_show_settings)
	_show_settings()


## Also called when the mute key changes a setting while this screen is open.
func _show_settings() -> void:
	_show_volume(GameSettings.master_volume, master_slider, master_value)
	_show_volume(GameSettings.sfx_volume, sfx_slider, sfx_value)
	_show_volume(GameSettings.crowd_volume, crowd_slider, crowd_value)
	mute_button.set_pressed_no_signal(GameSettings.is_muted)
	fullscreen_button.set_pressed_no_signal(GameSettings.is_fullscreen)


func _show_volume(volume: float, slider: HSlider, value_label: Label) -> void:
	slider.set_value_no_signal(volume)
	value_label.text = "%d%%" % roundi(volume * 100.0)


## Moving this slider also ends the mute. Otherwise it would seem broken.
func _on_master_slider_value_changed(value: float) -> void:
	GameSettings.is_muted = false
	GameSettings.master_volume = value


func _on_sfx_slider_value_changed(value: float) -> void:
	GameSettings.sfx_volume = value


func _on_crowd_slider_value_changed(value: float) -> void:
	GameSettings.crowd_volume = value


func _on_mute_button_toggled(is_on: bool) -> void:
	GameSettings.is_muted = is_on


func _on_fullscreen_button_toggled(is_on: bool) -> void:
	GameSettings.is_fullscreen = is_on
