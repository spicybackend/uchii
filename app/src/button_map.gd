class_name ButtonMap
extends Node
## The two extra buttons beside the screen (Legion L and R, and the like).
##
## InputPlumber, which Bazzite and SteamOS run, turns them into Steam's own
## menu buttons. While Uchii shows, this loads a copy of the current map in
## which they send F14 and F13 instead. In a game the left one is Steam's again.
## The right one sends a D-Bus signal, which the game never sees, and we show
## our quick settings over it; the controller sends keys to that panel until it
## closes. No admin rights are needed.

## The player wants the game under our panel to end.
signal close_wanted
## Something for the emulator under our panel, see InGame.
## `slot`: where to save or load, -1 for none.
signal game_wanted(what: String, slot: int)
## A controller with these buttons is known now.
signal found

const BUS := "org.shadowblip.InputPlumber"
const DEVICE := "/org/shadowblip/InputPlumber/CompositeDevice"
const FACE := "org.shadowblip.Input.CompositeDevice"
const MARK := "Uchii "
## One that Bazzite's own overlay, OpenGamepadUI, has no use for.
const SIGNAL := "ui_r3"
## What the panel needs from the controller. The rest goes to a key nobody
## uses, so the game sees none of it.
const PANEL_KEYS := {
	"DPadUp": "KeyUp", "DPadDown": "KeyDown", "DPadLeft": "KeyLeft", "DPadRight": "KeyRight",
	"South": "KeyF15", "East": "KeyF16", "QuickAccess": "KeyF13",
}
const PANEL_REST: Array[String] = ["North", "West", "Guide", "Select", "Start", "LeftBumper", "RightBumper", "LeftStick", "RightStick", "LeftPaddle1", "LeftPaddle2", "RightPaddle1", "RightPaddle2", "RightPaddle3"]
const NOBODY := "KeyF24"
const UNIT := "uchii-panel"
const IN_GAME: Array[String] = ["game", "combo"]
## Longer than this is no short press, in milliseconds.
const SHORT := 400
## Tells the panel, which is a program of its own, what game it is over.
const GAME := "user://panel.json"
## Ends with Uchii, even when that is killed: Steam would wait for it and not
## start Uchii again.
const LISTEN_SCRIPT := """
gdbus monitor --system --dest "$1" & g=$!
tail --pid=$0 -f /dev/null & t=$!
trap 'kill $g $t; exit' TERM
wait $t
kill $g
"""

## Found once: the paths of the handheld's own controllers.
var _devices: Array[String] = []
## What InputPlumber calls each of them, like "Lenovo Legion Go".
var _names := {}
var _looked := false
var _want := ""
var _have := ""
var _busy := false
var _lock := Mutex.new()
var _listener: Thread
var _listener_id := 0
## The second Uchii that shows the panel over a game.
var _panel_open := false
## See ExtraButtons.looks_like.
var looks_like := ExtraButtons.UNKNOWN
## When the right button went down, and when the one that goes with it did.
var _down_at := -SHORT
var _other_at := -SHORT
## Asked when the panel opens, by a worker: `{ steam, about }`. `steam`: a game of Steam's,
## so its menus have something to say about it.
var game := func() -> Dictionary: return {"steam": true, "about": {"rows": []}}
var _again := Timer.new()
## ShortcutLayer is open: it needs the buttons also where they are Steam's.
var learning := false:
	set(on):
		learning = on
		check()
## The button that goes together with the right one, see SpeedUp.
var goes_with := "rt"


func _ready() -> void:
	_again.one_shot = true
	_again.wait_time = 0.3
	_again.timeout.connect(check)
	add_child(_again)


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


## What to call the two buttons in the settings, on the device called `model`.
static func buttons_on(model: String) -> String:
	return "Legion buttons" if model.begins_with("Lenovo Legion Go") else "System buttons"


func buttons_name() -> String:
	return buttons_on(_names.values()[0]) if is_here() else ""


## "front" while Uchii shows, "game" in a game it started, "away" elsewhere.
## "combo" is a game in which the right button also goes together with others,
## see SpeedUp: then a short press opens our quick settings.
func want(mode: String) -> void:
	_want = mode
	# Otherwise Uchii does not see the controller while a game is in front.
	Input.ignore_joypad_on_unfocused_application = mode != "combo"
	if mode not in IN_GAME and _panel_open:
		_end_panel()
	_go()


## Looks again: other programs load maps too, and a controller that was away
## comes back with its own.
func check() -> void:
	_have = ""
	_go()


