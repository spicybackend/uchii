extends RefCounted
## Checks for starting and ending emulators, with made-up folders. That the
## emulators themselves understand all this can only be seen by running them.

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-run"


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	files()
	full_drive()
	held_settings()
	folders()
	no_escape()
	setups()
	commands()
	cores()
	installing()
	own_programs()
	ending()
	windows()
	in_game()
	speed_up()
	t.wipe(base)


func files() -> void:
	var f := base + "/a/x.ini"
	EmulatorFiles.ini(f, {"UI": {"a": 1, "b": 2}}, {"": {"top": "x"}, "Paths": {"p": "/s"}})
	t.eq(FileAccess.get_file_as_string(f), "[UI]\na = 1\nb = 2\ntop = x\n[Paths]\np = /s\n".replace("top = x\n", "").insert(0, "top = x\n"), "a new settings file")
	t.put(f, "top = x\n[UI]\na = 9\n\n[Paths]\np = /old\nq = 3\n")
	EmulatorFiles.ini(f, {"UI": {"a": 1}}, {"Paths": {"p": "/s"}, "UI": {"c": 4}})
	t.eq(FileAccess.get_file_as_string(f), "top = x\n[UI]\na = 9\nc = 4\n\n[Paths]\np = /s\nq = 3\n", "what the player changed stays, only ours is set")


## What a full drive did to settings, and must not do any more.
## Another program holds a settings file at the moment it is read, and lets go
## before the new one is written. On Windows both take their time.
func held_settings() -> void:
	if WindowsEmulators.is_here():
		return
	const OWN := FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER
	var was := SafeFile.in_two_steps
	var d := base + "/held"
	var remote := "%s/user/Config/%s" % [d, WiiSetup.REMOTE[0]]
	var xml := "<content><Graphic>\n<api>1</api></Graphic></content>\n"
	var mine := {
		d + "/a.ini": "[MemoryCards]\nSlot1_Filename = Mine.ps2\n",
		d + "/pads.ini": "[Pad1]\nCross = SDL-3/A\n[Mine]\na = 1\n",
		remote: "[%s]\nButtons/A = `Mine`\n" % WiiSetup.REMOTE[1],
		d + "/settings.xml": xml,
	}
	var writes := {
		d + "/a.ini": func() -> void: EmulatorFiles.ini(d + "/a.ini", {"UI": {"first": 1}}, {"Folders": {"b": 2}}),
		d + "/pads.ini": func() -> void: Pcsx2Pads._change(d + "/pads.ini", func(lines: Array, _all: PackedStringArray) -> Array: return lines + ["x = 1"]),
		remote: func() -> void: WiiSetup._write_remote(d, "classic", "Made-up pad"),
		d + "/settings.xml": func() -> void: DisplayFiles._put(d + "/settings.xml", {"Graphic": {"b": "2"}}),
	}
	for file: String in mine:
		t.put(file, mine[file])
		# The new one takes the place of a held one here, as Linux lets it.
		FileAccess.set_unix_permissions(file, 0)
		writes[file].call()
		FileAccess.set_unix_permissions(file, OWN)
		t.eq(FileAccess.get_file_as_string(file), mine[file], "settings that cannot be read are not written over: " + file.get_file())
		# Ended between the two steps of Windows.
		SafeFile.in_two_steps = true
		DirAccess.rename_absolute(file, file + SafeFile.PART)
		writes[file].call()
		var now := FileAccess.get_file_as_string(file)
		t.eq([now.contains("Mine") or file == remote or file.ends_with(".xml") and now.contains("<api>1"), now != mine[file]], [true, true], "one that waits under its other name is used: " + file.get_file())
		SafeFile.in_two_steps = was
	t.wipe(d)


func full_drive() -> void:
	const OWN := FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER
	const OLD := "[UI]\na = 9\n"
	var f := base + "/full/x.ini"
	t.put(f, OLD)
	if not WindowsEmulators.is_here():
		FileAccess.set_unix_permissions(f, OWN)
		# Who has the old one open still sees all of it if it was never emptied.
		var old := FileAccess.open(f, FileAccess.READ)
		EmulatorFiles.ini(f, {}, {"UI": {"b": 2}})
		t.eq([old.get_as_text(), FileAccess.get_file_as_string(f)], [OLD, "[UI]\na = 9\nb = 2\n"], "settings are not emptied before the new ones are there")
		t.eq(FileAccess.get_unix_permissions(f), OWN, "what an emulator closed to others stays closed")
		old.close()
		FileAccess.set_unix_permissions(f, OWN | FileAccess.UNIX_READ_GROUP | FileAccess.UNIX_READ_OTHER)
		EmulatorFiles.ini(f, {}, {"UI": {"b": 3}})
		t.eq(FileAccess.get_unix_permissions(f) & FileAccess.UNIX_READ_OTHER != 0, true, "and no other one is closed")
		t.put(f, OLD)
	# Something in the way, so that the new one cannot be written.
	DirAccess.make_dir_absolute(f + SafeFile.PART)
	EmulatorFiles.ini(f, {}, {"UI": {"b": 2}})
	t.eq(FileAccess.get_file_as_string(f), OLD, "without room the old settings stay")
	DirAccess.remove_absolute(f + SafeFile.PART)
	# Left behind by an older Uchii.
	t.put(f, "")
	EmulatorFiles.ini(f, {"UI": {"first": 1}}, {"UI": {"b": 2}})
	t.eq(FileAccess.get_file_as_string(f), "[UI]\nfirst = 1\nb = 2\n", "an empty file counts as new")
	var cemu := start_of("wiiu", "cemu")
	t.put(cemu.dir + "/config/Cemu/settings.xml", "")
	EmulatorSetup.arguments("cemu", cemu)
	t.eq(FileAccess.get_file_as_string(cemu.dir + "/config/Cemu/settings.xml").contains("<fullscreen>true"), true, "Cemu's too")
	var dolphin := start_of("gc", "dolphin")
	dolphin.fast = {"with": "right", "button": "rt", "how": "hold"}
	var keys := dolphin.dir + "/user/Config/Hotkeys.ini"
	EmulatorSetup.arguments("dolphin", dolphin)
	var whole := FileAccess.get_file_as_string(keys)
	t.put(keys, "")
	EmulatorSetup.arguments("dolphin", dolphin)
	t.eq([whole.contains("Undo Load State"), whole.length() > 200, FileAccess.get_file_as_string(keys)], [true, true, whole], "Dolphin's keys are all there again")
	# The player's own Remote, and no room to keep it.
	var remote := dolphin.dir + "/user/Config/" + WiiSetup.REMOTE[0]
	var mine := "[%s]\nButtons/A = `Mine`\n" % WiiSetup.REMOTE[1]
	t.put(remote, mine)
	t.put(dolphin.dir + "/user/Config/Profiles", "in the way")
	WiiSetup._write_remote(dolphin.dir, "classic", "Made-up pad")
	t.eq(FileAccess.get_file_as_string(remote), mine, "what could not be kept is not written over")
	t.wipe(base + "/emulators")


