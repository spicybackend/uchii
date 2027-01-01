class_name PanelHold
## Which buttons of a controller open our quick settings over a game when they
## are held. The handheld's own controls and the ones that are connected each
## have a choice, as most handhelds have a spare button for it and an ordinary
## controller has none.
##
## A short press stays Steam's, Game Bar's or the game's. We only listen along:
## nothing is taken from them.

## The handheld's own, one of OWN_NAMES. Its spare button has a key of its own,
## "controls/own_in_games", which the page with the handheld's buttons changes.
const OWN := "controls/open_own"
## The connected ones, one of `names`.
const OTHER := "controls/open_other"
const KEYS := [OWN, OTHER]
const BOTH := "both"
const GUIDE := "guide"
const EITHER := "either"
const OFF := "off"
## How long to hold, in milliseconds. Steam and Windows take a short press of
## the Xbox button, and games one of the others. helper/windows.c has it too.
const LONG := 600
## Held View closes the panel at once, and the rest of that press must not open
## it again. In milliseconds.
const REST := 1000


## What the button in the middle is called on the controller in use.
static func guide_name() -> String:
	return {"playstation": "PS button", "nintendo": "Home button", "deck": "Steam button"}.get(ButtonIcons.now(), "Xbox button")


static func both_name() -> String:
	return "%s + %s" % [ButtonIcons.word("view"), ButtonIcons.word("menu")]


## The choices for connected controllers, in words.
static func names() -> Dictionary:
	return {BOTH: "Hold " + both_name(), GUIDE: "Hold " + guide_name(), EITHER: "Either of them", OFF: "Off"}


static func other() -> String:
	var now: Variant = Prefs.read(OTHER)
	return now if now in [BOTH, GUIDE, EITHER, OFF] else BOTH


## "button" is the spare one beside the screen.
static func own() -> String:
	return "button" if Prefs.read("controls/own_in_games") else BOTH if Prefs.read(OWN) == BOTH else OFF


static func choose_own(to: String) -> void:
	Prefs.write("controls/own_in_games", to == "button")
	Prefs.write(OWN, BOTH if to == BOTH else OFF)


## `what`: BOTH or GUIDE, held on the handheld itself or on another controller.
static func opens(what: String, is_own: bool) -> bool:
	return own() == what if is_own else other() in [what, EITHER]


static func is_any(has_own: bool) -> bool:
	return other() != OFF or (has_own and own() == BOTH)
