class_name Pointer
extends Node
## The hand that a mouse or trackpad moves. It hides when the player goes on
## with the controller, a finger or the keyboard.
##
## It is the pointer of the system with our picture, so it moves at once also
## while Uchii draws only a few frames, and Game Mode treats it like any other.

## How large it is, for a home screen 800 high.
const BIG := 0.8
## In Game Mode a finger comes as a mouse: it jumps to its place, presses, and
## moves only while it is down. So the hand comes back for something that moves
## a few times, a bit further, with nothing pressed.
const MOVES := 3
const FAR := 6.0
## A stick at rest is never quite still.
const PUSH := 0.5

## What was drawn last, so that the same is not drawn again.
static var _drawn := []

## The hand can be seen.
var shown := true
var _moves := 0
var _way := 0.0


func _ready() -> void:
	draw()
	get_window().size_changed.connect(draw)
	hide()


## Draws it in the colours of now, for the size of the window.
func draw() -> void:
	var scale := get_viewport().get_screen_transform().get_scale().y * BIG
	scale = clampf(scale, 0.4, Hand.MOST / Hand.SIZE.y)
	var now := [Look.c.accent, Look.c.line, scale]
	if now == _drawn or DisplayServer.get_name() == "headless":
		return
	_drawn = now
	var i := Hand.picture(Look.c.accent, Look.c.line, scale)
	if i:
		if DisplayServer.get_name() == "X11":
			# It wants the colours that way, and Godot does not see to it.
			i.premultiply_alpha()
		Input.set_custom_mouse_cursor(ImageTexture.create_from_image(i), Input.CURSOR_ARROW, Hand.TIP * scale)


func hide() -> void:
	_moves = 0
	_way = 0.0
	if shown:
		shown = false
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if e.device == InputEvent.DEVICE_ID_EMULATION or e.button_mask != 0 or shown:
			return
		_moves += 1
		_way += e.relative.length()
		if _moves >= MOVES and _way >= FAR:
			shown = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton:
		_moves = 0
		_way = 0.0
	elif is_other(e):
		hide()


## Whether the player uses something else than a pointer.
static func is_other(e: InputEvent) -> bool:
	return e is InputEventScreenTouch or e is InputEventScreenDrag or (e is InputEventJoypadMotion and absf(e.axis_value) >= PUSH) \
		or ((e is InputEventJoypadButton or e is InputEventKey) and e.pressed)
