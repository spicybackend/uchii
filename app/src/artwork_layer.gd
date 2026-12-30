class_name ArtworkLayer
extends Layer
## Other covers, banners and logos for one game, from SteamGridDB, and the
## border around it while it is played.

## The game has another picture now.
signal dressed(game: Game)
## There is no key for SteamGridDB yet and the player wants to add one.
signal key_wanted
## The player wants to look for the game by another name.
signal search_wanted

const BORDER := "border"
## Logos are often white: they need something darker behind them.
const BEHIND_LOGO := Color("#6F6470")
## Columns and the height of a picture for its width.
const SHAPE := {"square": [6, 1.0], "hero": [3, 0.323], "logo": [4, 0.5], BORDER: [4, 0.625]}

var _game: Game
var _grid: SteamGrid
var _art: Art
var _tabs: Array[String] = ["square", "hero", "logo"]
var _tab := 0
var _borders: BorderPictures
## Borders that could not be fetched.
var _missing := {}
var _at := 0
## By tab: null while asking, false when that failed, or the list.
var _found := {}
var _scroll: ScrollContainer
var _note: Label
var _cells: Array[PanelContainer] = []
var _pictures := {}
## `[tab, cell]` of the picture being fetched for the game, or empty.
var _busy := []
## Goes up when another game is asked for, so that late answers do not count.
var _round := 0
var _borders_here := {}


## `border`: this game or system can have one.
func _init(g: Game, grid: SteamGrid, art: Art, border := false) -> void:
	super()
	covers = true
	_game = g
	_grid = grid
	_art = art
	art.loaded.connect(func(id: String, t: Texture2D) -> void:
		if t and _pictures.has(id):
			_pictures[id].texture = t)
	if border:
		_tabs.append(BORDER)
		# Without a key it is the only page with something on it.
		_tab = 0 if Accounts.has("steamgriddb") else _tabs.size() - 1
	add_to_group(HintButton.GROUP)
	_ask()
	refresh()


func hints() -> Array:
	return [["back", "Close"]] + ([["search", "Search"]] if _can_search() else []) + [["page_left", ""], ["page_right", "Cover, banner, logo" + (", border" if BORDER in _tabs else "")], ["accept", "Add a key" if _needs_key() else "Use this"]]


func _part() -> String:
	return _tabs[_tab]


func _needs_key() -> bool:
	return _part() != BORDER and not Accounts.has("steamgriddb")


func _can_search() -> bool:
	return _part() != BORDER and not _needs_key()


## Shows what SteamGridDB has for another game, see ArtSearch.
func use_match(id: int, name_: String) -> void:
	SteamGrid.set_match(_game, id, name_)
	_round += 1
	for part: String in SteamGrid.PARTS:
		_found.erase(part)
	_at = 0
	_ask()
	refresh()


func _system() -> String:
	return _game.id if _game.is_system() else _game.system


func _key() -> String:
	return "" if _game.is_system() else _game.key()


func _ask() -> void:
	var part := _part()
	if part == BORDER:
		_ask_borders()
		return
	if _needs_key() or (_found.has(part) and not _found[part] is bool):
		return
	_found[part] = null
	var mine := _round
	_grid.options(_game, part, func(list: Variant) -> void:
		if not is_instance_valid(self) or mine != _round:
			return
		_found[part] = list if list is Array else false
		if part == _part():
			refresh())


func move(way: Vector2i) -> void:
	var to := _at + way.x + way.y * int(SHAPE[_part()][0])
	if way.y > 0:
		to = mini(to, _cells.size() - 1)
	if to >= 0 and to < _cells.size():
		_go(to)


func _go(to: int) -> void:
	if to != _at:
		_at = to
		_mark()
		ticked.emit()


func press(action: String) -> void:
	match action:
		"back", "menu": closed.emit()
		"page_left", "page_right":
			_tab = posmod(_tab + (1 if action == "page_right" else -1), _tabs.size())
			_at = 0
			_ask()
			refresh()
			ticked.emit()
		"accept": _use()
		"search":
			if _can_search() and _busy.is_empty():
				search_wanted.emit()


