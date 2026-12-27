class_name PitchArt
extends ArtSwitch
## The striped grass and the lines. They were made in Blender for one pitch size. With any other
## size the simple old pitch is shown, because its lines always fit.

## The size of the pitch that the model was made for.
@export var model_size: Vector2 = Vector2(84.0, 50.0)
@export var pitch: Pitch


func _ready() -> void:
	super()
	var size: Vector2 = Vector2(pitch.length, pitch.width)
	if settings.use_new_art and not size.is_equal_approx(model_size):
		push_warning("The new pitch is made for %s metres, so the old one is shown." % model_size)
		hide()
		for old_visual: Node3D in old_visuals:
			old_visual.show()
