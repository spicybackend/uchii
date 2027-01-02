extends RefCounted
## Both sticks, and the keys that show on screen once a keyboard is used.

var t: SceneTree


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	sticks()
	sticks_over_a_game()
	keys_do_what_they_say()
	who_is_used()
	# From here on nodes have to be in the tree.
	await t.process_frame
	caps()
	pages_about_buttons()
	over()


func over() -> void:
	KeyHints.on = false
	ButtonIcons._seen = ""
	Prefs.remove("controls/swap_confirm")
	Prefs.remove("controls/icons")


func tilt(axis: JoyAxis, to: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = to
	return e


# ---- the sticks


func sticks() -> void:
	const AXES := {"left": [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y], "right": [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]}
	for which: String in AXES:
		var pad := Pad.new()
		var got := []
		var awake := [0]
		pad.moved.connect(func(way: Vector2i) -> void: got.append(way))
		pad.used.connect(func() -> void: awake[0] += 1)
		var x: JoyAxis = AXES[which][0]
		var y: JoyAxis = AXES[which][1]
		for one: Array in [[x, -1.0, Vector2i.LEFT], [x, 1.0, Vector2i.RIGHT], [y, -1.0, Vector2i.UP], [y, 1.0, Vector2i.DOWN]]:
			pad._input(tilt(one[0], one[1]))
			pad._input(tilt(one[0], one[1] * 0.9))
			t.eq(got, [one[2]], "the %s stick goes %s, once" % [which, one[2]])
			pad._process(1.0)
			t.eq(got.size(), 1, "a long frame before it does not make it two")
			pad._process(Pad.FIRST * 0.9 - Pad.FRAME)
			t.eq(got.size(), 1, "and waits before it repeats")
			pad._process(Pad.FIRST * 0.2)
			pad._process(Pad.AGAIN * 1.1)
			t.eq(got, [one[2], one[2], one[2]], "then goes on")
			pad._input(tilt(one[0], Pad.OFF + 0.05 if one[1] > 0 else -Pad.OFF - 0.05))
			t.eq(pad._held.size(), 1, "half let go is still held")
			pad._input(tilt(one[0], 0.0))
			pad._process(1.0)
			t.eq(got.size(), 3, "until it is let go")
			got.clear()
		pad._input(tilt(x, 0.6))
		pad._input(tilt(y, 0.9))
		t.eq(got, [Vector2i.RIGHT, Vector2i.DOWN], "one way at a time, the one it leans to more")
		pad.release()
		t.eq([pad._held, pad._sticks.values()], [{}, [Vector2.ZERO, Vector2.ZERO]], "forgotten when another window comes")
		awake[0] = 0
		got.clear()
		for i in 20:
			pad._input(tilt(x, 0.3 if i % 2 else -0.2))
			pad._input(tilt(y, 0.1 * (i % 4)))
		t.eq([got, awake[0], pad._device], [[], 0, 0], "a %s stick that is not quite still does nothing" % which)
		pad.free()
	# Two at once.
	var both := Pad.new()
	var ways := []
	both.moved.connect(func(way: Vector2i) -> void: ways.append(way))
	both._input(tilt(JOY_AXIS_LEFT_X, 1.0))
	for i in 6:
		both._input(tilt(JOY_AXIS_RIGHT_Y, 0.2 if i % 2 else -0.3))
	both._process(0.0)
	both._process(Pad.FIRST * 1.1)
	t.eq(ways, [Vector2i.RIGHT, Vector2i.RIGHT], "one at rest does not stop the other")
	both._input(tilt(JOY_AXIS_RIGHT_Y, 1.0))
	both._process(0.0)
	both._process(Pad.FIRST * 1.1)
	t.eq(ways.slice(2), [Vector2i.DOWN, Vector2i.DOWN], "the last one pushed wins")
	both._input(tilt(JOY_AXIS_RIGHT_Y, 0.0))
	both._process(0.0)
	both._process(Pad.FIRST * 1.1)
	t.eq(ways.slice(4), [Vector2i.RIGHT], "let go, the other one goes on")
	var cross := InputEventJoypadButton.new()
	cross.button_index = JOY_BUTTON_DPAD_UP
	cross.pressed = true
	both._input(cross)
	both._input(tilt(JOY_AXIS_LEFT_X, 0.0))
	both._input(tilt(JOY_AXIS_RIGHT_X, 0.2))
	both._process(0.0)
	both._process(Pad.FIRST * 1.1)
	t.eq(ways.slice(5), [Vector2i.UP, Vector2i.UP], "and the D-pad is not stopped by either")
	both.free()


## In the quick settings over a game both send arrow keys. In the game itself
## the map does not touch them.
func sticks_over_a_game() -> void:
	var was := FileAccess.get_file_as_string("res://tests/legion_go_map.yaml")
	for swap: bool in [false, true]:
		var panel := ButtonMap.remapped(was, "panel", "menu" if swap else "right")
		var there := ButtonMap.panel_command(swap, false)
		var desk := ButtonMap.panel_command(swap, true)
		t.eq([there.has("systemd-run"), there.has(PanelWindow.OVER_GAME), there.has(PanelWindow.PADS)], [true, true, swap], "in Game Mode the panel is told that it goes over the game")
		t.eq([desk.has("systemd-run"), desk.has(PanelWindow.OVER_GAME), desk.has(PanelWindow.PADS)], [false, false, true], "and on a desktop it is a window like others")
		t.eq([there.has("--setenv=DRI_PRIME=0"), there.has("--setenv=SDL_JOYSTICK_HIDAPI=0"), desk.has("DRI_PRIME=0"), desk.has("SDL_JOYSTICK_HIDAPI=0")], [true, not swap, true, false], "it starts quicker, but looks for controllers where it hears them")
		for stick: String in ["LeftStick", "RightStick"]:
			for one: Array in [["up", "KeyUp"], ["down", "KeyDown"], ["left", "KeyLeft"], ["right", "KeyRight"]]:
				t.eq(sent_by(panel, stick, one[0]), [one[1]], "%s %s with the panel open" % [stick, one[0]])
		for mode: String in ["game", "combo", "front", "away"]:
			var map := ButtonMap.remapped(was, mode, "menu" if swap else "right")
			t.eq([map.count("name: RightStick"), map.count("name: LeftStick")], [was.count("name: RightStick"), was.count("name: LeftStick")], "the sticks are the game's own: " + mode)


func sent_by(map: String, stick: String, way: String) -> Array:
	var out := []
	for block in map.split("\n- name:"):
		if block.contains("name: %s\n        direction: %s\n" % [stick, way]):
			out.append(block.get_slice("keyboard: ", 1).strip_edges())
	return out


# ---- the keyboard


func key(code: Key, down := true, letter := 0) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.unicode = letter
	e.pressed = down
	return e


func button(which: JoyButton, down := true) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = which
	e.pressed = down
	return e


## Every hint names the key that does it, also with A and B traded: that is
## about the controller.
func keys_do_what_they_say() -> void:
	var says := {"accept": "Enter", "back": "Esc", "menu": "Tab", "quick": "F1", "options": "F2", "search": "F3", "page_left": "PgUp", "page_right": "PgDn", "bigger": "+", "smaller": "-"}
	t.eq(says.keys().all(func(action: String) -> bool: return Pad.PLACES.has(action)) and says.size() == Pad.PLACES.size(), true, "every action has a key")
	for swapped: bool in [false, true]:
		for icons: String in ["auto", "playstation"]:
			Prefs.write("controls/swap_confirm", swapped)
			Prefs.write("controls/icons", icons)
			KeyHints.on = true
			for action: String in says:
				t.eq(Pad.glyph(action), "key:" + says[action], "the key for " + action)
				var pad := Pad.new()
				var got := []
				pad.pressed.connect(func(a: String) -> void: got.append(a))
				pad._input(key(KeyHints.key_of(action)))
				t.eq(got, [action], "and it does that, swapped: %s" % swapped)
				pad.free()
			t.eq([Pad.word("options"), Pad.word("page_left"), Pad.button_word("options")], ["F2", "Page Up", "Square" if icons == "playstation" else "X"], "in a sentence")
	Prefs.write("controls/icons", "xbox")
	t.eq(Pad.button_word("accept"), "B", "which button confirms is about the controller")
	over()


## A handheld must never show keys because of its own buttons.
func who_is_used() -> void:
	var pad := Pad.new()
	var said := []
	pad.icons_changed.connect(func() -> void: said.append(KeyHints.on))
	for code: Key in [KEY_F13, KEY_F14, KEY_F15, KEY_F16, KEY_F24, KEY_PAUSE, KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_VOLUMEMUTE, KEY_STANDBY, KEY_MENU, KEY_MEDIAPLAY, KEY_LAUNCH0, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK, KEY_F5, KEY_INSERT, KEY_UNKNOWN]:
		pad._input(key(code))
		pad._input(key(code, false))
		t.eq(KeyHints.on, false, "%s is no keyboard" % OS.get_keycode_string(code))
		pad._keys_from = 0
	pad._input(key(KEY_1, true, 49))
	t.eq(KeyHints.on, false, "a number does nothing on the home screen")
	for with: String in ["ctrl_pressed", "alt_pressed", "meta_pressed"]:
		var e := key(KEY_TAB)
		e.set(with, true)
		pad._input(e)
		t.eq(KeyHints.on, false, "a shortcut of the system says nothing: " + with)
	pad.release()
	for e: InputEventKey in [key(KEY_LEFT), key(KEY_ENTER), key(KEY_F2), key(KEY_G, true, 103), key(KEY_KP_ADD)]:
		pad._input(e)
		t.eq(KeyHints.on, true, "%s is one" % OS.get_keycode_string(e.keycode))
		for other: InputEvent in [InputEventMouseMotion.new(), InputEventMouseButton.new(), InputEventScreenTouch.new(), tilt(JOY_AXIS_RIGHT_X, 0.3), tilt(JOY_AXIS_LEFT_Y, -0.2), button(JOY_BUTTON_A, false), key(KEY_VOLUMEUP)]:
			pad._input(other)
			t.eq(KeyHints.on, true, "%s changes nothing" % other.get_class())
		pad._input([button(JOY_BUTTON_A), tilt(JOY_AXIS_RIGHT_X, 0.9), tilt(JOY_AXIS_LEFT_X, -0.9), key(KEY_F14), button(JOY_BUTTON_DPAD_UP)][said.size() / 2])
		t.eq(KeyHints.on, false, "the controller brings the buttons back at once")
		pad._keys_from = 0
	t.eq(said, [true, false, true, false, true, false, true, false, true, false], "said once for each change")
	pad.release()
	pad._input(button(JOY_BUTTON_A))
	pad._input(key(KEY_ENTER))
	t.eq(KeyHints.on, false, "a key at the same moment comes from Steam, for that button")
	pad._keys_from = 0
	pad.writing = true
	pad._input(key(KEY_1, true, 49))
	t.eq(KeyHints.on, true, "a number in the search")
	pad._use_keys(false)
	pad.keys_only = true
	for code: Key in [KEY_UP, KEY_DOWN, KEY_F15, KEY_F16, KEY_ENTER]:
		pad._input(key(code))
	t.eq(KeyHints.on, false, "over a game the controller sends keys")
	pad.keys_only = false
	pad._input(key(KEY_UP))
	t.eq(KeyHints.on, false, "and for a moment after")
	pad._keys_from = 0
	pad.keys_only = false
	pad._input(key(KEY_UP))
	t.eq(KeyHints.on, true, "but not after any other window")
	pad.free()
	over()


## A key is drawn in the colours it gets, and a hint follows by itself.
func caps() -> void:
	Prefs.write("controls/icons_colour", true)
	var hint := HintButton.new("bigger", Color.RED, Color.BLUE)
	t.root.add_child(hint)
	KeyHints.on = true
	t.call_group(HintButton.GROUP, "show_button")
	t.eq([hint.get_child_count(), hint.get_child(0).get_child(0) is TextureRect], [1, true], "plus is a sign")
	t.eq((hint.get_child(0).get_theme_stylebox("panel") as StyleBoxFlat).bg_color, Color.RED, "the colours of a controller are not for keys")
	hint.free()
	var font := Look.font(900)
	for action: String in Pad.PLACES:
		var cap := Look.glyph(Pad.glyph(action))
		t.eq([cap.get_combined_minimum_size().y, cap.get_combined_minimum_size().x <= 62], [KeyHints.TALL, true], "as tall as a button, and short: " + action)
		t.eq(Array(KeyHints.short(action).split("")).all(func(c: String) -> bool: return font.has_char(c.unicode_at(0))), true, "can be drawn: " + action)
		cap.free()
	Prefs.remove("controls/icons_colour")
	over()


## What is about the controller keeps its buttons, and Enter in a search is for
## the results.
func pages_about_buttons() -> void:
	KeyHints.on = true
	Prefs.write("controls/icons", "xbox")
	var m := UchiiMenu.new("x", func() -> Array: return [["a", "circle", "Xbox", "", {"buttons": "xbox"}], ["b", "circle", "Move", "Or hold " + Pad.word("options")]])
	t.root.add_child(m)
	var labels := func() -> Array: return m.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	t.eq([labels.call().has("LB"), labels.call().has("Or hold F2")], [true, true], "samples of buttons stay, a hint is a key")
	var row: Control = m._rows[1]
	m._at = 1
	KeyHints.on = false
	t.call_group(HintButton.GROUP, "show_button")
	t.eq([labels.call().has("Or hold X"), m._rows[1] == row, m._at], [true, true, 1], "only the words change")
	m.free()
	var c := {"with": "view", "fast": {"how": "hold", "with": "view", "button": "rt"}, "save": "x", "load": ""}
	KeyHints.on = true
	t.eq(Shortcuts.reminder(c, ExtraButtons.in_games(UchiiButton.OFF, {}), false), "Hold View: RT fast forward, X save.", "so do the shortcuts in emulated games")
	var no_games: Array[Game] = []
	var art := Art.new()
	var s := SearchLayer.new(no_games, art)
	t.eq(s.hints().any(func(h: Array) -> bool: return h[1] == "Type"), false, "Enter types nothing in the search")
	KeyHints.on = false
	t.eq(s.hints()[-1], ["accept", "Type"], "A does")
	s.free()
	art.free()
	var grid := SteamGrid.new()
	var a := ArtSearch.new(grid, "moss", false)
	var chosen := []
	a.chosen.connect(func(id: int, _name: String) -> void: chosen.append(id))
	a._found = [[7, "Moss", ""], [8, "Moss 2", ""]]
	a._show()
	KeyHints.on = true
	t.eq(a.hints()[-1], ["menu", "First result"], "the key for the results")
	a.press("menu")
	a.move(Vector2i.DOWN)
	t.eq([a._at, a.hints()[-1]], [1, ["accept", "Show its artwork"]], "on the second one")
	a.typed("\n")
	t.eq(chosen, [8], "Enter chooses it")
	a.free()
	grid.free()
	over()
