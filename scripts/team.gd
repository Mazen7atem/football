class_name Team
extends Node
## One side of the match. It creates its goalkeeper and its outfield players from the formation,
## and gives every AI player a job, so only one of them at a time goes for the ball.

## Distance from the goal line to the goalkeeper.
const KEEPER_DISTANCE: float = 0.6
## No player starts closer than this to the halfway line.
const HALFWAY_MARGIN: float = 1.0

@export var team_color: Color = Color.RED
@export_enum("Right:1", "Left:-1") var attack_direction: int = 1
@export var formation: Formation
## The name of each player. The key is "Goalkeeper" or the name of a spot in the formation.
@export var player_names: Dictionary[String, String] = {}

@export_group("Players")
@export var run_speed: float = 7.0
@export var dribble_speed: float = 6.0
## Seconds a player must stay close to an opponent's ball to steal it.
@export var steal_time: float = 0.4

@export_group("Difficulty")
## Seconds between decisions of the AI players. A higher value makes them react later.
@export var reaction_time: float = 0.25
## Largest random error in the shot direction.
@export var aim_error_degrees: float = 10.0
## An AI player shoots when he is this close to the goal.
@export var shoot_range: float = 11.0
@export_range(0.0, 1.0) var min_shot_power: float = 0.3
@export_range(0.0, 1.0) var max_shot_power: float = 0.8
## How far in front of the opponent an AI player stands when defending.
@export var guard_distance: float = 2.0
## An AI player goes for the ball when he is goal-side and this close to it.
@export var tackle_distance: float = 3.0
## An AI player may dash at the opponent with the ball when he is this close.
@export var dash_distance: float = 3.0
## Seconds an AI player needs to notice that he can dash. A higher value makes him easier to pass.
@export var dash_reaction_time: float = 0.3
## How often an AI player dashes in the wrong direction, from 0 (never) to 1 (always).
@export_range(0.0, 1.0) var dash_miss_chance: float = 0.3
## With the ball, an AI player runs around an opponent who is this close and in the way.
@export var dodge_distance: float = 3.0
## An AI player tries to win the ball only when its carrier is this close to him.
@export var press_distance: float = 100.0
## With the ball, an AI player looks for a pass when an opponent is this close.
@export var pressure_distance: float = 2.5

@export_group("Positions")
## A player is open when no opponent is this close to him.
@export var open_distance: float = 3.0
## An opponent this close to the line of a pass blocks it.
@export var pass_lane_width: float = 1.5
## AI players leave their position by at most this much to mark an opponent.
@export var mark_range: float = 16.0
## AI players keep at least this far from their teammates.
@export var player_spacing: float = 6.5

@export_group("Scene nodes")
@export var pitch: Pitch
@export var ball: Ball
@export var opponents: Team
@export var player_scene: PackedScene
@export var goalkeeper_scene: PackedScene

var goalkeeper: Goalkeeper = null
## The outfield players, in the order of the formation.
var players: Array[Player] = []
var own_goal: Goal = null
var target_goal: Goal = null
var think_timer: float = 0.0


func _ready() -> void:
	own_goal = pitch.left_goal if attack_direction > 0 else pitch.right_goal
	target_goal = pitch.right_goal if attack_direction > 0 else pitch.left_goal
	_create_goalkeeper()
	for spot_name: String in formation.spots:
		_create_player(spot_name)


func _physics_process(delta: float) -> void:
	think_timer -= delta
	if think_timer <= 0.0:
		think_timer = reaction_time
		_give_jobs()


func reset() -> void:
	think_timer = reaction_time
	goalkeeper.reset()
	for player: Player in players:
		player.reset()


## Replaces the values of the AI players and the goalkeeper that depend on the difficulty.
func set_difficulty(difficulty: Difficulty) -> void:
	reaction_time = difficulty.reaction_time
	aim_error_degrees = difficulty.aim_error_degrees
	dash_distance = difficulty.dash_distance
	dash_reaction_time = difficulty.dash_reaction_time
	dash_miss_chance = difficulty.dash_miss_chance
	goalkeeper.speed = difficulty.keeper_speed


## Stops the outfield players until reset() is called. The goalkeeper only blocks the ball.
func freeze() -> void:
	goalkeeper.can_catch = false
	for player: Player in players:
		player.freeze()


## Returns the outfield players, closest to the point first.
func get_players_by_distance(point: Vector3) -> Array[Player]:
	var sorted_players: Array[Player] = players.duplicate()
	sorted_players.sort_custom(
		func(a: Player, b: Player) -> bool:
			var distance_a: float = a.global_position.distance_squared_to(point)
			return distance_a < b.global_position.distance_squared_to(point)
	)
	return sorted_players


func get_closest_player(point: Vector3) -> Player:
	return get_players_by_distance(point)[0]


## True when this team has the ball or has just passed it.
func is_attacking() -> bool:
	return (
		(ball.holder != null and ball.holder.team == self)
		or ball.keeper == goalkeeper
		or (ball.receiver != null and ball.receiver.team == self)
	)


func is_defending() -> bool:
	return opponents.is_attacking()


