extends Node
## Everything the person who plays can choose. This is an autoload, so it stays when the scene
## changes. The difficulty and the match length count from the next match on, and start with the
## values in the Inspector of scenes/game_settings.tscn. The sound and screen settings are saved
## in a file, and are the same the next time the game starts.

## One of the saved settings is different now.
signal changed

const FILE_PATH: String = "user://settings.cfg"

@export_group("Match setup")
## The difficulties to choose from.
@export var difficulties: Array[Difficulty] = []
## The match lengths to choose from, in real minutes.
@export var match_lengths: Array[int] = [2, 3, 5]
## The chosen difficulty. It only changes the blue team.
@export var difficulty: Difficulty = null
## The chosen match length, in real minutes.
@export var match_length: int = 5

## The volume sliders, from 0 to 1. At 1 a sound is as loud as it is set in the SoundManager.
var master_volume: float = 1.0:
	set(value):
		master_volume = clampf(value, 0.0, 1.0)
		changed.emit()
var sfx_volume: float = 1.0:
	set(value):
		sfx_volume = clampf(value, 0.0, 1.0)
		changed.emit()
var crowd_volume: float = 1.0:
	set(value):
		crowd_volume = clampf(value, 0.0, 1.0)
		changed.emit()
var is_muted: bool = false:
	set(value):
		is_muted = value
		changed.emit()
var is_fullscreen: bool = false:
	set(value):
		is_fullscreen = value
		_update_window()
		changed.emit()

## Every change starts this timer again. So the file is saved once, a moment after the last change, and
## not for every step of a slider.
@onready var save_timer: Timer = $SaveTimer


func _ready() -> void:
	_load()
	save_timer.timeout.connect(_save)
	changed.connect(save_timer.start)


## The game closes before the timer ends: save the last change now.
func _exit_tree() -> void:
	if not save_timer.is_stopped():
		_save()


func _load() -> void:
	var file: ConfigFile = ConfigFile.new()
	if file.load(FILE_PATH) != OK:
		return  # There is no file before the first change.
	master_volume = _read(file, "sound", "master_volume", master_volume)
	sfx_volume = _read(file, "sound", "sfx_volume", sfx_volume)
	crowd_volume = _read(file, "sound", "crowd_volume", crowd_volume)
	is_muted = _read(file, "sound", "muted", is_muted)
	is_fullscreen = _read(file, "screen", "fullscreen", is_fullscreen)


## Returns the saved value. If it is missing or damaged, the normal value stays.
func _read(file: ConfigFile, section: String, key: String, normal_value: Variant) -> Variant:
	var value: Variant = file.get_value(section, key, normal_value)
	return value if typeof(value) == typeof(normal_value) else normal_value


func _save() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("sound", "master_volume", master_volume)
	file.set_value("sound", "sfx_volume", sfx_volume)
	file.set_value("sound", "crowd_volume", crowd_volume)
	file.set_value("sound", "muted", is_muted)
	file.set_value("screen", "fullscreen", is_fullscreen)
	var error: Error = file.save(FILE_PATH)
	if error != OK:
		push_warning("Could not save the settings: %s" % error_string(error))


func _update_window() -> void:
	# The Game tab of the editor cannot show the game in fullscreen.
	if not Engine.is_embedded_in_editor():
		get_window().mode = Window.MODE_FULLSCREEN if is_fullscreen else Window.MODE_WINDOWED
