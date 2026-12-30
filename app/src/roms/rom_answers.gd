class_name RomAnswers
## What the player said about folders whose files do not say their system, and
## the words for asking. Kept in `roms/answers`, see RomScan.

const PREF := "roms/answers"
## Takes an answer back, so that Uchii asks again.
const FORGET := "forget"


## `{ folder: system or RomScan.NOTHING }`, without what no version of Uchii
## would have written.
static func all() -> Dictionary:
	var out := {}
	var kept: Dictionary = Prefs.read(PREF)
	for path: Variant in kept:
		if path is String and kept[path] is String and (kept[path] == RomScan.NOTHING or RomSystems.ALL.has(kept[path])):
			out[path] = kept[path]
	return out


static func give(path: String, id: String) -> void:
	var to: Dictionary = Prefs.read(PREF).duplicate()
	if id == FORGET:
		to.erase(path)
	else:
		to[path] = id
	Prefs.write(PREF, to)


static func name_of(answer: String) -> String:
	return "Not games" if answer == RomScan.NOTHING else RomSystems.name_of(answer)


## The systems these files could be for. `now` is the answer there is, or "".
static func rows(files: Array, now: String) -> Array:
	var types := {}
	for file: String in files:
		types[file.get_extension().to_lower()] = true
	if files.is_empty():
		# The card is not here, or all its files are gone.
		for ext: String in RomSystems.SHARED:
			types[ext] = true
	var icon := func(id: String, usual: String) -> String: return "check-circle" if id == now else "circle" if now != "" else usual
	var out := []
	for id: String in RomSystems.ALL:
		if id == now or types.keys().any(func(ext: String) -> bool: return RomSystems.takes(id, ext)):
			out.append([id, icon.call(id, "game-controller"), RomSystems.name_of(id), ""])
	out.append([RomScan.NOTHING, icon.call(RomScan.NOTHING, "x"), "These are not games", ""])
	if now != "":
		out.append([FORGET, "arrow-counter-clockwise", "Take this answer back", ""])
	return out


static func note(path: String, files: Array) -> String:
	var out := RomPlaces.short(path)
	if files.is_empty():
		return out + (": nothing in it asks for an answer now" if DirAccess.dir_exists_absolute(path) else " is not here now")
	out += ": " + ", ".join(files.slice(0, 3))
	return out + (" and %d more" % (files.size() - 3) if files.size() > 3 else "")


## What came of an answer: `[title, detail]`.
static func words(library: RomLibrary, path: String, id: String) -> Array:
	var name_ := path.get_file()
	if id == RomScan.NOTHING:
		return ["%s is left out now" % name_, "You said these are not games"]
	if id == FORGET:
		return ["Uchii asks about %s again" % name_, ""]
	var files: Array = library.answered.get(RomPlaces.real(path), [])
	var n := library.of(id).filter(func(g: Game) -> bool: return g.path.get_file() in files).size()
	return ["%s for %s" % ["1 game" if n == 1 else "%d games" % n if n > 0 else "No games", RomSystems.name_of(id)], name_]
