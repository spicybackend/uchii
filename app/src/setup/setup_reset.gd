class_name SetupReset
## "Start fresh": what goes back when the player sets Uchii up again. Look,
## controls, sounds and messages always, and of what a reset leaves alone only
## the parts they ticked.

const PARTS := {
	"home": ["home/rows", "home/widgets", "home/places", "home/sort", "home/sort_flipped", "roms/pinned"],
	"folders": ["roms/folders", "roms/left_out", "bios/folders", "bios/left_out", "roms/answers", "romm/folder"],
	# They are not in the settings but in a file of their own, see Accounts.
	"accounts": [],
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
static func run(parts: Array) -> void:
	var keys := SettingsReset.ALL.duplicate()
	for part: Variant in parts:
		keys.append_array(PARTS.get(part, []))
	SettingsReset.run(keys)
	if "accounts" in parts:
		# One by one: the name a server knows this copy by is in there too.
		for service: String in Accounts.SERVICES:
			Accounts.forget(service)
