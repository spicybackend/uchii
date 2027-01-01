class_name ActivityPanel
extends Layer
## What needs the player, what goes on and what came of it, at the side of the
## screen.

## Other rows, so other hints.
signal rebuilt

const TALL := 72.0


## The row that stops the many games of an opened line.
class Stopper:
	var task: Activity.Task

	func _init(of: Activity.Task) -> void:
		task = of


var _activity: Activity
## A Need, a Task, a Stopper or a Past for each row.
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
## The ids of the lines about many games that the player opened.
var _open := {}
## What is inside of those: `{ id: the box with it }`.
var _boxes := {}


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
	var does := _word(_items[_at]) if _at < _items.size() else ""
	return [["back", "Close"]] + ([["accept", does]] if does != "" else [])


func press(action: String) -> void:
	match action:
		"back", "quick": closed.emit()
		"accept":
			if _at < _items.size():
				_act(_items[_at])


## What A does there. A line about many games opens, and has its stop inside.
func _word(item: Variant) -> String:
	if item is Stopper:
		return Activity.word(item.task)
	if item is Activity.Task and item.many:
		return "Hide details" if _open.has(item.id) else "Details"
	return Activity.word(item)


func _act(item: Variant) -> void:
	if item is Activity.Task and item.many:
		ticked.emit()
		if not _open.erase(item.id):
			_open[item.id] = true
		_update()
		return
	var stops := item is Activity.Task or item is Stopper
	if _word(item) == "" or (stops and Time.get_ticks_msec() - _again_at < 800):
		return
	ticked.emit()
	if not stops:
		_again_at = Time.get_ticks_msec()
	_activity.act(item.task if item is Stopper else item)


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
		if _items[i] is Stopper:
			_fill_box(_items[i].task)
			continue
		if _items[i] is Activity.Task:
			_rows[i].find_child("Ring", true, false).value = _items[i].value
		_rows[i].find_child("Title", true, false).text = _items[i].title
		_rows[i].find_child("Detail", true, false).text = _detail(_items[i])


func _all() -> Array:
	var out: Array = []
	out.append_array(_activity.needs)
	for task in _activity.running:
		out.append(task)
		if task.many and _open.has(task.id):
			out.append(Stopper.new(task))
	out.append_array(_activity.earlier)
	return out


## Which row an item is, and what can be done there. Needs are made anew each
## time, so they go by their name.
func _kind(item: Variant) -> Array:
	if item is Stopper:
		return ["stop/" + item.task.id, _word(item)]
	return [item.id if item is Activity.Need else str(item.get_instance_id()), _word(item)]


static func _detail(item: Variant) -> String:
	return Activity.detail(item, int(Time.get_unix_time_from_system()), int(Time.get_time_zone_from_system().bias) * 60)


func refresh() -> void:
	var was: Variant = _made[_at][0] if _at < _made.size() else null
	_kept = _scroll.scroll_vertical if _scroll and Mouse.in_use else -1
	_empty()
	_rows.clear()
	_boxes.clear()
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
		if _items[i] is Stopper:
			# It is in the box of the row above.
			continue
		var now := "Needs you" if _items[i] is Activity.Need else "Now" if _items[i] is Activity.Task else "Earlier"
		if now != part:
			list.add_child(_inset(Look.label(now, 17, 800, Look.c.muted), 0 if part == "" else 12))
			part = now
		if i + 1 < _items.size() and _items[i + 1] is Stopper:
			list.add_child(_opened(i))
		else:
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


## A line about many games with what is inside.
func _opened(i: int) -> Control:
	var t: Activity.Task = _items[i]
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 0)
	all.mouse_filter = MOUSE_FILTER_IGNORE
	all.add_child(_row(i))
	var inside := VBoxContainer.new()
	inside.mouse_filter = MOUSE_FILTER_IGNORE
	inside.add_theme_constant_override("separation", 14)
	var one := VBoxContainer.new()
	one.name = "One"
	one.mouse_filter = MOUSE_FILTER_IGNORE
	one.add_theme_constant_override("separation", 6)
	one.add_child(_pair("OneTitle", 17, Look.c.text, "OneFar", 16))
	var line := ProgressLine.new(t.many.value)
	line.name = "OneLine"
	one.add_child(line)
	one.add_child(_line("OneDetail", 16, 700, Look.c.muted))
	inside.add_child(one)
	var after := HBoxContainer.new()
	after.name = "After"
	after.mouse_filter = MOUSE_FILTER_IGNORE
	after.add_theme_constant_override("separation", 8)
	after.add_child(Look.label("Next", 16))
	var names := _line("AfterNames", 16, 700, Look.c.muted)
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	after.add_child(names)
	inside.add_child(after)
	# In line with the words of the row, not with its ring.
	var room := MarginContainer.new()
	room.name = "Room"
	room.mouse_filter = MOUSE_FILTER_IGNORE
	for side: Array in [["left", 66], ["right", 20], ["top", 12], ["bottom", 10]]:
		room.add_theme_constant_override("margin_" + side[0], side[1])
	room.add_child(inside)
	all.add_child(room)
	all.add_child(_row(i + 1))
	var box := PanelContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", Look.box(Look.c.bg, 22))
	box.add_child(all)
	_boxes[t.id] = box
	_fill_box(t)
	return box


## One line of words that is cut off when it is too long.
func _line(id: String, size_: int, weight: int, color: Color) -> Label:
	var l := Look.label("", size_, weight, color)
	l.name = id
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


func _pair(id: String, size_: int, color: Color, other: String, other_size: int) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	var l := _line(id, size_, 800, color)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(l)
	var r := Look.label("", other_size, 700, Look.c.muted)
	r.name = other
	row.add_child(r)
	return row


func _fill_box(t: Activity.Task) -> void:
	var box: Control = _boxes[t.id]
	var part := func(id: String) -> Control: return box.find_child(id, true, false)
	part.call("One").visible = t.many.title != ""
	part.call("After").visible = t.many.next != ""
	part.call("Room").visible = t.many.title != "" or t.many.next != ""
	part.call("OneTitle").text = t.many.title
	part.call("OneFar").text = "%d%%" % int(t.many.value * 100)
	part.call("OneLine").value = t.many.value
	part.call("OneDetail").text = t.many.detail
	part.call("AfterNames").text = t.many.next


func _row(i: int) -> Control:
	var item: Variant = _items[i]
	var stops: bool = item is Stopper
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	if item is Activity.Task:
		var ring := ProgressRing.new(32, item.value)
		ring.name = "Ring"
		row.add_child(ring)
	elif stops:
		var sign_ := Look.icon("x", 26)
		sign_.custom_minimum_size.x = 32
		row.add_child(sign_)
	else:
		row.add_child(StatusPill.badge(item.how, 32))
	var words := VBoxContainer.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	var title := Look.label(item.task.many.stop_title if stops else item.title, 19)
	title.name = "Title"
	var detail := Look.label(item.task.many.stop_detail if stops else _detail(item), 16, 700, Look.c.muted)
	detail.name = "Detail"
	# What counts along stays one line. The rest has to be read to its end.
	if not item is Activity.Task and not stops:
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.max_lines_visible = 2
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.max_lines_visible = 5
	for l: Label in [title, detail]:
		l.clip_text = l.autowrap_mode == TextServer.AUTOWRAP_OFF
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.add_child(l)
	detail.visible = detail.text != ""
	row.add_child(words)
	if item is Activity.Task and item.many:
		var arrow := Look.icon("caret-down", 20, Look.c.muted)
		arrow.flip_v = _open.has(item.id)
		row.add_child(arrow)
	elif not stops and Activity.word(item) != "":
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
