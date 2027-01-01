class_name Pad
extends Node
## Turns the controller, and the keyboard, into a few plain signals.

signal moved(direction: Vector2i)
signal pressed(action: String)
## Anything at all came in, a finger or the mouse too.
signal used
## The same without a pointer that only moves: it also does by itself, when
## windows open and close under it.
signal meant
## A button was kept down for which `can_hold` says yes.
signal held(action: String)
## Letters from a keyboard. "\b" deletes.
signal wrote(text: String)
## Another kind of controller is used now, with other names on its buttons, or
## the keyboard, or the controller again.
signal icons_changed

const FIRST := 0.36
const AGAIN := 0.085
## How long until a press counts as holding.
const HOLD := 0.45
## The most that the frame of a press can add to how long it is held.
const FRAME := 0.02
## Seconds without the controller until a key can be one of a keyboard: Steam
## can send keys for the buttons too, at the same moment.
const APART := 0.25
## The same after the panel over a game: its map may still be loaded.
const APART_FROM_GAME := 1.5
const ON := 0.55
const OFF := 0.35

const BUTTONS := {
	JOY_BUTTON_A: "accept", JOY_BUTTON_B: "back", JOY_BUTTON_START: "menu",
	JOY_BUTTON_LEFT_SHOULDER: "page_left", JOY_BUTTON_RIGHT_SHOULDER: "page_right",
	JOY_BUTTON_X: "options", JOY_BUTTON_Y: "search", JOY_BUTTON_BACK: "quick",
}
## The button for each action, as ButtonIcons calls it.
const PLACES := {
	"accept": "bottom", "back": "right", "options": "left", "search": "top", "menu": "menu", "quick": "view",
	"page_left": "lb", "page_right": "rb", "bigger": "lt", "smaller": "rt",
}
## What ButtonMap makes of the two extra buttons.
const EXTRA := {KEY_F13: "quick", KEY_F14: "menu", KEY_F15: "accept", KEY_F16: "back"}
## The first one for each action is the one the hints show, see KeyHints.
const KEYS := {
	KEY_ENTER: "accept", KEY_SPACE: "accept", KEY_ESCAPE: "back", KEY_BACKSPACE: "back", KEY_TAB: "menu",
	KEY_PAGEUP: "page_left", KEY_PAGEDOWN: "page_right", KEY_EQUAL: "bigger", KEY_MINUS: "smaller",
	KEY_F1: "quick", KEY_F2: "options", KEY_F3: "search",
	# Where the same signs are on other keyboards, and beside the numbers.
	KEY_PLUS: "bigger", KEY_KP_ADD: "bigger", KEY_KP_SUBTRACT: "smaller", KEY_KP_ENTER: "accept",
}
const KEY_WAYS := {KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN}
const PAD_WAYS := {
	JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT,
	JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN,
}

## Directions held now, by where they come from; the last one wins.
var _held := {}
## Each stick by itself, so that one at rest never stops the other.
var _sticks := {"left": Vector2.ZERO, "right": Vector2.ZERO}
var _triggers := {}
var _wait := 0.0
## Says whether holding the button for an action does something now. Then a
## press counts when it is let go, as only then it is clear which of the two
## it is.
var can_hold := Callable()
## The button that is down and may become a hold, and what it is for.
var _maybe := ""
var _maybe_for := ""
var _down_for := 0.0
## Something was pressed since the last frame.
var _is_fresh := false
## Set while there is a text to type into: letters win over shortcuts.
var writing := false
## Set where ButtonMap turns the whole controller into keys.
var keys_only := false:
	set(on):
		if keys_only and not on:
			_keys_from = Time.get_ticks_msec() + int(APART_FROM_GAME * 1000)
		keys_only = on
## Says whether to listen to what comes from a controller, when it is set.
var may_hear := Callable()
## From then on a key is one of a keyboard, in milliseconds.
var _keys_from := 0
## The controller used last.
var _device := -1
## Set while `moved` tells of a direction that is still held down, not of a new
## press.
static var repeats := false


