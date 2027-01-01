class_name PocketGrid
extends Control
## The home screen's tiles: games, widgets and empty slots, in rows that run
## sideways.

signal moved
signal chosen
## A finger or the mouse was kept on something.
signal kept
## What was in hand is let go.
signal put_down

const GAP := 20.0
const EDGE := 36.0
const RING := 10.0
## This close to the side, something dragged there scrolls the grid.
const SIDE := 90.0
const SLIDE := 0.16
const WHEEL := {MOUSE_BUTTON_WHEEL_UP: -1, MOUSE_BUTTON_WHEEL_DOWN: 1, MOUSE_BUTTON_WHEEL_LEFT: -1, MOUSE_BUTTON_WHEEL_RIGHT: 1}

var art: Art
var games: Array[Game] = []
var widgets: Array[HomeWidget] = []
var facts := WidgetFacts.new()
var now := Time.get_datetime_dict_from_system()
var rows := 2
var places := HomePlaces.new()
## The keys of games that are hidden, and keep their places.
var hidden_keys: Array = []
## One of GameSort.ALL, or "own" for the places above.
var sort_by := GameSort.OWN
var sort_flipped := false
## The widget being moved, or the key of the game, if any.
var held: Variant = null
var layout := HomeLayout.new()

var _cell := Vector2i.ZERO
var _tile := 122.0
## Between columns: a little over GAP when all fit, to fill the width exactly.
var _gap_x := GAP
var _fit := 1
var _scroll := 0.0
## Where the wheel is taking it.
var _goal := 0.0
## What is on screen, by its place in `layout.spots`.
var _tiles := {}
## The player is on something outside the grid, so no tile has the ring.
var resting := false:
	set(on):
		resting = on
		_ring.visible = spot() != null and not on
var _ring := Panel.new()
var _plus := Look.icon("plus", 40)
var _strip := Control.new()
var _slide: Tween
var _hop: Tween
var _down := false
var _dragged := false
var _from := Vector2.ZERO
## Counts how long a finger stays in one place.
var _press := HoldTimer.new()
## Something hangs on the finger: where that is, and where it took hold of it.
var _hangs := false
var _finger := Vector2.ZERO
var _grip := Vector2.ZERO
var _glide := Glide.new()


func _init(loader: Art) -> void:
	art = loader
	_strip.mouse_filter = MOUSE_FILTER_IGNORE
	_ring.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_strip)
	_strip.add_child(_ring)
	_plus.z_index = 1
	_strip.add_child(_plus)
	art.loaded.connect(_art_came)
	art.fetching.connect(_on_fetching)
	_press.held.connect(_on_hold)
	add_child(_press)
	set_process(false)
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
		# The last one may just have been removed.
		HomeLayout.WIDGET: return widgets[s.n] if s.n < widgets.size() else _cell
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


func _arranged(at: Dictionary, flow: Array[int]) -> HomeLayout:
	return HomeLayout.arrange(_keys(), widgets, rows, _fit, at, flow, held if held is HomeWidget else null, hidden_keys + places.expected(rows))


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
	var was := _pitch()
	_tile = maxf(8.0, floorf((size.y - GAP * (rows - 1) - RING * 2) / rows))
	_fit = maxi(1, int((size.x - EDGE * 2 + GAP) / (_tile + GAP)))
	var own := places.of(rows)
	var flow: Array[int] = []
	if sort_by != GameSort.OWN:
		own = {}
		flow = GameSort.order(games, sort_by, sort_flipped)
	elif own.is_empty():
		flow = places.order(_keys())
	layout = _arranged(own, flow)
	if held != null:
		key = held
	_gap_x = (size.x - EDGE * 2 - _fit * _tile) / maxi(1, _fit - 1) if layout.cols == _fit else GAP
	focus(key)
	for t: Control in _tiles.values():
		t.queue_free()
	_tiles.clear()
	recolour()
	_ring.visible = spot() != null and not resting
	_ring.z_index = 1 if held != null else 0
	if spot():
		var r := _box(spot()).grow(RING)
		_ring.position = r.position
		_ring.size = r.size
	_show_plus()
	# Under the mouse it stays where it is, or it would run away.
	_scroll_to(clampf(_scroll, 0.0, _max_scroll()) if Mouse.in_use and held == null and _pitch() == was and _is_in_sight() else _wanted_scroll(), false)


