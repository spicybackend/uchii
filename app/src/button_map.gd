class_name ButtonMap
extends Node
## Gives the buttons of a handheld their work, by what UchiiButton says.
##
## InputPlumber, which Bazzite and SteamOS run, turns the two beside the screen
## into Steam's own menu buttons. This loads a copy of its map in which they, or
## View and Menu, do something else. While Uchii shows, a button for our menus
## sends F13 or F14. In a game the Uchii button sends a D-Bus signal, which the
## game never sees, and we show our quick settings over it; the controller sends
## keys to that panel until it closes. No admin rights are needed.

## The player wants the game under our panel to end.
signal close_wanted
## The panel changed the picture of the game under it, or opened the page for
## that and says nothing yet, see DisplayChoice.
signal display_wanted(what: Dictionary)
## The panel is there now, or gone.
signal panel_shown(on: bool)
## Something for the emulator under our panel, see InGame.
## `slot`: where to save or load, -1 for none.
signal game_wanted(what: String, slot: int)
## A controller with these buttons is known now.
signal found
## `how` or the way the buttons sit is another one now.
signal changed
## A connected controller's own button for the quick settings was pressed while
## Uchii shows.
signal quick_wanted
## While `finding`: this button of a connected controller went down or up. See
## PadWatch for `pad`.
signal heard(pad: Dictionary, button: int, down: bool)

const BUS := "org.shadowblip.InputPlumber"
const DEVICE := "/org/shadowblip/InputPlumber/CompositeDevice"
const FACE := "org.shadowblip.Input.CompositeDevice"
const MARK := "Uchii "
## How a map for `finding` begins.
const FINDS := MARK + "find "
## One that Bazzite's own overlay, OpenGamepadUI, has no use for.
const SIGNAL := "ui_r3"
## What the panel needs from the controller. The rest goes to a key nobody
## uses, so the game sees none of it.
const PANEL_KEYS := {
	"DPadUp": "KeyUp", "DPadDown": "KeyDown", "DPadLeft": "KeyLeft", "DPadRight": "KeyRight",
	"South": "KeyF15", "East": "KeyF16",
}
const PANEL_REST: Array[String] = ["North", "West", "Guide", "Select", "Start", "LeftBumper", "RightBumper", "LeftStick", "RightStick", "QuickAccess", "LeftPaddle1", "LeftPaddle2", "LeftPaddle3", "RightPaddle1", "RightPaddle2", "RightPaddle3"]
## What the buttons of a handheld send while the player looks for one: each
## something of its own, whatever it does otherwise.
const FIND_FOUR := {"left": "keyboard: KeyF14", "right": "keyboard: KeyF13", "view": "gamepad:\n      button: Select", "menu": "gamepad:\n      button: Start"}
const FIND_BACKS := [KEY_F17, KEY_F18, KEY_F19, KEY_F20, KEY_F21, KEY_F22, KEY_F23]
const NOBODY := "KeyF24"
const UNIT := "uchii-panel"
## How the name of one that waits begins, see PanelWindow. Each has its own, as
## the last one can still be on its way out.
const UNIT_READY := "uchii-panel-ready-"
## Seconds until it is started: a game has enough to do at its start.
const READY_IN := 4.0
const READY_AGAIN := 0.3
const IN_GAME: Array[String] = ["game", "combo"]
## Longer than this is no short press, in milliseconds.
const SHORT := 400
## InputPlumber can be later than Uchii. Seconds until each next look for it;
## after that only when the player opens the controls.
const LOOK_AGAIN: Array[float] = [2.0, 5.0, 10.0, 20.0, 40.0]
## Tells the panel, which is a program of its own, what game it is over.
const GAME := "user://panel.json"
## How a line about the picture begins.
const DISPLAY := "display "
## Ends with Uchii, even when that is killed: Steam would wait for it and not
## start Uchii again. What to do when it is told to end comes first: that can be
## right after it started something, and `$!` is that before it has a name. With
## KILL, as the shell of Debian and Ubuntu can lose another signal to one that is
## only just starting.
const LISTEN_SCRIPT := """
trap 'kill -KILL $g $t $!; exit' TERM
gdbus monitor --system --dest "$1" & g=$!
tail --pid=$0 -f /dev/null & t=$!
wait $t
kill $g
"""

