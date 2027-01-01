class_name Ps2Disc
## The number on a PlayStation 2 disc, "SLES-12345". The folders of a game on a
## memory card begin with it, so without it nobody can tell whose a save is.
##
## PCSX2 says it when the game runs, and that counts most. Before that it is read
## from the disc, or, as packed ones cannot be read here, comes from the player's
## RomM server. All of it is noted, so a large library is read once. For a worker.

const NOTES := "user://ps2_discs.json"
const RUN := "run"
const FILE := "file"
const SERVER := "server"

static var _lock := Mutex.new()


## "" when it is not known.
static func of(path: String) -> String:
	return learn([[path, ""]]).get(path, "")


## The same for many: `[path, what the server says or ""]` each. Gives `{ path:
## number }`.
static func learn(games: Array) -> Dictionary:
	_lock.lock()
	var all := _notes()
	var is_new := false
	var out := {}
	for one: Array in games:
		var n: Variant = all.get(one[0])
		var size := FileAccess.get_size(one[0]) if FileAccess.file_exists(one[0]) else -1
		if not n is Dictionary or n.get("size") != str(size):
			n = {"size": str(size), "serial": clean(RomSniff.disc_of(one[0])) if size > 0 else "", "from": FILE}
			all[one[0]] = n
			is_new = true
		if StoreFiles.text(n, "serial") == "" and clean(one[1]) != "":
			n.merge({"serial": clean(one[1]), "from": SERVER}, true)
			is_new = true
		out[one[0]] = clean(StoreFiles.text(n, "serial"))
	if is_new:
		SafeFile.write_text(NOTES, JSON.stringify(all))
	_lock.unlock()
	return out


## What PCSX2 said as the game began, see Pcsx2State.disc.
static func ran(path: String, disc: String) -> void:
	var serial := clean(disc.get_slice(" ", 0))
	if serial == "" or not FileAccess.file_exists(path):
		return
	_lock.lock()
	var all := _notes()
	all[path] = {"size": str(FileAccess.get_size(path)), "serial": serial, "from": RUN}
	SafeFile.write_text(NOTES, JSON.stringify(all))
	_lock.unlock()


## `{ number: [path] }` of all that are known and still here. Two games that are
## the same disc use one save.
static func owners() -> Dictionary:
	_lock.lock()
	var all := _notes()
	_lock.unlock()
	var out := {}
	for path: String in all:
		var serial := clean(StoreFiles.text(all[path], "serial")) if all[path] is Dictionary else ""
		if serial != "" and FileAccess.file_exists(path):
			out.get_or_add(serial, []).append(path)
	return out


## "SLES_123.45" and "SLES-12345" alike. "" for anything else.
static func clean(text: String) -> String:
	var m := RegEx.create_from_string("^([A-Z]{4})[-_]?([0-9]{3})\\.?([0-9]{2})\\z").search(text.to_upper())
	return "%s-%s%s" % [m.get_string(1), m.get_string(2), m.get_string(3)] if m else ""


static func _notes() -> Dictionary:
	SafeFile.mend(NOTES)
	return StoreFiles.json(NOTES)
