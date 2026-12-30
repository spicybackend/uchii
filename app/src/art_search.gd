class_name ArtSearch
extends Layer
## Finds the page of a game on SteamGridDB by any name, for when the name of
## the game here finds nothing or something else.

## `id` is SteamGridDB's number, or 0 for what Uchii finds by itself.
signal chosen(id: int, name: String)

const SHOWN := 6
## Seconds without a new letter before it asks.
const PAUSE := 0.45

var _grid: SteamGrid
var _text := ""
## There is a choice to take back.
var _is_set := false
## Rows `[id, name, year]`.
var _rows: Array = []
## null while asking, false when that failed, or the list.
var _found: Variant = null
## -1 while on the keys, otherwise the row the player is on.
var _at := -1
var _top := 0
var _asked := 0
var _wait := Timer.new()
var _pad: KeyPad
var _field: Label
var _count: Label
var _list: VBoxContainer


func _init(grid: SteamGrid, text: String, is_set: bool) -> void:
	super()
	covers = true
	_grid = grid
	_text = text.to_lower().left(60)
	_is_set = is_set
	_wait.one_shot = true
	_wait.wait_time = PAUSE
	_wait.timeout.connect(_ask)
	add_child(_wait)
	refresh()


func _ready() -> void:
	_ask()


func hints() -> Array:
	if _at >= 0:
		return [["back", "Back to letters"], ["accept", "Show its artwork"]]
	# With a keyboard Enter is for the results: the letters are typed.
	return [["back", "Close"], ["options", "Delete"], ["page_left", "Clear"], ["menu", "First result"] if KeyHints.on else ["accept", "Type"]]


func _empty() -> void:
	for n in get_children():
		if n != _wait:
			remove_child(n)
			n.queue_free()


func refresh() -> void:
	_empty()
	var field := Look.pill([Look.icon("magnifying-glass", 30, Look.c.muted)], 68, Look.c.panel, 24, 24, 14)
	_field = Look.label("", 28, 900)
	_field.size_flags_horizontal = SIZE_EXPAND_FILL
	_field.clip_text = true
	field.get_child(0).add_child(_field)
	_count = Look.label("", 19, 700, Look.c.muted)
	field.get_child(0).add_child(_count)
	field.set_anchors_preset(PRESET_TOP_WIDE)
	field.offset_left = 36
	field.offset_right = -36
	field.offset_top = 30
	field.offset_bottom = 98
	add_child(field)
	_pad = KeyPad.new()
	_pad.position = Vector2(36, 126)
	_pad.typed.connect(_type)
	_pad.erased.connect(_erase)
	_pad.hovered.connect(_go.bind(-1))
	add_child(_pad)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.set_anchors_preset(PRESET_FULL_RECT)
	_list.offset_left = 36 + _pad.custom_minimum_size.x + 36
	_list.offset_right = -36
	_list.offset_top = 126
	add_child(_list)
	_show()


func move(way: Vector2i) -> void:
	if _at < 0:
		if _pad.move(way):
			ticked.emit()
		elif way == Vector2i.RIGHT and not _rows.is_empty():
			_go(0)
	elif way == Vector2i.LEFT:
		_go(-1)
	elif way.y != 0:
		_go(clampi(_at + way.y, 0, _rows.size() - 1))


func press(action: String) -> void:
	match action:
		"accept":
			if _at < 0:
				_pad.press()
			else:
				chosen.emit(_rows[_at][0], _rows[_at][1])
		"back":
			if _at >= 0:
				_go(-1)
			else:
				closed.emit()
		"options": _erase()
		"page_left": _set_text("")
		"menu":
			if not _rows.is_empty():
				_go(0)
		"search": closed.emit()


func typed(text: String) -> bool:
	if text == "\b":
		_erase()
	elif text == "\n":
		# Enter goes to the results, and there it chooses.
		press("menu" if _at < 0 else "accept")
	else:
		_type(text)
	return true


func _type(letter: String) -> void:
	if _text.length() < 60 and not (letter == " " and (_text == "" or _text.ends_with(" "))):
		_set_text(_text + letter)


func _erase() -> void:
	_set_text(_text.left(-1))


func _set_text(to: String) -> void:
	if to == _text:
		return
	_text = to
	# An answer to what was there before is of no use now.
	_asked += 1
	_found = null
	if _text.strip_edges() == "":
		_wait.stop()
	elif is_inside_tree():
		_wait.start()
	_at = -1
	_pad.use(true)
	_show()
	ticked.emit()


func _ask() -> void:
	if _text.strip_edges() == "":
		return
	_asked += 1
	var mine := _asked
	_grid.search(_text.strip_edges(), func(list: Variant) -> void:
		if is_instance_valid(self) and mine == _asked:
			_found = list if list is Array else false
			_show())


func _go(to: int) -> void:
	if to == _at:
		return
	_at = to
	_pad.use(_at < 0)
	var top := clampi(_top, _at - SHOWN + 1, maxi(0, _at))
	if top != _top:
		_top = top
		_show_rows()
	_mark()
	ticked.emit()


func _show() -> void:
	var at := _at
	_rows = [[0, "Automatic", "What Uchii finds by itself"]] if _is_set else []
	if _found is Array:
		_rows.append_array(_found)
	_field.text = _text if _text != "" else "Name of a game"
	_field.add_theme_color_override("font_color", Look.c.text if _text != "" else Look.c.muted)
	_count.text = "" if not _found is Array else "1 result" if _found.size() == 1 else "%d results" % _found.size()
	_top = 0
	_at = mini(at, _rows.size() - 1) if at >= 0 else -1
	_pad.use(_at < 0)
	_show_rows()
	_mark()


## What to say when there are no results to show.
func _words() -> String:
	if _text.strip_edges() == "":
		return "Type the name of a game"
	if _found == null:
		return "Asking SteamGridDB"
	if _found is bool:
		return "SteamGridDB could not be reached"
	return "SteamGridDB has nothing called “%s”" % _text.strip_edges() if _found.is_empty() else ""


func _show_rows() -> void:
	for n in _list.get_children():
		_list.remove_child(n)
		n.queue_free()
	for i in range(_top, mini(_top + SHOWN, _rows.size())):
		_list.add_child(_row(i))
	if _words() != "":
		var l := Look.label(_words(), 22, 800, Look.c.muted)
		l.custom_minimum_size.y = 80
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(l)


func _row(i: int) -> Control:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", -2)
	col.mouse_filter = MOUSE_FILTER_IGNORE
	var title := Look.label(_rows[i][1], 21, 900)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(title)
	if _rows[i][2] != "":
		col.add_child(Look.label(_rows[i][2], 16, 700, Look.c.muted))
	var p := PanelContainer.new()
	p.custom_minimum_size.y = 80
	p.add_child(col)
	p.gui_input.connect(func(e: InputEvent) -> void:
		if clicked(e):
			chosen.emit(_rows[i][0], _rows[i][1]))
	on_hover(p, _go.bind(i))
	return p


func _mark() -> void:
	for i in mini(SHOWN, _rows.size() - _top):
		_list.get_child(i).add_theme_stylebox_override("panel", Look.row_box(_top + i == _at))
