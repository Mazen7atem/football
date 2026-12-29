class_name Goal
extends Node3D
## A goal with posts, a crossbar and a net. It reports when the ball is fully over the line.
## A ball in a goalkeeper's hands does not count.

signal ball_entered


## True when the whole ball is over the line now. The signal reports the same, but one physics frame
## later.
func is_ball_inside(ball: Ball) -> bool:
	return ball.keeper == null and to_local(ball.global_position).x >= ball.radius


func _on_goal_area_body_entered(body: Node3D) -> void:
	if body is Ball and (body as Ball).keeper == null:
		ball_entered.emit()