func _use() -> void:
	if _needs_key():
		key_wanted.emit()
		return
	if not _busy.is_empty() or _cells.is_empty():
		return
	if _part() == BORDER:
		_use_border()
		return
	if _at == 0:
		SteamGrid.reset(_game, _part())
		dressed.emit(_game)
		closed.emit()
		return
	_busy = [_part(), _at]
	_load(_at, true)
	_mark()
	_grid.choose(_game, _part(), _found[_part()][_at - 1].url, func(ok: bool) -> void:
		if not is_instance_valid(self):
			return
		var was := _busy
		_busy = []
		if was[0] == _part():
			_load(was[1], false)
		if ok:
			dressed.emit(_game)
			closed.emit()
		else:
			_note.text = "That one could not be fetched")


func _empty() -> void:
	for n in get_children():
		if n != _borders:
			remove_child(n)
			n.queue_free()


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
	for i in _tabs.size():
		var on := i == _tab
		var tab := Look.pill([Look.label("Border" if _tabs[i] == BORDER else SteamGrid.PARTS[_tabs[i]][2], 18, 900, Look.on_accent if on else Look.c.text)], 46, Look.c.accent if on else Look.c.panel, 22, 22)
		tab.gui_input.connect(func(e: InputEvent) -> void:
			if clicked(e) and i != _tab:
				_tab = i - 1
				press("page_right"))
		if not on:
			light(tab)
		head.add_child(tab)
	if _can_search():
		var search := Look.pill([Look.icon("magnifying-glass", 22), Look.label("Search", 18, 900)], 46, Look.c.panel, 18, 22, 8)
		on_tap(search, press.bind("search"))
		light(search)
		head.add_child(search)
		head.move_child(search, 1)
	_note = Look.label("", 17, 700, Look.c.muted)
	_note.clip_text = true
	_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(_note)
	if _needs_key():
		_note.text = "Covers, banners and logos come from SteamGridDB, which needs a free key"
		return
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
	for i in found.size() + (2 if _part() == BORDER and _key() != "" else 1):
		# The picture has 10 around it, and a border shows all of itself.
		grid.add_child(_cell(i, Vector2(wide, (wide - 20) * _tall() + 20 if _part() == BORDER else wide * _tall()), found))
		_load(i, _is_fetching(i))
	_mark()


func _ready() -> void:
	if BORDER in _tabs:
		_borders = BorderPictures.new(_system(), _screen())
		_borders.drawn.connect(_have_border)
		add_child(_borders)
		if _part() == BORDER:
			_ask_borders()
	refresh()


func _screen() -> Vector2i:
	return DisplayServer.screen_get_size(get_window().current_screen)


## The height of a picture for its width: a border has the shape of the screen.
func _tall() -> float:
	return float(_screen().y) / maxi(1, _screen().x) if _part() == BORDER and is_inside_tree() else float(SHAPE[_part()][1])


# ---- borders


func _ask_borders() -> void:
	if _borders == null:
		return
	var is_new := not _found.has(BORDER)
	_found[BORDER] = Borders.all(_system())
	for b: Dictionary in _found[BORDER]:
		if is_new or _missing.has(b.id):
			_missing.erase(b.id)
			_borders.want(b.id)
	_at = _border_now()


func _have_border(id: String, picture: Texture2D) -> void:
	if picture:
		_borders_here[id] = picture
	else:
		_missing[id] = true
	if _pictures.has("border/" + id):
		var pic: TextureRect = _pictures["border/" + id]
		pic.texture = picture
		if pic.get_child_count() > 0:
			var l: Label = pic.get_child(0)
			l.visible = picture == null
	if _part() == BORDER and not _cells.is_empty():
		for i in _cells.size():
			_load(i, _is_fetching(i))
		_mark()


## The cell of the border it has. The first is none for a system, and what its
## system has for a game.
func _border_now() -> int:
	var id := Borders.chosen(_system(), _key())
	if _key() != "" and not Prefs.read("borders/for_game").has(_key()):
		return 0
	for i in _found[BORDER].size():
		if _found[BORDER][i].id == id:
			return i + 1
	return _found[BORDER].size() + 1 if _key() != "" else 0