## Opens Steam's own menu, whatever the buttons do now.
func steam_menu(quick: bool) -> void:
	var chord := ["2", "Gamepad:Button:Guide", "Gamepad:Button:East"] if quick else ["1", "Gamepad:Button:Guide"]
	WorkerThreadPool.add_task(func() -> void:
		for d in _devices:
			_call(d, ["SendButtonChord", "as"] + chord))


func _exit_tree() -> void:
	if _panel_open:
		_end_panel()
	if _listener_id > 0:
		OS.kill(_listener_id)
	if _listener:
		_listener.wait_to_finish()
	_work("off")


func _go() -> void:
	if _busy or _want == "" or _want == _have or OS.get_name() != "Linux":
		return
	_busy = true
	var mode := _want
	WorkerThreadPool.add_task(func() -> void:
		_work(mode)
		_worked.call_deferred(mode))


func _worked(mode: String) -> void:
	_busy = false
	_have = mode
	if is_here() and _listener == null:
		found.emit()
		_listener = Thread.new()
		_listener.start(_listen)
	_go()


func _work(mode: String) -> void:
	_lock.lock()
	if mode in IN_GAME and _panel_open:
		mode = "panel"
	if not _looked and mode != "off":
		_looked = true
		_find()
	for d in _devices:
		var now := _profile(d)
		if now == "":
			continue
		var file := _saved(d)
		var original := now
		if is_ours(now):
			original = FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else ""
			if original == "":
				continue
		else:
			var f := FileAccess.open(file, FileAccess.WRITE)
			if f:
				f.store_string(now)
				f.close()
		var next := original
		if mode != "off":
			var ours := mode
			if (mode == "front" and not Prefs.read("controls/own_menus") and not learning) or (mode in IN_GAME and not (Prefs.read("controls/own_in_games") and can_cover_games())):
				ours = "away"
			next = remapped(original, ours, Prefs.read("controls/swap_legion"))
		if name_of(next) != name_of(now):
			_call(d, ["LoadProfileFromYaml", "s", next])
	_lock.unlock()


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
			_devices.append(path)
			looks_like = pretends(_target(path))
			print("button map: %s, as %s" % [_names[path], looks_like])
	if not _devices.is_empty():
		_guard()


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
## process tree, because Steam ends that as a whole.
func _guard() -> void:
	var script := "tail --pid=%d -f /dev/null; systemctl --user stop %s 2>/dev/null" % [OS.get_process_id(), UNIT]
	for d in _devices:
		script += "; busctl --system get-property %s %s %s ProfileName | grep -q '\"%s' && busctl --system call %s %s %s LoadProfileFromYaml s \"$(cat '%s')\"" % [BUS, d, FACE, MARK, BUS, d, FACE, ProjectSettings.globalize_path(_saved(d))]
	OS.create_process("env", ["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "systemd-run", "--user", "--quiet", "--collect", "sh", "-c", script])


func _saved(device: String) -> String:
	return "user://button_map_%s.yaml" % device.trim_prefix(DEVICE)


func _profile(device: String) -> String:
	var out := []
	if OS.execute("busctl", ["--system", "--json=short", "call", BUS, device, FACE, "GetProfileYaml"], out) != 0:
		return ""
	var j: Variant = JSON.parse_string(out[0])
	return j.data[0] if j is Dictionary and j.get("data") is Array and not j.data.is_empty() else ""


func _call(device: String, what: Array) -> void:
	var out := []
	var arguments := PackedStringArray(["--system", "call", BUS, device, FACE])
	for w: String in what:
		arguments.append(for_shell(w))
	var code := OS.execute("busctl", arguments, out, true)
	if code != 0:
		print("button map: %s: %s" % [what[0], "".join(out).strip_edges().left(200)])
	else:
		print("button map: %s %s" % [what[0], name_of(what[2]) if what[0] == "LoadProfileFromYaml" else what])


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


## Hears the signal, and when another program loads its own map: Bazzite's
## overlay does that each time a Steam button is pressed.
func _listen() -> void:
	var io := OS.execute_with_pipe("env", ["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "sh", "-c", LISTEN_SCRIPT, str(OS.get_process_id()), BUS])
	if io.is_empty():
		return
	_listener_id = io.pid
	var pipe: FileAccess = io.stdio
	while true:
		var line := pipe.get_line()
		if pipe.get_error() != OK:
			break
		match meaning(line):
			"panel":
				_down_at = Time.get_ticks_msec()
				if _want == "game":
					_open_panel()
			"let go":
				# The main thread knows of the other button, but it wakes up
				# only now and then during a game: the time is taken here.
				if _want == "combo" and Time.get_ticks_msec() - _down_at < SHORT:
					_let_go.call_deferred(_down_at)
			"map": _again.start.call_deferred()


func _let_go(down_at: int) -> void:
	# What the controller did until now arrives with the next frame.
	await get_tree().process_frame
	if _want == "combo" and _other_at < down_at:
		_open_panel()


func _open_panel() -> void:
	if not _panel_open:
		_panel_open = true
		WorkerThreadPool.add_task(_show_panel)


## In front of a game this is all Uchii does with the controller, see main.gd.
func _input(e: InputEvent) -> void:
	if _want == "combo" and SpeedUp.is_pressed(e, goes_with):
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
	var f := FileAccess.open(GAME, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(game.call()))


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
func _show_panel() -> void:
	_tell_panel()
	_work("game")
	var c := PackedStringArray(["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "systemd-run", "--user", "--quiet", "--collect", "--pipe", "--wait", "--unit=" + UNIT, "--property=TimeoutStopSec=3", "--setenv=DISPLAY=:0"])
	for name_: String in ["HOME", "PATH", "XDG_DATA_HOME", "UCHII_SYS_DIR"]:
		if OS.has_environment(name_):
			c.append("--setenv=%s=%s" % [name_, OS.get_environment(name_)])
	c.append_array([OS.get_executable_path(), "--log-file", ProjectSettings.globalize_path("user://logs/panel.log"), "--", "--panel"])
	var io := OS.execute_with_pipe("env", c)
	var pick := ""
	var slot := -1
	if not io.is_empty():
		var pipe: FileAccess = io.stdio
		while true:
			var line := pipe.get_line()
			if pipe.get_error() != OK:
				break
			if line.begins_with("pick "):
				pick = line.trim_prefix("pick ")
			if line.begins_with("slot "):
				slot = int(line.trim_prefix("slot "))
			if line.begins_with("panel: "):
				print(line)
	_panel_open = false
	_work(_want)
	if pick in ["steam", "steam_quick"]:
		steam_menu.call_deferred(pick == "steam_quick")
	elif pick == "close_game":
		close_wanted.emit.call_deferred()
	# Also without a pick: the slot stays chosen.
	elif pick != "" or slot >= 0:
		game_wanted.emit.call_deferred(pick, slot)


func _end_panel() -> void:
	OS.create_process("env", ["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "systemctl", "--user", "stop", UNIT])


## `original` with our buttons in it. The same text when nothing is to change.
static func remapped(original: String, mode: String, swap: bool) -> String:
	var at := original.find("\nmapping:")
	if at < 0 or (mode == "away" and not swap):
		return original
	var ours := {}
	if mode == "panel":
		for b: String in PANEL_REST:
			ours[b] = "keyboard: " + NOBODY
		for b: String in PANEL_KEYS:
			ours[b] = "keyboard: " + PANEL_KEYS[b]
		if swap:
			ours["Start"] = "keyboard: KeyF13"
	else:
		var left := "Select" if swap else "Guide"
		var right := "Start" if swap else "QuickAccess"
		ours[left] = "keyboard: KeyF14" if mode == "front" else _button("Guide")
		ours[right] = {"front": "keyboard: KeyF13", "game": "dbus: " + SIGNAL, "combo": "dbus: %s\n  - keyboard: %s" % [SIGNAL, SpeedUp.KEY]}.get(mode, _button("QuickAccess"))
		if swap:
			ours["Guide"] = _button("Select")
			ours["QuickAccess"] = _button("Start")
	var out := ""
	for line in original.left(at).split("\n"):
		out += ("name: %s%s%s" % [MARK, {"front": "menus", "away": "steam"}.get(mode, mode), " swapped" if swap else ""] if line.begins_with("name: ") else line) + "\n"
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
		out += "- name: %s\n  source_event:\n    gamepad:\n      button: %s\n  target_events:\n  - %s\n" % [b, b, ours[b]]
	if mode == "panel":
		for stick: String in ["LeftStick", "RightStick"]:
			for way: String in ["up", "down", "left", "right"]:
				var key: String = PANEL_KEYS["DPad" + way.capitalize()] if stick == "LeftStick" else NOBODY
				out += "- name: %s %s\n  source_event:\n    gamepad:\n      axis:\n        name: %s\n        direction: %s\n        deadzone: 0.5\n  target_events:\n  - keyboard: %s\n" % [stick, way, stick, way, key]
		for trigger: String in ["LeftTrigger", "RightTrigger"]:
			out += "- name: %s\n  source_event:\n    gamepad:\n      trigger:\n        name: %s\n        deadzone: 0.3\n  target_events:\n  - keyboard: %s\n" % [trigger, trigger, NOBODY]
	return out


static func _button(name_: String) -> String:
	return "gamepad:\n      button: " + name_
