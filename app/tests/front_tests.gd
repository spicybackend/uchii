extends "res://tests/by_hand.gd"
## An emulated game that runs, and another game over it. Nothing that is meant for
## the one in front may reach the other, in Game Mode and on a desktop. Two sets of
## real processes stand for the games, and a stand-in says whose window is in front.

const SAVED := ["slot", "save", "load", "restart", "undo"]

## Notes that it was told to stop the game.
class Pause:
	extends GamePause
	var did := []

	func panel(is_open: bool) -> void:
		did.append(is_open)

	func wait() -> void:
		pass


var base := OS.get_user_data_dir() + "/test-front-game"
var main: Control
var p: RomPlayer
var rom := Game.new()
var steam := Game.new()
## The process that was started for each, and the one in it with the window.
var emulator := [0, 0]
var store := [0, 0]
var pause: Pause
var now := [0]


func run() -> void:
	telling()
	if OS.get_name() != "Linux":
		return
	t.wipe(base)
	t.app(base + "/steam", 100, "Comet", 4, 1000000)
	t.put(base + "/bin/xprop", "#!/bin/sh\np=$(cat '" + base + "/pid')\ncase \"$*\" in\n*-display*) [ -n \"$p\" ] && printf 'GAMESCOPE_FOCUSED_WINDOW(CARDINAL) = 7\\nGAMESCOPE_FOCUSABLE_WINDOWS(CARDINAL) = 7, 1234, %s\\n' \"$p\";;\n*-id*) echo \"_NET_WM_PID(CARDINAL) = $p\";;\n*) [ -n \"$p\" ] && echo '_NET_ACTIVE_WINDOW(WINDOW): window id # 0x7' || echo '_NET_ACTIVE_WINDOW(WINDOW): window id # 0x0';;\nesac\n")
	OS.execute("chmod", ["+x", base + "/bin/xprop"])
	# Only what this needs, so that nothing real can start or end.
	for program: String in ["env", "sh", "cat", "ps", "kill", "sleep"]:
		var at := []
		OS.execute("which", [program], at)
		DirAccess.open(base).create_link(at[0].strip_edges(), base + "/bin/" + program)
	var before := {}
	var here := {"UCHII_STEAM_DIR": base + "/steam", "UCHII_HEROIC_DIR": base + "/none", "UCHII_EPIC_DIR": base + "/none", "UCHII_XBOX": "off", "UCHII_ROM_BASES": base + "/none", "UCHII_REPORTS": "off", "PATH": base + "/bin", "DISPLAY": "", "GAMESCOPE_WAYLAND_DISPLAY": "", "SteamGamepadUI": ""}
	for name_: String in here:
		before[name_] = OS.get_environment(name_)
		OS.set_environment(name_, here[name_])
	main = load("res://src/main.gd").new()
	main.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.root.add_child(main)
	for i in 600:
		await t.process_frame
		if main.state == main.HOME and main.games.size() == 1:
			break
	p = main._player
	rom.store = "rom"
	rom.system = "snes"
	rom.id = "made-up"
	rom.title = "Paper Comet"
	rom.path = base + "/Paper Comet.sfc"
	steam.store = "steam"
	steam.id = "100"
	steam.title = "Comet"
	Prefs.write("emulators/settings", {"retroarch": "ours"})
	for mode: String in ["1", ""]:
		OS.set_environment("GAMESCOPE_WAYLAND_DISPLAY", "made-up" if mode != "" else "")
		OS.set_environment("SteamGamepadUI", mode)
		await games(", in Game Mode" if mode != "" else ", on a desktop", mode != "")
	await play_time()
	main.free()
	Prefs.write("emulators/settings", {})
	Prefs.remove("home/last_started")
	for name_: String in before:
		if before[name_] == "":
			OS.unset_environment(name_)
		else:
			OS.set_environment(name_, before[name_])
	GameCloser._front = {}
	GameCloser._ends = {}
	GameCloser.closes = {"pid": 0, "choice": ""}
	GameCloser.emulator = FrontGame.NO
	t.wipe(base)


func telling() -> void:
	t.eq([FrontGame.compare({}, 0), FrontGame.compare({}, 5), FrontGame.now(0)], [FrontGame.NO, FrontGame.UNKNOWN, FrontGame.NO], "without an emulator none is in front, and with one nobody may be able to tell")
	t.eq(["yes\n", "no\n", ""].map(FrontGame.from_helper), [FrontGame.YES, FrontGame.NO, FrontGame.UNKNOWN], "what Windows says")


# ---- what there is


