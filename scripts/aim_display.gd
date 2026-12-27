class_name AimDisplay
extends Node3D
## Draws the aim of the controlled player flat on the grass: a circle at the aim point, an arrow
## from the ball, and a ring around the teammate who would get a pass.

## Space between the middle of the ball and the start of the arrow.
const BALL_GAP: float = 0.35

## Length of the arrow in metres when no shot is charging.
@export var arrow_length: float = 2.5
## Length of the arrow at full charge.
@export var charged_arrow_length: float = 6.0
## Colour of the arrow, from no charge to full charge.
@export var charge_colors: Gradient

@export_group("Scene nodes")
@export var human_controller: HumanController
@export var match_manager: MatchManager

@onready var target_circle: Node3D = $TargetCircle
@onready var pass_ring: Node3D = $PassRing
@onready var arrow: Node3D = $Arrow
@onready var shaft: MeshInstance3D = $Arrow/Shaft
@onready var head: MeshInstance3D = $Arrow/Head
@onready var head_length: float = (head.mesh as PrismMesh).size.y
@onready var arrow_material: StandardMaterial3D = (shaft.mesh as PlaneMesh).material


func _process(_delta: float) -> void:
	# The match is paused on the results screen, and not playing after a goal.
	visible = match_manager.is_playing and not get_tree().paused
	if not visible:
		return
	var player: Player = human_controller.player
	_place(target_circle, human_controller.aim_point)
	arrow.visible = player.has_ball()
	pass_ring.visible = player.has_ball()
	if player.has_ball():
		_place(pass_ring, _get_drawn_position(human_controller.get_receiver()))
		_place(arrow, _get_drawn_position(human_controller.ball))
		var direction: Vector3 = human_controller.aim_direction
		arrow.rotation.y = atan2(-direction.x, -direction.z)
		_draw_charge(player.charge if human_controller.is_charging_with_mouse() else 0.0)


## Moves a node over the grass without changing its height.
func _place(node: Node3D, point: Vector3) -> void:
	node.position = Vector3(point.x, node.position.y, point.z)


## Bodies are drawn between two physics frames, so this is not exactly their global_position.
func _get_drawn_position(body: Node3D) -> Vector3:
	return body.get_global_transform_interpolated().origin


func _draw_charge(charge: float) -> void:
	var length: float = lerpf(arrow_length, charged_arrow_length, charge)
	var shaft_length: float = maxf(length - head_length, 0.1)
	shaft.scale.z = shaft_length
	shaft.position.z = -BALL_GAP - shaft_length / 2.0
	head.position.z = -BALL_GAP - shaft_length - head_length / 2.0
	arrow_material.albedo_color = charge_colors.sample(charge)
