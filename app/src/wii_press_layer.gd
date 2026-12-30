class_name WiiPressLayer
extends Layer
## Gives one button of a Wii controller to another one of the player's: it is
## chosen by pressing it. As in ShortcutLayer every button belongs to the page
## while it is open, so it reads the controller itself.

signal chose

const SEEN := 1.4
const BUTTONS := {
	JOY_BUTTON_A: "bottom", JOY_BUTTON_B: "right", JOY_BUTTON_X: "left", JOY_BUTTON_Y: "top", JOY_BUTTON_LEFT_SHOULDER: "lb", JOY_BUTTON_RIGHT_SHOULDER: "rb",
	JOY_BUTTON_BACK: "view", JOY_BUTTON_START: "menu", JOY_BUTTON_LEFT_STICK: "l3", JOY_BUTTON_RIGHT_STICK: "r3",
}
const DPAD := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
const TRIGGERS := {JOY_AXIS_TRIGGER_LEFT: "lt", JOY_AXIS_TRIGGER_RIGHT: "rt"}
const STICKS := {JOY_AXIS_LEFT_X: "ls", JOY_AXIS_LEFT_Y: "ls", JOY_AXIS_RIGHT_X: "rs", JOY_AXIS_RIGHT_Y: "rs"}
const ON := 0.6

var _kind: String
var _id: String
var _is_way: bool
var _done := false
var _place: PanelContainer
var _words: Label


func _init(kind: String, id: String) -> void:
	super()
	_kind = kind
	_id = id
	var e := WiiControls.entry(kind, id)
	_is_way = WiiControls.is_ways(e)
	_dim(0.6)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	var card := PanelContainer.new()
	var b := Look.box(Look.c.panel, 40, 24)
	b.set_content_margin_all(34)
	card.add_theme_stylebox_override("panel", b)
	middle.add_child(card)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 22)
	card.add_child(list)
	list.add_child(_centred(Look.label("The Wii gets: " + e[1], 28, 900)))
	_place = PanelContainer.new()
	_place.custom_minimum_size = Vector2(250, 64)
	_place.size_flags_horizontal = SIZE_SHRINK_CENTER
	_place.add_child(_centred(Look.label("", 20, 900)))
	list.add_child(_place)
	_fill("?", false)
	_words = _centred(Look.label("", 18, 700, Look.c.muted))
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size = Vector2(560, 54)
	list.add_child(_words)
	_words.text = "%s. It is %s now.\nTo leave it like that, press %s." % ["Move a stick or press the D-pad" if _is_way else "Press the button you want", _now(), "any other button" if _is_way else "the D-pad"]


func _now() -> String:
	var place: String = WiiControls.places(_kind)[_id]
	return "on no button" if place == "" else WiiPage.word(place)


func _centred(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _fill(text: String, on: bool) -> void:
	var b := Look.box(Look.c.accent if on else Color(Look.c.text, 0.07), 22)
	b.content_margin_left = 18
	b.content_margin_right = 18
	_place.add_theme_stylebox_override("panel", b)
	var l: Label = _place.get_child(0)
	l.text = text
	l.add_theme_color_override("font_color", Look.on_accent if on else Look.c.muted)


## Back is a button like the others here, so it cannot be what leaves.
func hints() -> Array:
	return []


## Everything goes through `_input`.
func keeps(_action: String) -> bool:
	return true


func press(_action: String) -> void:
	pass


func _input(e: InputEvent) -> void:
	if _done:
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE, KEY_BACKSPACE]:
		_leave()
		return
	if e.is_pressed() and SpeedUp.held_by(e) in ["right", "steam"]:
		_words.text = "That one opens a menu in games.\nPress another one."
		return
	var got := pressed_by(e)
	if got == "":
		return
	if WiiControls.WAYS.has(got) != _is_way:
		# A stick is moved by accident too easily to mean "leave it".
		if _is_way or got == "dpad":
			_leave()
		return
	_choose(WiiControls.place_of_way(_kind, got) if _is_way else got)


## The press ends here, or it would also do something on the page below.
func _leave() -> void:
	get_viewport().set_input_as_handled()
	closed.emit()


## The place `e` is pressed at, see WiiControls, or "".
static func pressed_by(e: InputEvent) -> String:
	if e is InputEventJoypadButton and e.pressed:
		return "dpad" if e.button_index in DPAD else BUTTONS.get(e.button_index, "")
	if e is InputEventJoypadMotion:
		if TRIGGERS.has(e.axis):
			return TRIGGERS[e.axis] if e.axis_value > ON else ""
		return STICKS.get(e.axis, "") if absf(e.axis_value) > ON else ""
	return ""


func _choose(place: String) -> void:
	_done = true
	var other := WiiControls.give(_kind, _id, place)
	_fill(WiiPage.word(place), true)
	_words.text = "Done. It works the next time you start a game."
	if other != "":
		var at: String = WiiControls.places(_kind)[other]
		var name_: String = WiiControls.entry(_kind, other)[1]
		_words.text += "\n%s was there, and %s." % [name_, "has no button now" if at == "" else "is on %s now" % WiiPage.word(at)]
	chose.emit()
	ticked.emit()
	await get_tree().create_timer(SEEN).timeout
	closed.emit()
