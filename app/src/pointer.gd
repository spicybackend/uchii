class_name Pointer
extends Node
## The hand that a mouse or trackpad moves. It hides when the player goes on
## with a finger, the controller or the keyboard; Mouse knows which.
##
## It is the pointer of the system with our picture, so it moves at once also
## while Uchii draws only a few frames, and Game Mode treats it like any other.

## How large it is, for a home screen 800 high.
const BIG := 0.55
const GROUP := "pointer"
## Controls with a line round them while the mouse is on them, see Layer.light.
const LIT := "lit"

## What was drawn last, so that the same is not drawn again.
static var _drawn := []

var shown := true
var _doubt := Timer.new()


func _init() -> void:
	add_to_group(GROUP)
	_doubt.one_shot = true
	_doubt.wait_time = Mouse.AT_ONCE / 1000.0
	_doubt.timeout.connect(func() -> void:
		if Mouse.settle():
			look())
	add_child(_doubt)


func _ready() -> void:
	draw()
	get_window().size_changed.connect(draw)
	hide()


## Draws it in the colours of now, for the size of the window.
func draw() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var scale := clampf(get_viewport().get_screen_transform().get_scale().y * BIG, 0.4, Hand.MOST / Hand.SIZE.y)
	var now := [Look.c.accent, Look.c.line, scale]
	if now == _drawn:
		return
	_drawn = now
	var i := Hand.picture(Look.c.accent, Look.c.line, scale)
	if i:
		if DisplayServer.get_name() == "X11":
			# It wants the colours that way, and Godot does not see to it.
			i.premultiply_alpha()
		Input.set_custom_mouse_cursor(ImageTexture.create_from_image(i), Input.CURSOR_ARROW, Hand.TIP * scale)


func hide() -> void:
	Mouse.stop()
	_follow()


func _follow() -> void:
	if shown == Mouse.in_use:
		return
	shown = Mouse.in_use
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if shown else Input.MOUSE_MODE_HIDDEN
	if not shown and is_inside_tree():
		get_tree().call_group(LIT, "emit_signal", "mouse_exited")


## Before everything else hears of it.
func _input(e: InputEvent) -> void:
	Mouse.note(e, Time.get_ticks_msec())
	_follow()
	if not is_inside_tree() or not e is InputEventMouse or e.device == Mouse.LOOK:
		return
	if Mouse.is_second_click(e):
		get_viewport().set_input_as_handled()
	elif Mouse.in_doubt():
		_doubt.start()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		# Once the list has moved.
		await get_tree().process_frame
		await get_tree().process_frame
		look()


## Looks again at what is under the mouse, which did not move itself: the list
## under it did. A page that scrolls by itself calls this when it is done.
func look() -> void:
	if not Mouse.in_use or not is_inside_tree() or Input.get_mouse_button_mask() != 0:
		return
	var e := InputEventMouseMotion.new()
	e.device = Mouse.LOOK
	e.position = Mouse.place()
	e.global_position = e.position
	get_viewport().push_input(e, true)
