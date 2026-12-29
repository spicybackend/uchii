class_name CommandLayer
extends Layer
## Changes the command of an emulator the player added, with the controller, a
## finger or a keyboard.

signal kept(command: String)

const KEYS := "abcdefghijklmnopqrstuvwxyz0123456789-_=./:,+\"'"
const MOST := 200

var _text := ""
var _name := ""
var _capitals := false
var _pad: KeyPad
var _field: Label


func _init(name_: String, command: String) -> void:
	super()
	covers = true
	_name = name_
	_text = command
	refresh()


func hints() -> Array:
	return [["back", "Close"], ["bigger", "Small letters" if _capitals else "Capitals"], ["smaller", "The game"], ["options", "Delete"], ["menu", "Keep"], ["accept", "Type"]]


func refresh() -> void:
	_empty()
	var column := VBoxContainer.new()
	column.set_anchors_preset(PRESET_FULL_RECT)
	column.offset_left = 36
	column.offset_right = -36
	column.offset_top = 28
	column.offset_bottom = -84
	column.add_theme_constant_override("separation", 12)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(column)
	column.add_child(Look.label("How %s starts a game" % _name, 28, 900))
	var note := Look.label("These words go to the emulator. %s stands for the game." % OwnEmulators.GAME, 18, 700, Look.c.muted)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)
	_field = Look.label("", 24, 800)
	_field.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	var card := PanelContainer.new()
	var b := Look.box(Look.c.panel, 24)
	b.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", b)
	card.custom_minimum_size.y = 68
	card.add_child(_field)
	column.add_child(card)
	_pad = KeyPad.new(KEYS.to_upper() if _capitals else KEYS, 12)
	_pad.typed.connect(_type)
	_pad.erased.connect(_erase)
	column.add_child(_pad)
	var keep := Look.pill([Look.label("Keep", 19, 900, Look.on_accent)], 50, Look.c.accent, 26, 26)
	keep.size_flags_horizontal = SIZE_SHRINK_BEGIN
	on_tap(keep, press.bind("menu"))
	column.add_child(keep)
	_show()


func _show() -> void:
	_field.text = _text + "|"


func move(way: Vector2i) -> void:
	if _pad.move(way):
		ticked.emit()


func press(action: String) -> void:
	match action:
		"accept": _pad.press()
		"back": closed.emit()
		"options": _erase()
		"menu": kept.emit(_text.strip_edges() if _text.strip_edges() != "" else OwnEmulators.GAME)
		"smaller": _type(("" if _text == "" or _text.ends_with(" ") or _text.ends_with("=") else " ") + OwnEmulators.GAME)
		"bigger":
			_capitals = not _capitals
			refresh()
			ticked.emit()


func typed(text: String) -> bool:
	if text == "\b":
		_erase()
	elif text == "\n":
		press("menu")
	else:
		_type(text)
	return true


func _type(text: String) -> void:
	if _text.length() + text.length() <= MOST:
		_text += text
		ticked.emit()
	_show()


## The game's place goes as a whole.
func _erase() -> void:
	_text = _text.trim_suffix(OwnEmulators.GAME) if _text.ends_with(OwnEmulators.GAME) else _text.left(-1)
	ticked.emit()
	_show()
