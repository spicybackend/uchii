class_name ShortcutLayer
extends Layer
## Sets the two buttons of a shortcut by pressing them: hold one, press the
## other. Or only the one to hold, which all shortcuts share. While it is open every button belongs to it, so it reads the
## controller itself and not what Pad makes of it.

## `button` is "" when only the one to hold was asked for.
signal chose(with: String, button: String)

## How long the new pair stays to be seen.
const SEEN := 0.9

## See SpeedUp.names.
var _called: Dictionary
## The button that opens our quick settings in games can be one of them.
var _right: bool
## All shortcuts as they are, see Shortcuts.chosen, and the one to set.
var _now: Dictionary
var _what: String
var _with := ""
var _done := false
var _first: PanelContainer
var _second: PanelContainer
var _words: Label


func _init(called: Dictionary, right: bool, now: Dictionary, what: String) -> void:
	super()
	_called = called
	_right = right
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
	var title := Look.label("Press the buttons you want" if what != "" else "Press the button to hold", 28, 900)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(title)
	var both := HBoxContainer.new()
	both.alignment = BoxContainer.ALIGNMENT_CENTER
	both.add_theme_constant_override("separation", 16)
	list.add_child(both)
	_first = _place(both, 250)
	if what != "":
		both.add_child(Look.label("+", 30, 900, Look.c.muted))
		_second = _place(both, 120)
	_words = Look.label("", 18, 700, Look.c.muted)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size = Vector2(560, 54)
	list.add_child(_words)
	_say("It is %s now.\n%s %s." % [Shortcuts.words(what, now, _called) if what != "" else _name(now.with), "Hold" if what != "" else "Press", _choices()])


func hints() -> Array:
	return [["back", "Cancel"]]


## Everything goes through `_input`.
func keeps(_action: String) -> bool:
	return true


func press(_action: String) -> void:
	pass


## The buttons that can be held, in words.
func _choices() -> String:
	var all := SpeedUp.WITH.filter(func(id: String) -> bool: return _right or id != "right").map(_name)
	return ", ".join(all.slice(0, -1)) + " or " + all[-1]


## Short: "Left Legion", not "Left Legion button".
func _name(id: String) -> String:
	return Handheld.brief(_called[id])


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
		if first == _with and not e.is_pressed():
			_with = ""
		return
	if first != "":
		_hold(first, e.is_pressed())
		return
	var second := SpeedUp.pressed_by(e) if _what != "" else ""
	if second != "" and _with != "":
		_try(second)
	elif _is_back(e):
		closed.emit()
	elif _with != "" and _is_other(e):
		_say("That one cannot be used here.\nPress %s." % SpeedUp.all_buttons())
	elif second != "" and not e is InputEventKey:
		_say("First hold %s.\nThen press %s." % [_choices(), SpeedUp.button_name(second)])


func _hold(first: String, down: bool) -> void:
	if not down:
		if first == _with:
			_with = ""
			_fill(_first, "", false)
			_say("Keep the first one down while you press the second.")
		return
	if first == "steam":
		_say("That one opens Steam's menu in games.\nHold %s." % _choices())
	elif first == "right" and not _right:
		_say("That one opens Steam's quick access in games.\nHold %s." % _choices())
	else:
		_with = first
		_fill(_first, _name(first), true)
		if _what == "":
			_choose("")
			return
		_say("Now press %s." % SpeedUp.all_buttons())
		ticked.emit()


## One button cannot do two things.
func _try(second: String) -> void:
	var other := Shortcuts.owner_of(second, _now)
	if other not in ["", _what]:
		_say("%s is %s already.\nPress another one." % [SpeedUp.button_name(second), Shortcuts.FOR[other]])
		return
	_choose(second)


func _choose(second: String) -> void:
	_done = true
	if second != "":
		_fill(_second, SpeedUp.button_name(second), true)
	_say("Done. It works the next time you start a game." + ("\nAll shortcuts use %s now." % _name(_with) if _with != _now.with else ""))
	chose.emit(_with, second)
	ticked.emit()
	await get_tree().create_timer(SEEN).timeout
	# Not under a finger: the button would do something in the menu below.
	while _with != "" and is_inside_tree():
		await get_tree().process_frame
	closed.emit()


## By itself, and with the keyboard. With the first one held it can be chosen.
func _is_back(e: InputEvent) -> bool:
	if not e.is_pressed() or e.is_echo():
		return false
	return (e is InputEventKey and e.keycode in [KEY_ESCAPE, KEY_BACKSPACE]) or (e is InputEventJoypadButton and Pad.action_of(e) == "back")


func _is_other(e: InputEvent) -> bool:
	return (e is InputEventJoypadButton and e.pressed) or (e is InputEventJoypadMotion and e.axis == JOY_AXIS_TRIGGER_LEFT and e.axis_value > 0.5)