func folders() -> void:
	var at := base + "/emu/GC"
	var to := base + "/saves/gc"
	t.put(at + "/deep/card.raw", "old save")
	t.put(at + "/both.raw", "emulator's")
	t.put(to + "/both.raw", "lasting")
	EmulatorFiles.lead(at, to)
	t.eq([FileAccess.get_file_as_string(to + "/deep/card.raw"), FileAccess.get_file_as_string(to + "/both.raw"), FileAccess.get_file_as_string(at + "/both.raw")], ["old save", "lasting", "emulator's"], "saves move over, none is written over")
	DirAccess.remove_absolute(at + "/both.raw")
	EmulatorFiles.lead(at, to)
	t.eq([DirAccess.open(base).is_link(at), FileAccess.get_file_as_string(at + "/deep/card.raw")], [true, "old save"], "then the folder leads there")
	EmulatorFiles.lead(at, to)
	t.eq(FileAccess.get_file_as_string(to + "/deep/card.raw"), "old save", "and again changes nothing")


func start_of(system: String, id: String) -> EmulatorSetup.Start:
	var s := EmulatorSetup.Start.new()
	s.game = Game.new()
	s.game.system = system
	s.rom = "/roms/%s/My game (World).x" % system
	s.core = "/cores/x_libretro.so"
	s.dir = base + "/emulators/" + id
	s.saves = base + "/saves"
	s.pad = "Made-up pad"
	s.pad_guid = "0300"
	return s


## Steam's desktop layout sends Escape for two buttons of the controller.
func no_escape() -> void:
	var s := start_of("gc", "dolphin")
	s.dir = base + "/escape"
	var keys := s.dir + "/user/Config/Hotkeys.ini"
	var ours := s.dir + "/config/retroarch/retroarch.cfg"
	var dolphin := func(pad: String) -> Variant:
		s.pad = pad
		EmulatorSetup._dolphin(s)
		return EmulatorFiles.read(keys, "Hotkeys", SpeedUp.DOLPHIN_STOP)
	var retroarch := func(pad: String) -> Variant:
		s.pad = pad
		RetroArchSetup.arguments(s)
		return EmulatorFiles.values(s.dir + "/game.cfg", ["input_exit_emulator"]).get("input_exit_emulator")
	t.eq([dolphin.call(""), retroarch.call("")], [null, null], "with a keyboard only, Escape stays what it is")
	t.eq([dolphin.call("Pad"), retroarch.call("Pad")], ["", "nul"], "with a controller Escape ends no game")
	t.eq(EmulatorFiles.read(keys, "Hotkeys", "General/Toggle Pause"), "F10", "and Dolphin has its other keys")
	EmulatorFiles.ini(keys, {}, {"Hotkeys": {SpeedUp.DOLPHIN_STOP: "Escape"}})
	EmulatorFiles.ini(ours, {}, {"": {"input_exit_emulator": "\"escape\""}})
	t.eq([dolphin.call("Pad"), retroarch.call("Pad")], ["", "nul"], "nor with settings from before")
	EmulatorFiles.ini(keys, {}, {"Hotkeys": {SpeedUp.DOLPHIN_STOP: "F11"}})
	EmulatorFiles.ini(ours, {}, {"": {"input_exit_emulator": "\"f11\""}})
	t.eq([dolphin.call("Pad"), retroarch.call("Pad")], ["F11", null], "a key the player chose stays")
	t.wipe(s.dir)


func setups() -> void:
	for pair: Array in [["retroarch", "snes"], ["ppsspp", "psp"], ["pcsx2", "ps2"], ["dolphin", "gc"], ["azahar", "n3ds"], ["cemu", "wiiu"], ["melonds", "nds"]]:
		var s := start_of(pair[1], pair[0])
		var a := EmulatorSetup.arguments(pair[0], s)
		t.eq(a[-1], s.rom, pair[0] + ": the game comes last, in one piece")
		t.eq(EmulatorSetup.program_in_flatpak(pair[0]).is_empty(), false, pair[0] + " has a program")
	t.eq(EmulatorSetup.pad_name("#SettingsController_SteamController", "030079f6de280000ff11000001000000"), "Steam Virtual Gamepad", "the controller behind Steam Input")
	t.eq(EmulatorSetup.pad_name("Xbox 360 Controller", "030000005e0400008e02000010010000"), "Xbox 360 Controller", "a controller by itself")
	var read := func(path: String) -> String: return FileAccess.get_file_as_string(base + "/emulators/" + path)
	t.eq(read.call("retroarch/game.cfg").contains("savefile_directory = \"%s/saves/snes/saves\"" % base), true, "RetroArch saves for each system")
	t.eq(read.call("pcsx2/data/PCSX2/inis/PCSX2.ini").contains("MemoryCards = %s/saves/ps2/memcards" % base), true, "PS2 memory cards last")
	t.eq(read.call("melonds/config/melonDS/melonDS.toml").contains("SaveFilePath = \"%s/saves/nds/saves\"" % base), true, "DS saves not beside the ROM")
	t.eq(read.call("dolphin/user/Config/GCPadNew.ini").contains("Device = SDL/0/Made-up pad"), true, "the controller by its name")
	var dolphin := base + "/emulators/dolphin/user/Config/Dolphin.ini"
	var start := func() -> String:
		EmulatorSetup.arguments("dolphin", start_of("gc", "dolphin"))
		return FileAccess.get_file_as_string(dolphin)
	t.eq(start.call().contains("[General]\nUseDiscordPresence = False"), true, "Dolphin keeps to itself what is played")
	t.put(dolphin, "[General]\nA = 1\n[Display]\nFullscreen = False\n")
	t.eq(start.call(), "[General]\nA = 1\nUseDiscordPresence = False\n[Display]\nFullscreen = False\n", "also in a file from before, where the rest stays")
	t.put(dolphin, "[General]\nUseDiscordPresence = True\n")
	t.eq(start.call(), "[General]\nUseDiscordPresence = True\n", "unless the player turned it on")
	for link: String in ["dolphin/user/GC", "dolphin/user/Wii", "ppsspp/memstick/PSP/SAVEDATA", "azahar/data/azahar-emu/sdmc"]:
		var at := base + "/emulators/" + link
		t.eq(DirAccess.open(base).read_link(at).begins_with(base + "/saves/"), true, link + " leads to the saves")


