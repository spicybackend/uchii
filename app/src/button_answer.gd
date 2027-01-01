class_name ButtonAnswer
## What Uchii says to a button the player pressed: whether it can open the quick
## settings, and how. Nobody can keep a press of a connected controller from the
## game, so it depends on what else has use for that button.

## The numbers Linux has for the buttons every game needs, and where they are,
## as ButtonIcons calls it. Two places differ with the maker, see `place_of`.
const NEEDED := {
	0x130: "bottom", 0x131: "right", 0x133: "left", 0x134: "top", 0x136: "lb", 0x137: "rb", 0x138: "lt", 0x139: "rt",
	0x13a: "view", 0x13b: "menu", 0x13d: "ls", 0x13e: "rs", 0x220: "dpad", 0x221: "dpad", 0x222: "dpad", 0x223: "dpad",
}
const STICKS := {"ls": "the left stick", "rs": "the right stick", "dpad": "the D-pad"}
## Buttons with a name of their own.
const NAMES := {0x224: "Left back button", 0x225: "Right back button", 0x226: "Lower left back button", 0x227: "Lower right back button", 0xa7: "Share button"}
const C := 0x132
const Z := 0x135
const FIRST_EXTRA := 0x13f
const HAPPY := 0x2c0
const SONY := "054c"
const NINTENDO := "057e"
const EIGHT_BIT_DO := "2dc8"


## `{ good, use, is_own, id, pad, name, mark, title, text, how }`. `use`: what to
## keep as the choice, see UchiiButton. `is_own`: for the handheld itself, else
## for the controller `id`. `mark`: for Look.glyph, or "".
static func _make(more: Dictionary) -> Dictionary:
	return {"good": false, "use": "", "is_own": false, "id": "", "pad": "", "name": "", "mark": "", "title": "", "text": "", "how": ""}.merged(more, true)


## A button of the handheld that InputPlumber can give other work, or BOTH.
static func on_handheld(use: String, device: Dictionary) -> Dictionary:
	if use == PanelHold.BOTH:
		return _make({"good": true, "use": use, "is_own": true, "name": PanelHold.both_name(), "title": PanelHold.both_name(), "text": "On your %s, in games. Hold both for about half a second. The game gets them too, so it may pause." % device.name, "how": "Hold them"})
	var name := ExtraButtons.name_of(use, device)
	var text := "On your %s. Nothing else uses it, so a short press opens quick settings." % device.name
	if UchiiButton.is_traded(use):
		text = "%s becomes the game's %s, so the game still has one. A short press opens quick settings." % [Handheld.in_words(device, "left" if use == "view" else "right"), name]
	elif use in UchiiButton.FOUR:
		text = "On your %s. A short press opens quick settings." % device.name
	return _make({"good": true, "use": use, "is_own": true, "name": name, "mark": ButtonIcons.mark(use) if UchiiButton.is_traded(use) else "", "title": name, "text": text, "how": "Short press"})


## Buttons of a connected controller that were down together. `pad`: as
## PadWatch.pads has it. `places`: what Godot, or Steam, makes of the same press:
## it knows controllers that number their buttons in another way.
static func on_pad(pad: Dictionary, buttons: Array, places: Array = []) -> Dictionary:
	var name := PadList.nice(pad.name)
	var out := {"id": pad.id, "pad": name}
	if buttons.has(PadWatch.VIEW) and buttons.has(PadWatch.MENU):
		return _make(out.merged({"good": true, "use": PanelHold.BOTH, "name": PanelHold.both_name(), "title": PanelHold.both_name(), "text": "On your %s. Hold both for about half a second. The game gets them too, so it may pause." % name, "how": "Hold them"}))
	for b: int in buttons:
		if is_needed(b, pad):
			return needed(place_of(b, pad.id), pad)
	for place: String in places:
		if place not in ["ls", "rs"]:
			return needed(place, pad)
	if buttons.has(PadWatch.GUIDE):
		return _make(out.merged({"good": true, "use": PanelHold.GUIDE, "name": PanelHold.guide_name(), "mark": "icon:power", "title": PanelHold.guide_name(), "text": "On your %s. A short press stays as it is, so hold it for about half a second. Shortcuts in emulated games stay on %s." % [name, ButtonIcons.word("view")], "how": "Hold it"}))
	var called := name_of(buttons[0])
	return _make(out.merged({"good": true, "use": UchiiButton.KEY + str(buttons[0]), "name": called, "title": called, "text": "On your %s. Nothing else uses it, so a short press opens quick settings. Shortcuts in emulated games stay on %s." % [name, ButtonIcons.word("view")], "how": "Short press"}))


## `place`: as in NEEDED.
static func needed(place: String, pad: Dictionary) -> Dictionary:
	var called: String = STICKS.get(place, ButtonIcons.word(place))
	var out := {"id": pad.get("id", ""), "name": called, "mark": "" if STICKS.has(place) else ButtonIcons.mark(place), "title": "Games need " + called, "how": "Cannot be used"}
	if place in ["view", "menu"]:
		out.text = "Nothing can stand in for it on this controller. Hold %s together instead, or press another button." % PanelHold.both_name()
	elif STICKS.has(place):
		out.text = "Press a button that games have no use for, such as one on the back."
	else:
		out.text = "Did you press a back button? It only repeats %s. " % called
		out.text += "Switch the controller to D mode, then try again." if is_by(pad, EIGHT_BIT_DO) else "Its maker's app may give it a signal of its own."
	return _make(out)


static func silence() -> Dictionary:
	return _make({"title": "Uchii heard nothing", "text": "Some buttons send nothing to the computer. Try the app of the controller's maker, or another button."})


static func is_by(pad: Dictionary, vendor: String) -> bool:
	return str(pad.get("id", "")).begins_with(vendor + ":")


## Many older controllers only count their buttons, and then C and Z are two of
## the four in front. On an 8BitDo in D mode they are on the back, and a
## controller that has only Z has its Capture button there.
static func is_needed(button: int, pad: Dictionary) -> bool:
	if button in [C, Z]:
		return not (is_by(pad, EIGHT_BIT_DO) or (button == Z and not PadWatch.has_bit(pad.get("keys", ""), C)))
	return NEEDED.has(button)


## Xbox controllers say X and Y by their letters, the others by their places.
static func place_of(button: int, id: String) -> String:
	if id.get_slice(":", 0) in [SONY, NINTENDO]:
		return {0x133: "top", 0x134: "left"}.get(button, NEEDED.get(button, "bottom"))
	return NEEDED.get(button, {C: "left", Z: "rb"}.get(button, "bottom"))


## What to call one that has no name: most only have a number.
static func name_of(button: int) -> String:
	if NAMES.has(button):
		return NAMES[button]
	var n: int = {C: 1, Z: 2, FIRST_EXTRA: 3}.get(button, button - HAPPY + 4 if button >= HAPPY and button < HAPPY + 40 else 0)
	return "Extra button %d" % n if n > 0 else "Extra button"
