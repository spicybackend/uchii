class_name EmulatorMenus
extends RefCounted
## The settings pages for emulators: what is installed, installing one, adding
## your own, and which one a game or a system starts with.

const WORD_FOR := {true: "Uchii's", false: "Your own"}

var installer: FlatpakInstall
var _library: RomLibrary
var _menu: Callable
var _open: Callable
var _close: Callable


## The same as for RomMenus.
func _init(library: RomLibrary, install: FlatpakInstall, menu: Callable, open: Callable, close: Callable) -> void:
	_library = library
	installer = install
	_menu = menu
	_open = open
	_close = close


# ---- all of them


func main() -> void:
	_menu.call("Emulators", func() -> Array:
		var rows := []
		for id: String in Emulators.ALL:
			rows.append(row(id))
		for own in OwnEmulators.all():
			rows.append([own.id, "wrench", own.name, RomSystems.ALL[own.system].short if _library.installed.has(own.id) else "Not here now"])
		rows.append(["add", "plus", "Add your own", ""])
		return rows
	, func(id: String) -> void:
		if id == "add":
			add_own()
		else:
			emulator(id))


## An emulator as a row: installed, being installed, or what it is for.
func row(id: String) -> Array:
	var here := _library.installed.has(id)
	if not here and installer.came.has(Emulators.package(id)):
		here = true
	return [id, "check-circle" if here else "download-simple", Emulators.name_of(id), "Installed" if here else _progress(id) if _is_installing(id) else Emulators.ALL[id].about]


func _is_installing(id: String) -> bool:
	return installer.id != "" and installer.id == Emulators.package(id)


func _can_install(id: String) -> bool:
	return Emulators.package(id) != "" and FlatpakInstall.is_possible()


func _progress(_id: String) -> String:
	return "Installing, %d%%" % int(installer.progress * 100)


func emulator(id: String) -> void:
	if not Emulators.ALL.has(id):
		_own(id)
		return
	_menu.call(Emulators.name_of(id), _rows_of.bind(id), func(pick: String) -> void:
		match pick:
			"settings": Emulators.use_ours(id, not Emulators.uses_ours(id))
			"install": installer.install(Emulators.package(id))
			"stop": installer.cancel()
			"": _close.call()
	, false, _about.bind(id))


func _about(id: String) -> String:
	var note: String = Emulators.ALL[id].about + ". "
	if _library.installed.has(id) and not Emulators.can_use_ours(id):
		note += "It starts with the settings you made in it. Open it once by itself to set up your controller."
	elif _library.installed.has(id):
		note += "With Uchii's settings a game starts full screen, with your controller and BIOS files. With your own it starts as you set it up. Each keeps its own saves."
	elif _can_install(id) and WindowsEmulators.is_here():
		note += "It is free. Windows may ask whether it may be installed."
	elif _can_install(id):
		note += "It comes from Flathub and is free. The first emulator brings along parts the others share."
	elif id == "dolphin" and WindowsEmulators.is_here():
		note += "Get it from dolphin-emu.org and unpack it in your home folder. Uchii will find it there."
	else:
		note += "Install it yourself, Uchii will find it."
	return note


func _rows_of(id: String) -> Array:
	if _library.installed.has(id) and not Emulators.can_use_ours(id):
		return [["", "check-circle", "Installed", ""]]
	if _library.installed.has(id):
		return [["settings", "sliders-horizontal", "Settings", WORD_FOR[Emulators.uses_ours(id)]]]
	if _is_installing(id):
		return [["stop", "x", "Stop installing", "%d%%" % int(installer.progress * 100)]]
	if installer.came.has(Emulators.package(id)):
		return [["", "check-circle", "Installed", ""]]
	if installer.id != "":
		return [["", "clock", "Another one is being installed", ""]]
	if _can_install(id):
		return [["install", "download-simple", "Install", installer.size_text(Emulators.package(id))]]
	return [["", "check-circle", "All right", ""]]


## Tells that it did not work. When it did, the rows say so by themselves.
# ---- your own


