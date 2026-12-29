class_name OwnEmulators
## Emulators the player installed and added: a program, an AppImage or a
## Flatpak, for one system, with a command that can be changed.

## Stands for the game's path in a command.
const GAME := "{game}"


## `{ id, name, kind, at, system, command }` each; what makes no sense is left
## out. `command` is what comes after the program.
static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for one: Variant in Prefs.read("emulators/own"):
		if not one is Dictionary:
			continue
		var good := true
		for k: String in ["id", "name", "kind", "at", "system", "command"]:
			good = good and one.get(k) is String and one[k] != ""
		if good and one.id.begins_with("own-") and one.kind in ["program", "flatpak"] and RomSystems.ALL.has(one.system):
			out.append(one)
	return out


static func of(id: String) -> Dictionary:
	for one in all():
		if one.id == id:
			return one
	return {}


static func for_system(system: String) -> Array[String]:
	var out: Array[String] = []
	for one in all():
		if one.system == system:
			out.append(one.id)
	return out


## Adds one and returns its id.
static func add(name: String, kind: String, at: String, system: String, command := GAME) -> String:
	var n := 1
	while not of("own-%d" % n).is_empty():
		n += 1
	var one := {"id": "own-%d" % n, "name": name, "kind": kind, "at": at, "system": system, "command": command}
	Prefs.write("emulators/own", all() + [one])
	return one.id


static func change(id: String, what: String, to: String) -> void:
	var list := all()
	for one in list:
		if one.id == id:
			one[what] = to
	Prefs.write("emulators/own", list)


static func remove(id: String) -> void:
	Prefs.write("emulators/own", all().filter(func(one: Dictionary) -> bool: return one.id != id))


## The player's Flatpak apps, `{ id, name }`, by name.
static func apps() -> Array[Dictionary]:
	var out := {}
	for dir in Emulators.flatpak_folders():
		for id in DirAccess.get_directories_at(dir + "/app") if DirAccess.dir_exists_absolute(dir + "/app") else PackedStringArray():
			if not out.has(id) and Emulators.has_flatpak(id):
				var file := dir + "/exports/share/applications/" + id + ".desktop"
				out[id] = {"id": id, "name": _name_in(FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else "", id)}
	var list: Array[Dictionary] = []
	list.assign(out.values())
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
	return list


static func _name_in(desktop: String, otherwise: String) -> String:
	for line in desktop.split("\n"):
		if line.begins_with("Name="):
			return line.trim_prefix("Name=").strip_edges()
	return otherwise


## "My Emulator" from "/apps/My_Emulator-v1.2-x86_64.AppImage".
static func name_from(path: String) -> String:
	var file := path.get_file()
	if file.get_extension().to_lower() == "appimage":
		file = file.get_basename()
	var m := RegEx.create_from_string("^(.+?)[-_ .]v?\\d").search(file)
	return (m.get_string(1) if m else file).replace("_", " ").strip_edges()


## The command as separate arguments. Quotes keep words together; nothing in
## it is ever given to a shell. The game's path goes in where GAME stands, or
## at the end.
static func arguments(command: String, game: String) -> PackedStringArray:
	var out := PackedStringArray()
	var word := ""
	var open := ""
	var started := false
	for c in command:
		if open != "":
			if c == open:
				open = ""
			else:
				word += c
		elif c in ["\"", "'"]:
			open = c
			started = true
		elif c == " ":
			if started:
				out.append(word)
			word = ""
			started = false
		else:
			word += c
			started = true
	if started:
		out.append(word)
	if not command.contains(GAME):
		out.append(GAME)
	for i in out.size():
		out[i] = out[i].replace(GAME, game)
	return out
