extends RefCounted
## Checks for the parts of the first setup that find, install and reset: folders
## from the settings of other programs, which emulators are needed, several
## installed in a row, the clock of the system, and "Start fresh".

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-setup-finding"
var home := base + "/home"


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	var was := {}
	for key: String in Prefs.DEFAULTS:
		was[key] = Prefs.read(key)
	SetupReset.run(SetupReset.PARTS.keys())
	formats()
	paths()
	programs()
	not_these()
	inside()
	beside()
	cheap()
	await from_the_look()
	needs()
	await queue()
	await by_hand()
	await offline()
	if not WindowsEmulators.is_here():
		await pretend_flatpak()
	clock()
	decisions()
	resets()
	for key: String in was:
		if was[key] != Prefs.DEFAULTS[key]:
			Prefs.write(key, was[key])
	t.wipe(base)


func _make(dirs: Array) -> void:
	for d: String in dirs:
		DirAccess.make_dir_recursive_absolute(d)


# ---- folders


func formats() -> void:
	var sh := "#!/usr/bin/env bash\n# romsPath=/no\ntoolsPath=~/Emulation/tools\nromsPath=/old\r\nbiosPath=\"$HOME/My Games/bios/\" # mine\r\nromsPath=/run/media/deck/SD Card/Emulation/roms\r\nxromsPath=/no\n"
	t.eq(ProgramFolders.written(sh, "sh"), {"roms": "/run/media/deck/SD Card/Emulation/roms", "bios": "$HOME/My Games/bios/"}, "EmuDeck: the last line counts, with quotes or without")
	t.eq(ProgramFolders.written("romsPath='/a b/roms'\nbiosPath=/a\\ b/bios\n", "sh"), {"roms": "/a b/roms", "bios": "/a b/bios"}, "other ways to write a space")
	t.eq(ProgramFolders.written("romsPath=\nbiosPath=\"\"\n", "sh"), {}, "empty ones are none")
	t.eq(ProgramFolders.written("\r\n$emulationPath=\"E:\\Emulation\"\r\n$romsPath=\"E:\\Emulation\\roms\"\r\n$biosPath=\"E:\\Emulation\\bios\"\r\n", "ps1"), {"roms": "E:\\Emulation\\roms", "bios": "E:\\Emulation\\bios"}, "EmuDeck on Windows")
	t.eq(ProgramFolders.whole(ProgramFolders.written("$romsPath=$testdrive.ToString() + \":\\Emulation\\roms\"", "ps1").roms, home), "", "what would have to be run is no path")
	t.eq(ProgramFolders.written("{\"version\": \"1\", \"paths\": {\"roms_path\": \"/mnt/x/roms\", \"bios_path\": \"/mnt/x/bios\"}}", "json"), {"roms": "/mnt/x/roms", "bios": "/mnt/x/bios"}, "RetroDECK")
	t.eq(ProgramFolders.written("version=0.8\n[paths]\nrdhome=/mnt/x\nroms_folder=/mnt/x/roms\nbios_folder=/mnt/x/bios\n", "cfg"), {"roms": "/mnt/x/roms", "bios": "/mnt/x/bios"}, "an older RetroDECK")
	t.eq(ProgramFolders.written("<?xml version=\"1.0\"?>\n<bool name=\"ROMDirectory\" value=\"true\" />\n<string name=\"MediaDirectory\" value=\"/m\" />\r\n<string name=\"ROMDirectory\" value=\"~/Tom &amp; Co/ROMs/\" />\r\n<!-- <string name=\"ROMDirectory\" value=\"/no\" /> -->", "xml"), {"roms": "~/Tom & Co/ROMs/"}, "ES-DE")
	t.eq(ProgramFolders.written("<settings><string value='/a>b' name='ROMDirectory'/></settings>", "xml"), {"roms": "/a>b"}, "written another way")
	for odd: Array in [["", "json"], ["[1]", "json"], ["{\"paths\": [1]}", "json"], ["{\"paths\": {\"roms_path\": 5}}", "json"], ["{\"paths\":", "json"], ["<string name=\"ROMDirectory\"", "xml"], ["<string name=\"ROMDirectory\" />", "xml"], ["romsPath", "sh"]]:
		t.eq(ProgramFolders.written(odd[0], odd[1]), {}, "nothing in: " + odd[0])


func paths() -> void:
	var whole := func(path: String) -> String: return ProgramFolders.whole(path, home)
	t.eq(["~/ROMs/", "$HOME/ROMs", "${HOME}/a/../ROMs//", "%USERPROFILE%/ROMs"].map(whole), [home + "/ROMs", home + "/ROMs", home + "/ROMs", home + "/ROMs"], "the home folder by each of its names")
	t.eq(["ROMs", "./ROMs", "$HOMES/x", "~other/x", "user://x", "res://src", "$(echo /x)", "%ESPATH%/../ROMs", ""].map(whole), ["", "", "", "", "", "", "", "" if not WindowsEmulators.is_here() else whole.call("%ESPATH%/../ROMs"), ""], "no whole path")
	t.eq(ProgramFolders.whole("%ESPATH%/../ROMs/", home, home + "/ES-DE"), home + "/ROMs", "beside ES-DE, when it is known where that is")


func _settings() -> String:
	return home + ("/AppData/Roaming/EmuDeck/settings.ps1" if WindowsEmulators.is_here() else "/.config/EmuDeck/settings.sh")


func _say(roms: String, bios := "") -> void:
	var mark := "$" if WindowsEmulators.is_here() else ""
	t.put(_settings(), "%sromsPath=\"%s\"\n%sbiosPath=\"%s\"\n" % [mark, roms, mark, bios])