func windows_commands() -> void:
	Prefs.write("emulators/settings", {"retroarch": "own", "ppsspp": "ours", "cemu": "ours"})
	var here := {"retroarch": {"kind": "program", "at": "C:/Retro Arch/retroarch.exe"}, "ppsspp": {"kind": "program", "at": "C:/p/PPSSPPWindows64.exe"}, "cemu": {"kind": "program", "at": "C:/c/Cemu.exe"}}
	t.eq(Array(EmulatorRun.command("ra:snes9x", here, start_of("snes", "retroarch"))), ["C:\\Retro Arch\\retroarch.exe", "--fullscreen", "-L", "/cores/x_libretro.so", "\\roms\\snes\\My game (World).x"], "the program and the game, with Windows' own paths")
	t.eq("--memstick=" + base + "/emulators/ppsspp/memstick" in EmulatorRun.command("ppsspp", here, start_of("psp", "ppsspp")), true, "Uchii's settings on Windows")
	t.eq(Array(EmulatorRun.command("cemu", here, start_of("wiiu", "cemu"))), ["C:\\c\\Cemu.exe", "-f", "-g", "\\roms\\wiiu\\My game (World).x"], "one that cannot be told where its settings are keeps its own")
	Prefs.write("emulators/settings", {})


func commands() -> void:
	if WindowsEmulators.is_here():
		windows_commands()
		return
	var box := {"ppsspp": {"kind": "flatpak", "at": "org.ppsspp.PPSSPP"}, "retroarch": {"kind": "program", "at": "/usr/bin/retroarch"}}
	Prefs.write("emulators/settings", {"ppsspp": "ours", "retroarch": "own"})
	var s := start_of("psp", "ppsspp")
	s.bios = {"x": "/my bios/a.bin"}
	var c := Array(EmulatorRun.command("ppsspp", box, s))
	t.eq(["--filesystem=/roms/psp:ro" in c, "--filesystem=/my bios:ro" in c, "--filesystem=" + base + "/saves" in c], [true, true, true], "a sandbox may read the game and the BIOS, and write saves")
	t.eq(c.find("XDG_CONFIG_HOME=%s/emulators/ppsspp/config" % base) > c.find("org.ppsspp.PPSSPP"), true, "our folders are set inside the sandbox")
	t.eq(c.any(func(x: String) -> bool: return x in ["sh", "bash", "-c"]), false, "no shell")
	var large := start_of("wiiu", "cemu")
	large.tall = 1600
	for kind: String in ["flatpak", "program"]:
		for how: String in ["ours", "own"]:
			Prefs.write("emulators/settings", {"cemu": how})
			var w := Array(EmulatorRun.command("cemu", {"cemu": {"kind": kind, "at": "the.cemu"}}, large))
			var scale := "--env=GDK_DPI_SCALE=2.00" if kind == "flatpak" and how == "own" else "GDK_DPI_SCALE=2.00"
			t.eq([scale in w, (w.find(scale) < w.find("the.cemu")) == (kind == "program" or how == "own")], [true, true], "Cemu's menu is large enough to touch: %s, %s" % [kind, how])
	Prefs.write("emulators/settings", {"ppsspp": "ours", "retroarch": "own"})
	t.eq([EmulatorRun.menu_size("cemu", 800), EmulatorRun.menu_size("cemu", 0), EmulatorRun.menu_size("dolphin", 1600)], [PackedStringArray(), PackedStringArray(), PackedStringArray()], "and as it was on other screens and in other emulators")
	c = Array(EmulatorRun.command("ra:snes9x", box, start_of("snes", "retroarch")))
	t.eq(c.slice(5), ["/usr/bin/retroarch", "--fullscreen", "-L", "/cores/x_libretro.so", "/roms/snes/My game (World).x"], "with the player's own settings nothing of ours is given")
	Prefs.write("emulators/settings", {})
	var id := OwnEmulators.add("Mine", "program", "/opt/my app", "switch", "-f -g {game}")
	c = Array(EmulatorRun.command(id, {id: {"kind": "program", "at": "/opt/my app"}}, start_of("switch", id)))
	t.eq(c.slice(5), ["/opt/my app", "-f", "-g", "/roms/switch/My game (World).x"], "an added one with its own command")
	OwnEmulators.remove(id)
	var lib := RomLibrary.new()
	var p := RomPlayer.new()
	p.library = lib
	p.quit_game()
	t.eq(p.is_running(), false, "quitting when nothing runs does nothing")
	var gone := Game.new()
	gone.system = "snes"
	gone.path = "/no such game.sfc"
	var log := []
	p.failed.connect(func(_text: String) -> void: log.append(p.is_preparing()))
	p.start(gone)
	t.eq(log, [false], "one that fails is not getting ready any more")
	p._preparing = true
	p.quit_game()
	t.eq(p.is_preparing(), false, "nor one that was ended")
	p.free()
	lib.free()


func cores() -> void:
	var list := "2026-12-01 0a1b2c3d %s.zip\n.zip\n2026-12-01 FFFFFFFF %s.zip\n" % [RetroArchSetup.core_file("snes9x"), RetroArchSetup.core_file("mgba")]
	t.eq([CoreDownload.crc_of(list, "mgba"), CoreDownload.crc_of(list, "nope")], ["ffffffff", ""], "the checksum from the list")
	t.eq("%08x" % CoreDownload.crc32("123456789".to_ascii_buffer()), "cbf43926", "the known CRC32 of 123456789")
	var z := ZIPPacker.new()
	DirAccess.make_dir_recursive_absolute(base)
	z.open(base + "/c.zip")
	z.start_file(RetroArchSetup.core_file("x"))
	z.write_file("123456789".to_ascii_buffer())
	z.close_file()
	z.close()
	var zip := FileAccess.get_file_as_bytes(base + "/c.zip")
	t.eq(CoreDownload.unpack(zip, "00000000", "x", base + "/cores") != "", true, "a damaged core is refused")
	t.eq(FileAccess.file_exists(base + "/cores/" + RetroArchSetup.core_file("x")), false, "and not kept")
	t.eq([CoreDownload.unpack(zip, "cbf43926", "x", base + "/cores"), FileAccess.get_file_as_string(base + "/cores/" + RetroArchSetup.core_file("x"))], ["", "123456789"], "a good one is")


