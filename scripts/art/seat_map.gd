class_name SeatMap
extends Resource
## Where every seat of the stadium is. The file is written by art_source/scripts/build_stadium.py.

@export var places: PackedVector3Array = []
## How far each seat is turned, in radians. At 0 it looks along +Z.
@export var turns: PackedFloat32Array = []
## 1 for a seat of the red fans and 0 for one of the blue fans.
@export var is_red: PackedInt32Array = []


func get_seat_transform(index: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turns[index]), places[index])