## Draws the ring in the accent colour of now.
func recolour() -> void:
	_ring.add_theme_stylebox_override("panel", Look.ring(_radius() + RING))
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
	if not Mouse.hovering:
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


## What is held trades places with what is next to it.
func shift(way: Vector2i) -> bool:
	return _apply(layout.step_aside(spot(), way))


## What is held trades places with what is at `to`.
func carry(to: Vector2i) -> bool:
	var s := spot()
	var there := layout.at(to)
	if there and there.rect.size == s.rect.size:
		to = there.rect.position
	to.y = clampi(to.y, 0, rows - s.rect.size.y)
	if _apply(layout.into(s, to)):
		return true
	# Something larger is in the way: as far as it goes, step by step.
	var gone := false
	while _step_to(to):
		gone = true
	return gone


## One step closer to `to`, unless that would lead past it.
func _step_to(to: Vector2i) -> bool:
	var here := spot().rect.position
	for way: Vector2i in [Vector2i(signi(to.x - here.x), 0), Vector2i(0, signi(to.y - here.y))]:
		if way == Vector2i.ZERO:
			continue
		var moves := layout.step_aside(spot(), way)
		var next: Vector2i = moves.get(layout.spots.find(spot()), here)
		if _away(next, to) < _away(here, to) and _apply(moves):
			return true
	return false


static func _away(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Puts everything in `moves`, as HomeLayout gives it, in its new cell.
func _apply(moves: Dictionary) -> bool:
	if moves.is_empty():
		return false
	var s := spot()
	var to: Vector2i = moves[layout.spots.find(s)]
	# One place past the last thing is far enough.
	if to.x > maxi(_fit - s.rect.size.x, layout.end_without(s)):
		return false
	var now_at := places_now()
	for i: int in moves:
		var one := layout.spots[i]
		if one.kind == HomeLayout.WIDGET:
			widgets[one.n].cells[rows] = moves[i]
		elif one.kind == HomeLayout.GAME:
			now_at[games[one.n].key()] = moves[i]
	if sort_by == GameSort.OWN:
		places.keep(rows, now_at)
	_rebuild_softly()
	return true


## The same as `rebuild`, but what moved slides to its new place.
func _rebuild_softly() -> void:
	var was := {}
	for i: int in _tiles:
		was[_name_of(i)] = _tiles[i].position
	var ring := Rect2(_ring.position, _ring.size)
	var scroll := _scroll
	rebuild()
	if _hop:
		_hop.kill()
	_hop = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var wanted := _scroll
	_set_scroll(minf(scroll, _max_scroll()))
	if not _hangs:
		_scroll_to(wanted, true)
	for i: int in _tiles:
		var from: Variant = was.get(_name_of(i))
		if from != null and from != _tiles[i].position and not (_hangs and _is_held(layout.spots[i])):
			_hop.tween_property(_tiles[i], "position", _tiles[i].position, SLIDE).from(from)
	if _hangs:
		_follow_finger()
	else:
		_hop.tween_property(_ring, "position", _ring.position, SLIDE).from(ring.position)
		_hop.tween_property(_ring, "size", _ring.size, SLIDE).from(ring.size)


func _name_of(i: int) -> Variant:
	var s := layout.spots[i]
	match s.kind:
		HomeLayout.GAME: return games[s.n].key()
		HomeLayout.WIDGET: return widgets[s.n]
	return s.rect.position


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


## At least a part of the chosen tile can be seen.
func _is_in_sight() -> bool:
	return spot() != null and Rect2(_scroll, 0, size.x, size.y).intersects(_box(spot()))


## The wheel moves the tiles, a column at a time, and not the ring. That goes to
## what is under the mouse then.
func _roll(by: float) -> void:
	var from := _goal if _slide and _slide.is_running() else _scroll
	_goal = clampf(from + by * _pitch().x, 0.0, _max_scroll())
	_scroll_to(_goal, true)
	_slide.tween_callback(func() -> void: get_tree().call_group(Pointer.GROUP, "look"))


func _scroll_to(x: float, smooth: bool) -> void:
	_glide.speed = 0.0
	if _slide:
		_slide.kill()
	if smooth:
		_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide.tween_method(_set_scroll, _scroll, x, 0.2)
	else:
		_set_scroll(x)


func _set_scroll(x: float) -> void:
	_scroll = x
	# By whole pixels of the screen, so that nothing on it blurs, and a widget
	# with small squares needs no drawing again.
	var k := get_viewport_transform().get_scale().x if is_inside_tree() else 1.0
	_strip.position.x = -roundf(x * k) / k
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
		HomeLayout.GAME: t = _system_tile(games[s.n], r.size) if games[s.n].is_system() and games[s.n].square == "" else _game_tile(games[s.n], r.size)
		HomeLayout.WIDGET: t = PocketWidget.new(widgets[s.n], rows, r.size, _radius(), facts, art, now)
		_: t = _slot_tile()
	t.position = r.position
	t.size = r.size
	if held != null and _is_held(s):
		t.z_index = 2
	elif held != null:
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


func _system_tile(g: Game, px: Vector2) -> Control:
	var back := Panel.new()
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(SystemPicture.tint(g.id), _radius(), 8))
	var pic := SystemPicture.new(g.id, true, g.count_text())
	pic.size = px
	back.add_child(pic)
	return back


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
	if g.store == "rom" and pic.texture == null:
		var made_up := RomPage.MadeUpCover.new(g, _radius())
		made_up.size = back.size
		back.add_child(made_up)
	back.add_child(pic)
	art.show_loader(back, g, px.y)
	return back


