class_name KeyPad
extends Control
## Letters and numbers to pick with the controller or a finger.

signal typed(text: String)
signal erased

const COLS := 6
const KEYS := "abcdefghijklmnopqrstuvwxyz0123456789"
const KEY := Vector2(76, 58)
const GAP := 8.0

var _at := Vector2i.ZERO
var _keys := {}
var _active := true


func _init() -> void:
	custom_minimum_size = Vector2(COLS, 7) * (KEY + Vector2.ONE * GAP) - Vector2.ONE * GAP
	for i in KEYS.length():
		@warning_ignore("integer_division")
		_add(Vector2i(i % COLS, i / COLS), KEYS[i], 1)
	_add(Vector2i(0, 6), "Space", 3)
	_add(Vector2i(3, 6), "Delete", 3)
	_mark()


func use(on: bool) -> void:
	_active = on
	_mark()


## False when `way` leads out of the pad.
func move(way: Vector2i) -> bool:
	var to := _at + way
	if way.x != 0 and _at.y == 6:
		to.x = 3 if way.x > 0 and _at.x < 3 else 0 if way.x < 0 and _at.x >= 3 else -1 if way.x < 0 else COLS
	if to.x < 0 or to.x >= COLS or to.y < 0 or to.y > 6:
		return false
	_at = to
	_mark()
	return true


func press() -> void:
	_send(_cell(_at))


func _send(cell: Vector2i) -> void:
	if cell == Vector2i(0, 6):
		typed.emit(" ")
	elif cell == Vector2i(3, 6):
		erased.emit()
	else:
		typed.emit(KEYS[cell.y * COLS + cell.x])


func _cell(at: Vector2i) -> Vector2i:
	return at if at.y < 6 else Vector2i(0 if at.x < 3 else 3, 6)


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
	add_child(p)
	_keys[cell] = p


func _mark() -> void:
	for cell: Vector2i in _keys:
		var on := _active and cell == _cell(_at)
		var b := Look.box(Look.c.accent if on else Look.c.panel, 18)
		_keys[cell].add_theme_stylebox_override("panel", b)
		(_keys[cell].get_child(0) as Label).add_theme_color_override("font_color", Look.on_accent if on else Look.c.text)
