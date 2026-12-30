class_name HintButton
extends HBoxContainer
## The button, or the key, that does something in Uchii. It draws itself again
## when the player goes on with something else, so that the page it is on can
## stay as it is.

## Everything that names a button is in here and has `show_button`.
const GROUP := "hints"

var _action: String
var _fill: Color
var _ink: Color


func _init(action: String, fill: Color = Look.c.text, ink: Color = Look.c.bg) -> void:
	_action = action
	_fill = fill
	_ink = ink
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE
	add_to_group(GROUP)
	show_button()


func show_button() -> void:
	for n in get_children():
		remove_child(n)
		n.queue_free()
	add_child(Look.glyph(Pad.glyph(_action), _fill, _ink))
