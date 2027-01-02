class_name PanelWindow
extends Control
## The quick settings over a running game, in Game Mode. ButtonMap starts this
## as a second Uchii when the button is pressed, and it ends when the panel
## closes.
##
## gamescope shows a window with STEAM_OVERLAY above the game and sends the
## keyboard and touch to the one with STEAM_INPUT_FOCUS. The controller comes
## as keys, see ButtonMap.
##
## A Uchii takes most of a second to start on a handheld. So where ButtonMap can,
## it starts this one early: it draws everything once where nobody sees it, and
## sleeps until it is called.

## During a game Steam's window is an overlay too, see-through until it shows
## something like the volume. Of two, gamescope takes the more opaque one, so
## Steam's gives way by a shade nobody can see while the panel is open.
const NEARLY_OPAQUE := "4294967294"
## Said at the start when a controller that InputPlumber does not turn into
## keys opened the panel, so that we listen to it as it is.
const PADS := "--pads"
## Said in Game Mode, where the window becomes a layer over the game. Without
## that gamescope never shows it, while it has the controls.
const OVER_GAME := "--over-game"
## Said with the process of Uchii behind it when it should wait for CALL.
const WAITS := "--wait="
## The line that Uchii writes to it then.
const CALL := "open"
## How often it looks for that call, in microseconds. Nothing else goes on.
const DOZE := 30000
## Buttons that open the panel when they are held.
const OPENERS: Array[JoyButton] = [JOY_BUTTON_BACK, JOY_BUTTON_START, JOY_BUTTON_GUIDE]
## What was held before we came is told within this time, in seconds.
const QUIET := 0.15

## It was called, or Uchii is gone.
signal _called(how: String)

var _others: PackedStringArray = []
## The worker that looks for `_others`, or -1.
var _looks := -1
var _system := SystemControl.new()
var _pad := Pad.new()
var _panel: QuickPanel
## The page about the picture, while it is open.
var _page: DisplayPage
var _about := {}
var _closing := false
## When it was called, in milliseconds since it started.
var _from := 0
## For each controller how long none of OPENERS was down, until it is QUIET.
## Then the press that opened the panel is over.
var _quiet := {}


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)


func _ready() -> void:
	get_window().transparent = true
	get_window().transparent_bg = true
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	Themes.apply(Themes.wants_dark())
	# On Windows the controller still comes to us as it is.
	_pad.keys_only = OS.get_name() != "Windows" and PADS not in OS.get_cmdline_user_args()
	_pad.may_hear = _may_hear
	# A game can keep the focus to itself. We are only there while it is open.
	Input.ignore_joypad_on_unfocused_application = false
	add_child(_system)
	add_child(Pointer.new())
	_make_panel()
	var uchii := waits_for(OS.get_cmdline_user_args())
	if uchii > 0:
		await _wait(uchii)
		# Another game, another theme or another charge than when it was made.
		Themes.apply(Themes.wants_dark())
		_panel.free()
		_make_panel()
	_pad.moved.connect(func(way: Vector2i) -> void: _top().move(way))
	_pad.pressed.connect(_press)
	add_child(_pad)
	_panel.closed.connect(_close.bind(""))
	_panel.picked.connect(func(id: String) -> void:
		if id == "display":
			_open_page()
		else:
			_close(id))
	# Shown once it is drawn, never half made. It starts beyond the edge.
	_panel.modulate.a = 0.0
	await RenderingServer.frame_post_draw
	print("panel: drawn after %d ms" % (Time.get_ticks_msec() - _from))
	_show_over_game()
	_panel.modulate.a = 1.0
	_panel.slide_in()


func _make_panel() -> void:
	var under := ButtonMap.read_game()
	_about = under.about
	_panel = QuickPanel.new(_system, SystemStatus.power(), under.steam, true, null, under.about)
	add_child(_panel)


## The process of the Uchii to wait for, or 0.
static func waits_for(arguments: PackedStringArray) -> int:
	for a in arguments:
		if a.begins_with(WAITS):
			return int(a.trim_prefix(WAITS))
	return 0


## Draws all of it once, so that letters and pictures are ready, then only
## listens. The window is there, and gamescope shows it to nobody yet.
func _wait(uchii: int) -> void:
	for i in 2:
		_panel.queue_redraw()
		await RenderingServer.frame_post_draw
	_panel.visible = false
	var usual := OS.low_processor_usage_mode_sleep_usec
	OS.low_processor_usage_mode_sleep_usec = DOZE
	var ears := Thread.new()
	ears.start(func() -> void:
		_called.emit.call_deferred(OS.read_string_from_stdin(64).strip_edges()))
	# Should Uchii die, a game it started can still hold our pipe open.
	var look := Timer.new()
	look.timeout.connect(func() -> void:
		if not DirAccess.dir_exists_absolute("/proc/%d" % uchii):
			OS.kill(OS.get_process_id()))
	add_child(look)
	look.start(5.0)
	print("panel: ready after %d ms" % Time.get_ticks_msec())
	var how: String = await _called
	_from = Time.get_ticks_msec()
	ears.wait_to_finish()
	if how != CALL:
		OS.kill(OS.get_process_id())
	look.free()
	OS.low_processor_usage_mode_sleep_usec = usual


