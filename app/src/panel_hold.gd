class_name PanelHold
## The buttons of a controller that open our quick settings over a game when
## they are held, see UchiiButton for who has which.
##
## A short press stays Steam's, Game Bar's or the game's. We only listen along:
## nothing is taken from them.

const BOTH := "both"
const GUIDE := "guide"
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