## What is on the button for `action`, or on its key, for Look.glyph.
static func glyph(action: String) -> String:
	if KeyHints.on:
		return KeyHints.mark(action)
	return ExtraButtons.mark(action) if action in ["menu", "quick"] else ButtonIcons.mark(PLACES[_swapped(action)])


## The same button in words.
static func word(action: String) -> String:
	return KeyHints.word(action) if KeyHints.on else button_word(action)


## The one on the controller, for what is about the controller.
static func button_word(action: String) -> String:
	return ExtraButtons.word(action) if action in ["menu", "quick"] else ButtonIcons.word(PLACES[_swapped(action)])


func _ready() -> void:
	# Over a game the keys come from the handheld's own controls, whatever
	# else is connected.
	if keys_only:
		return
	Input.joy_connection_changed.connect(_on_connection)
	_use_first()


func _use_first() -> void:
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		_use(pads[0])


func _on_connection(device: int, on: bool) -> void:
	if on or device == _device:
		_device = -1
	if on:
		_use(device)
	elif _device < 0:
		_use_first()


## Looks at the controller only when it is another one than before.
func _use(device: int) -> void:
	if device == _device:
		return
	_device = device
	if ButtonIcons.notice(Input.get_joy_name(device), Input.get_joy_info(device)):
		icons_changed.emit()


func _note_controller() -> void:
	_keys_from = maxi(_keys_from, Time.get_ticks_msec() + int(APART * 1000))
	_use_keys(false)


## The keyboard is used, or the controller again.
func _use_keys(on: bool) -> void:
	if on != KeyHints.on:
		KeyHints.on = on
		icons_changed.emit()


## Only keys that do something here come this far, so not the volume, or Shift
## alone. Over a game they come from the controller.
func _note_key(e: InputEventKey) -> void:
	if e.pressed and not keys_only and not KeyHints.is_shortcut(e) and Time.get_ticks_msec() >= _keys_from:
		_use_keys(true)


func _input(e: InputEvent) -> void:
	if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:
		used.emit()
		if not e is InputEventMouseMotion:
			meant.emit()
		return
	if (e is InputEventJoypadButton or e is InputEventJoypadMotion) and (keys_only or (may_hear.is_valid() and not may_hear.call(e))):
		return
	# A stick at rest is never quite still, so only a real push counts.
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) >= ON):
		if not e is InputEventJoypadButton or e.pressed:
			_note_controller()
		_use(e.device)
	if e is InputEventJoypadButton:
		if PAD_WAYS.has(e.button_index):
			_hold("d%d" % e.button_index, PAD_WAYS[e.button_index] if e.pressed else Vector2i.ZERO)
		elif BUTTONS.has(e.button_index):
			_button("b%d" % e.button_index, _swapped(BUTTONS[e.button_index]), e.pressed)
	elif e is InputEventKey and EXTRA.has(e.physical_keycode):
		# From the handheld's own buttons, see ButtonMap.
		if e.pressed:
			_note_controller()
		if not e.echo:
			_button("k%d" % e.physical_keycode, _swapped(EXTRA[e.physical_keycode]), e.pressed)
	elif e is InputEventKey and e.pressed and _write(e):
		used.emit()
		meant.emit()
	elif e is InputEventKey and not e.echo:
		if KEY_WAYS.has(e.keycode) or KEYS.has(e.keycode):
			_note_key(e)
		if KEY_WAYS.has(e.keycode):
			_hold("k%d" % e.keycode, KEY_WAYS[e.keycode] if e.pressed else Vector2i.ZERO)
		elif KEYS.has(e.keycode):
			_button("k%d" % e.keycode, KEYS[e.keycode], e.pressed)
	elif e is InputEventJoypadMotion:
		match e.axis:
			JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y: _tilt("left", e.axis == JOY_AXIS_LEFT_X, e.axis_value)
			JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y: _tilt("right", e.axis == JOY_AXIS_RIGHT_X, e.axis_value)
			JOY_AXIS_TRIGGER_LEFT: _trigger(e.axis, e.axis_value, "bigger")
			JOY_AXIS_TRIGGER_RIGHT: _trigger(e.axis, e.axis_value, "smaller")


