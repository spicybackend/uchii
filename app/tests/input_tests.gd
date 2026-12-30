extends RefCounted
## Both sticks, and the keys that show on screen once a keyboard is used.

var t: SceneTree


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	sticks()
	sticks_over_a_game()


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
			pad._process(Pad.FIRST * 0.9)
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
	both._process(Pad.FIRST * 1.1)
	t.eq(ways, [Vector2i.RIGHT, Vector2i.RIGHT], "one at rest does not stop the other")
	both._input(tilt(JOY_AXIS_RIGHT_Y, 1.0))
	both._process(Pad.FIRST * 1.1)
	t.eq(ways.slice(2), [Vector2i.DOWN, Vector2i.DOWN], "the last one pushed wins")
	both._input(tilt(JOY_AXIS_RIGHT_Y, 0.0))
	both._process(Pad.FIRST * 1.1)
	t.eq(ways.slice(4), [Vector2i.RIGHT], "let go, the other one goes on")
	var cross := InputEventJoypadButton.new()
	cross.button_index = JOY_BUTTON_DPAD_UP
	cross.pressed = true
	both._input(cross)
	both._input(tilt(JOY_AXIS_LEFT_X, 0.0))
	both._input(tilt(JOY_AXIS_RIGHT_X, 0.2))
	both._process(Pad.FIRST * 1.1)
	t.eq(ways.slice(5), [Vector2i.UP, Vector2i.UP], "and the D-pad is not stopped by either")
	both.free()


## In the quick settings over a game both send arrow keys. In the game itself
## the map does not touch them.
func sticks_over_a_game() -> void:
	var was := FileAccess.get_file_as_string("res://tests/legion_go_map.yaml")
	for swap: bool in [false, true]:
		var panel := ButtonMap.remapped(was, "panel", swap)
		for stick: String in ["LeftStick", "RightStick"]:
			for one: Array in [["up", "KeyUp"], ["down", "KeyDown"], ["left", "KeyLeft"], ["right", "KeyRight"]]:
				t.eq(sent_by(panel, stick, one[0]), [one[1]], "%s %s with the panel open" % [stick, one[0]])
		for mode: String in ["game", "combo", "front", "away"]:
			var map := ButtonMap.remapped(was, mode, swap)
			t.eq([map.count("name: RightStick"), map.count("name: LeftStick")], [was.count("name: RightStick"), was.count("name: LeftStick")], "the sticks are the game's own: " + mode)


func sent_by(map: String, stick: String, way: String) -> Array:
	var out := []
	for block in map.split("\n- name:"):
		if block.contains("name: %s\n        direction: %s\n" % [stick, way]):
			out.append(block.get_slice("keyboard: ", 1).strip_edges())
	return out
