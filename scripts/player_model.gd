class_name PlayerModel
extends Node3D
## The simple body, head and ground ring shared by players and goalkeepers.

@export var team_color: Color = Color.RED


func _ready() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = team_color
	($Body as MeshInstance3D).material_override = material
	($Ring as MeshInstance3D).material_override = material
