class_name SetupReset
## "Start fresh": what goes back when the player sets Uchii up again. Look,
## controls, sounds and messages always, and of what a reset leaves alone only
## the parts they ticked.

const PARTS := {
	"home": ["home/rows", "home/widgets", "home/places", "home/sort", "home/sort_flipped", "roms/pinned"],
	"folders": ["roms/folders", "roms/left_out", "bios/folders", "bios/left_out", "roms/answers", "romm/folder"],
	"accounts": [],
}


## parts: any of "home", "folders", "accounts". Look, controls, sounds and messages always.
static func run(parts: Array) -> void:
	SettingsReset.run(SettingsReset.ALL)
	for part: Variant in parts:
		SettingsReset.run(PARTS.get(part, []))
	if "accounts" in parts:
		for service: String in Accounts.SERVICES:
			Accounts.forget(service)