## Programs with one below them that has the window, as an emulator in its sandbox.
func _begin(called: String) -> Array:
	var file := base + "/child"
	DirAccess.remove_absolute(file)
	var pid := OS.create_process("sh", ["-c", "sleep 300 & echo $! > '%s'; wait" % file, called])
	while not FileAccess.file_exists(file) or FileAccess.get_file_as_string(file).strip_edges() == "":
		OS.delay_msec(5)
	return [pid, FileAccess.get_file_as_string(file).to_int()]


func _start_emulator() -> void:
	emulator = _begin("emulator")
	p.game = rom
	p._choice = "ra:snes9x"
	p.keys = {"with": "view", "save": "x", "load": "y", "fast": {}}
	p._pid = emulator[0]
	p._keeps = false
	p._stopping = false
	p._settling = false
	p._how = ""
	p._with = ""
	p._played.start()
	p._behind = 0
	p._behind_since = -1
	pause = Pause.new()
	pause._r = {"id": "made-up", "dir": base}
	p._pause = pause


func _end(one: Array) -> void:
	for pid: int in one:
		if pid > 0:
			OS.kill(pid)


func _in_front(pid: int) -> void:
	t.put(base + "/pid", str(pid) if pid > 0 else "")


func _focus(on: bool) -> void:
	main._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN if on else MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)


## The store game or the emulated one takes over after its start.
func _play(g: Game) -> void:
	main._started = g
	main.state = main.STARTING
	_focus(false)


## The panel opens and closes. `[the rows for the emulator, what Close game names,
## whether it ends the emulator, whether the game was stopped]`.
func _panel() -> Array:
	pause.did.clear()
	main._buttons._tell_panel()
	await t.process_frame
	await t.process_frame
	var about: Dictionary = ButtonMap.read_game().about
	GameCloser.confirm()
	return [about.rows.any(func(row: String) -> bool: return row in SAVED), about.get("closes", ""), GameCloser._ends.emulator.pid == emulator[0] and emulator[0] > 0, true in pause.did]


## As the timer does it, without the waiting.
func _ask() -> void:
	var heard := [false]
	main._front.told.connect(func(_answer: int) -> void: heard[0] = true, CONNECT_ONE_SHOT)
	main._front._ask()
	await _until(func() -> bool: return heard[0])


func _until(what: Callable) -> void:
	for i in 300:
		if what.call():
			return
		await wait(0.02)


func _mode() -> Array:
	return [main.state == main.PLAYING, main._activity.quiet, main._state_buttons.listens, main._started.key()]


# ---- checks


const OVER_ROM := [true, "", true, true]
const OVER_OTHER := [false, "", false, false]


