extends RefCounted
## A finger or a mouse? In Game Mode both come as a mouse, so these are made-up
## rows of events, with their times.

const LEFT := MOUSE_BUTTON_LEFT

var t: SceneTree
var now := 100000
var at := Vector2(200, 200)


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	mouse()
	finger_first()
	finger_after_the_trackpad()
	fast_mouse()
	real_touch()
	others()
	clicks()
	second_clicks()
	where_to()
	Mouse.stop()


# ---- the events


func move(by: Vector2, after := 8, held := false) -> bool:
	now += after
	at += by
	var e := InputEventMouseMotion.new()
	e.relative = by
	e.position = at
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	Mouse.note(e, now)
	return Mouse.is_over(e)


func press(down := true, after := 0, twice := false) -> InputEventMouseButton:
	now += after
	var e := InputEventMouseButton.new()
	e.button_index = LEFT
	e.position = at
	e.pressed = down
	e.double_click = twice
	Mouse.note(e, now)
	return e


func rest(ms := 2000) -> void:
	now += ms


## As Game Mode sends a finger. True when the ring moved before it pressed.
func tap(to: Vector2, tremble := 1) -> bool:
	var hovered := move(to - at, 0) if to != at else false
	press()
	for i in tremble:
		hovered = move(Vector2(1, 0), 16, true) or hovered
	press(false, 60)
	return hovered


func use_mouse() -> void:
	rest()
	for i in 6:
		move(Vector2(5, 1))
	t.eq(Mouse.in_use, true, "the trackpad is used")


# ---- the rule


func mouse() -> void:
	Mouse.stop()
	rest()
	t.eq([move(Vector2(3, 0)), move(Vector2(3, 0)), move(Vector2(3, 0))], [false, false, true], "a mouse is known by its third movement, and that counts")
	press()
	t.eq([Mouse.in_use, move(Vector2(40, 0), 8, true)], [true, false], "nothing is chosen while it is pressed")
	press(false)
	Mouse.stop()
	for i in 5:
		rest(400)
		move(Vector2(9, 0))
	t.eq(Mouse.in_use, false, "single movements far apart are no hand on a mouse")


func finger_first() -> void:
	Mouse.stop()
	for i in 8:
		rest(250)
		t.eq([tap(Vector2(100 + 90 * i, 300)), Mouse.in_use], [false, false], "a finger never counts as a mouse")
	rest(90)
	for i in 4:
		t.eq([tap(at), Mouse.in_use], [false, false], "nor in the same place again and again")
	rest()
	move(Vector2(-300, 0), 0)
	press()
	for i in 20:
		move(Vector2(-20, 0), 16, true)
	press(false)
	t.eq(Mouse.in_use, false, "nor one that drags")


func finger_after_the_trackpad() -> void:
	for by: Vector2 in [Vector2(400, 200), Vector2(0, 30), Vector2(-250, 0)]:
		use_mouse()
		rest(320)
		t.eq([tap(at + by), Mouse.in_use], [false, false], "it hides the hand, and only chooses: %s away" % by)
		rest(200)
		t.eq([tap(at), Mouse.in_use], [false, false], "also the second time")
	# Some systems say where it is only with the press.
	use_mouse()
	rest(320)
	at += Vector2(300, 0)
	press()
	t.eq(Mouse.in_use, false, "without any movement before")
	press(false)
	# The press comes a frame later.
	use_mouse()
	rest(320)
	t.eq(move(Vector2(200, 90), 0), false, "one jump waits: it may be a finger")
	press(true, 34)
	t.eq(Mouse.in_use, false, "and it was")
	press(false)


func fast_mouse() -> void:
	use_mouse()
	rest()
	t.eq(move(Vector2(260, 0)), false, "a mouse that is thrown begins with a jump too")
	t.eq(move(Vector2(180, 20)), true, "but goes on")
	press()
	t.eq(Mouse.in_use, true, "clicked at once after two long movements: a mouse")
	press(false)
	use_mouse()
	rest()
	move(Vector2(200, 0))
	t.eq([Mouse.in_doubt(), Mouse.settle(), Mouse.settle(), Mouse.in_use], [true, true, false, true], "one jump and then nothing is a mouse as well")
	press(true, 90)
	t.eq(Mouse.in_use, true, "and its click counts")
	press(false)
	use_mouse()
	press(true, 5)
	t.eq(Mouse.in_use, true, "moved and clicked")
	press(false)
	rest()
	press()
	t.eq(Mouse.in_use, true, "clicked again without moving")
	press(false)
	rest()
	move(Vector2(3, 2))
	press()
	t.eq(Mouse.in_use, true, "a hand that trembles as it clicks")
	press(false)


