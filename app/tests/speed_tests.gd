extends RefCounted
## How fast fast forward is: one choice for all emulators that have a speed.

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-speed"


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	choosing()
	reading()
	writing()
	giving_back()
	not_given_back()
	psp_buttons()
	t.wipe(base)


func choosing() -> void:
	t.eq([FastSpeed.chosen(), FastSpeed.words(FastSpeed.chosen())], [FastSpeed.FASTEST, "Fastest"], "at first as fast as it goes")
	var all := []
	for i in FastSpeed.ALL.size():
		FastSpeed.choose_next()
		all.append(FastSpeed.words(FastSpeed.chosen()))
	t.eq(all, ["1.25x", "1.5x", "2x", "2.5x", "3x", "Fastest"], "each speed, and round again")
	Prefs.write(FastSpeed.PREF, 7.0)
	t.eq(FastSpeed.chosen(), FastSpeed.FASTEST, "a speed there is not counts as none")
	FastSpeed.choose_next()
	t.eq(FastSpeed.chosen(), 1.25, "and goes on with the first")
	Prefs.remove(FastSpeed.PREF)
	t.eq(FastSpeed.row()[4].below, "Only in RetroArch, PCSX2, PPSSPP and melonDS", "the page says where it works")
	var buttons := ButtonMap.new()
	var page := ShortcutSettings.new(SettingsTools.new(), buttons)
	t.eq(page.fast_rows()[-1], FastSpeed.row(), "it is on the page of fast forward")
	page.fast_picked("speed")
	t.eq([FastSpeed.chosen(), page.fast_rows()[-1][3]], [1.25, "1.25x"], "and choosing it there goes to the next speed")
	for reset: Array in [ControlsReset.ALL, SettingsReset.ALL]:
		Prefs.write(FastSpeed.PREF, 2.0)
		SettingsReset.run(reset)
		t.eq(FastSpeed.chosen(), FastSpeed.FASTEST, "a reset takes it back")
	buttons.free()
	for id: String in FastSpeed.FILES:
		t.eq(id in SpeedUp.KNOWN_BY, true, id + " has buttons for it too")


func reading() -> void:
	var f := base + "/r.ini"
	t.put(f, "\uFEFFtop = \"1\"\n[A B]\nx = 1\nk y=2\n[C]\nx = 3\n")
	t.eq([EmulatorFiles.read(f, "", "top"), EmulatorFiles.read(f, "A B", "x"), EmulatorFiles.read(f, "A B", "k y"), EmulatorFiles.read(f, "C", "x")], ["\"1\"", "1", "2", "3"], "a value by its section")
	t.eq([EmulatorFiles.read(f, "", "x"), EmulatorFiles.read(f, "D", "x"), EmulatorFiles.read(base + "/none", "", "x")], [null, null, null], "none is there")
	EmulatorFiles.ini(f, {}, {"A B": {"x": null}, "C": {"no": null}, "D": {"no": null}})
	t.eq(FileAccess.get_file_as_string(f), "top = \"1\"\n[A B]\nk y=2\n[C]\nx = 3\n", "a line is taken out, and nothing else")


func start(id: String, speed: float, how := "hold") -> void:
	var s := EmulatorSetup.Start.new()
	s.game = Game.new()
	s.game.system = {"retroarch": "snes", "ppsspp": "psp", "pcsx2": "ps2", "melonds": "nds", "dolphin": "gc"}[id]
	s.rom = "/roms/x"
	s.dir = base + "/" + id
	s.saves = base + "/saves"
	s.fast = {"how": how, "with": "view", "button": "rt"} if how != "off" else {}
	s.speed = speed
	EmulatorSetup.arguments(id, s)


func value(id: String, section: String, key: String) -> Variant:
	return EmulatorFiles.read(base + "/" + id + FastSpeed.FILES[id], section, key)


func writing() -> void:
	var where := {"retroarch": ["", "fastforward_ratio"], "pcsx2": ["Framerate", "TurboScalar"], "ppsspp": ["Graphics", "AltSpeedPercent"], "melonds": ["", "FastForwardFPS"]}
	var want := {"retroarch": ["\"1.25\"", "\"3.0\""], "pcsx2": ["1.25", "3.0"], "ppsspp": ["125", "300"], "melonds": ["75.0", "180.0"]}
	for id: String in where:
		start(id, FastSpeed.FASTEST)
		var file: String = base + "/" + id + FastSpeed.FILES[id]
		var before := FileAccess.get_file_as_string(file)
		t.eq([value(id, where[id][0], where[id][1]), FileAccess.file_exists(base + "/" + id + FastSpeed.NOTE)], [null, false], id + ": nothing is written on Fastest")
		start(id, 1.25)
		var slow: Variant = value(id, where[id][0], where[id][1])
		start(id, 3.0)
		t.eq([slow, value(id, where[id][0], where[id][1])], want[id], id + ": its own number for a speed")
		start(id, FastSpeed.FASTEST)
		# An empty heading does no harm.
		t.eq([FileAccess.get_file_as_string(file).trim_suffix("[%s]\n" % where[id][0]), FileAccess.file_exists(base + "/" + id + FastSpeed.NOTE)], [before, false], id + ": and all of it is taken out again")
	start("dolphin", 2.0)
	t.eq(FileAccess.file_exists(base + "/dolphin" + FastSpeed.NOTE), false, "Dolphin has no speed for it")
	EmulatorFiles.ini(base + "/melonds" + FastSpeed.FILES.melonds, {}, {"": {"TargetFPS": "59.8261"}})
	start("melonds", 2.0)
	t.eq(value("melonds", "", "FastForwardFPS"), "119.6522", "twice what is normal in melonDS")
	start("melonds", FastSpeed.FASTEST)


