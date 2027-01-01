class_name DragList
extends Control
## Something longer than its place: a finger drags it, and it rolls on for a
## moment. Where it goes on, it fades and an arrow points there.
##
## Godot's own ScrollContainer only follows a real finger, and in Game Mode
## Steam hands a finger on as a mouse. So this goes by what the finger does, as
## the home screen and the pages of systems do.

## A tap, by its place in `strip`. Not one that dragged, or that stopped the
## list while it rolled.
signal tapped(at: Vector2)
## The mouse is over this place in `strip`, see Layer.on_hover.
signal hovered(at: Vector2)

## A finger that moves less than this has stayed in its place.
const STAYS := 14.0
const FADE := 56.0
const WHEEL := 62.0

## What is in it goes in here, from the top left.
var strip := Control.new()
## What it stands on, a colour of Look: its ends fade into that.
var behind := "panel"
var scroll := 0.0
## Where the wheel is taking it.
var _goal := 0.0

var _tall := 0.0
var _glide := Glide.new()
var _slide: Tween
var _down := false
var _dragged := false
var _from := Vector2.ZERO
var _edges: Array[Control] = []


func _init() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(strip)
	resized.connect(_fit)
	set_process(false)
	recolour()


## Takes on the colours of now.
func recolour() -> void:
	for e in _edges:
		e.queue_free()
	_edges.clear()
	for down: bool in [false, true]:
		var edge := TextureRect.new()
		var fade := GradientTexture2D.new()
		fade.width = 1
		fade.height = 32
		fade.fill_from = Vector2(0, 1 if down else 0)
		fade.fill_to = Vector2(0, 0 if down else 1)
		fade.gradient = Gradient.new()
		fade.gradient.offsets = [0.0, 0.35, 1.0]
		fade.gradient.colors = [Look.c[behind], Color(Look.c[behind], 0.85), Color(Look.c[behind], 0.0)]
		edge.texture = fade
		edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		edge.mouse_filter = MOUSE_FILTER_IGNORE
		var arrow := Look.icon("caret-down", 20, Look.c.muted)
		arrow.flip_v = not down
		arrow.name = "Arrow"
		edge.add_child(arrow)
		add_child(edge)
		_edges.append(edge)
	_fit()


## How tall all of it is.
func set_tall(tall: float) -> void:
	_tall = tall
	_fit()


func most() -> float:
	return maxf(0.0, _tall - size.y)


func _fit() -> void:
	strip.size = Vector2(size.x, maxf(_tall, size.y))
	for i in _edges.size():
		_edges[i].size = Vector2(size.x, FADE)
		_edges[i].position = Vector2(0, 0 if i == 0 else size.y - FADE)
		var arrow: Control = _edges[i].get_node("Arrow")
		arrow.size = Vector2(20, 20)
		arrow.position = Vector2(roundf((size.x - 20) / 2), 0 if i == 0 else FADE - 20)
	_put(clampf(scroll, 0.0, most()))


func scroll_to(y: float, smooth := true) -> void:
	if _slide:
		_slide.kill()
	_glide.speed = 0.0
	y = clampf(y, 0.0, most())
	if smooth and is_inside_tree() and absf(y - scroll) > 0.5:
		_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide.tween_method(_put, scroll, y, 0.18)
	else:
		_put(y)


## The least movement that brings what is between these two into sight, and
## clear of the edges that fade.
func reveal(top: float, bottom: float, smooth := true) -> void:
	scroll_to(clampf(scroll, bottom + FADE - size.y if bottom < _tall - 1 else _tall - size.y, top - FADE if top > 1 else 0.0), smooth)


func _put(y: float) -> void:
	scroll = y
	strip.position.y = -roundf(y)
	if _edges.size() == 2:
		_edges[0].visible = y > 1.0
		_edges[1].visible = y < most() - 1.0


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = true
			_from = e.position
			# Caught while it rolled: that was to stop it, not to choose.
			_dragged = _glide.catch_at(e.position.y)
		else:
			var rolls := _glide.let_go() and _dragged
			if not rolls:
				# Or the next tap would only seem to stop it.
				_glide.speed = 0.0
			if _down and not _dragged:
				tapped.emit(e.position + Vector2(0, scroll))
			_down = false
			set_process(rolls)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_roll(-WHEEL if e.button_index == MOUSE_BUTTON_WHEEL_UP else WHEEL)
	elif e is InputEventMouseMotion and _down:
		if not e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			# It was let go where nobody told us.
			_down = false
			return
		_glide.follow(e.position.y)
		# Any way it moves, it is not a tap any more.
		if not _dragged and e.position.distance_to(_from) <= STAYS:
			return
		_dragged = true
		if _slide:
			_slide.kill()
		_put(clampf(scroll - e.relative.y, 0.0, most()))
	elif Mouse.is_over(e):
		Mouse.hover(hovered.emit.bind(e.position + Vector2(0, scroll)))


## The wheel moves what is in it, and not the ring. That goes to what is under
## the mouse then.
func _roll(by: float) -> void:
	_goal = clampf((_goal if _slide and _slide.is_running() else scroll) + by, 0.0, most())
	scroll_to(_goal)
	if _slide and _slide.is_running():
		_slide.tween_callback(func() -> void: get_tree().call_group(Pointer.GROUP, "look"))


func _process(delta: float) -> void:
	var next := scroll + _glide.step(delta)
	_put(clampf(next, 0.0, most()))
	if scroll != next:
		_glide.speed = 0.0
	if _glide.speed == 0.0:
		set_process(false)
