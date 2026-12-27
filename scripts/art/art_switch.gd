class_name ArtSwitch
extends Node3D
## Shows either the new art, which is everything below this node, or the old simple shapes.
## The scenes keep the old shapes hidden, so the editor shows the new art.

@export var settings: ArtSettings = preload("res://resources/art_settings.tres")
## The nodes that the new art replaces.
@export var old_visuals: Array[Node3D] = []


func _ready() -> void:
	for old_visual: Node3D in old_visuals:
		old_visual.visible = not settings.use_new_art
	if not settings.use_new_art:
		queue_free()
