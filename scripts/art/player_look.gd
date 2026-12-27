class_name PlayerLook
extends Resource
## How one player looks. All looks are invented and are not meant to look like a real person.

enum Hair { SHORT, CURLY, BUN, MOHAWK, LONG, NONE }

@export_range(1, 99) var number: int = 9
@export var hair: Hair = Hair.SHORT
@export var hair_color: Color = Color(0.13, 0.1, 0.09)
@export var skin_color: Color = Color(0.96, 0.78, 0.63)
@export var headband: bool = false