func programs() -> void:
	var card := base + "/card"
	_make([home + "/ROMs", card + "/deck/roms", card + "/deck/firmware", card + "/es"])
	OS.set_environment("UCHII_ROM_BASES", home)
	t.eq([RomPlaces.games(), RomPlaces.bios()], [[home + "/ROMs"] as Array[String], [] as Array[String]], "without other programs")
	_say(card + "/deck/roms/", card + "/deck/firmware")
	t.put(home + "/ES-DE/settings/es_settings.xml", "<string name=\"ROMDirectory\" value=\"%s\" />" % (card + "/es"))
	t.eq(RomPlaces.games(), [home + "/ROMs", card + "/deck/roms", card + "/es"] as Array[String], "theirs come after the usual ones")
	t.eq(RommPlaces.folder(), home + "/ROMs", "so downloads go where they went")
	t.eq(RomPlaces.bios(), [card + "/deck/firmware"] as Array[String], "the BIOS folder too")
	# Off the list, and back.
	RomPlaces.remove("roms", card + "/es/")
	RomPlaces.remove("bios", card + "/deck/firmware")
	t.eq([RomPlaces.games(), RomPlaces.bios()], [[home + "/ROMs", card + "/deck/roms"] as Array[String], [] as Array[String]], "one that was taken off stays off")
	RomPlaces.add("roms", card + "/es")
	t.eq([RomPlaces.games().size(), Prefs.read("roms/left_out"), Prefs.read("roms/folders")], [3, [], []], "and comes back as one that was found")
	Prefs.write("bios/left_out", [])
	# By another name.
	t.link(base + "/other", card)
	RomPlaces.add("roms", base + "/other/es")
	t.eq(RomPlaces.games().size(), 3, "a link to one of them is no other folder")
	_say(base + "/other/es")
	t.eq(RomPlaces.games(), [home + "/ROMs", base + "/other/es"] as Array[String], "two programs with the same folder, and the change is seen")
	if not WindowsEmulators.is_here():
		var deck := home + "/.var/app/net.retrodeck.retrodeck/config/retrodeck/retrodeck."
		DirAccess.remove_absolute(_settings())
		t.put(home + "/emudeck/settings.sh", "romsPath=" + card + "/deck/roms")
		t.put(deck + "cfg", "[paths]\nroms_folder=" + card + "/old")
		_make([card + "/old", card + "/new"])
		t.eq(RomPlaces.games(), [home + "/ROMs", card + "/deck/roms", card + "/old", card + "/es"] as Array[String], "older versions")
		t.put(deck + "json", "{\"paths\": {\"roms_path\": \"%s\"}}" % (card + "/new"))
		t.eq(RomPlaces.games(), [home + "/ROMs", card + "/deck/roms", card + "/new", card + "/es"] as Array[String], "the newer file counts alone")
		DirAccess.remove_absolute(home + "/emudeck/settings.sh")
		DirAccess.remove_absolute(deck + "json")
		DirAccess.remove_absolute(deck + "cfg")
	# What a program says while its card is out.
	_say(card + "/gone")
	t.eq(RomPlaces.games(), [home + "/ROMs", card + "/es"] as Array[String], "a folder that is not there does not count")
	_make([card + "/gone"])
	t.eq(RomPlaces.games().size(), 3, "until it is, though the file is the same")
	# PowerShell's own way to write a file.
	var f := FileAccess.open(_settings(), FileAccess.WRITE)
	f.store_buffer(PackedByteArray([0xFF, 0xFE]) + ("$romsPath=\"%s\"\r\n" % (card + "/deck/roms")).to_utf16_buffer())
	f.close()
	t.eq(RomPlaces.games(), [home + "/ROMs", card + "/deck/roms", card + "/es"] as Array[String], "a file in UTF-16")
	f = FileAccess.open(_settings(), FileAccess.WRITE)
	f.store_buffer(PackedByteArray([0, 1, 2, 0, 255, 200]))
	f.close()
	t.eq(RomPlaces.games(), [home + "/ROMs", card + "/es"] as Array[String], "one with nonsense in it")
	f = FileAccess.open(_settings(), FileAccess.WRITE)
	f.store_buffer("romsPath=\"".to_utf8_buffer() + PackedByteArray([0xE9, 0xFF, 0xC3, 0x28, 10]))
	f.close()
	t.eq(RomPlaces.games().size(), 2, "one that is no UTF-8")
	DirAccess.remove_absolute(_settings())
	_make([_settings()])
	t.eq(RomPlaces.games().size(), 2, "a folder with the name of the file")
	DirAccess.remove_absolute(_settings())
	if not WindowsEmulators.is_here():
		_say(card + "/deck/roms")
		FileAccess.set_unix_permissions(_settings(), 0)
		t.eq(RomPlaces.games().size(), 2, "one nobody may read")
		FileAccess.set_unix_permissions(_settings(), FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
		t.eq(RomPlaces.games().size(), 3, "is read once that is over")
	# A test run never reads what the player has.
	OS.set_environment("UCHII_ROM_BASES", base + "/empty")
	var real_home := "USERPROFILE" if WindowsEmulators.is_here() else "HOME"
	var was := OS.get_environment(real_home)
	OS.set_environment(real_home, home)
	t.eq(RomPlaces.games(), [] as Array[String], "the home folder is left alone in a test run")
	OS.unset_environment("UCHII_ROM_BASES")
	if not WindowsEmulators.is_here():
		t.eq(RomPlaces.games().slice(0, 1) + RomPlaces.games().filter(func(p: String) -> bool: return p == card + "/deck/roms"), [home + "/ROMs", card + "/deck/roms"] as Array[String], "and read otherwise")
	OS.set_environment(real_home, was)
	OS.set_environment("UCHII_ROM_BASES", home)
	_forget()


func _forget() -> void:
	t.wipe(home)
	t.wipe(base + "/card")
	for key: String in SetupReset.PARTS.folders:
		Prefs.remove(key)


## Whole drives, the home folder and the system.
func not_these() -> void:
	var drive := base + "/drive"
	_make([home + "/ROMs", drive + "/games"])
	OS.set_environment("UCHII_ROM_BASES", home + (";" if WindowsEmulators.is_here() else ":") + drive)
	var bad: Array[String] = ["~", "$HOME/", home.get_base_dir(), drive, drive + "/", "/", "ROMs", ""]
	bad.append_array(["C:\\", "C:\\Windows", "C:\\Windows\\System32", "C:\\Users"] if WindowsEmulators.is_here() else ["/usr", "/usr/share", "/etc", "/home", "/tmp", "/proc/self"])
	for path in bad:
		_say(path, path)
		t.eq([RomPlaces.games(), RomPlaces.bios()], [[home + "/ROMs"] as Array[String], [] as Array[String]], "not looked through: " + path)
	t.link(base + "/home too", home)
	_say(base + "/home too")
	t.eq(RomPlaces.games().size(), 1, "the home folder through a link")
	_say(drive + "/games")
	t.eq(RomPlaces.games().size(), 2, "a folder on a drive is fine")
	OS.set_environment("UCHII_ROM_BASES", home)
	_forget()
	t.wipe(drive)


## A folder in another one: its games would stand in two rows of the settings.
func inside() -> void:
	_make([home + "/ROMs/snes", home + "/ROMs/media/roms", home + "/ROMs/.hidden/roms", home + "/Games/roms/gba"])
	for pair: Array in [["/ROMs/snes", 1], ["/ROMs", 1], ["/ROMs/media/roms", 2], ["/ROMs/.hidden/roms", 2], ["/Games/roms", 2]]:
		_say(home + pair[0])
		t.eq(RomPlaces.games().size(), pair[1], "%s, and only what is not looked through already" % pair[0])
	t.put(home + "/ES-DE/settings/es_settings.xml", "<string name=\"ROMDirectory\" value=\"~/Games/roms/gba\" />")
	t.eq(RomPlaces.games(), [home + "/ROMs", home + "/Games/roms"] as Array[String], "two programs, one in the other")
	RomPlaces.remove("roms", home + "/Games/roms")
	t.eq(RomPlaces.games(), [home + "/ROMs"] as Array[String], "with the outer one the inner one goes")
	RomPlaces.add("roms", home + "/Games/roms/gba")
	t.eq(RomPlaces.games(), [home + "/Games/roms/gba", home + "/ROMs"] as Array[String], "but the player can have it")
	_forget()
	# What was found or added before this version is as it was.
	_make([home + "/Emulation/roms"])
	RomPlaces.add("roms", home + "/Emulation")
	t.eq(RomPlaces.games(), [home + "/Emulation", home + "/Emulation/roms"] as Array[String], "the usual ones stay, also in one that was added")
	# Out is out, also below a folder that is looked through.
	t.put(home + "/Emulation/roms/gba/A.gba", "x")
	t.put(home + "/Emulation/more/gba/B.gba", "x")
	var found := func() -> Array:
		var s := RomScan.scan(RomPlaces.games(), {}, base + "/seen.json", RomPlaces.left_out("roms"))
		var out := s.games.map(func(g: Game) -> String: return g.path.get_file())
		out.sort()
		return out
	t.eq(found.call(), ["A.gba", "B.gba"], "both are found")
	RomPlaces.remove("roms", home + "/Emulation/roms")
	t.eq(found.call(), ["B.gba"], "not below the one around it")
	RomPlaces.add("roms", home + "/Emulation/roms")
	t.eq(found.call(), ["A.gba", "B.gba"], "added again it is back")
	RomPlaces.add("roms", home + "/Emulation/more/gba")
	RomPlaces.remove("roms", home + "/Emulation/more/gba")
	t.eq(found.call(), ["A.gba"], "nor one that was only added by hand")
	RomPlaces.remove("roms", home + "/Emulation/more")
	RomPlaces.add("roms", home + "/Emulation/more/gba")
	t.eq(found.call(), ["A.gba", "B.gba"], "a folder in one that is out can be added")
	_forget()
	# The same through a link to something below it.
	t.put(home + "/Emulation/roms/gba/A.gba", "x")
	t.put(home + "/Emulation/more/gba/B.gba", "x")
	t.put(home + "/Emulation/more/gba/deep/C.gba", "x")
	RomPlaces.add("roms", home + "/Emulation")
	if DirAccess.open("user://").create_link(home + "/Emulation/more/gba", home + "/Emulation/again") == OK:
		t.eq(found.call(), ["A.gba", "B.gba", "C.gba"], "a link is followed")
		RomPlaces.remove("roms", home + "/Emulation/more")
		t.eq(found.call(), ["A.gba"], "but not into a folder that is out")
		RomPlaces.add("roms", home + "/Emulation/more/gba/deep")
		t.eq(found.call(), ["A.gba", "C.gba"], "only to what was added in there")
		DirAccess.remove_absolute(home + "/Emulation/again")
	_forget()
	var entry := Bios.Entry.new()
	entry.system = "psx"
	entry.name = "a.bin"
	entry.size = 4
	entry.md5 = "abcd".md5_text()
	t.put(home + "/files/in/a.bin", "abcd")
	RomPlaces.add("bios", home + "/files")
	var bios := func() -> int: return Bios.find(RomPlaces.bios(), [entry] as Array[Bios.Entry], base + "/seen_bios.json", RomPlaces.left_out("bios")).size()
	t.eq(bios.call(), 1, "a BIOS file below the folder")
	RomPlaces.remove("bios", home + "/files/in")
	t.eq(bios.call(), 0, "and not when its own folder is out")
	t.put(home + "/files/in/side/a.bin", "abcd")
	if DirAccess.open("user://").create_link(home + "/files/in/side", home + "/files/link") == OK:
		t.eq(bios.call(), 0, "nor through a link into it")
		DirAccess.remove_absolute(home + "/files/link")
	RomPlaces.add("bios", home + "/files/in/side")
	t.eq(bios.call(), 1, "but one added in there")
	_forget()


func beside() -> void:
	_make([home + "/Emulation/roms", home + "/Emulation/bios", home + "/stuff/games", home + "/stuff/BIOS", home + "/ROMs", home + "/bios"])
	t.eq(RomPlaces.bios(), [home + "/Emulation/bios", home + "/bios"] as Array[String], "a folder beside the ROMs, once")
	RomPlaces.add("roms", home + "/stuff/games")
	t.eq(RomPlaces.bios(), [home + "/Emulation/bios", home + "/stuff/BIOS", home + "/bios"] as Array[String], "also beside one the player added")
	RomPlaces.remove("bios", home + "/stuff/BIOS")
	t.eq(RomPlaces.bios(), [home + "/Emulation/bios", home + "/bios"] as Array[String], "and it can be taken off")
	_make([home + "/RetroBat/roms", home + "/RetroBat/bios"])
	t.eq([RomPlaces._retrobat("roms", [home, base + "/none"] as Array[String]), RomPlaces.games().has(home + "/RetroBat/roms")], [[home + "/RetroBat/roms"] as Array[String], WindowsEmulators.is_here()], "RetroBat is looked for on Windows")
	_forget()


## The settings ask for the folders each time they are drawn.
func cheap() -> void:
	_make([home + "/ROMs", home + "/deck/roms"])
	_say(home + "/deck/roms")
	RomPlaces.games()
	var was: Array = ProgramFolders._seen[_settings()]
	t.eq(was[2].roms, home + "/deck/roms", "what a file said is kept")
	was[2] = {"roms": home + "/ROMs"}
	t.eq(RomPlaces.games().size(), 1, "and not read again while it is the same")
	_say(home + "/deck/roms/")
	t.eq(RomPlaces.games().size(), 2, "but when it changed")
	_forget()
	OS.unset_environment("UCHII_ROM_BASES")


## The pages go by the last look and ask no drive.
func from_the_look() -> void:
	_make([home + "/ROMs", home + "/Emulation/bios"])
	OS.set_environment("UCHII_ROM_BASES", home)
	var l := RomLibrary.new()
	l.look()
	await l.looked
	await t.process_frame
	t.eq([l.places.roms, l.places.bios, l.places.there.size(), l.places.drives], [[home + "/ROMs"], [home + "/Emulation/bios"], 2, [home]], "what the look found")
	t.eq(RommPlaces.shown(l.places), home + "/ROMs", "and where downloads go")
	_make([home + "/retrodeck/roms"])
	t.eq(RommPlaces.shown(l.places), home + "/ROMs", "nothing is asked in between")
	l.note_place("roms", base + "/new", true)
	t.eq(l.places.roms, [home + "/ROMs", base + "/new"], "one that is added shows at once")
	l.note_place("roms", home + "/ROMs", false)
	t.eq(l.places.roms, [base + "/new"], "and one that is taken out is gone")
	Prefs.write(RommPlaces.PREF, home + "/retrodeck/roms")
	t.eq(RommPlaces.shown(l.places), home + "/retrodeck/roms", "a choice made since counts")
	# It is there, but no longer among the folders.
	_make([home + "/old"])
	Prefs.write(RommPlaces.PREF, home + "/old")
	l.look()
	await l.looked
	await t.process_frame
	t.eq([RommPlaces.shown(l.places), RommPlaces.folder()], [l.places.downloads, l.places.downloads], "the page names the folder they really go to")
	t.eq(l.places.downloads != home + "/old", true, "which is not one that is not on the list")
	Prefs.remove(RommPlaces.PREF)
	l.free()
	_forget()
	OS.unset_environment("UCHII_ROM_BASES")


# ---- emulators


func _library(has: Dictionary, here: Array) -> RomLibrary:
	var l := RomLibrary.new()
	var s := RomScan.new()
	for system: String in has:
		for n: int in has[system]:
			var g := Game.new()
			g.store = "rom"
			g.system = system
			g.id = "%s-%d" % [system, n]
			g.title = g.id
			s.games.append(g)
	var at := {}
	for id: String in here:
		at[id] = {"kind": "program", "at": "/made/up/" + id}
	l._take(s, Bios.list(), {}, at)
	return l


func needs() -> void:
	var real_home := OS.get_environment("HOME")
	OS.set_environment("HOME", home)
	_make([home])
	var could := FlatpakInstall._possible
	FlatpakInstall._possible = 1
	# On Windows the real folders of the emulators are asked, whatever they have.
	Emulators.use_ours("pcsx2", true)
	var l := _library({"snes": 2, "gba": 3, "ps2": 9, "psp": 5, "switch": 4, "gc": 1, "wii": 1, "nds": 2}, ["dolphin"])
	var all := EmulatorNeeds.missing(l)
	t.eq(all.map(func(d: Dictionary) -> Array: return [d.id, d.name, d.systems, d.games]), [["pcsx2", "PCSX2", ["ps2"] as Array[String], 9], ["ppsspp", "PPSSPP", ["psp"] as Array[String], 5], ["retroarch", "RetroArch", ["snes", "gba"] as Array[String], 5], ["melonds", "melonDS", ["nds"] as Array[String], 2]], "what is missing, the one for most games first")
	t.eq(all[0].package, Emulators.package("pcsx2"), "with what installs it")
	t.eq(EmulatorNeeds.ready(l), [["gc", 1], ["wii", 1]], "what starts already")
	t.eq(EmulatorNeeds.bios(l), ["ps2"] as Array[String], "the BIOS is asked for before the emulator is here")
	FlatpakInstall._possible = 0
	t.eq(EmulatorNeeds.missing(l).map(func(d: Dictionary) -> String: return d.package), ["", "", "", ""], "nothing to install with")
	FlatpakInstall._possible = could
	l.free()
	# One that does it is here, though it is not the first choice.
	l = _library({"nds": 2, "ps2": 1, "psx": 1}, ["retroarch", "pcsx2"])
	t.eq([EmulatorNeeds.missing(l).size(), EmulatorNeeds.ready(l)], [0, [["nds", 2], ["psx", 1]]], "another one that can do it is enough")
	t.eq(EmulatorNeeds.bios(l), ["ps2"] as Array[String], "not for a system where only some games need one")
	l.free()
	# One the player added is enough as well, and never named when it is gone.
	var own := OwnEmulators.add("Mine", "program", "/made/up/mine", "switch")
	l = _library({"switch": 4}, [])
	t.eq(EmulatorNeeds.own(l), ["switch"] as Array[String], "it is said that it needs one of the player's")
	t.eq(SetupWords.missing_sub(5, 2, 39), "5 of your emulated games are ready. 39 more need these.", "installing alone may not be enough, so it promises no start")
	t.eq(EmulatorNeeds.own(_library({"snes": 2}, [])), [] as Array[String], "not one that Uchii can install for")
	t.eq([EmulatorNeeds.missing(l), EmulatorNeeds.ready(l)], [[] as Array[Dictionary], []], "no emulator for the Switch is ever named")
	l.installed[own] = {"kind": "program", "at": "/made/up/mine"}
	t.eq(EmulatorNeeds.ready(l), [["switch", 4]], "with the player's own it is ready")
	l.free()
	OwnEmulators.remove(own)
	l = _library({}, [])
	t.eq([EmulatorNeeds.missing(l), EmulatorNeeds.ready(l), EmulatorNeeds.bios(l), EmulatorNeeds.used_before(l)], [[] as Array[Dictionary], [], [] as Array[String], [] as Array[String]], "no games")
	l.free()
	Prefs.remove("emulators/settings")
	if not WindowsEmulators.is_here():
		_used_before()
	Prefs.remove("emulators/own")
	Prefs.remove("emulators/settings")
	Prefs.remove("emulators/for_game")
	OS.set_environment("HOME", real_home)
	_forget()


func _used_before() -> void:
	t.put(home + "/.config/dolphin-emu/Dolphin.ini", "x")
	t.put(home + "/.config/PCSX2/inis/PCSX2.ini", "x")
	t.put(home + "/.config/melonDS/melonDS.toml", "x")
	var l := _library({"gc": 2, "wii": 1, "nds": 2, "ps2": 1}, ["dolphin", "retroarch", "ppsspp", "pcsx2", "melonds"])
	t.eq(EmulatorNeeds.used_before(l), ["melonds", "dolphin", "pcsx2"] as Array[String], "each once, and only those with settings from before")
	t.eq(EmulatorNeeds.bios(l), [] as Array[String], "with the player's own settings the BIOS is theirs too")
	Emulators.use_ours("dolphin", true)
	Emulators.choose("for_system", "nds", "ra:melondsds")
	t.eq(EmulatorNeeds.used_before(l), ["pcsx2"] as Array[String], "not one that starts with Uchii's, or that no game starts with")
	Emulators.choose("for_game", "rom:nds-1", "melonds")
	t.eq(EmulatorNeeds.used_before(l), ["melonds", "pcsx2"] as Array[String], "one game is enough")
	l.installed.erase("pcsx2")
	t.eq(EmulatorNeeds.used_before(l), ["melonds"] as Array[String], "one that is gone is not here")
	t.eq(EmulatorNeeds.bios(l), [] as Array[String], "its settings are still the player's")
	l.free()
	Prefs.remove("emulators/for_system")


## Installs nothing. `ends` says at once what comes of it, as when a program
## cannot even be started.
class Pretend:
	extends FlatpakInstall
	var asked := []
	var ends: Variant = null

	func install(what: String) -> void:
		if id != "":
			return
		asked.append(Emulators.of_package(what))
		id = what
		progress = 0.0
		changed.emit()
		if ends != null:
			_end(ends)


var said := []


func _queue(installer: FlatpakInstall) -> InstallQueue:
	var q := InstallQueue.new(installer)
	said.clear()
	q.finished.connect(func() -> void: said.append("finished"))
	return q


func _soon() -> void:
	await t.process_frame
	await t.process_frame


func queue() -> void:
	if WindowsEmulators.is_here():
		t.eq(Emulators.package("dolphin"), "", "nothing installs Dolphin on Windows")
	var i := Pretend.new()
	var q := _queue(i)
	t.eq([q.is_busy(), q.now(), q.counts()], [false, "", [0, 0]], "nothing to do")
	q.add(["nothing", "own-1", 5])
	t.eq([q.is_busy(), said], [false, []], "what Uchii cannot install is left out")
	q.add(["ppsspp", "pcsx2", "ppsspp"])
	q.add(["pcsx2", "melonds"])
	t.eq([q.now(), q.counts(), i.asked], ["ppsspp", [1, 3], ["PPSSPP"]], "one at a time, each once")
	i._end("")
	await _soon()
	t.eq([q.now(), q.counts(), i.asked], ["pcsx2", [2, 3], ["PPSSPP", "PCSX2"]], "then the next")
	i._end("No room")
	await _soon()
	t.eq([q.now(), q.counts(), q.failed], ["melonds", [3, 3], {"pcsx2": "No room"}], "one that fails does not stop the others")
	t.eq(said, [], "not over yet")
	i._end("")
	await _soon()
	t.eq([q.now(), q.is_busy(), q.counts(), said], ["", false, [0, 0], ["finished"]], "over once")
	t.eq(q.failed, {"pcsx2": "No room"}, "why is still known")
	q.add(["ppsspp"])
	t.eq([q.is_busy(), i.here.keys()], [false, [Emulators.package("ppsspp"), Emulators.package("melonds")]], "what got here is not installed again before Uchii looked")
	i.here.clear()
	q.add(["pcsx2"])
	t.eq([q.failed, q.counts()], [{}, [1, 1]], "tried again it is a new round")
	# Stopped by hand in Activity or the settings, which calls this.
	t.eq(q.waiting(), [] as Array[String], "none waits behind it")
	q.add(["cemu", "azahar"])
	i.cancel()
	await _soon()
	t.eq([q.now(), q.counts(), q.failed], ["cemu", [2, 3], {}], "stopped by hand it goes on with the next, and that is no failure")
	q.stop()
	await _soon()
	t.eq([q.is_busy(), i.id, i.asked[-1], said], [false, "", "Cemu", ["finished", "finished"]], "stop is for all of them")
	q.stop()
	t.eq(said.size(), 2, "with nothing to stop nothing happens")
	# Right after that.
	q.add(["cemu"])
	q.stop()
	q.add(["azahar"])
	await _soon()
	t.eq([q.now(), q.counts()], ["azahar", [1, 1]], "a new one right after stopping")
	q.free()
	i._end("")
	i.free()


class Counted:
	extends FlatpakInstall
	var runs := 0

	func _run_in_pipe(_program: String, _arguments: PackedStringArray) -> void:
		runs += 1
		_pid = 1 << 30


func by_hand() -> void:
	var twice := Counted.new()
	twice.id = "org.ppsspp.PPSSPP"
	twice._begin(twice.id)
	twice._begin(twice.id)
	t.eq(twice.runs, 1, "stopped and chosen again at once, it is installed once")
	twice.free()
	var i := Pretend.new()
	var q := _queue(i)
	i.install(Emulators.package("cemu"))
	q.add(["ppsspp", "pcsx2"])
	await _soon()
	t.eq([q.is_busy(), q.now(), q.counts(), i.asked], [true, "", [1, 2], ["Cemu"]], "one installed by hand is waited for")
	i.progress = 0.5
	i.changed.emit()
	await _soon()
	t.eq(i.asked, ["Cemu"], "while it gets further")
	i._end("No room")
	await _soon()
	t.eq([q.now(), q.failed, i.asked], ["ppsspp", {}, ["Cemu", "PPSSPP"]], "then the queue begins, also when that failed")
	# Between two of them the player is quicker.
	i._end("")
	i.install(Emulators.package("melonds"))
	await _soon()
	t.eq([q.now(), q.is_busy(), i.asked[-1]], ["", true, "melonDS"], "nothing is lost when the player is quicker")
	q.stop()
	await _soon()
	t.eq([i.id, q.is_busy()], [Emulators.package("melonds"), false], "to stop the queue leaves the one started by hand")
	i._end("")
	# One that is next anyway.
	i.here.clear()
	q.add(["cemu", "pcsx2"])
	i._end("")
	i.install(Emulators.package("pcsx2"))
	await _soon()
	t.eq([q.now(), q.counts()], ["pcsx2", [2, 2]], "one that waits and is started by hand is not installed twice")
	i._end("No internet")
	await _soon()
	t.eq([q.is_busy(), q.failed], [false, {"pcsx2": "No internet"}], "and what came of it counts")
	i.install(Emulators.package("pcsx2"))
	i._end("")
	t.eq(q.failed, {}, "it is no failure any more once it worked by hand")
	q.free()
	i.free()


## Each fails at once. There is no second try, and no end that is missed.
func offline() -> void:
	var i := Pretend.new()
	i.ends = "No internet"
	var a := Activity.new()
	var l := RomLibrary.new()
	var feed := ActivityFeed.new(a, l)
	var q := _queue(i)
	feed.follow_installs(i, q)
	q.add(["ppsspp", "pcsx2", "melonds"])
	for n in 10:
		await t.process_frame
	t.eq([i.asked, q.failed.keys(), q.is_busy(), said], [["PPSSPP", "PCSX2", "melonDS"], ["ppsspp", "pcsx2", "melonds"], false, ["finished"]], "without internet each is tried once")
	t.eq([a.running.size(), a.earlier.map(func(p: Activity.Past) -> String: return p.title)], [0, ["3 emulators were not installed"]], "Activity has one line for all of them")
	i.ends = null
	q.add(["ppsspp", "pcsx2"])
	i._end("")
	await _soon()
	t.eq([a.running.map(func(one: Activity.Task) -> Array: return [one.title, one.far, one.many.title]), a.earlier[0].title], [[["Installing 2 emulators", "2 of 2", "PCSX2"]], "PPSSPP is ready"], "one line for both, and the one now")
	# Stopped while another one waits, and wanted after all.
	q.add(["melonds"])
	t.eq(a.running[0].many.next, "melonDS", "and what comes next")
	a.stop(a.running[0])
	await _soon()
	var stopped := a.earlier[0]
	t.eq([q.is_busy(), i.id, a.running.size(), Activity.word(stopped)], [false, "", 0, "Go on"], "Stop is for all of them")
	i.asked.clear()
	a.again(stopped)
	t.eq([q.now(), q.waiting(), i.asked], ["pcsx2", ["melonds"] as Array[String], ["PCSX2"]], "and all of them can go on")
	i._end("")
	await _soon()
	t.eq(a.running.size(), 1, "the line stays")
	i._end("")
	await _soon()
	t.eq([q.is_busy(), a.running.size()], [false, 0], "until all are here")
	i.here.clear()
	q.add(["cemu"])
	t.eq([a.running[0].title, a.running[0].many], ["Installing " + Emulators.name_of("cemu"), null], "one alone is about itself")
	a.stop(a.running[0])
	await _soon()
	t.eq([q.is_busy(), a.running.size()], [false, 0], "and can be stopped")
	# Behind one that was started by hand.
	for ids: Array in [["ppsspp", "pcsx2"], ["ppsspp"]]:
		i.install(Emulators.package("cemu"))
		q.add(ids)
		var lines := a.running.map(func(one: Activity.Task) -> String: return one.title)
		t.eq([lines.size(), "Installing " + Emulators.name_of("cemu") in lines], [2, true], "%s wait, and have a line beside the other" % [ids])
		a.stop(a.find(ActivityFeed.MANY))
		await _soon()
		t.eq([q.is_busy(), i.id, a.running.size()], [false, Emulators.package("cemu"), 1], "to stop them leaves that one")
		q.add(ids)
		i._end("")
		await _soon()
		t.eq([q.now(), a.running.size()], ["ppsspp", 1], "without that they come next")
		q.stop()
		i.here.clear()
	# Installed some other way, and Uchii has looked.
	i.ends = "No internet"
	q.add(["ppsspp"])
	await _soon()
	i.ends = null
	i.asked.clear()
	q.found(["ppsspp"])
	q.add(["ppsspp", "pcsx2"])
	t.eq([q.failed, i.asked, q.counts()], [{}, ["PCSX2"], [1, 1]], "one that is here is no failure, and not installed again")
	q.stop()
	SafeFile.failed = Callable()
	q.free()
	i.free()
	l.free()
	a.free()


## The real way with a program in the place of Flatpak: one works, one fails, and
## one hangs until it is stopped.
func pretend_flatpak() -> void:
	var says := "#!/bin/sh\necho \"$*\" >> \"%s/asked\"\n[ \"$1\" = install ] || exit 0\ncase \"$*\" in\n*PPSSPP*) echo 'Installing 1/1… 50%%'; exit 0;;\n*PCSX2*) echo 'error: Could not resolve host' >&2; exit 1;;\n*) exec sleep 20;;\nesac\n" % base
	t.put(base + "/bin/flatpak", says)
	FileAccess.set_unix_permissions(base + "/bin/flatpak", 0x1C0 as FileAccess.UnixPermissionFlags)
	var path := OS.get_environment("PATH")
	OS.set_environment("PATH", base + "/bin:" + path)
	var i := FlatpakInstall.new()
	t.root.add_child(i)
	var q := _queue(i)
	t.root.add_child(q)
	# To look is not to change: the size needs Flathub, which is added later.
	OS.set_environment("FLATPAK_USER_DIR", base + "/flatpak")
	i.size_text("org.ppsspp.PPSSPP")
	await i.changed
	t.eq([i.size_text("org.ppsspp.PPSSPP"), FileAccess.file_exists(base + "/asked")], ["", false], "without Flathub no size, and nothing is run")
	await _soon()
	t.eq(i.size_text("org.ppsspp.PPSSPP"), "", "and it is not looked up over and over")
	t.put(base + "/flatpak/repo/config", "[core]\nmode=bare\n\n[remote \"flathub\"]\nurl=x\n")
	i.size_text("net.pcsx2.PCSX2")
	await i.changed
	t.eq(FileAccess.get_file_as_string(base + "/asked"), "remote-info --user flathub net.pcsx2.PCSX2\n", "with it, it is only asked about")
	await _soon()
	q.add(["ppsspp", "pcsx2", "cemu", "melonds"])
	t.eq(i._sizes.has("org.ppsspp.PPSSPP"), false, "once something is installed the sizes are asked for again")
	var asked := func() -> int: return FileAccess.get_file_as_string(base + "/asked").count("install --user") if FileAccess.file_exists(base + "/asked") else 0
	await _until(func() -> bool: return q.now() == "cemu" and asked.call() == 3)
	t.eq(q.failed, {"pcsx2": FlatpakInstall.reason("")}, "one worked, one did not, and it went on")
	i.cancel()
	await _until(func() -> bool: return q.now() == "melonds" and asked.call() == 4)
	t.eq([q.counts(), q.failed.size()], [[4, 4], 1], "stopped by hand, the next one runs")
	q.stop()
	await _soon()
	t.eq([said, i.id], [["finished"], ""], "and all of it can be stopped")
	t.eq(asked.call(), 4, "each was asked for once")
	t.eq(FileAccess.get_file_as_string(base + "/asked").contains("remote-add --user"), true, "Flathub is added with the press")
	OS.set_environment("PATH", path)
	OS.unset_environment("FLATPAK_USER_DIR")
	q.free()
	i.free()


func _until(done: Callable) -> void:
	for n in 600:
		if done.call():
			return
		await t.create_timer(0.01).timeout
	t.eq(false, true, "it ends")


# ---- the clock


func clock() -> void:
	var by := func(locale: String) -> bool: return SystemClock.by_country([locale] as Array[String])
	t.eq(["de_DE.UTF-8", "fr_FR@euro", "en_GB.UTF-8", "en_DK.UTF-8", "pt-BR", "ja_JP.UTF-8", "fr_CA.UTF-8", "sr_Latn_RS"].map(by), [true, true, true, true, true, true, true, true], "24 hours")
	t.eq(["en_US.UTF-8", "en_CA.UTF-8", "en_IN", "ar_EG.UTF-8", "en_PH", "ko_KR"].map(by), [false, false, false, false, false, false], "12 hours")
	t.eq(["en_NZ.UTF-8", "es_MX.UTF-8", "C.UTF-8", "POSIX", "", "de", "xx_QQ", "_", "de_DEU"].map(by), [false, false, false, false, false, false, false, false, false], "not sure, or nothing said")
	t.eq([SystemClock.by_country(["", "C.UTF-8", "", "", "de_DE.UTF-8"] as Array[String]), SystemClock.by_country(["", "en_US.UTF-8", "de_DE.UTF-8"] as Array[String])], [true, false], "the first one that names a country")
	var was := {}
	for name: String in ["LC_ALL", "LC_TIME", "LANG"]:
		was[name] = OS.get_environment(name)
		OS.unset_environment(name)
	t.put(base + "/locale.conf", "# made\nLANG=\"en_US.UTF-8\"\r\nLC_TIME=de_DE.UTF-8\n")
	t.eq(SystemClock._locales(base + "/locale.conf"), ["", "", "", "de_DE.UTF-8", "en_US.UTF-8"] as Array[String], "the system's, times before words")
	OS.set_environment("LANG", "en_US.UTF-8")
	OS.set_environment("LC_TIME", "fr_FR.UTF-8")
	t.eq(SystemClock._locales(base + "/none"), ["", "fr_FR.UTF-8", "en_US.UTF-8", "", ""] as Array[String], "the session's come first")
	if not WindowsEmulators.is_here():
		t.eq(SystemClock.is_24(), true, "asked as the setup does")
	for name: String in was:
		if was[name] == "":
			OS.unset_environment(name)
		else:
			OS.set_environment(name, was[name])
	var say := func(short_time: String, i_time: String) -> bool:
		return SystemClock.by_windows("\r\nHKEY_CURRENT_USER\\Control Panel\\International\r\n    iTime    REG_SZ    %s\r\n    sShortTime    REG_SZ    %s\r\n    sTimeFormat    REG_SZ    HH:mm:ss\r\n" % [i_time, short_time])
	t.eq([say.call("HH:mm", "0"), say.call("H:mm", "1"), say.call("h:mm tt", "1"), say.call("h' H 'mm", "1"), say.call("", "1"), say.call("", "0")], [true, true, false, false, true, false], "Windows, by what its clock shows")
	t.eq(["", "ERROR: The system was unable to find the specified registry key", "sShortTime"].map(SystemClock.by_windows), [false, false, false], "and when it says nothing")
	if WindowsEmulators.is_here():
		SystemClock.ask()
		var first := SystemClock.is_24()
		t.eq([SystemClock._said.contains("sShortTime"), SystemClock.is_24()], [true, first], "Windows answers, and is asked once")


# ---- start fresh


func decisions() -> void:
	var all: Array = SetupReset.KEPT.duplicate()
	for part: String in SetupReset.PARTS:
		all.append_array(SetupReset.PARTS[part])
	for key: String in SettingsReset.STAYS:
		t.eq(all.count(key), 1, key + " goes with one part of Start fresh, or is said to be kept")
	t.eq(all.filter(func(key: String) -> bool: return not SettingsReset.STAYS.has(key) and key not in SettingsReset.ALL), [], "nothing else is in there")


func _other(key: String) -> Variant:
	var v: Variant = Prefs.DEFAULTS[key]
	match typeof(v):
		TYPE_BOOL: return not v
		TYPE_INT, TYPE_FLOAT: return v + 1
		TYPE_STRING: return v + "x"
		TYPE_ARRAY: return ["x"]
		TYPE_DICTIONARY: return {"x": "y"}
	return {"x": 1}


## Every file Uchii keeps but these two, with what is in it.
func _files(dir := "user://") -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at(dir):
		if not f.begins_with("settings.cfg") and not f.begins_with("accounts.cfg") and not f.ends_with(".log"):
			out[dir.path_join(f)] = FileAccess.get_md5(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.merge(_files(dir.path_join(d)))
	return out


func resets() -> void:
	t.put(base + "/made/saves/snes/a.srm", "a save")
	var device := Accounts.device()
	for parts: Array in [[], ["home"], ["folders"], ["accounts"], ["home", "folders", "accounts"], ["nonsense", 5]]:
		for key: String in Prefs.DEFAULTS:
			Prefs.write(key, _other(key))
		for service: String in Accounts.SERVICES:
			var all := {}
			for f: Array in Accounts.SERVICES[service].fields:
				all[f[0]] = "made up"
			for f: String in Accounts.SERVICES[service].get("more", []):
				all[f] = "more"
			Accounts.write(service, all)
			Accounts.refuse(service, true)
		var files := _files()
		t.eq(SetupReset.run(parts), true, "%s: it worked" % [parts])
		# Read anew, as the next start does.
		Prefs._file = null
		Accounts._file = null
		var gone: Array = SetupReset.keys(parts)
		t.eq(["games/hidden" in gone, "romm/saves" in gone, "romm/send" in gone, "theme_pocket/accent" in gone], ["home" in parts, "accounts" in parts, "accounts" in parts, true], "%s: stores and the server go with their part" % [parts])
		var wrong := Prefs.DEFAULTS.keys().filter(func(key: String) -> bool: return Prefs.read(key) != (Prefs.DEFAULTS[key] if key in gone else _other(key)))
		t.eq(wrong, [], "%s: these go back and every other setting stays" % [parts])
		var keeps := "accounts" not in parts
		t.eq(Accounts.SERVICES.keys().map(func(s: String) -> Array: return [Accounts.has(s), Accounts.is_refused(s), Accounts.read(s, "token_id") != "" if s == "romm" else keeps]), [[keeps, keeps, keeps], [keeps, keeps, keeps], [keeps, keeps, keeps]], "%s: the accounts" % [parts])
		t.eq(Accounts.device(), device, "%s: a server knows this copy again" % [parts])
		t.eq(_files() == files, true, "%s: no other file is touched" % [parts])
	t.eq(["games/hidden", "romm/show", "romm/saves", "romm/states", "romm/send"].map(func(k: String) -> bool: return k in SettingsReset.ALL), [true, true, true, true, true], "the reset in the settings is as it was")
	failing()
	unread_keys()
	for key: String in Prefs.DEFAULTS:
		Prefs.remove(key)
	for service: String in Accounts.SERVICES:
		Accounts.forget(service)


## As the next start reads it.
func _start_again() -> bool:
	Prefs._file = null
	Accounts._file = null
	return SetupReset.finish()


func _all_chosen() -> void:
	for key: String in Prefs.DEFAULTS:
		Prefs.write(key, _other(key))
	Accounts.forget("retro")
	Accounts.write("steamgriddb", {"key": "made up"})
	Accounts.write("romm", {"address": "http://made.up", "token": "x"})


## These files cannot be written. In two steps, as on Windows, the old one is
## gone by then and only the new one is there. To be ended before them is the same.
func _fails(which: Array) -> void:
	SafeFile.stand_in = func(from: String, to: String) -> Error:
		if to not in which:
			return DirAccess.rename_absolute(from, to)
		if SafeFile.in_two_steps and FileAccess.file_exists(to):
			DirAccess.remove_absolute(to)
		return FAILED


## Nothing is done without the note about it, and with that all of it, if not now
## then at the next start.
func failing() -> void:
	var real := SafeFile.in_two_steps
	var device := Accounts.device()
	for two: bool in [false, true]:
		SafeFile.in_two_steps = two
		var steps := "in %d steps: " % (2 if two else 1)
		_all_chosen()
		var was := [SafeFile.read(Prefs.FILE), SafeFile.read(Accounts.FILE)]
		_fails([SetupReset.FILE])
		var good := SetupReset.run(["home", "accounts"], {"setup/step": "hello"})
		SafeFile.stand_in = Callable()
		for again: bool in [false, true]:
			t.eq([good, Accounts.has("steamgriddb"), Accounts.has("romm"), Prefs.read("home/rows"), Prefs.read("setup/step")], [false, true, true, _other("home/rows"), _other("setup/step")], steps + "without the note nothing is different, after a start: %s" % again)
			t.eq([[SafeFile.read(Prefs.FILE), SafeFile.read(Accounts.FILE)] == was, _start_again(), FileAccess.file_exists(SetupReset.FILE)], [true, true, false], steps + "nor in the files")
		for which: Array in [[Prefs.FILE], [Accounts.FILE], [Prefs.FILE, Accounts.FILE]]:
			for later: bool in [false, true]:
				var why := steps + "%s, chosen after that: %s: " % [which, later]
				_all_chosen()
				_fails(which)
				t.eq([SetupReset.run(["home", "accounts"], {"setup/step": "hello"}), FileAccess.file_exists(SetupReset.FILE)], [true, true], why + "it counts, and is not through")
				SafeFile.stand_in = Callable()
				t.eq([Accounts.has("steamgriddb"), Accounts.has("romm"), Prefs.read("home/rows"), Prefs.read("setup/step")], [false, false, 2, "hello"], why + "all of it is so at once")
				if later:
					Prefs.write("home/rows", 1)
					Accounts.write("retro", {"user": "new", "key": "new"})
				t.eq([_start_again(), FileAccess.file_exists(SetupReset.FILE)], [true, false], why + "the next start ends it")
				t.eq([Accounts.has("steamgriddb"), Accounts.has("romm"), Accounts.has("retro"), Prefs.read("home/rows"), Prefs.read("setup/step"), Prefs.read("roms/folders")], [false, false, later, 1 if later else 2, "hello", _other("roms/folders")], why + "and takes nothing back that came after")
				t.eq([Accounts.device(), FileAccess.file_exists(Prefs.FILE + SafeFile.PART), FileAccess.file_exists(Accounts.FILE + SafeFile.PART)], [device, false, false], why + "nothing else is gone or left over")
		# Once more before the first one is through.
		_all_chosen()
		_fails([Accounts.FILE])
		SetupReset.run(["accounts"])
		t.eq(SetupReset.run([]), false, steps + "another one does not take its place")
		SafeFile.stand_in = Callable()
		t.eq([SetupReset.run([]), _start_again(), Accounts.has("romm")], [true, true, false], steps + "but ends it first")
	SafeFile.in_two_steps = real
	if OS.get_name() == "Linux":
		_all_chosen()
		_fails([Prefs.FILE])
		SetupReset.run(["home"])
		SafeFile.stand_in = Callable()
		var was := SafeFile.read(Prefs.FILE) as String
		FileAccess.set_unix_permissions(SetupReset.FILE, 0)
		t.eq([_start_again(), Prefs.read("home/rows")], [false, _other("home/rows")], "a note that is held waits")
		Prefs.write("home/rows", 1)
		t.eq([Accounts.write("retro", {"user": "a", "key": "b"}), SafeFile.read(Prefs.FILE) == was, FileAccess.file_exists(SetupReset.FILE)], [false, true, true], "and nothing is kept that it would take away again")
		FileAccess.set_unix_permissions(SetupReset.FILE, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
		t.eq([_start_again(), Prefs.read("home/rows"), Accounts.has("romm")], [true, 2, true], "a start that can read it ends it")
	t.put(ProjectSettings.globalize_path(SetupReset.FILE), "{broken")
	t.eq([_start_again(), FileAccess.file_exists(SetupReset.FILE)], [true, false], "one that says nothing goes")


## The keys could not be read when Uchii began.
func unread_keys() -> void:
	Accounts.write("steamgriddb", {"key": "old"})
	var real := SafeFile.in_two_steps
	for two: bool in [false, true]:
		SafeFile.in_two_steps = two
		_fails([Accounts.FILE])
		# In two steps only the new one is left, and the next start takes that.
		t.eq([Accounts.write("steamgriddb", {"key": "new"}), Accounts.read("steamgriddb", "key")], [two, "new" if two else "old"], "a key counts when the file has it, in two steps: %s" % two)
		SafeFile.stand_in = Callable()
		Accounts._file = null
		t.eq(Accounts.read("steamgriddb", "key"), "new" if two else "old", "so it is the same after a start, in two steps: %s" % two)
	if OS.get_name() == "Linux":
		# What holds the new one lets nobody read it either.
		Accounts.write("steamgriddb", {"key": "old"})
		var part := Accounts.FILE + SafeFile.PART
		SafeFile.stand_in = func(_from: String, to: String) -> Error:
			DirAccess.remove_absolute(to)
			FileAccess.set_unix_permissions(part, 0)
			return FAILED
		t.eq([Accounts.write("steamgriddb", {"key": "held"}), Accounts.read("steamgriddb", "key")], [true, "held"], "a key that is held counts too")
		t.eq([Accounts.write("steamgriddb", {"key": "late"}), Accounts.read("steamgriddb", "key")], [false, "held"], "but not one that never got there")
		SafeFile.stand_in = Callable()
		FileAccess.set_unix_permissions(part, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
		Accounts._file = null
		t.eq(Accounts.read("steamgriddb", "key"), "held", "and the next start has the same one")
	SafeFile.in_two_steps = real
	Accounts.write("steamgriddb", {"key": "old"})
	if OS.get_name() == "Linux":
		var device := Accounts.device()
		Accounts._file = null
		FileAccess.set_unix_permissions(Accounts.FILE, 0)
		t.eq([Accounts.has("steamgriddb"), Accounts.write("retro", {"user": "a", "key": "b"}), Accounts.has("retro"), Accounts.device()], [false, false, false, ""], "nothing is kept while they are held")
		FileAccess.set_unix_permissions(Accounts.FILE, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
		t.eq([Accounts.write("retro", {"user": "a", "key": "b"}), Accounts.device()], [true, device], "after that it is")
		Accounts._file = null
		t.eq([Accounts.read("steamgriddb", "key"), Accounts.has("retro")], ["old", true], "and the old ones are still there")
		# The same while a reset is not through.
		_all_chosen()
		_fails([Accounts.FILE])
		SetupReset.run(["accounts"])
		SafeFile.stand_in = Callable()
		FileAccess.set_unix_permissions(Accounts.FILE, 0)
		t.eq(_start_again(), false, "the reset waits for the keys")
		FileAccess.set_unix_permissions(Accounts.FILE, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
		t.eq([Accounts.write("retro", {"user": "a", "key": "b"}), _start_again()], [true, true], "one that is entered first is kept")
		t.eq([Accounts.has("steamgriddb"), Accounts.has("romm"), Accounts.has("retro")], [false, false, true], "the old ones go, and the new one stays")
