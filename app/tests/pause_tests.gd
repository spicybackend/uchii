extends RefCounted
## An emulated game stands still under the quick settings: how it is known that
## it does, what is written for it, and what comes after what.

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-pause"


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	signs()
	memory()
	setting()
	keys()
	by_focus()
	if not WindowsEmulators.is_here():
		live()
		left_behind()
		await picked()
		await forgotten()
	Prefs.remove(GamePause.PREF)
	t.wipe(base)


func signs() -> void:
	const GOES := PauseSigns.GOES
	const STANDS := PauseSigns.STANDS
	const UNKNOWN := PauseSigns.UNKNOWN
	t.eq([PauseSigns.answer("GET_STATUS PLAYING snes,x\n"), PauseSigns.answer("a core\nGET_STATUS PLAYING a,b\nGET_STATUS PAUSED a,b\n"), PauseSigns.answer("GET_STATUS CONTENTLESS"), PauseSigns.answer("")], [GOES, STANDS, UNKNOWN, UNKNOWN], "RetroArch's last answer counts")
	t.eq([PauseSigns.log_says("x\n[1] (VMManager) Pausing...\n", GOES), PauseSigns.log_says("(VMManager) Pausing...\n(VMManager) Resuming...\n", STANDS), PauseSigns.log_says("nothing\n", STANDS)], [STANDS, GOES, STANDS], "PCSX2's last word counts, and without one it is as before")
	t.eq([PauseSigns.title_says("[60/60] melonDS 1.1"), PauseSigns.title_says("melonDS 1.1"), PauseSigns.title_says("Uchii"), PauseSigns.title_says("")], [GOES, STANDS, UNKNOWN, UNKNOWN], "melonDS says it in its title")
	t.eq(PauseSigns.of({"id": "cemu"}).read(), UNKNOWN, "nothing is known of the others")
	var s := PauseSigns.of({"id": "pcsx2", "dir": base, "pid": 1, "since": 0})
	t.eq(s.read(), UNKNOWN, "nor without a log")
	var file := base + "/data/PCSX2/logs/emulog.txt"
	t.put(file, "start\n")
	t.eq(s.read(), GOES, "a game that never stopped goes")
	t.put(file, "start\n(VMManager) Pausing...\n(VMManager) Resum")
	t.eq(s.read(), STANDS, "half a line does not count yet")
	t.put(file, "start\n(VMManager) Pausing...\n(VMManager) Resuming...\n")
	t.eq(s.read(), GOES, "and then it does")
	t.eq(PauseSigns.of({"id": "pcsx2", "dir": base, "pid": 1, "since": 1 << 40}).read(), UNKNOWN, "a log from before this start says nothing")


func memory() -> void:
	var file := base + "/memory"
	var bytes := PackedByteArray()
	bytes.resize(3 << 20)
	bytes[100] = 1
	bytes[(2 << 20) + 5] = 1
	var f := FileAccess.open(file, FileAccess.WRITE_READ)
	f.store_buffer(bytes)
	f.flush()
	var s := PauseSigns.new()
	t.eq([s.moves_in(file), s._lively], [PauseSigns.STANDS, []], "nothing changes in the memory of a game that stands")
	var stop := [false]
	var wrote := [0]
	var writes := func() -> void:
		var n := 0
		while not stop[0]:
			n += 1
			f.seek((2 << 20) + 5)
			f.store_32(n)
			f.flush()
			wrote[0] = n
			OS.delay_msec(5)
	var task := WorkerThreadPool.add_task(writes, true)
	# On a busy computer the worker can start late.
	for _i in 1000:
		if wrote[0] > 0:
			break
		OS.delay_msec(5)
	t.eq([s.moves_in(file), s._lively], [PauseSigns.GOES, [2]], "and in one that goes it does, in a part that is remembered")
	stop[0] = true
	WorkerThreadPool.wait_for_task_completion(task)
	t.eq([s.moves_in(file), s.moves_in(base + "/none")], [PauseSigns.STANDS, PauseSigns.UNKNOWN], "until it stands")
	f.close()