func windows() -> void:
	var at := base + "/win"
	var packages := at + "/Packages"
	t.put(packages + "/Cemu.Cemu_Source/Cemu_2.6/Cemu.exe", "")
	t.put(packages + "/melonDS.melonDS_Source/melonDS.exe", "")
	t.put(packages + "/melonDS.melonDSish_Source/other.exe", "")
	t.put(at + "/Program Files/PCSX2/pcsx2-qt.exe", "")
	t.put(at + "/Program Files/Azahar/readme.txt", "")
	var found := {}
	for id: String in Emulators.ALL:
		found[id] = WindowsEmulators.find(id, [at + "/Program Files"] as Array[String], packages).trim_prefix(at)
	t.eq(found, {"retroarch": "", "ppsspp": "", "pcsx2": "/Program Files/PCSX2/pcsx2-qt.exe", "dolphin": "", "azahar": "",
		"cemu": "/Packages/Cemu.Cemu_Source/Cemu_2.6/Cemu.exe", "melonds": "/Packages/melonDS.melonDS_Source/melonDS.exe"}, "emulators on Windows, installed or unpacked by winget")
	t.eq([WingetInstall.downloaded(""), WingetInstall.downloaded("x 512 KB / 1.00 MB\r y 6.0 MB / 24.0 MB")], [0.0, 0.25], "how far winget is")
	if not WindowsEmulators.is_here():
		return
	var ours := RetroArchSetup.own_folders(at + "/ra")
	t.eq([ours.values().all(func(p: String) -> bool: return p.begins_with(at + "/ra/")), DirAccess.dir_exists_absolute(ours.rgui_config_directory), ours.content_history_path.ends_with("/content_history.lpl")], [true, true, true], "RetroArch writes nothing beside the player's own")
	# A folder with a quote, an ampersand and a percent sign, and what is in it stays.
	var link := at + "/it's a & b %PATH%/link"
	var to := at + "/saves & more"
	t.put(link + "/old.sav", "1")
	EmulatorFiles.lead(link, to)
	EmulatorFiles.lead(link, to)
	t.eq([FileAccess.get_file_as_string(to + "/old.sav"), FileAccess.get_file_as_string(link + "/old.sav"), DirAccess.open(at).is_link(link)], ["1", "1", true], "saves move over and the folder leads to them")
	EmulatorFiles.lead(link, at + "/elsewhere")
	t.eq([FileAccess.file_exists(to + "/old.sav"), FileAccess.file_exists(link + "/old.sav")], [true, false], "leading elsewhere loses no save")
	var pid := OS.create_process("ping", ["-n", "60", "127.0.0.1"])
	t.eq([EmulatorRun.end(pid, 1.0), OS.is_process_running(pid)], ["stopped", false], "one without a window is ended")


func ending() -> void:
	if WindowsEmulators.is_here():
		return
	t.put(base + "/proc/10/stat", "10 (flatpak) S 1 0")
	t.put(base + "/proc/11/stat", "11 (a) b (c) S 10 0")
	t.put(base + "/proc/12/stat", "12 (melonDS) S 11 0")
	t.put(base + "/proc/13/stat", "13 (other) S 1 0")
	t.eq(EmulatorRun.family(10, base + "/proc"), {10: "flatpak", 11: "a) b (c", 12: "melonDS"}, "a process and all it started")
	var pid := OS.create_process("sleep", ["30"])
	t.eq([EmulatorRun.end(pid, 3.0), OS.is_process_running(pid)], ["asked", false], "one without a window is asked to end")
	var file := PackedByteArray([1, 0, 0, 2, 65, 66, 0, 1, 55, 0, 18]) + "MIT-MAGIC-COOKIE-1".to_ascii_buffer() + PackedByteArray([0, 2, 7, 8])
	t.eq([XWindows.key_from(file, "7"), XWindows.key_from(file, "8"), XWindows.key_from(file.slice(0, 9), "7")], [PackedByteArray([7, 8]), PackedByteArray(), PackedByteArray()], "the key of a display")
	t.eq(XWindows.message(5, 6, 7).size(), 32, "an X event has 32 bytes")
	# 1 is a frame around 2, which has 3 inside. 4 has no frame.
	var tree := {0: [1, 4], 1: [2], 2: [3]}
	t.eq(XWindows.outer(0, func(w: int) -> Array: return tree.get(w, []), func(w: int) -> bool: return w > 1), [2, 4], "a window inside one that was asked is not asked too")


func installing() -> void:
	const TABLE := " 1.\t   \torg.a.Locale\t26.08\ti\tflathub\t< 100.0\u00a0MB\n 2.\t   \torg.a.App\tstable\ti\tflathub\t< 300.0\u00a0MB\n"
	var parts := FlatpakInstall.parts_of(TABLE)
	t.eq(parts, [1e8, 3e8] as Array[float], "the parts and their sizes")
	t.eq([FlatpakInstall.progress_of("Installing 1/2…  50%  1.0 MB/s\nInstalling 2/2…   0%", parts), FlatpakInstall.progress_of("Installing 2/2… ██ 50%  11.1 MB/s", parts), FlatpakInstall.progress_of("Installing 1/2… 50%", [] as Array[float]), FlatpakInstall.progress_of("Looking", parts)], [0.25, 0.625, 0.25, 0.0], "how far it is")
	const INFO := "            ID: a.b\n Download Size: 4.4\u00a0MB\nInstalled Size: 7.8\u00a0MB\n       Runtime: org.kde.Platform/x86_64/6.11\n"
	t.eq([FlatpakInstall.download_of(INFO), FlatpakInstall.field(INFO, "Runtime"), FlatpakInstall.download_of("error: x")], [4.4e6, "org.kde.Platform/x86_64/6.11", 0.0], "what Flathub says of an app")
	t.eq(FlatpakInstall.reason("error: Not enough disk space").contains("space"), true, "why it did not work")


func own_programs() -> void:
	for pair: Array in [["/a/My_Emulator-v1.2-x86_64.AppImage", "My Emulator"], ["/a/thing", "thing"], ["/a/Game Box 2.1.AppImage", "Game Box"], ["/a/x86.AppImage", "x86"]]:
		t.eq(OwnEmulators.name_from(pair[0]), pair[1], "a name from " + pair[0])
	var pad := KeyPad.new(CommandLayer.KEYS, 12)
	var said := []
	pad.typed.connect(func(text: String) -> void: said.append(text))
	pad.erased.connect(func() -> void: said.append("erased"))
	for i in 3:
		pad.move(Vector2i.DOWN)
	pad.press()
	t.eq([pad.move(Vector2i.DOWN), pad.move(Vector2i.RIGHT)], [true, true], "past the short last row of letters")
	pad.press()
	t.eq(said, ["-" if CommandLayer.KEYS[36] == "-" else CommandLayer.KEYS[36], "erased"], "a key and the wide keys below")
	pad.free()
	var l := CommandLayer.new("X", "-f {game}")
	var kept := []
	l.kept.connect(func(c: String) -> void: kept.append(c))
	l.press("options")
	l.typed("-g")
	l.press("smaller")
	l.press("menu")
	t.eq(kept, ["-f -g {game}"], "a command changed, the game goes in and out as a whole")
	l.free()


## Leaves the volume of this computer alone.
class Untouched extends SystemControl:
	func read() -> void:
		pass


