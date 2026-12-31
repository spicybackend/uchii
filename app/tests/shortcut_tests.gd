extends RefCounted
## Setting the buttons to fast forward by pressing them.

var t: SceneTree
var chosen := []
var ended := 0


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	what_counts()
	await pressing()
	tables()


func pad(index: JoyButton, down := true) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = index
	e.pressed = down
	return e


func key(code: Key, down := true) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	return e


func trigger(axis: JoyAxis, to := 1.0) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = to
	return e


## The same button of the handheld in Uchii's map and in the one for a game.
func what_counts() -> void:
	var map := "name: Default\nmapping:\n"
	for b: String in ["Select", "Start", "Guide", "QuickAccess"]:
		map += "- name: %s\n  source_event:\n    gamepad:\n      button: %s\n  target_events:\n  - gamepad:\n      button: %s\n" % [b, b, b]
	var events := {"KeyF13": key(KEY_F13), "KeyF14": key(KEY_F14), "button: Select": pad(JOY_BUTTON_BACK), "button: Start": pad(JOY_BUTTON_START)}
	var in_game := {"button: Select": "view", "button: Start": "menu", "button: Guide": "steam", SpeedUp.KEY: "right"}
	for swap: bool in [false, true]:
		var front := ButtonMap.remapped(map, "front", swap)
		var game := ButtonMap.remapped(map, "combo", swap)
		for b: String in ["Select", "Start", "Guide", "QuickAccess"]:
			var here: String = events.keys().filter(func(k: String) -> bool: return target(front, b).contains(k))[0]
			var there: String = in_game.keys().filter(func(k: String) -> bool: return target(game, b).contains(k))[0]
			t.eq(SpeedUp.held_by(events[here]), in_game[there], "%s is the same button in a game, swapped: %s" % [b, swap])


func target(map: String, button: String) -> String:
	var out := ""
	for block in map.split("\n- name: "):
		if block.get_slice("target_events:", 0).contains("button: " + button + "\n"):
			out += block.get_slice("target_events:", 1)
	return out


func layer(right := true, what := "fast") -> ShortcutLayer:
	chosen = []
	ended = 0
	var l := ShortcutLayer.new(SpeedUp.names(["Left Legion button", "Right Legion button"], true), right, Shortcuts.chosen(right), what)
	l.chose.connect(func(with: String, button: String) -> void: chosen = [with, button])
	l.closed.connect(func() -> void: ended += 1)
	t.root.add_child(l)
	return l


func pressing() -> void:
	# Nothing is in the tree before the first frame.
	await t.process_frame
	var l := layer()
	t.eq(l._words.text, "It is Menu + RT now.\nHold Left Legion, Right Legion or Menu.", "what can be held, by its name")
	l._input(pad(JOY_BUTTON_X))
	t.eq([chosen, l._words.text.begins_with("First hold")], [[], true], "one button is not enough")
	l._input(key(KEY_F14))
	t.eq([l._with, l._words.text.contains("Steam's menu")], ["", true], "not the one that is Steam's in games")
	l._input(key(KEY_F13))
	l._input(trigger(JOY_AXIS_TRIGGER_LEFT))
	t.eq([l._with, chosen, l._words.text.begins_with("That one cannot")], ["right", [], true], "nor one the emulators have for something else")
	l._input(key(KEY_F13, false))
	l._input(trigger(JOY_AXIS_TRIGGER_RIGHT))
	t.eq([l._with, chosen], ["", []], "the first has to stay down")
	l._input(pad(JOY_BUTTON_BACK))
	l._input(pad(JOY_BUTTON_B))
	t.eq([chosen, ended], [["view", "b"], 0], "B together with another is chosen, and does not go back")
	await t.create_timer(ShortcutLayer.SEEN + 0.2).timeout
	t.eq(ended, 0, "it waits until the button is let go")
	l._input(pad(JOY_BUTTON_BACK, false))
	await t.process_frame
	await t.process_frame
	t.eq(ended, 1, "and closes then")
	l.queue_free()
	for one: Array in [[false, JOY_BUTTON_B], [true, JOY_BUTTON_A]]:
		Prefs.write("controls/swap_confirm", one[0])
		l = layer()
		l._input(pad(one[1]))
		t.eq([ended, chosen], [1, []], "back by itself cancels, swapped: %s" % one[0])
		l.queue_free()
	Prefs.write("controls/swap_confirm", false)
	l = layer(false)
	l._input(key(KEY_F13))
	t.eq([l._with, l._words.text.contains("quick access"), l._choices()], ["", true, "Left Legion or Right Legion"], "without our quick settings in games that button is Steam's")
	l._input(key(KEY_ESCAPE))
	t.eq(ended, 1, "the keyboard can go back")
	l.queue_free()
	Prefs.write("controls/fast_with", "right")
	l = layer(true, "save")
	t.eq(l._words.text.begins_with("It is Menu + X now."), true, "the page of another shortcut says its own")
	l._input(key(KEY_F13))
	l._input(pad(JOY_BUTTON_Y))
	t.eq([chosen, l._done, l._words.text], [[], false, "Y is for loading already.\nPress another one."], "one button cannot do two things")
	l._input(trigger(JOY_AXIS_TRIGGER_RIGHT))
	t.eq([chosen, l._words.text.begins_with("RT is for fast forward already.")], [[], true], "not that of fast forward either")
	l._input(pad(JOY_BUTTON_X))
	t.eq([chosen, l._words.text.contains("All shortcuts")], [["right", "x"], false], "its own is fine")
	l.queue_free()
	l = layer(true, "save")
	l._input(pad(JOY_BUTTON_BACK))
	l._input(pad(JOY_BUTTON_A))
	t.eq([chosen, l._words.text.ends_with("All shortcuts use Left Legion now.")], [["view", "a"], true], "another one to hold counts for all, and it says so")
	l.queue_free()
	l = layer(true, "")
	t.eq(l._words.text, "It is Menu now.\nPress Left Legion, Right Legion or Menu.", "only the one to hold")
	l._input(pad(JOY_BUTTON_X))
	t.eq([chosen, ended], [[], 0], "nothing else counts there")
	l._input(pad(JOY_BUTTON_START))
	t.eq([chosen, l._done], [["menu", ""], true], "one press is enough")
	l.queue_free()
	Prefs.remove("controls/fast_with")


func tables() -> void:
	for table: Dictionary in [SpeedUp.RETROARCH, SpeedUp.PCSX2, SpeedUp.PPSSPP, SpeedUp.DOLPHIN]:
		var values := []
		for id: String in SpeedUp.BUTTONS.keys() + ["view", "menu"]:
			if id != "rt" or table != SpeedUp.RETROARCH:
				values.append(table.get(id, ""))
		t.eq([values.has(""), values.size()], [false, values.reduce(func(all: Array, v: String) -> Array: return all if v in all else all + [v], []).size()], "every button has a name of its own")
	for b: String in SpeedUp.JOY:
		t.eq(SpeedUp.pressed_by(pad(SpeedUp.JOY[b])), b, "pressing " + b)
