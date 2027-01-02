class_name AccentLayer
extends Layer
## Picks the accent colour. The home screen behind it shows each one at once.

## Another colour is being tried.
signal tried

const DOT := 54.0
const BARS := {"hue": "Colour", "strength": "Strength", "brightness": "Brightness"}
const STEP := {"hue": 1.0 / 60, "strength": 0.05, "brightness": 0.05}

var _names: Array = Themes.ACCENTS.keys() + [Themes.CUSTOM]
var _at := 0
## 0 is the row of colours, the others are the bars of a custom one.
var _row := 0
var _custom := {}
var _dots: Array[Dot] = []
var _bars := {}
var _bar_rows: Array[PanelContainer] = []
var _title: Label


func _init() -> void:
	super()
	shows_home = true
	_at = maxi(0, _names.find(Themes.read("accent")))
	var c := Themes.custom()
	_custom = {"hue": c.h, "strength": c.s, "brightness": c.v}
	refresh()


func hints() -> Array:
	return [["back", "Cancel"], ["accept", "Use this"]]


func _is_custom() -> bool:
	return _names[_at] == Themes.CUSTOM


func _color() -> Color:
	return Color.from_hsv(_custom.hue, _custom.strength, _custom.brightness)


func move(way: Vector2i) -> void:
	if way.y != 0:
		var to := clampi(_row + way.y, 0, BARS.size() if _is_custom() else 0)
		if to != _row:
			_row = to
			_mark()
			ticked.emit()
	elif _row == 0:
		_choose(posmod(_at + way.x, _names.size()))
	else:
		var key: String = BARS.keys()[_row - 1]
		var to: float = _custom[key] + way.x * STEP[key]
		_set_bar(key, fposmod(to, 1.0) if key == "hue" else clampf(to, 0.0, 1.0))


func press(action: String) -> void:
	match action:
		"accept":
			if _is_custom():
				Themes.write("custom", "#" + _color().to_html(false))
			Themes.write("accent", _names[_at])
			_end()
		"back", "menu": _end()


func _end() -> void:
	Themes.trying = null
	closed.emit()


func _choose(to: int) -> void:
	if to == _at:
		return
	var other_form: bool = _is_custom() != (_names[to] == Themes.CUSTOM)
	_at = to
	_try()
	if other_form:
		refresh()
	ticked.emit()


func _go(to: int) -> void:
	if _row != 0:
		_row = 0
		_mark()
	_choose(to)


func _set_bar(key: String, to: float) -> void:
	_custom[key] = to
	_try()


func _try() -> void:
	if _is_custom():
		Themes.trying = _color()
	else:
		Themes.trying = _names[_at]
	tried.emit()
	_mark()


