class_name PlayerController
extends Node
## Decides what a player does. HumanController reads the keyboard and the mouse, AIController
## thinks for itself.

## The player who follows this controller.
var player: Player = null


## Returns the direction the player should move in. Length is 0 to 1.
func get_move_direction() -> Vector3:
	return Vector3.ZERO


## Returns the direction the player should turn to. Normally he looks where he runs.
func get_look_direction(move_direction: Vector3) -> Vector3:
	return move_direction


## Called every physics frame while the player has the ball.
func use_ball(_delta: float) -> void:
	pass


## Called every physics frame while the player does not have the ball.
func play_without_ball(_delta: float) -> void:
	pass
