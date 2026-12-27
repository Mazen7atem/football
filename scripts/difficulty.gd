class_name Difficulty
extends Resource
## How well the blue team plays. There is one file for each difficulty in resources/. The medium
## one has the values that the blue team had before there was a choice.

## The name on the match setup screen and on the results screen.
@export var display_name: String = ""

@export_group("Reactions")
## Seconds between decisions of the AI players. A higher value makes them react later.
@export var reaction_time: float = 0.25

@export_group("Shooting")
## Largest random error in the shot direction.
@export var aim_error_degrees: float = 10.0

@export_group("Tackles")
## An AI player may dash at the opponent with the ball when he is this close. A lower value
## means fewer tackles.
@export var dash_distance: float = 3.0
## Seconds an AI player needs to notice that he can dash. A higher value means fewer tackles.
@export var dash_reaction_time: float = 0.4
## How often an AI player dashes in the wrong direction, from 0 (never) to 1 (always).
@export_range(0.0, 1.0) var dash_miss_chance: float = 0.45

@export_group("Goalkeeper")
## How fast the goalkeeper walks from post to post, in metres per second.
@export var keeper_speed: float = 4.0
