class_name SaveShelf
## Earlier saves of each game: what was here before something else took its
## place. Numbered, as a clock can be wrong. Everything here is for a worker.

const ROOT := "user://earlier"
## So many for each game, and never fewer than FEWEST to make room.
const MOST := 8
const FEWEST := 5
const MOST_BYTES := 1 << 30


static func folder(system: String, stem: String) -> String:
	return "%s/%s/%s" % [ROOT, system, stem.md5_text().left(16)]


## Puts a save there. `from` is the name of the device it is from, "" for this
## one. `state` is empty or `{ file, slot, choice, md5, disc }`. False when it could
## not be kept, and then nothing may be replaced. `spare`: the folder of the one
## that is about to come back. It stays, even if it is one too many for a while.
static func keep(system: String, stem: String, files: Dictionary, state: Dictionary, from: String, at: int, spare := "") -> bool:
	if files.is_empty() and state.is_empty():
		return true
	var mark := SaveUnit.mark(files)
	var here := all(system, stem)
	var dir := folder(system, stem)
	var n: int = here[0].n + 1 if not here.is_empty() else 1
	# The same once more is no other save. The clock in it is no reason. But it
	# is the last one again, so it must not be the next to go.
	for e: Dictionary in here:
		if e.save == mark and e.state == state.get("md5", ""):
			return e.n == n - 1 or e.dir == spare or _rename(e.dir, "%s/%d" % [dir, n])
	var part := "%s/%d.new" % [dir, n]
	_drop(part)
	DirAccess.make_dir_recursive_absolute(part)
	var good := true
	for end: String in files:
		good = good and SafeFile.write("%s/save.%s" % [part, end], files[end])
	if not state.is_empty():
		good = good and copy(state.file, part + "/state", state.md5)
		if FileAccess.file_exists(state.file + ".png"):
			copy(state.file + ".png", part + "/state.png")
	var about := {"stem": stem, "from": from, "at": at, "save": mark, "ends": files.keys(), "state": state.get("md5", ""), "slot": state.get("slot", -1), "choice": state.get("choice", ""), "disc": state.get("disc", "")}
	good = good and SafeFile.write_text(part + "/about.json", JSON.stringify(about))
	good = good and _rename(part, "%s/%d" % [dir, n])
	if not good:
		_drop(part)
		return false
	_make_room(system, stem, spare)
	return true


## A folder gets a name that is free. On Windows a virus scanner that reads one of
## its files is in the way of that, so it gets a few chances, as in SafeFile.
static func _rename(from: String, to: String) -> bool:
	return SafeFile.patiently(func() -> Variant: return true if SafeFile._rename(from, to) else null) != null


static func copy(from: String, to: String, md5 := "") -> bool:
	return SafeFile.write(to, FileAccess.get_file_as_bytes(from)) and (md5 == "" or FileAccess.get_md5(to) == md5)


## The earlier saves of a game, the last one first: `{ n, dir, from, at, save,
## ends, state, slot, choice, disc }`.
static func all(system: String, stem: String) -> Array:
	var out := []
	var dir := folder(system, stem)
	for d in DirAccess.get_directories_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		var j := StoreFiles.json("%s/%s/about.json" % [dir, d]) if d.is_valid_int() else {}
		if j.get("ends") is Array and j.get("save") is String and j.get("state") is String:
			out.append({"n": int(d), "dir": dir + "/" + d, "from": StoreFiles.text(j, "from"), "at": RommApi.whole(j.get("at")), "save": j.save, "state": j.state, "slot": RommApi.whole(j.get("slot")), "choice": StoreFiles.text(j, "choice"), "disc": StoreFiles.text(j, "disc"),
				"ends": j.ends.filter(func(e: Variant) -> bool: return e is String and e in SaveUnit.ENDS.get(system, []))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.n > b.n)
	return out


## Its files, or empty when they are not what they were.
static func files_of(e: Dictionary) -> Dictionary:
	var out := {}
	for end: String in e.ends:
		out[end] = FileAccess.get_file_as_bytes("%s/save.%s" % [e.dir, end])
	return out if SaveUnit.mark(out) == e.save else {}


static func _make_room(system: String, stem: String, spare: String) -> void:
	for e: Dictionary in all(system, stem).slice(MOST):
		if e.dir != spare:
			_drop(e.dir)
	# All games together: from the oldest on, but each keeps a few.
	var sizes := []
	var total := 0
	for s in DirAccess.get_directories_at(ROOT):
		for g in DirAccess.get_directories_at(ROOT + "/" + s):
			var dir := "%s/%s/%s" % [ROOT, s, g]
			var numbers := Array(DirAccess.get_directories_at(dir)).filter(func(d: String) -> bool: return d.is_valid_int()).map(func(d: String) -> int: return int(d))
			numbers.sort()
			for i in numbers.size():
				var one := "%s/%d" % [dir, numbers[i]]
				var bytes := 0
				for f in DirAccess.get_files_at(one):
					bytes += FileAccess.get_size(one + "/" + f)
				total += bytes
				if i < numbers.size() - FEWEST and one != spare:
					sizes.append([FileAccess.get_modified_time(one + "/about.json"), one, bytes])
	sizes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for one: Array in sizes:
		if total <= MOST_BYTES:
			break
		_drop(one[1])
		total -= one[2]


## Only ever something of ours: a numbered folder below ROOT.
static func _drop(dir: String) -> void:
	if not dir.begins_with(ROOT + "/") or dir.contains("..") or not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)