func refresh() -> void:
	_empty()
	_dots.clear()
	_bars.clear()
	_bar_rows.clear()
	# A tap beside the card cancels, like the button.
	var behind := Control.new()
	behind.set_anchors_preset(PRESET_FULL_RECT)
	behind.gui_input.connect(func(e: InputEvent) -> void:
		if clicked(e):
			_end())
	add_child(behind)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_TOP_WIDE)
	middle.offset_top = 16
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	var card := PanelContainer.new()
	var b := Look.box(Look.c.panel, 40, 24)
	b.set_content_margin_all(28)
	card.add_theme_stylebox_override("panel", b)
	card.custom_minimum_size.x = 760
	middle.add_child(card)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	card.add_child(list)
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 48
	list.add_child(head)
	head.add_child(Look.label("Accent colour", 28, 900))
	head.get_child(0).size_flags_horizontal = SIZE_EXPAND_FILL
	_title = Look.label("", 20, 800, Look.c.muted)
	head.add_child(_title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	list.add_child(row)
	for i in _names.size():
		var d := Dot.new()
		d.gui_input.connect(func(e: InputEvent) -> void:
			if clicked(e):
				_go(i)
				if Mouse.in_use:
					press("accept"))
		on_hover(d, _go.bind(i))
		_dots.append(d)
		row.add_child(d)
	if _is_custom():
		for key: String in BARS:
			list.add_child(_bar_row(key))
	_mark()


func _bar_row(key: String) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	var l := Look.label(BARS[key], 20)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(l)
	var bar := ColorBar.new()
	bar.dragged.connect(func(to: float) -> void:
		_row = BARS.keys().find(key) + 1
		_set_bar(key, to))
	row.add_child(bar)
	_bars[key] = bar
	var p := PanelContainer.new()
	p.custom_minimum_size.y = 58
	p.add_child(row)
	var at := _bar_rows.size() + 1
	on_hover(p, func() -> void:
		if _row != at:
			_row = at
			_mark())
	_bar_rows.append(p)
	return p


func _mark() -> void:
	_title.text = Themes.title(_names[_at])
	for i in _dots.size():
		var last: bool = _names[i] == Themes.CUSTOM
		_dots[i].show_as(_color() if last else Themes.ACCENTS[_names[i]][1 if Look.c.bg.get_luminance() < 0.5 else 0], i == _at, _row == 0, last)
	for i in _bar_rows.size():
		_bar_rows[i].add_theme_stylebox_override("panel", Look.row_box(_row == i + 1))
	for key: String in _bars:
		_bars[key].show_color(key, _custom)


class Dot:
	extends Control
	var _color: Color
	var _on := false
	var _here := false
	var _any := false
	## How large the colour is, for who has less room.
	var across := DOT

	func _init() -> void:
		custom_minimum_size = Vector2.ONE * (DOT + 18)

	## `on`: chosen. `here`: the player is on this row. `any`: any colour, drawn
	## as a wheel round the player's own.
	func show_as(color: Color, on: bool, here: bool, any: bool) -> void:
		_color = color
		_on = on
		_here = here
		_any = any
		queue_redraw()

	func _draw() -> void:
		var mid := size / 2
		var r := across / 2
		if _on:
			draw_arc(mid, r + 6, 0, TAU, 64, Color(Look.c.text, 1.0 if _here else 0.4), 4, true)
		if _any:
			for i in 36:
				draw_arc(mid, r - 4, TAU * i / 36, TAU * (i + 1.3) / 36, 4, Color.from_hsv(i / 36.0, 0.75, 0.95), 8, true)
			draw_circle(mid, r - 11, _color, true, -1.0, true)
		else:
			draw_circle(mid, r, _color, true, -1.0, true)


class ColorBar:
	extends Control
	signal dragged(to: float)
	var _key := ""
	var _custom := {}

	func _init() -> void:
		custom_minimum_size = Vector2(440, 34)
		# The row it is in gets the ring.
		mouse_filter = MOUSE_FILTER_PASS
		size_flags_vertical = SIZE_SHRINK_CENTER

	func show_color(key: String, custom: Dictionary) -> void:
		_key = key
		_custom = custom
		queue_redraw()

	func _at(share: float) -> Color:
		var c := _custom.duplicate()
		c[_key] = share
		if _key == "hue":
			return Color.from_hsv(share, 0.8, 0.95)
		return Color.from_hsv(c.hue, c.strength, c.brightness)

	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT) or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
			dragged.emit(clampf((e.position.x - 10) / (size.x - 20), 0.0, 0.999))
			accept_event()

	func _draw() -> void:
		var tall := 18.0
		var y := (size.y - tall) / 2
		var from := 10.0
		var wide := size.x - 20
		draw_circle(Vector2(from, size.y / 2), tall / 2, _at(0.0), true, -1.0, true)
		draw_circle(Vector2(from + wide, size.y / 2), tall / 2, _at(1.0), true, -1.0, true)
		for i in 60:
			draw_rect(Rect2(from + wide * i / 60, y, wide / 60 + 0.6, tall), _at((i + 0.5) / 60))
		var knob := Vector2(from + wide * _custom[_key], size.y / 2)
		draw_circle(knob, 15, Look.c.text, true, -1.0, true)
		draw_circle(knob, 12, Color.WHITE, true, -1.0, true)
		draw_circle(knob, 9, _at(_custom[_key]), true, -1.0, true)
