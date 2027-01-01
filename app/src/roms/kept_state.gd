class_name KeptState
## The state a game is left with when it closes, and the one before that. They
## have a folder of their own, so none of the player's slots is ever touched.
##
## The emulator writes the state itself when it ends, see AutoState and
## Pcsx2State. After that, or at the next start if Uchii was gone by then, it
## moves here. So while a game runs, nothing the emulator does can reach the
## last one.
##
## It always writes one. If the player chose to close without saving, that one
## is thrown away instead. The choice is noted before the emulator hears of it,
## so that it counts also when Uchii is ended in between.

const NOTES := "user://closed.json"
## Seconds. Whoever leaves sooner has not got anywhere: that must not take the
## place of a state from a real game.
const SHORT := 10
## The game's own save is written right after the state. One that is later than
## this by so many seconds is from another time.
const TOGETHER := 10
## A choice is about the close that follows it. If Uchii was ended before it
## could ask, the game went on, and what it writes much later is another matter.
const HOLDS := 150
const SAVE := "save"
const DROP := "drop"
## Only to start again with other settings. If the game does not run well with
## those, the last place is still the one from before.
const AGAIN := "again"
static var _lock := Mutex.new()
## `{ key of a game: when it began }`, in milliseconds that no clock changes.
static var _began := {}
## `{ card: [folder] }` that went from the memory cards of a PlayStation 2 while
## the last game ran. Only the player can have deleted those.
static var gone := {}


static func is_possible(choice: String) -> bool:
	if choice == Pcsx2State.ID:
		return Pcsx2State.is_possible()
	return choice.begins_with("ra:") and Emulators.uses_ours("retroarch") and OS.get_name() in ["Linux", "Windows"]


## What can be said about closing this game: "yes", "maybe" when it was never
## tried, or "no".
static func promise(choice: String, game: Game) -> String:
	var all := notes()
	if not is_possible(choice) or (Pcsx2State.is_hardcore() if choice == Pcsx2State.ID else _is_hardcore()) or _cannot(all, choice).has(game.key()):
		return "no"
	# Starting again proves it just as well.
	return "yes" if ["now", "again"].any(func(part: String) -> bool: return of(all, game).get(part, {}).get("with") == choice) else "maybe"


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


## The one from starting again. It counts until the game is closed the next time.
static func again(game: Game) -> String:
	return file(game).get_base_dir() + "/again/" + file(game).get_file()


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
	if keeps and choice.begins_with("ra:") and FileAccess.file_exists(fresh(game)):
		# From a time when RetroArch did this for the player by itself.
		finish(choice, game, 0, true, false)
	return {}


## Notes that the game runs. Gives the same as `take_left`, if that was not
## done yet.
static func begin(choice: String, game: Game, keeps: bool) -> Dictionary:
	KeptStart.clear(game)
	gone = {}
	if keeps and choice.begins_with("ra:") and AutoState.goes_on_by_itself(_config()):
		Prefs.write(RomResume.PREF, true)
	var out := take_left(choice, game, keeps)
	var now := str(int(Time.get_unix_time_from_system()))
	_lock.lock()
	_began[game.key()] = Time.get_ticks_msec()
	_lock.unlock()
	var cards := {}
	var had := {}
	if keeps and choice == Pcsx2State.ID:
		Pcsx2State.tidy()
		had = Pcsx2State.left_there()
		cards = Ps2Card.marks(Pcsx2State.cards())
	change(func(all: Dictionary) -> void:
		var its := of(all, game)
		its.open = {"with": choice, "since": now, "pid": "0"}
		if keeps and choice == Pcsx2State.ID:
			its.open.cards = cards
			its.open.had = had
			# What it writes from now on is not from a game that ran before.
			for key: String in all.games:
				var other: Variant = all.games[key].get("open") if all.games[key] is Dictionary else null
				if key != game.key() and other is Dictionary and not other.has("until"):
					other.until = now
		if keeps:
			its.open.keeps = "yes"
		all.games[game.key()] = its)
	return out


## For a time nobody saw the end of. Says also `with` what it ran, and `late`.
static func finish_late(game: Game) -> Dictionary:
	var last := left_open(game)
	if str(last.with).begins_with("ra:"):
		InGame.tidy(game)
	var out := finish(last.with, game, int(last.since), last.has("keeps"), false)
	out.merge({"with": last.with, "late": true})
	return out


## What the player wants to happen with the place of the game that closes now.
static func choose(game: Game, what: String) -> void:
	change(func(all: Dictionary) -> void:
		var its := of(all, game)
		if its.get("open") is Dictionary:
			its.open.choice = what
			its.open.chosen = str(int(Time.get_unix_time_from_system()))
			all.games[game.key()] = its)


static func _chosen(open: Dictionary, at: int) -> String:
	return str(open.get("choice", "")) if at <= int(open.get("chosen", "0")) + HOLDS else ""


