class_name HumanController
extends PlayerController
## Lets the person at the keyboard control one outfield player of a team at a time.
## Control follows the ball inside the team, and the switch key passes or changes the player.

@export var team: Team
@export var ball: Ball
## Pressing the switch key again within this many seconds moves on to the next closest player.
@export var cycle_time: float = 0.8
## A teammate this many degrees or less from the facing direction counts as in front.
@export var pass_angle: float = 60.0
## The receiver of a pass goes to meet the ball for this long, unless a new key is pressed.
@export var receive_time: float = 1.5

var cycle_timer: float = 0.0
## The players who come next while the switch key is pressed again and again.
var cycle_players: Array[Player] = []
## Counts down while the receiver of a pass or a keeper's throw goes to meet the ball.
var receive_timer: float = 0.0
## The direction that was already held when the ball was sent.
var old_direction: Vector3 = Vector3.ZERO


func _ready() -> void:
	ball.taken.connect(_on_ball_taken)
	team.goalkeeper.ball_thrown.connect(_control_receiver)
	reset()


func _physics_process(delta: float) -> void:
	cycle_timer = maxf(cycle_timer - delta, 0.0)
	receive_timer = maxf(receive_timer - delta, 0.0)
	if not Input.is_action_just_pressed("switch_player"):
		return
	if player.has_ball():
		_pass_ball()
	elif ball.keeper != team.goalkeeper:
		_switch_player()


## Gives control to the player who is closest to the ball at kick-off.
func reset() -> void:
	control(team.get_closest_player(ball.start_position))


func control(new_player: Player) -> void:
	cycle_timer = 0.0
	receive_timer = 0.0
	if new_player == player:
		return
	if player:
		player.set_human_controller(null)
	player = new_player
	player.set_human_controller(self)


func get_move_direction() -> Vector3:
	var direction: Vector3 = _get_input_direction()
	var is_old: bool = direction.is_zero_approx() or direction.is_equal_approx(old_direction)
	if receive_timer > 0.0 and ball.holder == null and is_old:
		var to_ball: Vector3 = ball.meeting_point - player.global_position
		return Vector3(to_ball.x, 0.0, to_ball.z).limit_length(1.0)
	receive_timer = 0.0
	return direction


## Hold the shoot key to charge, release it to shoot.
func use_ball(delta: float) -> void:
	if Input.is_action_pressed("shoot"):
		player.charge_shot(delta)
	elif player.charge > 0.0:
		player.shoot(player.get_facing(), player.charge)


func _get_input_direction() -> Vector3:
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	return Vector3(input.x, 0.0, input.y)


func _pass_ball() -> void:
	var receiver: Player = _get_receiver()
	player.pass_to(receiver)
	_control_receiver(receiver)


## The ball is on its way to the new player. Keys that are still held from before must not
## make him run away from it, so he goes to meet it until it arrives or a new key is pressed.
func _control_receiver(receiver: Player) -> void:
	control(receiver)
	receive_timer = receive_time
	old_direction = _get_input_direction()


## Returns the teammate closest to the facing direction. If nobody is in front, returns
## the nearest teammate.
func _get_receiver() -> Player:
	var teammates: Array[Player] = team.get_players_by_distance(player.global_position)
	teammates.erase(player)
	var receiver: Player = teammates[0]
	var smallest_angle: float = deg_to_rad(pass_angle)
	for teammate: Player in teammates:
		var direction: Vector3 = player.global_position.direction_to(teammate.global_position)
		var angle: float = player.get_facing().angle_to(direction)
		if angle <= smallest_angle:
			smallest_angle = angle
			receiver = teammate
	return receiver


## Takes the player closest to the ball, or the next one if the key is pressed again quickly.
func _switch_player() -> void:
	if cycle_timer == 0.0 or cycle_players.is_empty():
		cycle_players = team.get_players_by_distance(ball.global_position)
		cycle_players.erase(player)
	control(cycle_players.pop_front())
	cycle_timer = cycle_time


func _on_ball_taken(new_holder: Player) -> void:
	if new_holder.team == team:
		control(new_holder)
