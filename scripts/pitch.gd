@tool
class_name Pitch
extends Node3D
## The ground, lines, walls and goals. Everything is placed from the length and the width,
## so these two numbers resize the whole pitch. The goals keep their own size.

const LINE_WIDTH: float = 0.12
const LINE_HEIGHT: float = 0.02
const WALL_HEIGHT: float = 8.0
const WALL_THICKNESS: float = 1.0
## Grass between the touchline and the side wall.
const SIDE_MARGIN: float = 0.5
const GOAL_WIDTH: float = 6.0
const GOAL_HEIGHT: float = 2.5
const GOAL_DEPTH: float = 2.0
## Extra ground around the pitch, so the camera never sees its edge.
const GROUND_MARGIN: float = 40.0

@export var length: float = 84.0:
	set(value):
		length = value
		_update_layout()
@export var width: float = 50.0:
	set(value):
		width = value
		_update_layout()

@export_group("Markings")
@export var penalty_area_depth: float = 12.0:
	set(value):
		penalty_area_depth = value
		_update_layout()
@export var penalty_area_width: float = 28.0:
	set(value):
		penalty_area_width = value
		_update_layout()
@export var centre_circle_radius: float = 6.0:
	set(value):
		centre_circle_radius = value
		_update_layout()

@onready var left_goal: Goal = $LeftGoal
@onready var right_goal: Goal = $RightGoal


func _ready() -> void:
	_update_layout()


## False when the ball has escaped over or through a wall.
func is_in_arena(point: Vector3) -> bool:
	return (
		absf(point.x) <= length / 2.0 + GOAL_DEPTH + 1.0
		and absf(point.y) <= WALL_HEIGHT + 1.0
		and absf(point.z) <= width / 2.0 + SIDE_MARGIN + 1.0
	)


## Moves a point onto the pitch, at least margin metres from the lines.
func clamp_to_pitch(point: Vector3, margin: float) -> Vector3:
	var limit_x: float = length / 2.0 - margin
	var limit_z: float = width / 2.0 - margin
	return Vector3(
		clampf(point.x, -limit_x, limit_x), point.y, clampf(point.z, -limit_z, limit_z)
	)


func _update_layout() -> void:
	if not is_node_ready():
		return
	var half_length: float = length / 2.0
	left_goal.position.x = -half_length
	right_goal.position.x = half_length
	_place_ground()
	_place_lines(half_length, width / 2.0)
	_place_walls(half_length, width / 2.0 + SIDE_MARGIN)


func _place_ground() -> void:
	var size: Vector2 = Vector2(length, width) + Vector2.ONE * GROUND_MARGIN * 2.0
	_place_box("Ground/CollisionShape3D", Vector3.DOWN, Vector3(size.x, 2.0, size.y))
	(($Ground/Mesh as MeshInstance3D).mesh as PlaneMesh).size = size


func _place_lines(half_length: float, half_width: float) -> void:
	_place_line("TouchlineFar", 0.0, -half_width, length, 0.0)
	_place_line("TouchlineNear", 0.0, half_width, length, 0.0)
	_place_line("HalfwayLine", 0.0, 0.0, 0.0, width)
	var half_area: float = penalty_area_width / 2.0
	for side: String in ["Left", "Right"]:
		var direction: float = 1.0 if side == "Right" else -1.0
		var front_x: float = direction * (half_length - penalty_area_depth)
		var middle_x: float = direction * (half_length - penalty_area_depth / 2.0)
		_place_line("GoalLine" + side, direction * half_length, 0.0, 0.0, width)
		_place_line("PenaltyFront" + side, front_x, 0.0, 0.0, penalty_area_width)
		_place_line("PenaltyFar" + side, middle_x, -half_area, penalty_area_depth, 0.0)
		_place_line("PenaltyNear" + side, middle_x, half_area, penalty_area_depth, 0.0)
	var circle: TorusMesh = ($Lines/CentreCircle as MeshInstance3D).mesh
	circle.inner_radius = centre_circle_radius - LINE_WIDTH / 2.0
	circle.outer_radius = centre_circle_radius + LINE_WIDTH / 2.0


## The end walls leave a hole for each goal. The barriers close it for players only.
func _place_walls(half_length: float, inner_z: float) -> void:
	var middle_y: float = WALL_HEIGHT / 2.0
	var side_z: float = inner_z + WALL_THICKNESS / 2.0
	var side_size: Vector3 = Vector3(length + GOAL_DEPTH * 2.0, WALL_HEIGHT, WALL_THICKNESS)
	_place_box("Walls/SideFar", Vector3(0.0, middle_y, -side_z), side_size)
	_place_box("Walls/SideNear", Vector3(0.0, middle_y, side_z), side_size)

	var outer_z: float = inner_z + WALL_THICKNESS
	var end_width: float = outer_z - GOAL_WIDTH / 2.0
	var end_z: float = (outer_z + GOAL_WIDTH / 2.0) / 2.0
	var end_size: Vector3 = Vector3(WALL_THICKNESS, WALL_HEIGHT, end_width)
	var above_size: Vector3 = Vector3(WALL_THICKNESS, WALL_HEIGHT - GOAL_HEIGHT, GOAL_WIDTH)
	var above_y: float = (WALL_HEIGHT + GOAL_HEIGHT) / 2.0
	var barrier_size: Vector3 = Vector3(WALL_THICKNESS, WALL_HEIGHT, outer_z * 2.0)
	for side: String in ["Left", "Right"]:
		var x: float = half_length + WALL_THICKNESS / 2.0
		if side == "Left":
			x = -x
		_place_box("Walls/End%sFar" % side, Vector3(x, middle_y, -end_z), end_size)
		_place_box("Walls/End%sNear" % side, Vector3(x, middle_y, end_z), end_size)
		_place_box("Walls/AboveGoal" + side, Vector3(x, above_y, 0.0), above_size)
		_place_box("PlayerBarrier/" + side, Vector3(x, middle_y, 0.0), barrier_size)


func _place_line(line_name: String, x: float, z: float, size_x: float, size_z: float) -> void:
	var line: Node3D = get_node("Lines/" + line_name)
	line.position = Vector3(x, 0.0, z)
	line.scale = Vector3(size_x + LINE_WIDTH, LINE_HEIGHT, size_z + LINE_WIDTH)


func _place_box(path: String, centre: Vector3, size: Vector3) -> void:
	var collision_shape: CollisionShape3D = get_node(path)
	(collision_shape.shape as BoxShape3D).size = size
	collision_shape.position = centre
