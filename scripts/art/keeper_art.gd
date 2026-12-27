class_name KeeperArt
extends CharacterArt
## Shows what a goalkeeper does. His animations have the same length as the ones in the Goalkeeper
## scene, and the ball leaves his hand at the same moment.

## The wind-up starts this many seconds before he throws. In the game the ball does not move yet, so
## only its picture follows the hand.
const WIND_UP_TIME: float = 0.3

var ball_bone: int = -1

@onready var keeper: Goalkeeper = get_parent()


func _ready() -> void:
	super()
	ball_bone = skeleton.find_bone("ball")
	if settings.use_new_art:
		animation_player.play(&"ready")


func _process(_delta: float) -> void:
	match keeper.state:
		Goalkeeper.State.PATROL:
			if is_celebrating:
				_play(&"celebrate", 0.15)
			else:
				# At the end of a throw he is ready already.
				_play(&"ready", 0.12, clampf(keeper.speed / 4.0, 0.6, 1.5))
		Goalkeeper.State.CATCH:
			_play(&"catch", 0.05)
		Goalkeeper.State.HOLD:
			if keeper.hold_timer <= WIND_UP_TIME:
				_play(&"windup", 0.0)
			else:
				_play(&"hold", 0.05)
		Goalkeeper.State.THROW:
			_play(&"throw", 0.0)
	_move_ball_picture()


## During the wind-up the picture of the ball is in the throwing hand. When the game throws the ball,
## the hand is exactly where the ball is, so nothing jumps.
func _move_ball_picture() -> void:
	if keeper.ball == null:
		return
	var art: Node3D = keeper.ball.get_node_or_null(^"Art")
	if art == null:
		return
	var animation: StringName = animation_player.current_animation
	if keeper.ball.keeper == keeper and (animation == &"windup" or animation == &"throw"):
		var in_hand: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(ball_bone).origin)
		var offset: Vector3 = in_hand - keeper.hold_point.global_position
		art.position = keeper.ball.global_basis.inverse() * offset
	elif art.position != Vector3.ZERO and keeper.ball.keeper != keeper:
		art.position = Vector3.ZERO
