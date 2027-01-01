class_name SetupButtons
extends SetupTiles
## The buttons at the bottom of a setup page, the last one at the right.

const TALL := 68.0
const RING := 7.0

var _edge: Vector2
var _on_left := false


## `all`: `{ id, text, icon, main }`. `edge`: where the row ends, or begins when
## it stands on the left.
func _init(id_: String, all: Array, edge: Vector2, on_left := false) -> void:
	super(id_)
	_edge = edge
	_on_left = on_left
	for b: Dictionary in all:
		add(b.id, _face(b))


## Only here it is known how wide the words are.
func _ready() -> void:
	var x := 0.0
	for f in faces:
		f.size = Vector2(f.get_combined_minimum_size().x, TALL)
		f.position.x = x
		x += f.size.x + 8
	size = Vector2(maxf(0, x - 8), TALL)
	# The ring stands out a little, so that the button itself is on the edge.
	position = _edge - Vector2(RING, 0) if _on_left else _edge + Vector2(RING - size.x, 0)


static func _face(b: Dictionary) -> PanelContainer:
	var main: bool = b.get("main", false)
	var ink: Color = Look.on_accent if main else Look.c.text
	var words: Array = [Look.label(b.text, 20, 900, ink)]
	if b.get("icon", "") != "":
		words.push_front(Look.icon(b.icon, 24, ink))
	var inner := Look.pill(words, TALL - RING * 2, Look.c.accent if main else Look.c.well, 28, 28, 12)
	inner.mouse_filter = MOUSE_FILTER_IGNORE
	var p := PanelContainer.new()
	p.add_child(inner)
	p.add_theme_stylebox_override("panel", _ring(false))
	return p


static func _ring(on: bool) -> StyleBoxFlat:
	var b := Look.box(Color(Look.c.bg, 0.0), TALL / 2)
	b.draw_center = false
	b.set_content_margin_all(RING)
	if on:
		b.border_color = Look.c.line
		b.set_border_width_all(4)
	return b


func mark() -> void:
	for i in faces.size():
		faces[i].add_theme_stylebox_override("panel", _ring(is_here and i == at))


func does() -> String:
	return "Choose"
