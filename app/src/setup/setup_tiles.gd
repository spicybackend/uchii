class_name SetupTiles
extends SetupPlace
## Things that stand side by side, or below each other, each drawn by itself:
## the base of the pictures for light and dark, the colours, the buttons and
## the accounts.

## Left and right choose at once, as on a value in the settings. Else only
## confirming does.
var at_once := false
var at := 0
## Their names, and what draws each.
var items: Array[String] = []
var faces: Array[Control] = []


## `face` is in place already. Its tap and the mouse come through here.
func add(name_: String, face: Control) -> void:
	var i := items.size()
	items.append(name_)
	faces.append(face)
	add_child(face)
	Layer.on_tap(face, func() -> void:
		at = i
		entered.emit(name_)
		chosen.emit(1)
	, func() -> void: entered.emit(name_))


func item() -> String:
	return items[at] if at < items.size() else ""


func be_on(what: String) -> void:
	at = maxi(0, items.find(what))
	mark()


func come_in(from: Rect2, way: Vector2i) -> void:
	at = nearest(faces.map(func(f: Control) -> Rect2: return Rect2(position + f.position, f.size)), from, way)
	mark()


func spot() -> Rect2:
	return Rect2(position + faces[at].position, faces[at].size) if at < faces.size() else super()


func step(way: Vector2i) -> bool:
	# What is chosen at once must not race by while a direction is held down.
	if at_once and way.x != 0 and Pad.repeats:
		return true
	# The next one that way, whether they stand in a row or in a column.
	var here := spot().get_center()
	for by: int in [-1, 1]:
		var to := at + by
		if to < 0 or to >= faces.size():
			continue
		var there := position + faces[to].position + faces[to].size / 2
		if (there - here).normalized().dot(Vector2(way)) > 0.9:
			at = to
			mark()
			return true
	# Past the last colour there is nothing, not the next card.
	return at_once and way.x != 0


func can_be_in() -> bool:
	return not items.is_empty()
