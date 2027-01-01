class_name ButtonFinder
extends Layer
## Asks the player to press a button, hears it the way it would be heard during
## a game, and says whether it can open the quick settings. It saves nothing and
## knows no page: `found` has the answer, see ButtonAnswer.
##
## While it listens every button belongs to it. So nobody may be trapped: the
## one that goes back leaves when it is held, a finger and the keyboard leave,
## and it ends by itself.

signal found(answer: Dictionary)

## Seconds. The press that opened this must not count.
const DEAF := 0.35
## How long until nothing was heard.
const SILENT := 8.0
## Two that are held together do not come at once.
const TOGETHER := 0.25
## One that stays down is answered all the same.
const LONG := 0.9
## The one that goes back.
const LEAVE := 0.6
const PUSHED := 0.7
const KEYBOARD_BACK := [KEY_ESCAPE, KEY_BACKSPACE]
const PLACES := {
	JOY_BUTTON_A: "bottom", JOY_BUTTON_B: "right", JOY_BUTTON_X: "left", JOY_BUTTON_Y: "top", JOY_BUTTON_LEFT_SHOULDER: "lb", JOY_BUTTON_RIGHT_SHOULDER: "rb",
	JOY_BUTTON_LEFT_STICK: "ls", JOY_BUTTON_RIGHT_STICK: "rs", JOY_BUTTON_DPAD_UP: "dpad", JOY_BUTTON_DPAD_DOWN: "dpad", JOY_BUTTON_DPAD_LEFT: "dpad", JOY_BUTTON_DPAD_RIGHT: "dpad",
}
const AXES := {JOY_AXIS_TRIGGER_LEFT: "lt", JOY_AXIS_TRIGGER_RIGHT: "rt", JOY_AXIS_LEFT_X: "ls", JOY_AXIS_LEFT_Y: "ls", JOY_AXIS_RIGHT_X: "rs", JOY_AXIS_RIGHT_Y: "rs"}

var _buttons: ButtonMap
## "listen", "answer" or "silent", and "over" once it was left.
var _state := "listen"
var _answer := {}
## The player pressed the one that was found once more.
var _tried := false
## Which of the two below the answer.
var _at := 0
var _time := 0.0
## Since the first button of this press, -1 before it.
var _since := -1.0
## How long the one that goes back is down, -1 while it is not.
var _back := -1.0
## What is down, and all that was in this press: `[pad, button]`. The handheld's
## own have `{}` for a controller and their name in DOES for a number.
var _down: Array = []
var _pressed: Array = []
## What Godot makes of it, see ButtonAnswer.on_pad.
var _places: Array = []
var _card: PanelContainer


func _init(buttons: ButtonMap) -> void:
	super()
	_buttons = buttons
	resized.connect(refresh)


func _enter_tree() -> void:
	_buttons.look_for(self, true)
	_buttons.heard.connect(_hear)


func _ready() -> void:
	refresh()


func _exit_tree() -> void:
	_buttons.heard.disconnect(_hear)
	_buttons.look_for(self, false)


func _notification(what: int) -> void:
	# What is let go over another window is never heard of.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_start_over()


func _start_over() -> void:
	_since = -1.0
	_back = -1.0
	_down.clear()
	_pressed.clear()
	_places.clear()


func _listen() -> void:
	_start_over()
	_state = "listen"
	_time = 0.0
	refresh()


# ---- what comes in


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventKey:
		var own := ExtraButtons.pressed_by(e)
		if own != "":
			_note({}, own, e.pressed)
		elif _state == "listen" and e.pressed and not e.echo and e.keycode in KEYBOARD_BACK:
			get_viewport().set_input_as_handled()
			_leave()
	elif e is InputEventJoypadButton:
		if Pad.action_of(e) == "back" and _state == "listen":
			_back = 0.0 if e.pressed else -1.0
		if e.pressed and PLACES.has(e.button_index):
			_note_place(PLACES[e.button_index])
	elif e is InputEventJoypadMotion and absf(e.axis_value) > PUSHED and AXES.has(e.axis):
		_note_place(AXES[e.axis])


