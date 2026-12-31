class_name SpeedUp
## Two buttons that make an emulated game run fast. The emulators watch for them
## themselves, so nothing is in between. Each has its own words for buttons,
## those of an Xbox 360 controller, which Steam Input looks like. Only with
## Uchii's settings for the emulator.

const HOW := {"hold": "While held", "toggle": "On and off", "off": "Off"}
## Where each of them is, as ButtonIcons calls it. The names here stay those of
## an Xbox controller: they are saved, and in the tables below.
const BUTTONS := {"rt": "rt", "rb": "rb", "lb": "lb", "a": "bottom", "b": "right", "x": "left", "y": "top"}
const JOY := {"rb": JOY_BUTTON_RIGHT_SHOULDER, "lb": JOY_BUTTON_LEFT_SHOULDER, "a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y}
## The button beside the screen that opens our quick settings in games cannot
## be seen by a game. ButtonMap lets it hold down a key that nothing else uses.
const KEY := "KeyPause"
const WITH := ["view", "menu", "right"]
const KNOWN_BY := ["retroarch", "pcsx2", "dolphin", "ppsspp", "melonds"]

const RETROARCH := {"view": "6", "menu": "7", "lb": "4", "rb": "5", "a": "0", "b": "1", "x": "2", "y": "3"}
## XInput, which it uses on Windows, counts these two the other way round.
const RETROARCH_XINPUT := {"view": "7", "menu": "6"}
const PCSX2 := {"view": "SDL-0/Back", "menu": "SDL-0/Start", "right": "Keyboard/Pause", "rt": "SDL-0/+RightTrigger", "rb": "SDL-0/RightShoulder", "lb": "SDL-0/LeftShoulder", "a": "SDL-0/FaceSouth", "b": "SDL-0/FaceEast", "x": "SDL-0/FaceWest", "y": "SDL-0/FaceNorth"}
const PPSSPP := {"view": "10-196", "menu": "10-197", "right": "1-121", "rt": "10-4036", "rb": "10-192", "lb": "10-193", "a": "10-189", "b": "10-190", "x": "10-191", "y": "10-188"}
const DOLPHIN := {"view": "Back", "menu": "Start", "rt": "Trigger R", "rb": "Shoulder R", "lb": "Shoulder L", "a": "Button S", "b": "Button E", "x": "Button W", "y": "Button N"}
## What these have when nobody chose anything. They only write that themselves
## when the whole file is missing.
const PPSSPP_FIRST := {
	"Up": "1-19,10-19", "Down": "1-20,10-20", "Left": "1-21,10-21", "Right": "1-22,10-22", "Circle": "1-52,10-190", "Cross": "1-54,10-189", "Square": "1-29,10-191", "Triangle": "1-47,10-188",
	"Start": "1-62,10-197", "Select": "1-66,10-196", "L": "1-45,10-193,10-194", "R": "1-51,10-192,10-195", "An.Up": "1-37,10-4003", "An.Down": "1-39,10-4002", "An.Left": "1-38,10-4001", "An.Right": "1-40,10-4000",
	"Analog limiter": "1-60", "RapidFire": "1-59", "Pause": "1-111,10-109,10-104,10-4034", "Pause (no menu)": "1-138", "Analog speed": "10-4036", "Rewind": "1-67", "Toggle Debugger": "1-142",
	"RightAn.Up": "10-4029", "RightAn.Down": "10-4028", "RightAn.Left": "10-4023", "RightAn.Right": "10-4022",
}
## What PPSSPP 2.0.2 itself gives them on Linux. Its own controller code sends
## other numbers for these two, so they did nothing in any game.
const PPSSPP_DEAF := {"L": "1-45,10-194", "R": "1-51,10-195"}

const PCSX2_FIRST := {
	"ToggleFullscreen": "Keyboard/Alt & Keyboard/Return", "CycleAspectRatio": "Keyboard/F6", "CycleInterlaceMode": "Keyboard/F5", "ToggleMipmapMode": "Keyboard/Insert",
	"GSDumpMultiFrame": "Keyboard/Control & Keyboard/Shift & Keyboard/F8", "Screenshot": "Keyboard/F8", "GSDumpSingleFrame": "Keyboard/Shift & Keyboard/F8", "ToggleSoftwareRendering": "Keyboard/F9",
	"ZoomIn": "Keyboard/Control & Keyboard/Plus", "ZoomOut": "Keyboard/Control & Keyboard/Minus", "InputRecToggleMode": "Keyboard/Shift & Keyboard/R", "LoadStateFromSlot": "Keyboard/F3",
	"SaveStateToSlot": "Keyboard/F1", "NextSaveStateSlot": "Keyboard/F2", "PreviousSaveStateSlot": "Keyboard/Shift & Keyboard/F2", "OpenPauseMenu": "Keyboard/Escape",
	"ToggleFrameLimit": "Keyboard/F4", "TogglePause": "Keyboard/Space", "ToggleSlowMotion": "Keyboard/Shift & Keyboard/Backtab",
}


## `{ how, with, button }`, or empty when it is off. `right`: the button beside
## the screen can be used now; without it that choice, which is the first one,
## means View.
static func chosen(right: bool) -> Dictionary:
	var how: String = Prefs.read("controls/fast_how")
	if how == "off":
		return {}
	var with: String = Prefs.read("controls/fast_with")
	return {"how": how, "with": "view" if with == "right" and not right else with, "button": Prefs.read("controls/fast_button")}


static func is_pressed(e: InputEvent, button: String) -> bool:
	if button == "rt":
		return e is InputEventJoypadMotion and e.axis == JOY_AXIS_TRIGGER_RIGHT and e.axis_value > 0.3
	return e is InputEventJoypadButton and e.pressed and e.button_index == JOY[button]


## The one of BUTTONS that `e` presses, or "".
static func pressed_by(e: InputEvent) -> String:
	for button: String in BUTTONS:
		if is_pressed(e, button):
			return button
	return ""


## The one of WITH that `e` presses or lets go, by what it counts as in a game.
## The map for Uchii's own screen has keys in the places of the two that go to
## us and to Steam there, see ButtonMap. "steam": a game never gets that one.
static func held_by(e: InputEvent) -> String:
	if e is InputEventJoypadButton:
		return {JOY_BUTTON_BACK: "view", JOY_BUTTON_START: "menu"}.get(e.button_index, "")
	if e is InputEventKey and not e.echo:
		return {KEY_F13: "right", KEY_F14: "steam"}.get(e.physical_keycode, "")
	return ""


static func all_buttons() -> String:
	var all := BUTTONS.keys().map(button_name)
	return ", ".join(all.slice(0, -1)) + " or " + all[-1]


## What to call the buttons to hold. `beside`: the names of the two extra ones,
## as in ExtraButtons.names, or none. `swapped`: they trade places with View
## and Menu, so the name is that of the button the player has to press.
static func names(beside: Array, swapped: bool) -> Dictionary:
	var view := ButtonIcons.word("view")
	var menu := ButtonIcons.word("menu")
	if beside.is_empty():
		return {"view": view, "menu": menu, "right": "Quick settings button"}
	if swapped:
		return {"view": beside[0], "menu": beside[1], "right": menu}
	return {"view": view, "menu": menu, "right": beside[1]}


static func button_name(button: String) -> String:
	return ButtonIcons.word(BUTTONS[button])


## Whether to write it. When the player turns it off, once more, to take it
## out; after that the emulator's own settings are left alone.
static func is_due(dir: String, c: Dictionary) -> bool:
	var mark := dir + "/fast_forward"
	if not c.is_empty():
		EmulatorFiles.write(mark, "")
		return true
	return FileAccess.file_exists(mark) and DirAccess.remove_absolute(mark) == OK


## `hold`: the button to hold, also when only Uchii's own shortcuts use it.
## While it is down RetroArch keeps all buttons from the game. It waits some
## pictures before that, so that the held button itself still works in the game.
## A game never sees the one beside the screen, so there it need not wait.
static func retroarch(c: Dictionary, hold: String) -> Dictionary:
	var out := {"input_enable_hotkey": "nul", "input_enable_hotkey_btn": "nul", "input_hotkey_device_merge": "false", "input_hotkey_block_delay": "0" if hold == "right" else "5"}
	for how: String in ["hold", "toggle"]:
		for kind: String in ["btn", "axis"]:
			out["input_%s_fast_forward_%s" % [how, kind]] = "nul"
	if hold == "right":
		out.input_enable_hotkey = "pause"
		out.input_hotkey_device_merge = "true"
	elif hold != "":
		out.input_enable_hotkey_btn = _retro(hold)
	if c.is_empty():
		return out
	if c.button == "rt":
		out["input_%s_fast_forward_axis" % c.how] = "+5"
	else:
		out["input_%s_fast_forward_btn" % c.how] = _retro(c.button)
	return out


static func _retro(button: String) -> String:
	return RETROARCH_XINPUT.get(button, RETROARCH[button]) if WindowsEmulators.is_here() else RETROARCH[button]


static func pcsx2(c: Dictionary) -> Dictionary:
	var out := {"HoldTurbo": "Keyboard/Period", "ToggleTurbo": "Keyboard/Tab"}
	if not c.is_empty():
		out[{"hold": "HoldTurbo", "toggle": "ToggleTurbo"}[c.how]] = "%s & %s" % [PCSX2[c.with], PCSX2[c.button]]
	return out


## `limited`: at a speed the player chose. Fast-forward knows none, so holding
## the buttons does something else then, see below.
static func ppsspp(c: Dictionary, limited := false) -> Dictionary:
	var out := {"Fast-forward": "1-61", "SpeedToggle": "1-68"}
	if not c.is_empty() and not (limited and c.how == "hold"):
		out[{"hold": "Fast-forward", "toggle": "SpeedToggle"}[c.how]] += "," + _ppsspp_both(c)
	return out


static func ppsspp_limited(c: Dictionary) -> Dictionary:
	return {"ControlMapping": {"Alt speed 1": _ppsspp_both(c)}} if c.get("how") == "hold" else {}


static func _ppsspp_both(c: Dictionary) -> String:
	return ppsspp_here("%s:%s" % [PPSSPP[c.with], PPSSPP[c.button]])


## On Windows an Xbox controller is another device there, with other numbers for
## its buttons, and its sticks count up where SDL's count down. From
## defaultXInputKeyMap in PPSSPP's Core/KeyMap.cpp.
const PPSSPP_XINPUT := {
	"189": "96", "190": "97", "191": "99", "188": "100", "193": "102", "194": "102", "192": "103", "195": "103", "197": "108", "196": "109", "104": "3", "109": "3",
	"4002": "4003", "4003": "4002", "4028": "4029", "4029": "4028",
}


static func ppsspp_here(value: String) -> String:
	if not WindowsEmulators.is_here():
		return value
	var out := PackedStringArray()
	for one in value.split(","):
		var now := ":".join(Array(one.split(":")).map(func(k: String) -> String:
			var number := k.trim_prefix("10-")
			return "20-" + PPSSPP_XINPUT.get(number, number) if k.begins_with("10-") else k))
		if now not in out:
			out.append(now)
	return ",".join(out)


static func ppsspp_first() -> Dictionary:
	var out := {}
	for key: String in PPSSPP_FIRST:
		out[key] = ppsspp_here(PPSSPP_FIRST[key])
	return out


## What Windows calls Xbox controllers and all that act like one. Dolphin has a
## way of its own for those, with names of its own.
static func is_xinput(pad: String) -> bool:
	return WindowsEmulators.is_here() and pad.begins_with("XInput")


static func dolphin_pad(pad: String) -> String:
	return "XInput/0/Gamepad" if is_xinput(pad) else "SDL/0/" + pad


static func dolphin_here(value: String, pad: String) -> String:
	return dolphin_names(value, true) if is_xinput(pad) else value


## With the names of that way, or of SDL.
static func dolphin_names(value: String, xinput: bool) -> String:
	const BOTH := "`Motor L` | `Motor R`"
	if value == ("Motor" if xinput else BOTH):
		return BOTH if xinput else "Motor"
	for pair: Array in [["Button S", "Button A"], ["Button E", "Button B"], ["Button W", "Button X"], ["Button N", "Button Y"]]:
		value = value.replace(pair[0 if xinput else 1], pair[1 if xinput else 0])
	return value


## `pad`: what Dolphin calls the controller. `hold`: see `retroarch`. `quiet`:
## the buttons that Uchii itself listens to while that one is held.
##
## "@(A+B)" also keeps B from the game as long as A is down. For the quiet ones
## that is all it should do, so they are here too, and "& 0" makes them nothing
## for the speed. That way no other key of Dolphin's is needed for them.
static func dolphin(c: Dictionary, pad: String, hold := "", quiet: Array = []) -> Dictionary:
	var keys := "TAB" if WindowsEmulators.is_here() else "Tab"
	if pad != "":
		var on := func(button: String) -> String: return dolphin_here("`%s:%s`" % [dolphin_pad(pad), DOLPHIN[button]], pad)
		var both := func(with: String, button: String) -> String: return "@(%s+%s)" % ["Pause" if with == "right" else on.call(with), on.call(button)]
		if not c.is_empty():
			keys += " | " + (both.call(c.with, c.button) if c.how == "hold" else "toggle(%s)" % both.call(c.with, c.button))
		for button: String in quiet if hold != "" else []:
			keys += " | (%s & 0)" % both.call(hold, button)
	return {DOLPHIN_FAST: keys}


## What it calls the keyboard.
const DOLPHIN_LINUX := "XInput2/0/Virtual core pointer"
const DOLPHIN_WINDOWS := "DInput/0/Keyboard Mouse"
const DOLPHIN_FAST := "Emulation Speed/Disable Emulation Speed Limit"
const DOLPHIN_UNDO := "Other State Hotkeys/Undo Load State"


## Has a key only for what the quick settings do.
static func dolphin_first(here := WindowsEmulators.is_here()) -> Dictionary:
	var out := {"Device": DOLPHIN_WINDOWS if here else DOLPHIN_LINUX, "General/Toggle Pause": "F10", "General/Stop": "ESCAPE" if here else "Escape", "General/Toggle Fullscreen": "@(Alt+RETURN)" if here else "@(Alt+Return)", "General/Take Screenshot": "F9", DOLPHIN_UNDO: "F12"}
	for i in range(1, 9):
		out["Load State/Load State Slot %d" % i] = "F%d" % i
		out["Save State/Save State Slot %d" % i] = "@(Shift+F%d)" % i
	return out


## It knows no two buttons together. A DS has no RT, so that one does it alone.
static func melonds(c: Dictionary) -> Dictionary:
	var rt := 0xFFFF | 0x10000 | (2 << 20) | (5 << 24)
	return {"HK_FastForward": rt if c.get("how") == "hold" else -1, "HK_FastForwardToggle": rt if c.get("how") == "toggle" else -1}
