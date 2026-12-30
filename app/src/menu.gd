class_name UchiiMenu
extends Layer
## A list of choices in the middle of the screen.

signal picked(id: String)

const ROW := 62
const GAP := 8
const TIGHT := 3
## A row with a second line, and the space above one that stands apart.
const TALL := 74
## Where the first tiles begin on the lowest screen. A menu that shows them gets
## lower rows if it can end above them that way.
const TILES := 408
const LOW := 52
const APART := 12

var _title: String
var _fill: Callable
var _show_tiles: bool
## Text, or a function that gives it when it can change.
var _note: Variant
var _items: Array = []
var _rows: Array[PanelContainer] = []
var _at := 0
var _scroll: ScrollContainer
## How far it was scrolled when it was made again under the mouse, else -1.
var _kept := -1


## `fill` gives the rows, `[id, icon, text, value]` each, and is asked again
## after every change. A fifth item says more about a row, whatever there is of:
## `below`, a second line; `opens`, it leads to a page of its own; `apart`, with
## some space above it; `buttons`, a kind of controller to draw some buttons of.
## `show_tiles` keeps the menu at the top and the rest bright, to see what a
## choice does. `note` is a line below the title.
func _init(title: String, fill: Callable, show_tiles := false, note: Variant = "") -> void:
	super()
	_title = title
	_fill = fill
	_show_tiles = show_tiles
	_note = note
	add_to_group(HintButton.GROUP)
	refresh()
	resized.connect(_fit)


## A long list moves together a little, and scrolls if that is not enough.
func _fit() -> void:
	if is_inside_tree():
		var rows := _scroll.get_child(0) as Control
		var room: float = (TILES if _is_low() else size.y - 84) - 16 - 56 - 60 - (40 if _words() != "" else 0)
		var need := 0.0
		for one: Control in rows.get_children():
			need += one.custom_minimum_size.y
		var gap := floori((room - need) / maxf(rows.get_child_count() - 1, 1))
		gap = mini(gap, GAP) if gap >= TIGHT else GAP
		if gap != rows.get_theme_constant("separation"):
			rows.add_theme_constant_override("separation", gap)
		if rows.get_combined_minimum_size().y > room:
			# Half of a row at the end says that there is more.
			room = floorf((room - ROW * 0.5) / (ROW + GAP)) * (ROW + GAP) + ROW * 0.5
		_scroll.custom_minimum_size.y = minf(rows.get_combined_minimum_size().y, room)
		_show.call_deferred()


## Only when the usual rows would reach into the tiles, and low ones do not.
func _is_low() -> bool:
	var room := TILES - 16 - 56 - 60
	var n := _items.size()
	return _show_tiles and _words() == "" and n * ROW + (n - 1) * TIGHT > room and n * LOW + (n - 1) * TIGHT <= room


func _words() -> String:
	return _note.call() if _note is Callable else _note


func _show() -> void:
	if _kept >= 0 and Mouse.in_use:
		_scroll.scroll_vertical = _kept
	elif _at < _rows.size():
		_scroll.ensure_control_visible(_rows[_at])


func refresh() -> void:
	_kept = _scroll.scroll_vertical if _scroll and Mouse.in_use else -1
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
	var arrows := _items.any(func(item: Array) -> bool: return item.size() > 4 and item[4].has("opens"))
	card.custom_minimum_size.x = 760 if _items.any(func(item: Array) -> bool: return item[2].length() + item[3].length() > (36 if arrows else 40)) else 600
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
		var more: Dictionary = _items[i][4] if _items[i].size() > 4 else {}
		if more.has("apart") and i > 0:
			var space := Control.new()
			space.custom_minimum_size.y = APART
			space.mouse_filter = MOUSE_FILTER_IGNORE
			list.add_child(space)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(Look.icon(_items[i][1], 28))
		var text := Look.label(_items[i][2], 21)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.clip_text = true
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(_two_lines(text, more.below) if more.has("below") else text)
		var value := Look.label(_items[i][3], 19, 700, Look.c.muted)
		value.name = "Value"
		row.add_child(value)
		if more.has("buttons"):
			row.add_child(_buttons(more.buttons))
		if more.has("opens"):
			row.add_child(Look.icon("caret-right", 18, Look.c.muted))
		elif arrows and _items[i][3] != "":
			# So that the values stand below each other.
			var none := Control.new()
			none.custom_minimum_size.x = 18
			none.mouse_filter = MOUSE_FILTER_IGNORE
			row.add_child(none)
		var p := PanelContainer.new()
		p.custom_minimum_size.y = TALL if more.has("below") else LOW if _is_low() else ROW
		p.add_child(row)
		on_tap(p, func() -> void:
			_at = i
			_mark()
			picked.emit(_items[i][0]), _go.bind(i))
		list.add_child(p)
		_rows.append(p)
	_mark()
	_fit()


## A value can name a button, and that is a key now, or the other way round.
func show_button() -> void:
	var now: Array = _fill.call()
	for i in _rows.size() if now.size() == _rows.size() else 0:
		_rows[i].find_child("Value", true, false).text = now[i][3]


func _two_lines(text: Label, below: String) -> Control:
	var both := VBoxContainer.new()
	both.add_theme_constant_override("separation", -2)
	both.alignment = BoxContainer.ALIGNMENT_CENTER
	both.size_flags_horizontal = SIZE_EXPAND_FILL
	both.mouse_filter = MOUSE_FILTER_IGNORE
	both.add_child(text)
	var second := Look.label(below, 16, 700, Look.c.muted)
	second.clip_text = true
	second.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	both.add_child(second)
	return both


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
		_go(to)
		_show()


func _go(to: int) -> void:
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
