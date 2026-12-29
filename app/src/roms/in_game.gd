class_name InGame
## What can be done to an emulator from the quick settings while it runs:
## saving, going back to that, and its own menu. Only with Uchii's settings for
## it, where the keys are known.
##
## RetroArch reads commands from what it was started by. Its other way listens
## on the network, open to all on the same Wi-Fi, and stays off. The others
## have keys for it, which the X server presses.

## Key numbers of the X server: they are places on a keyboard, not letters.
const SHIFT := 50
const F1 := 67
const F3 := 69
const ESCAPE := 9

## `{ emulator: { what: the command, or the keys } }`. Tried with each, see
## NOTES.md. Cemu has nothing of the kind.
const ALL := {
	"retroarch": {"save": "SAVE_STATE", "load": "LOAD_STATE", "fast": "FAST_FORWARD", "restart": "RESET", "menu": "MENU_TOGGLE"},
	"dolphin": {"save": [SHIFT, F1], "load": [F1]},
	"melonds": {"save": [SHIFT, F1], "load": [F1]},
	"pcsx2": {"save": [F1], "load": [F3], "menu": [ESCAPE]},
	"ppsspp": {"menu": [ESCAPE]},
}


## What the panel has to know about the game under it: `{ rows, fast, saved,
## menu }`. `saved` is when the state was saved, 0 for never, -1 for unknown.
static func about(choice: String, game: Game, fast: bool) -> Dictionary:
	var id := Emulators.program_of(choice)
	if not ALL.has(id) or not Emulators.uses_ours(id):
		return {"rows": []}
	return {"rows": ALL[id].keys(), "fast": fast, "saved": saved_at(id, game), "menu": Emulators.ALL[id].name}


## These two name a state after the file of the game.
static func saved_at(id: String, game: Game) -> int:
	var file := ProjectSettings.globalize_path("user://saves/%s/states/%s" % [game.system, game.path.get_file().get_basename()])
	match id:
		"retroarch": file += ".state"
		"melonds": file += ".ml1"
		_: return -1
	return FileAccess.get_modified_time(file) if FileAccess.file_exists(file) else 0


## How long ago, short enough for a row.
static func ago(then: int, now: int) -> String:
	@warning_ignore_start("integer_division")
	var minutes := maxi(0, now - then) / 60
	if minutes < 1:
		return "Just now"
	if minutes < 60:
		return "%d min ago" % minutes
	if minutes < 24 * 60:
		return "%d h ago" % (minutes / 60)
	var days := minutes / (24 * 60)
	@warning_ignore_restore("integer_division")
	return "Yesterday" if days == 1 else "%d days ago" % days


# ---- RetroArch


## Where its commands go in. Made anew, so that nothing old is in it.
static func door(dir: String) -> String:
	var file := dir + "/commands"
	DirAccess.remove_absolute(file)
	return file if OS.execute("mkfifo", ["-m", "600", file]) == 0 else ""


## `command` with that file as what it reads. Opened for both ways, so that
## neither side waits for the other. The words are fixed and the rest are
## arguments: no name of a game is read as a command.
static func through(file: String, command: PackedStringArray) -> PackedStringArray:
	return command if file == "" else PackedStringArray(["sh", "-c", "exec \"$@\" <>\"$0\"", file]) + command


## Takes a moment: for a worker.
static func tell(file: String, word: String) -> bool:
	# Godot runs this through a shell itself, which must not fill in ours.
	return OS.execute("timeout", ["1", "sh", "-c", ButtonMap.for_shell("printf '%s\\n' \"$1\" >\"$0\""), ButtonMap.for_shell(file), word]) == 0