func real_touch() -> void:
	for e: InputEvent in [InputEventScreenTouch.new(), InputEventScreenDrag.new()]:
		use_mouse()
		Mouse.note(e, now)
		t.eq(Mouse.in_use, false, "a touchscreen says so: " + e.get_class())
	# Godot makes up a mouse for it, and can send that first.
	for e: InputEventMouse in [InputEventMouseButton.new(), InputEventMouseMotion.new()]:
		use_mouse()
		e.device = InputEvent.DEVICE_ID_EMULATION
		for i in 9:
			Mouse.note(e, now + i * 8)
		t.eq([Mouse.in_use, Mouse.is_over(e)], [false, false], "the mouse made up for it is none: " + e.get_class())


func others() -> void:
	var button := InputEventJoypadButton.new()
	button.pressed = true
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = -0.8
	var key := InputEventKey.new()
	key.pressed = true
	for e: InputEvent in [button, stick, key]:
		use_mouse()
		Mouse.note(e, now)
		t.eq(Mouse.in_use, false, "hidden after " + e.get_class())
	use_mouse()
	for value: float in [0.1, -0.3, 0.54]:
		for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
			stick.axis = axis
			stick.axis_value = value
			Mouse.note(stick, now)
	t.eq(Mouse.in_use, true, "a stick at rest hides nothing")
	Mouse.stop()
	var none := InputEventMouseMotion.new()
	for i in 9:
		Mouse.note(none, now + i)
	t.eq(Mouse.in_use, false, "a window that opens under it is no movement")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = at
	Mouse.note(wheel, now)
	t.eq(Mouse.in_use, true, "no finger turns a wheel")
	rest()
	press()
	t.eq(Mouse.in_use, true, "and a click in the same place is its own")
	press(false)


## What opens under the mouse starts where it always does.
func clicks() -> void:
	use_mouse()
	press()
	press(false)
	t.eq([move(Vector2(1, 0)), move(Vector2(1, 1)), move(Vector2(-1, 0))], [false, false, false], "a hand that trembles after a click moves no ring")
	t.eq([move(Vector2(4, 0)), move(Vector2(4, 0))].has(true), true, "one that goes on does")
	t.eq(move(Vector2(1, 0)), true, "and from there every movement counts")


func second_clicks() -> void:
	use_mouse()
	var swallowed := func(twice: bool) -> Array:
		var down := Mouse.is_second_click(press(true, 60, twice))
		return [down, Mouse.is_second_click(press(false, 60))]
	t.eq(swallowed.call(false), [false, false], "the first click")
	t.eq(swallowed.call(true), [false, false], "twice on the same thing is two clicks")
	Mouse.page_changed()
	t.eq(swallowed.call(true), [true, true], "but not on what the first one opened")
	t.eq(swallowed.call(false), [false, false], "the next one counts again")
	Mouse.page_changed()
	t.eq(swallowed.call(false), [false, false], "a click by itself does")
	Mouse.stop()
	Mouse.page_changed()
	t.eq(swallowed.call(true), [false, false], "a finger taps twice as before")


func where_to() -> void:
	for way: Array in [[Vector2(8, 0), true], [Vector2(5, -9), true], [Vector2(4, 9), true], [Vector2(1, 8), false], [Vector2(-6, 2), false], [Vector2(0, -7), false]]:
		rest()
		for i in 6:
			move(way[0])
		t.eq(Mouse.heads_right(), way[1], "on its way to the right: %s" % way[0])
	rest()
	for by: Vector2 in [Vector2(0, 7), Vector2(1, 6), Vector2(2, 3), Vector2(0, 8)]:
		move(by)
	t.eq(Mouse.heads_right(), false, "a hand that is not quite steady still goes down")
