class_name KeptState
## The state a game is left with when it closes, and the one before that. They
## have a folder of their own, so none of the player's slots is ever touched.
##
## RetroArch writes the state itself when it ends, see AutoState. After that,
## or at the next start if Uchii was gone by then, it moves here. So while a
## game runs, nothing RetroArch does can reach the last one.

const PREF := "roms/keep"
const NOTES := "user://closed.json"
## Seconds. Whoever leaves sooner has not got anywhere: that must not take the
## place of a state from a real game.
const SHORT := 10
## The game's own save is written right after the state. One that is later than
## this by so many seconds is from another time.
const TOGETHER := 10
static var _lock := Mutex.new()


static func is_possible(choice: String) -> bool:
	return choice.begins_with("ra:") and Emulators.uses_ours("retroarch") and OS.get_name() in ["Linux", "Windows"]


## Whether a game that starts now is saved when it closes.
static func is_on(choice: String) -> bool:
	return is_possible(choice) and Prefs.read(PREF)


## What can be said about closing this game: "yes", "maybe" when it was never
## tried, or "no".
static func promise(choice: String, game: Game) -> String:
	var all := notes()
	if not is_possible(choice) or _is_hardcore() or _cannot(all, choice).has(game.key()):
		return "no"
	return "yes" if of(all, game).get("now", {}).get("with") == choice else "maybe"


## In RetroAchievements' hardcore mode a state can be saved but never loaded.
static func _is_hardcore() -> bool:
	const KEYS := ["cheevos_enable", "cheevos_hardcore_mode_enable"]
	var v := EmulatorFiles.values(_config(), KEYS)
	return v.get(KEYS[0]) == "true" and v.get(KEYS[1], "true") == "true"


static func _config() -> String:
	return ProjectSettings.globalize_path("user://emulators/retroarch/config/retroarch/retroarch.cfg")


# ---- where they are


static func file(game: Game) -> String:
	return ProjectSettings.globalize_path("user://saves/%s/closed/%s.state" % [game.system, game.path.get_file().get_basename()])


static func older(game: Game) -> String:
	return file(game).get_base_dir() + "/before/" + file(game).get_file()


## Where RetroArch writes it.
static func fresh(game: Game) -> String:
	return InGame.state_file("retroarch", game, 0) + ".auto"


# ---- before a start


## Brings in what the last time left behind, if Uchii was not there to do it.
## Has to come before a newer state is fetched from a server: taken in after
## that, an old one would push the new one aside. Gives what there is to tell
## about that last time, see RomPlayer.kept, or nothing.
static func take_left(choice: String, game: Game, keeps: bool) -> Dictionary:
	if not left_open(game).is_empty():
		return finish_late(game)
	if keeps and FileAccess.file_exists(fresh(game)):
		# From a time when RetroArch did this for the player by itself.
		finish(choice, game, 0, true, false)
	return {}


## Notes that the game runs. Gives the same as `take_left`, if that was not
## done yet.
static func begin(choice: String, game: Game, keeps: bool) -> Dictionary:
	KeptStart.clear(game)
	if keeps and AutoState.went_on_by_itself(_config(), ProjectSettings.globalize_path("user://emulators/retroarch")):
		Prefs.write(RomResume.PREF, true)
	var out := take_left(choice, game, keeps)
	_change(func(all: Dictionary) -> void:
		var its := of(all, game)
		its.open = {"with": choice, "since": str(int(Time.get_unix_time_from_system())), "pid": "0"}
		if keeps:
			its.open.keeps = "yes"
		all.games[game.key()] = its)
	return out


## For a time nobody saw the end of. Says also `with` what it ran, and `late`.
static func finish_late(game: Game) -> Dictionary:
	var last := left_open(game)
	var out := finish(last.with, game, int(last.since), last.has("keeps"), false)
	out.merge({"with": last.with, "late": true})
	return out


## Which process it is, to find it again after Uchii was gone.
static func is_run_by(game: Game, pid: int) -> void:
	_change(func(all: Dictionary) -> void:
		if of(all, game).has("open"):
			all.games[game.key()].open.pid = str(pid))


## `{ with, since, pid, keeps }` of a time nobody saw the end of, or nothing.
static func left_open(game: Game) -> Dictionary:
	var o: Variant = of(notes(), game).get("open")
	return o if o is Dictionary and o.get("with") is String else {}


static func all_left_open() -> Array:
	var all := notes()
	return all.games.keys().filter(func(key: String) -> bool: return all.games[key] is Dictionary and all.games[key].has("open"))


## An emulator outlives Uchii when only that is ended.
static func still_runs(game: Game) -> bool:
	var pid := int(left_open(game).get("pid", "0"))
	if WindowsEmulators.is_here():
		var out := []
		return pid > 0 and OS.execute("tasklist", ["/NH", "/FI", "PID eq %d" % pid], out) == 0 and "".join(out).to_lower().contains("retroarch.exe")
	var f := FileAccess.open("/proc/%d/cmdline" % pid, FileAccess.READ) if pid > 0 else null
	return f != null and "\n".join(GameCloser.split(f.get_buffer(1 << 18))).contains(game.path.get_file())


# ---- while it runs


## When the last one was made, or 0 if there is none for this core.
static func made_at(choice: String, game: Game) -> int:
	var n: Variant = of(notes(), game).get("now")
	return FileAccess.get_modified_time(file(game)) if is_possible(choice) and n is Dictionary and n.get("with") == choice and FileAccess.file_exists(file(game)) else 0