## How it went with the map the player asked for: "" before the first try, then
## "setting", "set" or "failed".
var how := ""
## For which choice the map is that is loaded, "off" for the player's own, and
## "find" for the one of `finding`.
var sits := UchiiButton.OFF
## Found once: the paths of the handheld's own controllers.
var _devices: Array[String] = []
## What InputPlumber calls each of them, like "Lenovo Legion Go".
var _names := {}
var _look := true
var _looks := 0
var _later := Timer.new()
var _want := ""
var _have := ""
var _busy := false
## Asked for again while busy.
var _once_more := false
## Uchii ends: a worker that comes late must not load our map again.
var _over := false
var _lock := Mutex.new()
var _listener: Thread
var _listener_id := 0
## Uchii closes. The listener may only just be starting then.
var _leaves := false
## The watcher of `_guard` runs.
var _is_guarded := false
## The second Uchii that shows the panel over a game.
var _panel_open := false
## By which name systemd knows it.
var _panel_unit := UNIT
## Its process on a desktop, where systemd does not look after it.
var _panel_id := 0
## The pipe of the one that waits, {} when none does. Workers take it too.
var _ready_one := {}
var _ready_unit := ""
var _ready_lock := Mutex.new()
var _ready_in := Timer.new()
## When the button was pressed, for the log.
var _asked_at := 0
## See ExtraButtons.looks_like.
var looks_like := ExtraButtons.UNKNOWN
## When the Uchii button went down, and when the one that goes with it did.
var _down_at := -SHORT
var _other_at := -SHORT
## Asked when the panel opens, by a worker: `{ steam, about }`. `steam`: a game of Steam's,
## so its menus have something to say about it.
var game := func() -> Dictionary: return {"steam": true, "about": {"rows": []}}
## The process of the emulator that runs, or 0. Asked by a worker too.
var emulator := func() -> int: return 0
var _again := Timer.new()
## Does all of this on Windows, where there is no InputPlumber.
var windows: WindowsButtons
## Hears the other controllers on Linux.
var _pads: PadWatch
## When the panel was last seen open, for `may_open`.
var _closed_at := -PanelHold.REST
## ShortcutLayer or WiiPressLayer is open: each button has to say what it is in
## a game, also where it is Steam's.
var learning := false:
	set(on):
		learning = on
		check()
## The player looks for the Uchii button, see ButtonFinder and ButtonsPage: each
## button has to say which one it is. Set by `look_for`.
var finding := false
var _lookers := {}
## The buttons that go together with the Uchii button, see Shortcuts.
var goes_with: Array = []
## Uchii listens to the controller behind the game, see StateButtons.
var hears := false
## The Uchii button is down now.
var _is_down := false
var _up_at := -1


func _ready() -> void:
	if WindowsHelper.is_here():
		windows = WindowsButtons.new(self)
		add_child(windows)
	if OS.get_name() == "Linux":
		_pads = PadWatch.new()
		_pads.has_own = is_here
		_pads.held = _on_held
		_pads.heard = func(pad: Dictionary, button: int, down: bool) -> void: heard.emit.call_deferred(pad, button, down)
		add_child(_pads)
	_again.one_shot = true
	_again.wait_time = 0.3
	_again.timeout.connect(check)
	add_child(_again)
	_later.one_shot = true
	_later.timeout.connect(look)
	add_child(_later)
	_ready_in.one_shot = true
	_ready_in.timeout.connect(func() -> void: WorkerThreadPool.add_task(_make_ready))
	add_child(_ready_in)


## Our panel can only go over a game in Steam's Game Mode.
static func can_cover_games() -> bool:
	return OS.get_environment("GAMESCOPE_WAYLAND_DISPLAY") != "" and OS.get_environment("SteamGamepadUI") == "1"


## True once a controller with these buttons is known.
func is_here() -> bool:
	return not _devices.is_empty()


## Which maker's controller InputPlumber turns the handheld's into, by its name
## for it ("xbox-elite", "ds5", "deck-uhid"). "" is one of none in ButtonIcons.
static func pretends(type: String) -> String:
	if type == "":
		return ExtraButtons.UNKNOWN
	return "xbox" if type.begins_with("xb") else "playstation" if type.begins_with("ds") else ""


