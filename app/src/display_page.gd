class_name DisplayPage
extends SidePanel
## The picture of the emulated game under the quick settings: what changes at
## once, what does from the next start, and for which games it is meant. It
## stands where they stand and is handled like them.

## Something changed. DisplayChoice.to_words has all of it.
signal changed
## As in QuickPanel: "menu", or "again" to save and start again.
signal picked(id: String)

const TALLEST := 56.0
const LEAST := 48.0
const GAP := 4
## Wide enough for a finger beside the value.
const ARROW := 24.0

var _choice: DisplayChoice
var _about: Dictionary
var _for_all := false
var _sure := false
var _tall := TALLEST
var _ids: Array[String] = []


## `about` is that of InGame.about.
func _init(choice: DisplayChoice, about: Dictionary) -> void:
	super()
	_choice = choice
	_about = about
	# Whoever set it for all games goes on with that.
	_for_all = choice.own.is_empty() and not choice.every.is_empty()
	resized.connect(refresh)
	refresh()


func hints() -> Array:
	return [["back", "Back"], ["accept", "Choose"]]


func press(action: String) -> void:
	match action:
		"back", "quick": closed.emit()
		"accept": _pick()


func move(way: Vector2i) -> void:
	if way.y != 0:
		_go(clampi(_at + way.y, 0, _ids.size() - 1))
	else:
		_step(way.x, false)


func _go(to: int) -> void:
	if to == _at:
		return
	_at = to
	_sure = false
	refresh()
	ticked.emit()


## `round_`: after the last one comes the first.
func _step(by: int, round_: bool) -> void:
	var id := _ids[_at]
	if id == "where":
		if round_ or (by > 0) != _for_all:
			_for_all = not _for_all
			refresh()
			ticked.emit()
		return
	var o := DisplayOptions.one(_choice.choice, id)
	if o.is_empty():
		return
	var was: Variant = _value(id)
	var to := DisplayOptions.next(_offered(o), was, by, round_)
	if to != was:
		_choice.choose(id, to, _for_all)
		_say_so()


func _pick() -> void:
	match _ids[_at]:
		"menu": picked.emit("menu")
		"again":
			if _about.get("closing") != "yes" and not _sure:
				_sure = true
				refresh()
				ticked.emit()
			else:
				picked.emit("again")
		"reset":
			if not _is_usual():
				_choice.reset(_for_all)
				_say_so()
		_: _step(1, true)


func _say_so() -> void:
	# It shows before the emulator is there: the game comes after it.
	for id: String in _choice.live:
		_choice.now[id] = _choice.value(id)
	refresh()
	changed.emit()
	ticked.emit()


func _is_usual() -> bool:
	return (_choice.every if _for_all else _choice.own).is_empty()


func _value(id: String) -> Variant:
	return _choice.now.get(id) if id in _choice.live and not _for_all else _choice.value(id, _for_all)


## What changes at once cannot go to a value there is no way to.
func _offered(o: Dictionary) -> Dictionary:
	if o.id not in _choice.live or Emulators.program_of(_choice.choice) == "retroarch":
		return o
	var program := Emulators.program_of(_choice.choice)
	var some := o.duplicate()
	some["values"] = o["values"].filter(func(v: Array) -> bool: return v[0] == _choice.now.get(o.id) or DisplayKeys.step(program, o.id, _choice.now.get(o.id), v[0]) != "")
	return some


func _can_start_again() -> bool:
	return _about.get("again") == true and _choice.waits()


func refresh() -> void:
	var was := _ids[_at] if _at < _ids.size() else ""
	var far := _scroll.scroll_vertical if _scroll else 0
	_empty()
	_rows.clear()
	_ids.clear()
	var list := _side_card()
	list.add_child(_head())
	var now := []
	var later := []
	for o in _choice.options():
		(now if o.id in _choice.live else later).append([o.id, o.icon, o.text, DisplayOptions.words(o, _value(o.id)), true])
	if _can_start_again():
		later.append(["again", "arrows-clockwise", ClosingRows.maybe() if _sure else "Save and start again now", "", false])
	var end := []
	if "menu" in _about.get("rows", []):
		end.append(["menu", "list", "%s menu" % _about.menu, "All settings", false])
	end.append(["where", "stack", "Use for", ("All %s games" % RomSystems.name_of(_choice.system)) if _for_all else "This game", true])
	end.append(["reset", "arrow-counter-clockwise", "Back to the usual settings", "In use" if _is_usual() else "", false])
	var parts := [now, later, end].filter(func(p: Array) -> bool: return not p.is_empty())
	var rows := now.size() + later.size() + end.size()
	for p: Array in [now, later, end]:
		_ids.append_array(p.map(func(r: Array) -> String: return r[0]))
	_at = clampi(_ids.find(was) if was in _ids else _at, 0, _ids.size() - 1)
	var says := _says()
	# The lines, the small title and the words below.
	var others := (14.0 + GAP) * (parts.size() - 1) + (26 if not later.is_empty() else 0) + 64 + GAP * rows
	_tall = clampf((_room() - others) / rows, LEAST, TALLEST) if size.y > 0 else TALLEST
	var page := list
	list = _scroll_list(list, GAP)
	var i := 0
	for p: Array in parts:
		if p != parts[0]:
			list.add_child(QuickPanel.divider())
		if is_same(p, later):
			list.add_child(_title("From the next start"))
		for r: Array in p:
			list.add_child(_row(i, r))
			i += 1
	page.add_child(_words(says))
	_show_hints()
	_mark()
	_stay.call_deferred(far)


