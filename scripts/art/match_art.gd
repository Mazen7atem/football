class_name MatchArt
extends Node
## Connects the new art to the match. It only reads the state of the game and never changes it.

@export var settings: ArtSettings = preload("res://resources/art_settings.tres")

@export var red_kit: TeamKit
@export var blue_kit: TeamKit

@export_group("Scene nodes")
@export var match_manager: MatchManager

var scoreboards: Array[Scoreboard] = []
var crowd: Crowd = null


func _ready() -> void:
	if not settings.use_new_art:
		queue_free()
		return
	for node: Node in get_tree().get_nodes_in_group(&"scoreboards"):
		scoreboards.append(node as Scoreboard)
	crowd = get_tree().get_first_node_in_group(&"crowds") as Crowd
	_dress_team(match_manager.red_team, red_kit)
	_dress_team(match_manager.blue_team, blue_kit)
	match_manager.goal_scored.connect(_on_goal_scored)
	match_manager.kicked_off.connect(_on_kicked_off)
	# The match stops here, and _process() with it. Without this the clock would stay at 89:59.
	match_manager.match_ended.connect(_update_scoreboards)


func _process(_delta: float) -> void:
	_update_scoreboards()


func _update_scoreboards() -> void:
	for scoreboard: Scoreboard in scoreboards:
		scoreboard.show_score(match_manager.red_score, match_manager.blue_score)
		scoreboard.show_clock(match_manager.ui.clock_label.text)


func _dress_team(team: Team, kit: TeamKit) -> void:
	for member: Node3D in _get_members(team):
		var look: PlayerLook = kit.looks.get(String(member.name), PlayerLook.new())
		_get_art(member).dress(kit, look, member is Goalkeeper)


## The goalkeeper and the outfield players.
func _get_members(team: Team) -> Array[Node3D]:
	var members: Array[Node3D] = [team.goalkeeper]
	members.append_array(team.players)
	return members


func _get_art(member: Node3D) -> CharacterArt:
	return member.get_node(^"Art") as CharacterArt


func _on_goal_scored(team: Team) -> void:
	for member: Node3D in _get_members(team):
		_get_art(member).celebrate()
	if crowd:
		crowd.celebrate(team == match_manager.red_team)


func _on_kicked_off() -> void:
	for team: Team in [match_manager.red_team, match_manager.blue_team]:
		for member: Node3D in _get_members(team):
			_get_art(member).stop_celebrating()
	if crowd:
		crowd.calm_down()