## The handheld these buttons are on, see Handheld, or empty.
func device() -> Dictionary:
	return Handheld.of(_names.values(), ButtonIcons.model()) if is_here() else {}


## "front" while Uchii shows, "game" in a game it started, "away" elsewhere.
## "combo" is a game in which the Uchii button also goes together with others,
## see SpeedUp: then a short press opens our quick settings.
func want(mode: String) -> void:
	_want = mode
	if windows:
		windows.mode = mode
	# Otherwise Uchii does not see the controller while a game is in front.
	Input.ignore_joypad_on_unfocused_application = mode != "combo" and not (mode == "game" and hears)
	_hear_pads()
	if mode not in IN_GAME and _panel_open:
		_end_panel()
	_keep_ready(READY_IN)
	_go()


## `who` needs every button to say which one it is, or no longer.
func look_for(who: Object, on: bool) -> void:
	if on:
		_lookers[who.get_instance_id()] = true
	else:
		_lookers.erase(who.get_instance_id())
	if finding == _lookers.is_empty():
		finding = not _lookers.is_empty()
		_hear_pads()
		check()


## To those controllers that can open something now, and to all of them while
## the player looks for a button.
func _hear_pads() -> void:
	if _pads == null:
		return
	var in_game := _want in IN_GAME
	_pads.tells = finding
	_pads.wants = func(pad: Dictionary) -> bool: return finding or UchiiButton.wants(pad.own, pad.id, in_game)
	_pads.listen(finding or (in_game and UchiiButton.is_any(is_here())) or (_want == "front" and UchiiButton.has_keys()))


## A button of a controller, or two that were held. The Xbox button and one of
## its own also close the panel; of View and Menu the first does that by itself.
## This is a worker.
func _on_held(what: String, is_own: bool, id := "") -> void:
	if finding or not UchiiButton.opens(what, is_own, id):
		return
	if _want == "front" and UchiiButton.key_of(what) >= 0 and not learning:
		quick_wanted.emit.call_deferred()
	if _want not in IN_GAME:
		return
	if _panel_open:
		if what != PanelHold.BOTH:
			_end_panel()
	elif may_open(what, Time.get_ticks_msec() - _closed_at):
		print("button map: %s on a controller" % what)
		_open_panel(not is_own)


## `ago`: how long the panel has been closed.
static func may_open(what: String, ago: int) -> bool:
	return what != PanelHold.BOTH or ago >= PanelHold.REST


## When the Uchii button went down in a game, -1 if it is up. It still counts
## when it was let go only after `since`.
func down_at(since := -1) -> int:
	return _down_at if _is_down or (since >= 0 and _up_at >= since) else -1


func is_panel_open() -> bool:
	return _panel_open


## Looks again: other programs load maps too, and a controller that was away
## comes back with its own.
func check() -> void:
	_have = ""
	_once_more = _busy
	_go()


## The same after the player chose something: until it is done nobody can say
## that it worked.
func apply() -> void:
	if is_here():
		how = "setting"
	_hear_pads()
	check()


## For InputPlumber once more, if it was not there or not ready before.
func look() -> void:
	if not is_here():
		_look = true
		check()


## Opens Steam's own menu, whatever the buttons do now.
func steam_menu(quick: bool) -> void:
	var chord := ["2", "Gamepad:Button:Guide", "Gamepad:Button:East"] if quick else ["1", "Gamepad:Button:Guide"]
	WorkerThreadPool.add_task(func() -> void:
		for d in _devices:
			_call(d, ["SendButtonChord", "as"] + chord))


func _exit_tree() -> void:
	if _panel_open:
		_end_panel()
	_leaves = true
	_drop_ready()
	if _listener_id > 0:
		stop_listening(_listener_id)
	if _listener:
		_listener.wait_to_finish()
	_over = true
	_work("off")


func _go() -> void:
	if _busy or _want == "" or _want == _have or OS.get_name() != "Linux":
		return
	_busy = true
	var mode := _want
	WorkerThreadPool.add_task(func() -> void:
		_worked.call_deferred(mode, _work(mode)))