func setting() -> void:
	t.eq(Prefs.read(GamePause.PREF), false, "it is off at first")
	t.eq(PauseKeys.names(PauseKeys.HERE), "RetroArch, PCSX2, Dolphin, PPSSPP, melonDS and Azahar", "the emulators it works in")
	t.eq(PauseKeys.names(PauseKeys.ON_WINDOWS), "RetroArch, PCSX2, Dolphin and PPSSPP", "and those on Windows")
	t.eq(FileAccess.file_exists("res://icons/pause.svg.import"), true, "with a picture")


func start(id: String, on: bool) -> bool:
	var s := EmulatorSetup.Start.new()
	s.game = Game.new()
	s.game.system = {"retroarch": "snes", "ppsspp": "psp", "pcsx2": "ps2", "melonds": "nds", "dolphin": "gc", "azahar": "n3ds", "cemu": "wiiu"}[id]
	s.game.path = "/roms/x"
	s.rom = "/roms/x"
	s.core = "/cores/x.so"
	s.dir = base + "/" + id
	s.saves = base + "/saves"
	s.fast = {"how": "hold", "with": "view", "button": "rt"}
	s.choice = "ra:snes9x" if id == "retroarch" else id
	s.pauses = on
	EmulatorSetup.arguments(id, s)
	return s.pauses


func text(id: String) -> String:
	return FileAccess.get_file_as_string(base + "/" + id + PauseKeys.FILES[id])


func value(id: String, section: String, key: String) -> Variant:
	return EmulatorFiles.read(base + "/" + id + PauseKeys.FILES[id], section, key)


func keys() -> void:
	if WindowsEmulators.is_here():
		return
	for id: String in PauseKeys.HERE:
		start(id, false)
		var before := text(id)
		t.eq([start(id, false), FileAccess.file_exists(base + "/" + id + PauseKeys.NOTE)], [false, false], id + ": nothing is noted while it is off")
		t.eq(start(id, true), true, id + ": it can stand still")
		var with := text(id)
		start(id, true)
		t.eq(text(id), with, id + ": a second start changes nothing more")
		start(id, false)
		t.eq([Array(text(id).split("\n")).filter(func(l: String) -> bool: return l not in before.split("\n") and not l.begins_with("HK_Pause") and not l.begins_with("[")), FileAccess.file_exists(base + "/" + id + PauseKeys.NOTE)], [[], false], id + ": off again, all is as before")
	t.eq(start("cemu", true), false, "Cemu cannot")
	# What the player has stays.
	var hotkeys: String = base + "/dolphin" + PauseKeys.FILES.dolphin
	EmulatorFiles.ini(hotkeys, {}, {"Hotkeys": {PauseKeys.DOLPHIN: "F11"}})
	start("dolphin", true)
	t.eq(value("dolphin", "Hotkeys", PauseKeys.DOLPHIN), "F11 | " + PauseKeys.DOLPHIN_PIPE, "the player's key in Dolphin works beside ours")
	start("dolphin", false)
	t.eq(value("dolphin", "Hotkeys", PauseKeys.DOLPHIN), "F11", "and is alone again after it")
	EmulatorFiles.ini(base + "/pcsx2" + PauseKeys.FILES.pcsx2, {}, {"Hotkeys": {"TogglePause": "Keyboard/P"}})
	t.eq([start("pcsx2", true), value("pcsx2", "Hotkeys", "TogglePause")], [false, "Keyboard/P"], "another key for it in PCSX2 stays")
	EmulatorFiles.ini(base + "/pcsx2" + PauseKeys.FILES.pcsx2, {}, {"Hotkeys": {"TogglePause": null, "Mute": "Keyboard/Space"}})
	t.eq([start("pcsx2", true), value("pcsx2", "Hotkeys", "TogglePause")], [false, null], "and so does our key for something else")
	EmulatorFiles.ini(base + "/melonds" + PauseKeys.FILES.melonds, {}, {PauseKeys.MELONDS_PART: {"HK_Pause": "-1", "HK_Reset": PauseKeys.MELONDS[1]}})
	t.eq([start("melonds", true), value("melonds", PauseKeys.MELONDS_PART, "HK_Pause")], [false, "-1"], "in melonDS too")
	EmulatorFiles.ini(base + "/ppsspp" + PauseKeys.FILES.ppsspp, {}, {"ControlMapping": {PauseKeys.PPSSPP[0]: "10-188"}})
	t.eq([start("ppsspp", true), value("ppsspp", "ControlMapping", PauseKeys.PPSSPP[0])], [true, "10-188,1-138"], "PPSSPP takes both")
	start("ppsspp", false)
	t.eq(value("ppsspp", "ControlMapping", PauseKeys.PPSSPP[0]), "10-188", "and only the player's after it")
	EmulatorFiles.ini(base + "/azahar" + PauseKeys.FILES.azahar, {}, {"UI": {PauseKeys.AZAHAR[0]: "F3"}}, "=")
	t.eq(start("azahar", true), false, "another key in Azahar stays as well")


