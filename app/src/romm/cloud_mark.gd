class_name CloudMark
extends Panel
## In the corner of a cover: a cloud when its game is only on the player's
## server, and a ring while it is on its way here.

const NOT_COMING := -1.0

var _tall: float
var _value := NOT_COMING


func _init(tall: float) -> void:
	name = "Cloud"
	_tall = tall
	mouse_filter = MOUSE_FILTER_IGNORE
	# As large as the loader in the other corner.
	size = Vector2.ONE * clampf(tall * 0.2, 26.0, 40.0)
	add_theme_stylebox_override("panel", Look.box(Look.c.panel, size.x / 2))
	_draw_inside()


## Puts it in the bottom right corner of a picture.
func sit_in(picture: Rect2) -> void:
	position = picture.end - size - Vector2.ONE * roundf(_tall * 0.06)


## `value`: how far the game is, 0 to 1, or NOT_COMING.
func show_value(value: float) -> void:
	if (value < 0.0) != (_value < 0.0):
		_value = value
		_draw_inside()
	elif value != _value:
		_value = value
		get_child(0).value = value


func _draw_inside() -> void:
	for n in get_children():
		remove_child(n)
		n.queue_free()
	var part := 0.62 if _value < 0.0 else 0.66
	var inside: Control = Look.icon("cloud", size.x * part) if _value < 0.0 else ProgressRing.new(size.x * part, _value)
	inside.size = Vector2.ONE * size.x * part
	inside.position = Vector2.ONE * size.x * (1.0 - part) / 2
	add_child(inside)
