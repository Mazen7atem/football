class_name CharacterArt
extends Node3D
## The cartoon model of a player. PlayerArt and KeeperArt choose the animations.
## It only reads what the player does and never changes it.

const HAIR_MESHES: Dictionary[PlayerLook.Hair, String] = {
	PlayerLook.Hair.SHORT: "HairShort",
	PlayerLook.Hair.CURLY: "HairCurly",
	PlayerLook.Hair.BUN: "HairBun",
	PlayerLook.Hair.MOHAWK: "HairMohawk",
	PlayerLook.Hair.LONG: "HairLong",
}

@export var settings: ArtSettings = preload("res://resources/art_settings.tres")
## The nodes that the new art replaces.
@export var old_visuals: Array[Node3D] = []

var is_celebrating: bool = false
## The parts of this player that are drawn.
var meshes: Array[MeshInstance3D] = []

@onready var skeleton: Skeleton3D = $Model/PlayerRig/Skeleton3D
@onready var animation_player: AnimationPlayer = $Model/AnimationPlayer
@onready var ring: MeshInstance3D = $Ring/TeamRing


func _ready() -> void:
	for old_visual: Node3D in old_visuals:
		old_visual.visible = not settings.use_new_art
	if not settings.use_new_art:
		set_process(false)
		queue_free()


## Gives the player his kit, his hair and his number. MatchArt calls this once.
func dress(kit: TeamKit, look: PlayerLook, is_keeper: bool) -> void:
	var wanted: Array[String] = ["Body"]
	if look.hair != PlayerLook.Hair.NONE:
		wanted.append(HAIR_MESHES[look.hair])
	if look.headband:
		wanted.append("Headband")
	if is_keeper:
		wanted.append("Gloves")
	for child: Node in skeleton.get_children():
		var mesh: MeshInstance3D = child as MeshInstance3D
		if mesh == null:
			continue
		if mesh.name not in wanted:
			mesh.queue_free()
			continue
		meshes.append(mesh)
	var shirt: Color = kit.keeper_shirt if is_keeper else kit.shirt
	var trim: Color = kit.keeper_trim if is_keeper else kit.trim
	_set_parameter(&"skin_color", look.skin_color)
	_set_parameter(&"hair_color", look.hair_color)
	_set_parameter(&"shirt_color", shirt)
	_set_parameter(&"shorts_color", kit.keeper_shorts if is_keeper else kit.shorts)
	_set_parameter(&"socks_color", kit.keeper_socks if is_keeper else kit.socks)
	_set_parameter(&"arm_color", shirt if is_keeper else look.skin_color)
	_set_parameter(&"trim_color", trim)
	_set_parameter(&"number_color", trim)
	_set_parameter(&"shirt_number", look.number)
	ring.set_instance_shader_parameter(&"ring_color", kit.ring)


## Jumps with his arms in the air until stop_celebrating() is called.
func celebrate() -> void:
	is_celebrating = true
	_set_parameter(&"cheering", 1.0)


func stop_celebrating() -> void:
	is_celebrating = false
	_set_parameter(&"cheering", 0.0)


## Changes to another animation within blend seconds. One that already plays goes on.
func _play(animation: StringName, blend: float, speed: float = 1.0) -> void:
	if animation_player.assigned_animation != animation:
		animation_player.play(animation, blend)
	animation_player.speed_scale = speed


func _set_parameter(parameter: StringName, value: Variant) -> void:
	for mesh: MeshInstance3D in meshes:
		mesh.set_instance_shader_parameter(parameter, value)
