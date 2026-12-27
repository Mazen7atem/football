class_name MatchCamera
extends Camera3D
## TV-style camera. It slides after the ball but never rotates.

@export var target: Node3D
@export var pitch: Pitch
@export var follow_speed: float = 4.0
## The camera stops sliding left or right at this distance from the goal line.
@export var end_margin: float = 17.0
## How much of the ball's movement toward or away from the camera is followed (0 to 1).
@export var depth_follow: float = 0.3

@onready var start_position: Vector3 = global_position


func _physics_process(delta: float) -> void:
	var goal_position: Vector3 = start_position
	var side_limit: float = maxf(pitch.length / 2.0 - end_margin, 0.0)
	goal_position.x = clampf(target.global_position.x, -side_limit, side_limit)
	goal_position.z += target.global_position.z * depth_follow
	# This form of lerp is smooth and does not depend on the frame rate.
	global_position = global_position.lerp(goal_position, 1.0 - exp(-follow_speed * delta))