func _process(delta: float) -> void:
	# The frame a press came in began before it. After a long one, as while
	# pictures load, a tap would otherwise count as holding, or move twice.
	if _is_fresh:
		delta = minf(delta, FRAME)
		_is_fresh = false
	if _maybe != "":
		_down_for += delta
		if _down_for >= HOLD:
			_maybe = ""
			used.emit()
			meant.emit()
			held.emit(_maybe_for)
	if _held.is_empty():
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = AGAIN
		repeats = true
		moved.emit(_held.values()[-1])
		repeats = false
		used.emit()
		meant.emit()


## Forgets what is held. A button let go while another window has the focus
## is never reported, and would repeat for ever.
func release() -> void:
	_maybe = ""
	_held.clear()
	_triggers.clear()
	for which: String in _sticks:
		_sticks[which] = Vector2.ZERO


func _button(from: String, action: String, down: bool) -> void:
	if not down:
		if _maybe == from:
			_press(_maybe_for)
	elif action in ["accept", "options"] and can_hold.is_valid() and can_hold.call(action):
		_maybe = from
		_maybe_for = action
		_down_for = 0.0
		_is_fresh = true
		used.emit()
		meant.emit()
	else:
		_press(action)


func _press(action: String) -> void:
	_maybe = ""
	used.emit()
	meant.emit()
	pressed.emit(action)


## What a button of the controller is for, "" for nothing.
static func action_of(e: InputEventJoypadButton) -> String:
	return _swapped(BUTTONS.get(e.button_index, ""))


static func _swapped(action: String) -> String:
	if Prefs.read("controls/swap_confirm"):
		return {"accept": "back", "back": "accept"}.get(action, action)
	return action


## A key as text. On the home screen only letters count, to start a search.
func _write(e: InputEventKey) -> bool:
	if e.ctrl_pressed or e.alt_pressed or e.meta_pressed:
		return false
	var text := String.chr(e.unicode) if e.unicode >= 32 and e.unicode != 127 else ""
	if writing and e.keycode == KEY_BACKSPACE:
		text = "\b"
	elif writing and e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		text = "\n"
	if text == "" or (not writing and (e.echo or e.unicode < 65 or KEYS.has(e.keycode))):
		return false
	_note_key(e)
	wrote.emit(text)
	return true


func _hold(from: String, way: Vector2i) -> void:
	if way == Vector2i.ZERO:
		_held.erase(from)
		return
	if _held.get(from) == way:
		return
	_held.erase(from)
	_held[from] = way
	_wait = FIRST
	_is_fresh = true
	_maybe = ""
	used.emit()
	meant.emit()
	moved.emit(way)


## Both sticks move, so that one hand is enough.
func _tilt(which: String, sideways: bool, to: float) -> void:
	var at: Vector2 = _sticks[which]
	at = Vector2(to, at.y) if sideways else Vector2(at.x, to)
	_sticks[which] = at
	var from := which + " stick"
	var strong := maxf(absf(at.x), absf(at.y))
	if strong < (OFF if _held.has(from) else ON):
		_hold(from, Vector2i.ZERO)
	elif strong >= ON:
		_hold(from, Vector2i(int(signf(at.x)), 0) if absf(at.x) >= absf(at.y) else Vector2i(0, int(signf(at.y))))


func _trigger(axis: int, value: float, action: String) -> void:
	if value >= ON and not _triggers.get(axis, false):
		_triggers[axis] = true
		_press(action)
	elif value < OFF:
		_triggers[axis] = false