func _on_fetching(key: String, _on: bool) -> void:
	for i: int in _tiles:
		var s := layout.spots[i]
		if s.kind == HomeLayout.GAME and games[s.n].key() == key and _tiles[i].has_node("Picture"):
			art.show_loader(_tiles[i], games[s.n], _tile)


func _art_came(id: String, texture: Texture2D) -> void:
	if texture == null or not id.begins_with("tile/"):
		return
	for i: int in _tiles:
		var s := layout.spots[i]
		if s.kind == HomeLayout.GAME and "tile/" + games[s.n].key() == id:
			_tiles[i].get_node("Picture").texture = texture
			_tiles[i].get_node("Name").visible = false
			art.show_loader(_tiles[i], games[s.n], _tile)


func refresh(g: Game) -> void:
	for i: int in _tiles:
		var s := layout.spots[i]
		if s.kind == HomeLayout.GAME and games[s.n] == g and _tiles[i].has_node("Picture"):
			_tiles[i].get_node("Picture").texture = art.want("tile", g)


## Touch: drag to scroll, tap to choose, tap again to play. Hold for the menu.
## The mouse does the same, but it chooses where it goes, so one click plays.
## What is being moved can be dragged, or tap where it belongs.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			_down = true
			_dragged = false
			_from = e.position
			_finger = e.position
			if _glide.catch_at(e.position.x):
				# That was to stop it, not to choose what was under the finger.
				_dragged = true
			elif held == null:
				_press.begin()
			elif _is_on_held(e.position):
				_hang()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			let_go()
		elif held == null and e.pressed and WHEEL.has(e.button_index):
			_roll(WHEEL[e.button_index] * e.factor)
	elif Mouse.is_over(e):
		_hover(e.position)
	elif e is InputEventMouseMotion and _down:
		_finger = e.position
		_glide.follow(e.position.x)
		if not _dragged and _finger.distance_to(_from) <= 14.0:
			return
		if _hangs:
			_dragged = true
			_drag()
		else:
			# Up and down too: that is no tap, and no finger that rests.
			_dragged = true
			_press.stop()
			if _slide:
				_slide.kill()
			_set_scroll(clampf(_scroll - e.relative.x, 0.0, _max_scroll()))