func _head() -> Control:
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 48
	head.add_theme_constant_override("separation", 10)
	head.add_child(Look.icon("caret-left", 24, Look.c.muted))
	var title := Look.label("Display", 28, 900)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(Look.label(Emulators.ALL[Emulators.program_of(_choice.choice)].name, 20, 800, Look.c.muted))
	head.mouse_filter = MOUSE_FILTER_STOP
	head.gui_input.connect(func(e: InputEvent) -> void:
		if clicked(e):
			closed.emit())
	return head


func _title(text: String) -> Control:
	var room := MarginContainer.new()
	room.add_theme_constant_override("margin_left", 18)
	room.add_child(Look.label(text, 15, 800, Look.c.muted))
	return room


func _says() -> String:
	var id := _ids[_at]
	var where := RomSystems.name_of(_choice.system)
	match id:
		"menu" when _about.menu == "Cemu": return "Shows its menu at the top, for touch, trackpad or mouse. Choose this once more to hide it."
		"menu": return "Everything %s can do. What you set there counts until the next start." % _about.menu if not _choice.applied().is_empty() else "Everything %s can do." % _about.menu
		"where": return "Your changes now count for all %s games without a choice of their own." % where if _for_all else "Your changes count for this game only."
		"reset": return "Takes back what you chose for all %s games." % where if _for_all else "Takes back what you chose for this game."
		"again": return "Uchii saves your place, starts the game again with your changes, and goes on there."
	if _choice.why != "":
		return _choice.why
	var o := DisplayOptions.one(_choice.choice, id)
	var text := DisplayOptions.says(_choice.choice, o, _value(id))
	if WindowsEmulators.is_here() and id in _choice.live:
		text += " You see it when you close this."
	return text


func _words(text: String) -> Control:
	var room := MarginContainer.new()
	room.add_theme_constant_override("margin_left", 18)
	room.add_theme_constant_override("margin_right", 18)
	room.add_theme_constant_override("margin_bottom", 10)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	room.add_child(line)
	line.add_child(Look.icon("info", 22, Look.c.muted))
	var l := Look.label(text, 15, 700, Look.c.muted)
	l.name = "Says"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(300, 44)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(l)
	return room


## `[id, icon, text, value, whether left and right change it]`
func _row(i: int, item: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(Look.icon(item[1], 28))
	var text := Look.label(item[2], 20)
	row.add_child(text)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	var value := Look.label(item[3], 19, 700, Look.c.text if i == _at and item[4] else Look.c.muted)
	value.name = "Value"
	# A long name gives way, not what the row is about.
	var most := SIDE - 52 - 38 - 28 - 14 * 2 - _wide(item[2], 800, 20) - (2 * ARROW + 12 if item[4] else 18.0)
	value.custom_minimum_size.x = minf(_wide(item[3], 700, 19), most)
	value.clip_text = true
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if item[4]:
		var ends := HBoxContainer.new()
		ends.add_theme_constant_override("separation", 6)
		ends.mouse_filter = MOUSE_FILTER_IGNORE
		ends.add_child(_arrow(i, "caret-left", -1))
		ends.add_child(value)
		ends.add_child(_arrow(i, "caret-right", 1))
		row.add_child(ends)
	elif item[3] != "":
		row.add_child(value)
	if item[0] == "menu":
		row.add_child(Look.icon("caret-right", 18, Look.c.muted))
	var p := PanelContainer.new()
	p.custom_minimum_size.y = _tall
	p.add_child(row)
	on_tap(p, func() -> void:
		_at = i
		_pick(), _go.bind(i))
	_rows.append(p)
	return p


static func _wide(text: String, weight: int, size_: int) -> float:
	return ceilf(Look.font(weight).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x) + 1


## For a finger or the mouse: one step that way.
func _arrow(i: int, icon: String, by: int) -> Control:
	var a := MarginContainer.new()
	a.custom_minimum_size = Vector2(ARROW, _tall - 8)
	a.add_child(Look.icon(icon, 16, Look.c.text if i == _at else Look.c.muted))
	a.mouse_filter = MOUSE_FILTER_PASS
	a.gui_input.connect(func(e: InputEvent) -> void:
		if clicked(e):
			_at = i
			_step(by, false)
			a.accept_event())
	return a


func _mark() -> void:
	for i in _rows.size():
		_rows[i].add_theme_stylebox_override("panel", Look.row_box(i == _at))