func games(where: String, closes_for_real: bool) -> void:
	_start_emulator()
	store = _begin("reaper SteamLaunch AppId=100 --")
	_in_front(emulator[1])
	_play(rom)
	t.eq([await _panel(), p._is_in_front(), _mode()], [OVER_ROM, true, [true, true, true, rom.key()]], "an emulated game alone has its rows and its buttons, and Close game ends it" + where)

	_in_front(store[1])
	_play(steam)
	t.eq([await _panel(), p._is_in_front(), _mode()], [OVER_OTHER, false, [true, true, false, steam.key()]], "over a Steam game none of it reaches the emulated one behind" + where)
	t.eq(GameCloser._ends.front.pid, store[1], "Close game means the one in front" + where)

	# A look at Uchii, and back to the Steam game.
	_focus(true)
	t.eq(main.state, main.HOME, "Uchii is in front" + where)
	_focus(false)
	t.eq([await _panel(), p._is_in_front()], [OVER_OTHER, false], "the same after a look at Uchii, before it had time to look" + where)
	t.eq(_mode(), [true, true, false, steam.key()], "and it knows which game goes on" + where)
	_focus(true)
	_focus(false)
	await _ask()
	t.eq([_mode(), main._front.is_asking()], [[true, true, false, steam.key()], true], "also without the quick settings" + where)

	# And back to the emulated one.
	_focus(true)
	_in_front(emulator[1])
	_focus(false)
	t.eq([await _panel(), p._is_in_front(), _mode()], [OVER_ROM, true, [true, true, true, rom.key()]], "back in the emulated game all of it is there" + where)
	# Steam can change between them without Uchii.
	_in_front(store[1])
	await _ask()
	t.eq(_mode(), [true, true, false, steam.key()], "straight to the other game" + where)
	_in_front(emulator[1])
	await _ask()
	t.eq(_mode(), [true, true, true, rom.key()], "and back" + where)

	# The other game ends by itself, which only Heroic tells, and this one shows.
	main._beside = null
	main._go_home()
	main._front.begin()
	await _ask()
	t.eq([_mode(), main._front.is_asking()], [[true, true, true, rom.key()], false], "an emulated game that comes to the front after another one is followed again" + where)

	# Nobody can tell.
	_play(steam)
	_in_front(0)
	t.eq([await _panel(), p._is_in_front(), GameCloser._ends.emulator.choice], [[false, "Paper Comet", true, false], false, ""], "when nobody can tell, Close game names what it closes, saves it if it can, and nothing else reaches it" + where)

	# It ends while the panel asks.
	_in_front(store[1])
	await _panel()
	t.eq(main._front.is_asking(), true, "two games may run" + where)
	_in_front(emulator[1])
	await _panel()
	_in_front(store[1])
	_end(emulator)
	p._played._sum = 60000
	p._watch.start()
	await _until(func() -> bool: return not p.is_running())
	t.eq(_mode(), [true, true, false, steam.key()], "it ended, and the other game is not disturbed" + where)
	main._closer = -1
	main._close_game()
	t.eq([main._closer, OS.is_process_running(store[0])], [-1, true], "Close game meant that one, so nothing ends in its place" + where)
	t.eq([await _panel(), GameCloser._ends.front.pid], [OVER_OTHER, store[1]], "the next panel means the other game" + where)

	# For real, with an emulator behind.
	_focus(true)
	_start_emulator()
	_play(steam)
	await _panel()
	if closes_for_real:
		main._close_game()
		WorkerThreadPool.wait_for_task_completion(main._closer)
		main._closer = -1
		t.eq([GameCloser._alive([store[1]] as Array[int]), GameCloser._alive([emulator[1]] as Array[int])], [[] as Array[int], [emulator[1]] as Array[int]], "the Steam game is closed, and the emulated one goes on" + where)
	_focus(true)
	_in_front(emulator[1])
	_focus(false)
	await _panel()
	main._close_game()
	t.eq(p.is_ending(), true, "over the emulated game that one is closed" + where)
	p._watch.start()
	p._played._sum = 60000
	await _until(func() -> bool: return not p.is_running())
	_end(emulator)
	# Something else was in front for a moment, and no other game was started.
	_start_emulator()
	_in_front(emulator[1])
	_play(rom)
	_in_front(store[1])
	await _panel()
	t.eq([main._over_rom, p._is_in_front(), _mode()[2]], [false, false, true], "behind a window that is no game it goes on hearing the buttons, and each press looks for itself" + where)
	_end(emulator)
	p._watch.start()
	p._played._sum = 60000
	await _until(func() -> bool: return not p.is_running())
	t.eq([main.state, main._romm_download.paused], [main.HOME, false], "the only game has ended, so downloads go on" + where)
	_end(store)
	_focus(true)
	main._go_home()


## Half an hour of an Xbox game with an emulated one behind it.
func play_time() -> void:
	OS.set_environment("GAMESCOPE_WAYLAND_DISPLAY", "made-up")
	OS.set_environment("SteamGamepadUI", "1")
	var clock := func() -> int: return now[0]
	rom.id = "another"
	var xbox := Game.new()
	xbox.store = "xbox"
	main._played.clock = clock
	for ends: bool in [false, true]:
		xbox.id = "ends-%s" % ends
		p._played.clock = clock
		_start_emulator()
		_in_front(emulator[1])
		_play(rom)
		now[0] += 600000
		_focus(true)
		main._go_home()
		_in_front(OS.get_process_id())
		_play(xbox)
		now[0] += 900000
		if ends:
			_end(emulator)
			p._watch.start()
			await _until(func() -> bool: return not p.is_running())
			t.eq([main.state == main.PLAYING, main._romm_download.paused, main._covers.paused, main._activity.quiet], [true, true, true, true], "the old emulator ends, and nothing starts to download behind the game")
		now[0] += 900000
		_focus(true)
		main._epic_plays.dress([xbox] as Array[Game])
		t.eq([xbox.minutes, main.state], [30, main.HOME], "all of the other game is counted, emulator ends %s" % ends)
		if not ends:
			now[0] += 60000
			_end(emulator)
			p._watch.start()
			await _until(func() -> bool: return not p.is_running())
		_roms_minutes(11 if not ends else 21, "the emulated game counts only its own time")
	# A start over an old emulator that ends just then.
	_start_emulator()
	now[0] += 60000
	main._started = xbox
	main.state = main.STARTING
	_end(emulator)
	p._watch.start()
	await _until(func() -> bool: return not p.is_running())
	t.eq(main.state, main.STARTING, "an old emulator that ends does not call off the next start")
	main._go_home()
	main._started = null


func _roms_minutes(want: int, what: String) -> void:
	main._roms.plays.dress([rom] as Array[Game])
	t.eq(rom.minutes, want, what)
