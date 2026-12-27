class_name Goalkeeper
extends AnimatableBody3D
## Walks from post to post. He catches a slow ball, holds it for a moment and throws it
## to a teammate. A fast ball just bounces off his body.

signal ball_thrown(receiver: Player)
signal ball_caught

enum State { PATROL, CATCH, HOLD, THROW }

const ANIMATIONS: Dictionary[State, StringName] = {
	State.PATROL: &"ready",
	State.CATCH: &"catch",
	State.HOLD: &"hold",
	State.THROW: &"throw",
}

@export var speed: float = 4.0
## How far the keeper walks to each side of the middle of the goal.
@export var walk_distance: float = 2.5

@export_group("Catching")
## The keeper catches a ball that hits him at this speed or slower. A faster ball bounces off.
@export var catch_max_speed: float = 14.0
## Seconds the keeper holds the ball before he throws it.
@export var hold_time: float = 1.0
## Speed of the throw along the ground. The ball flies in an arc to the teammate's feet.
@export var throw_speed: float = 12.0
## Longest flight in seconds. It limits the height of a throw to a teammate far away.
@export var max_throw_time: float = 1.2
## Opponents cannot take the ball for this many seconds after a throw.
@export var throw_protection: float = 0.3
## Seconds after a throw before the keeper can catch again.
@export var catch_cooldown: float = 0.5

## The name of this goalkeeper. It comes from the Team and never changes during a match.
var display_name: String = ""
var team: Team = null
var direction: float = 1.0
var state: State = State.PATROL
## False while "GOAL!" is showing. The keeper then only blocks the ball.
var can_catch: bool = true
var hold_timer: float = 0.0
var cooldown_timer: float = 0.0
## The ball he caught last. He holds it only while ball.keeper is this keeper.
var ball: Ball = null

@onready var hold_point: Marker3D = $HoldPoint
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var name_label: NameLabel = $NameLabel


func _ready() -> void:
	name_label.text = display_name


func _physics_process(delta: float) -> void:
	_update_cooldown(delta)
	match state:
		State.PATROL:
			_patrol(delta)
		State.HOLD:
			hold_timer -= delta
			if hold_timer <= 0.0:
				_change_state(State.THROW)


## An opponent's dribble is always caught. Any other ball must be slow enough.
func will_catch(hit_ball: Ball) -> bool:
	if not can_catch or state != State.PATROL or cooldown_timer > 0.0:
		return false
	if hit_ball.holder and hit_ball.holder.team != team:
		return true
	return hit_ball.last_velocity.length() <= catch_max_speed


func catch_ball(caught_ball: Ball) -> void:
	ball = caught_ball
	ball.start_catch(self, animation_player.get_animation(&"catch").length)
	_change_state(State.CATCH)
	ball_caught.emit()


## Lets go of the ball and returns to the patrol, ready to catch again.
func reset() -> void:
	if ball and ball.keeper == self:
		ball.release()
	can_catch = true
	cooldown_timer = 0.0
	_change_state(State.PATROL)
	animation_player.advance(0.0)  # Shows the ready pose now, even if the game is paused.


func _patrol(delta: float) -> void:
	position.z += direction * speed * delta
	if absf(position.z) >= walk_distance:
		direction = -signf(position.z)


func _change_state(new_state: State) -> void:
	state = new_state
	hold_timer = hold_time
	animation_player.play(ANIMATIONS[state])


## The ball only reports new contacts, so check for one that began during the cooldown.
func _update_cooldown(delta: float) -> void:
	if cooldown_timer <= 0.0:
		return
	cooldown_timer = maxf(cooldown_timer - delta, 0.0)
	if cooldown_timer == 0.0 and self in ball.get_colliding_bodies() and will_catch(ball):
		catch_ball(ball)


## Called by the throw animation when the arms are fully forward.
func _throw_ball() -> void:
	if ball.keeper != self:
		return
	var teammate: Player = _get_throw_receiver()
	var forward: Vector3 = -global_basis.z
	var to_teammate: Vector3 = teammate.global_position - hold_point.global_position
	to_teammate.y = 0.0
	# Never throw back toward our own goal.
	to_teammate += forward * maxf(-to_teammate.dot(forward), 0.0)
	if to_teammate.is_zero_approx():
		to_teammate = forward
	var flight_time: float = clampf(to_teammate.length() / throw_speed, 0.2, max_throw_time)
	var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	var drop: float = ball.global_position.y - ball.radius
	var rise_speed: float = gravity * flight_time / 2.0 - drop / flight_time
	cooldown_timer = catch_cooldown
	ball.kick(to_teammate.normalized() * throw_speed + Vector3.UP * rise_speed)
	ball.send_to(teammate, teammate.global_position)
	ball.protect(team, throw_protection)
	ball_thrown.emit(teammate)


## The most open teammate the throw can reach, or the closest one if nobody is open.
func _get_throw_receiver() -> Player:
	var reach: float = throw_speed * max_throw_time + 1.0
	var teammate: Player = team.get_open_player(global_position, reach, false)
	return teammate if teammate else team.get_closest_player(global_position)


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name == ANIMATIONS[State.CATCH]:
		_change_state(State.HOLD)
	elif animation_name == ANIMATIONS[State.THROW]:
		_change_state(State.PATROL)
