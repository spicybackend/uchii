class_name ButtonWords
## The choices of UchiiButton in words, for every page that names one.


## What to call a choice, short.
static func name_of(use: String, device: Dictionary) -> String:
	if UchiiButton.key_of(use) >= 0:
		return ButtonAnswer.name_of(UchiiButton.key_of(use))
	match use:
		UchiiButton.OFF: return "None"
		PanelHold.BOTH: return PanelHold.both_name()
		PanelHold.GUIDE: return PanelHold.guide_name()
	return ExtraButtons.name_of(use, device)


## The same for a connected controller, where two of them have to be held.
static func on_pad(use: String) -> String:
	return ("Hold " if use in [PanelHold.BOTH, PanelHold.GUIDE] else "") + name_of(use, {})


## A name in the middle of a sentence.
static func inside(name: String) -> String:
	return "the " + name.substr(4) if name.begins_with("The ") else name


## Two lines: what the handheld's choice does, and what came of the others.
static func explain(choice: String, device: Dictionary) -> Array:
	var left := inside(Handheld.in_words(device, "left"))
	var right := inside(Handheld.in_words(device, "right"))
	var both: String = device.called.both
	var steams := "%s are Steam's in games." % (both.left(1).to_upper() + both.substr(1))
	match UchiiButton.row(choice):
		"menu": return ["Menu opens quick settings, so %s is the game's Menu now." % right, "View and %s trade places too." % left]
		"view": return ["View opens quick settings, so %s is the game's View now." % left, "Menu and %s trade places too." % right]
		"back": return ["%s opens quick settings. Nothing had to trade places." % name_of(choice, device), steams]
		"left", "right": return ["%s opens quick settings." % Handheld.in_words(device, choice), "View and Menu stay the game's."]
	if choice == PanelHold.BOTH:
		return ["Hold %s in a game, and quick settings open." % PanelHold.both_name(), steams]
	return ["No button opens quick settings in a game.", steams]


## For the row that opens the page. `how`: see ButtonMap.
static func value(buttons: ButtonMap) -> String:
	if buttons.is_here():
		return {"failed": "Could not be set", "setting": "Setting it"}.get(buttons.how, name_of(UchiiButton.on_handheld(), buttons.device()))
	return on_pad(UchiiButton.others())