func in_game() -> void:
	Prefs.write("emulators/settings", {"retroarch": "ours", "dolphin": "ours", "cemu": "ours", "ppsspp": "own", "pcsx2": "ours"})
	var g := Game.new()
	g.store = "rom"
	g.system = "snes"
	g.path = "/roms/snes/Made-up game (World).sfc"
	var about := InGame.about("ra:snes9x", g, true, 0)
	t.eq([about.rows, about.fast, about.saved.max(), about.slots, about.menu], [["slot", "save", "load", "fast", "restart", "menu"], true, 0, [0, 9], "RetroArch"], "what RetroArch can do")
	t.eq(InGame.first_slot("ra:snes9x", g), 0, "without a state the first slot")
	t.put("user://saves/snes/states/Made-up game (World).state3", "x")
	var three: Array = InGame.about("ra:snes9x", g, false, 0).saved
	t.eq([three.size(), three[0], three[3] > 0], [10, 0, true], "it knows which slots have a state")
	t.eq(InGame.first_slot("ra:snes9x", g), 3, "a game starts with the slot saved last")
	loading_by_keys(g)
	if not WindowsEmulators.is_here():
		saving(g)
		resuming(g)
	t.wipe(ProjectSettings.globalize_path("user://saves/snes"))
	t.eq([InGame.keys("dolphin", "save", 1), InGame.keys("dolphin", "save", 3), InGame.keys("melonds", "load", 8), InGame.keys("pcsx2", "load", 0)], [[50, 67], [50, 69], [74], [69]], "a key for each slot")
	t.eq(InGame.about("pcsx2", g, false, 0).rows[0], "save", "PCSX2 chooses the slot in its own menu")
	t.eq([InGame.about("dolphin", g, false, 1).rows, InGame.about("cemu", g, false, 0).rows, InGame.about("ppsspp", g, false, 0).rows], [["slot", "save", "load", "undo"], ["screen", "menu"], []], "others can do less, and nothing with the player's own settings, but the keys of Cemu are always the same")
	t.eq([InGame.keys("cemu", "screen", 0), InGame.keys("cemu", "menu", 0)], [[37, 23], [95]], "Ctrl goes down before Tab, which alone does something else")
	Prefs.write("emulators/settings", {})
	t.eq([InGame.ago(100, 130), InGame.ago(0, 5 * 60), InGame.ago(0, 7300), InGame.ago(0, 90000), InGame.ago(0, 400000)], ["Just now", "5 min ago", "2 h ago", "Yesterday", "4 days ago"], "how long ago")

	if not WindowsEmulators.is_here():
		hearing()
	var e := XWindows.key_event(2, 67)
	t.eq([e.size(), e[0], e[1]], [32, 2, 67], "a pressed key for the X server")

	var system := Untouched.new()
	system.can_sleep = true
	var got := []
	var ids := func(steam: bool, what: Dictionary) -> QuickPanel:
		var p := QuickPanel.new(system, [80, false], steam, true, null, what)
		p.picked.connect(func(id: String) -> void: got.append(id))
		return p
	var steam_game: QuickPanel = ids.call(true, {"rows": []})
	t.eq(steam_game._ids, ["sleep", "close_game", "steam", "steam_quick"], "over a game of Steam's")
	system.can_sleep = false
	t.eq(ids.call(true, {"rows": []})._ids, ["close_game", "steam", "steam_quick"], "no Sleep where the computer cannot")
	system.can_sleep = true
	for name_: String in ["Notepad", "A very long title that no row of this panel can hold - Some Program"]:
		var other: QuickPanel = ids.call(false, {"rows": [], "closes": name_})
		other.size = Vector2(1280, 800)
		other._go(other._ids.find("close_game"))
		other.press("accept")
		var card: Control = other._rows[0].get_parent().get_parent()
		t.eq([other._closing_rows()[0][2], got, card.get_combined_minimum_size().x <= Layer.SIDE], ["Sure? This closes " + name_, [], true], "on Windows the question says what would close")
		other.free()
	var rom: QuickPanel = ids.call(false, about)
	t.eq(rom._ids, ["slot", "save", "load", "fast", "restart", "menu", "sleep", "close_game"], "over an emulator")
	about.saved[1] = 5
	var saved: QuickPanel = ids.call(false, JSON.parse_string(JSON.stringify(about)))
	saved.move(Vector2i.LEFT)
	t.eq(saved.slot, 0, "there is nothing before the first slot")
	saved.move(Vector2i.DOWN)
	saved.press("accept")
	saved.move(Vector2i.DOWN)
	saved.press("accept")
	saved.press("accept")
	t.eq([got, saved._sure], [["save"], ""], "an empty slot has nothing to load")
	for way: Vector2i in [Vector2i.UP, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.DOWN]:
		saved.move(way)
	t.eq(saved.slot, 1, "the next slot")
	saved.press("accept")
	t.eq(got, ["save"], "going back to a state asks first")
	saved.press("accept")
	t.eq(got, ["save", "load"], "and then does it")
	for p: QuickPanel in [steam_game, rom, saved]:
		p.free()
	system.free()


## A stand-in for RetroArch, which is not at the slot we think and, like it,
## waits for a file it may not write.
func saving(g: Game) -> void:
	var first := InGame.state_file("retroarch", g, 0)
	t.put(base + "/fake.sh", """slot=3; n=0
while read word; do
	case $word in
		STATE_SLOT_PLUS) slot=$((slot + 1));;
		STATE_SLOT_MINUS) [ $slot -ge 0 ] && slot=$((slot - 1));;
		SAVE_STATE)
			n=$((n + 1)); s=$slot; [ $slot = 0 ] && s=; [ $slot = -1 ] && s=.auto
			until echo "new $n" 2>/dev/null > "$1$s"; do sleep 0.02; done;;
	esac
done
""")
	t.put("user://saves/snes/states/Made-up game (World).state5", "precious")
	var door := InGame.door(base)
	var c := InGame.through(door, ["sh", base + "/fake.sh", first])
	var pid := OS.create_process(c[0], c.slice(1))
	var read := func(slot: int) -> String: return FileAccess.get_file_as_string(InGame.state_file("retroarch", g, slot)).strip_edges() if FileAccess.file_exists(InGame.state_file("retroarch", g, slot)) else ""
	t.eq(InGame.save_in(door, g, 0, 2), 5, "a full slot was next, and now we know where it is")
	t.eq([read.call(2), read.call(5), read.call(3)], ["new 1", "precious", "x"], "the state is where it was meant to be, and none is lost")
	t.eq(InGame.save_in(door, g, 5, 3), 3, "then it is right at once")
	t.eq([read.call(3), read.call(5)], ["new 2", "precious"], "over the old one")
	t.eq(InGame.save_in(door, g, 0, 1), 4, "an empty slot was next")
	t.eq([read.call(1), read.call(4)], ["new 3", ""], "that is moved too")
	t.eq(FileAccess.get_unix_permissions(first + "5") & FileAccess.UNIX_WRITE_OWNER != 0, true, "none stays locked")
	OS.kill(pid)
	DirAccess.rename_absolute(first + "5", first + "5" + InGame.ASIDE)
	InGame.tidy(g)
	t.eq([read.call(5), FileAccess.file_exists(first + "5" + InGame.ASIDE)], ["precious", false], "and comes back when Uchii ended in between")


