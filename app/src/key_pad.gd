class_name KeyPad
extends Control
## Letters and numbers to pick with the controller or a finger.

signal typed(text: String)
signal erased
## The mouse is on one of the keys.
signal hovered

const COLS := 6
const KEYS := "abcdefghijklmnopqrstuvwxyz0123456789"
const KEY := Vector2(76, 58)
const GAP := 8.0

var _letters := KEYS
var _cols := COLS
## The last row: space and delete.
var _last := 6
var _at := Vector2i.ZERO
var _keys := {}
var _active := true


func _init(letters := KEYS, cols := COLS) -> void:
	_letters = letters
	_cols = cols
	_last = ceili(letters.length() / float(cols))
	custom_minimum_size = Vector2(cols, _last + 1) * (KEY + Vector2.ONE * GAP) - Vector2.ONE * GAP
	for i in letters.length():
		@warning_ignore("integer_division")
		_add(Vector2i(i % cols, i / cols), letters[i], 1)
	_add(Vector2i(0, _last), "Space", _half())
	_add(Vector2i(_half(), _last), "Delete", _cols - _half())
	_mark()


func _half() -> int:
	@warning_ignore("integer_division")
	return _cols / 2


func use(on: bool) -> void:
	_active = on
	_mark()


## False when `way` leads out of the pad.
func move(way: Vector2i) -> bool:
	var to := _at + way
	if way.x != 0 and _at.y == _last:
		to.x = _half() if way.x > 0 and _at.x < _half() else 0 if way.x < 0 and _at.x >= _half() else -1 if way.x < 0 else _cols
	if to.x < 0 or to.x >= _cols or to.y < 0 or to.y > _last:
		return false
	if to.y < _last and to.y * _cols + to.x >= _letters.length():
		# The last letters do not fill their row.
		if way.x != 0:
			return false
		to.y = _last if way.y > 0 else to.y - 1
	_at = to
	_mark()
	return true


func press() -> void:
	_send(_cell(_at))


func _send(cell: Vector2i) -> void:
	if cell == Vector2i(0, _last):
		typed.emit(" ")
	elif cell == Vector2i(_half(), _last):
		erased.emit()
	else:
		typed.emit(_letters[cell.y * _cols + cell.x])


func _cell(at: Vector2i) -> Vector2i:
	return at if at.y < _last else Vector2i(0 if at.x < _half() else _half(), _last)


func _add(cell: Vector2i, text: String, wide: int) -> void:
	var p := PanelContainer.new()
	p.position = Vector2(cell) * (KEY + Vector2.ONE * GAP)
	p.size = Vector2(KEY.x * wide + GAP * (wide - 1), KEY.y)
	var l := Look.label(text, 24 if wide == 1 else 18, 800)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.gui_input.connect(func(e: InputEvent) -> void:
		if Layer.clicked(e):
			_send(cell))
	Layer.on_hover(p, func() -> void:
		if not _active or _cell(_at) != cell:
			_at = cell
			_mark()
		hovered.emit())
	add_child(p)
	_keys[cell] = p


func _mark() -> void:
	for cell: Vector2i in _keys:
		var on := _active and cell == _cell(_at)
		var b := Look.box(Look.c.accent if on else Look.c.panel, 18)
		_keys[cell].add_theme_stylebox_override("panel", b)
		(_keys[cell].get_child(0) as Label).add_theme_color_override("font_color", Look.on_accent if on else Look.c.text)