func _note_place(place: String) -> void:
	if _state != "listen" or _time < DEAF:
		return
	if place not in _places:
		_places.append(place)
	_since = maxf(_since, 0.0)


func _hear(pad: Dictionary, button: int, down: bool) -> void:
	_note(pad, button, down)


func _note(pad: Dictionary, button: Variant, down: bool) -> void:
	var one := [pad, button]
	if not down:
		_down = _down.filter(func(o: Array) -> bool: return not _is_same(o, one))
		return
	if _state == "answer":
		_try(pad, button)
		return
	if _state != "listen" or _time < DEAF:
		return
	_down.append(one)
	if not _pressed.any(_is_same.bind(one)):
		_pressed.append(one)
	_since = maxf(_since, 0.0)


static func _is_same(a: Array, b: Array) -> bool:
	return is_same(a[1], b[1]) and a[0].get("node") == b[0].get("node")


func _try(pad: Dictionary, button: Variant) -> void:
	if _tried or not _answer.good:
		return
	var use: String = _use_of(pad, button) if button is int else button
	if use == _answer.use and (_answer.is_own or pad.get("id") == _answer.id):
		_tried = true
		ticked.emit()
		refresh()


static func _use_of(pad: Dictionary, button: int) -> String:
	if button == PadWatch.GUIDE:
		return PanelHold.GUIDE
	return {PadWatch.VIEW: "view", PadWatch.MENU: "menu"}.get(button, "") if pad.own else UchiiButton.KEY + str(button)


func _process(delta: float) -> void:
	if _state != "listen":
		return
	# A long picture is no long press.
	delta = minf(delta, 0.1)
	_time += delta
	if _back >= 0.0:
		_back += delta
		if _back >= LEAVE:
			_leave()
			return
	if _since >= 0.0:
		_since += delta
		if _since >= LONG or (_since >= TOGETHER and _down.is_empty() and _back < 0.0):
			_say(judge(_pressed, _places, _buttons.device()))
	elif _time >= SILENT:
		_state = "silent"
		_say(ButtonAnswer.silence())


## Steam has a copy of every controller, and on some handheld it stands for its
## own controls. So a real one goes first.
static func judge(pressed: Array, places: Array, device: Dictionary) -> Dictionary:
	for one: Array in pressed:
		if one[1] is String:
			return ButtonAnswer.on_handheld(one[1], device)
	var real := pressed.filter(func(one: Array) -> bool: return not one[0].copy)
	var all := real if not real.is_empty() else pressed
	if all.is_empty():
		return ButtonAnswer.needed(places[0] if not places.is_empty() else "bottom", {})
	var pad: Dictionary = all[0][0]
	var buttons := all.filter(func(one: Array) -> bool: return one[0].node == pad.node).map(func(one: Array) -> int: return one[1])
	if pad.own and not device.is_empty():
		var has_view := buttons.has(PadWatch.VIEW)
		if has_view or buttons.has(PadWatch.MENU):
			return ButtonAnswer.on_handheld(PanelHold.BOTH if has_view and buttons.has(PadWatch.MENU) else "view" if has_view else "menu", device)
		for b: int in buttons:
			if ButtonAnswer.NEEDED.has(b):
				return ButtonAnswer.needed(ButtonAnswer.place_of(b, pad.id), {})
		return ButtonAnswer.needed(places[0], {}) if not places.is_empty() else ButtonAnswer.silence()
	return ButtonAnswer.on_pad(pad, buttons, places)


func _say(answer: Dictionary) -> void:
	_start_over()
	_answer = answer
	_state = "silent" if answer.how == "" else "answer"
	_tried = false
	_at = 0
	ticked.emit()
	refresh()


## Only once: what is below would close too.
func _leave() -> void:
	if _state != "over":
		_state = "over"
		closed.emit()


# ---- the controller


func keeps(action: String) -> bool:
	return _state in ["listen", "over"] or action in ["menu", "quick"]


func hints() -> Array:
	if _state == "listen":
		return [["back", "Hold to cancel"]]
	return [["back", "Cancel"], ["accept", "Choose"]]


