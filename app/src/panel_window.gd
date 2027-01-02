class_name PanelWindow
extends Control
## The quick settings over a running game, in Game Mode. ButtonMap starts this
## as a second Uchii when the button is pressed, and it ends when the panel
## closes, so it costs nothing during a game.
##
## gamescope shows a window with STEAM_OVERLAY above the game and sends the
## keyboard and touch to the one with STEAM_INPUT_FOCUS. The controller comes
## as keys, see ButtonMap.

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
## Buttons that open the panel when they are held.
const OPENERS: Array[JoyButton] = [JOY_BUTTON_BACK, JOY_BUTTON_START, JOY_BUTTON_GUIDE]
## What was held before we came is told within this time, in seconds.
const QUIET := 0.15

var _others: PackedStringArray = []
var _system := SystemControl.new()
var _pad := Pad.new()
var _panel: QuickPanel
## The page about the picture, while it is open.
var _page: DisplayPage
var _about := {}
var _foot := HBoxContainer.new()
var _closing := false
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
	add_child(_pad)
	add_child(_system)
	add_child(Pointer.new())
	var under := ButtonMap.read_game()
	_panel = QuickPanel.new(_system, SystemStatus.power(), under.steam, true, null, under.about)
	add_child(_panel)
	_about = under.about
	add_child(_foot)
	_show_hints()
	_pad.moved.connect(func(way: Vector2i) -> void: _top().move(way))
	_pad.pressed.connect(_press)
	_panel.closed.connect(_close.bind(""))
	_panel.picked.connect(func(id: String) -> void:
		if id == "display":
			_open_page()
		else:
			_close(id))
	# Shown once it is drawn, never half made.
	await RenderingServer.frame_post_draw
	print("panel: drawn after %d ms" % Time.get_ticks_msec())
	_show_over_game()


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
	# The hints stay in front.
	move_child(_foot, -1)
	_show_hints()
	_tell(true)


func _close_page() -> void:
	_page.queue_free()
	remove_child(_page)
	_page = null
	print(ButtonMap.DISPLAY + JSON.stringify({GamePause.LEFT: true}))
	_panel.come_back()
	_show_hints()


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
	for line in _run("xwininfo", ["-root", "-children"]).split("\n"):
		var other := line.strip_edges().get_slice(" ", 0)
		if other.begins_with("0x") and other.hex_to_int() != int(id) and _run("xprop", ["-id", other, "STEAM_OVERLAY"]).contains("="):
			_others.append(other)
			_run("xprop", ["-id", other, "-f", "_NET_WM_WINDOW_OPACITY", "32c", "-set", "_NET_WM_WINDOW_OPACITY", NEARLY_OPAQUE])
	for atom: String in ["STEAM_INPUT_FOCUS", "STEAM_OVERLAY"]:
		_run("xprop", ["-id", id, "-f", atom, "32c", "-set", atom, "1"])
	print("panel: shown after %d ms" % Time.get_ticks_msec())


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
	for other in _others:
		_run("xprop", ["-id", other, "-remove", "_NET_WM_WINDOW_OPACITY"])
	get_tree().quit()


func _show_hints() -> void:
	for n in _foot.get_children():
		_foot.remove_child(n)
		n.queue_free()
	_foot.add_theme_constant_override("separation", 8)
	_foot.alignment = BoxContainer.ALIGNMENT_END
	_foot.set_anchors_preset(PRESET_BOTTOM_WIDE)
	_foot.offset_top = -72
	_foot.offset_bottom = -12
	_foot.offset_right = -36
	_foot.mouse_filter = MOUSE_FILTER_IGNORE
	for h: Array in _top().hints():
		_foot.add_child(Look.glyph(Pad.glyph(h[0]), Color.WHITE, Color("#120E14")))
		_foot.add_child(Look.label(h[1] + "   ", 17, 800, Color.WHITE))
