class_name EmulatedSettings
extends SettingsGroup
## Folders, systems and emulators for ROMs. The pages behind the rows are those
## of RomMenus and EmulatorMenus.

var _library: RomLibrary
var _menus: RomMenus


func _init(tools: SettingsTools, library: RomLibrary, menus: RomMenus) -> void:
	super(tools)
	_library = library
	_menus = menus
	id = "emulated"
	name = "Emulated games"
	icon = "disc"
	about = "Your ROMs, the emulators for them and what they need."


func needs() -> int:
	return _library.unclear.size()


func rows() -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	if needs() > 0:
		var ask := SettingRow.page("ask", "question", "Which system are these for?", "", _menus.unclear, "The files in there do not say it. Their games show up once you have answered.")
		ask.needs = needs()
		out.append(ask)
	out.append(SettingRow.page("mine", "disc", "Your games", GameSettings.count(_library.roms.size()), func() -> void: _tools.lists.call("roms"), "All of them in a list, with their covers, size, play time and achievements."))
	out.append(SettingRow.page("saves", "floppy-disk", "Your saves", "", func() -> void: _tools.lists.call("saves"), "What each game saved, on this device and on your RomM server." if Accounts.has("romm") and Prefs.read(RommSaves.KEEP) else "What each game saved on this device, and when."))
	out.append(SettingRow.page("roms", "folder", "ROM folders", RomMenus.count(_library.places.roms.size(), "folder"), _menus.folders.bind("roms"), "Where Uchii looks for games. It never changes your own files."))
	var answers := RomAnswers.all().size()
	if answers > 0:
		out.append(SettingRow.page("answers", "check-circle", "Your answers about folders", RomMenus.count(answers, "folder"), _menus.answered, "Change what you said about a folder whose files do not say their system."))
	out.append(SettingRow.page("bios", "cpu", "BIOS folders", RomMenus.count(_library.places.bios.size(), "folder"), _menus.folders.bind("bios"), "Some systems need a file of their own. Uchii knows it by what is in it."))
	out.append(SettingRow.page("systems", "game-controller", "Systems", RomMenus.count(_library.systems_shown().size(), "system"), _menus.systems, "What each one starts with, what it misses, and the shape of its covers."))
	out.append(SettingRow.page("emulators", "stack", "Emulators", RomMenus.count(_library.installed.size(), "emulator"), _menus.emulators.main, "Install one, add your own, or choose whose settings it uses."))
	out.append(SettingRow.toggle("covers", "image", "Covers from libretro", Prefs.read("roms/covers"), Prefs.flip.bind("roms/covers"), "Fetched when you open a system. Turning this off keeps the ones that are here."))
	out.append(SettingRow.toggle("resume", "play", "Start at your last saved state", Prefs.read(RomResume.PREF), Prefs.flip.bind(RomResume.PREF), "In RetroArch and PCSX2, where closing a game saves your place too. Not for Dreamcast, Mega CD and Saturn."))
	out.append(SettingRow.toggle("pause", "pause", "Pause while quick settings are open", Prefs.read(GamePause.PREF), Prefs.flip.bind(GamePause.PREF), "Works in %s, from the next game you start." % PauseKeys.names()))
	if Accounts.has("romm"):
		out.append(SettingRow.toggle("server", "cloud", "Games on your RomM server", Prefs.read(RommLibrary.SHOW), func() -> void:
			Prefs.flip(RommLibrary.SHOW)
			_library.changed.emit()
		, "Shows them among the others, with a small cloud, to download."))
		out.append(SettingRow.page("downloads", "download-simple", "Downloads go to", RomPlaces.short(RommPlaces.shown(_library.places), 24), func() -> void: _menus.choose_folder.call(), "Each system has a folder of its own in there."))
	return out
