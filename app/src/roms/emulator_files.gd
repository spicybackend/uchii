class_name EmulatorFiles
## Writes the settings files of Uchii's own copies of the settings, and links
## their save folders to the lasting ones. Never used on the player's files.


## What is in a settings file, "" when there is none, and null when somebody else
## holds it and it cannot be read now. Who wants to write it back has to stop
## then, or all that the player set up in the emulator is gone.
static func text(path: String) -> Variant:
	if not SafeFile.mend(path):
		return null
	if not FileAccess.file_exists(path):
		return ""
	var all: Variant = SafeFile.whole(path)
	# PPSSPP starts its files with a mark that is no text.
	return null if all == null else (all as PackedByteArray).get_string_from_utf8().trim_prefix("\uFEFF")


## Sets values in a file with `[sections]` and `key = value` lines, the form
## most emulators use. `first`: only when the file is new, so what the player
## changed in the emulator stays. `always`: at every start. Both are
## `{ section: { key: value } }`, "" being the part before any section. A
## value of null takes the line out. True when all of it is in the file now.
static func ini(path: String, first: Dictionary, always: Dictionary, between := " = ") -> bool:
	var lines: Array[String] = []
	var all: Variant = text(path)
	if all == null:
		return false
	# One that is empty is from a drive that was full.
	var is_new: bool = all == ""
	if not is_new:
		lines.assign(all.replace("\r\n", "\n").split("\n"))
		while not lines.is_empty() and lines[-1] == "":
			lines.pop_back()
	var before := lines.duplicate()
	_join(lines)
	for values: Dictionary in [first, always] if is_new else [always]:
		for section: String in values:
			for key: String in values[section]:
				_put(lines, section, key, "" if values[section][key] == null else key + between + str(values[section][key]))
	return write(path, "\n".join(lines) + "\n") if is_new or lines != before else true


## Uchii 0.4.0 did not know the ends of lines on Windows, and wrote a section
## again when it was there. What came last was meant.
static func _join(lines: Array[String]) -> void:
	var seen := {}
	var again: Array[int] = []
	for i in lines.size():
		if lines[i].begins_with("[") and seen.has(lines[i]):
			again.append(i)
		seen[lines[i]] = true
	again.reverse()
	var late := []
	for i in again:
		var end := i + 1
		while end < lines.size() and not lines[end].begins_with("["):
			end += 1
		late.push_front(lines.slice(i, end))
		for n in end - i:
			lines.remove_at(i)
	for part: Array in late:
		for line: String in part.slice(1):
			if line.contains("="):
				_put(lines, part[0].trim_prefix("[").trim_suffix("]"), line.get_slice("=", 0).strip_edges(), line)


## An empty `line` takes the one there out.
static func _put(lines: Array[String], section: String, key: String, line: String) -> void:
	var at := 0
	if section != "":
		at = lines.find("[" + section + "]") + 1
		if at == 0 and line == "":
			return
		if at == 0:
			lines.append("[" + section + "]")
			lines.append(line)
			return
	var end := at
	while end < lines.size() and not lines[end].begins_with("["):
		if lines[end].get_slice("=", 0).strip_edges() == key:
			if line == "":
				lines.remove_at(end)
			else:
				lines[end] = line
			return
		end += 1
	if line == "":
		return
	while end > at and lines[end - 1].strip_edges() == "":
		end -= 1
	lines.insert(end, line)


## The value of one key as it stands there, or null. Of a section that is there
## twice the last one counts, as in `_join`.
static func read(path: String, section: String, key: String) -> Variant:
	var all: Variant = text(path)
	return read_in(all, section, key) if all != null else null


## The same in a text that was read already.
static func read_in(all: String, section: String, key: String) -> Variant:
	var at := ""
	var found: Variant = null
	var is_new := true
	for line: String in all.split("\n"):
		if line.begins_with("["):
			at = line.strip_edges().trim_prefix("[").trim_suffix("]")
			is_new = true
		elif is_new and at == section and line.contains("=") and line.get_slice("=", 0).strip_edges() == key:
			found = line.substr(line.find("=") + 1).strip_edges()
			is_new = false
	return found


## The values of these keys in the part before any section, without quotes.
static func values(path: String, keys: Array) -> Dictionary:
	var all: Variant = text(path)
	return values_in(all, keys) if all != null else {}


## The same in a text that was read already.
static func values_in(all: String, keys: Array) -> Dictionary:
	var out := {}
	for line in all.split("\n"):
		if line.begins_with("["):
			break
		var key := line.get_slice("=", 0).strip_edges()
		if key in keys and line.contains("="):
			out[key] = line.substr(line.find("=") + 1).strip_edges().trim_prefix("\"").trim_suffix("\"")
	return out


## On a full drive the old file stays. One the emulator closed to other users,
## as a key can be in it, stays closed.
static func write(path: String, now: String) -> bool:
	const OTHERS := FileAccess.UNIX_READ_GROUP | FileAccess.UNIX_READ_OTHER
	var is_private := OS.get_name() != "Windows" and FileAccess.file_exists(path) and FileAccess.get_unix_permissions(path) & OTHERS == 0
	return SafeFile.write_text(path, now, is_private)


## Makes `at`, inside an emulator's settings, lead to `to`, a folder with
## saves. If there is a real folder with files already, those move over first.
static func lead(at: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	DirAccess.make_dir_recursive_absolute(at.get_base_dir())
	var d := DirAccess.open(at.get_base_dir())
	if d.is_link(at):
		if d.read_link(at) == to:
			return
		d.remove(at)
	elif d.dir_exists(at):
		if not _move_all(at, to):
			# Something could not move: leave it, a save is worth more than order.
			return
	if WindowsEmulators.is_here():
		WindowsEmulators.lead(at, to)
	else:
		d.create_link(to, at)


static func _move_all(from: String, to: String) -> bool:
	DirAccess.make_dir_recursive_absolute(to)
	var good := true
	for f in DirAccess.get_files_at(from):
		var there := to + "/" + f
		good = (not FileAccess.file_exists(there) and DirAccess.rename_absolute(from + "/" + f, there) == OK) and good
	for f in DirAccess.get_directories_at(from):
		good = _move_all(from + "/" + f, to + "/" + f) and good
	return good and DirAccess.remove_absolute(from) == OK
