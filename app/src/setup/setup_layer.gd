class_name SetupLayer
extends Layer
## What all pages of the setup share: the title, the cards, where the ring is
## and how it gets from one card to the next. It knows nothing of what is on
## them.
##
## Everything is drawn anew when something differs, also while Uchii still
## looks for games. The ring stays where it was then, by name.

## A choice was made. The sound comes after it, as in the settings.
signal picked

const LEFT := 54.0
const TOP := 168.0
## Of the buttons, from the bottom.
const BUTTONS := 146.0
## The hints at the bottom are the footer's, and a finger can use them.
const FOOT := 72.0

## `{ place: item }`: where the ring was in each.
var _was := {}
## The place with the ring.
var _on := ""
var _places: Array[SetupPlace] = []
var _drawn := []
## Everything that is drawn again. What has to stay is beside it.
var _page := Control.new()
var _scrolls := {}


func _init() -> void:
	super()
	covers = true
	_page.set_anchors_preset(PRESET_FULL_RECT)
	_page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_page)
	resized.connect(update)
	add_to_group(HintButton.GROUP)
	set_process(false)


func _ready() -> void:
	update()


func _has_point(at: Vector2) -> bool:
	return at.y < size.y - FOOT


# ---- for those that are a page


## Everything on the page that can change by itself or by a choice.
func _look() -> Array:
	return []


## Puts everything on `_page`, and the places with `_put_place`.
func _draw_page() -> void:
	pass


## Something in `place` was confirmed.
func _did(place: SetupPlace, by: int) -> void:
	place.press(by)


# ---- drawing


func _wide() -> float:
	return size.x - LEFT * 2


## Everything a theme, a controller or a keyboard changes.
func _colours() -> Array:
	return [size, Look.c.bg, Look.c.accent, Look.c.line, KeyHints.on, ButtonIcons.now(), Prefs.read("controls/icons_colour"), Prefs.read("controls/swap_confirm"), ExtraButtons.is_swapped()]


func refresh() -> void:
	update()


func show_button() -> void:
	update()


## Draws again what differs. Not under a finger: its tap would be lost.
func update() -> void:
	if is_queued_for_deletion() or not is_inside_tree() or size.x <= 0:
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		set_process(true)
		return
	set_process(false)
	var now := [_colours(), _look()]
	if now == _drawn:
		return
	_drawn = now
	for p in _places:
		if p is SetupCard:
			_scrolls[p.id] = p.list.scroll
	_places.clear()
	for n in _page.get_children():
		_page.remove_child(n)
		n.queue_free()
	_draw_page()
	for p in _places:
		if _was.has(p.id):
			p.be_on(_was[p.id])
		if p is SetupCard and Mouse.in_use:
			p.list.scroll_to(_scrolls.get(p.id, 0.0), false)
	_settle()


func _process(_delta: float) -> void:
	update()


func _put(what: Control, at: Vector2, size_ := Vector2.ZERO) -> Control:
	what.position = at
	if size_ != Vector2.ZERO:
		what.size = size_
	_page.add_child(what)
	return what


func _put_place(p: SetupPlace) -> SetupPlace:
	_page.add_child(p)
	_places.append(p)
	p.entered.connect(func(item: String) -> void: _go(p, item))
	p.chosen.connect(func(by: int) -> void: _choose(p, by))
	return p


func _put_title(text: String, sub: String) -> void:
	_put(Look.label(text, 34, 900), Vector2(LEFT, 66), Vector2(_wide(), 52))
	_words(_page, sub, 19, Vector2(LEFT, 116), _wide(), Look.c.muted)


func _words(on: Control, text: String, points: int, at: Vector2, wide: float, ink: Color, weight := 700) -> Label:
	var l := Look.label(text, points, weight, ink)
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = at
	l.size = Vector2(wide, 0)
	on.add_child(l)
	return l


# ---- the ring


func _place(id: String) -> SetupPlace:
	for p in _places:
		if p.id == id:
			return p
	return null


func here() -> SetupPlace:
	return _place(_on)


## Something took the place the ring was in away: then it is on the buttons.
func _settle() -> void:
	if here() == null or not here().can_be_in():
		for p in _places:
			if p.can_be_in():
				_on = p.id
	for p in _places:
		p.is_here = p.id == _on


func _go(p: SetupPlace, item: String) -> void:
	if p.id == _on and _was.get(p.id) == item and p.item() == item:
		return
	_on = p.id
	_was[p.id] = item
	_settle()
	p.be_on(item)
	ticked.emit()


func _choose(p: SetupPlace, by: int) -> void:
	_did(p, by)
	update()
	picked.emit()


## Straight to one, without a sound.
func be_on(place: String, item := "") -> void:
	_on = place
	if item != "":
		_was[place] = item
	_settle()
	if here() and item != "":
		here().be_on(item)
	if here():
		_was[_on] = here().item()


func move(way: Vector2i) -> void:
	var p := here()
	if p == null:
		return
	var was := p.item()
	if p.step(way):
		if p.item() != was:
			_was[p.id] = p.item()
			if p is SetupTiles and p.at_once:
				_choose(p, 1)
			else:
				ticked.emit()
		return
	# A direction that is held down stops at the end of a card.
	var next := _beside(p, way) if not Pad.repeats else null
	if next:
		next.come_in(p.spot(), way)
		_on = next.id
		_was[_on] = next.item()
		_settle()
		ticked.emit()


## The next place that way: the nearest, and rather one straight ahead.
func _beside(from: SetupPlace, way: Vector2i) -> SetupPlace:
	var spot := from.spot()
	var best: SetupPlace
	var least := INF
	for p in _places:
		if p == from or not p.can_be_in():
			continue
		var r := Rect2(p.position, p.size)
		var ahead := 0.0
		var beside := 0.0
		if way.x != 0:
			ahead = r.position.x - spot.end.x if way.x > 0 else spot.position.x - r.end.x
			beside = maxf(0, maxf(r.position.y - spot.end.y, spot.position.y - r.end.y))
		else:
			# From the edge of the card, not of the row in it.
			var card := Rect2(from.position, from.size)
			ahead = r.position.y - card.end.y if way.y > 0 else card.position.y - r.end.y
			beside = maxf(0, maxf(r.position.x - spot.end.x, spot.position.x - r.end.x))
		# To the side only what stands there, not something above or below it.
		if ahead < -1 or (way.x != 0 and beside > 0):
			continue
		if ahead + beside * 2 < least:
			least = ahead + beside * 2
			best = p
	return best


func press(action: String) -> void:
	if action == "accept" and here():
		_choose(here(), 1)


func does() -> String:
	return here().does() if here() else ""
