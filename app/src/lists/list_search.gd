class_name ListSearch
extends Layer
## The letters for the search in a long list, beside it. What is typed shows in
## the list at once.

signal typing(text: String)

const COLS := 5
const TOP := SettingsPage.TOP

var _text := ""
var _pad: KeyPad


static func wide() -> float:
	return COLS * (KeyPad.KEY.x + KeyPad.GAP) - KeyPad.GAP


func _init(text: String) -> void:
	super()
	_text = text
	gui_input.connect(func(e: InputEvent) -> void:
		if clicked(e):
			closed.emit())
	refresh()


func hints() -> Array:
	# With a keyboard Enter ends it: the letters are typed.
	return [["back", "Done"], ["options", "Delete"], ["menu", "To the games"]] + ([] if KeyHints.on else [["accept", "Type"]])


func refresh() -> void:
	_empty()
	_pad = KeyPad.new(KeyPad.KEYS, COLS)
	_pad.position = Vector2(SettingsPage.EDGE, TOP)
	_pad.typed.connect(_type)
	_pad.erased.connect(_erase)
	add_child(_pad)


func move(way: Vector2i) -> void:
	if _pad.move(way):
		ticked.emit()
	elif way == Vector2i.RIGHT and not Pad.repeats:
		closed.emit()


func press(action: String) -> void:
	match action:
		"accept": _pad.press()
		"back", "search", "menu": closed.emit()
		"options": _erase()


func typed(text: String) -> bool:
	if text == "\b":
		_erase()
	elif text == "\n":
		closed.emit()
	else:
		_type(text)
	return true


func _type(letter: String) -> void:
	if _text.length() < 40 and not (letter == " " and (_text == "" or _text.ends_with(" "))):
		_text += letter.to_lower()
		_tell()


func _erase() -> void:
	if _text != "":
		_text = _text.left(-1)
		_tell()


func _tell() -> void:
	typing.emit(_text)
