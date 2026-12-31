class_name GroupList
extends DragList
## The groups beside a long list, with how much is in each. There can be more
## than fit on the screen.

signal picked(i: int)
signal entered(i: int)

const TALL := 54.0
const STEP := TALL + 4.0
const PEEK := 20.0

var at := 0

var _rows: Array[PanelContainer] = []
var _inks: Array = []


func _init() -> void:
	behind = "bg"
	super()
	tapped.connect(func(place: Vector2) -> void:
		if _row_at(place) >= 0:
			picked.emit(_row_at(place)))
	hovered.connect(func(place: Vector2) -> void:
		if _row_at(place) >= 0:
			entered.emit(_row_at(place)))


## The height for the groups in a place this tall: when more follow, the arrow
## that says so stands below the last name.
static func fit(n: int, tall: float) -> float:
	return tall if n * STEP - 4.0 <= tall else floorf((tall - PEEK) / STEP) * STEP + PEEK


func show_groups(all: Array[GameShelf.Group]) -> void:
	for r in _rows:
		strip.remove_child(r)
		r.queue_free()
	_rows.clear()
	_inks.clear()
	for i in all.size():
		var r := _row(all[i])
		r.position = Vector2(0, i * STEP)
		r.size = Vector2(size.x, TALL)
		strip.add_child(r)
		_rows.append(r)
	set_tall(maxf(0.0, all.size() * STEP - 4.0))


func _row(g: GameShelf.Group) -> PanelContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	if g.system != "":
		var shape := SystemPicture.new(g.system, false)
		shape.custom_minimum_size = Vector2.ONE * 32
		shape.size_flags_vertical = SIZE_SHRINK_CENTER
		line.add_child(shape)
	else:
		var i := Look.icon(g.icon, 28)
		i.custom_minimum_size.x = 32
		line.add_child(i)
	var number := str(g.count) if g.count != GameShelf.Group.UNKNOWN else ""
	var font := Look.font(800)
	var room := size.x - 38 - 32 - 24 - font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var text := Look.label(g.name if font.get_string_size(g.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x <= room else g.short, 19)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.clip_text = true
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(text)
	line.add_child(Look.label(number, 17, 700, Look.c.muted))
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(line)
	_inks.append(text)
	return p


## `is_here`: the player is on the groups. The one that is open keeps a bar
## while they are in its rows.
func mark(is_here: bool) -> void:
	for i in _rows.size():
		var on := i == at and is_here
		var b := Look.row_box(on)
		if i == at and not on:
			b.bg_color = Look.c.panel
		_rows[i].add_theme_stylebox_override("panel", b)
		_inks[i].add_theme_color_override("font_color", Look.c.text if i == at else Look.c.muted)
		for n in _rows[i].get_children():
			if n is SettingsPage.Bar:
				_rows[i].remove_child(n)
				n.queue_free()
		if i == at and not on:
			_rows[i].add_child(SettingsPage.Bar.new())


func reveal_here(smooth := true) -> void:
	reveal(at * STEP, at * STEP + TALL, smooth)


func _row_at(place: Vector2) -> int:
	var i := floori(place.y / STEP)
	return i if i >= 0 and i < _rows.size() else -1
