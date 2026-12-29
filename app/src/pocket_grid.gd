class_name PocketGrid
extends Control
## The home screen's tiles: games, widgets and empty slots, in rows that run
## sideways.

signal moved
signal chosen

const GAP := 20.0
const EDGE := 36.0
const RING := 10.0

var art: Art
var games: Array[Game] = []
var widgets: Array[HomeWidget] = []
var facts := WidgetFacts.new()
var now := Time.get_datetime_dict_from_system()
var rows := 2
var places := HomePlaces.new()
## The widget being moved, or the key of the game, if any.
var held: Variant = null
## Where a held game is.
var held_at := Vector2i.ZERO
var layout := HomeLayout.new()

var _cell := Vector2i.ZERO
var _tile := 122.0
## Between columns: a little over GAP when all fit, to fill the width exactly.
var _gap_x := GAP
var _fit := 1
var _scroll := 0.0
## What is on screen, by its place in `layout.spots`.
var _tiles := {}
var _ring := Panel.new()
var _plus := Look.icon("plus", 40)
var _strip := Control.new()
var _slide: Tween
var _hop: Tween
var _down := false
var _dragged := false
var _from := Vector2.ZERO


func _init(loader: Art) -> void:
	art = loader
	_strip.mouse_filter = MOUSE_FILTER_IGNORE
	_ring.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_strip)
	_strip.add_child(_ring)
	_plus.z_index = 1
	_strip.add_child(_plus)
	art.loaded.connect(_art_came)
	resized.connect(rebuild)


## What the player is on.
func spot() -> HomeLayout.Spot:
	return layout.at(_cell)


## The same, in a form that outlives a new layout.
func focus_key() -> Variant:
	var s := spot()
	if s == null:
		return null
	match s.kind:
		HomeLayout.GAME: return games[s.n].key()
		HomeLayout.WIDGET: return widgets[s.n]
	return _cell


func focus(key: Variant) -> void:
	var s: HomeLayout.Spot
	if key is HomeWidget:
		s = layout.find(HomeLayout.WIDGET, widgets.find(key))
	elif key is Vector2i:
		s = layout.at(key)
	elif key is String:
		for i in games.size():
			if games[i].key() == key:
				s = layout.find(HomeLayout.GAME, i)
	if s == null:
		s = layout.find(HomeLayout.GAME, 0)
	if s:
		_cell = key if key is Vector2i else s.rect.position


func _keys() -> Array[String]:
	var out: Array[String] = []
	out.assign(games.map(func(g: Game) -> String: return g.key()))
	return out


func _arranged(at: Dictionary, flow: Array[int], first: Variant = null) -> HomeLayout:
	return HomeLayout.arrange(_keys(), widgets, rows, _fit, at, flow, first, held_at)


## The cell of every game as it is now.
func places_now(l := layout) -> Dictionary:
	var out := {}
	for s in l.spots:
		if s.kind == HomeLayout.GAME:
			out[games[s.n].key()] = s.rect.position
	return out


## The same, had the games flowed round the widgets in this order.
func places_for(order: Array[int]) -> Dictionary:
	return places_now(_arranged({}, order))


## Makes each widget's place the one it has now, pushed aside or not.
func settle_widgets() -> void:
	for n in widgets.size():
		widgets[n].cells[rows] = layout.find(HomeLayout.WIDGET, n).rect.position


## Lays everything out again and stays on the same thing.
func rebuild() -> void:
	var key: Variant = focus_key()
	_tile = maxf(8.0, floorf((size.y - GAP * (rows - 1) - RING * 2) / rows))
	_fit = maxi(1, int((size.x - EDGE * 2 + GAP) / (_tile + GAP)))
	var own := places.of(rows)
	var flow: Array[int] = []
	if own.is_empty():
		flow = places.order(_keys())
	layout = _arranged(own, flow, held)
	if held != null:
		key = held
	_gap_x = (size.x - EDGE * 2 - _fit * _tile) / maxi(1, _fit - 1) if layout.cols == _fit else GAP
	focus(key)
	for t: Control in _tiles.values():
		t.queue_free()
	_tiles.clear()
	recolour()
	_ring.visible = spot() != null
	if spot():
		var r := _box(spot()).grow(RING)
		_ring.position = r.position
		_ring.size = r.size
	_show_plus()
	_scroll_to(_wanted_scroll(), false)


