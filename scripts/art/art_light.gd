class_name ArtLight
extends Node3D
## The light and the sky of the new art, by day or at night. Without the new art the old light and
## the old plain background come back.

@export var settings: ArtSettings = preload("res://resources/art_settings.tres")
@export var day_environment: Environment
@export var night_environment: Environment
## Softens the edges of thin things like the lines and the nets. The menu does this itself.
@export var smooth_edges: bool = false

@export_group("Old light")
@export var world_environment: WorldEnvironment
@export var old_environment: Environment
@export var old_sun: DirectionalLight3D

var old_msaa: Viewport.MSAA = Viewport.MSAA_DISABLED

@onready var day: Node3D = $Day
@onready var night: Node3D = $Night


func _ready() -> void:
	old_sun.visible = not settings.use_new_art
	if not settings.use_new_art:
		world_environment.environment = old_environment
		queue_free()
		return
	world_environment.environment = night_environment if settings.night else day_environment
	day.visible = not settings.night
	night.visible = settings.night
	if smooth_edges:
		old_msaa = get_viewport().msaa_3d
		get_viewport().msaa_3d = Viewport.MSAA_4X


func _exit_tree() -> void:
	if smooth_edges and settings.use_new_art:
		get_viewport().msaa_3d = old_msaa
