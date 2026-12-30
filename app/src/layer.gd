class_name Layer
extends Control
## Something that opens over the home screen and takes the controller: a menu,
## the search, the quick settings.

signal closed
signal ticked

## How wide a panel at the side is.
const SIDE := 480.0

## Covers the whole screen: the home screen behind it is hidden.
var covers := false
## Shows what it does on the home screen, so nothing else is in between.
var shows_home := false
## Has room for the status pill in its corner. Up from its top leads there.
var has_pill := false


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func move(_way: Vector2i) -> void:
	pass


func press(action: String) -> void:
	if action == "back":
		closed.emit()


## Buttons that are this layer's alone: nothing else opens with them.
func keeps(_action: String) -> bool:
	return false


## Text from a keyboard. True when the layer has use for it.
func typed(_text: String) -> bool:
	return false


## `[action, what it does]` for the footer.
func hints() -> Array:
	return [["back", "Close"], ["accept", "Choose"]]


## Draws itself again, after the theme or a value changed.
func refresh() -> void:
	pass


# ---- only with the status pill


func is_at_top() -> bool:
	return false


## The player is on the pill, so nothing here has the ring.
func rest(_on: bool) -> void:
	pass


## Leaves `wide` free for the pill.
func leave_room(_wide: float) -> void:
	pass


static func clicked(e: InputEvent) -> bool:
	return e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed


## Calls `done` when `on` is tapped, but not when a finger scrolls the list it
## is in.
static func on_tap(on: Control, done: Callable) -> void:
	on.mouse_filter = MOUSE_FILTER_PASS
	var from := [Vector2.INF]
	on.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				from[0] = e.global_position
			elif e.global_position.distance_to(from[0]) < 14.0:
				done.call())


func _dim(strength: float) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.05, 0.08, strength)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if clicked(e):
			closed.emit())
	add_child(dim)


## The panel at the right side, and the list in it.
func _side_card(wide := SIDE) -> VBoxContainer:
	var card := PanelContainer.new()
	var b := Look.box(Look.c.panel, 40, 24)
	b.set_content_margin_all(26)
	card.add_theme_stylebox_override("panel", b)
	card.set_anchors_preset(PRESET_RIGHT_WIDE)
	card.offset_left = -wide - 24
	card.offset_right = -24
	card.offset_top = 24
	card.offset_bottom = -84
	add_child(card)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	card.add_child(list)
	return list


func _empty() -> void:
	for n in get_children():
		remove_child(n)
		n.queue_free()
