class_name InGame
## What can be done to an emulator from the quick settings while it runs:
## saving, going back to that, and its own menu. Only with Uchii's settings for
## it, where the keys are known.
##
## RetroArch reads commands from what it was started by. Its other way listens
## on the network, open to all on the same Wi-Fi, and stays off. The others
## have keys for it, which the X server presses.
##
## RetroArch for Windows is built without that way in, so there it gets keys
## too. Our small program presses them, and only while the game is in front.

## Key numbers of the X server: they are places on a keyboard, not letters.
const SHIFT := 50
const F1 := 67
const F3 := 69
const F11 := 95
const F12 := 96
const CTRL := 37
const TAB := 23
const ESCAPE := 9
## The same places are these numbers less 8 on Windows.
const FROM_X := 8
## What the words for RetroArch are there. The settings for a start make sure
## that it has these keys, see RetroArchSetup.
const RETRO_KEYS := {"SAVE_STATE": 68, "LOAD_STATE_SLOT": 70, "STATE_SLOT_MINUS": 72, "STATE_SLOT_PLUS": 73, "FAST_FORWARD": 65, "RESET": 43, "MENU_TOGGLE": F1}

## `{ emulator: { what: the command, or the keys } }`. Tried with each, see
## NOTES.md. Cemu cannot save a state. Its menu is there when it is not full
## screen, and the same key hides it again.
const ALL := {
	"retroarch": {"save": "SAVE_STATE", "load": "LOAD_STATE_SLOT", "fast": "FAST_FORWARD", "restart": "RESET", "menu": "MENU_TOGGLE"},
	"dolphin": {"save": [SHIFT, F1], "load": [F1], "undo": [F12]},
	"melonds": {"save": [SHIFT, F1], "load": [F1], "undo": [F12]},
	"pcsx2": {"save": [F1], "load": [F3], "menu": [ESCAPE]},
	"ppsspp": {"menu": [ESCAPE]},
	"cemu": {"screen": [CTRL, TAB], "menu": [F11]},
}
## Nobody can give these other keys, so they work with any settings.
const FIXED := ["cemu"]
## The first and the last slot, with the numbers the emulator itself shows.
## These two have a key for each, F1 to F8. The others choose in their menu.
const SLOTS := {"retroarch": [0, 9], "dolphin": [1, 8], "melonds": [1, 8]}
## Stands for the state from when the game was closed, which is in no slot.
const CLOSED := 1000


## What the panel has to know about the game under it: `{ rows, fast, menu,
## slot, slots, saved }`. `slots` are the first and last, or empty. `saved` is
## when each was saved: 0 for never, and -1 for all when that is unknown.
## `closed`: when the game was last saved as it closed, or 0.
static func about(choice: String, game: Game, fast: bool, slot: int) -> Dictionary:
	var id := Emulators.program_of(choice)
	if not ALL.has(id) or not (Emulators.uses_ours(id) or id in FIXED):
		return {"rows": []}
	var out := {"rows": ALL[id].keys(), "fast": fast, "menu": Emulators.ALL[id].name, "slot": slot, "slots": SLOTS.get(id, []), "saved": [-1]}
	out.closed = KeptState.made_at(choice, game)
	if SLOTS.has(id):
		out.rows.push_front("slot")
		out.saved = range(SLOTS[id][0], SLOTS[id][1] + 1).map(func(n: int) -> int: return saved_at(id, game, n))
	return out


## What the player can do so that closing loses nothing, where the emulator
## cannot save by itself. `rows` are the ones the panel has. It has to fit in
## one of them.
static func advice(rows: Array, id := "") -> String:
	if rows.has("save"):
		return "Sure? Use Save state first"
	return "Sure? Save in its menu first" if rows.has("menu") and id != "cemu" else "Sure? Save in the game first"


## The slot a game starts with: the one saved last, else the first.
static func first_slot(choice: String, game: Game) -> int:
	var id := Emulators.program_of(choice)
	var best: int = SLOTS.get(id, [0])[0]
	for n in range(SLOTS[id][0], SLOTS[id][1] + 1) if SLOTS.has(id) else []:
		if saved_at(id, game, n) > maxi(0, saved_at(id, game, best)):
			best = n
	return best


