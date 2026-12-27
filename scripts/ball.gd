class_name Ball
extends RigidBody3D
## The football. A player can dribble it, a goalkeeper can catch it, and otherwise it rolls
## and bounces freely.
## It returns to the centre if it leaves the arena or gets stuck.

signal taken(new_holder: Player)
## A tackle has won the ball.
signal knocked_loose
## The ball has touched something and was not caught. The speed is how much its velocity changed.
signal hit(body: Node, hit_speed: float)

@export var pitch: Pitch
@export var rolling_friction: float = 0.5
## A pass that becomes slower than this is a loose ball.
@export var min_pass_speed: float = 3.0

@export_group("Held by a player")
## How strongly the ball is pulled to the point in front of its holder.
@export var hold_strength: float = 15.0
## Fastest speed at which the ball is pulled there.
@export var max_pull_speed: float = 10.0
## The holder loses the ball if something blocks it and it falls this far behind.
@export var lose_distance: float = 2.0

@export_group("Reset")
## A free ball that stays within stuck_distance metres for stuck_time seconds is reset.
@export var stuck_time: float = 4.0
@export var stuck_distance: float = 0.5

## The player who controls the ball, or null when the ball is free.
var holder: Player = null
## The goalkeeper who has caught the ball, or null. Nobody can take the ball from him.
var keeper: Goalkeeper = null
## Name and team of the player who touched the ball last. A goal is credited to him.
## A ball that only bounces off a goalkeeper still belongs to the player who kicked it.
var last_touch_name: String = ""
var last_touch_team: Team = null
## The player a pass or a throw is meant for, or null when the ball is loose.
var receiver: Player = null
## The place where the receiver should meet the ball.
var meeting_point: Vector3 = Vector3.ZERO
## Only this team can take the ball until protection_timer runs out.
var protected_team: Team = null
var protection_timer: float = 0.0
## Velocity in the previous physics frame, so just before the ball hit something.
var last_velocity: Vector3 = Vector3.ZERO
var stuck_timer: float = 0.0
var last_position: Vector3
var catch_start: Vector3
var catch_time: float = 0.0
## How far the ball has moved into the goalkeeper's hands, from 0 to 1.
var catch_progress: float = 0.0

@onready var start_position: Vector3 = global_position
@onready var free_bounce: float = physics_material_override.bounce
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var radius: float = (collision_shape.shape as SphereShape3D).radius


func _physics_process(delta: float) -> void:
	protection_timer = maxf(protection_timer - delta, 0.0)
	if keeper:
		_follow_keeper(delta)
		return
	if holder:
		_follow_holder()
	else:
		_roll_freely(delta)
	if not pitch.is_in_arena(global_position):
		reset()
	last_velocity = linear_velocity


func take(new_holder: Player) -> void:
	release()
	holder = new_holder
	last_touch_name = holder.display_name
	last_touch_team = holder.team
	physics_material_override.bounce = 0.0  # Stops a held ball shaking against walls.
	taken.emit(new_holder)


## The ball moves into the goalkeeper's hands within move_time seconds and stays there.
func start_catch(new_keeper: Goalkeeper, move_time: float) -> void:
	release()
	keeper = new_keeper
	last_touch_name = keeper.display_name
	last_touch_team = keeper.team
	catch_start = global_position
	catch_time = move_time
	catch_progress = 0.0
	_update_physics.call_deferred()  # Physics cannot change while a collision is reported.


func release() -> void:
	if holder:
		holder.start_cooldown()
	holder = null
	if keeper:
		keeper = null
		_update_physics()
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
	receiver = null
	protection_timer = 0.0
	physics_material_override.bounce = free_bounce
	stuck_timer = 0.0


func kick(kick_velocity: Vector3) -> void:
	release()
	linear_velocity = kick_velocity
	last_velocity = kick_velocity


## A tackle takes the ball away from its holder. The tackler is now the last to touch it.
func knock_loose(tackler: Player, knock_velocity: Vector3) -> void:
	kick(knock_velocity)
	last_touch_name = tackler.display_name
	last_touch_team = tackler.team
	knocked_loose.emit()


## Call this after kick() to tell both teams who the ball is meant for.
func send_to(new_receiver: Player, new_meeting_point: Vector3) -> void:
	receiver = new_receiver
	meeting_point = new_meeting_point


func protect(team: Team, seconds: float) -> void:
	protected_team = team
	protection_timer = seconds


## False while a goalkeeper holds the ball or his throw is still protected.
func can_be_taken_by(team: Team) -> bool:
	return keeper == null and (protection_timer == 0.0 or team == protected_team)


func reset() -> void:
	release()
	last_touch_name = ""
	last_touch_team = null
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = start_position
	reset_physics_interpolation()


func _follow_holder() -> void:
	var target: Vector3 = holder.get_ball_point()
	target.y = radius
	var pull: Vector3 = (target - global_position) * hold_strength
	linear_velocity = holder.velocity + pull.limit_length(max_pull_speed)
	if global_position.distance_to(holder.global_position) > lose_distance:
		release()


func _follow_keeper(delta: float) -> void:
	catch_progress = minf(catch_progress + delta / catch_time, 1.0)
	var weight: float = smoothstep(0.0, 1.0, catch_progress)
	global_position = catch_start.lerp(keeper.hold_point.global_position, weight)


## While a goalkeeper has the ball, it does not move by itself or touch anything.
func _update_physics() -> void:
	freeze = keeper != null
	collision_shape.disabled = keeper != null


func _roll_freely(delta: float) -> void:
	var on_ground: bool = global_position.y < radius + 0.05
	linear_damp = rolling_friction if on_ground else 0.0
	if global_position.distance_to(last_position) > stuck_distance:
		last_position = global_position
		stuck_timer = 0.0
	if receiver and _has_missed_receiver():
		receiver = null
	stuck_timer += delta
	if stuck_timer >= stuck_time:
		reset()


## True when the ball has rolled past the meeting point or is too slow to get there.
func _has_missed_receiver() -> bool:
	var to_point: Vector3 = meeting_point - global_position
	return to_point.dot(linear_velocity) < 0.0 or linear_velocity.length() < min_pass_speed


## A goalkeeper catches the ball, or knocks it away from the player who holds it.
func _on_body_entered(body: Node) -> void:
	var goalkeeper: Goalkeeper = body as Goalkeeper
	if goalkeeper and goalkeeper.will_catch(self):
		goalkeeper.catch_ball(self)
		return
	hit.emit(body, last_velocity.distance_to(linear_velocity))
	if goalkeeper:
		release()
