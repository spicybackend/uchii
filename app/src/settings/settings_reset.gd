class_name SettingsReset
## Back to how Uchii was at first: the look, or everything. The choices are
## taken out, not written again, so that a later version can have better ones.
##
## Every setting has its place in here. A test fails when a new one has none.

const LOOK := ["look/theme", "look/clock_24", "look/dark_from", "look/light_from", "theme_pocket/mode", "theme_pocket/accent", "theme_pocket/custom"]
const OTHERS := [
	"sound/on", "reports/auto", "art/covers", "art/trailers", "games/hidden", "roms/covers", "roms/resume", "roms/pause", "roms/whole_covers",
	"romm/show", "romm/saves", "romm/states", "romm/send", "updates/every",
	"messages/games", "messages/covers", "messages/downloads", "messages/saves", "messages/emulators", "messages/achievements", "messages/version", "messages/ring",
	"achievements/unlocked", "achievements/progress", "achievements/leaderboards", "achievements/sound",
]
const ALL := LOOK + ControlsReset.ALL + OTHERS
## What stays, and why. Nothing here is a matter of taste: it took the player
## work, or saves could seem lost without it.
const STAYS := {
	"home/rows": "how the home screen is arranged", "home/widgets": "how the home screen is arranged", "home/places": "how the home screen is arranged",
	"home/sort": "how the home screen is arranged", "home/sort_flipped": "how the home screen is arranged", "roms/pinned": "how the home screen is arranged",
	"roms/folders": "folders", "roms/left_out": "folders", "bios/folders": "folders", "bios/left_out": "folders", "roms/answers": "folders", "romm/folder": "folders",
	"art/matches": "artwork the player chose", "borders/for_game": "artwork the player chose", "borders/for_system": "artwork the player chose",
	"emulators/own": "emulators the player added",
	"emulators/settings": "saves belong to these", "emulators/for_game": "saves belong to these", "emulators/for_system": "saves belong to these",
	"romm/saves_left_out": "saves belong to these",
	"display/for_game": "belongs to the emulators, with a way back on its page", "display/for_system": "belongs to the emulators, with a way back on its page", "display/opened": "a note of Uchii's own",
	"setup/step": "a note of Uchii's own", "setup/games": "a note of Uchii's own",
	"home/last_started": "a note of Uchii's own", "activity/seen": "a note of Uchii's own",
}
const WORDS := "Look, sounds, messages, controls and every other choice in here go back to how they were at first. These stay: your games and home screen, accounts, folders, emulators, saves and artwork."


static func run(keys: Array) -> void:
	ControlsReset.run(keys)


static func is_needed(keys: Array) -> bool:
	return ControlsReset.is_needed(keys)
