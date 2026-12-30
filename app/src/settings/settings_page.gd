class_name SettingsPage
extends Layer
## All settings: the groups on the left, the rows of one on the right, and a
## line about the row the player is on below them.
##
## Left and right have one rule. On a value, which stands between two arrows,
## they change it. Everywhere else right goes from the groups into the rows, and
## left goes back.
##
## The mouse chooses a group and a row where it goes. On its way to the rows it
## crosses other groups, and those must not open: see `_over_group`.

## A row did something. The sound comes after it, so that turning sounds on is
## heard and turning them off is not.
signal picked

const EDGE := 36.0
const TOP := 96.0
## Kept free below for the hints.
const BELOW := 78.0
const GROUPS := 304.0
const GROUP_TALL := 62.0
const BETWEEN := 24.0
const PAD := 22.0
const FOOT := 80.0
## A mouse that rests on a group this long wants that one, wherever it came from.
const RESTS := 0.2

## Where the player was, for as long as Uchii runs: the group, and the row in
## each of them.
static var last_group := ""
static var last_rows := {}

var _all: Array[SettingsGroup] = []
var _groups: Array[SettingsGroup] = []
var _at := 0
## The player is in the rows, not in the groups.
var _inside := false
var _resting := false
var _room := 0.0
## What was drawn last, to see whether something differs.
var _drawn := []
## Everything but the rows, which have to stay while a finger drags them.
var _frame := Control.new()
var _list := SettingsList.new()
var _title: Label
var _says: Label
var _column: VBoxContainer
var _rest := Timer.new()


func _init(all: Array[SettingsGroup]) -> void:
	super()
	covers = true
	has_pill = true
	_all = all
	_groups = _all.filter(func(g: SettingsGroup) -> bool: return not g.rows().is_empty())
	_at = maxi(0, _groups.find_custom(func(g: SettingsGroup) -> bool: return g.id == last_group))
	_frame.set_anchors_preset(PRESET_FULL_RECT)
	_frame.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_frame)
	add_child(_list)
	_list.picked.connect(_tapped)
	_list.entered.connect(_over_row)
	_rest.one_shot = true
	_rest.wait_time = RESTS
	_rest.timeout.connect(func() -> void: get_tree().call_group(Pointer.GROUP, "look"))
	add_child(_rest)
	resized.connect(refresh)


func _ready() -> void:
	refresh()


# ---- what the player does


func group() -> SettingsGroup:
	return _groups[_at]


func hints() -> Array:
	var out := [["page_left", ""], ["page_right", "Other group"], ["back", "Back" if _inside else "Close"]]
	var does := _does()
	return out + ([["accept", does]] if does != "" else [])


func _does() -> String:
	if not _inside:
		return "Choose"
	return _list.current().does() if _list.current() else ""


func is_at_top() -> bool:
	return _list.is_first() if _inside else _at == 0


func rest(on: bool) -> void:
	_resting = on
	_mark()


func move(way: Vector2i) -> void:
	if way.y != 0:
		if _inside:
			if _list.step(way.y):
				_note()
				_mark()
				ticked.emit()
		elif _at + way.y in range(_groups.size()):
			_to_group(_at + way.y)
		return
	# A direction that is held down repeats. That must not go on into a value
	# after it led to the rows, nor race through the choices.
	if Pad.repeats:
		return
	if not _inside:
		if way.x > 0:
			_enter(true)
	elif _list.current() and _list.current().turn(way.x):
		update()
		ticked.emit()
	elif way.x < 0:
		_enter(false)


func press(action: String) -> void:
	match action:
		"menu": closed.emit()
		"back":
			if _inside:
				_enter(false)
			else:
				closed.emit()
		"accept":
			if _inside:
				_do(1)
			else:
				_enter(true)
		"page_left": _to_group(posmod(_at - 1, _groups.size()))
		"page_right": _to_group(posmod(_at + 1, _groups.size()))


func _enter(inside: bool) -> void:
	_inside = inside
	_note()
	_mark()
	if inside:
		_list.reveal_here()
	ticked.emit()


func _to_group(to: int) -> void:
	if to == _at:
		return
	_at = to
	_list.at = 0
	_list.scroll_to(0.0, false)
	_show_group()
	if _inside:
		_list.reveal_here(false)
	ticked.emit()


## The mouse is on a group. Up, down or to the left it opens at once. To the
## right the mouse is on its way to the rows of the one that is open, so that
## one stays until the mouse rests.
func _over_group(i: int) -> void:
	if i != _at and Mouse.heads_right():
		_rest.start()
		return
	_rest.stop()
	if i == _at and not _inside and not _resting:
		return
	_inside = false
	if i != _at:
		_to_group(i)
	else:
		_enter(false)


func _over_row(i: int) -> void:
	_rest.stop()
	if i == _list.at and _inside and not _resting:
		return
	_inside = true
	_list.at = i
	_note()
	_mark()
	ticked.emit()


## Straight to a row, wherever the player was.
func go_to(id: String, row := "") -> void:
	var to := _groups.find_custom(func(g: SettingsGroup) -> bool: return g.id == id)
	if to < 0:
		return
	_at = to
	_inside = true
	last_rows[id] = row
	_list.at = 0
	_show_group()
	_list.reveal_here(false)


func _tapped(by: int) -> void:
	_inside = true
	_note()
	_mark()
	_do(by)


