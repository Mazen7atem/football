class_name PlayerArt
extends CharacterArt
## Shows what an outfield player does: he runs, kicks, slides into a tackle and celebrates.

## The running animation fits this speed in metres per second.
const RUN_ANIMATION_SPEED: float = 5.5
## Slower than this he stands still.
const MIN_RUN_SPEED: float = 0.6
## The game sends the ball away at once, so the kick starts just before the foot meets the ball. In
## the animation that is at 0.1 seconds.
const KICK_START: float = 0.085
## After the follow-through a running player goes back to his run.
const KICK_END_RUNNING: float = 0.3

## True from the kick until the leg is down again.
var is_kicking: bool = false

@onready var player: Player = get_parent()


func _ready() -> void:
	super()
	if settings.use_new_art:
		player.shot.connect(func(_power: float) -> void: _kick())
		player.passed.connect(_kick)
		animation_player.play(&"idle")
		# Not everybody breathes at the same time.
		animation_player.seek(fposmod(player.position.x * 0.37 + player.position.z * 0.61, 2.0))


func _process(_delta: float) -> void:
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	if is_celebrating:
		is_kicking = false
		_play(&"celebrate", 0.15)
	elif player.tackle.is_dashing():
		is_kicking = false
		_play(&"tackle", 0.04)
	elif is_kicking and _is_kick_going_on(speed):
		pass
	elif speed > MIN_RUN_SPEED:
		_play(&"run", _get_blend(), clampf(speed / RUN_ANIMATION_SPEED, 0.5, 1.6))
	elif player.charge > 0.0 and player.has_ball():
		_play(&"charge", 0.15)
	else:
		_play(&"idle", maxf(_get_blend(), 0.18))


func _kick() -> void:
	is_kicking = true
	animation_player.play(&"kick", 0.04)
	animation_player.speed_scale = 1.0
	animation_player.seek(KICK_START)


func _is_kick_going_on(speed: float) -> bool:
	var time: float = animation_player.current_animation_position
	is_kicking = (
		animation_player.current_animation == &"kick"
		and not (speed > MIN_RUN_SPEED and time > KICK_END_RUNNING)
	)
	return is_kicking


## Getting up after a slide takes longer than any other change.
func _get_blend() -> float:
	if animation_player.assigned_animation != &"tackle":
		return 0.12
	return 0.4 if player.tackle.state == Tackle.State.RECOVERY else 0.15
