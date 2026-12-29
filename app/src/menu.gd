class_name UchiiMenu
extends Layer
## A list of choices in the middle of the screen.

signal picked(id: String)

var _title: String
var _fill: Callable
var _show_tiles: bool
var _items: Array = []
var _rows: Array[PanelContainer] = []
var _at := 0


## `fill` gives the rows, `[id, icon, text, value]` each, and is asked again
## after every change. `show_tiles` keeps the menu at the top and the rest
## bright, to see what a choice does.
func _init(title: String, fill: Callable, show_tiles := false) -> void:
	super()
	_title = title
	_fill = fill
	_show_tiles = show_tiles
	refresh()


func refresh() -> void:
	_empty()
	_rows.clear()
	_items = _fill.call()
	_at = clampi(_at, 0, _items.size() - 1)
	_dim(0.18 if _show_tiles else 0.6)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_TOP_WIDE if _show_tiles else PRESET_FULL_RECT)
	middle.offset_top = 16 if _show_tiles else 0
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	var card := PanelContainer.new()
	var b := Look.box(Look.c.panel, 40, 24)
	b.set_content_margin_all(28)
	card.add_theme_stylebox_override("panel", b)
	card.custom_minimum_size.x = 600
	middle.add_child(card)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	card.add_child(list)
	var head := Look.label(_title, 28, 900)
	head.custom_minimum_size.y = 52
	list.add_child(head)
	for i in _items.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(Look.icon(_items[i][1], 28))
		var text := Look.label(_items[i][2], 21)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(text)
		row.add_child(Look.label(_items[i][3], 19, 700, Look.c.muted))
		var p := PanelContainer.new()
		p.custom_minimum_size.y = 62
		p.add_child(row)
		p.gui_input.connect(func(e: InputEvent) -> void:
			if clicked(e):
				_at = i
				_mark()
				picked.emit(_items[i][0]))
		list.add_child(p)
		_rows.append(p)
	_mark()


func move(way: Vector2i) -> void:
	var to := clampi(_at + way.y, 0, _items.size() - 1)
	if to != _at:
		_at = to
		_mark()
		ticked.emit()


func press(action: String) -> void:
	match action:
		"accept": picked.emit(_items[_at][0])
		"back", "menu": closed.emit()


func _mark() -> void:
	for i in _rows.size():
		_rows[i].add_theme_stylebox_override("panel", Look.row_box(i == _at))
