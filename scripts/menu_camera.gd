class_name MenuCamera
extends Node3D
## Turns slowly around the middle of the pitch and carries the camera of the main menu with it.

@export var degrees_per_second: float = 2.0

var old_msaa: Viewport.MSAA = Viewport.MSAA_DISABLED


## The far lines of the pitch are thinner than a pixel here, so they would flicker while the camera
## moves. Anti-aliasing stops that. The match looks fine without it and gets its old value back.
func _enter_tree() -> void:
	old_msaa = get_viewport().msaa_3d
	get_viewport().msaa_3d = Viewport.MSAA_4X


func _exit_tree() -> void:
	get_viewport().msaa_3d = old_msaa


func _physics_process(delta: float) -> void:
	rotate_y(deg_to_rad(degrees_per_second) * delta)
