class_name RomMenus
extends RefCounted
## The settings pages for ROMs: folders, BIOS files, systems.

var _library: RomLibrary
## Opens a menu: title, rows, what to do with a pick, bright, note.
var _menu: Callable
## Opens any other layer, and closes the one on top.
var _open: Callable
var _close: Callable
var emulators: EmulatorMenus
## Opens the menu for where downloads go.
var choose_folder := Callable()
## Looks again and tells the player what came of it. It gets a function for the
## words, or an empty one for the number of new games.
var look_again := func(_words: Callable) -> void: _library.look()


func _init(library: RomLibrary, installer: FlatpakInstall, menu: Callable, open: Callable, close: Callable) -> void:
	emulators = EmulatorMenus.new(library, installer, menu, open, close)
	_library = library
	_menu = menu
	_open = open
	_close = close


func main() -> void:
	_menu.call("Emulated games", func() -> Array:
		var rows := [
			["roms", "folder", "ROM folders", _count(RomPlaces.games().size(), "folder")],
			["bios", "cpu", "BIOS folders", _count(RomPlaces.bios().size(), "folder")],
			["systems", "game-controller", "Systems", _count(_library.systems_shown().size(), "system")],
			["emulators", "stack", "Emulators", _count(_library.installed.size(), "emulator")],
			["covers", "image", "Covers from libretro", "On" if Prefs.read("roms/covers") else "Off"],
			["resume", "play", "Start at your last saved state", "On" if Prefs.read(RomResume.PREF) else "Off"],
		]
		if Accounts.has("romm"):
			rows.append(["server", "cloud", "Games on your RomM server", "On" if Prefs.read(RommLibrary.SHOW) else "Off"])
			rows.append(["downloads", "download-simple", "Downloads go to", RomPlaces.short(RommPlaces.folder(), 24)])
		var answers := RomAnswers.all()
		if not answers.is_empty():
			rows.insert(1, ["answers", "check-circle", "Your answers about folders", _count(answers.size(), "folder")])
		if not _library.unclear.is_empty():
			rows.push_front(["ask", "question", "Which system are these for?", _count(_library.unclear.size(), "folder")])
		return rows
	, _picked)


func _picked(id: String) -> void:
	match id:
		"roms": folders("roms")
		"bios": folders("bios")
		"systems": systems()
		"emulators": emulators.main()
		"covers": Prefs.write("roms/covers", not Prefs.read("roms/covers"))
		"resume": Prefs.flip(RomResume.PREF)
		"server":
			Prefs.flip(RommLibrary.SHOW)
			_library.changed.emit()
		"downloads": choose_folder.call()
		"ask": unclear()
		"answers": answered()


static func _count(n: int, what: String) -> String:
	return "None yet" if n == 0 else "1 " + what if n == 1 else "%d %ss" % [n, what]


# ---- folders


func folders(kind: String) -> void:
	var note := "Any folder will do, tidy or not. Uchii never changes your own files." if kind == "roms" else "Uchii knows a BIOS file by what is in it, so its name and place do not matter."
	_menu.call("ROM folders" if kind == "roms" else "BIOS folders", func() -> Array:
		var rows := []
		var added: Array = Prefs.read(kind + "/folders")
		for path in RomPlaces.games() if kind == "roms" else RomPlaces.bios():
			var value := "Added by you" if path in added else "Found"
			rows.append([path, "folder", RomPlaces.short(path, 34), value if DirAccess.dir_exists_absolute(path) else "Not here now"])
		rows.append(["add", "folder-plus", "Add a folder", ""])
		return rows
	, func(id: String) -> void:
		if id == "add":
			_add(kind)
		else:
			_folder(kind, id)
	, false, note)


func _add(kind: String) -> void:
	var p := FolderPicker.new("Where are your games?" if kind == "roms" else "Where are your BIOS files?")
	p.picked.connect(func(path: String) -> void:
		RomPlaces.add(kind, path)
		_close.call()
		if kind == "roms":
			look_again.call(Callable())
		else:
			_library.look())
	_open.call(p)


func _folder(kind: String, path: String) -> void:
	_menu.call(path.get_file(), func() -> Array: return [
		["scan", "arrows-clockwise", "Look in it again", ""],
		["remove", "x", "Take it off the list", ""],
	], func(id: String) -> void:
		_close.call()
		if id == "remove":
			RomPlaces.remove(kind, path)
		if id == "scan" and kind == "roms":
			look_again.call(Callable())
		else:
			_library.look()
	, false, RomPlaces.short(path) + ". Taking it off the list leaves the files as they are.")


# ---- folders whose files do not say their system


