class_name Mouse
## Whether the player uses a mouse or trackpad now, and where it is. The one
## place that knows: Pointer shows the hand by it, and Layer.on_hover moves the
## ring.
##
## The hard part is a finger. In Game Mode it comes as a mouse: it jumps to its
## place, presses at once, and moves only while it is down. So what counts is
## the way before a press. NOTES.md has the rule in words.

## A mouse is known by a few movements in a row, a bit further, with nothing
## pressed.
const MOVES := 3
const FAR := 6.0
## One movement this long after a rest can be a finger that comes down.
const JUMP := 24.0
## Then it presses within this time, in milliseconds.
const AT_ONCE := 80
## After this long without a movement the next one begins a new way.
const RESTED := 300
## A hand trembles a little while it clicks. Less than this from the place of
## the click is no movement, so that the ring stays where a new page puts it.
const STIR := 5.0
## The device of the event Pointer.look sends.
const LOOK := -77

static var in_use := false
## Where it is going, over its last few movements.
static var heading := Vector2.ZERO
## The ring follows the mouse just now: nothing scrolls, and nothing ticks.
static var hovering := false

static var _at := Vector2.INF
## The way since the last press or rest.
static var _moves := 0
static var _way := 0.0
static var _last := -RESTED
## Where it was clicked, until it has left there.
static var _clicked := Vector2.INF
static var _counts := false
static var _new_page := false
static var _swallows := false


## Every event goes through here first, see Pointer. `now` in milliseconds.
static func note(e: InputEvent, now: int) -> void:
	_counts = false
	if e.device == LOOK:
		heading = Vector2.ZERO
		_counts = in_use
	elif e is InputEventScreenTouch or e is InputEventScreenDrag or is_other(e) or (e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION):
		stop()
	elif e is InputEventMouseMotion:
		_move(e, now)
	elif e is InputEventMouseButton:
		_press(e, now)


## Whether the player uses something that points at nothing. A stick at rest is
## never quite still.
static func is_other(e: InputEvent) -> bool:
	return (e is InputEventJoypadMotion and absf(e.axis_value) >= Pad.ON) or ((e is InputEventJoypadButton or e is InputEventKey) and e.pressed)


static func stop() -> void:
	in_use = false
	_moves = 0
	_way = 0.0
	_clicked = Vector2.INF


static func _move(e: InputEventMouseMotion, now: int) -> void:
	# A window that opens under it also sends one, of no length.
	if e.relative == Vector2.ZERO:
		return
	_at = e.position
	if e.button_mask != 0:
		return
	if now - _last > RESTED:
		_moves = 0
		_way = 0.0
		heading = Vector2.ZERO
	heading = heading * 0.7 + e.relative
	_moves += 1
	_way += e.relative.length()
	_last = now
	if _moves >= MOVES and _way >= FAR:
		in_use = true
	if _clicked != Vector2.INF and _at.distance_to(_clicked) >= STIR:
		_clicked = Vector2.INF
	_counts = in_use and not in_doubt() and _clicked == Vector2.INF


static func _press(e: InputEventMouseButton, now: int) -> void:
	if e.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		# No finger turns a wheel.
		in_use = in_use or e.pressed
		_at = e.position
		return
	if e.pressed and ((in_doubt() and now - _last <= AT_ONCE) or (now - _last > AT_ONCE and _at.distance_to(e.position) >= JUMP)):
		stop()
	_moves = 0
	_way = 0.0
	_at = e.position
	_clicked = _at


## It made one jump, and may be a finger that is about to press.
static func in_doubt() -> bool:
	return in_use and _moves == 1 and _way >= JUMP


## No press came, so it was a mouse after all. True when there was a doubt.
static func settle() -> bool:
	if not in_doubt():
		return false
	_moves += 1
	return true


## On its way to something at the right, also when that is much higher or lower.
static func heads_right() -> bool:
	return heading.x > absf(heading.y) * 0.4


static func place() -> Vector2:
	return _at


## True for a mouse or trackpad that really moved, with nothing pressed.
static func is_over(e: InputEvent) -> bool:
	return _counts and e is InputEventMouseMotion and e.button_mask == 0


## Puts the ring somewhere for the mouse.
static func hover(here: Callable) -> void:
	hovering = true
	here.call()
	hovering = false


# ---- double clicks


## Another page opened or closed, or a game starts.
static func page_changed() -> void:
	_new_page = true


## Many people click twice out of habit. One click is enough here, so the second
## would land on whatever the first one opened. True when `e` is part of it.
static func is_second_click(e: InputEvent) -> bool:
	if not e is InputEventMouseButton or e.button_index != MOUSE_BUTTON_LEFT:
		return false
	if e.pressed:
		_swallows = in_use and e.double_click and _new_page
		_new_page = false
		return _swallows
	var was := _swallows
	_swallows = false
	return was
