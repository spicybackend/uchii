class_name ListRowView
extends PanelContainer
## Draws one ListRow: a small picture, two lines, and what is notable at the
## end.

const TALL := 76.0
const PICTURE := 54.0
## Of a list as narrow as this, only the values stay at the end.
const NARROW := 560.0

var row: ListRow
## Its picture came, or there is none to wait for.
var has_picture := false

var _picture: RoundedPicture
var _ring: ProgressRing
var _value: Label


func _init(row_: ListRow, here: bool, wide: float) -> void:
	row = row_
	mouse_filter = MOUSE_FILTER_IGNORE
	show_here(here)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(line)
	line.add_child(_front())
	line.add_child(_words())
	if row.note != "" and wide > NARROW:
		line.add_child(Look.label(row.note, 16, 800, Look.c.muted))
	if row.value != "":
		_value = Look.label(row.value, 18, 800)
		if row.value_icon != "":
			var both := HBoxContainer.new()
			both.add_theme_constant_override("separation", 6)
			both.mouse_filter = MOUSE_FILTER_IGNORE
			both.add_child(Look.icon(row.value_icon, 22, Look.c.muted))
			both.add_child(_value)
			line.add_child(both)
		else:
			line.add_child(_value)
	if row.progress >= 0.0:
		_ring = ProgressRing.new(26, row.progress)
		line.add_child(_ring)
	for mark in row.marks:
		line.add_child(Look.icon(mark, 26, Look.c.muted))


## `here`: the player is on it.
func show_here(here: bool) -> void:
	add_theme_stylebox_override("panel", Look.row_box(here))


func _front() -> Control:
	var back := Panel.new()
	back.custom_minimum_size = Vector2.ONE * PICTURE
	back.size_flags_vertical = SIZE_SHRINK_CENTER
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(SystemPicture.tint(row.system) if row.system != "" else Look.c.well, 13))
	if row.system != "":
		var shape := SystemPicture.new(row.system, false)
		shape.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		back.add_child(shape)
	elif row.icon != "":
		var i := Look.icon(row.icon, 28, Look.c.muted)
		i.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_MINSIZE)
		back.add_child(i)
	_picture = RoundedPicture.new(13)
	_picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	back.add_child(_picture)
	return back


func show_picture(t: Texture2D) -> void:
	has_picture = true
	_picture.texture = t
	# Its corners would show round those of the picture.
	(_picture.get_parent() as Panel).self_modulate.a = 0.0 if t else 1.0
	for n: Control in _picture.get_parent().get_children():
		n.visible = n == _picture or t == null


func show_progress(r: ListRow) -> void:
	row = r
	if _ring and _ring.value != r.progress:
		_ring.value = r.progress
	if _value:
		_value.text = r.value


func _words() -> Control:
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -2)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_child(Look.label(row.title, 20))
	if row.below != "":
		words.add_child(Look.label(row.below, 16, 700, Look.c.muted))
	for l: Label in words.get_children():
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return words
