class_name ActivityPanel
extends Layer
## What needs the player, what goes on and what came of it, at the side of the
## screen.

## Other rows, so other hints.
signal rebuilt

const TALL := 72.0

var _activity: Activity
## A Need, a Task or a Past for each row.
var _items: Array = []
## What the rows were made for, to see whether they still fit.
var _made := []
var _rows: Array[PanelContainer] = []
var _at := 0
var _scroll: ScrollContainer
## How far it was scrolled when it was made again under the mouse, else -1.
var _kept := -1
## When something was started again. Pressing twice must not stop it at once.
var _again_at := -1000


func _init(activity: Activity) -> void:
	super()
	_activity = activity
	activity.see()
	activity.is_open = true
	activity.changed.connect(_update)
	refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_activity):
		_activity.is_open = false


func hints() -> Array:
	var does := Activity.word(_items[_at]) if _at < _items.size() else ""
	return [["back", "Close"]] + ([["accept", does]] if does != "" else [])


func press(action: String) -> void:
	match action:
		"back", "quick": closed.emit()
		"accept":
			if _at < _items.size():
				_act(_items[_at])


func _act(item: Variant) -> void:
	if Activity.word(item) == "" or (item is Activity.Task and Time.get_ticks_msec() - _again_at < 800):
		return
	ticked.emit()
	if not item is Activity.Task:
		_again_at = Time.get_ticks_msec()
	_activity.act(item)


func move(way: Vector2i) -> void:
	_go(clampi(_at + way.y, 0, maxi(0, _items.size() - 1)))


func _go(to: int) -> void:
	if to != _at:
		_at = to
		_mark()
		ticked.emit()


## Only the words and rings change while the rows stay the same, so that a tap
## is never lost.
func _update() -> void:
	if is_queued_for_deletion():
		return
	var now := _all()
	if now.map(_kind) != _made:
		refresh()
		rebuilt.emit()
		return
	_items = now
	for i in _items.size():
		if _items[i] is Activity.Task:
			_rows[i].find_child("Ring", true, false).value = _items[i].value
		_rows[i].find_child("Title", true, false).text = _items[i].title
		_rows[i].find_child("Detail", true, false).text = _detail(_items[i])


func _all() -> Array:
	var out: Array = []
	out.append_array(_activity.needs)
	out.append_array(_activity.running)
	out.append_array(_activity.earlier)
	return out


## Which row an item is, and what can be done there. Needs are made anew each
## time, so they go by their name.
static func _kind(item: Variant) -> Array:
	return [item.id if item is Activity.Need else str(item.get_instance_id()), Activity.word(item)]


static func _detail(item: Variant) -> String:
	return Activity.detail(item, int(Time.get_unix_time_from_system()), int(Time.get_time_zone_from_system().bias) * 60)


func refresh() -> void:
	var was: Variant = _made[_at][0] if _at < _made.size() else null
	_kept = _scroll.scroll_vertical if _scroll and Mouse.in_use else -1
	_empty()
	_rows.clear()
	_items = _all()
	_made = _items.map(_kind)
	_dim(0.45)
	var list := _side_card(580)
	var head := Look.label("Activity", 28, 900)
	head.custom_minimum_size.y = 44
	# In line with what is in the rows.
	list.add_child(_inset(head, 0))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	list.add_child(_scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	_scroll.add_child(list)
	var part := ""
	for i in _items.size():
		var now := "Needs you" if _items[i] is Activity.Need else "Now" if _items[i] is Activity.Task else "Earlier"
		if now != part:
			list.add_child(_inset(Look.label(now, 17, 800, Look.c.muted), 0 if part == "" else 12))
			part = now
		list.add_child(_row(i))
	if _items.is_empty():
		list.add_child(_inset(Look.label("Nothing going on", 17, 800, Look.c.muted), 0))
	var ids := _made.map(func(m: Array) -> String: return m[0])
	_at = ids.find(was) if was in ids else clampi(_at, 0, maxi(0, _items.size() - 1))
	_mark()


func _inset(what: Control, above: int) -> Control:
	var room := MarginContainer.new()
	room.mouse_filter = MOUSE_FILTER_IGNORE
	room.add_theme_constant_override("margin_left", 18)
	room.add_theme_constant_override("margin_top", above)
	room.add_child(what)
	return room


func _row(i: int) -> Control:
	var item: Variant = _items[i]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	if item is Activity.Task:
		var ring := ProgressRing.new(32, item.value)
		ring.name = "Ring"
		row.add_child(ring)
	else:
		row.add_child(StatusPill.badge(item.how, 32))
	var words := VBoxContainer.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	var title := Look.label(item.title, 19)
	title.name = "Title"
	var detail := Look.label(_detail(item), 16, 700, Look.c.muted)
	detail.name = "Detail"
	# What counts along stays one line. The rest has to be read to its end.
	if not item is Activity.Task:
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.max_lines_visible = 2
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.max_lines_visible = 4
	for l: Label in [title, detail]:
		l.clip_text = l.autowrap_mode == TextServer.AUTOWRAP_OFF
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.add_child(l)
	detail.visible = detail.text != ""
	row.add_child(words)
	if Activity.word(item) != "":
		var does := Look.label(Activity.word(item), 17, 800, Look.c.muted)
		does.name = "Does"
		row.add_child(does)
	var p := PanelContainer.new()
	p.custom_minimum_size.y = TALL
	p.add_child(row)
	on_tap(p, func() -> void:
		_at = i
		_mark()
		press("accept"), _go.bind(i))
	_rows.append(p)
	return p


func _mark() -> void:
	for i in _rows.size():
		var box := Look.row_box(i == _at)
		# Two lines or more need air, and as much with the ring as without, or the
		# rows below would jump.
		box.content_margin_top = 13
		box.content_margin_bottom = 15
		_rows[i].add_theme_stylebox_override("panel", box)
		var does := _rows[i].find_child("Does", true, false) as Label
		if does:
			does.add_theme_color_override("font_color", Look.c.text if i == _at else Look.c.muted)
	if _at < _rows.size() and not Mouse.hovering:
		_show.call_deferred()


func _show() -> void:
	if _kept >= 0:
		_scroll.scroll_vertical = _kept
		_kept = -1
	elif _at < _rows.size() and is_instance_valid(_rows[_at]) and _rows[_at].is_inside_tree():
		# With the first row its heading comes back too.
		if _at == 0:
			_scroll.scroll_vertical = 0
		else:
			_scroll.ensure_control_visible(_rows[_at])
