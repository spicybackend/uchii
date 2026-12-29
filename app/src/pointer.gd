class_name Pointer
extends Node
## The hand that a mouse or trackpad moves. It hides when the player goes on
## with the controller or the keyboard. A finger that drags something has a hand
## too, for as long as it is down.
##
## For a mouse it is the pointer of the system with our picture, so it moves at
## once also while Uchii draws only a few frames, and Game Mode treats it like
## any other. The system shows none for a finger, so that one we draw.

## How large it is, for a home screen 800 high.
const BIG := 0.55
## Larger for a finger, which covers a part of it.
const FOR_FINGER := 1.4
## In Game Mode a finger comes as a mouse: it jumps to its place, presses, and
## moves only while it is down. So the hand of the mouse comes back for something
## that moves a few times, a bit further, with nothing pressed.
const MOVES := 3
const FAR := 6.0
## A stick at rest is never quite still.
const PUSH := 0.5
const FADE := 0.25
## Over everything else on the screen.
const ON_TOP := 120

## What was drawn last, so that the same is not drawn again.
static var _drawn := []
static var _picture: ImageTexture

## The hand of the mouse can be seen.
var shown := true
## The hand of a finger.
var finger := Sprite2D.new()
var _moves := 0
var _way := 0.0
var _dragged := 0.0
var _fade: Tween


func _init() -> void:
	var top := CanvasLayer.new()
	top.layer = ON_TOP
	add_child(top)
	finger.centered = false
	finger.visible = false
	top.add_child(finger)


func _ready() -> void:
	draw()
	get_window().size_changed.connect(draw)
	hide()


## Draws it in the colours of now, for the size of the window.
func draw() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var screen := get_viewport().get_screen_transform().get_scale().y
	var scale := clampf(screen * BIG, 0.4, Hand.MOST / Hand.SIZE.y)
	var now := [Look.c.accent, Look.c.line, scale]
	if now != _drawn:
		_drawn = now
		var large := Hand.picture(Look.c.accent, Look.c.line, scale * FOR_FINGER)
		_picture = ImageTexture.create_from_image(large) if large else null
		var i := Hand.picture(Look.c.accent, Look.c.line, scale)
		if i:
			if DisplayServer.get_name() == "X11":
				# It wants the colours that way, and Godot does not see to it.
				i.premultiply_alpha()
			Input.set_custom_mouse_cursor(ImageTexture.create_from_image(i), Input.CURSOR_ARROW, Hand.TIP * scale)
	finger.texture = _picture
	finger.offset = -Hand.TIP * scale * FOR_FINGER
	finger.scale = Vector2.ONE / screen


func hide() -> void:
	_moves = 0
	_way = 0.0
	if shown:
		shown = false
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		# A finger also comes as a made-up mouse, after itself.
		if e.device == InputEvent.DEVICE_ID_EMULATION or shown:
			return
		if e.button_mask != 0:
			_drag(e.position, e.relative)
			return
		_moves += 1
		_way += e.relative.length()
		if _moves >= MOVES and _way >= FAR:
			shown = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			finger.visible = false
	elif e is InputEventMouseButton:
		if e.device != InputEvent.DEVICE_ID_EMULATION:
			_moves = 0
			_way = 0.0
			_touch(e.pressed)
	elif e is InputEventScreenDrag or e is InputEventScreenTouch:
		hide()
		if e.index == 0 and e is InputEventScreenDrag:
			_drag(e.position, e.relative)
		elif e.index == 0:
			_touch(e.pressed)
	elif is_other(e):
		hide()
		finger.visible = false


func _drag(at: Vector2, by: Vector2) -> void:
	_dragged += by.length()
	# A finger that only taps trembles a little.
	if _dragged < FAR:
		return
	if _fade:
		_fade.kill()
	finger.modulate.a = 1.0
	finger.position = at
	finger.visible = true


func _touch(down: bool) -> void:
	_dragged = 0.0
	if down or not finger.visible:
		return
	if not is_inside_tree():
		finger.visible = false
		return
	_fade = create_tween()
	_fade.tween_property(finger, "modulate:a", 0.0, FADE)
	_fade.tween_callback(finger.hide)


## Whether the player uses something that points at nothing.
static func is_other(e: InputEvent) -> bool:
	return (e is InputEventJoypadMotion and absf(e.axis_value) >= PUSH) or ((e is InputEventJoypadButton or e is InputEventKey) and e.pressed)
