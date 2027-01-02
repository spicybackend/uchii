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


## What a button counts as in the map for learning is what it is in a game.
func what_counts() -> void:
	var map := "name: Default\nmapping:\n"
	var all: Array = UchiiButton.CAPABILITY.values() + ["LeftPaddle1"]
	for b: String in all:
		map += "- name: %s\n  source_event:\n    gamepad:\n      button: %s\n  target_events:\n  - gamepad:\n      button: %s\n" % [b, b, b]
	var events := {"KeyF13": key(KEY_F13), "KeyF14": key(KEY_F14), "button: Select": pad(JOY_BUTTON_BACK), "button: Start": pad(JOY_BUTTON_START)}
	var in_game := {"button: Select": "view", "button: Start": "menu", "button: Guide": "steam", "button: QuickAccess": "steam", SpeedUp.KEY: "right"}
	for choice: String in UchiiButton.FOUR + ["LeftPaddle1"]:
		var learn := ButtonMap.remapped(map, "learn", choice)
		var game := ButtonMap.remapped(map, "combo", choice)
		for b: String in all if UchiiButton.is_back(choice) else UchiiButton.CAPABILITY.values():
			var here: String = events.keys().filter(func(k: String) -> bool: return target(learn, b).contains(k))[0]
			var there: String = in_game.keys().filter(func(k: String) -> bool: return target(game, b).contains(k))[0]
			t.eq(SpeedUp.held_by(events[here]), in_game[there], "%s is the same button in a game, with %s" % [b, choice])


func target(map: String, button: String) -> String:
	var out := ""
	for block in map.split("\n- name: "):
		if block.get_slice("target_events:", 0).contains("button: " + button + "\n"):
			out += block.get_slice("target_events:", 1)
	return out


func layer(right := true, what := "fast") -> ShortcutLayer:
	chosen = []
	ended = 0
	var l := ShortcutLayer.new(ExtraButtons.in_games("menu", Handheld.ALL["Lenovo Legion Go"]), Shortcuts.chosen(right), what)
	l.chose.connect(func(button: String) -> void: chosen = [button])
	l.closed.connect(func() -> void: ended += 1)
	t.root.add_child(l)
	return l


func pressing() -> void:
	# Nothing is in the tree before the first frame.
	await t.process_frame
	var l := layer()
	t.eq(l._words.text, "It is Menu + RT now.\nHold Menu and press another button.", "what to hold, by its name")
	l._input(pad(JOY_BUTTON_X))
	t.eq([chosen, l._words.text.begins_with("First hold Menu.")], [[], true], "one button is not enough")
	for e: InputEvent in [key(KEY_F14), pad(JOY_BUTTON_BACK), pad(JOY_BUTTON_START)]:
		l._input(e)
		t.eq([l._is_held, l._words.text.begins_with("That is not the button")], [false, true], "no other one can be held")
	l._input(key(KEY_F13))
	l._input(trigger(JOY_AXIS_TRIGGER_LEFT))
	t.eq([l._is_held, chosen, l._words.text.begins_with("That one cannot")], [true, [], true], "nor pressed, if the emulators have it for something else")
	l._input(key(KEY_F13, false))
	l._input(trigger(JOY_AXIS_TRIGGER_RIGHT))
	t.eq([l._is_held, chosen], [false, []], "the first has to stay down")
	l._input(key(KEY_F13))
	l._input(pad(JOY_BUTTON_B))
	t.eq([chosen, ended], [["b"], 0], "B together with it is chosen, and does not go back")
	await t.create_timer(ShortcutLayer.SEEN + 0.2).timeout
	t.eq(ended, 0, "it waits until the button is let go")
	l._input(key(KEY_F13, false))
	await t.process_frame
	await t.process_frame
	t.eq(ended, 1, "and closes then")
	l.queue_free()
	l = layer()
	l._input(key(KEY_F13))
	l._input(pad(JOY_BUTTON_B))
	await t.create_timer(ShortcutLayer.SEEN + ShortcutLayer.HELD_MOST / 1000.0 + 0.3).timeout
	t.eq(ended, 1, "and also when nobody ever hears that it was let go")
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
	t.eq(l._is_held, false, "where View is held, no other button counts")
	l._input(pad(JOY_BUTTON_BACK))
	l._input(pad(JOY_BUTTON_X))
	t.eq(chosen, ["x"], "and View does")
	l.queue_free()
	l = layer()
	l._input(key(KEY_ESCAPE))
	t.eq(ended, 1, "the keyboard can go back")
	l.queue_free()
	l = layer(true, "save")
	t.eq(l._words.text.begins_with("It is Menu + X now."), true, "the page of another shortcut says its own")
	l._input(key(KEY_F13))
	l._input(pad(JOY_BUTTON_Y))
	t.eq([chosen, l._done, l._words.text], [[], false, "Y is for loading already.\nPress another one."], "one button cannot do two things")
	l._input(trigger(JOY_AXIS_TRIGGER_RIGHT))
	t.eq([chosen, l._words.text.begins_with("RT is for fast forward already.")], [[], true], "not that of fast forward either")
	l._input(pad(JOY_BUTTON_X))
	t.eq(chosen, ["x"], "its own is fine")
	l.queue_free()


func tables() -> void:
	for table: Dictionary in [SpeedUp.RETROARCH, SpeedUp.PCSX2, SpeedUp.PPSSPP, SpeedUp.DOLPHIN]:
		var values := []
		for id: String in SpeedUp.BUTTONS.keys() + ["view", "menu"]:
			if id != "rt" or table != SpeedUp.RETROARCH:
				values.append(table.get(id, ""))
		t.eq([values.has(""), values.size()], [false, values.reduce(func(all: Array, v: String) -> Array: return all if v in all else all + [v], []).size()], "every button has a name of its own")
	for b: String in SpeedUp.JOY:
		t.eq(SpeedUp.pressed_by(pad(SpeedUp.JOY[b])), b, "pressing " + b)
