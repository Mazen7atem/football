class_name StadiumSeats
extends Node3D
## Draws all the seats of the stadium. Every stand is one MultiMesh, so the seats of a stand behind
## the camera cost nothing.

@export var seat_map: SeatMap
@export var seat_model: PackedScene
@export var red_color: Color = Color(0.86, 0.19, 0.18)
@export var blue_color: Color = Color(0.16, 0.4, 0.92)


func _ready() -> void:
	var seat: Node = seat_model.instantiate()
	var mesh: Mesh = (seat.get_child(0) as MeshInstance3D).mesh
	seat.free()
	# The seats of one stand all look in the same direction.
	var stands: Dictionary[float, PackedInt32Array] = {}
	for index: int in seat_map.places.size():
		var turn: float = seat_map.turns[index]
		if turn not in stands:
			stands[turn] = PackedInt32Array()
		stands[turn].append(index)
	for turn: float in stands:
		_add_stand(mesh, stands[turn])


func _add_stand(mesh: Mesh, seats: PackedInt32Array) -> void:
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = seats.size()
	for i: int in seats.size():
		multimesh.set_instance_transform(i, seat_map.get_seat_transform(seats[i]))
		multimesh.set_instance_color(i, red_color if seat_map.is_red[seats[i]] else blue_color)
	var stand: MultiMeshInstance3D = MultiMeshInstance3D.new()
	stand.multimesh = multimesh
	stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stand)