static func saved_at(id: String, game: Game, slot: int) -> int:
	var file := state_file(id, game, slot)
	if file == "":
		return -1
	return FileAccess.get_modified_time(file) if FileAccess.file_exists(file) else 0


## These two name a state after the file of the game.
static func state_file(id: String, game: Game, slot: int) -> String:
	var base := ProjectSettings.globalize_path("user://saves/%s/states/%s" % [game.system, game.path.get_file().get_basename()])
	match id:
		"retroarch": return base + ".state" + (str(slot) if slot > 0 else "")
		"melonds": return base + ".ml%d" % slot
	return ""


## The keys for this, in that slot.
static func keys(id: String, what: String, slot: int) -> Array:
	var out: Array = ALL[id][what].duplicate()
	if SLOTS.has(id) and what != "undo":
		out[-1] += slot - 1
	return out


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


## Presses keys for the emulator with this process. For a worker.
static func press(pid: int, all: Array) -> bool:
	if WindowsHelper.is_here():
		return WindowsHelper.run(PackedStringArray(["keys", str(pid)] + all.map(func(k: int) -> String: return str(k - FROM_X)))).begins_with("pressed")
	return XWindows.press(all)


# ---- RetroArch


## On Windows: this and the process, instead of a file.
const BY_KEYS := "keys:"
## In its folder: where its commands go in, and where its answers come out.
const DOOR := "/commands"
const ANSWERS := "/answers"


## Where its commands go in. Made anew, so that nothing old is in it.
static func door(dir: String) -> String:
	var file := dir + DOOR
	DirAccess.remove_absolute(file)
	return file if OS.execute("mkfifo", ["-m", "600", ButtonMap.for_shell(file)]) == 0 else ""


## `command` with that file as what it reads. Opened for both ways, so that
## neither side waits for the other. The words are fixed and the rest are
## arguments: no name of a game is read as a command. `answers`: what it says
## goes in a new file of that name, see PauseSigns.
static func through(file: String, command: PackedStringArray, answers := "") -> PackedStringArray:
	if file == "":
		return command
	if answers != "":
		return PackedStringArray(["sh", "-c", "a=$1; shift; : >\"$a\"; exec \"$@\" <>\"$0\" >>\"$a\"", file, answers]) + command
	return PackedStringArray(["sh", "-c", "exec \"$@\" <>\"$0\"", file]) + command


## Takes a moment: for a worker.
static func tell(file: String, word: String) -> bool:
	if file.begins_with(BY_KEYS):
		# There is no key for the rest, which is only words on the screen, and
		# writing the game's save, which it does by itself each second.
		var key: int = RETRO_KEYS.get(word.get_slice(" ", 0), 0)
		return key == 0 or press(int(file.trim_prefix(BY_KEYS)), [key])
	# Godot runs this through a shell itself, which must not fill in ours.
	return OS.execute("timeout", ["1", "sh", "-c", ButtonMap.for_shell("printf '%s\\n' \"$1\" >\"$0\""), ButtonMap.for_shell(file), word]) == 0


## From one press of a button to the next, or RetroArch takes them for one.
const STEP := 100
## What a state is called while it is out of the way.
const ASIDE := ".kept"
static var _one_by_one := Mutex.new()


