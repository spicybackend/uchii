class_name SettingsList
extends DragList
## The rows of one group of settings, and which of them the player is on.

## A tap on a row. `by` is -1 on the arrow to the left of a value.
signal picked(by: int)
## The mouse is on this row.
signal entered(row: int)

const GAP := 4.0
const APART := 20.0
## Wide enough for a finger, around the arrow to the left of a value.
const ARROW := 52.0

var rows: Array[SettingRow] = []
var at := 0
## The player is in here, not in the groups.
var is_here := false:
	set(on):
		is_here = on
		_mark()

var _views: Array[SettingRowView] = []
var _tops: Array[float] = []
## Where the mouse clicked an arrow to the left, for as long as it stays there.
## The arrow itself moves when the next value is shorter or longer.
var _held_left := Vector2.INF


func _init() -> void:
	super()
	tapped.connect(_on_tap)
	hovered.connect(_on_hover)
	resized.connect(_place)


## Shows other rows, or the same ones after a change. `on`: the row to be on.
## When it is gone, the one that took its place.
func show_rows(all: Array[SettingRow], on := "") -> void:
	rows = all
	for v in _views:
		strip.remove_child(v)
		v.queue_free()
	_views.clear()
	_tops.clear()
	var y := 0.0
	for i in rows.size():
		if rows[i].apart and i > 0:
			y += APART
		elif rows[i].kind == SettingRow.Kind.HEAD and i > 0:
			y += 8
		_tops.append(y)
		var v := SettingRowView.new(rows[i])
		strip.add_child(v)
		_views.append(v)
		y += SettingRowView.tall(rows[i]) + GAP
	at = _find(on)
	set_tall(maxf(0.0, y - GAP))
	_place()
	_mark()


func _find(id: String) -> int:
	for i in rows.size():
		if rows[i].can_be_on() and rows[i].id == id:
			return i
	var from := clampi(at, 0, maxi(0, rows.size() - 1))
	for i: int in range(from, rows.size()) + range(from - 1, -1, -1):
		if rows[i].can_be_on():
			return i
	return 0


func _place() -> void:
	for i in _views.size():
		_views[i].position = Vector2(0, _tops[i])
		_views[i].size = Vector2(size.x, SettingRowView.tall(rows[i]))


func _mark() -> void:
	for i in _views.size():
		_views[i].show_here(is_here and i == at)


func current() -> SettingRow:
	return rows[at] if at < rows.size() else null


func is_first() -> bool:
	return not range(at).any(func(i: int) -> bool: return rows[i].can_be_on())


## To the next row that way. False when there is none.
func step(by: int) -> bool:
	var to := at + by
	while to >= 0 and to < rows.size() and not rows[to].can_be_on():
		to += by
	if to < 0 or to >= rows.size():
		return false
	at = to
	_mark()
	reveal_here()
	return true


## Brings the row the player is on into sight, the first one with its heading.
func reveal_here(smooth := true) -> void:
	if at < _tops.size():
		reveal(0.0 if is_first() else _tops[at], _tops[at] + SettingRowView.tall(rows[at]), smooth)


## Where a row is on the list.
func place_of(i: int) -> Rect2:
	return Rect2(0, _tops[i], size.x, SettingRowView.tall(rows[i]))


func _row_at(place: Vector2) -> int:
	for i in rows.size():
		if rows[i].can_be_on() and place_of(i).has_point(place):
			return i
	return -1


func _on_hover(place: Vector2) -> void:
	_held_left = Vector2.INF
	if _row_at(place) >= 0:
		entered.emit(_row_at(place))


func _on_tap(place: Vector2) -> void:
	var i := _row_at(place)
	if i < 0:
		return
	# The arrow only shows on the row the player is on.
	var is_left := is_here and at == i and (_is_left(i, place.x) or (Mouse.in_use and place.distance_to(_held_left) < Mouse.STIR))
	_held_left = place if is_left else Vector2.INF
	at = i
	picked.emit(-1 if is_left else 1)


func _is_left(i: int, x: float) -> bool:
	var value := _views[i].find_child("Value", true, false) as Control
	if value == null or rows[i].kind != SettingRow.Kind.CHOICE:
		return false
	return absf(value.global_position.x - global_position.x - 19 - x) < ARROW / 2
