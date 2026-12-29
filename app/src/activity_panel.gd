class_name ActivityPanel
extends Layer
## What goes on and what came of it, at the side of the screen.

## Other rows, so other hints.
signal rebuilt

const TALL := 80.0

var _activity: Activity
## A Task or a Past for each row.
var _items: Array = []
var _rows: Array[PanelContainer] = []
var _at := 0
var _scroll: ScrollContainer
## When something was started again. Pressing twice must not stop it at once.
var _again_at := -1000


func _init(activity: Activity) -> void:
	super()
	_activity = activity
	activity.see()
	activity.changed.connect(_update)
	refresh()


func hints() -> Array:
	var does := _does(_items[_at]) if _at < _items.size() else ""
	return [["back", "Close"]] + ([["accept", does]] if does != "" else [])


static func _does(item: Variant) -> String:
	if item is Activity.Task:
		return "Stop" if item.stop.is_valid() else ""
	if not item.again.is_valid():
		return ""
	return "Go on" if item.how == "stopped" else "Try again"


func press(action: String) -> void:
	match action:
		"back", "quick": closed.emit()
		"accept":
			if _at < _items.size():
				ticked.emit()
				var item: Variant = _items[_at]
				if item is Activity.Task:
					if item.stop.is_valid() and Time.get_ticks_msec() - _again_at > 800:
						_activity.stop(item)
				else:
					_again_at = Time.get_ticks_msec()
					_activity.again(item)


func move(way: Vector2i) -> void:
	var to := clampi(_at + way.y, 0, maxi(0, _items.size() - 1))
	if to != _at:
		_at = to
		_mark()
		ticked.emit()


## Only the words and rings change while the rows stay the same, so that a tap
## is never lost.
func _update() -> void:
	if is_queued_for_deletion():
		return
	# It is on screen: nothing is missed.
	_activity.unseen = false
	if _activity.running + _activity.earlier != _items:
		refresh()
		rebuilt.emit()
		return
	for i in _items.size():
		if _items[i] is Activity.Task:
			_rows[i].find_child("Ring", true, false).value = _items[i].value
			_rows[i].find_child("Detail", true, false).text = _detail(_items[i])


static func _detail(item: Variant) -> String:
	if item is Activity.Past:
		return item.detail
	return item.far if item.about == "" else "%s, %s" % [item.about, item.far]


func refresh() -> void:
	var was: Variant = _items[_at] if _at < _items.size() else null
	_empty()
	_rows.clear()
	_items = []
	_items.append_array(_activity.running)
	_items.append_array(_activity.earlier)
	_dim(0.45)
	var list := _side_card(580)
	var head := Look.label("Activity", 28, 900)
	head.custom_minimum_size.y = 48
	list.add_child(head)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	list.add_child(_scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	_scroll.add_child(list)
	for i in _items.size():
		if i == 0 and _items[i] is Activity.Task:
			list.add_child(_heading("Now"))
		elif i == _activity.running.size():
			list.add_child(_heading("Earlier"))
		list.add_child(_row(i))
	if _items.is_empty():
		list.add_child(_heading("Nothing going on"))
	_at = maxi(0, _items.find(was)) if was in _items else clampi(_at, 0, maxi(0, _items.size() - 1))
	_mark()


func _heading(text: String) -> Control:
	var l := Look.label(text, 17, 800, Look.c.muted)
	var room := MarginContainer.new()
	room.mouse_filter = MOUSE_FILTER_IGNORE
	room.add_theme_constant_override("margin_left", 18)
	room.add_theme_constant_override("margin_top", 6)
	room.add_child(l)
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
	var detail := Look.label(_detail(item), 16, 700, Look.c.muted)
	detail.name = "Detail"
	if item is Activity.Past:
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.max_lines_visible = 4
	for l: Label in [Look.label(item.title, 19), detail]:
		l.clip_text = l.autowrap_mode == TextServer.AUTOWRAP_OFF
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.add_child(l)
	detail.visible = detail.text != ""
	row.add_child(words)
	if _does(item) != "":
		row.add_child(Look.label(_does(item), 17, 800, Look.c.muted))
	var p := PanelContainer.new()
	p.custom_minimum_size.y = TALL
	p.add_child(row)
	on_tap(p, func() -> void:
		_at = i
		_mark()
		press("accept"))
	_rows.append(p)
	return p


func _mark() -> void:
	for i in _rows.size():
		_rows[i].add_theme_stylebox_override("panel", Look.row_box(i == _at))
	if _at < _rows.size():
		_show.call_deferred()


func _show() -> void:
	if _at < _rows.size() and is_instance_valid(_rows[_at]) and _rows[_at].is_inside_tree():
		_scroll.ensure_control_visible(_rows[_at])