## It did not start after all, so there is no time that somebody has to end.
static func never_ran(game: Game) -> void:
	change(func(all: Dictionary) -> void:
		if of(all, game).has("open"):
			all.games[game.key()].erase("open"))


## Which process it is, to find it again after Uchii was gone.
static func is_run_by(game: Game, pid: int) -> void:
	change(func(all: Dictionary) -> void:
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
		return pid > 0 and WindowsEmulators.runs(Emulators.program_of(str(left_open(game).get("with", ""))), pid)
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
	if game.system == "ps2":
		return Pcsx2State.is_written()
	var path := fresh(game)
	return FileAccess.file_exists(path) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(path) < 3.0


# ---- after the end


## Takes in what the emulator wrote. `since`: when the game started, in Unix time.
## `keeps`: the emulator was told to save. `well`: it ended without a fault. Gives
## `{ how, state, picture, saves, dropped }`; how is
##   "kept"    a new state is here
##   "cannot"  this core has none, and the player was not told yet
##   "full", "broken"  only half of it was written
##   ""        nothing to say
## `dropped`: the player did not want this place.
static func finish(choice: String, game: Game, since: int, keeps: bool, well: bool) -> Dictionary:
	var open := left_open(game)
	since = _by_this_clock(game, since)
	if choice == Pcsx2State.ID and not open.has("until"):
		Ps2Disc.ran(game.path, Pcsx2State.disc(since))
	var cards := Ps2Card.marks(Pcsx2State.cards()) if keeps and choice == Pcsx2State.ID else {}
	gone = Ps2Card.gone(open.cards, cards) if open.get("cards") is Dictionary and not open.has("until") else {}
	var how := _take_in(choice, game, since, well, open, cards) if keeps else ""
	var is_again := how == AGAIN
	if is_again:
		how = "kept"
	change(func(all: Dictionary) -> void:
		var its := of(all, game)
		if keeps and choice == Pcsx2State.ID:
			# Another game may have written since, if one ran in between.
			Pcsx2State.add_own(its, open.get("cards") if not open.has("until") else null, cards)
		its.erase("open")
		if (how != "kept" or is_again) and its.get("now") is Dictionary:
			its.now.later = "yes"
		all.games[game.key()] = its)
	var is_new := how == "kept" and not is_again
	var picture := file(game) + ".png"
	return {
		"how": how, "state": file(game) if is_new else "", "picture": picture if is_new and FileAccess.file_exists(picture) else "",
		"saves": GameSaves.of(choice, game, since), "dropped": open.get("choice") == DROP,
	}


## `since` by the clock as it is now. If that was set back while the game ran,
## the game would seem to end before it began. Time asleep may not be counted, so
## this only ever makes it earlier.
static func _by_this_clock(game: Game, since: int) -> int:
	_lock.lock()
	var began: int = _began.get(game.key(), -1)
	var is_known := _began.has(game.key())
	_lock.unlock()
	return mini(since, floori(Time.get_unix_time_from_system() - (Time.get_ticks_msec() - began) / 1000.0)) if is_known else since


static func _take_in(choice: String, game: Game, since: int, well: bool, open: Dictionary, cards: Dictionary) -> String:
	KeptStart.clear(game)
	var new := Pcsx2State.fresh(since, int(open.get("until", "0")), open.get("had"), Ps2Disc.of(game.path)) if choice == Pcsx2State.ID else fresh(game)
	if not FileAccess.file_exists(new):
		if _chosen(open, 0) == DROP:
			_no_more(game)
			return ""
		# PCSX2 can always do it but for a disc without a number. If it did not,
		# the player left it in a way that does not save, or it could not write.
		if choice == Pcsx2State.ID and Pcsx2State.disc(since) != "":
			return "" if _chosen(open, 0) not in [SAVE, AGAIN] else "full" if SafeFile.is_full(Pcsx2State.folder(), 0) else "broken"
		return _note_cannot(choice, game) if well and Time.get_unix_time_from_system() - since >= SHORT else ""
	var at := FileAccess.get_modified_time(new)
	var chosen := _chosen(open, at)
	if chosen == DROP:
		_no_more(game)
		_remove(new)
		return ""
	# Waits until a virus scanner has done with it.
	SafeFile.opened(new)
	if not (Pcsx2State.is_whole(new) if choice == Pcsx2State.ID else StateFile.is_whole(new)):
		var how := "full" if SafeFile.is_full(new.get_base_dir(), 0) else "broken"
		# One that somebody else holds right now can be whole.
		if FileAccess.open(new, FileAccess.READ) != null:
			_remove(new)
		return how
	# Before the start: the clock was set back, and nobody knows how long it was.
	if at >= since and at - since < SHORT and chosen not in [SAVE, AGAIN] and made_at(choice, game) > 0:
		_remove(new)
		return ""
	if chosen == AGAIN:
		return _take_apart(choice, game, since, at, new, open, cards)
	DirAccess.make_dir_recursive_absolute(older(game).get_base_dir())
	var about := _about(choice, game, since, at, new, open, cards)
	if not _replace(new, file(game), older(game)):
		if not FileAccess.file_exists(file(game)):
			# The last one could not go back either. It counts where it is.
			_note_step_back(game)
		return "broken"
	change(func(all: Dictionary) -> void:
		var its := of(all, game)
		if its.get("now") is Dictionary:
			its.before = its.now
			its.before.later = "yes"
		its.now = about
		its.erase("again")
		_cannot(all, choice).erase(game.key())
		all.games[game.key()] = its)
	_remove(again(game))
	return "kept"


## What is noted with a new one. `slot_at`: when the newest slot was saved. If the
## clock was ahead then, that slot looks newer than this for hours.
static func _about(choice: String, game: Game, since: int, at: int, new: String, open: Dictionary, cards: Dictionary) -> Dictionary:
	var out := Pcsx2State.about(new, since, cards, open.has("until")) if choice == Pcsx2State.ID else {"save": _mark(game, at)}
	var slot := Pcsx2State._slot_at(out.disc) if choice == Pcsx2State.ID else InGame.saved_at("retroarch", game, InGame.first_slot(choice, game))
	return out.merged({"with": choice, "at": str(at), "slot_at": str(slot)})


## Gives `new` the name `to`, and what is there goes to `aside`. A new name needs
## no room, and each step leaves both somewhere. If the new one cannot get its
## place, the other goes back to it.
static func _replace(new: String, to: String, aside: String) -> bool:
	var has_one := FileAccess.file_exists(to)
	if has_one and not _move(to, aside):
		return false
	if _move(new, to):
		return true
	if has_one:
		_move(aside, to)
	return false


## The place for starting again, beside the others.
static func _take_apart(choice: String, game: Game, since: int, at: int, new: String, open: Dictionary, cards: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(again(game).get_base_dir())
	var about := _about(choice, game, since, at, new, open, cards)
	if not _replace(new, again(game), again(game) + ".old"):
		return "broken"
	_remove(again(game) + ".old")
	change(func(all: Dictionary) -> void:
		var its := of(all, game)
		its.again = about
		_cannot(all, choice).erase(game.key())
		all.games[game.key()] = its)
	return AGAIN


## The game goes back to its last place. The file stays, so that nothing the
## player did is gone for good because of a setting that did not work.
static func _no_more(game: Game) -> void:
	change(func(all: Dictionary) -> void:
		var its := of(all, game)
		if its.erase("again"):
			all.games[game.key()] = its)


## The game did not start with that one.
static func forget_again(game: Game) -> void:
	_no_more(game)


## One from another device is in its place now, see SaveState.
static func took(choice: String, game: Game, disc := "") -> void:
	var about := Pcsx2State.about_fetched(file(game), disc) if choice == Pcsx2State.ID else {"save": RomResume.save_of(game)}
	about.merge({"with": choice, "at": str(FileAccess.get_modified_time(file(game)))})
	change(func(all: Dictionary) -> void:
		var its := of(all, game)
		its.now = about
		its.erase("again")
		all.games[game.key()] = its)


## Makes room for it. Nothing is lost if that never comes.
static func step_back(game: Game) -> void:
	DirAccess.make_dir_recursive_absolute(older(game).get_base_dir())
	if FileAccess.file_exists(file(game)) and _move(file(game), older(game)):
		_note_step_back(game)


static func _note_step_back(game: Game) -> void:
	change(func(all: Dictionary) -> void:
		var its := of(all, game)
		if its.get("now") is Dictionary:
			its.before = its.now
			its.erase("now")
		all.games[game.key()] = its)


## The game did not start with it. The files stay.
static func forget(game: Game, all_of_them := false) -> void:
	change(func(all: Dictionary) -> void:
		var its := of(all, game)
		its.erase("now")
		its.erase("again")
		if all_of_them:
			its.erase("before")
			its.erase("slot")
		all.games[game.key()] = its)


## With its picture, if it has one.
static func _move(from: String, to: String) -> bool:
	if not SafeFile.move(from, to):
		return false
	if FileAccess.file_exists(from + ".png"):
		SafeFile.move(from + ".png", to + ".png")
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
	change(func(all: Dictionary) -> void:
		var list := _cannot(all, choice)
		is_first[0] = list.is_empty()
		if game.key() not in list:
			list.append(game.key())
		all.cannot[choice] = list)
	return "cannot" if is_first[0] else ""


# ---- the notes


static func notes() -> Dictionary:
	return _whole(SafeFile.json(NOTES))


static func _whole(out: Dictionary) -> Dictionary:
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


static func change(how: Callable) -> void:
	_lock.lock()
	var was: Variant = SafeFile.json_or_null(NOTES)
	var all := _whole(was if was != null else {})
	how.call(all)
	# Without what was in there, the last places of all other games would go.
	if was != null:
		SafeFile.write_text(NOTES, JSON.stringify(all))
	else:
		SafeFile.could_not(NOTES)
	_lock.unlock()