## What the player set in the emulator comes back, and what they set there
## later is not undone.
func giving_back() -> void:
	var file: String = base + "/retroarch" + FastSpeed.FILES.retroarch
	var set_to := func(v: String) -> void: EmulatorFiles.ini(file, {}, {"": {"fastforward_ratio": v}})
	var now := func() -> Variant: return value("retroarch", "", "fastforward_ratio")
	set_to.call("\"4.000000\"")
	start("retroarch", 2.0)
	# RetroArch writes it in its own way when it ends.
	set_to.call("\"2.000000\"")
	start("retroarch", 3.0)
	start("retroarch", FastSpeed.FASTEST)
	t.eq(now.call(), "\"4.000000\"", "the player's own speed comes back, also after two of ours")
	start("retroarch", 2.0)
	set_to.call("\"5.000000\"")
	start("retroarch", FastSpeed.FASTEST)
	t.eq(now.call(), "\"5.000000\"", "one they chose in RetroArch meanwhile stays")
	start("retroarch", 2.0)
	set_to.call("\"6.000000\"")
	start("retroarch", 3.0)
	t.eq(now.call(), "\"3.0\"", "ours counts while there is one")
	start("retroarch", FastSpeed.FASTEST)
	t.eq(now.call(), "\"6.000000\"", "and theirs after it")
	t.put(base + "/retroarch" + FastSpeed.NOTE, "[broken")
	start("retroarch", 2.0)
	start("retroarch", FastSpeed.FASTEST)
	t.eq(now.call(), "\"6.000000\"", "a broken note does no harm")


## A drive that is full, or a file that somebody holds, for one start. What the
## player had is only in the notes, so those stay until it is back.
func not_given_back() -> void:
	if OS.get_name() != "Linux":
		return
	var dir := base + "/held"
	var file: String = dir + FastSpeed.FILES.ppsspp
	var size := DisplayOptions.one("ppsspp", "resolution")
	var game := func(speed: float, resolution: String) -> void:
		var s := EmulatorSetup.Start.new()
		s.choice = "ppsspp"
		s.game = Game.new()
		s.game.system = "psp"
		s.rom = "/roms/x"
		s.dir = dir
		s.saves = base + "/saves"
		s.speed = speed
		if resolution != "":
			s.display = {"resolution": resolution}
		EmulatorSetup.arguments("ppsspp", s)
	var now := func() -> Array: return [EmulatorFiles.read(file, "Graphics", "AltSpeedPercent"), EmulatorFiles.read(file, size.at[0], size.at[1])]
	var full := func(on: bool) -> void:
		if on:
			DirAccess.open(dir).create_link("/dev/full", file + SafeFile.PART)
		else:
			DirAccess.remove_absolute(file + SafeFile.PART)
	var held := func(on: bool) -> void: FileAccess.set_unix_permissions(file, 0 if on else FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	for how: Array in [["a full drive", full], ["a file that is held", held]]:
		t.wipe(dir)
		game.call(FastSpeed.FASTEST, "")
		EmulatorFiles.ini(file, {}, {"Graphics": {"AltSpeedPercent": "300", size.at[1]: "2"}})
		game.call(1.5, "5")
		t.eq(now.call(), ["150", "5"], "ours are in the file, before " + how[0])
		how[1].call(true)
		game.call(FastSpeed.FASTEST, "")
		how[1].call(false)
		t.eq([now.call(), FileAccess.file_exists(dir + FastSpeed.NOTE), FileAccess.file_exists(dir + DisplayFiles.NOTE)], [["150", "5"], true, true], "they could not be taken out, so the notes stay, " + how[0])
		game.call(FastSpeed.FASTEST, "")
		t.eq([now.call(), FileAccess.file_exists(dir + FastSpeed.NOTE), FileAccess.file_exists(dir + DisplayFiles.NOTE)], [["300", "2"], false, false], "and the next start brings back the player's, after " + how[0])
		# From one choice of ours to another.
		game.call(1.5, "5")
		how[1].call(true)
		game.call(2.0, "3")
		how[1].call(false)
		game.call(3.0, "4")
		game.call(FastSpeed.FASTEST, "")
		t.eq(now.call(), ["300", "2"], "ours from before are not taken for the player's, after " + how[0])
	t.wipe(dir)


## In PPSSPP holding the buttons is another thing with a speed than without.
func psp_buttons() -> void:
	var BOTH := SpeedUp.ppsspp_here("10-196:10-4036")
	var file := base + "/ppsspp/memstick/PSP/SYSTEM/controls.ini"
	var keys := func() -> Array: return ["Fast-forward", "Alt speed 1", "SpeedToggle"].map(func(k: String) -> Variant: return EmulatorFiles.read(file, "ControlMapping", k))
	start("ppsspp", FastSpeed.FASTEST)
	t.eq(keys.call(), ["1-61," + BOTH, null, "1-68"], "held, as fast as it goes")
	start("ppsspp", 2.0)
	t.eq(keys.call(), ["1-61", BOTH, "1-68"], "held, at a speed")
	t.eq([value("ppsspp", "Graphics", "AnalogAltSpeedPercent"), value("ppsspp", "Graphics", "AltSpeedPercent2")], ["200", "-1"], "RT alone goes no faster, and there is no third speed to go round")
	start("ppsspp", 2.0, "toggle")
	t.eq(keys.call(), ["1-61", null, "1-68," + BOTH], "on and off, at a speed")
	start("ppsspp", 2.0)
	start("ppsspp", 2.0, "off")
	t.eq(keys.call(), ["1-61", null, "1-68"], "turned off, no button is left")
	start("ppsspp", 2.0)
	start("ppsspp", FastSpeed.FASTEST)
	t.eq(keys.call(), ["1-61," + BOTH, null, "1-68"], "and as it was")
