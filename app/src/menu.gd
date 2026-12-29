class_name UchiiMenu
extends Layer
## A list of choices in the middle of the screen.

signal picked(id: String)

const ROW := 62
const GAP := 8
const TIGHT := 3

var _title: String
var _fill: Callable
var _show_tiles: bool
## Text, or a function that gives it when it can change.
var _note: Variant
var _items: Array = []
var _rows: Array[PanelContainer] = []
var _at := 0
var _scroll: ScrollContainer


## `fill` gives the rows, `[id, icon, text, value]` each, and is asked again
## after every change. A fifth item is a kind of controller, to draw some of its buttons.
## `show_tiles` keeps the menu at the top and the rest bright, to see what a
## choice does. `note` is a line below the title.
func _init(title: String, fill: Callable, show_tiles := false, note: Variant = "") -> void:
	super()
	_title = title
	_fill = fill
	_show_tiles = show_tiles
	_note = note
	refresh()
	resized.connect(_fit)


## A long list moves together a little, and scrolls if that is not enough.
func _fit() -> void:
	if is_inside_tree():
		var rows := _scroll.get_child(0) as Control
		var room := size.y - 84 - 16 - 56 - 60 - (40 if _words() != "" else 0)
		var gap := floori((room - _rows.size() * ROW) / maxf(_rows.size() - 1, 1))
		gap = mini(gap, GAP) if gap >= TIGHT else GAP
		if gap != rows.get_theme_constant("separation"):
			rows.add_theme_constant_override("separation", gap)
		_scroll.custom_minimum_size.y = minf(rows.get_combined_minimum_size().y, room)
		_show.call_deferred()


func _words() -> String:
	return _note.call() if _note is Callable else _note


func _show() -> void:
	if _at < _rows.size():
		_scroll.ensure_control_visible(_rows[_at])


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
	card.custom_minimum_size.x = 760 if _items.any(func(item: Array) -> bool: return item[2].length() + item[3].length() > 40) else 600
	middle.add_child(card)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	card.add_child(list)
	var head := Look.label(_title, 28, 900)
	head.custom_minimum_size.y = 52
	list.add_child(head)
	var words := _words()
	if words != "":
		var note := Look.label(words, 17, 700, Look.c.muted)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(note)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	list.add_child(_scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", GAP)
	# The space between rows only counts once the menu is on screen.
	list.minimum_size_changed.connect(_fit)
	_scroll.add_child(list)
	for i in _items.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(Look.icon(_items[i][1], 28))
		var text := Look.label(_items[i][2], 21)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.clip_text = true
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(text)
		row.add_child(Look.label(_items[i][3], 19, 700, Look.c.muted))
		if _items[i].size() > 4:
			row.add_child(_buttons(_items[i][4]))
		var p := PanelContainer.new()
		p.custom_minimum_size.y = ROW
		p.add_child(row)
		on_tap(p, func() -> void:
			_at = i
			_mark()
			picked.emit(_items[i][0]))
		list.add_child(p)
		_rows.append(p)
	_mark()
	_fit()


func _buttons(kind: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	for mark: String in ButtonIcons.sample(kind):
		row.add_child(Look.glyph(mark, Look.c.text, Look.c.bg, kind))
	return row


func move(way: Vector2i) -> void:
	var to := clampi(_at + way.y, 0, _items.size() - 1)
	if to != _at:
		_at = to
		_mark()
		_show()
		ticked.emit()


func press(action: String) -> void:
	match action:
		"accept": picked.emit(_items[_at][0])
		"back", "menu": closed.emit()


func _mark() -> void:
	for i in _rows.size():
		_rows[i].add_theme_stylebox_override("panel", Look.row_box(i == _at))
