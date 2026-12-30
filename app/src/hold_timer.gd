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


func _on_end() -> void:
	var left := Pad.HOLD - (Time.get_ticks_msec() - _from) / 1000.0
	if left > 0.02:
		start(left)
	else:
		held.emit()