## On Windows RetroArch loads the slot it is at, whichever we meant.
func loading_by_keys(g: Game) -> void:
	var file := func(slot: int) -> String: return InGame.state_file("retroarch", g, slot)
	var read := func(slot: int) -> String: return FileAccess.get_file_as_string(file.call(slot)) if FileAccess.file_exists(file.call(slot)) else ""
	var before := InGame._states(g)
	for f: String in before:
		DirAccess.rename_absolute(f, f.get_base_dir().get_base_dir() + "/" + f.get_file())
	t.put(file.call(2), "two")
	t.put(file.call(3), "three")
	var seen := []
	var look := func() -> bool:
		seen.append([2, 3, 4].map(read))
		return false
	InGame._load_in_place(look, g, file.call(2), 2)
	t.eq(seen, [["two", "two", ""]], "it gets the right state from any slot that has one")
	t.eq([2, 3, 4].map(read), ["two", "three", ""], "and then all are as they were")
	t.put(base + "/closed", "closed")
	InGame._load_in_place(look, g, base + "/closed", 4)
	t.eq([seen[1], [2, 3, 4].map(read)], [["closed", "closed", "closed"], ["two", "three", ""]], "also the one from closing, in a slot that was empty")
	t.eq(DirAccess.get_files_at(file.call(2).get_base_dir()), PackedStringArray([file.call(2).get_file(), file.call(3).get_file()]), "nothing is left behind")
	# Uchii ended while the slots held something else, and slot 4 was empty.
	DirAccess.rename_absolute(file.call(2), file.call(2) + InGame.ASIDE)
	SafeFile.write_text(file.call(4) + InGame.ASIDE, "")
	for slot: int in [2, 4]:
		t.put(file.call(slot), "closed")
	InGame._note(g, "closed".md5_text())
	InGame.tidy(g)
	t.eq([[2, 3, 4].map(read), DirAccess.get_files_at(file.call(2).get_base_dir()).size()], [["two", "three", ""], 2], "all is put back at the next start, and no slot is left over")
	# The game ends during it and starts again: that waits for the worker.
	var slow := func() -> bool:
		OS.delay_msec(400)
		return false
	var worker := Thread.new()
	worker.start(func() -> void:
		InGame._one_by_one.lock()
		InGame._load_in_place(slow, g, file.call(2), 2)
		InGame._one_by_one.unlock())
	OS.delay_msec(150)
	InGame.tidy(g)
	worker.wait_to_finish()
	t.eq([2, 3, 4].map(read), ["two", "three", ""], "a game that starts again meanwhile loses no state")
	t.put(file.call(3) + InGame.ASIDE, "older")
	InGame._load_in_place(look, g, file.call(2), 2)
	t.eq([seen.size(), read.call(2), read.call(3)], [2, "two", "three"], "it loads nothing when it cannot be sure, and nothing is lost")
	DirAccess.remove_absolute(file.call(3) + InGame.ASIDE)
	# A state that could not come back is only in there.
	t.put(file.call(4) + InGame.ASIDE, "four")
	InGame._load_in_place(look, g, base + "/closed", 4)
	t.eq([seen.size(), FileAccess.get_file_as_string(file.call(4) + InGame.ASIDE)], [2, "four"], "one that is still aside is never replaced")
	InGame.tidy(g)
	t.eq(read.call(4), "four", "and comes back later")
	DirAccess.remove_absolute(file.call(4))
	InGame._load_in_place(look, g, file.call(4), 4)
	t.eq([seen[2], [2, 3, 4].map(read)], [["", "", ""], ["two", "three", ""]], "with an empty slot it can load no other")
	var saves := func() -> bool:
		t.put(file.call(2), "new two")
		t.put(file.call(4), "new four")
		return false
	InGame._load_in_place(saves, g, base + "/closed", 4)
	t.eq([[2, 3, 4].map(read), FileAccess.get_file_as_string(StateBefore.file(file.call(2)))], [["new two", "three", "new four"], "two"], "what the player saves meanwhile stays, and what it replaced is kept")
	t.eq(DirAccess.get_files_at(file.call(2).get_base_dir()).size(), 3, "and nothing else is left")
	# The place for the replaced one is taken, by a folder with something in it.
	var blocked := StateBefore.file(file.call(2))
	DirAccess.remove_absolute(blocked)
	t.put(blocked + "/x", "x")
	InGame._load_in_place(func() -> bool:
		t.put(file.call(2), "newest two")
		return false, g, file.call(3), 3)
	var aside: String = file.call(2) + InGame.ASIDE
	t.eq([read.call(2), FileAccess.get_file_as_string(aside)], ["newest two", "new two"], "when the old one cannot go anywhere, both stay")
	InGame.tidy(g)
	t.eq([read.call(2), FileAccess.get_file_as_string(aside)], ["newest two", "new two"], "also at the next start")
	t.wipe(blocked)
	InGame.tidy(g)
	t.eq([read.call(2), FileAccess.get_file_as_string(blocked), FileAccess.file_exists(aside), InGame._loading()], ["newest two", "new two", false, {}], "until it can")
	# Uchii ended while the player had just saved.
	DirAccess.rename_absolute(file.call(3), file.call(3) + InGame.ASIDE)
	t.put(file.call(3), "newest three")
	InGame._note(g, "loaded".md5_text())
	InGame.tidy(g)
	t.eq([read.call(3), FileAccess.get_file_as_string(StateBefore.file(file.call(3)))], ["newest three", "three"], "a save is never replaced at the next start")
	DirAccess.remove_absolute(file.call(4))
	for slot: int in [2, 3]:
		DirAccess.remove_absolute(file.call(slot))
	for f: String in before:
		DirAccess.rename_absolute(f.get_base_dir().get_base_dir() + "/" + f.get_file(), f)


