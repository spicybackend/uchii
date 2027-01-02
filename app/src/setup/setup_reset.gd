class_name SetupReset
## "Start fresh": what goes back when the player sets Uchii up again. Look,
## controls, sounds and messages always, and of what a reset leaves alone only
## the parts they ticked.

const FILE := "user://reset.json"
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

## Its note is there, but cannot be read. Until a start that can, no setting and
## no key is written: that reset would take it away again.
static var is_held := false


## parts: any of "home", "folders", "accounts". Look, controls, sounds and messages always.
static func keys(parts: Array) -> Array:
	var out := SettingsReset.ALL.duplicate()
	for part: String in PARTS:
		out = out.filter(func(key: String) -> bool: return key not in PARTS[part])
	for part: Variant in parts:
		out.append_array(PARTS.get(part, []))
	return out


## `also`: choices to write with it. False when nothing was done.
##
## The note about it is the moment of no return: from then on it is finished, at
## the next start if it has to be. Each file gets the id of the reset with the
## first write that works, also if that is for a later choice of the player. So
## nobody has to note which are done, and nothing is taken back twice.
static func run(parts: Array, also := {}) -> bool:
	# One that is still open would be lost under this one.
	if not finish() or FileAccess.file_exists(FILE + SafeFile.PART):
		return false
	var id := Crypto.new().generate_random_bytes(8).hex_encode()
	if not SafeFile.write_text(FILE, JSON.stringify({"id": id, "parts": parts, "also": also})):
		return false
	finish()
	return true


## Does what is left of the last one. Before anything else reads settings or
## accounts, and only in the Uchii with the home screen: the others run beside it.
static func finish() -> bool:
	if FileAccess.file_exists(FILE + SafeFile.PART):
		# It never got its name, and the player was told that it did not work.
		DirAccess.remove_absolute(FILE + SafeFile.PART)
	var is_there := FileAccess.file_exists(FILE)
	var all: Variant = SafeFile.whole(FILE) if is_there else null
	is_held = is_there and all == null
	if all == null:
		return not is_there
	var r: Variant = StoreFiles.parse((all as PackedByteArray).get_string_from_utf8())
	if r is Dictionary and r.get("id") is String and r.get("parts") is Array and r.get("also") is Dictionary:
		var good := _has(Prefs.FILE, r.id) or Prefs.reset(r.id, keys(r.parts), r.also)
		if "accounts" in r.parts and not _has(Accounts.FILE, r.id):
			good = Accounts.reset(r.id) and good
		if not good:
			return false
	DirAccess.remove_absolute(FILE)
	return true


static func _has(path: String, id: String) -> bool:
	var all: Variant = SafeFile.whole(path) if FileAccess.file_exists(path) else null
	return all != null and (all as PackedByteArray).get_string_from_utf8().contains(id)