## Draws the ring in the accent colour of now.
func recolour() -> void:
	var ring := Look.box(Look.c.panel, _radius() + RING)
	ring.border_color = Look.c.accent
	ring.set_border_width_all(6)
	# A pale colour gets a thin deeper edge instead of a glow.
	var pale: bool = Look.c.line != Look.c.accent
	ring.shadow_color = Look.c.line if pale else Color(Look.c.accent, 0.35)
	ring.shadow_size = 3 if pale else 10
	_ring.add_theme_stylebox_override("panel", ring)
	_plus.modulate = Look.c.line
	# The bars and clock hands in the widgets.
	propagate_call("queue_redraw")
	propagate_call("tint_play_sign")


func go(to: Vector2i) -> bool:
	if to == _cell or layout.at(to) == null:
		return false
	_cell = to
	if _hop:
		_hop.kill()
	var r := _box(spot()).grow(RING)
	_hop = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hop.tween_property(_ring, "position", r.position, 0.16)
	_hop.tween_property(_ring, "size", r.size, 0.16)
	_show_plus()
	_scroll_to(_wanted_scroll(), true)
	moved.emit()
	return true


func move(way: Vector2i) -> bool:
	return go(layout.step(_cell, way))


## A screenful to the left or right.
func page(way: int) -> bool:
	return go(Vector2i(clampi(_cell.x + way * _fit, 0, maxi(0, layout.cols - 1)), _cell.y))


func _is_held(s: HomeLayout.Spot) -> bool:
	if held is HomeWidget:
		return s.kind == HomeLayout.WIDGET and widgets[s.n] == held
	return held is String and s.kind == HomeLayout.GAME and games[s.n].key() == held


## Moves what is held one cell; the rest makes way. A game hops over widgets.
func shift(way: Vector2i) -> bool:
	var to := spot().rect.position + way
	while held is String and layout.at(to) and layout.at(to).kind == HomeLayout.WIDGET:
		to += way
	return carry(to)


func carry(to: Vector2i) -> bool:
	var here := spot()
	var size_ := here.rect.size
	# One place past the last thing is far enough.
	to.x = clampi(to.x, 0, maxi(_fit - size_.x, layout.end_without(here)))
	to.y = clampi(to.y, 0, rows - size_.y)
	var there := layout.at(to)
	if to == here.rect.position or (held is String and there and there.kind == HomeLayout.WIDGET):
		return false
	if held is String:
		held_at = to
	else:
		held.cells[rows] = to
	rebuild()
	return true


## Shows the new time.
func tick(time: Dictionary) -> void:
	now = time
	for t: Control in _tiles.values():
		if t is PocketWidget:
			t.tick(now)


func _show_plus() -> void:
	var s := spot()
	_plus.visible = s != null and s.kind == HomeLayout.SLOT
	if _plus.visible:
		_plus.modulate = Look.c.line
		_plus.size = Vector2.ONE * minf(40, _tile * 0.4)
		_plus.position = _box(s).get_center() - _plus.size / 2


func _pitch() -> Vector2:
	return Vector2(_tile + _gap_x, _tile + GAP)


func _radius() -> float:
	return minf(_tile * 0.28, 52.0)


func _box(s: HomeLayout.Spot) -> Rect2:
	return Rect2(Vector2(EDGE, RING) + Vector2(s.rect.position) * _pitch(), Vector2(s.rect.size) * _pitch() - Vector2(_gap_x, GAP))


func _max_scroll() -> float:
	return maxf(0.0, layout.cols * _pitch().x - _gap_x + EDGE * 2 - size.x)


## The least movement that keeps the chosen tile, and a bit of the next one, in view.
func _wanted_scroll() -> float:
	if spot() == null:
		return 0.0
	var r := _box(spot())
	var peek := _tile * 0.6 + GAP
	return clampf(clampf(_scroll, r.end.x + peek - size.x, r.position.x - peek), 0.0, _max_scroll())


