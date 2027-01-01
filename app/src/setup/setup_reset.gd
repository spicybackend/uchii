class_name SetupReset
## "Start fresh": what goes back when the player sets Uchii up again. Look,
## controls, sounds and messages always, and of what a reset leaves alone only
## the parts they ticked.

## Some of them go back with a reset in the settings too, but here only when they
## are ticked: whoever keeps the home screen keeps the stores they hid, and with
## an account stays what it is used for.
const PARTS := {
	"home": ["home/rows", "home/widgets", "home/places", "home/sort", "home/sort_flipped", "roms/pinned", "games/hidden"],
	"folders": ["roms/folders", "roms/left_out", "bios/folders", "bios/left_out", "roms/answers", "romm/folder"],
	# The keys are not in the settings but in a file of their own, see Accounts.
	"accounts": ["romm/show", "romm/saves", "romm/states", "romm/send"],
}
## What no part takes back: artwork and emulators the player chose, and what
## saves belong to. A test fails when something in SettingsReset.STAYS is neither
## here nor in a part.
const KEPT := [
	"art/matches", "borders/for_game", "borders/for_system",
	"emulators/own", "emulators/settings", "emulators/for_game", "emulators/for_system", "romm/saves_left_out",
	"display/for_game", "display/for_system", "display/opened",
	"home/last_started", "activity/seen",
	# Start fresh begins the setup again by itself.
	"setup/step", "setup/games",
]


## parts: any of "home", "folders", "accounts". Look, controls, sounds and messages always.
static func keys(parts: Array) -> Array:
	var out := SettingsReset.ALL.duplicate()
	for part: String in PARTS:
		out = out.filter(func(key: String) -> bool: return key not in PARTS[part])
	for part: Variant in parts:
		out.append_array(PARTS.get(part, []))
	return out


## `also`: choices to write with it. False when it could not be done: then
## everything is as it was.
##
## The settings go first. If Uchii ends between the two files the accounts are
## still there, and nothing is gone that the player would have to find again.
static func run(parts: Array, also := {}) -> bool:
	var was := Prefs.text()
	if not Prefs.change(keys(parts), also):
		return false
	# Only these: the name a server knows this copy by is in there too.
	if "accounts" in parts and not Accounts.forget_all(Accounts.SERVICES.keys()):
		Prefs.put_back(was)
		return false
	return true
