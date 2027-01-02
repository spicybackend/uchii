class_name WindowsButtons
extends Node
## On Windows: our quick settings over a game, and the extra buttons of
## handhelds. The program beside Uchii hears our shortcut and those buttons in
## the background, see helper/windows.c, and says each press in a line. The
## panel is a second Uchii, as on Linux, see PanelWindow.
##
## Windows gives a copy of each press to all that listen. So the maker's own
## software may open too, and the game still sees the controller.

## How a line with a title begins. It comes right before the press.
const TITLE := "title "

## A button while Uchii shows: "menu" or "quick".
signal pressed(action: String)

var mode := ""
var _map: ButtonMap
var _thread: Thread
var _listener := 0
## See ButtonMap.
var _leaves := false
var _panel := 0
var _opening := false
var _closed_at := -PanelHold.REST
## Of the window in front, as the next press finds it.
var _title := ""


func _init(map: ButtonMap) -> void:
	_map = map


func _ready() -> void:
	_thread = Thread.new()
	_thread.start(_listen)


func _exit_tree() -> void:
	if _panel > 0:
		OS.kill(_panel)
	_leaves = true
	if _listener > 0:
		OS.kill(_listener)
	if _thread:
		_thread.wait_to_finish()


func _listen() -> void:
	var io := OS.execute_with_pipe(WindowsHelper.path(), ["listen", str(OS.get_process_id())])
	if io.is_empty():
		return
	_listener = io.pid
	if _leaves:
		OS.kill(io.pid)
	var pipe: FileAccess = io.stdio
	while true:
		var line := pipe.get_line().strip_edges()
		if pipe.get_error() != OK:
			break
		if is_title(line):
			_title = line.substr(TITLE.length())
			continue
		var held := hold(line)
		if not held.is_empty():
			_on_held(held)
			continue
		var said := read(line)
		if said.is_empty():
			if line != "":
				print("windows buttons: " + line)
			continue
		var does := meaning(said[0], mode)
		if does == "panel":
			_over(said[1])
		elif does != "":
			pressed.emit.call_deferred(does)


## A controller's buttons were held: `[PanelHold.BOTH or GUIDE, whether it is the
## handheld's own, the window in front, maker and product]`, or nothing.
static func hold(line: String) -> Array:
	var p := line.split(" ")
	return [p[1], p[2] == "own", p[3], p[4]] if p.size() == 5 and p[0] == "held" and p[1] in [PanelHold.BOTH, PanelHold.GUIDE] and p[3].is_valid_int() else []


## As ButtonMap does it on Linux. Nobody gives the handheld's own controls other
## work here, so they count as one more controller.
func _on_held(said: Array) -> void:
	if mode not in ButtonMap.IN_GAME or not UchiiButton.opens(said[0], false, said[3]):
		return
	if _panel > 0:
		if said[0] == PanelHold.GUIDE:
			_show_or_hide()
	elif ButtonMap.may_open(said[0], Time.get_ticks_msec() - _closed_at):
		_over(said[2])


## It is never written down: it can be the name of a game or of a file.
static func is_title(line: String) -> bool:
	return (line + " ").begins_with(TITLE)


func _over(window: String) -> void:
	# While the panel is there this is about what it named when it opened.
	if _panel <= 0 and not _opening:
		GameCloser.window = window
		GameCloser.title = _title
	_show_or_hide()


## `[which button, the window in front]`, or nothing.
static func read(line: String) -> Array:
	var p := line.split(" ")
	return [p[0], p[1]] if p.size() == 2 and p[0] in ["left", "right", "shortcut"] and p[1].is_valid_int() else []


## What a button does now. The left one is left to the maker during a game.
static func meaning(which: String, now: String) -> String:
	if now == "front":
		return {"left": "menu", "right": "quick", "shortcut": "quick"}.get(which, "")
	return "panel" if now in ButtonMap.IN_GAME and which != "left" else ""


## The same button closes it again.
func _show_or_hide() -> void:
	if _panel > 0:
		OS.kill(_panel)
	elif not _opening:
		_opening = true
		WorkerThreadPool.add_task(_show)


func _show() -> void:
	_map._tell_panel()
	var io := OS.execute_with_pipe(OS.get_executable_path(), ["--log-file", ProjectSettings.globalize_path("user://logs/panel.log"), "--", "--panel"])
	var pick := ""
	var slot := -1
	if not io.is_empty():
		_panel = io.pid
		var pipe: FileAccess = io.stdio
		while true:
			var line := pipe.get_line().strip_edges()
			if pipe.get_error() != OK:
				break
			if line.begins_with("pick "):
				pick = line.trim_prefix("pick ")
			if line.begins_with("slot "):
				slot = int(line.trim_prefix("slot "))
			_map.hear(line)
			if line.begins_with("panel: "):
				print(line)
	if pick == "close_game":
		GameCloser.confirm()
	_panel = 0
	_opening = false
	_closed_at = Time.get_ticks_msec()
	_map.panel_shown.emit.call_deferred(false)
	if pick == "close_game":
		_map.close_wanted.emit.call_deferred()
	elif pick != "" or slot >= 0:
		_map.game_wanted.emit.call_deferred(pick, slot)