func _worked(mode: String, went: Dictionary) -> void:
	_busy = false
	_have = "" if _once_more else mode
	if is_here() and not _once_more:
		_note(went)
	_once_more = false
	if not is_here() and _later.is_stopped() and _looks < LOOK_AGAIN.size():
		_later.start(LOOK_AGAIN[_looks])
		_looks += 1
	if is_here() and _listener == null:
		found.emit()
		_listener = Thread.new()
		_listener.start(_listen)
	_go()


func _note(went: Dictionary) -> void:
	var now := "set" if went.ok else "failed"
	# How it sits is only news when it is not what the player chose.
	var is_news: bool = now != how or (now == "failed" and went.sits != sits)
	how = now
	sits = went.sits
	if is_news:
		changed.emit()


## Loads the map for `mode`. `ok`: InputPlumber did what it was asked.
## `sits`: how the buttons are now, also when it did not.
func _work(mode: String) -> Dictionary:
	var went := {"ok": true, "sits": UchiiButton.OFF}
	_lock.lock()
	if _over and mode != "off":
		_lock.unlock()
		return went
	if mode in IN_GAME and _panel_open:
		mode = "panel"
	if _look and mode != "off":
		_look = false
		_find()
	for d in _devices:
		var now := _profile(d)
		if now == "":
			went.ok = false
			continue
		var file := _saved(d)
		var original := now
		if is_ours(now):
			original = FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else ""
			if original == "":
				went = {"ok": false, "sits": sits_of(now)}
				continue
		var next := original
		if mode != "off":
			var ours := mode
			if mode == "front":
				# The page of the Uchii button can be open below the one that learns.
				ours = "learn" if learning else "find" if finding else mode
			elif mode in IN_GAME and not can_cover_games():
				ours = "away"
			next = remapped(original, ours, UchiiButton.on_handheld())
		# Nobody would put the player's map back if Uchii died.
		if is_ours(next) and not _guard():
			next = original
			went.ok = false
		if name_of(next) != name_of(now):
			# With another map nobody may tell us that it was let go.
			_is_down = false
			# The watcher outside Uchii reads this note too. Without it nobody
			# could put the player's map back, so then ours is not loaded.
			if (is_ours(now) or SafeFile.write_text(file, now)) and _call(d, ["LoadProfileFromYaml", "s", next]):
				now = next
			else:
				went.ok = false
		went.sits = sits_of(now)
	_lock.unlock()
	return went


func _find() -> void:
	for i in 4:
		var path := DEVICE + str(i)
		var out := []
		if OS.execute("busctl", ["--system", "--json=short", "get-property", BUS, path, FACE, "Capabilities"], out) == 0 and "Gamepad:Button:QuickAccess\"" in out[0]:
			var model := []
			var j: Variant = null
			if OS.execute("busctl", ["--system", "--json=short", "get-property", BUS, path, FACE, "Name"], model) == 0:
				j = JSON.parse_string(model[0])
			_names[path] = str(j.get("data", "")) if j is Dictionary else ""
			UchiiButton.backs = UchiiButton.backs_in(out[0], _names[path])
			_devices.append(path)
			looks_like = pretends(_target(path))
			print("button map: %s, as %s" % [_names[path], looks_like])
	if not _devices.is_empty():
		UchiiButton.switched = device().get("switched", false)


## The kind of controller games see. Older versions do not say it.
func _target(device: String) -> String:
	var all: Variant = _property(device, FACE, "TargetDevices")
	for path: Variant in all if all is Array else []:
		if str(path).get_file().begins_with("gamepad"):
			var type: Variant = _property(str(path), "org.shadowblip.Input.Target", "DeviceType")
			return type if type is String else ""
	return ""


func _property(path: String, face: String, what: String) -> Variant:
	var out := []
	if OS.execute("busctl", ["--system", "--json=short", "get-property", BUS, path, face, what], out) != 0:
		return null
	var j: Variant = JSON.parse_string(out[0])
	return j.get("data") if j is Dictionary else null


