class_name AchievementsLayer
extends Layer
## The achievements of one Steam game, as far as Steam keeps them here.

var _game: Game
var _facts: Dictionary
var _art: Art
var _at := 0
var _scroll: ScrollContainer
var _rows: Array[PanelContainer] = []
var _pictures := {}


func _init(g: Game, facts: Dictionary, art: Art) -> void:
	super()
	covers = true
	_game = g
	_facts = facts
	_art = art
	art.loaded.connect(func(id: String, t: Texture2D) -> void:
		if t and _pictures.has(id):
			_pictures[id].texture = t)
	refresh()


func hints() -> Array:
	return [["back", "Close"]]


func move(way: Vector2i) -> void:
	_go(clampi(_at + way.y, 0, _rows.size() - 1))


func _go(to: int) -> void:
	if to != _at:
		_at = to
		_mark()
		ticked.emit()


func press(action: String) -> void:
	if action in ["back", "menu"]:
		closed.emit()


func refresh() -> void:
	_empty()
	_rows.clear()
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
	column.add_child(head)
	var title := Look.label(_game.plain_title(), 28, 900)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(title)
	head.add_child(Look.label("%d of %d" % [_game.unlocked, _game.achievements], 28, 900))
	column.add_child(PocketWidget.ShareBar.new(float(_game.unlocked) / maxi(1, _game.achievements), 12, Look.c.text))
	if _facts.list.size() < _game.achievements:
		column.add_child(Look.label("Steam keeps only some of them on this device: the newest and a few still to get." if not _facts.list.is_empty() else "Open this game's page in Steam once to see them here.", 16, 700, Look.c.muted))
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	column.add_child(_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	_scroll.add_child(list)
	for a: Dictionary in _facts.list:
		list.add_child(_row(a))
	_mark()


func _row(a: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	var pic := RoundedPicture.new(14)
	pic.custom_minimum_size = Vector2.ONE * 60
	pic.size_flags_vertical = SIZE_SHRINK_CENTER
	if a.icon.begins_with("https://"):
		_pictures["url/" + a.icon] = pic
		pic.texture = _art.want_url(a.icon)
	pic.modulate = Color.WHITE if a.got > 0 else Color(1, 1, 1, 0.45)
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", -2)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(col)
	for line: Array in [[a.name, 20, 900, Look.c.text], [a.about, 16, 700, Look.c.muted]]:
		var l := Look.label(line[0], line[1], line[2], line[3])
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(l)
	var says := "%d%% of players" % roundi(a.share)
	if a.got > 0:
		var d := Time.get_datetime_dict_from_unix_time(a.got + Time.get_time_zone_from_system().bias * 60)
		says = "%d %s %d" % [d.day, Game.MONTHS[d.month - 1], d.year]
	row.add_child(Look.label(says, 17, 800, Look.c.text if a.got > 0 else Look.c.muted))
	var p := PanelContainer.new()
	p.custom_minimum_size.y = 78
	p.mouse_filter = MOUSE_FILTER_PASS
	p.add_child(row)
	on_hover(p, _go.bind(_rows.size()))
	_rows.append(p)
	return p


func _mark() -> void:
	for i in _rows.size():
		_rows[i].add_theme_stylebox_override("panel", Look.row_box(i == _at))
	if _at < _rows.size() and is_inside_tree() and not Mouse.hovering:
		_scroll.ensure_control_visible.call_deferred(_rows[_at])
