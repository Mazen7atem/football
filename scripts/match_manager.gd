class_name MatchManager
extends Node
## Runs the match: keeps the clock, score and scorers, resets after goals, and ends the game.

signal kicked_off
signal goal_scored(team: Team)
signal match_ended

## The match clock always runs from 00:00 to 90:00.
const CLOCK_SECONDS: float = 90.0 * 60.0

## Seconds that the goal message stays on the screen.
@export var goal_pause: float = 2.0

@export_group("Scene nodes")
@export var ball: Ball
@export var pitch: Pitch
@export var red_team: Team
@export var blue_team: Team
@export var human_controller: HumanController
@export var ui: UI

## Real length of the match in seconds.
var match_length: float = 300.0
var time_played: float = 0.0
var red_score: int = 0
var blue_score: int = 0
## Who scored the goals of each team, and the minutes, like "Ronaldo": "12', 63'".
var red_scorers: Dictionary[String, String] = {}
var blue_scorers: Dictionary[String, String] = {}
## False while the goal message is showing, so that one shot cannot count twice.
var is_playing: bool = true


func _ready() -> void:
	pitch.left_goal.ball_entered.connect(_on_left_goal_ball_entered)
	pitch.right_goal.ball_entered.connect(_on_right_goal_ball_entered)
	match_length = GameSettings.match_length * 60.0
	blue_team.set_difficulty(GameSettings.difficulty)
	SoundManager.watch_match(self)
	kicked_off.emit()


func _physics_process(delta: float) -> void:
	time_played = minf(time_played + delta, match_length)
	ui.show_clock(get_match_seconds())
	if time_played >= match_length:
		_end_match()


## The time on the match clock.
func get_match_seconds() -> float:
	return time_played / match_length * CLOCK_SECONDS


func _end_match() -> void:
	_count_last_goal()
	red_team.goalkeeper.reset()
	blue_team.goalkeeper.reset()
	get_tree().paused = true
	var difficulty_name: String = GameSettings.difficulty.display_name
	ui.show_result(red_score, blue_score, red_scorers, blue_scorers, difficulty_name)
	match_ended.emit()


## The goals report the ball one frame late. After the last frame of the match nothing is reported any
## more, so look for the ball there now.
func _count_last_goal() -> void:
	if pitch.left_goal.is_ball_inside(ball):
		_on_left_goal_ball_entered()
	elif pitch.right_goal.is_ball_inside(ball):
		_on_right_goal_ball_entered()


func _on_left_goal_ball_entered() -> void:
	if is_playing:
		blue_score += 1
		_credit_goal(blue_team, blue_scorers)
		goal_scored.emit(blue_team)
		_celebrate_goal()


func _on_right_goal_ball_entered() -> void:
	if is_playing:
		red_score += 1
		_credit_goal(red_team, red_scorers)
		goal_scored.emit(red_team)
		_celebrate_goal()


## Shows who scored, and adds him to the scorers of the team that gets the goal.
func _credit_goal(scoring_team: Team, scorers: Dictionary[String, String]) -> void:
	# As in real football, the first minute of the match is 1' and the last one is 90'.
	var minute: String = "%d'" % mini(floori(get_match_seconds() / 60.0) + 1, 90)
	var is_own_goal: bool = ball.last_touch_team != scoring_team
	ui.show_goal_message(ball.last_touch_name, minute, is_own_goal)
	var scorer: String = ball.last_touch_name + (" (own goal)" if is_own_goal else "")
	if scorer in scorers:
		scorers[scorer] += ", " + minute
	else:
		scorers[scorer] = minute


func _celebrate_goal() -> void:
	is_playing = false
	ui.show_score(red_score, blue_score)
	ball.release()
	red_team.freeze()
	blue_team.freeze()
	await get_tree().create_timer(goal_pause, false).timeout
	ui.hide_goal_message()
	red_team.reset()
	blue_team.reset()
	ball.reset()
	human_controller.reset()
	# The physics engine reports a ball in the goal one frame late. Wait for the last report from
	# before the reset, so that it does not count as a new goal. This timer ends in the next physics
	# frame, and it stops during a pause like the physics engine does.
	await get_tree().create_timer(0.0, false, true).timeout
	is_playing = true
	kicked_off.emit()
