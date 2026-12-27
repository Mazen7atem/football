class_name Crowd
extends Node3D
## The people in the stands. Every stand is one MultiMesh, and a shader moves the people.
## MatchArt tells the crowd when a team has scored.

@export var seat_map: SeatMap
@export var spectator_model: PackedScene
## The part of the seats that is taken.
@export_range(0.0, 1.0) var fill: float = 0.5
@export_group("Shirts")
@export var red_color: Color = Color(0.86, 0.19, 0.18)
@export var blue_color: Color = Color(0.16, 0.4, 0.92)
## The part of the people who do not wear the colour of their team.
@export_range(0.0, 1.0) var other_shirts: float = 0.22
@export var other_colors: Array[Color] = [
	Color(0.94, 0.94, 0.95),
	Color(0.15, 0.15, 0.18),
	Color(0.98, 0.5, 0.15),
	Color(0.47, 0.27, 0.78),
	Color(0.15, 0.65, 0.4),
	Color(0.98, 0.78, 0.2),
]
@export_group("Celebration")
## Seconds until everybody jumps, and until everybody sits again.
@export var change_time: float = 0.6

var material: ShaderMaterial = null
var red_target: float = 0.0
var blue_target: float = 0.0
var red_cheer: float = 0.0
var blue_cheer: float = 0.0


func _ready() -> void:
	set_process(false)
	var spectator: Node = spectator_model.instantiate()
	var mesh: Mesh = (spectator.get_child(0) as MeshInstance3D).mesh
	spectator.free()
	material = mesh.surface_get_material(0).duplicate()
	# This generator is separate from the one of the game, and everybody sits at the same place in
	# every match.
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 12
	var stands: Dictionary[float, PackedInt32Array] = {}
	for index: int in seat_map.places.size():
		if random.randf() > fill:
			continue
		var turn: float = seat_map.turns[index]
		if turn not in stands:
			stands[turn] = PackedInt32Array()
		stands[turn].append(index)
	for turn: float in stands:
		_add_stand(mesh, stands[turn], random)


func _process(delta: float) -> void:
	red_cheer = move_toward(red_cheer, red_target, delta / change_time)
	blue_cheer = move_toward(blue_cheer, blue_target, delta / change_time)
	material.set_shader_parameter(&"red_cheer", red_cheer)
	material.set_shader_parameter(&"blue_cheer", blue_cheer)
	if red_cheer == red_target and blue_cheer == blue_target:
		set_process(false)


## The fans of one team jump until calm_down() is called.
func celebrate(is_red: bool) -> void:
	red_target = 1.0 if is_red else 0.0
	blue_target = 0.0 if is_red else 1.0
	set_process(true)


func calm_down() -> void:
	red_target = 0.0
	blue_target = 0.0
	set_process(true)


func _add_stand(mesh: Mesh, seats: PackedInt32Array, random: RandomNumberGenerator) -> void:
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = seats.size()
	for i: int in seats.size():
		var is_red: bool = seat_map.is_red[seats[i]] == 1
		var shirt: Color = red_color if is_red else blue_color
		if random.randf() < other_shirts:
			shirt = other_colors[random.randi_range(0, other_colors.size() - 1)]
		var size: float = random.randf_range(0.92, 1.08)
		var place: Transform3D = seat_map.get_seat_transform(seats[i])
		multimesh.set_instance_transform(i, place.scaled_local(Vector3(1.0, size, 1.0)))
		# A shader gets the plain numbers of an instance colour, so it has to be linear already.
		multimesh.set_instance_color(i, shirt.srgb_to_linear())
		multimesh.set_instance_custom_data(
			i, Color(random.randf(), random.randf(), random.randf(), 1.0 if is_red else 0.0)
		)
	var stand: MultiMeshInstance3D = MultiMeshInstance3D.new()
	stand.multimesh = multimesh
	stand.material_override = material
	stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Room for the raised arms and the jumps, which the size of the mesh does not include.
	stand.extra_cull_margin = 1.0
	add_child(stand)
