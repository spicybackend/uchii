class_name QuickPanel
extends SidePanel
## Our own quick settings, at the side of the screen. The same handling as a
## menu; left and right change a value.

signal picked(id: String)

## How tall a row is. When not all fit, the list scrolls.
const TALLEST := 60.0
const LEAST := 50.0
const GAP := 4

var _system: SystemControl
var _battery: Array
var _with_steam: bool
var _over_game: bool
var _activity: Activity
var _tall := TALLEST
## Until the player moves, the panel starts at the top.
var _used := false
## The row that asks once more, because something can be lost, or "".
var _sure := ""
## What can be done to an emulator under the panel, see InGame.about.
var _game := {"rows": []}
## The slot for states, -1 when the emulator has none we can choose.
var slot := -1
## The picture of the game under the panel, or null, see DisplayPage. Its row
## takes the place of the emulator's menu, which is on that page then.
var display: DisplayChoice
var _ids: Array[String] = []


## `battery` as SystemStatus.power gives it. `with_steam`: offer Steam's own menus.
func _init(system: SystemControl, battery: Array, with_steam: bool, over_game := false, activity: Activity = null, game := {"rows": []}) -> void:
	super()
	_system = system
	_battery = battery
	_with_steam = with_steam
	_over_game = over_game
	_activity = activity
	_game = game
	if "slot" in _game.rows:
		slot = int(_game.slot)
	if _game.get("display") is Dictionary:
		display = DisplayChoice.from_words(_game.display)
	resized.connect(refresh)
	system.changed.connect(refresh)
	refresh()
	system.read()


func hints() -> Array:
	return [["back", "Close"], ["accept", "Choose"]]


func press(action: String) -> void:
	match action:
		"back", "quick": closed.emit()
		"accept": _pick()


func move(way: Vector2i) -> void:
	_used = true
	if way.y != 0:
		_go(clampi(_at + way.y, 0, _ids.size() - 1))
	else:
		_change(way.x)


func _go(to: int) -> void:
	_used = true
	if to != _at:
		_at = to
		if _sure != "":
			_sure = ""
			refresh()
		_mark()
		ticked.emit()


func _change(by: int) -> void:
	match _ids[_at]:
		"volume": _system.set_volume(snappedf(_system.volume, 0.05) + by * 0.05)
		"brightness": _system.set_brightness(snappedf(_system.brightness, 0.05) + by * 0.05)
		"power":
			var to := clampi(_system.powers.find(_system.power) + by, 0, _system.powers.size() - 1)
			if _system.powers[to] != _system.power:
				_system.set_power(_system.powers[to])
				ticked.emit()
		"slot": _set_slot(_stops()[clampi(_stops().find(slot) + by, 0, _stops().size() - 1)])


func _set_slot(to: int) -> void:
	if to != slot:
		slot = to
		_used = true
		refresh()
		ticked.emit()


## The slots, and before them the state from when the game was closed.
func _stops() -> Array:
	return ([InGame.CLOSED] if int(_game.get("closed", 0)) > 0 else []) + range(int(_game.slots[0]), int(_game.slots[1]) + 1)


## When the chosen slot was saved, see InGame.about.
func _saved() -> int:
	if slot == InGame.CLOSED:
		return int(_game.closed)
	return int(_game.saved[slot - int(_game.slots[0])]) if slot >= 0 else -1


func _pick() -> void:
	match _ids[_at]:
		"volume", "brightness": pass
		"power":
			var all := _system.powers
			_system.set_power(all[(all.find(_system.power) + 1) % all.size()])
			ticked.emit()
		"slot": _set_slot(_stops()[(_stops().find(slot) + 1) % _stops().size()])
		"save_close" when _game.get("closing") == "yes": picked.emit("save_close")
		"save_close", "close_game", "load", "restart", "undo":
			# An empty slot has nothing to go back to.
			if _ids[_at] == "load" and _saved() == 0:
				return
			if _sure == _ids[_at]:
				picked.emit(_sure)
			else:
				_sure = _ids[_at]
				_used = true
				refresh()
				ticked.emit()
		# Only the slots are for the player to save in.
		"save" when slot == InGame.CLOSED: pass
		_: picked.emit(_ids[_at])


