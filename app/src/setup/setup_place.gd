class_name SetupPlace
extends Control
## One part of a setup page that the ring can be in: a card with rows, the
## pictures for light and dark, the buttons below. SetupLayer leads from one to
## the next.

## The mouse, or a finger, is on the thing with this name in here.
signal entered(item: String)
## Something was chosen. `by` is -1 for the one before.
signal chosen(by: int)

## The same each time the page is drawn, so that the player stays there.
var id := ""
var is_here := false:
	set(on):
		is_here = on
		mark()


func _init(id_: String) -> void:
	id = id_
	mouse_filter = MOUSE_FILTER_IGNORE


## What the player is on in here.
func item() -> String:
	return ""


## Goes to the thing with this name, if it is there.
func be_on(_item: String) -> void:
	pass


## Comes in from `from`, a place on the page, on the way `way`.
func come_in(_from: Rect2, _way: Vector2i) -> void:
	pass


## Where the thing with the ring is, on the page.
func spot() -> Rect2:
	return Rect2(position, size)


## True when that moved or changed something in here, false when it leads out.
func step(_way: Vector2i) -> bool:
	return false


func press(_by := 1) -> void:
	pass


## What confirming does, or "".
func does() -> String:
	return ""


func can_be_in() -> bool:
	return true


func mark() -> void:
	pass


## The number of the nearest of `all` to `from`, when coming that way.
static func nearest(all: Array, from: Rect2, way: Vector2i) -> int:
	var best := 0
	var least := INF
	for i in all.size():
		var far: Vector2 = (all[i].get_center() - from.get_center()).abs()
		var d := far.x + far.y * 0.01 if way.y != 0 else far.y + far.x * 0.01
		if d < least:
			least = d
			best = i
	return best