func _use_border() -> void:
	var all: Array = _found[BORDER]
	if _at > 0 and _at <= all.size() and _missing.has(all[_at - 1].id):
		_missing.erase(all[_at - 1].id)
		_borders.want(all[_at - 1].id)
		refresh()
		return
	if _at > 0 and _at <= all.size() and not _borders_here.has(all[_at - 1].id):
		# Not here yet: chosen now, a game would start without it.
		_note.text = "One moment, it is still on its way"
		return
	Borders.choose(_system(), _key(), "" if _at == 0 else Borders.NONE if _at > all.size() else String(all[_at - 1].id))
	closed.emit()


func _cell(i: int, px: Vector2, found: Array) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = px
	if _part() == BORDER:
		p.add_child(_border_cell(i, found))
	elif i == 0:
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
				_go(i))
	on_hover(p, _go.bind(i))
	_cells.append(p)
	return p


func _is_fetching(i: int) -> bool:
	if _part() != BORDER:
		return _busy == [_part(), i]
	var all: Array = _found[BORDER]
	return i > 0 and i <= all.size() and not _borders_here.has(all[i - 1].id) and not _missing.has(all[i - 1].id)


## A loader on a tile, or none.
func _load(i: int, on: bool) -> void:
	if i >= _cells.size():
		return
	var pic: Control = _cells[i].get_child(0)
	var there := pic.get_node_or_null("Loader")
	if on and there == null:
		pic.add_child(ProgressRing.in_middle(_cells[i].custom_minimum_size.y - 20))
	elif there and not on:
		pic.remove_child(there)
		there.queue_free()


func _border_cell(i: int, found: Array) -> Control:
	if i == 0 or i > found.size():
		var l := Look.label("None" if i > 0 or _key() == "" else "Same as " + RomSystems.name_of(_system()), 20, 900)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return l
	var pic := RoundedPicture.new(18)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	var id: String = found[i - 1].id
	_pictures["border/" + id] = pic
	pic.texture = _borders_here.get(id)
	if pic.texture == null:
		var l := Look.label("Not fetched", 17, 700, Look.c.muted)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.set_anchors_preset(PRESET_FULL_RECT)
		l.mouse_filter = MOUSE_FILTER_IGNORE
		l.visible = _missing.has(id)
		pic.add_child(l)
	return pic


func _border_note() -> String:
	var all: Array = _found[BORDER]
	if _at == 0 and _key() != "":
		return "Whatever is chosen for %s" % RomSystems.name_of(_system())
	if _at == 0 or _at > all.size():
		return "Only the game, with black around it"
	var b: Dictionary = all[_at - 1]
	if _missing.has(b.id):
		return "This one could not be fetched. Is there an internet connection? Choose it to try again"
	if _is_fetching(_at):
		return "Fetching it"
	return "%s, by %s" % [b.name, b.by] if b.by != "" else "%s, drawn by Uchii for your screen" % b.name


func _mark() -> void:
	for i in _cells.size():
		var back: Color = BEHIND_LOGO if _part() == "logo" and i > 0 else Look.c.panel
		var b := Look.box(back, 26)
		b.set_content_margin_all(10)
		if i == _at:
			b.border_color = Look.c.line
			b.set_border_width_all(6)
		_cells[i].add_theme_stylebox_override("panel", b)
	_say()
	if _at < _cells.size() and is_inside_tree() and not Mouse.hovering:
		_scroll.ensure_control_visible.call_deferred(_cells[_at])


## The line above the pictures names a button too.
func show_button() -> void:
	if not _needs_key() and _found.get(_part()) is Array and _found[_part()].is_empty():
		_say()


func _say() -> void:
	var found: Array = _found[_part()]
	var with := SteamGrid.match_of(_game)
	var other: String = "" if with.is_empty() else with[1]
	if _part() == BORDER:
		_note.text = _border_note()
	elif found.is_empty():
		var what: String = SteamGrid.PARTS[_part()][2].to_lower() + "s"
		_note.text = "SteamGridDB has no %s for %s. Press %s to search by another name" % [what, "“%s”" % other if other != "" else "this system" if _game.is_system() else "this game", Pad.word("search")]
	elif _is_fetching(_at):
		_note.text = "Fetching it"
	elif _at == 0:
		_note.text = "%d to choose from" % found.size() + (", for “%s”" % other if other != "" else "")
	else:
		_note.text = "%d of %d, by %s" % [_at, found.size(), found[_at - 1].by] if found[_at - 1].by != "" else "%d of %d" % [_at, found.size()]