## Windows: the emulators' own setting, noted and put back.
func by_focus() -> void:
	for id: String in PauseKeys.ON_WINDOWS:
		var dir := base + "/win-" + id
		var f: Array = PauseKeys.FOCUS[id]
		EmulatorFiles.ini(dir + f[0], {}, {f[1]: {f[2]: "no"}})
		t.eq([PauseKeys.set_up(id, dir, true, true), EmulatorFiles.read(dir + f[0], f[1], f[2])], [true, f[3]], id + " stops by itself on Windows")
		t.eq([PauseKeys.set_up(id, dir, false, true), EmulatorFiles.read(dir + f[0], f[1], f[2])], [false, "no"], id + " has what it had when that is off")
	t.eq([PauseKeys.set_up("azahar", base, true, true), PauseKeys.set_up("melonds", base, true, true)], [false, false], "those with the player's own settings are left alone")


# ---- a stand-in for RetroArch, which says how it stood at each word


## It stops and goes as RetroArch does. With `stuck` there it never stops.
const FAKE := """s=PLAYING
trap 'echo "end $s" >> "$1"; exit' TERM
echo ready >> "$1"
while read -r a b; do
	[ "$a" = GET_STATUS ] && { echo "GET_STATUS $s snes,x"; continue; }
	[ "$a" = PAUSE_TOGGLE ] && { [ -e "$1.stuck" ] && continue; [ $s = PLAYING ] && s=PAUSED || s=PLAYING; continue; }
	echo "$a $s" >> "$1"
	[ "$a" = SAVE_STATE ] && echo new > "$2"
done
"""
var pid := 0
var door := ""


func fake(state := "") -> GamePause:
	DirAccess.remove_absolute(base + "/heard")
	DirAccess.remove_absolute(base + "/heard.stuck")
	t.put(base + "/fake.sh", FAKE)
	door = InGame.door(base)
	var c := InGame.through(door, ["sh", base + "/fake.sh", base + "/heard", state], base + InGame.ANSWERS)
	pid = OS.create_process(c[0], c.slice(1))
	for i in 100:
		if heard() != "":
			break
		OS.delay_msec(20)
	var s := EmulatorSetup.Start.new()
	s.choice = "ra:snes9x"
	s.dir = base
	s.pauses = true
	var p := GamePause.of(s, pid)
	p.watcher = func() -> bool: return true
	return p


func heard() -> String:
	return FileAccess.get_file_as_string(base + "/heard") if FileAccess.file_exists(base + "/heard") else ""


func is_noted() -> bool:
	return FileAccess.file_exists(GamePause.NOTE)


func live() -> void:
	Prefs.write(GamePause.PREF, true)
	var p := fake()
	t.eq(p._signs.read(), PauseSigns.GOES, "it answers")
	p.panel(true)
	p.wait()
	t.eq([p._signs.read(), is_noted()], [PauseSigns.STANDS, true], "the panel is there, and the game stands")
	p.page(true)
	p.wait()
	t.eq([p._signs.read(), is_noted()], [PauseSigns.GOES, false], "it goes while the player looks at the picture")
	p.page(false)
	p.wait()
	t.eq(p._signs.read(), PauseSigns.STANDS, "and stands again after that page")
	p.panel(false)
	p.wait()
	t.eq([p._signs.read(), is_noted()], [PauseSigns.GOES, false], "the panel is gone, and it goes")
	for i in 5:
		p.panel(true)
		OS.delay_msec(15 * i)
		p.panel(false)
	p.wait()
	t.eq([p._signs.read(), is_noted()], [PauseSigns.GOES, false], "also after five quick ones")
	GamePause.press(p._r)
	p._signs.becomes(PauseSigns.STANDS, 1000)
	p.panel(true)
	p.wait()
	var noted := is_noted()
	p.panel(false)
	p.wait()
	t.eq([p._signs.read(), noted], [PauseSigns.STANDS, false], "one the player stopped stays so")
	GamePause.press(p._r)
	p._signs.becomes(PauseSigns.GOES, 1000)
	p.watcher = func() -> bool: return false
	p.panel(true)
	p.wait()
	t.eq([p._signs.read(), is_noted()], [PauseSigns.GOES, false], "without the watcher nothing is stopped")
	p.panel(false)
	p.wait()
	p.watcher = func() -> bool: return true
	t.put(base + "/heard.stuck", "")
	p.panel(true)
	p.wait()
	p.panel(false)
	DirAccess.remove_absolute(base + "/heard.stuck")
	p.wait()
	t.eq([p._signs.read(), is_noted()], [PauseSigns.GOES, false], "one that may not stop, as in hardcore mode, is not stopped by setting it going")
	Prefs.write(GamePause.PREF, false)
	p.panel(true)
	p.wait()
	t.eq(p._signs.read(), PauseSigns.GOES, "turned off during a game it counts at once")
	p.panel(false)
	Prefs.write(GamePause.PREF, true)
	OS.kill(pid)
	var s := EmulatorSetup.Start.new()
	s.choice = "ra:snes9x"
	t.eq(GamePause.of(s, 1), null, "nothing is there for an emulator that cannot")