func _scroll_to(x: float, smooth: bool) -> void:
	if _slide:
		_slide.kill()
	if smooth:
		_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide.tween_method(_set_scroll, _scroll, x, 0.2)
	else:
		_set_scroll(x)


func _set_scroll(x: float) -> void:
	_scroll = x
	_strip.position.x = -x
	var seen := {}
	for col in range(maxi(0, int((x - EDGE) / _pitch().x) - 1), mini(layout.cols, int((x + size.x) / _pitch().x) + 2)):
		for row in rows:
			seen[layout.index_at(Vector2i(col, row))] = true
	for i: int in _tiles.keys():
		if not seen.has(i):
			_tiles[i].queue_free()
			_tiles.erase(i)
	for i: int in seen:
		if not _tiles.has(i):
			_tiles[i] = _new_tile(layout.spots[i])


func _new_tile(s: HomeLayout.Spot) -> Control:
	var r := _box(s)
	var t: Control
	match s.kind:
		HomeLayout.GAME: t = _game_tile(games[s.n], r.size)
		HomeLayout.WIDGET: t = PocketWidget.new(widgets[s.n], rows, r.size, _radius(), facts, art, now)
		_: t = _slot_tile()
	t.position = r.position
	t.size = r.size
	if held != null and not _is_held(s):
		t.modulate.a = 0.5
	_strip.add_child(t)
	return t


func _slot_tile() -> Control:
	var p := Panel.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var b := Look.box(Color(Look.c.well, 0.45), _radius())
	b.border_color = Look.c.well
	b.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", b)
	return p


func _game_tile(g: Game, px: Vector2) -> Control:
	var back := Panel.new()
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(Look.c.panel, _radius(), 8))
	back.size = px
	var name_plate := Look.label(g.title, 16 if rows > 1 else 26, 800)
	name_plate.name = "Name"
	name_plate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_plate.clip_text = true
	name_plate.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_plate.position = Vector2.ONE * 12
	name_plate.size = back.size - Vector2.ONE * 24
	back.add_child(name_plate)
	var pic := RoundedPicture.new(_radius(), 5.0, Look.c.panel)
	pic.name = "Picture"
	pic.size = back.size
	pic.texture = art.want("tile", g)
	name_plate.visible = pic.texture == null
	back.add_child(pic)
	return back


func _art_came(id: String, texture: Texture2D) -> void:
	if texture == null or not id.begins_with("tile/"):
		return
	for i: int in _tiles:
		var s := layout.spots[i]
		if s.kind == HomeLayout.GAME and "tile/" + games[s.n].key() == id:
			_tiles[i].get_node("Picture").texture = texture
			_tiles[i].get_node("Name").visible = false


func refresh(g: Game) -> void:
	for i: int in _tiles:
		var s := layout.spots[i]
		if s.kind == HomeLayout.GAME and games[s.n] == g:
			_tiles[i].get_node("Picture").texture = art.want("tile", g)


## Touch and mouse: drag to scroll, tap to choose, tap again to play.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			_down = true
			_dragged = false
			_from = e.position
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if _down and not _dragged:
				_tap(e.position)
			_down = false
		elif held == null and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			move(Vector2i.LEFT if e.button_index == MOUSE_BUTTON_WHEEL_UP else Vector2i.RIGHT)
	elif e is InputEventMouseMotion and _down:
		if _dragged or absf(e.position.x - _from.x) > 14.0:
			_dragged = true
			if _slide:
				_slide.kill()
			_set_scroll(clampf(_scroll - e.relative.x, 0.0, _max_scroll()))


func _tap(at: Vector2) -> void:
	var cell := Vector2i(((at + Vector2(_scroll - EDGE, -RING)) / _pitch()).floor())
	var s := layout.at(cell)
	if held != null:
		if carry(cell):
			moved.emit()
		return
	if s == null or not _box(s).has_point(at + Vector2(_scroll, 0)):
		return
	if s == spot():
		chosen.emit()
	else:
		go(cell)
