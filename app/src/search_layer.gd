class_name SearchLayer
extends Layer
## Finds a game by typing a few letters, with the controller, a finger or a
## keyboard.

signal chosen(game: Game)

const SHOWN := 6

var _games: Array[Game]
var _art: Art
var _text := ""
var _found: Array[Game] = []
## -1 while on the keys, otherwise the result the player is on.
var _at := -1
var _pad: KeyPad
var _field: Label
var _count: Label
## The first result in view.
var _top := 0
var _list: VBoxContainer
var _pictures := {}


func _init(games: Array[Game], art: Art, text := "") -> void:
	super()
	covers = true
	_games = games
	_art = art
	_text = text
	art.loaded.connect(func(id: String, t: Texture2D) -> void:
		if t and _pictures.has(id):
			_pictures[id].texture = t)
	refresh()


func hints() -> Array:
	if _at >= 0:
		return [["back", "Back to letters"], ["accept", "Go to game"]]
	# With a keyboard Enter is for the result: the letters are typed.
	return [["back", "Close"], ["options", "Delete"], ["menu", "First result"]] + ([] if KeyHints.on else [["accept", "Type"]])


func refresh() -> void:
	_empty()
	var field := Look.pill([Look.icon("magnifying-glass", 30, Look.c.muted)], 68, Look.c.panel, 24, 24, 14)
	_field = Look.label("", 28, 900)
	_field.size_flags_horizontal = SIZE_EXPAND_FILL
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
	_look()


func move(way: Vector2i) -> void:
	if _at < 0:
		if _pad.move(way):
			ticked.emit()
		elif way == Vector2i.RIGHT and not _found.is_empty():
			_go(0)
	elif way == Vector2i.LEFT:
		_go(-1)
	elif way.y != 0:
		_go(clampi(_at + way.y, 0, _found.size() - 1))


func press(action: String) -> void:
	match action:
		"accept":
			if _at < 0:
				_pad.press()
			else:
				chosen.emit(_found[_at])
		"back":
			if _at >= 0:
				_go(-1)
			else:
				closed.emit()
		"options": _erase()
		"search": closed.emit()
		"menu":
			if not _found.is_empty():
				chosen.emit(_found[maxi(0, _at)])


func typed(text: String) -> bool:
	if text == "\b":
		_erase()
	elif text == "\n":
		press("menu")
	else:
		_type(text)
	return true


func _type(letter: String) -> void:
	if _text.length() < 40 and not (letter == " " and (_text == "" or _text.ends_with(" "))):
		_text += letter
		ticked.emit()
	_look()


func _erase() -> void:
	if _text != "":
		_text = _text.left(-1)
		ticked.emit()
	_look()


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


func _look() -> void:
	_found = GameSearch.find(_games, _text)
	_at = -1
	_pad.use(true)
	_field.text = _text if _text != "" else "Search your games"
	_field.add_theme_color_override("font_color", Look.c.text if _text != "" else Look.c.muted)
	_count.text = "1 game" if _found.size() == 1 else "%d games" % _found.size()
	_top = 0
	_show_rows()
	_mark()


func _show_rows() -> void:
	for n in _list.get_children():
		_list.remove_child(n)
		n.queue_free()
	_pictures.clear()
	if _found.is_empty():
		var none := Look.label("No game matches “%s”" % _text.strip_edges(), 22, 800, Look.c.muted)
		none.custom_minimum_size.y = 80
		_list.add_child(none)
	for i in range(_top, mini(_top + SHOWN, _found.size())):
		_list.add_child(_row(i))


func _row(i: int) -> Control:
	var g := _found[i]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	var pic := RoundedPicture.new(16)
	pic.custom_minimum_size = Vector2.ONE * 60
	pic.size_flags_vertical = SIZE_SHRINK_CENTER
	if g.is_system():
		pic.visible = false
		var shape := SystemPicture.new(g.id, false)
		shape.custom_minimum_size = Vector2.ONE * 60
		shape.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(shape)
	else:
		pic.texture = _art.want("tile", g)
	_pictures["tile/" + g.key()] = pic
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", -2)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(col)
	var title := Look.label(g.title, 21, 900)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(title)
	col.add_child(Look.label(_about(g), 16, 700, Look.c.muted))
	if g is RommGame:
		row.add_child(Look.icon("cloud", 28, Look.c.muted))
	var p := PanelContainer.new()
	p.custom_minimum_size.y = 80
	p.add_child(row)
	p.gui_input.connect(func(e: InputEvent) -> void:
		if clicked(e):
			chosen.emit(g))
	on_hover(p, _go.bind(i))
	return p


static func _about(g: Game) -> String:
	if g.is_system():
		return g.count_text()
	return "%s, %s" % [g.store_name(), "on your server" if g is RommGame else g.playtime_text().to_lower()]


func _mark() -> void:
	if _found.is_empty():
		return
	for i in _list.get_child_count():
		_list.get_child(i).add_theme_stylebox_override("panel", Look.row_box(_top + i == _at))