## Returns the best player for a pass or a throw, or null if nobody is open. A player with more
## space, further up the pitch, is better. A pass along the ground also needs a free lane.
func get_open_player(from: Vector3, max_distance: float, needs_lane: bool) -> Player:
	var best_player: Player = null
	var best_score: float = -INF
	for player: Player in players:
		var point: Vector3 = player.global_position
		var space: float = opponents.get_distance_to(point)
		var is_reachable: bool = point.distance_to(from) <= max_distance
		if player.has_ball() or not is_reachable or space < open_distance:
			continue
		if needs_lane and not is_lane_free(from, point):
			continue
		var forward: float = (point.x - from.x) * attack_direction
		var score: float = minf(space, 8.0) + forward * 0.3
		if score > best_score:
			best_score = score
			best_player = player
	return best_player


## Distance from the point to the closest outfield player of this team.
func get_distance_to(point: Vector3) -> float:
	return get_closest_player(point).global_position.distance_to(point)


## False if an opponent could reach a ball that is passed between the two points.
func is_lane_free(from: Vector3, to: Vector3) -> bool:
	for opponent: Player in opponents.players:
		var point: Vector3 = opponent.global_position
		var is_behind: bool = (point - from).dot(to - from) < 0.0
		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(point, from, to)
		if not is_behind and closest.distance_to(point) < pass_lane_width:
			return false
	return true


## Turns a formation spot into a place on the pitch. See Formation for what the values mean.
func get_spot_position(spot: Vector2) -> Vector3:
	var half_length: float = pitch.length / 2.0
	var from_goal_line: float = minf(spot.x * half_length, half_length - HALFWAY_MARGIN)
	return Vector3(from_goal_line - half_length, 0.0, spot.y * pitch.width / 2.0) * attack_direction


func _give_jobs() -> void:
	var free_players: Array[Player] = []
	for player: Player in get_players_by_distance(ball.global_position):
		if player.is_ai():
			free_players.append(player)

	if free_players.is_empty():
		return
	if is_attacking():
		for player: Player in free_players:
			player.ai_controller.attack()
	elif is_defending():
		_give_defence_jobs(free_players)
	else:
		# A loose ball: the closest AI player gets it, and the others stay in position.
		var chaser: Player = free_players.pop_front()
		chaser.ai_controller.chase_ball()
		for player: Player in free_players:
			player.ai_controller.hold_position()


## One player presses, one protects the goal, and the others mark opponents.
func _give_defence_jobs(free_players: Array[Player]) -> void:
	var carrier: Player = ball.holder
	if carrier:
		var distance: float = free_players[0].global_position.distance_to(carrier.global_position)
		if distance < press_distance:
			var presser: Player = free_players.pop_front()
			presser.ai_controller.press(carrier)
	elif ball.receiver:
		# The opponents are passing: the closest player tries to intercept the ball.
		var chaser: Player = free_players.pop_front()
		chaser.ai_controller.chase_ball()

	if free_players.is_empty():
		return
	var cover_point: Vector3 = get_cover_point()
	var cover: Player = _take_closest(free_players, cover_point)
	cover.ai_controller.move_to(cover_point)

	# Mark the opponents who are closest to our goal first.
	for opponent: Player in opponents.get_players_by_distance(own_goal.global_position):
		if opponent == carrier or free_players.is_empty():
			continue
		var marker: Player = _take_closest(free_players, opponent.global_position)
		var home: Vector3 = marker.ai_controller.get_home_position()
		if home.distance_to(opponent.global_position) < mark_range:
			marker.ai_controller.mark(opponent)
		else:
			marker.ai_controller.hold_position()
	for player: Player in free_players:
		player.ai_controller.hold_position()


## The place between the ball and our goal where one player protects the goal.
func get_cover_point() -> Vector3:
	var goal_position: Vector3 = own_goal.global_position
	var to_ball: Vector3 = ball.global_position - goal_position
	to_ball.y = 0.0
	return goal_position + to_ball.normalized() * clampf(to_ball.length() * 0.35, 4.0, 14.0)


## Removes the player closest to the point from the list and returns him.
func _take_closest(list: Array[Player], point: Vector3) -> Player:
	var closest: Player = list[0]
	for player: Player in list:
		var distance: float = player.global_position.distance_to(point)
		if distance < closest.global_position.distance_to(point):
			closest = player
	list.erase(closest)
	return closest


func _create_goalkeeper() -> void:
	goalkeeper = goalkeeper_scene.instantiate()
	goalkeeper.name = "Goalkeeper"
	goalkeeper.display_name = _get_player_name("Goalkeeper")
	goalkeeper.team = self
	goalkeeper.position.x = (KEEPER_DISTANCE - pitch.length / 2.0) * attack_direction
	_add_member(goalkeeper)


func _create_player(spot_name: String) -> void:
	var player: Player = player_scene.instantiate()
	player.name = spot_name
	player.display_name = _get_player_name(spot_name)
	player.team = self
	player.ball = ball
	player.run_speed = run_speed
	player.dribble_speed = dribble_speed
	player.steal_time = steal_time
	player.position = get_spot_position(formation.spots[spot_name])
	players.append(player)
	_add_member(player)


## A player without a name in the Inspector is called after his position.
func _get_player_name(spot_name: String) -> String:
	return player_names.get(spot_name, spot_name)


## Turns the new player toward the opponent's goal, gives him his colour and adds him.
func _add_member(member: Node3D) -> void:
	member.rotation.y = -attack_direction * PI / 2.0
	(member.get_node("Model") as PlayerModel).team_color = team_color
	add_child(member)
