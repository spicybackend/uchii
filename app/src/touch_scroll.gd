class_name TouchScroll
extends ScrollContainer
## A list that a finger can drag, also in Game Mode, where Steam hands the finger
## on as a mouse: Godot's own only follows a real one. What is in it has to let
## the mouse through, see Layer.on_tap.

var _from := Vector2.INF
## Where the finger would be with the list at its top, once it drags.
var _top := INF


func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	vertical_scroll_mode = SCROLL_MODE_SHOW_NEVER


func _gui_input(e: InputEvent) -> void:
	# Godot makes these from a real finger, and has scrolled for it already.
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_from = e.global_position if e.pressed else Vector2.INF
		_top = INF
	elif e is InputEventMouseMotion and _from != Vector2.INF:
		if not e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			# It was let go where nobody told us.
			_from = Vector2.INF
			return
		if _top == INF and e.global_position.distance_to(_from) >= DragList.STAYS:
			_top = e.global_position.y - e.relative.y + scroll_vertical
		if _top != INF:
			scroll_vertical = roundi(_top - e.global_position.y)
