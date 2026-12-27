class_name AIController
extends PlayerController
## Plays for the computer. The Team chooses the job, and this script carries it out.
## The difficulty values are on the Team.

## Home positions and open spaces stay at least this far from the lines.
const PITCH_MARGIN: float = 2.0
## How far a player looks around his home position for open space.
const SEARCH_DISTANCE: float = 7.0
## A player steers around somebody who is this close and in the way.
const AVOID_DISTANCE: float = 1.8
## A tackle that misses goes past the opponent with this much room to spare.
const MISS_MARGIN: float = 0.5

var target_position: Vector3 = Vector3.ZERO
## False for the players who go for the ball. The others keep away from their teammates.
var keeps_spacing: bool = true
var wants_to_shoot: bool = false
## The teammate who gets the next pass, or null.
var pass_receiver: Player = null
## The opponent this player may tackle, or null.
var tackle_target: Player = null
## How long there has been a chance to tackle.
var reaction_timer: float = 0.0


func get_move_direction() -> Vector3:
	var offset: Vector3 = target_position - player.global_position
	offset.y = 0.0
	var direction: Vector3 = _steer_around_players(offset).limit_length(1.0)
	if keeps_spacing:
		direction = (direction + _get_spacing_push()).limit_length(1.0)
	# Do not shuffle around when almost in place.
	return direction if direction.length() > 0.2 else Vector3.ZERO


func use_ball(_delta: float) -> void:
	if wants_to_shoot:
		wants_to_shoot = false
		var power: float = randf_range(player.team.min_shot_power, player.team.max_shot_power)
		player.shoot(_get_shot_direction(), power)
	elif pass_receiver:
		player.pass_to(pass_receiver)
		pass_receiver = null


## Dashes at the opponent if the chance to tackle lasts longer than the reaction time.
func play_without_ball(delta: float) -> void:
	if not _has_tackle_chance():
		reaction_timer = 0.0
		return
	reaction_timer += delta
	if reaction_timer >= player.team.dash_reaction_time:
		player.tackle.start(_get_tackle_direction())


## Forgets the last job and stands still until the Team gives a new one.
func reset() -> void:
	move_to(player.global_position)


# Jobs. The Team calls one of these for every AI player each time it thinks.


func move_to(point: Vector3) -> void:
	target_position = point
	keeps_spacing = true
	wants_to_shoot = false
	pass_receiver = null
	tackle_target = null


func hold_position() -> void:
	move_to(get_home_position())


## Stand between the opponent and our goal.
func mark(opponent: Player) -> void:
	var goal_position: Vector3 = player.team.own_goal.global_position
	var distance: float = player.team.guard_distance
	move_to(opponent.global_position.move_toward(goal_position, distance))


## Run to where the loose ball is going.
func chase_ball() -> void:
	var ball: Ball = player.ball
	var distance: float = player.global_position.distance_to(ball.global_position)
	var seconds: float = minf(distance / player.run_speed, 1.0) * 0.5
	var point: Vector3 = ball.global_position + ball.linear_velocity * seconds
	move_to(player.team.pitch.clamp_to_pitch(point, 0.0))
	keeps_spacing = false


## First get between the carrier and our goal, then go for the ball.
func press(carrier: Player) -> void:
	var position: Vector3 = player.global_position
	var goal_position: Vector3 = player.team.own_goal.global_position
	var ball_position: Vector3 = player.ball.global_position
	var is_goal_side: bool = (
		position.distance_to(goal_position) < ball_position.distance_to(goal_position)
	)
	if is_goal_side and position.distance_to(ball_position) < player.team.tackle_distance:
		move_to(ball_position)
	else:
		mark(carrier)
	keeps_spacing = false
	tackle_target = carrier


## Our team has the ball: use it, receive it, or move into open space.
func attack() -> void:
	if player.has_ball():
		_choose_action_with_ball()
	elif player.ball.receiver == player:
		move_to(player.ball.meeting_point)
		keeps_spacing = false
	else:
		move_to(_get_open_space())


## The place of this player in the formation. The formation moves up and down the pitch with
## the ball. It is higher and wider in attack, and deeper and narrower in defence.
func get_home_position() -> Vector3:
	var team: Team = player.team
	var spot: Vector3 = player.start_transform.origin
	var half_length: float = team.pitch.length / 2.0
	var ball_position: Vector3 = player.ball.global_position
	# Distances from our own goal line.
	var spot_depth: float = half_length + spot.x * team.attack_direction
	var ball_depth: float = half_length + ball_position.x * team.attack_direction
	var depth: float = spot_depth
	if ball_depth < half_length:
		depth *= lerpf(0.5, 1.0, maxf(ball_depth, 0.0) / half_length)
	else:
		depth += (ball_depth - half_length) * 0.7
	var side: float = spot.z
	if team.is_attacking():
		depth += 4.0
		side *= 1.2
	elif team.is_defending():
		depth -= 2.0
		side *= 0.7
	var home: Vector3 = Vector3(
		(depth - half_length) * team.attack_direction, 0.0, side + ball_position.z * 0.25
	)
	return team.pitch.clamp_to_pitch(home, PITCH_MARGIN)


## Shoot in range, pass under pressure if a teammate is open, and otherwise dribble.
func _choose_action_with_ball() -> void:
	var team: Team = player.team
	var position: Vector3 = player.global_position
	move_to(_get_dribble_position())
	keeps_spacing = false
	if position.distance_to(team.target_goal.global_position) < team.shoot_range:
		wants_to_shoot = true
	elif team.opponents.get_distance_to(position) < team.pressure_distance:
		pass_receiver = team.get_open_player(position, INF, true)


