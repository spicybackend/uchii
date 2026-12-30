class_name RommRemove
## Removes a game that Uchii downloaded, and nothing else: only files in our
## record, only where we put them, and only as we put them there. Whatever else
## is in its folder stays, such as saves.
##
## Both answer with `[how, bytes]`. `how` is
## "ok"       all that is still there is as it came
## "changed"  something is not, so all of it stays
## "stuck"    a file could not be removed

const WHY := {
	"changed": "It has changed since Uchii fetched it, so Uchii leaves it alone.",
	"stuck": "Uchii could not remove it. Is the card or drive locked?",
}


## Takes a while for a large file whose time is not the same: a card can lose
## that, and then only the content tells. On a worker.
static func look(r: Dictionary) -> Array:
	var bytes := 0
	for f: Array in r.files:
		var path: String = r.dir + "/" + f[0]
		if not RommPlaces.is_taken(path):
			continue
		if not _is_ours(path, f):
			return ["changed", 0]
		bytes += int(f[1])
	return ["ok", bytes]


static func _is_ours(path: String, f: Array) -> bool:
	# With a link anywhere on the way it is a file somewhere else.
	if RomPlaces.real(path) != path or not FileAccess.file_exists(path) or FileAccess.get_size(path) != int(f[1]):
		return false
	return FileAccess.get_modified_time(path) == int(f[2]) or (f[3] != "" and FileAccess.get_md5(path) == f[3])


## On a worker.
static func remove(r: Dictionary) -> Array:
	# The player may have thought about it for long.
	var out := look(r)
	if out[0] != "ok":
		return out
	for f: Array in r.files:
		var path: String = r.dir + "/" + f[0]
		if RommPlaces.is_taken(path) and DirAccess.remove_absolute(path) != OK:
			return ["stuck", 0]
	if r.folder:
		_drop_empty(r)
	RommRecord.forget(r)
	return out


## The folders the game had, the inner ones first, if nothing is left in them.
static func _drop_empty(r: Dictionary) -> void:
	var folders := {}
	for f: Array in r.files:
		var at: String = String(f[0]).get_base_dir()
		while at != "":
			folders[at] = true
			at = at.get_base_dir()
	var all := folders.keys()
	all.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	for at: String in all:
		var path: String = r.dir + "/" + at
		var d := DirAccess.open(path) if RomPlaces.real(path) == path else null
		if d == null:
			continue
		d.include_hidden = true
		if d.get_files().is_empty() and d.get_directories().is_empty():
			DirAccess.remove_absolute(path)
