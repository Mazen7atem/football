class_name TeamKit
extends Resource
## The colours of a team, and how each of its players looks.

@export_group("Outfield players")
@export var shirt: Color = Color(0.9, 0.2, 0.19)
@export var shorts: Color = Color(0.96, 0.96, 0.97)
@export var socks: Color = Color(0.75, 0.12, 0.12)
@export var trim: Color = Color(0.96, 0.96, 0.97)

@export_group("Goalkeeper")
@export var keeper_shirt: Color = Color(0.98, 0.76, 0.16)
@export var keeper_shorts: Color = Color(0.2, 0.21, 0.24)
@export var keeper_socks: Color = Color(0.98, 0.76, 0.16)
@export var keeper_trim: Color = Color(0.1, 0.1, 0.12)

@export_group("On the pitch")
## The ring on the grass around every player of the team.
@export var ring: Color = Color(1.0, 0.3, 0.27)

@export_group("Players")
## The key is "Goalkeeper" or the name of a spot in the formation.
@export var looks: Dictionary[String, PlayerLook] = {}
