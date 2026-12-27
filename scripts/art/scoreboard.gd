class_name Scoreboard
extends Node3D
## A scoreboard in the stadium. It shows the live score and the match clock.

@onready var score_label: Label3D = $ScoreLabel
@onready var clock_label: Label3D = $ClockLabel


func show_score(red_score: int, blue_score: int) -> void:
	score_label.text = "%d : %d" % [red_score, blue_score]


## The text is the same as on the clock at the top of the screen.
func show_clock(text: String) -> void:
	clock_label.text = text
