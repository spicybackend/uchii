extends RefCounted
## What a player does with a mouse, a finger and a keyboard, for tests that look
## at a page as a whole.

var t: SceneTree
## Where the mouse is.
var at := Vector2(640, 20)


func _init(runner: SceneTree) -> void:
	t = runner


func wait(seconds: float) -> void:
	await t.create_timer(seconds).timeout


func move(to: Vector2, held := false) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = to - at
	e.position = to
	e.global_position = to
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	at = to
	t.root.push_input(e)


func glide(to: Vector2, steps := 6) -> void:
	var from := at
	for i in steps:
		move(from.lerp(to, (i + 1.0) / steps))
		await t.process_frame


func press(down: bool, twice := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = at
	e.global_position = at
	e.pressed = down
	e.double_click = twice
	t.root.push_input(e)


func click(twice := false) -> void:
	press(true, twice)
	await t.process_frame
	press(false)
	await t.process_frame


## As Game Mode sends it: a jump, and a press at once.
func tap(to: Vector2) -> void:
	await wait(0.35)
	if to != at:
		move(to)
	press(true)
	await t.process_frame
	press(false)
	await t.process_frame


func key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		t.root.push_input(e)


func button(which: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = which
		e.pressed = down
		t.root.push_input(e)