func unclear() -> void:
	if _library.unclear.size() == 1:
		ask(_library.unclear.keys()[0])
		return
	_menu.call("Which system are these for?", func() -> Array:
		var rows := []
		for path: String in _library.unclear:
			rows.append([path, "folder", RomPlaces.short(path, 34), _count(_library.unclear[path].size(), "file")])
		return rows if not rows.is_empty() else [["", "check-circle", "All clear now", ""]]
	, func(id: String) -> void:
		if _library.unclear.has(id):
			ask(id)
		else:
			_close.call())


func ask(path: String) -> void:
	var files: Array = _library.unclear.get(path, [])
	_menu.call("Which system are these for?", func() -> Array: return RomAnswers.rows(files, ""), func(id: String) -> void:
		RomAnswers.give(path, id)
		_library.unclear.erase(path)
		_close.call()
		look_again.call(RomAnswers.words.bind(_library, path, id))
	, false, RomAnswers.note(path, files))


## What the player answered before, to change it.
func answered() -> void:
	_menu.call("Your answers about folders", func() -> Array:
		var all := RomAnswers.all()
		var rows := []
		for path: String in all:
			rows.append([path, "folder", RomPlaces.short(path, 34), RomAnswers.name_of(all[path])])
		return rows if not rows.is_empty() else [["", "check-circle", "None now", ""]]
	, func(path: String) -> void:
		if path == "":
			_close.call()
		else:
			_change(path)
	, false, "Uchii asked about these, as their files do not say which system they are for.")


func _change(path: String) -> void:
	var files: Array = _library.answered.get(RomPlaces.real(path), [])
	_menu.call("Which system are these for?", func() -> Array: return RomAnswers.rows(files, RomAnswers.all().get(path, "")), func(id: String) -> void:
		var is_new: bool = id != RomAnswers.all().get(path, "")
		_close.call()
		if is_new:
			RomAnswers.give(path, id)
			look_again.call(RomAnswers.words.bind(_library, path, id))
	, false, RomAnswers.note(path, files))


# ---- systems


func systems() -> void:
	_menu.call("Systems", func() -> Array:
		var rows := []
		for id in _library.systems_shown():
			var state := _library.state_of(id)
			rows.append([id, "check-circle" if state[0] in ["ready", "some"] else "warning-circle", RomSystems.name_of(id), state[1] if state[0] != "ready" else _library.tile(id).count_text()])
		return rows if not rows.is_empty() else [["", "folder", "No games found yet", ""]]
	, func(id: String) -> void:
		if id != "":
			system(id)
		else:
			_close.call())


func system(id: String) -> void:
	var note := func() -> String: return "%s. %s." % [_library.tile(id).count_text(), _library.state_of(id)[1]]
	_menu.call(RomSystems.name_of(id), func() -> Array: return system_rows(id), func(pick: String) -> void:
		match pick:
			"bios": folders("bios")
			"choose": emulators.choose(id)
			"own": emulators.add_own(id)
			"shape":
				CoverShape.flip(id)
				# A page that is open below shows it at once.
				_library.changed.emit()
			_: emulators.emulator(pick)
	, false, note)


## Before a game that cannot work: a black screen would explain nothing.
func warn_bios(g: Game, anyway: Callable) -> void:
	var name_ := RomSystems.name_of(g.system)
	_menu.call("A BIOS file is missing", func() -> Array: return [
		["add", "folder-plus", "Add the folder it is in", ""],
		["folders", "cpu", "BIOS folders", _count(RomPlaces.bios().size(), "folder")],
		["anyway", "game-controller", "Start it anyway", ""],
	], func(id: String) -> void:
		_close.call()
		match id:
			"add": _add("bios")
			"folders": folders("bios")
			"anyway": anyway.call()
	, false, "%s games do not start without the BIOS file of a %s. Uchii did not find one it knows." % [name_, name_])


## What to do about what a system misses.
func fix(id: String) -> void:
	match _library.state_of(id)[0]:
		"bios": folders("bios")
		_: system(id)


func system_rows(id: String) -> Array:
	var rows := []
	var programs := {}
	var here := 0
	for c in Emulators.choices(id):
		programs[Emulators.program_of(c)] = true
		here += 1 if _library.installed.has(Emulators.program_of(c)) else 0
	if here > 1:
		var g := Game.new()
		g.system = id
		rows.append(["choose", "play", "Games start with", Emulators.name_of(Emulators.choice_for(g, _library.installed))])
	for p: String in programs:
		if Emulators.ALL.has(p):
			var row := emulators.row(p)
			if not _library.installed.has(p):
				row[2] = "Install " + row[2]
				row[3] = row[3] if row[3].begins_with("Installing") else ""
			rows.append(row)
		else:
			rows.append([p, "wrench", Emulators.name_of(p), "Added by you"])
	if Bios.NEEDS.has(id):
		rows.append(["bios", "cpu", "BIOS folders", Bios.status(id, _library.known, _library.bios)[1]])
	rows.append(["shape", "image", "Covers on its page", CoverShape.in_words(id)])
	rows.append(["own", "plus", "Add an emulator you installed yourself", ""])
	return rows
