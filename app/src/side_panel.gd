class_name SidePanel
extends Layer
## A panel that slides in from the right and takes the whole height: quick
## settings, the picture of a game, Activity. What the buttons do stays at its
## foot, on its own colour, as a game behind it can be any. The rows between
## scroll when there are too many.

## How wide it is.
const SIDE := 480.0
const EDGE := 26.0
const FOOT := 68.0
## Free below the last row, so that its ring is clear of the foot.
const UNDER := 8
## How long it slides, in seconds.
const SLIDE := 0.16
const DIM := 0.45

## The panel itself, and what its rows are in.
var card: PanelContainer
var _scroll: TouchScroll
var _rows: Array[PanelContainer] = []
## Where the ring is.
var _at := 0
var _hints_row: HBoxContainer
var _shade: ColorRect
var _holder: Control
## How much of it is in sight, 0 to 1.
var _out := 1.0:
	set(to):
		_out = to
		_place()
var _slide: Tween


## Once, when it opens. Made anew while it still slides, it goes on.
func slide_in() -> void:
	if _slide:
		_slide.kill()
	_out = 0.0
	_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_property(self, "_out", 1.0, SLIDE)


func _place() -> void:
	if _holder == null:
		return
	var away := (1.0 - _out) * -card.offset_left
	_holder.offset_left = away
	_holder.offset_right = away
	_shade.modulate.a = _out


## Makes it, empty, and gives the list for what stands above the rows and below.
func _side_card(wide := SIDE) -> VBoxContainer:
	_shade = _dim(DIM)
	_holder = Control.new()
	_holder.set_anchors_preset(PRESET_FULL_RECT)
	_holder.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_holder)
	card = PanelContainer.new()
	var b := Look.box(Look.c.panel, 32, 24)
	b.corner_radius_top_right = 0
	b.corner_radius_bottom_right = 0
	b.content_margin_left = EDGE
	b.content_margin_right = EDGE
	b.content_margin_top = 22
	b.content_margin_bottom = 0
	card.add_theme_stylebox_override("panel", b)
	card.set_anchors_preset(PRESET_RIGHT_WIDE)
	card.offset_left = -wide
	_holder.add_child(card)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 0)
	card.add_child(all)
	var list := VBoxContainer.new()
	list.size_flags_vertical = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	all.add_child(list)
	all.add_child(_foot())
	_place()
	return list


func _foot() -> Control:
	var foot := VBoxContainer.new()
	foot.custom_minimum_size.y = FOOT
	foot.add_theme_constant_override("separation", 0)
	var line := ColorRect.new()
	line.color = Color(Look.c.text, 0.12)
	line.custom_minimum_size.y = 2
	line.mouse_filter = MOUSE_FILTER_IGNORE
	foot.add_child(line)
	_hints_row = HBoxContainer.new()
	_hints_row.size_flags_vertical = SIZE_EXPAND_FILL
	_hints_row.alignment = BoxContainer.ALIGNMENT_END
	_hints_row.add_theme_constant_override("separation", 26)
	foot.add_child(_hints_row)
	return foot


## After the rows are there, and when the ring is on one that does something else.
func _show_hints() -> void:
	for n in _hints_row.get_children():
		_hints_row.remove_child(n)
		n.queue_free()
	for h: Array in hints():
		var one := HBoxContainer.new()
		one.add_theme_constant_override("separation", 9)
		one.add_child(HintButton.new(h[0]))
		one.add_child(Look.label(h[1], 19, 800))
		one.gui_input.connect(func(e: InputEvent) -> void:
			if clicked(e):
				press(h[0]))
		_hints_row.add_child(one)


## The part of `list` that scrolls. Made again, it stands where it stood.
func _scroll_list(list: VBoxContainer, gap: int) -> VBoxContainer:
	_scroll = TouchScroll.new()
	# The fade lies over the list, so both are in one box.
	var both := MarginContainer.new()
	both.size_flags_vertical = SIZE_EXPAND_FILL
	both.mouse_filter = MOUSE_FILTER_IGNORE
	list.add_child(both)
	both.add_child(_scroll)
	both.add_child(MoreHere.new(_scroll))
	var inside := MarginContainer.new()
	inside.size_flags_horizontal = SIZE_EXPAND_FILL
	inside.mouse_filter = MOUSE_FILTER_IGNORE
	inside.add_theme_constant_override("margin_bottom", UNDER)
	_scroll.add_child(inside)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", gap)
	inside.add_child(rows)
	return rows


## What is left for the rows below a head of 48.
func _room() -> float:
	return size.y - 22 - 48 - 8 - FOOT - UNDER


## Brings the row with the ring into sight, clear of the fade, so the one after
## it peeks in. With the first comes what stands above it.
func _show_row() -> void:
	if _at >= _rows.size() or not is_instance_valid(_rows[_at]) or not _rows[_at].is_inside_tree():
		return
	var row := _rows[_at].get_global_rect()
	var from := row.position.y - _scroll.global_position.y + _scroll.scroll_vertical
	if _at == 0 or from - MoreHere.TALL < _scroll.scroll_vertical:
		_scroll.scroll_vertical = 0 if _at == 0 else int(from - MoreHere.TALL)
	elif from + row.size.y + MoreHere.TALL > _scroll.scroll_vertical + _scroll.size.y:
		_scroll.scroll_vertical = ceili(from + row.size.y + MoreHere.TALL - _scroll.size.y)


## Made again, the list stands where it stood, with the ring in sight.
func _stay(far: int) -> void:
	_scroll.scroll_vertical = far
	if not Mouse.in_use:
		_show_row()


## Fades the list out where it goes on, above or below.
class MoreHere:
	extends Control
	const TALL := 46.0
	var _bar: VScrollBar

	func _init(of: ScrollContainer) -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		_bar = of.get_v_scroll_bar()
		_bar.changed.connect(queue_redraw)
		_bar.value_changed.connect(func(_to: float) -> void: queue_redraw())

	## `[above, below]`
	func there() -> Array[bool]:
		return [_bar.value > 1.0, _bar.value + _bar.page < _bar.max_value - 1.0]

	func _draw() -> void:
		var is_there := there()
		if is_there[0]:
			_fade(0.0, TALL)
		if is_there[1]:
			_fade(size.y, size.y - TALL)

	func _fade(from: float, to: float) -> void:
		var full: Color = Look.c.panel
		var none := Color(full, 0.0)
		draw_polygon([Vector2(0, from), Vector2(size.x, from), Vector2(size.x, to), Vector2(0, to)], [full, full, none, none])