## RetroArch cannot be told in which slot to save, only to go one up or down,
## and the player can do that in its menu too. So `from` is only where we think
## it is, and what it writes may belong somewhere else.
##
## All other states are locked meanwhile. RetroArch waits for a locked file, so
## when nothing comes they step aside, it writes, and they come back. What it
## wrote goes to the slot that was meant. Gives the slot RetroArch is at, or -2
## when nothing was saved. For a worker.
static func save_in(door_: String, game: Game, from: int, to: int) -> int:
	_one_by_one.lock()
	var file := state_file("retroarch", game, to)
	# Not before: a load can still have something else in that slot.
	StateBefore.keep(file)
	_go(door_, from, to)
	var others := _states(game).filter(func(f: String) -> bool: return f not in [file, file + ".png"] and not f.ends_with(ASIDE))
	var was := {file: _stamp(file)}
	_lock(others, true)
	# The game's own save first, so that both are from the same moment.
	tell(door_, "SAVE_FILES")
	tell(door_, ALL.retroarch.save)
	var got := _wait(game, was, others)
	if got == "":
		for f: String in others:
			# Never over one that could not come back.
			if not FileAccess.file_exists(f + ASIDE):
				DirAccess.rename_absolute(f, f + ASIDE)
		got = _wait(game, was, [])
	if got != "" and got != file:
		for end: String in ["", ".png"]:
			if FileAccess.file_exists(got + end):
				DirAccess.rename_absolute(got + end, file + end)
	_come_back(others, game)
	if door_.begins_with(BY_KEYS):
		# So that the game's own save on the drive is as new as the state.
		OS.delay_msec(1500)
	if got != file:
		tell(door_, "SHOW_MSG " + ("Not saved" if got == "" else "Moved to slot %d" % to))
	_one_by_one.unlock()
	if got == "":
		return -2
	var end := got.trim_prefix(state_file("retroarch", game, 0))
	return -1 if end == ".auto" else int(end)


## The state that is new since then and finished, or "".
static func _wait(game: Game, was: Dictionary, known: Array) -> String:
	for i in 25:
		OS.delay_msec(100)
		for f: String in _states(game):
			if f.ends_with(".png") or f.ends_with(ASIDE) or f in known or _stamp(f) == was.get(f, []):
				continue
			# Its picture comes after it.
			var last := []
			while last != _stamp(f) + _stamp(f + ".png"):
				last = _stamp(f) + _stamp(f + ".png")
				OS.delay_msec(500)
			return f
	return ""


## Loading can say which, but not by keys. The steps are for what RetroArch then shows.
static func load_from(door_: String, game: Game, from: int, slot: int) -> void:
	_one_by_one.lock()
	_go(door_, from, slot)
	if door_.begins_with(BY_KEYS):
		_load_in_place(tell.bind(door_, ALL.retroarch.load), game, state_file("retroarch", game, slot), slot)
	else:
		tell(door_, "%s %d" % [ALL.retroarch.load, slot])
	_one_by_one.unlock()


## Ahead of time, so that the next save does not have to wait for the steps.
static func go_to(door_: String, from: int, to: int) -> void:
	_one_by_one.lock()
	_go(door_, from, to)
	_one_by_one.unlock()


## The state from when the game was closed.
static func load_closed(door_: String, game: Game, at: int) -> void:
	_one_by_one.lock()
	if door_.begins_with(BY_KEYS):
		_load_in_place(tell.bind(door_, ALL.retroarch.load), game, KeptState.file(game), at)
	else:
		KeptStart.load_in(door_, game)
	_one_by_one.unlock()


## By keys RetroArch only loads the slot it is at, and the player may have
## changed that, so loading could bring back the wrong state and cost progress.
## For a moment all slots with a state, and the one where we think it is, hold
## the one that is wanted. `tidy` brings the others back if we end in between.
## When `wanted` is not there, none hold one, so RetroArch says so itself.
##
## The player can save in RetroArch at any moment of this. So it is noted what
## we put in the slots, and anything else in them is the player's and stays.
static func _load_in_place(load_it: Callable, game: Game, wanted: String, at: int) -> void:
	var here := state_file("retroarch", game, at)
	var all := _states(game).filter(func(f: String) -> bool: return not f.ends_with(".png") and not f.ends_with(ASIDE))
	if all == [wanted] and wanted == here:
		load_it.call()
		return
	# One that could not come back last time is the only one there is.
	if (all + [here]).any(func(f: String) -> bool: return FileAccess.file_exists(f + ASIDE)):
		print("a state is still out of the way, so none is loaded")
		return
	var is_there := FileAccess.file_exists(wanted)
	var held: Array = all + ([here] if is_there and here not in all else [])
	var ours := FileAccess.get_md5(wanted) if is_there else NOTHING
	var ready := ours != "" and _note(game, ours)
	# All copies first, so that a slot is without its state only for a moment.
	for f: String in held if is_there else []:
		DirAccess.make_dir_recursive_absolute(_copy_of(f).get_base_dir())
		ready = ready and DirAccess.copy_absolute(wanted, _copy_of(f)) == OK and FileAccess.get_md5(_copy_of(f)) == ours
	for f: String in held:
		# An empty one says that there was none.
		ready = ready and (DirAccess.rename_absolute(f, f + ASIDE) == OK if f in all else SafeFile.write_text(f + ASIDE, ""))
		if ready and is_there:
			ready = not FileAccess.file_exists(f) and DirAccess.rename_absolute(_copy_of(f), f) == OK
	if ready and load_it.call():
		OS.delay_msec(2000)
	for f: String in held:
		DirAccess.remove_absolute(_copy_of(f))
	_come_back(held, game)


