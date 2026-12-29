class_name ArtworkLayer
extends Layer
## Other covers, banners and logos for one game, from SteamGridDB.

## The game has another picture now.
signal dressed(game: Game)

const TABS: Array[String] = ["square", "hero", "logo"]
## Logos are often white: they need something darker behind them.
const BEHIND_LOGO := Color("#6F6470")
## Columns and the height of a picture for its width.
const SHAPE := {"square": [6, 1.0], "hero": [3, 0.323], "logo": [4, 0.5]}

var _game: Game
var _grid: SteamGrid
var _art: Art
var _tab := 0
var _at := 0
## By tab: null while asking, false when that failed, or the list.
var _found := {}
var _scroll: ScrollContainer
var _note: Label
var _cells: Array[PanelContainer] = []
var _pictures := {}
var _busy := false


func _init(g: Game, grid: SteamGrid, art: Art) -> void:
	super()
	covers = true
	_game = g
	_grid = grid
	_art = art
	art.loaded.connect(func(id: String, t: Texture2D) -> void:
		if t and _pictures.has(id):
			_pictures[id].texture = t)
	_ask()
	refresh()


func hints() -> Array:
	return [["back", "Close"], ["page_left", ""], ["page_right", "Cover, banner, logo"], ["accept", "Use this"]]


func _part() -> String:
	return TABS[_tab]


func _ask() -> void:
	var part := _part()
	if _found.has(part) and not _found[part] is bool:
		return
	_found[part] = null
	_grid.options(_game, part, func(list: Variant) -> void:
		if not is_instance_valid(self):
			return
		_found[part] = list if list is Array else false
		if part == _part():
			refresh())


func move(way: Vector2i) -> void:
	var to := _at + way.x + way.y * int(SHAPE[_part()][0])
	if way.y > 0:
		to = mini(to, _cells.size() - 1)
	if to < 0 or to >= _cells.size() or to == _at:
		return
	_at = to
	_mark()
	ticked.emit()


func press(action: String) -> void:
	match action:
		"back", "menu": closed.emit()
		"page_left", "page_right":
			_tab = posmod(_tab + (1 if action == "page_right" else -1), TABS.size())
			_at = 0
			_ask()
			refresh()
			ticked.emit()
		"accept": _use()


func _use() -> void:
	if _busy or _cells.is_empty():
		return
	if _at == 0:
		SteamGrid.reset(_game, _part())
		dressed.emit(_game)
		closed.emit()
		return
	_busy = true
	_note.text = "Fetching it"
	_grid.choose(_game, _part(), _found[_part()][_at - 1].url, func(ok: bool) -> void:
		if not is_instance_valid(self):
			return
		_busy = false
		if ok:
			dressed.emit(_game)
			closed.emit()
		else:
			_note.text = "That one could not be fetched")


func refresh() -> void:
	_empty()
	_cells.clear()
	_pictures.clear()
	var column := VBoxContainer.new()
	column.set_anchors_preset(PRESET_FULL_RECT)
	column.offset_left = 36
	column.offset_right = -36
	column.offset_top = 28
	column.offset_bottom = -84
	column.add_theme_constant_override("separation", 14)
	add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	column.add_child(head)
	var title := Look.label("Artwork for " + _game.plain_title(), 28, 900)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(title)
	for i in TABS.size():
		var on := i == _tab
		var tab := Look.pill([Look.label(SteamGrid.PARTS[TABS[i]][2], 18, 900, Look.on_accent if on else Look.c.text)], 46, Look.c.accent if on else Look.c.panel, 22, 22)
		tab.gui_input.connect(func(e: InputEvent) -> void:
			if clicked(e) and i != _tab:
				_tab = i - 1
				press("page_right"))
		head.add_child(tab)
	_note = Look.label("", 17, 700, Look.c.muted)
	column.add_child(_note)
	var found: Variant = _found.get(_part())
	if not found is Array:
		_note.text = "SteamGridDB could not be reached, or did not accept the key" if found is bool else "Asking SteamGridDB"
		return
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.follow_focus = false
	column.add_child(_scroll)
	var cols: int = SHAPE[_part()][0]
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_scroll.add_child(grid)
	var wide := (get_viewport_rect().size.x if is_inside_tree() else 1280.0) - 72 - 10 * (cols - 1)
	wide = floorf(wide / cols)
	for i in found.size() + 1:
		grid.add_child(_cell(i, Vector2(wide, wide * float(SHAPE[_part()][1])), found))
	_mark()


func _ready() -> void:
	refresh()


func _cell(i: int, px: Vector2, found: Array) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = px
	if i == 0:
		var l := Look.label("Uchii's own" if _part() == "square" or _game.is_system() else "Original", 20, 900)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(l)
	else:
		var pic: TextureRect = TextureRect.new() if _part() == "logo" else RoundedPicture.new(18)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		if _part() == "logo":
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = MOUSE_FILTER_IGNORE
		var url: String = found[i - 1].thumb
		_pictures["url/" + url] = pic
		pic.texture = _art.want_url(url)
		p.add_child(pic)
	p.gui_input.connect(func(e: InputEvent) -> void:
		if clicked(e):
			if i == _at:
				_use()
			else:
				_at = i
				_mark()
				ticked.emit())
	_cells.append(p)
	return p


func _mark() -> void:
	for i in _cells.size():
		var back: Color = BEHIND_LOGO if _part() == "logo" and i > 0 else Look.c.panel
		var b := Look.box(back, 26)
		b.set_content_margin_all(10)
		if i == _at:
			b.border_color = Look.c.line
			b.set_border_width_all(6)
		_cells[i].add_theme_stylebox_override("panel", b)
	var found: Array = _found[_part()]
	if found.is_empty():
		_note.text = "SteamGridDB has none for this %s" % ("system" if _game.is_system() else "game")
	elif _at == 0:
		_note.text = "%d to choose from" % found.size()
	else:
		_note.text = "%d of %d, by %s" % [_at, found.size(), found[_at - 1].by] if found[_at - 1].by != "" else "%d of %d" % [_at, found.size()]
	if _at < _cells.size() and is_inside_tree():
		_scroll.ensure_control_visible.call_deferred(_cells[_at])
