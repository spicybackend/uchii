class_name PaperPage
extends Layer
## A page to read: some text, which a finger or the D-pad moves, and beside it
## what to do next with a code to scan.

const EDGE := 36.0
const TOP := 96.0
const BELOW := 78.0
const ASIDE := 372.0
const PAD := 26.0
const STEP := 96.0
## So many lines are one label. A licence can have thousands: what is out of
## sight is not drawn then, and the rest follows after the page is there.
const PIECE := 30

var _title: String
var _text: String
## `steps`: what to do, as text. `link`: for the code. `below`: what it leads to.
var _side: Dictionary
var _list := DragList.new()
var _pieces: Array[Label] = []
## The lines that are not there yet, and how far down the others go.
var _rest: PackedStringArray = []
var _tall := 0.0


## Without `side` the text has the whole page.
func _init(title: String, text: String, side := {}) -> void:
	super()
	covers = true
	_title = title
	_text = text
	_side = side
	add_child(_list)
	resized.connect(refresh)
	set_process(false)


func _ready() -> void:
	refresh()


func hints() -> Array:
	return [["back", "Back"]]


func press(action: String) -> void:
	match action:
		"back", "menu": closed.emit()
		"page_left": _list.scroll_to(_list.scroll - _list.size.y * 0.8)
		"page_right": _list.scroll_to(_list.scroll + _list.size.y * 0.8)


func move(way: Vector2i) -> void:
	_list.scroll_to(_list.scroll + way.y * STEP)


func refresh() -> void:
	if size.x <= 0 or not is_inside_tree():
		return
	for n in get_children():
		if n != _list:
			remove_child(n)
			n.queue_free()
	var name_ := Look.label(_title, 30, 900)
	name_.position = Vector2(54, 36)
	name_.size.x = size.x - 54 - EDGE
	name_.clip_text = true
	name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(name_)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", Look.box(Look.c.panel, 40, 24))
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.position = Vector2(EDGE, TOP)
	card.size = Vector2(size.x - EDGE * 2 - (ASIDE + 24 if not _side.is_empty() else 0.0), size.y - TOP - BELOW)
	add_child(card)
	move_child(card, 0)
	_list.position = card.position + Vector2(PAD, PAD)
	_list.size = card.size - Vector2(PAD, PAD) * 2
	_list.recolour()
	for l in _pieces:
		l.queue_free()
	_pieces.clear()
	_rest = _text.split("\n")
	_tall = 0.0
	while not _rest.is_empty() and _tall < _list.scroll + _list.size.y * 2:
		_add_piece()
	_list.set_tall(_tall)
	set_process(not _rest.is_empty())
	if not _side.is_empty():
		_draw_side(card.position.x + card.size.x + 24, card.size.y)


func _process(_delta: float) -> void:
	_add_piece()
	_list.set_tall(_tall)
	set_process(not _rest.is_empty())


func _add_piece() -> void:
	var l := Look.label("\n".join(_rest.slice(0, PIECE)), 19, 700)
	_rest = _rest.slice(PIECE)
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size = Vector2(_list.size.x, 0)
	_list.strip.add_child(l)
	if not _pieces.is_empty():
		_tall += l.get_theme_constant("line_spacing")
	l.position.y = _tall
	_pieces.append(l)
	_tall += l.get_minimum_size().y


func _draw_side(left: float, tall: float) -> void:
	var column := VBoxContainer.new()
	column.position = Vector2(left, TOP)
	column.size = Vector2(ASIDE, tall)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(column)
	if _side.get("steps", "") != "":
		column.add_child(_words(_side.steps, 17, Look.c.text))
	column.add_child(AccountsLayer.CodePicture.new(QrCode.make(_side.link)))
	var below := _words(_side.below, 16, Look.c.muted)
	below.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(below)


func _words(text: String, points: int, ink: Color) -> Label:
	var l := Look.label(text, points, 700, ink)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = ASIDE
	return l