func _do(by: int) -> void:
	var row := _list.current()
	if row == null or not row.act.is_valid():
		ticked.emit()
		return
	if not (by < 0 and row.turn(by)):
		row.press()
	update()
	picked.emit()


## The row the player is on now, for the next time.
func _note() -> void:
	last_group = group().id
	if _list.current():
		last_rows[group().id] = _list.current().id


# ---- how it looks


## Something may have changed by itself. Nothing is drawn again when it did not.
func update() -> void:
	if is_queued_for_deletion() or not is_inside_tree():
		return
	var rows := group().rows()
	if _look(rows) != _drawn:
		_draw_groups()
		_show_rows(rows)


func _look(rows: Array[SettingRow]) -> Array:
	return [rows.map(func(r: SettingRow) -> Array: return r.look()), _groups.map(func(g: SettingsGroup) -> Array: return [g.needs(), g.is_new()])]


func leave_room(wide: float) -> void:
	_room = wide
	if is_instance_valid(_title):
		_title.size.x = maxf(100, size.x - _title.position.x - EDGE - wide)


func refresh() -> void:
	if size.x <= 0 or not is_inside_tree():
		return
	for n in _frame.get_children():
		_frame.remove_child(n)
		n.queue_free()
	var name_ := Look.label("Settings", 30, 900)
	name_.position = Vector2(54, 36)
	_frame.add_child(name_)
	var left := EDGE + GROUPS + BETWEEN
	_title = Look.label("", 26, 900)
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.position = Vector2(left + PAD, 39)
	_frame.add_child(_title)
	leave_room(_room)
	_column = VBoxContainer.new()
	_column.position = Vector2(EDGE, TOP)
	_column.size.x = GROUPS
	_column.add_theme_constant_override("separation", 6)
	_column.mouse_filter = MOUSE_FILTER_IGNORE
	_frame.add_child(_column)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", Look.box(Look.c.panel, 40, 24))
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.position = Vector2(left, TOP)
	card.size = Vector2(size.x - left - EDGE, size.y - TOP - BELOW)
	_frame.add_child(card)
	var line := ColorRect.new()
	line.color = Look.c.well
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.position = Vector2(PAD, card.size.y - FOOT)
	line.size = Vector2(card.size.x - PAD * 2, 2)
	card.add_child(line)
	var sign_ := Look.icon("info", 24, Look.c.muted)
	sign_.position = Vector2(PAD + 20, card.size.y - FOOT + 2 + (FOOT - 2 - 24) / 2)
	sign_.size = Vector2(24, 24)
	card.add_child(sign_)
	_says = Look.label("", 17, 700, Look.c.muted)
	_says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_says.position = Vector2(PAD + 60, card.size.y - FOOT + 2)
	_says.size = Vector2(card.size.x - PAD * 2 - 60 - 18, FOOT - 2)
	card.add_child(_says)
	_list.position = Vector2(left + PAD, TOP + PAD)
	_list.size = Vector2(card.size.x - PAD * 2, card.size.y - PAD - FOOT - 6)
	_list.recolour()
	_show_group()


func _show_group() -> void:
	last_group = group().id
	_title.text = group().name
	_draw_groups()
	_show_rows(group().rows())


func _show_rows(rows: Array[SettingRow]) -> void:
	_drawn = _look(rows)
	_list.show_rows(rows, last_rows.get(group().id, ""))
	_mark()


func _draw_groups() -> void:
	for n in _column.get_children():
		_column.remove_child(n)
		n.queue_free()
	for i in _groups.size():
		_column.add_child(_group_row(i))


func _group_row(i: int) -> Control:
	var g := _groups[i]
	var ink: Color = Look.c.text if i == _at else Look.c.muted
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(Look.icon(g.icon, 28, ink))
	var text := Look.label(g.name, 19, 800, ink)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(text)
	if g.needs() > 0:
		row.add_child(SettingRowView.badge(str(g.needs())))
	elif g.is_new():
		row.add_child(SettingRowView.dot())
	var p := PanelContainer.new()
	p.custom_minimum_size.y = GROUP_TALL
	p.add_child(row)
	on_tap(p, func() -> void:
		_rest.stop()
		_inside = false
		if Mouse.in_use:
			# As A does: into its rows.
			Mouse.hover(_to_group.bind(i))
			_enter(true)
		elif i == _at:
			_enter(false)
		else:
			_to_group(i)
	, _over_group.bind(i))
	return p


## Where the player is: the ring is on a group or on a row. The group whose
## rows show keeps a bar while the player is in them.
func _mark() -> void:
	_list.is_here = _inside and not _resting
	for i in _column.get_child_count():
		var p := _column.get_child(i) as PanelContainer
		var on := i == _at and not _inside and not _resting
		var b := Look.row_box(on)
		b.content_margin_right = 14
		if i == _at and not on:
			b.bg_color = Look.c.panel
		p.add_theme_stylebox_override("panel", b)
		for n in p.get_children():
			if n is Bar:
				p.remove_child(n)
				n.queue_free()
		if i == _at and not on:
			p.add_child(Bar.new())
	var row := _list.current()
	_says.text = "Activity: what goes on in Uchii, and what needs you." if _resting else group().about if not _inside or row == null else row.says


class Bar:
	extends Control

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_style_box(Look.box(Look.c.accent, 3), Rect2(-12, (size.y - 22) / 2, 5, 22))
