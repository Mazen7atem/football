class_name Tackle
extends Node3D
## The dash tackle of an outfield player. He lunges in one direction for a moment. If he reaches
## the opponent with the ball from the front or the side, he knocks the ball loose. If he misses,
## he is slow for a while. Goalkeepers cannot be tackled, because a caught ball has no holder.

enum State { IDLE, DASH, RECOVERY }

## Seconds to go down into the slide, and to get up again after a good tackle.
const LEAN_TIME: float = 0.1

@export_group("Dash")
@export var dash_speed: float = 14.0
## Seconds the dash lasts if the player does not reach anybody.
@export var dash_duration: float = 0.25
## Seconds from the start of a dash until the player can dash again.
@export var cooldown: float = 2.0

@export_group("Miss")
## Seconds the player is slow after a miss.
@export var recovery_time: float = 0.6
## Speed of the player during that time. 1 is his normal speed.
@export_range(0.0, 1.0) var recovery_speed: float = 0.35

@export_group("Hit")
## The dash reaches an opponent at this distance. Two players who touch are 0.8 metres apart.
@export var reach: float = 1.1
## A tackle fails within this many degrees of the line straight behind the opponent.
@export_range(0.0, 180.0) var behind_angle: float = 45.0
## Speed of the ball after a good tackle.
@export var knock_speed: float = 5.0
## Seconds before the tackler can take the ball he has knocked loose.
@export var follow_time: float = 0.3

@export_group("Animation")
## How far the player leans back while he slides.
@export var lean_degrees: float = 50.0

var player: Player = null
var state: State = State.IDLE
## Seconds left of the dash or the recovery.
var state_timer: float = 0.0
var cooldown_timer: float = 0.0
## The direction of the current dash.
var direction: Vector3 = Vector3.ZERO
var lean: float = 0.0

@onready var cooldown_ring: MeshInstance3D = $CooldownRing
@onready var dust: CPUParticles3D = $Dust


## Starts a dash if the player can tackle now. Without a direction he goes where he is facing.
func start(new_direction: Vector3) -> void:
	if not is_ready():
		return
	direction = new_direction.normalized()
	if direction == Vector3.ZERO:
		direction = player.get_facing()
	state = State.DASH
	state_timer = dash_duration
	cooldown_timer = cooldown


## Called by the player in every physics frame, after he has moved.
func update(delta: float) -> void:
	cooldown_timer = maxf(cooldown_timer - delta, 0.0)
	state_timer = maxf(state_timer - delta, 0.0)
	if state == State.DASH:
		_update_dash()
	elif state_timer == 0.0:
		state = State.IDLE
	_animate(delta)


func reset() -> void:
	state = State.IDLE
	state_timer = 0.0
	cooldown_timer = 0.0
	lean = 0.0
	_animate(0.0)


func is_ready() -> bool:
	return state == State.IDLE and cooldown_timer == 0.0 and not player.has_ball()


func is_dashing() -> bool:
	return state == State.DASH


## The running speed of the player as a fraction of his normal speed.
func get_speed_factor() -> float:
	return recovery_speed if state == State.RECOVERY else 1.0


func is_behind(opponent: Player) -> bool:
	var from_opponent: Vector3 = player.global_position - opponent.global_position
	var angle: float = opponent.get_facing().angle_to(from_opponent)
	return angle > PI - deg_to_rad(behind_angle)


func _update_dash() -> void:
	var carrier: Player = _get_reached_carrier()
	if player.has_ball():
		_end_dash(State.IDLE)  # He dashed to a loose ball and got it.
	elif carrier and not is_behind(carrier):
		player.ball.knock_loose(player, direction * knock_speed)
		player.cooldown = maxf(player.cooldown, follow_time)
		_end_dash(State.IDLE)
	elif carrier or state_timer == 0.0:
		_end_dash(State.RECOVERY)


## Returns the opponent with the ball if he is close enough and not behind the tackler's back.
func _get_reached_carrier() -> Player:
	var carrier: Player = player.ball.holder
	if carrier == null or carrier.team == player.team:
		return null
	var to_carrier: Vector3 = carrier.global_position - player.global_position
	var is_reached: bool = to_carrier.length() <= reach and to_carrier.dot(direction) > 0.0
	return carrier if is_reached else null


func _end_dash(new_state: State) -> void:
	state = new_state
	state_timer = recovery_time if state == State.RECOVERY else 0.0
	player.velocity = player.velocity.limit_length(player.run_speed)


## The slide, the dust and the ring that fills up until the next tackle is ready.
func _animate(delta: float) -> void:
	var lean_time: float = recovery_time if state == State.RECOVERY else LEAN_TIME
	var target_lean: float = lean_degrees if is_dashing() else 0.0
	lean = move_toward(lean, target_lean, lean_degrees / lean_time * delta)
	player.model.set_lean(deg_to_rad(lean))
	dust.emitting = is_dashing()
	cooldown_ring.visible = cooldown_timer > 0.0 and not player.is_ai()
	if cooldown_ring.visible:
		var progress: float = 1.0 - cooldown_timer / cooldown
		cooldown_ring.set_instance_shader_parameter(&"progress", progress)
