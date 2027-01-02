class_name SettingRowView
extends PanelContainer
## Draws one row of the settings. Each kind looks different: a switch, a value
## between two arrows, an arrow to another page.

const TALL := 58.0
## With a second line.
const TALLER := 72.0
const HEAD := 34.0
## So wide is what stands at the end of a row, so that all values end at the
## same place.
const END := 18.0
const SWITCH := Vector2(52, 30)

var _row: SettingRow


func _init(row: SettingRow) -> void:
	_row = row
	mouse_filter = MOUSE_FILTER_IGNORE
	show_here(false)


static func tall(row: SettingRow) -> float:
	return HEAD if row.kind == SettingRow.Kind.HEAD else TALLER if row.below != "" else TALL


## `here`: the player is on it.
func show_here(here: bool) -> void:
	for n in get_children():
		remove_child(n)
		n.queue_free()
	if _row.kind == SettingRow.Kind.HEAD:
		var room := StyleBoxEmpty.new()
		room.content_margin_left = 18
		add_theme_stylebox_override("panel", room)
		add_child(Look.label(_row.text, 16, 800, Look.c.muted))
		return
	add_theme_stylebox_override("panel", Look.row_box(here))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(line)
	line.add_child(StatusPill.badge(_row.sign, 28) if _row.sign != "" else Look.icon(_row.icon, 28))
	line.add_child(_words())
	var ends := HBoxContainer.new()
	ends.add_theme_constant_override("separation", 10)
	ends.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_child(ends)
	_fill_end(ends, here)


func _words() -> Control:
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -2)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_child(Look.label(_row.text, 21))
	if _row.below != "":
		words.add_child(Look.label(_row.below, 16, 700, Look.c.muted))
	for l: Label in words.get_children():
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return words


func _fill_end(ends: HBoxContainer, here: bool) -> void:
	var is_choice := _row.kind == SettingRow.Kind.CHOICE
	if is_choice and here:
		ends.add_child(Look.icon("caret-left", END))
	if _row.value != "":
		var value := Look.label(_row.value, 19, 700, Look.c.text if is_choice and here else Look.c.muted)
		value.name = "Value"
		ends.add_child(value)
	if _row.needs > 0:
		ends.add_child(badge(_row.mark if _row.mark != "" else str(_row.needs)))
	elif _row.is_new:
		ends.add_child(dot())
	match _row.kind:
		SettingRow.Kind.SWITCH: ends.add_child(Switch.new(_row.on))
		SettingRow.Kind.TICK: ends.add_child(Look.icon("check-square" if _row.on else "square", 30, Look.c.line if _row.on else Look.c.muted))
		SettingRow.Kind.PAGE: ends.add_child(Look.icon("caret-right", END, Look.c.muted))
		SettingRow.Kind.CHOICE: ends.add_child(Look.icon("caret-right" if here else "caret-down", END, Look.c.text if here else Look.c.muted))
		_:
			var none := Control.new()
			none.custom_minimum_size.x = END
			none.mouse_filter = MOUSE_FILTER_IGNORE
			ends.add_child(none)


## Something waits for the player.
static func badge(text: String) -> Control:
	var l := Look.label(text, 15, 900, Look.INK)
	l.custom_minimum_size.x = 10
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var p := Look.pill([l], 26, Look.AMBER, 8, 8)
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.mouse_filter = MOUSE_FILTER_IGNORE
	return p


## Something is new.
static func dot() -> Control:
	var d := Panel.new()
	d.add_theme_stylebox_override("panel", Look.box(Look.AMBER, 6))
	d.custom_minimum_size = Vector2(12, 12)
	d.size_flags_vertical = SIZE_SHRINK_CENTER
	d.mouse_filter = MOUSE_FILTER_IGNORE
	return d


## On, it is full and its knob is large and at the right, so that nobody has to
## tell it by the colour.
class Switch:
	extends Control
	var _on := false

	func _init(on: bool) -> void:
		_on = on
		custom_minimum_size = SWITCH
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var back := Look.box(Look.c.accent if _on else Color(Look.c.well, 0.0), SWITCH.y / 2)
		if not _on:
			back.border_color = Look.c.muted
			back.set_border_width_all(2)
		draw_style_box(back, Rect2(Vector2.ZERO, SWITCH))
		draw_circle(Vector2(SWITCH.x - 15, 15) if _on else Vector2(15, 15), 11 if _on else 8, Look.on_accent if _on else Look.c.muted, true, -1.0, true)