## Run to the opponent's goal, but turn aside if an opponent is in the way.
func _get_dribble_position() -> Vector3:
	var position: Vector3 = player.global_position
	var goal_position: Vector3 = player.team.target_goal.global_position
	var opponent: Player = player.team.opponents.get_closest_player(position)
	var dodge_distance: float = player.team.dodge_distance
	var forward: Vector3 = position.direction_to(goal_position)
	var to_opponent: Vector3 = opponent.global_position - position
	if to_opponent.length() > dodge_distance or to_opponent.dot(forward) < 0.0:
		return goal_position
	var sideways: Vector3 = forward.cross(Vector3.UP)
	if sideways.dot(to_opponent) > 0.0:
		sideways = -sideways  # Pass on the side with more space.
	var point: Vector3 = position + (forward + sideways) * dodge_distance
	if not player.team.pitch.clamp_to_pitch(point, 0.0).is_equal_approx(point):
		point = position + (forward - sideways) * dodge_distance  # There is a wall on that side.
	return point


## Tries places around the home position and returns the best one for receiving a pass.
func _get_open_space() -> Vector3:
	var home: Vector3 = get_home_position()
	var best_point: Vector3 = home
	var best_score: float = _get_space_score(home, home)
	for i: int in 8:
		var offset: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * SEARCH_DISTANCE
		var point: Vector3 = player.team.pitch.clamp_to_pitch(home + offset, PITCH_MARGIN)
		var score: float = _get_space_score(point, home)
		if score > best_score:
			best_score = score
			best_point = point
	return best_point


## Far from opponents and teammates is good. So is a free lane to the ball.
func _get_space_score(point: Vector3, home: Vector3) -> float:
	var team: Team = player.team
	var score: float = minf(team.opponents.get_distance_to(point), 8.0)
	for teammate: Player in team.players:
		if teammate != player:
			var teammate_point: Vector3 = teammate.global_position
			if teammate.is_ai() and not teammate.has_ball():
				teammate_point = teammate.ai_controller.target_position
			score -= maxf(8.0 - point.distance_to(teammate_point), 0.0)
	if team.is_lane_free(player.ball.global_position, point):
		score += 4.0
	# Prefer staying near the home position and keeping the last choice.
	score -= point.distance_to(home) * 0.3
	score -= minf(point.distance_to(target_position), 8.0) * 0.2
	return score


## Turns aside if another player is between this player and his target.
func _steer_around_players(offset: Vector3) -> Vector3:
	var direction: Vector3 = offset.normalized()
	var others: Array[Player] = player.team.players + player.team.opponents.players
	for other: Player in others:
		var to_other: Vector3 = other.global_position - player.global_position
		var ahead: float = to_other.dot(direction)
		var aside: float = (to_other - direction * ahead).length()
		var is_close: bool = ahead > 0.0 and ahead < minf(AVOID_DISTANCE, offset.length())
		if other != player and is_close and aside < 0.9:
			var sideways: Vector3 = direction.cross(Vector3.UP)
			if sideways.dot(to_other) > 0.0:
				sideways = -sideways
			return (direction + sideways).normalized()
	return offset


## Pushes the player away from teammates who are too close.
func _get_spacing_push() -> Vector3:
	var push: Vector3 = Vector3.ZERO
	var spacing: float = player.team.player_spacing
	for teammate: Player in player.team.players:
		var away: Vector3 = player.global_position - teammate.global_position
		away.y = 0.0
		if teammate != player and away.length() < spacing:
			push += away.normalized() * (1.0 - away.length() / spacing)
	return push


## True when a dash could win the ball now: close enough, and not from behind.
func _has_tackle_chance() -> bool:
	if tackle_target == null or not tackle_target.has_ball() or not player.tackle.is_ready():
		return false
	var distance: float = player.global_position.distance_to(tackle_target.global_position)
	return distance < player.team.dash_distance and not player.tackle.is_behind(tackle_target)


## Aims so that the dash meets the running opponent. A mistake is aimed just wide enough to pass
## him, on the side he is moving away from.
func _get_tackle_direction() -> Vector3:
	var to_target: Vector3 = tackle_target.global_position - player.global_position
	var angle: float = 0.0
	if randf() < player.team.dash_miss_chance:
		var miss_distance: float = player.tackle.reach + MISS_MARGIN
		angle = asin(minf(miss_distance / to_target.length(), 1.0))
		if to_target.cross(tackle_target.velocity).y > 0.0:
			angle = -angle
	# This is the path of the dash as the opponent sees it. Adding his own velocity gives the
	# path over the ground.
	var path: Vector3 = to_target.normalized().rotated(Vector3.UP, angle)
	var target_velocity: Vector3 = tackle_target.velocity
	var along: float = path.dot(target_velocity)
	var spare: float = player.tackle.dash_speed ** 2 - target_velocity.length_squared()
	var path_speed: float = sqrt(maxf(along ** 2 + spare, 0.0)) - along
	return path * path_speed + target_velocity


func _get_shot_direction() -> Vector3:
	var goal_position: Vector3 = player.team.target_goal.global_position
	var direction: Vector3 = player.global_position.direction_to(goal_position)
	var max_error: float = player.team.aim_error_degrees
	return direction.rotated(Vector3.UP, deg_to_rad(randf_range(-max_error, max_error)))
