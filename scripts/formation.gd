class_name Formation
extends Resource
## Where the outfield players of a team stand at kick-off. Both teams use the same spots,
## mirrored. Add or change spots in resources/formation.tres.

## The name of each player and his spot.
## X is the distance from the own goal line: 0 is the goal line, 1 is the halfway line.
## Y is the side: -1 is the left touchline, 0 is the middle, 1 is the right touchline.
@export var spots: Dictionary[String, Vector2] = {}