## Another window has the finger now and will not say when it lets go.
func cancel_press() -> void:
	_press.stop()
	_down = false
	_glide.speed = 0.0
	if _hangs:
		_hangs = false
		set_process(false)
		put_down.emit()


## The finger is gone.
func let_go() -> void:
	_press.stop()
	var tapped := _down and not _dragged
	var rolls := _glide.let_go() and _down and _dragged and not _hangs
	if not rolls:
		_glide.speed = 0.0
	_down = false
	set_process(rolls)
	if _hangs:
		# Dragged there, or tapped while in hand: that is where it stays.
		_hangs = false
		put_down.emit()
	elif tapped:
		_tap(_from)


func _cell_at(at: Vector2) -> Vector2i:
	return Vector2i(((at + Vector2(_scroll - EDGE, -RING)) / _pitch()).floor())


func _is_on_held(at: Vector2) -> bool:
	return spot() != null and _is_held(spot()) and _box(spot()).has_point(at + Vector2(_scroll, 0))


func _on_hold() -> void:
	var cell := _cell_at(_from)
	var s := layout.at(cell)
	if not _down or _dragged or held != null or s == null or s.kind == HomeLayout.SLOT or not _box(s).has_point(_from + Vector2(_scroll, 0)):
		return
	# What opens now has nothing to do with where the finger goes next.
	_down = false
	go(cell)
	kept.emit()


## What is held hangs on the finger from now on.
func _hang() -> void:
	_hangs = true
	_grip = _finger + Vector2(_scroll, 0) - _box(spot()).position
	set_process(true)


## Rolls on after a flick. With something in hand, the grid scrolls along near
## the sides.
func _process(delta: float) -> void:
	if not _hangs:
		if _glide.speed == 0.0:
			set_process(false)
			return
		var next := _scroll + _glide.step(delta)
		_set_scroll(clampf(next, 0.0, _max_scroll()))
		if _scroll != next:
			_glide.speed = 0.0
		return
	if not _dragged:
		return
	var by := 0.0
	if _finger.x < SIDE:
		by = _finger.x - SIDE
	elif _finger.x > size.x - SIDE:
		by = _finger.x - size.x + SIDE
	var to := clampf(_scroll + clampf(by / SIDE, -1.0, 1.0) * 900.0 * delta, 0.0, _max_scroll())
	if to != _scroll:
		_set_scroll(to)
		_drag()


func _drag() -> void:
	if _slide:
		_slide.kill()
	var middle := _finger - _grip + (_pitch() - Vector2(_gap_x, GAP)) / 2
	var to := _cell_at(middle)
	to = Vector2i(maxi(0, to.x), clampi(to.y, 0, rows - spot().rect.size.y))
	var changed := false
	while _step_to(to):
		changed = true
	_follow_finger()
	if changed:
		moved.emit()


func _follow_finger() -> void:
	var at := _finger - _grip + Vector2(_scroll, 0)
	for i: int in _tiles:
		if _is_held(layout.spots[i]):
			_tiles[i].position = at
	_ring.position = at - Vector2.ONE * RING


func _hover(at: Vector2) -> void:
	var cell := _cell_at(at)
	var s := layout.at(cell)
	if held != null or s == null or not _box(s).has_point(at + Vector2(_scroll, 0)):
		return
	if s != spot():
		Mouse.hover(go.bind(cell))
	elif resting:
		# Back from the status pill to the same tile.
		Mouse.hover(moved.emit)


func _tap(at: Vector2) -> void:
	var cell := _cell_at(at)
	var s := layout.at(cell)
	if held != null:
		if carry(cell):
			moved.emit()
			put_down.emit()
		return
	if s == null or not _box(s).has_point(at + Vector2(_scroll, 0)):
		return
	if s != spot():
		if not Mouse.in_use:
			go(cell)
			return
		Mouse.hover(go.bind(cell))
	chosen.emit()
