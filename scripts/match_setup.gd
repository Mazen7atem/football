class_name MatchSetup
extends MenuScreen
## Where the difficulty and the length of the next match are chosen. The choices come from the
## GameSettings, so a new one there gets a button here by itself.

@onready var difficulty_row: HBoxContainer = %DifficultyRow
@onready var length_row: HBoxContainer = %LengthRow


func _ready() -> void:
	var difficulty_group: ButtonGroup = ButtonGroup.new()
	for difficulty: Difficulty in GameSettings.difficulties:
		var button: Button = _add_choice(difficulty_row, difficulty_group, difficulty.display_name)
		button.button_pressed = difficulty == GameSettings.difficulty
		button.pressed.connect(func() -> void: GameSettings.difficulty = difficulty)

	var length_group: ButtonGroup = ButtonGroup.new()
	for length: int in GameSettings.match_lengths:
		var button: Button = _add_choice(length_row, length_group, "%d min" % length)
		button.button_pressed = length == GameSettings.match_length
		button.pressed.connect(func() -> void: GameSettings.match_length = length)


## Adds a button that stays pressed until another one of the same group is chosen.
func _add_choice(row: HBoxContainer, group: ButtonGroup, text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.toggle_mode = true
	button.button_group = group
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(button)
	return button


func _on_start_button_pressed() -> void:
	SceneChanger.go_to_match()