func _own(id: String) -> void:
	var own := OwnEmulators.of(id)
	if own.is_empty():
		return
	_menu.call(own.name, func() -> Array: return [
		["command", "text-aa", "Command", OwnEmulators.of(id).get("command", "")],
		["system", "game-controller", "For", RomSystems.name_of(OwnEmulators.of(id).get("system", own.system))],
		["remove", "x", "Take it off the list", ""],
	], func(pick: String) -> void:
		match pick:
			"command":
				var l := CommandLayer.new(own.name, OwnEmulators.of(id).command)
				l.kept.connect(func(command: String) -> void:
					OwnEmulators.change(id, "command", command)
					_close.call())
				_open.call(l)
			"system":
				_which_system(func(system: String) -> void: OwnEmulators.change(id, "system", system))
			"remove":
				OwnEmulators.remove(id)
				_close.call()
				_library.look()
	, false, "You added this one. Taking it off the list does not remove it from your computer.")


func _which_system(then: Callable) -> void:
	_menu.call("Which system is it for?", func() -> Array: return RomSystems.ALL.keys().map(func(id: String) -> Array: return [id, "game-controller", RomSystems.name_of(id), ""]), func(id: String) -> void:
		_close.call()
		then.call(id)
		_library.look())


## `system`: what it is for, asked when it is "".
func add_own(system := "") -> void:
	if WindowsEmulators.is_here():
		_pick_file(system)
		return
	_menu.call("Add your own", func() -> Array: return [
		["app", "package", "An app from the software store", ""],
		["file", "folder-open", "A program or an AppImage", ""],
	], func(pick: String) -> void:
		_close.call()
		if pick == "app":
			_pick_app(system)
		else:
			_pick_file(system)
	, false, "Choose an emulator that you installed yourself.")


func _pick_app(system: String) -> void:
	var apps := OwnEmulators.apps()
	_menu.call("Which app?", func() -> Array:
		var rows := apps.map(func(a: Dictionary) -> Array: return [a.id, "package", a.name, ""])
		return rows if not rows.is_empty() else [["", "package", "No Flatpak apps found", ""]]
	, func(id: String) -> void:
		_close.call()
		for a in apps:
			if a.id == id:
				_add(a.name, "flatpak", id, system))


func _pick_file(system: String) -> void:
	var p := FolderPicker.new("Where is the program?", true)
	p.picked.connect(func(path: String) -> void:
		_close.call()
		if not WindowsEmulators.is_here() and FileAccess.get_unix_permissions(path) & FileAccess.UNIX_EXECUTE_OWNER == 0:
			_allow(path, system)
		else:
			_add(OwnEmulators.name_from(path), "program", path, system))
	_open.call(p)


func _allow(path: String, system: String) -> void:
	_menu.call("Allow it to run?", func() -> Array: return [["yes", "check-circle", "Allow it", ""], ["no", "x", "Leave it", ""]], func(pick: String) -> void:
		_close.call()
		if pick == "yes":
			FileAccess.set_unix_permissions(path, FileAccess.get_unix_permissions(path) | FileAccess.UNIX_EXECUTE_OWNER)
			_add(OwnEmulators.name_from(path), "program", path, system)
	, false, "%s was downloaded and is not marked as a program yet. Only allow what you trust." % path.get_file())


func _add(name_: String, kind: String, at: String, system: String) -> void:
	if system == "":
		_which_system(func(id: String) -> void: _add(name_, kind, at, id))
		return
	var id := OwnEmulators.add(name_, kind, at, system)
	_library.installed[id] = {"kind": kind, "at": at}
	_library.look()
	_own(id)


# ---- which one starts a game


## For one game when `g` is given, otherwise for the whole system.
func choose(system: String, g: Game = null) -> void:
	var where := "for_game" if g else "for_system"
	var key := g.key() if g else system
	_menu.call("Start it with" if g else "Start %s games with" % RomSystems.name_of(system), func() -> Array:
		var chosen: Variant = Prefs.read("emulators/" + where).get(key, "")
		var rows := [["", "arrow-counter-clockwise", "The usual one", "Chosen" if chosen is String and chosen == "" else ""]]
		for c in Emulators.choices(system):
			var here := _library.installed.has(Emulators.program_of(c))
			rows.append([c, "game-controller" if here else "download-simple", Emulators.name_of(c), "Chosen" if chosen is String and c == chosen else "" if here else "Not installed"])
		return rows
	, func(c: String) -> void:
		if c != "" and not _library.installed.has(Emulators.program_of(c)):
			emulator(Emulators.program_of(c))
			return
		Emulators.choose(where, key, c)
		_close.call()
	, false, "Saves of one may not work in another." if g else "")
