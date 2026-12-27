class_name ArtSettings
extends Resource
## Chooses how the game looks. Open resources/art_settings.tres in the Inspector to change it.
## Nothing here changes how the game plays.

## Off brings back the old look: simple shapes, a plain green pitch and no stadium.
@export var use_new_art: bool = true
## On plays every match in the evening under the floodlights. It needs the new art.
@export var night: bool = false
