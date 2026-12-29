class_name RomFiles
## Games made of several files: which one to start, and which to leave out of
## the list because another one stands for them.

const SHEETS: Array[String] = ["cue", "gdi", "m3u", "ccd", "mds"]


## The files a sheet names, with their full paths.
static func parts_of(sheet: String) -> Array[String]:
	var out: Array[String] = []
	var dir := sheet.get_base_dir()
	match sheet.get_extension().to_lower():
		"ccd": return [sheet.get_basename() + ".img", sheet.get_basename() + ".sub"]
		"mds": return [sheet.get_basename() + ".mdf"]
	# Never large: anything else with this name is not a sheet.
	if FileAccess.get_size(sheet) > 1024 * 1024:
		return out
	for line in FileAccess.get_file_as_string(sheet).split("\n"):
		line = line.strip_edges().trim_prefix("\ufeff")
		var name := ""
		match sheet.get_extension().to_lower():
			"m3u":
				# What follows a # is a note, and what follows a | a label.
				name = "" if line.begins_with("#") else line.get_slice("|", 0)
			"cue":
				if line.to_upper().begins_with("FILE "):
					name = _quoted(line.substr(5))
			"gdi":
				# Number, start, kind, sector size, file, offset.
				var words := line.split(" ", false)
				if words.size() >= 6:
					name = _quoted(line.substr(line.find(words[3], line.find(words[2], line.find(words[1], words[0].length()) + words[1].length()) + words[2].length()) + words[3].length()).strip_edges())
		if name != "":
			name = name.replace("\\", "/")
			out.append((name if name.is_absolute_path() else dir + "/" + name).simplify_path())
	return out


static func _quoted(text: String) -> String:
	return text.get_slice("\"", 1) if text.begins_with("\"") else text.left(text.rfind(" ")) if text.contains(" ") else text


## `files` without the ones another file stands for. Names are compared
## without case: a card from Windows does not tell `A.BIN` from `a.bin`.
static func without_parts(files: Array[String]) -> Array[String]:
	var hidden := {}
	for file in files:
		if file.get_extension().to_lower() in SHEETS:
			for part in parts_of(file):
				if part != file:
					hidden[part.to_lower()] = true
	if hidden.is_empty():
		return files
	return files.filter(func(file: String) -> bool: return not hidden.has(file.to_lower()))
