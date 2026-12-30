class_name HoldTimer
extends Timer
## Tells when a finger or the mouse button was held down for the menu.
##
## A timer alone counts the frame before the press as well. After a long one, as
## while pictures load, a quick click would open the menu instead of the game.

signal held

var _from := 0


func _init() -> void:
	one_shot = true
	timeout.connect(_on_end)


func begin() -> void:
	_from = Time.get_ticks_msec()
	start(Pad.HOLD)


## A click that brings the window to the front: Godot never tells the page that
## it was let go, and that would look like holding.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		stop()


func _on_end() -> void:
	var left := Pad.HOLD - (Time.get_ticks_msec() - _from) / 1000.0
	if left > 0.02:
		start(left)
	else:
		held.emit()
