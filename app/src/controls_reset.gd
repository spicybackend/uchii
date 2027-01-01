class_name ControlsReset
## Back to the controls Uchii starts with. The choices are taken out, not
## written again, so that a later version can have better ones.

const BUTTONS := ["controls/own_menus", "controls/own_in_games", "controls/swap_legion"]
const SHORTCUTS := ["controls/fast_with", "controls/fast_button", "controls/save_button", "controls/load_button"]
const WII := [WiiControls.KIND, WiiControls.FOR_GAME, WiiControls.BUTTONS]
const ALL := UchiiButton.KEYS + BUTTONS + PanelHold.KEYS + SHORTCUTS + WII + ["controls/fast_how", FastSpeed.PREF, "controls/icons", "controls/icons_colour", "controls/swap_confirm"]


static func run(keys: Array) -> void:
	for key: String in keys:
		Prefs.remove(key)


static func is_needed(keys: Array) -> bool:
	return keys.any(func(key: String) -> bool: return Prefs.read(key) != Prefs.DEFAULTS[key])


## What goes back, in one sentence. `device`: see Handheld, or empty.
static func words(device: Dictionary, has_shortcuts: bool) -> String:
	var all := ["the button that confirms", "the button icons and their colours"]
	if not device.is_empty():
		all.push_front("the buttons on your " + device.name)
	if has_shortcuts:
		all.append("the shortcuts in emulated games")
	all.append("what opens the quick settings over a game")
	all.append("the controllers for Wii games")
	return "These go back to how they were at first: %s, and %s." % [", ".join(all.slice(0, -1)), all[-1]]