## RetroArch writes one now. A large state can take longer than an emulator
## usually gets to end.
static func is_written(game: Game) -> bool:
	var path := fresh(game)
	return FileAccess.file_exists(path) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(path) < 3.0


# ---- after the end


## Takes in what RetroArch wrote. `since`: when the game started, in Unix time.
## `keeps`: RetroArch was told to save. `well`: it ended without a fault. Gives
## `{ how, state, picture, saves }`; how is
##   "kept"    a new state is here
##   "cannot"  this core has none, and the player was not told yet
##   "full", "broken"  only half of it was written
##   ""        nothing to say
static func finish(choice: String, game: Game, since: int, keeps: bool, well: bool) -> Dictionary:
	var how := _take_in(choice, game, since, well) if keeps else ""
	_change(func(all: Dictionary) -> void:
		var its := of(all, game)
		its.erase("open")
		if how != "kept" and its.get("now") is Dictionary:
			its.now.later = "yes"
		all.games[game.key()] = its)
	var is_new := how == "kept"
	var picture := file(game) + ".png"
	return {
		"how": how, "state": file(game) if is_new else "", "picture": picture if is_new and FileAccess.file_exists(picture) else "",
		"saves": GameSaves.of(choice, game, since),
	}


static func _take_in(choice: String, game: Game, since: int, well: bool) -> String:
	KeptStart.clear(game)
	var new := fresh(game)
	if not FileAccess.file_exists(new):
		return _note_cannot(choice, game) if well and Time.get_unix_time_from_system() - since >= SHORT else ""
	if not StateFile.is_whole(new):
		var how := "full" if SafeFile.is_full(new.get_base_dir(), 0) else "broken"
		_remove(new)
		return how
	var at := FileAccess.get_modified_time(new)
	if at - since < SHORT and made_at(choice, game) > 0:
		_remove(new)
		return ""
	DirAccess.make_dir_recursive_absolute(older(game).get_base_dir())
	# A new name needs no room, and each step leaves both states somewhere.
	if FileAccess.file_exists(file(game)):
		_move(file(game), older(game))
	if not _move(new, file(game)):
		return "broken"
	_change(func(all: Dictionary) -> void:
		var its := of(all, game)
		if its.get("now") is Dictionary:
			its.before = its.now
			its.before.later = "yes"
		its.now = {"with": choice, "at": str(at), "save": _mark(game, at)}
		_cannot(all, choice).erase(game.key())
		all.games[game.key()] = its)
	return "kept"


## One from another device is in its place now, see SaveState.
static func took(choice: String, game: Game) -> void:
	_change(func(all: Dictionary) -> void:
		var its := of(all, game)
		its.now = {"with": choice, "at": str(FileAccess.get_modified_time(file(game))), "save": RomResume.save_of(game)}
		all.games[game.key()] = its)


## Makes room for it. Nothing is lost if that never comes.
static func step_back(game: Game) -> void:
	DirAccess.make_dir_recursive_absolute(older(game).get_base_dir())
	if FileAccess.file_exists(file(game)) and _move(file(game), older(game)):
		_change(func(all: Dictionary) -> void:
			var its := of(all, game)
			if its.get("now") is Dictionary:
				its.before = its.now
				its.erase("now")
			all.games[game.key()] = its)


## The game did not start with it.
static func forget(game: Game) -> void:
	_change(func(all: Dictionary) -> void:
		var its := of(all, game)
		its.erase("now")
		all.games[game.key()] = its)


## With its picture, if it has one.
static func _move(from: String, to: String) -> bool:
	if DirAccess.rename_absolute(from, to) != OK:
		return false
	if FileAccess.file_exists(from + ".png"):
		DirAccess.rename_absolute(from + ".png", to + ".png")
	elif FileAccess.file_exists(to + ".png"):
		DirAccess.remove_absolute(to + ".png")
	return true


static func _remove(path: String) -> void:
	for end: String in ["", ".png"]:
		if FileAccess.file_exists(path + end):
			DirAccess.remove_absolute(path + end)


## What the game itself had saved when the state was made. "?" fits nothing:
## the save was changed later, and nobody knows what is in it.
static func _mark(game: Game, at: int) -> String:
	for f in GameSaves.by_name(game):
		if f.get_extension() != "rtc" and FileAccess.get_modified_time(f) > at + TOGETHER:
			return "?"
	return RomResume.save_of(game)


## Each game counts by itself, as one core can do it in some and not in others.
## The player is told only once for each core.
static func _note_cannot(choice: String, game: Game) -> String:
	var is_first := [false]
	_change(func(all: Dictionary) -> void:
		var list := _cannot(all, choice)
		is_first[0] = list.is_empty()
		if game.key() not in list:
			list.append(game.key())
		all.cannot[choice] = list)
	return "cannot" if is_first[0] else ""


# ---- the notes


static func notes() -> Dictionary:
	var d: Variant = StoreFiles.parse(StoreFiles.whole(NOTES))
	var out: Dictionary = d if d is Dictionary else {}
	for part: String in ["games", "cannot"]:
		if not out.get(part) is Dictionary:
			out[part] = {}
	return out


static func of(all: Dictionary, game: Game) -> Dictionary:
	var d: Variant = all.games.get(game.key())
	return d if d is Dictionary else {}


static func _cannot(all: Dictionary, choice: String) -> Array:
	var a: Variant = all.cannot.get(choice)
	return a if a is Array else []


static func _change(how: Callable) -> void:
	_lock.lock()
	var all := notes()
	how.call(all)
	SafeFile.write_text(NOTES, JSON.stringify(all))
	_lock.unlock()
