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
const PCSX2 := {"view": "SDL-0/Back", "menu": "SDL-0/Start", "right": "Keyboard/Pause", "rt": "SDL-0/+RightTrigger", "rb": "SDL-0/RightShoulder", "lb": "SDL-0/LeftShoulder", "a": "SDL-0/FaceSouth", "b": "SDL-0/FaceEast", "x": "SDL-0/FaceWest", "y": "SDL-0/FaceNorth"}
const PPSSPP := {"view": "10-196", "menu": "10-197", "right": "1-121", "rt": "10-4036", "rb": "10-195", "lb": "10-194", "a": "10-189", "b": "10-190", "x": "10-191", "y": "10-188"}
const DOLPHIN := {"view": "Back", "menu": "Start", "rt": "Trigger R", "rb": "Shoulder R", "lb": "Shoulder L", "a": "Button S", "b": "Button E", "x": "Button W", "y": "Button N"}
## What these have when nobody chose anything. They only write that themselves
## when the whole file is missing.
const PPSSPP_FIRST := {
	"Up": "1-19,10-19", "Down": "1-20,10-20", "Left": "1-21,10-21", "Right": "1-22,10-22", "Circle": "1-52,10-190", "Cross": "1-54,10-189", "Square": "1-29,10-191", "Triangle": "1-47,10-188",
	"Start": "1-62,10-197", "Select": "1-66,10-196", "L": "1-45,10-194", "R": "1-51,10-195", "An.Up": "1-37,10-4003", "An.Down": "1-39,10-4002", "An.Left": "1-38,10-4001", "An.Right": "1-40,10-4000",
	"Analog limiter": "1-60", "RapidFire": "1-59", "Pause": "1-111,10-109,10-104,10-4034", "Pause (no menu)": "1-138", "Analog speed": "10-4036", "Rewind": "1-67", "Toggle Debugger": "1-142",
	"RightAn.Up": "10-4029", "RightAn.Down": "10-4028", "RightAn.Left": "10-4023", "RightAn.Right": "10-4022",
}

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


## What nobody changed.
static func usual(right: bool) -> Dictionary:
	return {"with": "right" if right else "view", "button": Prefs.DEFAULTS["controls/fast_button"]}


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


## In words, for the settings. `called`: see `names`.
static func words(c: Dictionary, called: Dictionary) -> String:
	return "Off" if c.is_empty() else "%s + %s" % [called[c.with], button_name(c.button)]


## A sentence for the quick settings over a game. `alone`: RT does it by itself.
static func reminder(c: Dictionary, called: Dictionary, alone: bool) -> String:
	var both := "Hold %s and press %s" % [called[c.with], button_name(c.button)]
	if alone:
		both = ("Hold " if c.how == "hold" else "Press ") + ButtonIcons.word("rt")
	return both + (" to fast forward" if c.how == "hold" else " to fast forward, and again to stop")


## Whether to write it. When the player turns it off, once more, to take it
## out; after that the emulator's own settings are left alone.
static func is_due(dir: String, c: Dictionary) -> bool:
	var mark := dir + "/fast_forward"
	if not c.is_empty():
		EmulatorFiles.write(mark, "")
		return true
	return FileAccess.file_exists(mark) and DirAccess.remove_absolute(mark) == OK


static func retroarch(c: Dictionary) -> Dictionary:
	var out := {"input_enable_hotkey": "nul", "input_enable_hotkey_btn": "nul", "input_hotkey_device_merge": "false"}
	for how: String in ["hold", "toggle"]:
		for kind: String in ["btn", "axis"]:
			out["input_%s_fast_forward_%s" % [how, kind]] = "nul"
	if c.is_empty():
		return out
	if c.with == "right":
		out.input_enable_hotkey = "pause"
		out.input_hotkey_device_merge = "true"
	else:
		out.input_enable_hotkey_btn = RETROARCH[c.with]
	if c.button == "rt":
		out["input_%s_fast_forward_axis" % c.how] = "+5"
	else:
		out["input_%s_fast_forward_btn" % c.how] = RETROARCH[c.button]
	return out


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
	return "%s:%s" % [PPSSPP[c.with], PPSSPP[c.button]]


## `pad`: what Dolphin calls the controller.
static func dolphin(c: Dictionary, pad: String) -> Dictionary:
	var keys := "Tab"
	if not c.is_empty() and pad != "":
		var on := func(button: String) -> String: return "`SDL/0/%s:%s`" % [pad, DOLPHIN[button]]
		var both := "(%s & %s)" % ["Pause" if c.with == "right" else on.call(c.with), on.call(c.button)]
		keys = "Tab | " + (both if c.how == "hold" else "toggle%s" % both)
	return {"Emulation Speed/Disable Emulation Speed Limit": keys}


static func dolphin_first() -> Dictionary:
	var out := {"Device": "XInput2/0/Virtual core pointer", "General/Toggle Pause": "F10", "General/Stop": "Escape", "General/Toggle Fullscreen": "@(Alt+Return)", "General/Take Screenshot": "F9"}
	for i in range(1, 9):
		out["Load State/Load State Slot %d" % i] = "F%d" % i
		out["Save State/Save State Slot %d" % i] = "@(Shift+F%d)" % i
	return out


## It knows no two buttons together. A DS has no RT, so that one does it alone.
static func melonds(c: Dictionary) -> Dictionary:
	var rt := 0xFFFF | 0x10000 | (2 << 20) | (5 << 24)
	return {"HK_FastForward": rt if c.get("how") == "hold" else -1, "HK_FastForwardToggle": rt if c.get("how") == "toggle" else -1}
