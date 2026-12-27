class_name Player
extends CharacterBody3D
## An outfield player of either team. He runs, takes the ball, tackles, passes and shoots.
## His controller, a human or the AI, decides what he does.

signal passed
## The power is from 0 to 1.
signal shot(power: float)

@export_group("Movement")
@export var run_speed: float = 7.0
@export var dribble_speed: float = 6.0
@export var acceleration: float = 40.0
## How fast the player turns, in radians per second.
@export var turn_speed: float = 14.0

@export_group("Ball control")
## The player can take the ball when it is this close.
@export var ball_reach: float = 1.3
## How far in front of the player the ball is kept.
@export var ball_offset: float = 0.8
## Seconds the player must stay close to an opponent's ball to steal it.
@export var steal_time: float = 0.4
## Seconds before the player can take the ball again after losing or shooting it.
@export var steal_cooldown: float = 0.5

@export_group("Shooting")
@export var min_shot_speed: float = 8.0
@export var max_shot_speed: float = 22.0
## Upward speed as a fraction of the shot speed.
@export var shot_lift: float = 0.2

@export_group("Passing")
## A pass starts at the base speed, plus the extra speed for every metre to the receiver.
@export var pass_base_speed: float = 10.0
@export var pass_speed_per_metre: float = 0.8
@export var max_pass_speed: float = 26.0
## Average speed of a pass. It is used to aim ahead of a running teammate.
@export var pass_pace: float = 16.0

## The name of this player. It comes from the Team and never changes during a match.
var display_name: String = ""
var team: Team = null
var ball: Ball = null
## The human who controls this player, or null while the AI plays for him.
var human_controller: HumanController = null
## Shot charge from 0 (none) to 1 (full power).
var charge: float = 0.0
var cooldown: float = 0.0
var steal_timer: float = 0.0

@onready var start_transform: Transform3D = global_transform
@onready var ai_controller: AIController = $AIController
@onready var control_marker: Node3D = $ControlMarker
@onready var name_label: NameLabel = $NameLabel
@onready var model: PlayerModel = $Model
@onready var tackle: Tackle = $Tackle


func _ready() -> void:
	name_label.text = display_name
	tackle.player = self
	ai_controller.player = self
	ai_controller.reset()


func _physics_process(delta: float) -> void:
	var controller: PlayerController = ai_controller
	if human_controller:
		controller = human_controller
	cooldown = maxf(cooldown - delta, 0.0)
	var move_direction: Vector3 = controller.get_move_direction()
	_move(move_direction, controller.get_look_direction(move_direction), delta)
	_try_to_take_ball(delta)
	tackle.update(delta)
	if has_ball():
		controller.use_ball(delta)
	else:
		charge = 0.0
		controller.play_without_ball(delta)


## Hands the player to a human, or back to the AI with null.
func set_human_controller(new_controller: HumanController) -> void:
	human_controller = new_controller
	control_marker.visible = not is_ai()
	name_label.set_controlled(not is_ai())
	charge = 0.0
	ai_controller.reset()


func is_ai() -> bool:
	return human_controller == null


func shoot(direction: Vector3, power: float) -> void:
	var shot_speed: float = lerpf(min_shot_speed, max_shot_speed, power)
	ball.kick((direction + Vector3.UP * shot_lift) * shot_speed)
	charge = 0.0
	shot.emit(power)


## Kicks the ball along the ground to where the receiver will be. A longer pass is faster.
func pass_to(receiver: Player) -> void:
	var distance: float = ball.global_position.distance_to(receiver.global_position)
	var meeting_point: Vector3 = receiver.global_position + receiver.velocity * distance / pass_pace
	meeting_point = team.pitch.clamp_to_pitch(meeting_point, 1.0)
	var to_point: Vector3 = meeting_point - ball.global_position
	to_point.y = 0.0
	var speed: float = pass_base_speed + pass_speed_per_metre * to_point.length()
	ball.kick(to_point.normalized() * minf(speed, max_pass_speed))
	ball.send_to(receiver, meeting_point)
	passed.emit()


func has_ball() -> bool:
	return ball.holder == self


func get_facing() -> Vector3:
	return -global_basis.z


## The point in front of the player where a controlled ball is kept.
func get_ball_point() -> Vector3:
	return global_position + get_facing() * ball_offset


func start_cooldown() -> void:
	cooldown = steal_cooldown


## Stops the player until reset() is called.
func freeze() -> void:
	set_physics_process(false)
	velocity = Vector3.ZERO
	charge = 0.0
	tackle.reset()


func reset() -> void:
	set_physics_process(true)
	global_transform = start_transform
	velocity = Vector3.ZERO
	charge = 0.0
	cooldown = 0.0
	tackle.reset()
	ai_controller.reset()
	reset_physics_interpolation()


func _move(direction: Vector3, look_direction: Vector3, delta: float) -> void:
	if tackle.is_dashing():
		velocity = tackle.direction * tackle.dash_speed
		look_direction = tackle.direction
	else:
		var speed: float = dribble_speed if has_ball() else run_speed
		speed *= tackle.get_speed_factor()
		velocity = velocity.move_toward(direction * speed, acceleration * delta)
	if look_direction != Vector3.ZERO:
		var target_angle: float = atan2(-look_direction.x, -look_direction.z)
		rotation.y = rotate_toward(rotation.y, target_angle, turn_speed * delta)
	move_and_slide()


func _try_to_take_ball(delta: float) -> void:
	var is_close: bool = global_position.distance_to(ball.global_position) < ball_reach
	var team_has_ball: bool = ball.holder != null and ball.holder.team == team
	if team_has_ball or not ball.can_be_taken_by(team) or cooldown > 0.0 or not is_close:
		steal_timer = 0.0
		return
	steal_timer += delta
	if ball.holder == null or steal_timer >= steal_time:
		ball.take(self)