func refresh() -> void:
	var far := _scroll.scroll_vertical if _scroll else 0
	_empty()
	_rows.clear()
	var list := _side_card()
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 48
	head.add_child(Look.label("Quick settings", 28, 900))
	head.get_child(0).size_flags_horizontal = SIZE_EXPAND_FILL
	if _battery[0] >= 0:
		head.add_child(Look.label("%d%%" % _battery[0], 20, 800, Look.c.muted))
	list.add_child(head)
	var items := []
	if _system.volume >= 0.0:
		items.append(["volume", "speaker-slash" if _system.muted else "speaker-high", "Volume", _system.volume])
	if _system.brightness >= 0.0:
		items.append(["brightness", "sun-dim", "Brightness", _system.brightness])
	if not _system.powers.is_empty() and not _over_game:
		items.append(["power", "lightning", "Power", SystemControl.POWER.get(_system.power, "Custom")])
	if _activity and not _activity.is_empty():
		items.append(["activity", "pulse", "Activity", _activity.summary()])
	if not _over_game:
		items.append(["settings", "gear-six", "Uchii settings", ""])
	# What belongs to the emulator stands apart.
	var parts := []
	var game_end := -1
	if not _game.rows.is_empty() or display:
		parts.append(items.size())
		items.append_array(_game_rows())
		game_end = items.size()
		parts.append(game_end)
	if _system.can_sleep:
		items.append(["sleep", "moon-stars", "Sleep", ""])
	if _over_game:
		items.append_array(_closing_rows())
	# And what belongs to a store, at the end.
	if _with_steam:
		parts.append(items.size())
		items.append(["steam", "steam-logo", "Steam menu", ""])
		items.append(["steam_quick", "sliders-horizontal", "Steam quick access", ""])
	# Values arrive a moment after the panel opens: stay on the same row.
	var was := _ids[_at] if _at < _ids.size() else ""
	_ids.clear()
	list = _scroll_list(list, GAP)
	var others := 14 * parts.size() + (_hint_tall() if _hint() != "" else 0.0) + GAP * (items.size() + parts.size() * 2)
	_tall = clampf((_room() - others) / items.size(), LEAST, TALLEST) if size.y > 0 else TALLEST
	for i in items.size():
		if i in parts:
			# After the last row that belongs to the emulator.
			if i == game_end and _hint() != "":
				list.add_child(_reminder())
			list.add_child(divider())
		_ids.append(items[i][0])
		list.add_child(_row(i, items[i]))
	_at = maxi(0, _ids.find(was)) if _used else 0
	_show_hints()
	_mark()
	_stay.call_deferred(far)


func _game_rows() -> Array:
	var out := []
	for what: String in _game.rows:
		match what:
			"slot": out.append(["slot", "stack", "Save slot", "When you closed it  ›" if slot == InGame.CLOSED else "‹  %d  ›" % slot])
			"save": out.append(["save", "floppy-disk", "Save state", "Choose a slot" if slot == InGame.CLOSED else ""])
			"load":
				var at := _saved()
				var when := "Empty" if at == 0 else InGame.ago(at, int(Time.get_unix_time_from_system())) if at > 0 else ""
				out.append(["load", "clock-counter-clockwise", "Sure? Unsaved progress is lost" if _sure == "load" else "Load state", "" if _sure == "load" else when])
			"undo": out.append(["undo", "arrow-elbow-left-up", "Sure? Unsaved progress is lost" if _sure == "undo" else "Undo load", ""])
			"fast": out.append(["fast", "fast-forward", "Fast forward", "On" if _game.fast else "Off"])
			"restart": out.append(["restart", "arrow-counter-clockwise", "Sure? Unsaved progress is lost" if _sure == "restart" else "Restart game", ""])
			"screen": out.append(["screen", "swap", "Swap TV and GamePad", ""])
			"menu" when display == null: out.append(["menu", "list", "%s menu" % _game.menu, ""])
	if display:
		out.append(["display", "monitor", "Display", display.summary()])
	return out


