class_name ShortcutLayer
extends Layer
## Sets the button of a shortcut by pressing it while the one that is held for
## all of them is down. While it is open every button belongs to it, so it reads
## the controller itself and not what Pad makes of it.

signal chose(button: String)

## How long the new pair stays to be seen.
const SEEN := 0.9
## And how long it then waits for the first button to be let go.
const HELD_MOST := 3000

## See ExtraButtons.names.
var _called: Dictionary
## All shortcuts as they are, see Shortcuts.chosen, and the one to set.
var _now: Dictionary
var _what: String
var _is_held := false
var _done := false
var _first: PanelContainer
var _second: PanelContainer
var _words: Label


func _init(called: Dictionary, now: Dictionary, what: String) -> void:
	super()
	_called = called
	_now = now
	_what = what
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
	var title := Look.label("Press the buttons you want", 28, 900)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(title)
	var both := HBoxContainer.new()
	both.alignment = BoxContainer.ALIGNMENT_CENTER
	both.add_theme_constant_override("separation", 16)
	list.add_child(both)
	_first = _place(both, 250)
	_fill(_first, _held(), false)
	both.add_child(Look.label("+", 30, 900, Look.c.muted))
	_second = _place(both, 120)
	_words = Look.label("", 18, 700, Look.c.muted)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size = Vector2(560, 54)
	list.add_child(_words)
	_say("It is %s now.\nHold %s and press another button." % [Shortcuts.words(what, now, _called), _held()])


func hints() -> Array:
	return [["back", "Cancel"]]


## Everything goes through `_input`.
func keeps(_action: String) -> bool:
	return true


func press(_action: String) -> void:
	pass


## The button to hold.
func _held() -> String:
	return _called[_now.with]


func _place(to: Container, wide: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(wide, 64)
	var l := Look.label("", 20, 900)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	to.add_child(p)
	_fill(p, "", false)
	return p


func _fill(p: PanelContainer, text: String, on: bool) -> void:
	var b := Look.box(Look.c.accent if on else Color(Look.c.text, 0.07), 22)
	b.content_margin_left = 18
	b.content_margin_right = 18
	p.add_theme_stylebox_override("panel", b)
	var l: Label = p.get_child(0)
	l.text = text if text != "" else "?"
	l.add_theme_color_override("font_color", Look.on_accent if on else Look.c.muted)


func _say(text: String) -> void:
	_words.text = text


func _input(e: InputEvent) -> void:
	var first := SpeedUp.held_by(e)
	if _done:
		if first == _now.with and not e.is_pressed():
			_is_held = false
		return
	if first != "":
		_hold(first, e.is_pressed())
		return
	var second := SpeedUp.pressed_by(e)
	if second != "" and _is_held:
		_try(second)
	elif _is_back(e):
		# Or the same press closes the page below too.
		get_viewport().set_input_as_handled()
		closed.emit()
	elif _is_held and _is_other(e):
		_say("That one cannot be used here.\nPress %s." % SpeedUp.all_buttons())
	elif second != "" and not e is InputEventKey:
		_say("First hold %s.\nThen press %s." % [_held(), SpeedUp.button_name(second)])


func _hold(first: String, down: bool) -> void:
	if first != _now.with:
		if down:
			_say("That is not the button to hold.\nHold %s and press another button." % _held())
		return
	_is_held = down
	_fill(_first, _held(), down)
	if down:
		_say("Now press %s." % SpeedUp.all_buttons())
		ticked.emit()
	else:
		_say("Keep %s down while you press the other one." % _held())


## One button cannot do two things.
func _try(second: String) -> void:
	var other := Shortcuts.owner_of(second, _now)
	if other not in ["", _what]:
		_say("%s is %s already.\nPress another one." % [SpeedUp.button_name(second), Shortcuts.FOR[other]])
		return
	_done = true
	_fill(_second, SpeedUp.button_name(second), true)
	_say("Done. It works the next time you start a game.")
	chose.emit(second)
	ticked.emit()
	await get_tree().create_timer(SEEN).timeout
	# Not under a finger: the button would do something in the menu below.
	# Nobody hears of it when the controller is gone or another window came.
	var until := Time.get_ticks_msec() + HELD_MOST
	while _is_held and is_inside_tree() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	closed.emit()


## By itself, and with the keyboard. With the first one held it can be chosen.
func _is_back(e: InputEvent) -> bool:
	if not e.is_pressed() or e.is_echo():
		return false
	return (e is InputEventKey and e.keycode in [KEY_ESCAPE, KEY_BACKSPACE]) or (e is InputEventJoypadButton and Pad.action_of(e) == "back")


func _is_other(e: InputEvent) -> bool:
	return (e is InputEventJoypadButton and e.pressed) or (e is InputEventJoypadMotion and e.axis == JOY_AXIS_TRIGGER_LEFT and e.axis_value > 0.5)