## Going back to a state must never cost what the game saved after it.
func resuming(g: Game) -> void:
	const WITH := "ra:snes9x"
	var save := "user://saves/snes/saves/Made-up game (World).srm"
	t.put(save, "level 1")
	var slot := InGame.first_slot(WITH, g)
	RomResume.note(WITH, g, slot)
	t.eq(Prefs.DEFAULTS[RomResume.PREF], true, "a game goes on where it was left, unless the player turns that off")
	Prefs.write(RomResume.PREF, false)
	t.eq([Prefs.read(RomResume.PREF), RomResume.slot_for(WITH, g)], [false, -1], "not when the player turned it off")
	Prefs.write(RomResume.PREF, true)
	t.eq(RomResume.slot_for(WITH, g), slot, "the state saved last")
	t.put(save, "level 1")
	t.put("user://saves/snes/saves/Made-up game (World).rtc", "tick")
	t.put("user://saves/snes/saves/Made-up game (World) 2.srm", "another game")
	t.eq(RomResume.slot_for(WITH, g), slot, "RetroArch writes the same again when it ends")
	t.put(save, "level 2")
	t.eq(RomResume.slot_for(WITH, g), -1, "not when the game has saved since")
	t.put(save, "level 1")
	t.eq([RomResume.slot_for("ra:bsnes", g), RomResume.slot_for("dolphin", g)], [-1, -1], "not in another core or emulator")
	DirAccess.remove_absolute(save)
	t.eq(RomResume.slot_for(WITH, g), -1, "not when the save is gone")
	RomResume.note(WITH, g, slot)
	t.eq(RomResume.slot_for(WITH, g), slot, "a game that never saved")
	t.eq(KeptStart.slot(WITH, g), slot, "and it starts there")
	DirAccess.make_dir_recursive_absolute(KeptState.file(g).get_base_dir())
	KeptStart.lead(g, slot, KeptState.file(g))
	t.eq(KeptStart.slot(WITH, g), -1, "but not with a file left from last time, which would come first")
	KeptStart.clear(g)
	t.eq(KeptStart.slot(WITH, g), slot, "until that is gone")
	t.put(save, "level 1")
	var saved := RomResume.save_of(g)
	t.put(save, "level 2")
	RomResume.note(WITH, g, slot, saved)
	t.eq(RomResume.slot_for(WITH, g), -1, "nor when the game saved again before the state was noted")
	DirAccess.remove_absolute(save)
	RomResume.note(WITH, g, slot)
	t.put(save, "level 1")
	t.eq(RomResume.slot_for(WITH, g), -1, "until it does")
	DirAccess.remove_absolute(save)
	DirAccess.remove_absolute(InGame.state_file("retroarch", g, slot))
	t.eq(RomResume.slot_for(WITH, g), -1, "not when the state is gone")
	t.put(RomResume.NOTES, "[broken")
	t.eq(RomResume.slot_for(WITH, g), -1, "a broken note does no harm")
	DirAccess.remove_absolute(RomResume.NOTES)
	Prefs.write(RomResume.PREF, false)


func speed_up() -> void:
	var go: Dictionary = Handheld.ALL["Lenovo Legion Go"]
	var as_built := ExtraButtons.in_games("right", go)
	var swapped := ExtraButtons.in_games("menu", go)
	var legion := [Handheld.short(go, "left"), Handheld.short(go, "right")]
	t.eq([SpeedUp.chosen(true).with, _words(SpeedUp.chosen(true), swapped), _words(SpeedUp.chosen(true), as_built)], ["right", "Menu + RT", legion[1] + " + RT"], "with the Uchii button, whichever that is")
	var view := SpeedUp.chosen(false)
	t.eq([view, _words(view, ExtraButtons.in_games(UchiiButton.OFF, {}))], [{"how": "hold", "with": "view", "button": "rt"}, "View + RT"], "and with View where there is none")
	Prefs.write("controls/fast_how", "toggle")
	Prefs.write("controls/fast_button", "x")
	var right := SpeedUp.chosen(true)
	t.eq([right.with, SpeedUp.chosen(false).with, _words(right, as_built)], ["right", "view", legion[1] + " + X"], "without that button it is View")
	t.eq([_words(view, swapped), _words(right, swapped), swapped.menu], [legion[0] + " + RT", "Menu + X", legion[1]], "swapped, it says which button to press")
	var ra := SpeedUp.retroarch(view, "view")
	t.eq([ra.input_enable_hotkey_btn, ra.input_hold_fast_forward_axis, ra.input_toggle_fast_forward_axis], ["7" if WindowsEmulators.is_here() else "6", "+5", "nul"], "RetroArch")
	ra = SpeedUp.retroarch(right, "right")
	t.eq([ra.input_enable_hotkey, ra.input_enable_hotkey_btn, ra.input_toggle_fast_forward_btn, ra.input_hotkey_device_merge], ["pause", "nul", "2", "true"], "and with a key")
	t.eq([SpeedUp.pcsx2(view).HoldTurbo, SpeedUp.pcsx2(right).ToggleTurbo, SpeedUp.pcsx2({}).HoldTurbo], ["SDL-0/Back & SDL-0/+RightTrigger", "Keyboard/Pause & SDL-0/FaceWest", "Keyboard/Period"], "PCSX2")
	t.eq([SpeedUp.PCSX2_FIRST.SaveStateToSlot, SpeedUp.PCSX2_FIRST.LoadStateFromSlot, SpeedUp.PCSX2_FIRST.OpenPauseMenu], ["Keyboard/F1", "Keyboard/F3", "Keyboard/Escape"], "the keys the quick settings press are there")
	t.eq([SpeedUp.ppsspp(view)["Fast-forward"], SpeedUp.ppsspp(right).SpeedToggle], ["1-61,10-196:10-4036", "1-68,1-121:10-191"].map(SpeedUp.ppsspp_here), "PPSSPP")
	t.eq([SpeedUp.ppsspp_first().Cross, SpeedUp.ppsspp_first().Pause, SpeedUp.ppsspp(view)["Fast-forward"]], ["1-54,20-96", "1-111,20-3,20-4034", "1-61,20-109:20-4036"] if WindowsEmulators.is_here() else ["1-54,10-189", "1-111,10-109,10-104,10-4034", "1-61,10-196:10-4036"], "with the numbers of this system")
	mending()
	var tab := "TAB" if WindowsEmulators.is_here() else "Tab"
	t.eq(SpeedUp.dolphin(right, "Pad").values()[0], tab + " | toggle(@(Pause+`SDL/0/Pad:Button W`))", "Dolphin")
	t.eq(SpeedUp.dolphin(view, "XInput Controller").values()[0].contains("XInput/0/Gamepad:Back"), WindowsEmulators.is_here(), "an Xbox controller on Windows")
	t.eq(SpeedUp.dolphin_here("`Button S`", "XInput Controller"), "`Button A`" if WindowsEmulators.is_here() else "`Button S`", "and its buttons")
	for pair: Array in [["`Button S` | `Shoulder L`", "`Button A` | `Shoulder L`"], ["Motor", "`Motor L` | `Motor R`"]]:
		t.eq([SpeedUp.dolphin_names(pair[0], true), SpeedUp.dolphin_names(pair[1], false)], [pair[1], pair[0]], "names of buttons, both ways")
	var pads := base + "/user/Config/pads.ini"
	EmulatorFiles.ini(pads, {}, {"GCPad1": {"Device": "XInput/0/Gamepad", "Buttons/A": "`Button Y`", "Main Stick/Up": "`Right Y+`"}})
	WiiSetup._name_pad(base, ["pads.ini", "GCPad1", "GCPad"], "DualSense Wireless Controller")
	var now := WiiSetup.section_in(pads, "GCPad1")
	t.eq([now["Buttons/A"], now["Main Stick/Up"], now.Device], ["`Button N`" if WindowsEmulators.is_here() else "`Button Y`", "`Right Y+`", "SDL/0/DualSense Wireless Controller"], "another kind of controller keeps what the player chose")
	t.put(pads, "[GCPad1]\r\nDevice = SDL/0/Pad\r\nButtons/A = `Button S`\r\n[GCPad1]\r\nDevice = XInput/0/Gamepad\r\nButtons/A = `Button Y`\r\n")
	t.eq([EmulatorFiles.read(pads, "GCPad1", "Device"), EmulatorFiles.read(pads, "GCPad1", "Buttons/A")], ["XInput/0/Gamepad", "`Button Y`"], "of a section that 0.4.0 wrote twice, the last one")
	t.eq(WiiSetup.section_in(pads, "GCPad1"), {"Device": "XInput/0/Gamepad", "Buttons/A": "`Button Y`"}, "also when all of it is read")
	if WindowsEmulators.is_here():
		var s := start_of("gc", "dolphin")
		s.dir = base + "/no-pad"
		for pad: String in ["", "XInput Controller"]:
			s.pad = pad
			EmulatorSetup.arguments("dolphin", s)
		var made := func(name: String, section: String, key: String) -> Variant: return EmulatorFiles.read(s.dir + "/user/Config/" + name, section, key)
		t.eq([made.call("GCPadNew.ini", "GCPad1", "Device"), made.call("GCPadNew.ini", "GCPad1", "Buttons/A")], ["XInput/0/Gamepad", "`Button A`"], "a controller that comes after the first start")
		t.eq(made.call("GFX.ini", "Settings", "BorderlessFullscreen"), "True", "our panel can be over its picture")
		var old := SpeedUp.dolphin_first(false)
		old["General/Toggle Pause"] = "F11"
		EmulatorFiles.ini(s.dir + "/user/Config/Hotkeys.ini", {}, {"Hotkeys": old})
		EmulatorSetup.arguments("dolphin", s)
		t.eq([made.call("Hotkeys.ini", "Hotkeys", "Device"), made.call("Hotkeys.ini", "Hotkeys", "General/Toggle Pause"), made.call("Hotkeys.ini", "Hotkeys", "General/Stop")], [SpeedUp.DOLPHIN_WINDOWS, "F11", ""], "keys from 0.4.0 are put right, but not the player's own")
	t.eq(SpeedUp.dolphin(view, "").values()[0], tab, "without a controller only the keyboard")
	var dir := base + "/fast"
	t.eq([SpeedUp.is_due(dir, {}), SpeedUp.is_due(dir, view), SpeedUp.is_due(dir, {}), SpeedUp.is_due(dir, {})], [false, true, true, false], "off is written once, and only after it was on")
	t.put(base + "/bom.ini", "\uFEFF[A]\nx = 1\n")
	EmulatorFiles.ini(base + "/bom.ini", {}, {"A": {"x": 2}})
	t.eq(FileAccess.get_file_as_string(base + "/bom.ini"), "[A]\nx = 2\n", "a mark before the first section")
	t.put(base + "/crlf.ini", "[A]\r\nx = 1\r\ny = 3\r\n[B]\r\nz = 4\r\n")
	EmulatorFiles.ini(base + "/crlf.ini", {}, {"A": {"x": 2}})
	t.eq(FileAccess.get_file_as_string(base + "/crlf.ini"), "[A]\nx = 2\ny = 3\n[B]\nz = 4\n", "lines that end as on Windows")
	t.put(base + "/twice.ini", "[A]\r\nx = 1\r\ny = 3\r\n[B]\r\nz = 4\r\n[A]\nx = 5\nw = 6\n")
	EmulatorFiles.ini(base + "/twice.ini", {}, {"B": {"z": 7}})
	t.eq(FileAccess.get_file_as_string(base + "/twice.ini"), "[A]\nx = 5\ny = 3\nw = 6\n[B]\nz = 7\n", "a section that was written twice")
	var press := InputEventJoypadMotion.new()
	press.axis = JOY_AXIS_TRIGGER_RIGHT
	press.axis_value = 1.0
	t.eq([SpeedUp.is_pressed(press, "rt"), SpeedUp.is_pressed(press, "x")], [true, false], "only the button that was chosen")
	for id: String in ["how", "button"]:
		Prefs.write("controls/fast_" + id, Prefs.DEFAULTS["controls/fast_" + id])


