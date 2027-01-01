class_name SetupCard
extends SetupPlace
## A card with rows, as in the settings.

const PAD := Vector2(14, 16)

var list := SettingsList.new()
## The row whose page is open beside it, for a bar at its left.
var marks := "":
	set(to):
		marks = to
		_draw_bar()


## `rows` as SettingsGroup gives them.
func _init(id_: String, rows: Array[SettingRow], at: Rect2, radius := 34.0) -> void:
	super(id_)
	position = at.position
	size = at.size
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", Look.box(Look.c.panel, radius, 24))
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.size = at.size
	add_child(back)
	list.position = PAD
	list.size = at.size - PAD * 2
	add_child(list)
	list.show_rows(rows)
	list.entered.connect(func(i: int) -> void: entered.emit(list.rows[i].id))
	list.picked.connect(func(by: int) -> void:
		entered.emit(item())
		chosen.emit(by))


## How tall a card has to be for these rows.
static func tall(rows: Array[SettingRow]) -> float:
	var out := PAD.y * 2 - SettingsList.GAP
	for i in rows.size():
		out += SettingRowView.tall(rows[i]) + SettingsList.GAP
		if i > 0:
			out += SettingsList.APART if rows[i].apart else 8.0 if rows[i].kind == SettingRow.Kind.HEAD else 0.0
	return out


func item() -> String:
	return list.current().id if list.current() else ""


func be_on(what: String) -> void:
	for i in list.rows.size():
		if list.rows[i].id == what and list.rows[i].can_be_on():
			list.at = i
	mark()
	if not Mouse.hovering:
		list.reveal_here(false)


func come_in(from: Rect2, way: Vector2i) -> void:
	var can := range(list.rows.size()).filter(func(i: int) -> bool: return list.rows[i].can_be_on())
	if can.is_empty():
		return
	if way == Vector2i.DOWN:
		list.at = can[0]
	elif way == Vector2i.UP:
		list.at = can[-1]
	else:
		list.at = can[nearest(can.map(_place_of), from, way)]
	list.reveal_here(false)
	mark()


func _place_of(i: int) -> Rect2:
	var r := list.place_of(i)
	return Rect2(position + list.position + r.position - Vector2(0, list.scroll), r.size)


func spot() -> Rect2:
	return _place_of(list.at)


func step(way: Vector2i) -> bool:
	if way.y != 0:
		return list.step(way.y)
	if list.current() == null or list.current().kind != SettingRow.Kind.CHOICE or not list.current().act.is_valid():
		return false
	# A direction that is held down must not race through the choices.
	if not Pad.repeats:
		chosen.emit(way.x)
	return true


func press(by := 1) -> void:
	var row := list.current()
	if row == null or not row.act.is_valid():
		return
	if row.kind == SettingRow.Kind.CHOICE:
		row.turn(by)
	else:
		row.press()


func does() -> String:
	return list.current().does() if list.current() else ""


func can_be_in() -> bool:
	return list.rows.any(func(r: SettingRow) -> bool: return r.can_be_on())


func mark() -> void:
	list.is_here = is_here


func _draw_bar() -> void:
	for i in list.rows.size():
		if list.rows[i].id == marks:
			var bar := Panel.new()
			bar.mouse_filter = MOUSE_FILTER_IGNORE
			bar.add_theme_stylebox_override("panel", Look.box(Look.c.accent, 3))
			var r := _place_of(i)
			bar.position = r.position - position + Vector2(-8, 18)
			bar.size = Vector2(5, r.size.y - 36)
			add_child(bar)
