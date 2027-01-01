class_name ControlsReset
## Back to the controls Uchii starts with. The choices are taken out, not
## written again, so that a later version can have better ones.

const BUTTONS := UchiiButton.KEYS
const SHORTCUTS := ["controls/fast_button", "controls/save_button", "controls/load_button"]
const WII := [WiiControls.KIND, WiiControls.FOR_GAME, WiiControls.BUTTONS]
const ALL := BUTTONS + SHORTCUTS + WII + ["controls/fast_how", FastSpeed.PREF, "controls/icons", "controls/icons_colour", "controls/swap_confirm"]


static func run(keys: Array) -> void:
	for key: String in keys:
		Prefs.remove(key)


static func is_needed(keys: Array) -> bool:
	return keys.any(func(key: String) -> bool:
		if key == UchiiButton.HANDHELD:
			# Choosing the usual one again changes nothing.
			return UchiiButton.on_handheld() != UchiiButton.usual()
		return Prefs.read(key) != Prefs.DEFAULTS[key])


## What goes back, in one sentence.
static func words(has_shortcuts: bool) -> String:
	var all := ["the Uchii button, on every controller", "the button that confirms", "the button icons and their colours"]
	if has_shortcuts:
		all.append("the shortcuts in emulated games")
	all.append("the controllers for Wii games")
	return "These go back to how they were at first: %s, and %s." % [", ".join(all.slice(0, -1)), all[-1]]
