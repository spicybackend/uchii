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

var _others: PackedStringArray = []
var _system := SystemControl.new()
var _pad := Pad.new()
var _panel: QuickPanel
var _closing := false


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)


func _ready() -> void:
	get_window().transparent = true
	get_window().transparent_bg = true
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	Themes.apply(Themes.wants_dark())
	# On Windows the controller still comes to us as it is.
	_pad.keys_only = OS.get_name() != "Windows"
	add_child(_pad)
	add_child(_system)
	add_child(Pointer.new())
	var under := ButtonMap.read_game()
	_panel = QuickPanel.new(_system, SystemStatus.battery(), under.steam, true, null, under.about)
	add_child(_panel)
	add_child(_hints())
	_pad.moved.connect(func(way: Vector2i) -> void: _panel.move(way))
	_pad.pressed.connect(func(action: String) -> void: _panel.press(action))
	_panel.closed.connect(_close.bind(""))
	_panel.picked.connect(_close)
	# Shown once it is drawn, never half made.
	await RenderingServer.frame_post_draw
	_show_over_game()


## A key let go while something else has the keyboard is never reported.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pad.release()


func _show_over_game() -> void:
	if OS.get_name() == "Windows":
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


func _hints() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.set_anchors_preset(PRESET_BOTTOM_WIDE)
	row.offset_top = -72
	row.offset_bottom = -12
	row.offset_right = -36
	row.mouse_filter = MOUSE_FILTER_IGNORE
	for h: Array in _panel.hints():
		row.add_child(Look.glyph(Pad.glyph(h[0]), Color.WHITE, Color("#120E14")))
		row.add_child(Look.label(h[1] + "   ", 17, 800, Color.WHITE))
	return row
