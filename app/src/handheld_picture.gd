class_name HandheldPicture
extends Control
## Draws a handheld from Handheld, with a line from each of its four buttons to
## the card that says what it does.

## How far from its card a line turns.
const TURN := 14.0
## How round its corners are.
const BEND := 7.0
## A line leaves a card at least this far from its corners.
const CORNER := 18.0

var shape: Dictionary
## The button that is pressed, or "".
var lit := ""
## Where the card of each button is, seen from this picture.
var cards := {}


func _init(what: Dictionary) -> void:
	shape = what
	custom_minimum_size = Handheld.SIZE
	size = Handheld.SIZE
	mouse_filter = MOUSE_FILTER_IGNORE


## From the card to the button. It goes straight if the card is at that height.
static func line(way: Array, card: Rect2) -> PackedVector2Array:
	var first: Vector2 = way[0]
	var from_left := card.position.x < first.x
	var edge := card.end.x if from_left else card.position.x
	var out := PackedVector2Array()
	if first.y >= card.position.y + CORNER and first.y <= card.end.y - CORNER:
		out.append(Vector2(edge, first.y))
	else:
		var turn := edge + (TURN if from_left else -TURN)
		out.append_array([Vector2(edge, card.get_center().y), Vector2(turn, card.get_center().y), Vector2(turn, first.y)])
	out.append_array(way)
	return out


func _draw() -> void:
	for part: Array in shape.body:
		_box(part[0], part[1], Look.c.well, Look.c.muted, 3)
	draw_style_box(Look.box(Look.c.bg, 8), shape.screen)
	for one: Array in shape.round:
		var r := Vector2(one[1], one[1])
		_box(Rect2(one[0] - r, r * 2), [one[1], one[1], one[1], one[1]], Look.c.bg, Look.c.muted, 2)
	_cross(shape.cross)
	for one: Rect2 in shape.soft:
		# Small buttons are round at the ends, a touchpad only at its corners.
		var r := one.size.y / 2 if one.size.x > one.size.y * 1.4 else minf(one.size.x / 4, 10)
		_box(one, [r, r, r, r], Look.c.bg, Look.c.muted, 2)
	# The one that is lit comes last, over the others.
	var ids: Array = shape.keys.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return b == lit and a != lit)
	for id: String in ids:
		_line(id)
	for id: String in ids:
		var at: Rect2 = shape.keys[id]
		var r := minf(at.size.x, at.size.y) / 2
		var b := _style([r, r, r, r], Look.c.accent if id == lit else Look.c.panel, Look.c.line, 3)
		if id == lit:
			b.shadow_color = Color(Look.c.line, 0.45)
			b.shadow_size = 9
		draw_style_box(b, at)


func _line(id: String) -> void:
	if not cards.has(id):
		return
	draw_polyline(_rounded(line(shape.ways[id], cards[id])), Look.c.line if id == lit else Look.c.muted, 5.0 if id == lit else 3.0, true)


## The same line with its corners cut round.
static func _rounded(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([points[0]])
	for i in range(1, points.size() - 1):
		var here := points[i]
		var a := here.move_toward(points[i - 1], minf(BEND, here.distance_to(points[i - 1]) / 2))
		var b := here.move_toward(points[i + 1], minf(BEND, here.distance_to(points[i + 1]) / 2))
		for step in 7:
			out.append(a.bezier_interpolate(here, here, b, step / 6.0))
	out.append(points[-1])
	return out


func _style(radii: Array, fill: Color, edge: Color, wide: int) -> StyleBoxFlat:
	var b := Look.box(fill, 0)
	b.corner_radius_top_left = int(radii[0])
	b.corner_radius_top_right = int(radii[1])
	b.corner_radius_bottom_right = int(radii[2])
	b.corner_radius_bottom_left = int(radii[3])
	b.border_color = edge
	b.set_border_width_all(wide)
	return b


func _box(at: Rect2, radii: Array, fill: Color, edge: Color, wide: int) -> void:
	draw_style_box(_style(radii, fill, edge, wide), at)


## Two bars over each other, the edge first, so that no line is left inside.
func _cross(at: Rect2) -> void:
	var third := at.size / 3
	var bars := [Rect2(at.position.x + third.x, at.position.y, third.x, at.size.y), Rect2(at.position.x, at.position.y + third.y, at.size.x, third.y)]
	for bar: Rect2 in bars:
		draw_style_box(Look.box(Look.c.muted, 5), bar)
	for bar: Rect2 in bars:
		draw_style_box(Look.box(Look.c.bg, 3), bar.grow(-2))
