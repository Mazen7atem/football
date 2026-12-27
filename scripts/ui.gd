class_name UI
extends CanvasLayer
## Everything drawn on top of the match: score, clock, power bar, goal message, results and the
## pause menu.

@export var human_controller: HumanController

@onready var score_label: Label = %ScoreLabel
@onready var clock_label: Label = %ClockLabel
@onready var goal_label: Label = $GoalLabel
@onready var power_bar: ProgressBar = $PowerBar
@onready var result_screen: MenuScreen = $ResultScreen
@onready var result_label: Label = %ResultLabel
@onready var final_score_label: Label = %FinalScoreLabel
@onready var difficulty_label: Label = %DifficultyLabel
@onready var scorers_row: Control = %ScorersRow
@onready var red_scorers_label: Label = %RedScorersLabel
@onready var blue_scorers_label: Label = %BlueScorersLabel


func _process(_delta: float) -> void:
	var charge: float = human_controller.player.charge
	power_bar.visible = charge > 0.0 and not result_screen.visible
	power_bar.value = charge


func show_score(red_score: int, blue_score: int) -> void:
	score_label.text = "%d - %d" % [red_score, blue_score]


func show_clock(match_seconds: float) -> void:
	var total_seconds: int = floori(match_seconds)
	@warning_ignore("integer_division")
	var minutes: int = total_seconds / 60
	clock_label.text = "%02d:%02d" % [minutes, total_seconds % 60]


func show_goal_message(scorer: String, minute: String, is_own_goal: bool) -> void:
	var title: String = "Own goal!" if is_own_goal else "GOAL!"
	goal_label.text = "%s %s %s" % [title, scorer, minute]
	goal_label.show()


func hide_goal_message() -> void:
	goal_label.hide()


## The scorers of a team are names with their minutes, like "Ronaldo": "12', 63'".
func show_result(
	red_score: int,
	blue_score: int,
	red_scorers: Dictionary[String, String],
	blue_scorers: Dictionary[String, String],
	difficulty_name: String
) -> void:
	if red_score > blue_score:
		result_label.text = "You win"
	elif red_score < blue_score:
		result_label.text = "You lose"
	else:
		result_label.text = "Draw"
	final_score_label.text = "Red %d - %d Blue" % [red_score, blue_score]
	difficulty_label.text = "Difficulty: %s" % difficulty_name
	red_scorers_label.text = _get_scorers_text(red_scorers)
	blue_scorers_label.text = _get_scorers_text(blue_scorers)
	scorers_row.visible = red_score + blue_score > 0
	goal_label.hide()
	result_screen.open()


## One line for each scorer.
func _get_scorers_text(scorers: Dictionary[String, String]) -> String:
	var lines: PackedStringArray = []
	for scorer: String in scorers:
		lines.append("%s %s" % [scorer, scorers[scorer]])
	return "\n".join(lines)


## The next match has the same difficulty and length, because nothing changes the GameSettings.
func _on_play_again_button_pressed() -> void:
	SceneChanger.go_to_match()


func _on_main_menu_button_pressed() -> void:
	SceneChanger.go_to_main_menu()