## Back from that page, with the ring where the player left.
func come_back() -> void:
	visible = true
	_used = true
	_at = maxi(0, _ids.find("display"))
	refresh()


## Two ways where the emulator can save the player's place, else one.
func _closing_rows() -> Array:
	if _game.get("closing") in ["yes", "maybe"]:
		return [
			["save_close", "floppy-disk", ClosingRows.maybe() if _sure == "save_close" else "Save and close", ""],
			["close_game", "x-circle", ClosingRows.lost() if _sure == "close_game" else "Close without saving", ""],
		]
	var asks := ClosingRows.closes(_game.closes) if _game.has("closes") else str(_game.get("advice", ClosingRows.lost()))
	return [["close_game", "x-circle", asks if _sure == "close_game" else "Close game", ""]]


## The buttons that do something in the game without this panel.
func _hint() -> String:
	return str(_game.get("hint", ""))


## Most fit in one line, and a low screen needs the room for the rows.
func _hint_tall() -> float:
	return 24.0 if _hint().length() <= 60 else 46.0


func _reminder() -> Control:
	var l := Look.label(_hint(), 15, 700, Look.c.muted)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, _hint_tall())
	# In line with what is in the rows.
	var room := MarginContainer.new()
	room.mouse_filter = MOUSE_FILTER_IGNORE
	room.add_theme_constant_override("margin_left", 18)
	room.add_child(l)
	return room


## Between two parts of a list.
static func divider() -> Control:
	var line := ColorRect.new()
	line.color = Color(Look.c.text, 0.12)
	line.custom_minimum_size.y = 2
	line.mouse_filter = MOUSE_FILTER_IGNORE
	var room := MarginContainer.new()
	room.mouse_filter = MOUSE_FILTER_IGNORE
	for side: String in ["top", "bottom", "left", "right"]:
		room.add_theme_constant_override("margin_" + side, 6 if side in ["top", "bottom"] else 18)
	room.add_child(line)
	return room


func _row(i: int, item: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(Look.icon(item[1], 28))
	var text := Look.label(item[2], 20)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	if item[0] == "close_game":
		# The title of a window can be as long as it likes.
		text.clip_text = true
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(text)
	if item[3] is float:
		var bar := SliderBar.new(item[3])
		row.add_child(bar)
		bar.dragged.connect(func(to: float) -> void:
			_at = i
			if item[0] == "volume":
				_system.set_volume(to)
			else:
				_system.set_brightness(to))
	elif item[3] != "":
		row.add_child(Look.label(item[3], 19, 700, Look.c.muted))
	if item[0] == "display":
		row.add_child(Look.icon("caret-right", 18, Look.c.muted))
	var p := PanelContainer.new()
	p.custom_minimum_size.y = _tall
	p.add_child(row)
	on_tap(p, func() -> void:
		var other := _at != i
		_at = i
		if other and _sure != "":
			_sure = ""
			refresh()
		_mark()
		_pick(), _go.bind(i))
	_rows.append(p)
	return p


func _mark() -> void:
	for i in _rows.size():
		_rows[i].add_theme_stylebox_override("panel", Look.row_box(i == _at))
	if not Mouse.hovering:
		_show_row.call_deferred()


class SliderBar:
	extends Control
	signal dragged(to: float)
	var _value: float

	func _init(value: float) -> void:
		_value = value
		custom_minimum_size = Vector2(190, 34)
		# The row it is in gets the ring.
		mouse_filter = MOUSE_FILTER_PASS
		size_flags_vertical = SIZE_SHRINK_CENTER

	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT) or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
			dragged.emit(clampf(e.position.x / size.x, 0.0, 1.0))
			accept_event()

	func _draw() -> void:
		var tall := 14.0
		var y := (size.y - tall) / 2
		draw_style_box(Look.box(Color(Look.c.text, 0.14), tall / 2), Rect2(0, y, size.x, tall))
		draw_style_box(Look.box(Look.c.accent, tall / 2), Rect2(0, y, maxf(tall, size.x * _value), tall))
