class_name FolderPicker
extends Layer
## Picks a folder, or a program, with the controller or a finger. It starts with
## the places there are: the home folder, cards and drives.

signal picked(path: String)

## "" for the list of places.
var _path := ""
var _title: String
## Picks a program instead of a folder.
var _programs: bool
## How many of the names are folders.
var _folders := 0
var _at := 0
var _names: Array[String] = []
var _rows: Array[PanelContainer] = []
var _scroll: ScrollContainer
## The row to return to in each folder above.
var _back: Array[int] = []


func _init(title: String, programs := false) -> void:
	super()
	_programs = programs
	covers = true
	_title = title
	# With one place to look in there is nothing to choose yet.
	if places().size() == 1:
		_path = places()[0]
		_back.append(0)
	refresh()


func hints() -> Array:
	return [["back", "Close" if _path == "" else "Up"], ["options", "Use this folder"], ["accept", "Open"]].filter(func(h: Array) -> bool: return h[0] != "options" or not _programs) if _path != "" else [["back", "Close"], ["accept", "Open"]]


## The places to start from, without folders that hold only other places.
static func places() -> Array[String]:
	var out: Array[String] = []
	var all := RomPlaces.once(RomPlaces.bases())
	for p in all:
		if DirAccess.dir_exists_absolute(p) and not all.any(func(q: String) -> bool: return q != p and q.begins_with(p + "/")):
			out.append(p)
	return out


static func is_program(path: String) -> bool:
	if path.get_file().begins_with("."):
		return false
	if WindowsEmulators.is_here():
		return path.get_extension().to_lower() == "exe"
	if path.get_extension().to_lower() == "appimage":
		return true
	return FileAccess.get_unix_permissions(path) & FileAccess.UNIX_EXECUTE_OWNER != 0 and path.get_extension().to_lower() in ["", "sh", "x86_64", "bin"]


func move(way: Vector2i) -> void:
	_go(clampi(_at + way.y, 0, _rows.size() - 1))


func _go(to: int) -> void:
	if to != _at:
		_at = to
		_mark()
		ticked.emit()


func press(action: String) -> void:
	match action:
		"accept": _pick(_at)
		"options":
			if _path != "" and not _programs:
				picked.emit(_path)
		"back": _up()
		"menu": closed.emit()
		"page_left": move(Vector2i(0, -7))
		"page_right": move(Vector2i(0, 7))


func _up() -> void:
	if _path == "":
		closed.emit()
		return
	_path = "" if _back.size() == 1 else _path.get_base_dir()
	_at = _back.pop_back()
	refresh()
	ticked.emit()


func _pick(row: int) -> void:
	if _path != "" and row == 0 and not _programs:
		picked.emit(_path)
		return
	if row >= _names.size():
		return
	if row >= _folders:
		picked.emit(_path.path_join(_names[row]))
		return
	_back.append(row)
	_path = _names[row] if _path == "" else _path.path_join(_names[row])
	_at = 0
	refresh()
	ticked.emit()


func refresh() -> void:
	_empty()
	_rows.clear()
	_names.clear()
	if _path == "":
		_names = places()
	else:
		if not _programs:
			# The first row is the folder itself.
			_names.append("")
		for name in DirAccess.get_directories_at(_path):
			if not name.begins_with("."):
				_names.append(name)
	_folders = _names.size()
	if _programs and _path != "":
		for name in DirAccess.get_files_at(_path):
			if is_program(_path.path_join(name)):
				_names.append(name)
	var column := VBoxContainer.new()
	column.set_anchors_preset(PRESET_FULL_RECT)
	column.offset_left = 36
	column.offset_right = -36
	column.offset_top = 28
	column.offset_bottom = -84
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	column.add_child(Look.label(_title, 28, 900))
	var where := Look.label(RomPlaces.short(_path) if _path != "" else "Where is it?", 19, 700, Look.c.muted)
	where.clip_text = true
	where.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(where)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	column.add_child(_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	_scroll.add_child(list)
	for i in _names.size():
		list.add_child(_row(i))
	if _names.is_empty():
		list.add_child(Look.label("No programs or folders in here", 21, 700, Look.c.muted))
	_at = clampi(_at, 0, maxi(0, _rows.size() - 1))
	_mark()


func _row(i: int) -> Control:
	var text := _names[i]
	var icon := "folder"
	if _path == "":
		icon = "house-simple" if text == RomPlaces.home() else "hard-drives"
		text = RomPlaces.short(text)
	elif i >= _folders:
		icon = "package"
	elif i == 0 and not _programs:
		icon = "check-circle"
		text = "Use this folder"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(Look.icon(icon, 28))
	row.add_child(Look.label(text, 21))
	var p := PanelContainer.new()
	p.custom_minimum_size.y = 58
	p.add_child(row)
	on_tap(p, func() -> void: _pick.call_deferred(i), _go.bind(i))
	_rows.append(p)
	return p


func _mark() -> void:
	for i in _rows.size():
		_rows[i].add_theme_stylebox_override("panel", Look.row_box(i == _at))
	if _at < _rows.size() and is_inside_tree() and not Mouse.hovering:
		_scroll.ensure_control_visible.call_deferred(_rows[_at])