static func _copy_of(state: String) -> String:
	return StateBefore.file(state) + ".loading"


## The mark of what a load puts in the slots of a game, while it does.
const LOADING := "user://loading.json"
const NOTHING := "nothing"


## `ours` as "" takes it out.
static func _note(game: Game, ours: String) -> bool:
	var all := _loading()
	if ours == "" and not all.erase(game.key()):
		return true
	if ours != "":
		all[game.key()] = ours
	return SafeFile.write_text(LOADING, JSON.stringify(all))


static func _loading() -> Dictionary:
	return SafeFile.json(LOADING)


static func _go(door_: String, from: int, to: int) -> void:
	for i in absi(to - from):
		tell(door_, "STATE_SLOT_PLUS" if to > from else "STATE_SLOT_MINUS")
		OS.delay_msec(STEP)


## All of the game's states and their pictures.
static func _states(game: Game) -> Array:
	var first := state_file("retroarch", game, 0)
	var dir := first.get_base_dir()
	return Array(DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()).filter(func(f: String) -> bool: return f.begins_with(first.get_file()) and not KeptStart.is_lead(dir + "/" + f)).map(func(f: String) -> String: return dir + "/" + f)


static func _stamp(file: String) -> Array:
	return [FileAccess.get_modified_time(file), FileAccess.get_md5(file)] if FileAccess.file_exists(file) else []


static func _lock(files: Array, on: bool) -> void:
	for f: String in files:
		if FileAccess.file_exists(f) and WindowsEmulators.is_here():
			FileAccess.set_read_only_attribute(f, on)
		elif FileAccess.file_exists(f):
			FileAccess.set_unix_permissions(f, FileAccess.UNIX_READ_OWNER if on else FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)


## What is in a slot stays when a load did not put it there: then the player
## saved it meanwhile, and the one before goes where replaced ones go.
static func _come_back(files: Array, game: Game) -> void:
	var ours := StoreFiles.text(_loading(), game.key())
	for f: String in files:
		if not FileAccess.file_exists(f + ASIDE):
			continue
		if ours != "" and FileAccess.file_exists(f):
			var is_now := FileAccess.get_md5(f)
			if is_now != ours:
				# One that cannot be read is left for the next time.
				if is_now != "":
					StateBefore.take(f + ASIDE, f)
				continue
		if FileAccess.get_size(f + ASIDE) == 0:
			if not FileAccess.file_exists(f) or DirAccess.remove_absolute(f) == OK:
				DirAccess.remove_absolute(f + ASIDE)
		else:
			DirAccess.rename_absolute(f + ASIDE, f)
	_lock(files, false)
	if ours != "" and not _states(game).any(func(f: String) -> bool: return f.ends_with(ASIDE)):
		_note(game, "")


## In case Uchii ended in the middle of it. When only the game did, a worker is
## still busy with these files, and has to finish first.
static func tidy(game: Game) -> void:
	_one_by_one.lock()
	_come_back(_states(game).map(func(f: String) -> String: return f.trim_suffix(ASIDE)), game)
	_one_by_one.unlock()
