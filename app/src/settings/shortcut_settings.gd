class_name ShortcutSettings
extends RefCounted
## The page about the shortcuts in emulated games: the button to hold, and a
## page for each thing it does together with another one.

const ICONS := {"fast": "fast-forward", "save": "floppy-disk", "load": "clock-counter-clockwise"}

var _tools: SettingsTools
var _buttons: ButtonMap


func _init(tools: SettingsTools, buttons: ButtonMap) -> void:
	_tools = tools
	_buttons = buttons


# ---- how they are now


func shortcuts() -> Dictionary:
	return Shortcuts.chosen(has_quick_button())


## The button that opens our quick settings in games is there, on the
## controller that is used.
func has_quick_button() -> bool:
	return _buttons.is_here() and ButtonIcons.is_own() and ButtonMap.can_cover_games() and Prefs.read("controls/own_in_games")


## What to call the buttons to hold.
func hold_names() -> Dictionary:
	return SpeedUp.names(ExtraButtons.names() if ButtonIcons.is_own() else [], ExtraButtons.is_swapped())


# ---- the page


func row() -> SettingRow:
	return SettingRow.page("shortcuts", "game-controller", "Shortcuts in emulated games", _value(), open, "Hold one button and press another to fast forward, save or load.")


func _value() -> String:
	var c := shortcuts()
	return "Off" if Shortcuts.used(c).is_empty() else "With " + _held(c)


func _held(c: Dictionary) -> String:
	return Handheld.brief(hold_names()[c.with])


func open() -> void:
	_tools.menu.call("Shortcuts in emulated games", rows, picked, false, "Hold one button and press another. Changes apply the next time you start a game.")


func rows() -> Array:
	var c := shortcuts()
	var out := [["hold", "game-controller", "Button to hold", _held(c), {"opens": true}]]
	for what: String in Shortcuts.KEYS:
		var more := {"opens": true}
		if what == "save":
			more.below = "In " + Shortcuts.where()
		elif what == "load":
			more.below = "In the same ones"
		out.append([what, ICONS[what], Shortcuts.NAMES[what], Shortcuts.words(what, c, hold_names()), more])
	if ControlsReset.is_needed(ControlsReset.SHORTCUTS):
		out.append(["usual", "arrow-counter-clockwise", "Use the usual buttons", "", {"apart": true}])
	return out


func picked(pick: String) -> void:
	match pick:
		"usual": ControlsReset.run(ControlsReset.SHORTCUTS)
		"hold": _press_for("")
		"fast": _tools.menu.call(Shortcuts.NAMES.fast, fast_rows, fast_picked, false, func() -> String: return "In DS games, %s does this alone." % ButtonIcons.word("rt"))
		_: _tools.menu.call(Shortcuts.NAMES[pick], state_rows.bind(pick), state_picked.bind(pick), false, _about_state.bind(pick))


# ---- fast forward


func fast_rows() -> Array:
	var c := shortcuts()
	var out := [["how", ICONS.fast, Shortcuts.NAMES.fast, SpeedUp.HOW[Prefs.read("controls/fast_how")]]]
	if not c.fast.is_empty():
		out.append(["buttons", "game-controller", "Buttons", Shortcuts.words("fast", c, hold_names())])
	out.append(FastSpeed.row())
	return out


func fast_picked(pick: String) -> void:
	match pick:
		"how": Shortcuts.next_fast(has_quick_button())
		"speed": FastSpeed.choose_next()
		"buttons": _press_for("fast")


# ---- saving and loading


func _about_state(what: String) -> String:
	var c := shortcuts()
	var out := "Uses the save slot that the quick settings show over a game."
	if what == "load":
		out += " It does not ask first, so what you did since you saved is gone."
	if c.with != "right" and c[what] != "":
		out += " Some games react to these buttons too."
	return out


func state_rows(what: String) -> Array:
	var c := shortcuts()
	var out := [["on", ICONS[what], Shortcuts.NAMES[what], "On" if c[what] != "" else "Off"]]
	if c[what] != "":
		out.append(["buttons", "game-controller", "Buttons", Shortcuts.words(what, c, hold_names())])
	return out


func state_picked(pick: String, what: String) -> void:
	if pick == "buttons":
		_press_for(what)
	elif shortcuts()[what] != "":
		Shortcuts.turn_off(what)
	else:
		Shortcuts.turn_on(what, has_quick_button())


# ---- setting them


## `what`: one of Shortcuts.KEYS, or "" for only the button to hold.
func _press_for(what: String) -> void:
	var right := has_quick_button()
	_buttons.learning = true
	var l := ShortcutLayer.new(hold_names(), right, shortcuts(), what)
	l.chose.connect(func(with: String, button: String) -> void:
		if what == "":
			Shortcuts.hold(with, right)
		else:
			Shortcuts.choose(what, with, button, right))
	l.tree_exited.connect(func() -> void: _buttons.learning = false)
	_tools.open.call(l)
