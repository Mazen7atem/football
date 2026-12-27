class_name NameLabel
extends Label3D
## The name above a player or a goalkeeper. It always faces the camera. The controlled player's
## name is larger, has its own colour and moves up to make room for his marker.

@export_group("Controlled player")
@export var controlled_color: Color = Color(1.0, 0.9, 0.1)
@export var controlled_font_size: int = 42
## How far the name is moved up on the screen, in pixels of the label. It must clear the marker.
@export var controlled_offset: float = 84.0

var is_controlled: bool = false

@onready var normal_color: Color = modulate
@onready var normal_font_size: int = font_size
@onready var normal_offset: float = offset.y


func set_controlled(new_value: bool) -> void:
	is_controlled = new_value
	modulate = controlled_color if is_controlled else normal_color
	font_size = controlled_font_size if is_controlled else normal_font_size
	offset.y = controlled_offset if is_controlled else normal_offset
