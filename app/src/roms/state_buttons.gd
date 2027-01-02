class_name StateButtons
extends Node
## Saves and loads an emulated game while the player holds one button and
## presses another, see Shortcuts. Uchii hears them behind the game and does it
## the way the quick settings do, so both have the same slot.
##
## Loading by accident would cost progress. So one press is one time, however
## long it lasts, and nothing happens while the last one still goes on.

## Presses that come sooner than this after the last one count as the same.
const AGAIN := 1000
## How long Uchii sleeps between two looks while the first button is down. The
## second one follows soon, and often the first is let go right after it.
const HELD := 8000

## The game is in front. Set by main.gd.
var listens := false:
	set(on):
		# Said again, it must not drop a press that still waits.
		if on == listens:
			return
		listens = on
		_waits = ""
		_slept = 0
var _player: RomPlayer
var _buttons: ButtonMap
var _last := -AGAIN
## The controller, and what to do once the button on it is let go.
var _pad := 0
var _waits := ""
## When Uchii last looked at the controller. It sleeps in between.
var _looked := 0
## How long it slept before the button was held, 0 while it is not.
var _slept := 0


func _init(player: RomPlayer, buttons: ButtonMap) -> void:
	_player = player
	_buttons = buttons


func _input(e: InputEvent) -> void:
	if not listens or _waits != "":
		return
	var what := Shortcuts.state_of(e, _player.keys)
	if what == "" or not _is_with(what, e.device) or _buttons.is_panel_open() or _player.is_busy():
		return
	var now := Time.get_ticks_msec()
	if now - _last < AGAIN:
		return
	_last = now
	_pad = e.device
	if _player.hears_later():
		# Until the button is let go the player can be back in the game, and it
		# was pressed somewhere else.
		if _player.is_in_front():
			_waits = what
	else:
		_player.by_button(what)


func _process(_delta: float) -> void:
	_looked = Time.get_ticks_msec()
	if listens and _is_held() != (_slept > 0):
		var before := OS.low_processor_usage_mode_sleep_usec
		OS.low_processor_usage_mode_sleep_usec = _slept if _slept > 0 else HELD
		_slept = 0 if _slept > 0 else before
	if _waits != "" and not _is_down(_pad):
		var what := _waits
		_waits = ""
		_player.by_button(what)


## Together with the button that is held. When both came since the last look,
## nobody knows which was first. That is good enough for saving, but not for
## loading: the other one may have been meant for the game.
func _is_with(what: String, pad: int) -> bool:
	if _player.keys.with != "right":
		return _is_down(pad)
	var at := _buttons.down_at(_looked)
	return at >= 0 and ButtonIcons.is_own_pad(pad) and (what == "save" or at <= _looked)


## On any controller.
func _is_held() -> bool:
	return _buttons.down_at() >= 0 if _player.keys.get("with") == "right" else Input.get_connected_joypads().any(_is_down)


func _is_down(pad: int) -> bool:
	match _player.keys.get("with", ""):
		"right": return _buttons.down_at() >= 0
		"view": return Input.is_joy_button_pressed(pad, JOY_BUTTON_BACK)
	return false
