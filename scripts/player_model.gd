class_name PlayerModel
extends Node3D
## The simple body, head and ground ring shared by players and goalkeepers.

@export var team_color: Color = Color.RED

@onready var figure: Node3D = $Figure


func _ready() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = team_color
	($Figure/Body as MeshInstance3D).material_override = material
	($Ring as MeshInstance3D).material_override = material


## Tilts the body and the head backward by this angle in radians. The feet stay in place.
func set_lean(angle: float) -> void:
	figure.rotation.x = angle
