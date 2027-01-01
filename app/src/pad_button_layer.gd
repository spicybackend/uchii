class_name PadButtonLayer
extends Layer
## The Uchii button of one connected controller, or of any other.

signal chose

const WIDE := 780.0
const MARGIN := 28.0

var _picker: ButtonPicker
var _pad: Dictionary


## `pad`: see ButtonPicker.
func _init(buttons: ButtonMap, open: Callable, pad: Dictionary) -> void:
	super()
	_pad = pad
	_picker = ButtonPicker.new(buttons, open, pad)
	_picker.chose.connect(chose.emit)
	_picker.ticked.connect(ticked.emit)
	refresh()


func refresh() -> void:
	if _picker.get_parent():
		_picker.get_parent().remove_child(_picker)
	_empty()
	_dim(0.6)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	var card := PanelContainer.new()
	var b := Look.box(Look.c.panel, 40, 24)
	b.set_content_margin_all(MARGIN)
	card.add_theme_stylebox_override("panel", b)
	card.custom_minimum_size.x = WIDE
	middle.add_child(card)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	card.add_child(list)
	list.add_child(Look.label(_pad.name, 28, 900))
	var note := Look.label(_note(), 17, 700, Look.c.muted)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(note)
	list.add_child(_picker)
	_picker.refresh()


func _note() -> String:
	var out := "Opens quick settings over a game. In Uchii, %s does too." % ButtonIcons.word("view")
	return out + "\nEvery controller without a choice of its own does this." if _pad.id == "" else out


func hints() -> Array:
	var does := _picker.does()
	return [["back", "Back"]] + ([["accept", does]] if does != "" else [])


func move(way: Vector2i) -> void:
	_picker.move(way)


func press(action: String) -> void:
	if action == "accept":
		_picker.press()
	else:
		super(action)
