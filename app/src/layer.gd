class_name Layer
extends Control
## Something that opens over the home screen and takes the controller: a menu,
## the search, the quick settings.

signal closed
signal ticked

## Covers the whole screen: the home screen behind it is hidden.
var covers := false


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func move(_way: Vector2i) -> void:
	pass


func press(action: String) -> void:
	if action == "back":
		closed.emit()


## Text from a keyboard. True when the layer has use for it.
func typed(_text: String) -> bool:
	return false


## `[action, what it does]` for the footer.
func hints() -> Array:
	return [["back", "Close"], ["accept", "Choose"]]


## Draws itself again, after the theme or a value changed.
func refresh() -> void:
	pass


static func clicked(e: InputEvent) -> bool:
	return e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed


func _dim(strength: float) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.05, 0.08, strength)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if clicked(e):
			closed.emit())
	add_child(dim)


func _empty() -> void:
	for n in get_children():
		remove_child(n)
		n.queue_free()