func _process(delta: float) -> void:
	for d in Input.get_connected_joypads():
		note(_quiet, d, OPENERS.any(func(b: JoyButton) -> bool: return Input.is_joy_button_pressed(d, b)), delta)


## Mostly the buttons are up again before the panel is there, and no event says
## so: the next press counts then. A slow picture is not a long time.
static func note(quiet: Dictionary, device: int, is_held: bool, delta: float) -> void:
	var now: float = quiet.get(device, 0.0)
	if now < QUIET:
		quiet[device] = 0.0 if is_held else now + minf(delta, 0.05)


## A key let go while something else has the keyboard is never reported.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pad.release()


## What is held when the panel opens is the press that opened it: it must not
## close it again. And Steam's copy of a controller would press all twice.
func _may_hear(e: InputEvent) -> bool:
	var about := Input.get_joy_info(e.device)
	if int(about.get("vendor_id", 0)) == PadWatch.STEAM and int(about.get("product_id", 0)) == PadWatch.STEAM_MADE:
		return false
	return _quiet.get(e.device, 0.0) >= QUIET


func _top() -> Layer:
	return _page if _page else _panel


## The button that opened all this closes all of it.
func _press(action: String) -> void:
	if _page and action == "quick":
		_close("")
	else:
		_top().press(action)


func _open_page() -> void:
	if _page:
		return
	_page = DisplayPage.new(_panel.display, _about)
	_page.changed.connect(_tell.bind(false))
	_page.picked.connect(_close)
	_page.closed.connect(_close_page)
	_panel.visible = false
	add_child(_page)
	_tell(true)


func _close_page() -> void:
	_page.queue_free()
	remove_child(_page)
	_page = null
	print(ButtonMap.DISPLAY + JSON.stringify({GamePause.LEFT: true}))
	_panel.come_back()


## Uchii reads this while the panel is open, see ButtonMap.hear.
func _tell(is_only_open: bool) -> void:
	var c := _panel.display
	print(ButtonMap.DISPLAY + JSON.stringify({} if is_only_open else {"own": c.own, "every": c.every}))


func _show_over_game() -> void:
	if OVER_GAME not in OS.get_cmdline_user_args():
		get_window().always_on_top = true
		get_window().grab_focus()
		print("panel: shown after %d ms, in front: %s" % [Time.get_ticks_msec(), get_window().has_focus()])
		return
	var id := str(DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE))
	for atom: String in ["STEAM_INPUT_FOCUS", "STEAM_OVERLAY"]:
		_run("xprop", ["-id", id, "-f", atom, "32c", "-set", atom, "1"])
	# The player does not wait for the rest.
	_looks = WorkerThreadPool.add_task(_push_back.bind(id))
	print("panel: shown after %d ms" % (Time.get_ticks_msec() - _from))


## Makes the other overlays give way, see NEARLY_OPAQUE. This is a worker.
func _push_back(id: String) -> void:
	for line in _run("xwininfo", ["-root", "-children"]).split("\n"):
		var other := line.strip_edges().get_slice(" ", 0)
		if other.begins_with("0x") and other.hex_to_int() != int(id) and _run("xprop", ["-id", other, "STEAM_OVERLAY"]).contains("="):
			_others.append(other)
			_run("xprop", ["-id", other, "-f", "_NET_WM_WINDOW_OPACITY", "32c", "-set", "_NET_WM_WINDOW_OPACITY", NEARLY_OPAQUE])


func _run(program: String, arguments: PackedStringArray) -> String:
	var out := []
	if OS.execute(program, arguments, out, true) != 0:
		print("panel: %s: %s" % [program, "".join(out).left(200)])
		return ""
	return out[0]


func _close(pick: String) -> void:
	if _closing:
		return
	_closing = true
	_panel.visible = false
	if _page:
		_page.visible = false
	if _panel.slot >= 0:
		print("slot %d" % _panel.slot)
	if pick == "sleep":
		_system.sleep()
	elif pick != "":
		# ButtonMap reads this and opens it once the panel is gone.
		print("pick " + pick)
	while _system.is_busy():
		await get_tree().process_frame
	if _looks >= 0:
		WorkerThreadPool.wait_for_task_completion(_looks)
	for other in _others:
		_run("xprop", ["-id", other, "-remove", "_NET_WM_WINDOW_OPACITY"])
	get_tree().quit()
