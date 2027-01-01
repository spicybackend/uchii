class_name ProgressLine
extends Control
## A thin bar that fills from the left.

const TALL := 8.0

## 0 to 1.
var value := 0.0:
	set(to):
		value = clampf(to, 0.0, 1.0)
		queue_redraw()


func _init(at := 0.0) -> void:
	custom_minimum_size.y = TALL
	mouse_filter = MOUSE_FILTER_IGNORE
	value = at


func _draw() -> void:
	draw_style_box(Look.box(Look.c.well, TALL / 2), Rect2(Vector2.ZERO, size))
	if value > 0.0:
		# Never narrower than its round ends.
		draw_style_box(Look.box(Look.c.accent, TALL / 2), Rect2(0, 0, maxf(size.y, size.x * value), size.y))