## What Uchii 0.4.0 left behind on Windows.
func mending() -> void:
	var file := base + "/mend/controls.ini"
	EmulatorFiles.ini(file, {}, {"ControlMapping": {"Cross": SpeedUp.PPSSPP_FIRST.Cross, "Circle": "1-52,10-999"}})
	EmulatorSetup._mend_ppsspp(file)
	t.eq([EmulatorFiles.read(file, "ControlMapping", "Cross"), EmulatorFiles.read(file, "ControlMapping", "Circle")], [SpeedUp.ppsspp_here(SpeedUp.PPSSPP_FIRST.Cross), "1-52,10-999"], "the wrong numbers are put right, and what the player chose stays")
	EmulatorFiles.ini(file, {}, {"ControlMapping": SpeedUp.PPSSPP_DEAF})
	EmulatorSetup._mend_ppsspp(file)
	t.eq([EmulatorFiles.read(file, "ControlMapping", "L"), EmulatorFiles.read(file, "ControlMapping", "R")], ["1-45,20-102", "1-51,20-103"] if WindowsEmulators.is_here() else ["1-45,10-193,10-194", "1-51,10-192,10-195"], "L and R work, also with a file PPSSPP wrote itself")
	EmulatorFiles.ini(file, {}, {"ControlMapping": {"L": "1-45"}})
	EmulatorSetup._mend_ppsspp(file)
	t.eq(EmulatorFiles.read(file, "ControlMapping", "L"), "1-45", "but not over the player's own")
	var s := start_of("psp", "ppsspp")
	s.dir = base + "/psp-new"
	EmulatorSetup.arguments("ppsspp", s)
	file = s.dir + "/memstick/PSP/SYSTEM/controls.ini"
	t.eq([EmulatorFiles.read(file, "ControlMapping", "L"), EmulatorFiles.read(file, "ControlMapping", "Fast-forward")], [null, null] if WindowsEmulators.is_here() else [SpeedUp.PPSSPP_FIRST.L, "1-61"], "from the first start on, without shortcuts too")


## The shortcut for fast forward in words.
func _words(c: Dictionary, called: Dictionary) -> String:
	return Shortcuts.words("fast", {"with": c.with, "fast": c}, called)


func hearing() -> void:
	# The way in: a stand-in reads what we say, without a name being a command.
	var door := InGame.door(base)
	var c := InGame.through(door, ["head", "-n", "1", "-", "$(touch %s/oops)" % base])
	t.eq([c[0], c[-1]], ["sh", "$(touch %s/oops)" % base], "the command itself is not changed")
	var io := OS.execute_with_pipe(c[0], InGame.through(door, ["head", "-n", "1"]).slice(1))
	t.eq([InGame.tell(door, "SAVE_STATE"), io.stdio.get_line()], [true, "SAVE_STATE"], "it hears us")