func left_behind() -> void:
	var p := fake()
	p.panel(true)
	p.wait()
	GamePause.settle()
	t.eq([p._signs.read(), is_noted()], [PauseSigns.GOES, false], "a game that a dead Uchii left standing goes on")
	SafeFile.write_text(GamePause.NOTE, JSON.stringify(p._r))
	GamePause.settle()
	t.eq([p._signs.read(), is_noted()], [PauseSigns.GOES, false], "one that goes already is not stopped by that")
	OS.kill(pid)
	SafeFile.write_text(GamePause.NOTE, "[1")
	GamePause.settle()
	t.eq(is_noted(), false, "a broken note is thrown away")


## The game has to go before anything is done to it.
func picked() -> void:
	var g := Game.new()
	g.store = "rom"
	g.system = "snes"
	g.id = "snes-pause"
	g.path = "/roms/snes/Pause test.sfc"
	var state := InGame.state_file("retroarch", g, 0)
	t.put(state, "old")
	for what: String in ["fast", "save", "load", "quit"]:
		var player := RomPlayer.new()
		player.library = RomLibrary.new()
		player._pause = fake(state)
		player.game = g
		player._choice = "ra:snes9x"
		player._pid = pid
		player._door = door
		player.panel_shown(true)
		player._pause.wait()
		var stood := player._pause._signs.read()
		player.panel_shown(false)
		if what == "quit":
			player.quit_game(KeptState.DROP)
		else:
			player.do(what, 0)
		var word: String = {"fast": "FAST_FORWARD", "save": "SAVE_STATE", "load": "LOAD_STATE_SLOT", "quit": "end"}[what]
		for i in 300:
			if heard().contains(word) and not player._busy:
				break
			await t.create_timer(0.02).timeout
		t.eq([stood, heard().contains(word + " PLAYING"), heard().contains("PAUSED")], [PauseSigns.STANDS, true, false], what + ": the game goes before it is done")
		OS.kill(pid)
		await t.create_timer(0.1).timeout
		player.free()
	RomResume.forget(g)
	DirAccess.remove_absolute(state)
	StateBefore.file(state)
	DirAccess.remove_absolute(StateBefore.file(state))


## The game ends while a worker still sees to it, and nobody else keeps it.
func forgotten() -> void:
	Prefs.write(GamePause.PREF, true)
	var steps := [0]
	var left := _left_alone(steps)
	await t.create_timer(0.15).timeout
	t.eq([steps[0], left.get_ref() != null], [1, true], "the worker keeps what it works on")
	await t.create_timer(0.6).timeout
	t.eq(left.get_ref(), null, "and lets go of it when it is done")


## Of its own, so that nothing here still holds it.
func _left_alone(steps: Array) -> WeakRef:
	var s := EmulatorSetup.Start.new()
	s.pauses = true
	s.choice = "pcsx2"
	s.dir = base
	var p := GamePause.of(s, OS.get_process_id())
	p.watcher = func() -> bool:
		steps[0] += 1
		OS.delay_msec(400)
		return false
	p.panel(true)
	return weakref(p)
