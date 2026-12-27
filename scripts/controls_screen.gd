class_name ControlsScreen
extends MenuScreen
## Shows how the game is controlled. The keys and mouse buttons come from the Input Map in the
## Project Settings, so a change there appears here by itself.

## The rows of the table. Each row has one or more ways to do the same thing, and the actions of
## one way belong together. The game reads the aim from the mouse itself, so it has no action.
const ROWS: Dictionary[String, Array] = {
	"Move": [[&"move_up", &"move_left", &"move_down", &"move_right"]],
	"Aim": [],
	"Shoot (hold, then release)": [[&"aim_shoot"], [&"shoot"]],
	"Pass, or switch player": [[&"switch_player"]],
	"Tackle": [[&"tackle"]],
	"Mute": [[&"mute"]],
	"Pause": [[&"pause"]],
}

@onready var table: GridContainer = %Table


func open(wait_time: float = 0.0) -> void:
	_fill_table()
	super(wait_time)


func _fill_table() -> void:
	for child: Node in table.get_children():
		child.free()
	for title: String in ROWS:
		_add_label(table, title)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 8)
		table.add_child(row)
		var key_groups: Array[PackedStringArray] = []
		for actions: Array in ROWS[title]:
			key_groups.append_array(_get_key_groups(actions))
		if key_groups.is_empty():
			key_groups.append(PackedStringArray(["Mouse"]))
		for keys: PackedStringArray in key_groups:
			if row.get_child_count() > 0:
				_add_label(row, "or")
			for key: String in keys:
				_add_label(row, key, &"KeyLabel")


## The first keys of all actions are one group, like W A S D. So are the second ones, and so on.
func _get_key_groups(actions: Array) -> Array[PackedStringArray]:
	var key_groups: Array[PackedStringArray] = []
	for action: StringName in actions:
		var events: Array[InputEvent] = InputMap.action_get_events(action)
		for i: int in events.size():
			if i == key_groups.size():
				key_groups.append(PackedStringArray())
			key_groups[i].append(_get_key_name(events[i]))
	return key_groups


## Most keys in the Input Map are places on the keyboard. This is the letter that the keyboard of
## the person who plays has in that place.
func _get_key_name(event: InputEvent) -> String:
	var key: InputEventKey = event as InputEventKey
	if key == null or key.physical_keycode == KEY_NONE:
		return event.as_text()
	var place: Key = key.get_physical_keycode_with_modifiers()
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(place))


func _add_label(parent: Container, text: String, type_variation: StringName = &"") -> void:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = type_variation
	parent.add_child(label)