## Puts the player's map back if Uchii dies. It runs outside Uchii's own
## process tree, because Steam ends that as a whole. False when it cannot.
func _guard() -> bool:
	if not _is_guarded:
		var files := {}
		for d in _devices:
			files[d] = ProjectSettings.globalize_path(_saved(d))
		_is_guarded = OS.execute("env", ["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "systemd-run", "--user", "--quiet", "--collect", "sh", "-c", for_shell(watcher(OS.get_process_id(), files))]) == 0
		if not _is_guarded:
			print("button map: nobody could put the buttons back, so they stay as they are")
	return _is_guarded


## What it runs. `files`: `{ device: where its own map is kept }`.
static func watcher(pid: int, files: Dictionary) -> String:
	var script := "tail --pid=%d -f /dev/null; systemctl --user stop %s 2>/dev/null" % [pid, UNIT]
	for d: String in files:
		script += "; busctl --system get-property %s %s %s ProfileName | grep -q '\"%s' && busctl --system call %s %s %s LoadProfileFromYaml s \"$(cat '%s')\"" % [BUS, d, FACE, MARK, BUS, d, FACE, files[d].replace("'", "'\\''")]
	return script


func _saved(device: String) -> String:
	return "user://button_map_%s.yaml" % device.trim_prefix(DEVICE)


func _profile(device: String) -> String:
	var out := []
	if OS.execute("busctl", ["--system", "--json=short", "call", BUS, device, FACE, "GetProfileYaml"], out) != 0:
		return ""
	var j: Variant = JSON.parse_string(out[0])
	return j.data[0] if j is Dictionary and j.get("data") is Array and not j.data.is_empty() else ""


## True when InputPlumber took it.
func _call(device: String, what: Array) -> bool:
	var out := []
	var arguments := PackedStringArray(["--system", "call", BUS, device, FACE])
	for w: String in what:
		arguments.append(for_shell(w))
	var code := OS.execute("busctl", arguments, out, true)
	if code != 0:
		print("button map: %s: %s" % [what[0], "".join(out).strip_edges().left(200)])
	else:
		print("button map: %s %s" % [what[0], name_of(what[2]) if what[0] == "LoadProfileFromYaml" else what])
	return code == 0


## OS.execute puts arguments between double quotes for a shell, as they are.
static func for_shell(text: String) -> String:
	for c: String in ["\\", "\"", "$", "`"]:
		text = text.replace(c, "\\" + c)
	return text


static func name_of(profile: String) -> String:
	for line in profile.split("\n"):
		if line.begins_with("name: "):
			return line.trim_prefix("name: ")
	return ""


static func is_ours(profile: String) -> bool:
	return name_of(profile).begins_with(MARK)


## The choice a map is for. Its name ends with that. "swapped" is from a version
## before there was one.
static func sits_of(profile: String) -> String:
	if not is_ours(profile):
		return UchiiButton.OFF
	if name_of(profile).begins_with(FINDS):
		return "find"
	var last := name_of(profile).get_slice(" ", name_of(profile).get_slice_count(" ") - 1)
	return "menu" if last == "swapped" else UchiiButton.valid(last)


## Asks LISTEN_SCRIPT to end, so that it takes along what it started. OS.kill
## leaves it no time for that: what is left holds the pipe open, and Uchii
## would wait for it for ever.
static func stop_listening(pid: int) -> void:
	OS.execute("kill", ["-TERM", str(pid)])


## Hears the signal, and when another program loads its own map: Bazzite's
## overlay does that each time a Steam button is pressed.
func _listen() -> void:
	var io := OS.execute_with_pipe("env", ["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "sh", "-c", LISTEN_SCRIPT, str(OS.get_process_id()), BUS])
	if io.is_empty():
		return
	_listener_id = io.pid
	# Closing looked for it a moment too early, and waits for this thread.
	if _leaves:
		stop_listening(io.pid)
	var pipe: FileAccess = io.stdio
	while true:
		var line := pipe.get_line()
		if pipe.get_error() != OK:
			break
		match meaning(line):
			"panel":
				_down_at = Time.get_ticks_msec()
				_is_down = true
				if _want == "game":
					_open_panel()
			"let go":
				_is_down = false
				_up_at = Time.get_ticks_msec()
				# The main thread knows of the other button, but it wakes up
				# only now and then during a game: the time is taken here.
				if _want == "combo" and Time.get_ticks_msec() - _down_at < SHORT:
					_let_go.call_deferred(_down_at)
			"map":
				_is_down = false
				_again.start.call_deferred()


func _let_go(down_at: int) -> void:
	# What the controller did until now arrives with the next frame.
	await get_tree().process_frame
	if _want == "combo" and _other_at < down_at:
		_open_panel()


## `by_other`: with a controller whose buttons do not become keys.
func _open_panel(by_other := false) -> void:
	if not _panel_open:
		_panel_open = true
		_asked_at = Time.get_ticks_msec()
		WorkerThreadPool.add_task(_show_panel.bind(by_other))


## In front of a game this is all Uchii does with the controller, see main.gd.
func _input(e: InputEvent) -> void:
	if _want == "combo" and goes_with.any(func(b: String) -> bool: return SpeedUp.is_pressed(e, b)):
		_other_at = Time.get_ticks_msec()


static func meaning(line: String) -> String:
	if line.contains("InputEvent ('%s', 0.0)" % SIGNAL):
		return "let go"
	if line.contains("InputEvent ('%s', 1.0)" % SIGNAL):
		return "panel"
	if line.contains("'ProfileName': <'") and not line.contains("'ProfileName': <'" + MARK):
		return "map"
	return ""


## For the panel, just before it opens.
func _tell_panel() -> void:
	GameCloser.note_front(emulator.call())
	panel_shown.emit.call_deferred(true)
	var f := FileAccess.open(GAME, FileAccess.WRITE)
	if f:
		var its: Dictionary = game.call()
		if windows or not can_cover_games():
			# Steam's menus are not in reach on a desktop.
			its.steam = false
		f.store_string(JSON.stringify(its))


## What the panel says while it is open.
func hear(line: String) -> void:
	var d: Variant = StoreFiles.parse(line.trim_prefix(DISPLAY)) if line.begins_with(DISPLAY) else null
	if d is Dictionary:
		# This is a worker.
		_pass_on.call_deferred(d)


func _pass_on(d: Dictionary) -> void:
	display_wanted.emit(d)


## What `_tell_panel` wrote. Steam's menus are offered when that is unclear.
static func read_game() -> Dictionary:
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(GAME)) if FileAccess.file_exists(GAME) else null
	var out := {"steam": true, "about": {"rows": []}}
	if got is Dictionary and got.get("about") is Dictionary and got.about.get("rows") is Array:
		out.steam = got.get("steam") != false
		out.about = got.about
	return out


## Runs until the panel closes. It starts outside Steam's process tree, or
## gamescope takes its window for one of the game's and shows that instead.
func _show_panel(by_other := false) -> void:
	var is_desktop := not can_cover_games()
	_tell_panel()
	# The one that waits has no ears for other controllers.
	var io := {} if by_other else _call_ready()
	_work("game")
	if io.is_empty():
		_panel_unit = UNIT
		io = OS.execute_with_pipe("env", panel_command(by_other, is_desktop))
	var pick := ""
	var slot := -1
	if not io.is_empty():
		_panel_id = io.pid if is_desktop else 0
		var pipe: FileAccess = io.stdio
		while true:
			var line := pipe.get_line()
			if pipe.get_error() != OK:
				break
			if line.begins_with("pick "):
				pick = line.trim_prefix("pick ")
			if line.begins_with("slot "):
				slot = int(line.trim_prefix("slot "))
			hear(line)
			if line.begins_with("panel: "):
				print(line)
			if line.begins_with("panel: shown"):
				print("button map: the panel was there after %d ms" % (Time.get_ticks_msec() - _asked_at))
	if pick == "close_game":
		GameCloser.confirm()
	_panel_id = 0
	_panel_open = false
	_closed_at = Time.get_ticks_msec()
	panel_shown.emit.call_deferred(false)
	_keep_ready.call_deferred(READY_AGAIN)
	_work(_want)
	if pick in ["steam", "steam_quick"]:
		steam_menu.call_deferred(pick == "steam_quick")
	elif pick == "close_game":
		close_wanted.emit.call_deferred()
	# Also without a pick: the slot stays chosen.
	elif pick != "" or slot >= 0:
		game_wanted.emit.call_deferred(pick, slot)


## Most of the wait for the panel is Godot getting ready. This leaves out a look
## for a second graphics chip, and for controllers over USB when the panel hears
## none: together about a quarter of it. `{ name: value }`.
static func quick_start(needs_pads: bool) -> Dictionary:
	var out := {"DRI_PRIME": OS.get_environment("DRI_PRIME") if OS.has_environment("DRI_PRIME") else "0"}
	if not needs_pads:
		out.SDL_JOYSTICK_HIDAPI = "0"
	return out


## What starts the second Uchii. systemd hands on none of what says that this is
## Game Mode, so the panel has to be told.
static func panel_command(by_other: bool, is_desktop: bool, waits := "") -> PackedStringArray:
	var c := PackedStringArray(["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "systemd-run", "--user", "--quiet", "--collect", "--pipe", "--wait", "--unit=" + (waits if waits != "" else UNIT), "--property=TimeoutStopSec=3", "--setenv=DISPLAY=:0"])
	for name_: String in ["HOME", "PATH", "XDG_DATA_HOME", "UCHII_SYS_DIR"]:
		if OS.has_environment(name_):
			c.append("--setenv=%s=%s" % [name_, OS.get_environment(name_)])
	var more := quick_start(by_other or is_desktop)
	for name_: String in more:
		c.append("--setenv=%s=%s" % [name_, more[name_]])
	if is_desktop:
		# A desktop puts a new window in front by itself. Steam tells the
		# programs it starts to ignore the real controllers.
		c = PackedStringArray(["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "-u", "SDL_GAMECONTROLLER_IGNORE_DEVICES", "-u", "SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT"])
		for name_: String in more:
			c.append("%s=%s" % [name_, more[name_]])
	c.append_array([OS.get_executable_path(), "--log-file", ProjectSettings.globalize_path("user://logs/panel.log"), "--", "--panel"])
	if by_other or is_desktop:
		c.append(PanelWindow.PADS)
	if not is_desktop:
		c.append(PanelWindow.OVER_GAME)
	if waits != "":
		c.append(PanelWindow.WAITS + str(OS.get_process_id()))
	return c


## Only in Game Mode, where its window can wait without anybody seeing it, and
## with a handheld's own buttons: a controller would be listened to all along.
func _keep_ready(seconds: float) -> void:
	if _want not in IN_GAME or _leaves:
		_ready_in.stop()
		_drop_ready()
	elif can_cover_games() and _ready_one.is_empty() and _ready_in.is_stopped() and not _panel_open:
		_ready_in.start(seconds)


## This is a worker, like the next.
func _make_ready() -> void:
	_ready_lock.lock()
	if _ready_one.is_empty() and _want in IN_GAME and is_here() and UchiiButton.on_handheld() != UchiiButton.OFF and not _leaves and not _panel_open:
		_ready_unit = UNIT_READY + str(Time.get_ticks_msec())
		_ready_one = OS.execute_with_pipe("env", panel_command(false, false, _ready_unit))
	_ready_lock.unlock()


## Calls the one that waits. Its pipe, or {} when there is none.
func _call_ready() -> Dictionary:
	_ready_lock.lock()
	var io := _ready_one
	_ready_one = {}
	_ready_lock.unlock()
	if io.is_empty() or not OS.is_process_running(io.pid):
		return {}
	var pipe: FileAccess = io.stdio
	pipe.store_line(PanelWindow.CALL)
	pipe.flush()
	_panel_unit = _ready_unit
	return io


func _drop_ready() -> void:
	_ready_lock.lock()
	var had := not _ready_one.is_empty()
	_ready_one = {}
	_ready_lock.unlock()
	if had:
		_stop_unit(_ready_unit)


func _end_panel() -> void:
	if _panel_id > 0:
		OS.kill(_panel_id)
		return
	if not can_cover_games():
		return
	_stop_unit(_panel_unit)


func _stop_unit(unit: String) -> void:
	OS.create_process("env", ["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "systemctl", "--user", "stop", unit])


## `original` with our buttons in it. The same text when nothing is to change.
static func remapped(original: String, mode: String, choice: String) -> String:
	var at := original.find("\nmapping:")
	if at < 0 or (mode == "away" and not UchiiButton.is_traded(choice)) or (mode in ["front", "game", "combo"] and not UchiiButton.needs_map(choice)):
		return original
	var ours := targets(mode, choice)
	# The same button a second time. With both in one mapping InputPlumber takes
	# them for a chord: it sends the key 80 ms after the signal, and until then
	# the emulator would let the other button through.
	var more := ""
	if mode == "combo" and UchiiButton.is_mapped(choice):
		var held := button_of(choice)
		more = _mapping(held + " key", held, "keyboard: " + SpeedUp.KEY)
	var out := ""
	for line in original.left(at).split("\n"):
		out += ("name: %s%s %s" % [MARK, {"front": "menus", "away": "steam"}.get(mode, mode), choice] if line.begins_with("name: ") else line) + "\n"
	out += "mapping:\n"
	var body := original.substr(original.find("\n", at + 1) + 1) if original.find("\n", at + 1) > 0 else ""
	for block in ("\n" + body).split("\n- ", false):
		var one := block.strip_edges()
		if one == "":
			continue
		var from := one.get_slice("target_events:", 0)
		var mine := false
		for b: String in ours:
			mine = mine or from.contains("button: " + b + "\n")
		if not mine:
			out += "- " + block.strip_edges(false, true) + "\n"
	for b: String in ours:
		out += _mapping(b, b, ours[b])
	out += more
	if mode == "panel":
		for stick: String in ["LeftStick", "RightStick"]:
			for way: String in ["up", "down", "left", "right"]:
				var key: String = PANEL_KEYS["DPad" + way.capitalize()]
				out += "- name: %s %s\n  source_event:\n    gamepad:\n      axis:\n        name: %s\n        direction: %s\n        deadzone: 0.5\n  target_events:\n  - keyboard: %s\n" % [stick, way, stick, way, key]
		for trigger: String in ["LeftTrigger", "RightTrigger"]:
			out += "- name: %s\n  source_event:\n    gamepad:\n      trigger:\n        name: %s\n        deadzone: 0.3\n  target_events:\n  - keyboard: %s\n" % [trigger, trigger, NOBODY]
	return out


## `{ button: what it sends }`, both by InputPlumber's words. View and Menu are
## not in it where they are the game's own.
static func targets(mode: String, choice: String) -> Dictionary:
	var out := {}
	if mode == "panel":
		for b: String in PANEL_REST:
			out[b] = "keyboard: " + NOBODY
		for b: String in PANEL_KEYS:
			out[b] = "keyboard: " + PANEL_KEYS[b]
		out[button_of(choice)] = "keyboard: KeyF13"
		return out
	if mode == "find":
		for id: String in FIND_FOUR:
			out[UchiiButton.CAPABILITY[id]] = FIND_FOUR[id]
		for i in UchiiButton.backs.size():
			out[UchiiButton.backs[i]] = "keyboard: Key" + OS.get_keycode_string(FIND_BACKS[i])
		return out
	var does := UchiiButton.does(choice, mode != "away")
	for id: String in does:
		var what: String = does[id][1]
		if what == {"view": "view", "menu": "start"}.get(id, "own"):
			continue
		if mode == "front" and what not in ["view", "start"]:
			what = does[id][0]
		out[UchiiButton.capability(id, choice)] = _sends(what, mode)
	return out


static func _sends(what: String, mode: String) -> String:
	match what:
		"view": return _button("Select")
		"start": return _button("Start")
		"quick": return "dbus: " + SIGNAL if mode in IN_GAME else "keyboard: KeyF13"
		"menu": return "keyboard: KeyF14"
	# One of Steam's. While the player learns the buttons it has to say so.
	if mode == "learn":
		return "keyboard: KeyF14"
	return _button("Guide" if what == "steam" else "QuickAccess")


## InputPlumber's word for the Uchii button. Where there is none, the one that
## closes the panel all the same.
static func button_of(choice: String) -> String:
	return choice if UchiiButton.is_back(choice) else UchiiButton.CAPABILITY.get(choice, "QuickAccess")


static func _mapping(name_: String, button: String, to: String) -> String:
	return "- name: %s\n  source_event:\n    gamepad:\n      button: %s\n  target_events:\n  - %s\n" % [name_, button, to]


static func _button(name_: String) -> String:
	return "gamepad:\n      button: " + name_
