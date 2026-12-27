class_name PlayerController
extends Node
## Decides what a player does. HumanController reads the keyboard, AIController thinks for itself.

## The player who follows this controller.
var player: Player = null


## Returns the direction the player should move in. Length is 0 to 1.
func get_move_direction() -> Vector3:
	return Vector3.ZERO


## Called every physics frame while the player has the ball.
func use_ball(_delta: float) -> void:
	pass
