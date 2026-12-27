class_name MatchArt
extends Node
## Connects the new art to the match. It only reads the state of the game and never changes it.

@export var settings: ArtSettings = preload("res://resources/art_settings.tres")

@export_group("Scene nodes")
@export var match_manager: MatchManager

var scoreboards: Array[Scoreboard] = []


func _ready() -> void:
	if not settings.use_new_art:
		queue_free()
		return
	for node: Node in get_tree().get_nodes_in_group(&"scoreboards"):
		scoreboards.append(node as Scoreboard)


func _process(_delta: float) -> void:
	for scoreboard: Scoreboard in scoreboards:
		scoreboard.show_score(match_manager.red_score, match_manager.blue_score)
		scoreboard.show_clock(match_manager.ui.clock_label.text)
