class_name HumanController
extends PlayerController
## Lets the person at the keyboard control one outfield player of a team at a time.
## The keys move him and the mouse aims his shots and passes. Control follows the ball inside
## the team, and the switch key passes or changes the player.

@export var team: Team
@export var ball: Ball
## The camera that turns the mouse position into a point on the ground.
@export var camera: Camera3D
## Pressing the switch key again within this many seconds moves on to the next closest player.
@export var cycle_time: float = 0.8
## The receiver of a pass goes to meet the ball for this long, unless a new key is pressed.
@export var receive_time: float = 1.5
## The aim keeps its last direction while the mouse is this close to the player or the ball.
@export var min_aim_distance: float = 1.0

@export_group("Shooting")
## Seconds needed to charge a full-power shot, with the mouse or with the shoot key.
@export var charge_time: float = 1.0
## Speed of the player while he charges with the mouse. 1 is his normal speed with the ball.
@export_range(0.0, 1.0) var charging_move_speed: float = 0.6
## Speed of the shortest and the longest mouse shot. The shoot key and the AI use the values
## in the Player scene.
@export var min_shot_speed: float = 8.0
@export var max_shot_speed: float = 22.0
## How high the top of the ball gets in a full-power mouse shot. The crossbar is at 2.5 metres,
## so a lower value goes under it from any distance.
@export var max_shot_height: float = 2.0

var cycle_timer: float = 0.0
## The players who come next while the switch key is pressed again and again.
var cycle_players: Array[Player] = []
## Counts down while the receiver of a pass or a keeper's throw goes to meet the ball.
var receive_timer: float = 0.0
## The direction that was already held when the ball was sent.
var old_direction: Vector3 = Vector3.ZERO
## The point on the ground under the mouse.
var aim_point: Vector3 = Vector3.ZERO
## The flat direction from the ball to the aim point. Without the ball it starts at the player.
var aim_direction: Vector3 = Vector3.ZERO
## The input that started the current charge: "aim_shoot" (the mouse) or "shoot" (the key).
var charge_action: StringName = &"aim_shoot"
## True after a pause until the shoot and tackle buttons are up. Until then they do nothing, so a
## click in the menu cannot become a shot or a tackle.
var is_waiting_for_release: bool = false


func _ready() -> void:
	ball.taken.connect(_on_ball_taken)
	team.goalkeeper.ball_thrown.connect(_control_receiver)
	aim_direction = Vector3.RIGHT * team.attack_direction
	reset()


## A pause cancels the shot that is charging.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		player.charge = 0.0
		is_waiting_for_release = true


## The camera moves, so the point under the mouse changes even when the mouse does not.
func _process(_delta: float) -> void:
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var ground: Plane = Plane(Vector3.UP)
	var hit: Variant = ground.intersects_ray(
		camera.project_ray_origin(mouse), camera.project_ray_normal(mouse)
	)
	if hit is Vector3:
		aim_point = hit
	_update_aim_direction()


func _physics_process(delta: float) -> void:
	cycle_timer = maxf(cycle_timer - delta, 0.0)
	receive_timer = maxf(receive_timer - delta, 0.0)
	if is_waiting_for_release:
		is_waiting_for_release = (
			_is_held(&"aim_shoot") or _is_held(&"shoot") or _is_held(&"tackle")
		)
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
	return direction * charging_move_speed if is_charging_with_mouse() else direction


## While he charges with the mouse, the player turns to the aim direction wherever he runs.
func get_look_direction(move_direction: Vector3) -> Vector3:
	return aim_direction if is_charging_with_mouse() else move_direction


## Hold the mouse button or the shoot key to charge, release it to shoot.
func use_ball(delta: float) -> void:
	if is_waiting_for_release:
		return
	if player.charge == 0.0:
		charge_action = &"aim_shoot" if _is_held(&"aim_shoot") else &"shoot"
	if _is_held(charge_action):
		player.charge = minf(player.charge + delta / charge_time, 1.0)
	elif is_charging_with_mouse():
		_shoot_at_aim_point()
	elif player.charge > 0.0:
		player.shoot(player.get_facing(), player.charge)


## The tackle button makes the player dash where he is running.
func play_without_ball(_delta: float) -> void:
	if Input.is_action_just_pressed("tackle") and not is_waiting_for_release:
		player.tackle.start(get_move_direction())


func is_charging_with_mouse() -> bool:
	return player.charge > 0.0 and charge_action == &"aim_shoot"


## Returns the teammate closest to the aim direction. He gets the ball if the player passes now.
func get_receiver() -> Player:
	var from: Vector3 = _get_aim_origin()
	var receiver: Player = null
	var smallest_angle: float = INF
	for teammate: Player in team.players:
		var to_teammate: Vector3 = teammate.global_position - from
		to_teammate.y = 0.0
		var angle: float = aim_direction.angle_to(to_teammate)
		if teammate != player and angle < smallest_angle:
			smallest_angle = angle
			receiver = teammate
	return receiver


## True even for a click so short that the button is up again before the game looks at it.
func _is_held(action: StringName) -> bool:
	return Input.is_action_pressed(action) or Input.is_action_just_pressed(action)


## Keeps the last direction if the mouse is almost on top of the player or the ball.
func _update_aim_direction() -> void:
	var from: Vector3 = _get_aim_origin()
	var to_aim_point: Vector3 = aim_point - from
	to_aim_point.y = 0.0
	var player_distance: float = aim_point.distance_to(player.global_position)
	if minf(to_aim_point.length(), player_distance) >= min_aim_distance:
		aim_direction = to_aim_point.normalized()


## The aim starts at the ball, or at the player when he does not have it.
func _get_aim_origin() -> Vector3:
	var origin: Node3D = player
	if player.has_ball():
		origin = ball
	# In _process() this is the place where it is drawn, which is between two physics frames.
	return origin.get_global_transform_interpolated().origin


## More charge makes the shot faster and a little higher.
func _shoot_at_aim_point() -> void:
	_update_aim_direction()
	var speed: float = lerpf(min_shot_speed, max_shot_speed, player.charge)
	var rise: float = maxf(max_shot_height - ball.radius * 2.0, 0.0) * player.charge
	var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	ball.kick(aim_direction * speed + Vector3.UP * sqrt(2.0 * gravity * rise))
	player.shot.emit(player.charge)
	player.charge = 0.0


func _get_input_direction() -> Vector3:
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	return Vector3(input.x, 0.0, input.y)


func _pass_ball() -> void:
	var receiver: Player = get_receiver()
	player.pass_to(receiver)
	_control_receiver(receiver)


## The ball is on its way to the new player. Keys that are still held from before must not
## make him run away from it, so he goes to meet it until it arrives or a new key is pressed.
func _control_receiver(receiver: Player) -> void:
	control(receiver)
	receive_timer = receive_time
	old_direction = _get_input_direction()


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