func move(way: Vector2i) -> void:
	if _state != "listen" and way.x != 0 and _at != int(way.x > 0):
		_at = int(way.x > 0)
		refresh()
		ticked.emit()


func press(action: String) -> void:
	if action == "accept":
		_choose(_at)
	elif action == "back":
		_leave()


func _choices() -> Array:
	match _state:
		"answer": return ["Use this button", "Press another"] if _answer.good else ["Press another", "Stop"]
		"silent": return ["Keep listening", "Stop"]
	return []


func _choose(n: int) -> void:
	match _choices()[n]:
		"Use this button":
			# First, so that the page behind is the one on top again.
			_leave()
			found.emit(_answer)
		"Stop": _leave()
		_: _listen()


# ---- how it looks


func refresh() -> void:
	if not is_inside_tree() or _state == "over":
		return
	_empty()
	_dim(0.7)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.offset_bottom = -60
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(760, 430)
	var b := Look.box(Look.c.panel, 40, 24)
	b.set_content_margin_all(34)
	_card.add_theme_stylebox_override("panel", b)
	middle.add_child(_card)
	var list := VBoxContainer.new()
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_theme_constant_override("separation", 14)
	list.mouse_filter = MOUSE_FILTER_IGNORE
	_card.add_child(list)
	list.add_child(_ring())
	var is_listening := _state == "listen"
	list.add_child(_centred(Look.label("Press the button you want" if is_listening else _answer.title, 30, 900)))
	var text := "Any button, on any controller: a back button, a macro button or one beside the screen. Or %s together.\nTo leave, hold %s or tap beside this." % [PanelHold.both_name(), Pad.word("back")]
	if not is_listening:
		text = _answer.text + (" Try it now." if _answer.good and not _tried else "")
	var words := _centred(Look.label(text, 19, 700, Look.c.muted))
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(640, 78)
	words.size_flags_horizontal = SIZE_SHRINK_CENTER
	list.add_child(words)
	if is_listening:
		return
	if _answer.how != "":
		var is_good: bool = _answer.good
		var how := Look.pill([Look.label("It works" if _tried else _answer.how, 16, 900, Look.INK)], 34, Look.GREEN if is_good else Look.AMBER, 16, 16)
		how.size_flags_horizontal = SIZE_SHRINK_CENTER
		how.mouse_filter = MOUSE_FILTER_IGNORE
		list.add_child(how)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	list.add_child(row)
	for i in 2:
		row.add_child(_button(i))


func _button(i: int) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size.y = 54
	var b := Look.row_box(i == _at)
	b.bg_color = Look.c.well
	b.set_corner_radius_all(27)
	b.content_margin_left = 24
	b.content_margin_right = 24
	p.add_theme_stylebox_override("panel", b)
	p.add_child(Look.label(_choices()[i], 19, 900))
	on_tap(p, _choose.bind(i), func() -> void: move(Vector2i.LEFT if i == 0 else Vector2i.RIGHT))
	return p


func _ring() -> Control:
	var p := PanelContainer.new()
	var is_good: bool = _state != "listen" and _answer.good
	var b := Look.box(Look.c.accent if is_good else Look.c.well, 58)
	if not is_good:
		b.border_color = Look.c.line if _state == "listen" else Look.AMBER
		b.set_border_width_all(5)
	p.add_theme_stylebox_override("panel", b)
	p.custom_minimum_size = Vector2(116, 116)
	p.size_flags_horizontal = SIZE_SHRINK_CENTER
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var ink: Color = Look.on_accent if is_good else Look.c.text
	var mark: String = "icon:hand-pointing" if _state == "listen" else "icon:question" if _state == "silent" else _answer.mark
	if mark == "":
		# A short name is the sign that is printed there.
		mark = _answer.name if _answer.name.length() < 4 else "icon:check" if is_good else "icon:game-controller"
	if _tried:
		mark = "icon:check"
	if mark.begins_with("icon:"):
		var i := Look.icon(mark.trim_prefix("icon:"), 56, ink)
		i.size_flags_horizontal = SIZE_SHRINK_CENTER
		p.add_child(i)
	else:
		p.add_child(_centred(Look.label(mark, 38, 900, ink)))
	return p


func _centred(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
