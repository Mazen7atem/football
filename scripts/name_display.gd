class_name NameDisplay
extends Node
## Chooses which names are shown above the players of both teams.

enum Mode { ALL_NAMES, CONTROLLED_AND_CARRIER }

## Show every name, or only the controlled player and whoever has the ball.
@export var mode: Mode = Mode.ALL_NAMES

@export_group("Scene nodes")
@export var ball: Ball
@export var red_team: Team
@export var blue_team: Team


func _process(_delta: float) -> void:
	for team: Team in [red_team, blue_team]:
		_update_label(team.goalkeeper.name_label, ball.keeper == team.goalkeeper)
		for player: Player in team.players:
			_update_label(player.name_label, player.has_ball())


func _update_label(label: NameLabel, has_ball: bool) -> void:
	label.visible = mode == Mode.ALL_NAMES or label.is_controlled or has_ball
