class_name RomPage
extends Layer
## All games of one system, with their covers. Only the ones on screen exist
## as tiles, so a thousand games scroll like ten.

signal chosen(game: Game)
signal more(game: Game)
## The button for what the system misses.
signal fix(system: String)
## A game came into view: a chance to fetch its cover.
signal shown(game: Game)

const EDGE := 36.0
const GAP := 18.0
const TOP := 112.0
const NAME_TALL := 36.0
const RING := PocketGrid.RING
## Above the first row, for the ring and its glow.
const ROOM := RING + 10.0

var system := ""

var _library: RomLibrary
var _art: Art
var _games: Array[Game] = []
var _at := 0
var _cols := 6
## The place of a cover, without the name below.
var _tile := Vector2(180, 180)
## Covers are whole, in the shape of the system's boxes.
var _whole := false
var _shape := 1.0
var _cells := {}
var _view := Control.new()
var _strip := Control.new()
## How far a game is that comes from the server, see CloudMark.
var progress_of := func(_g: Game) -> float: return CloudMark.NOT_COMING
## The player is on something outside the games, so none has the ring.
var resting := false:
	set(on):
		resting = on
		_ring.visible = not _games.is_empty() and not on
var _ring := Panel.new()
var _scroll := 0.0
## Where the wheel is taking it.
var _goal := 0.0
var _glide := Glide.new()
var _slide: Tween
var _hop: Tween
var _head: HBoxContainer
## Kept free at the top right, for the status pill.
var _room := 0.0
## Games whose cover came just now: it fades in.
var _fresh := {}
var _down := false
var _dragged := false
var _from := Vector2.ZERO
## Counts how long a finger stays in one place.
var _press := HoldTimer.new()


## `on`: the game to begin at, by its key.
func _init(id: String, library: RomLibrary, art: Art, on := "") -> void:
	super()
	covers = true
	has_pill = true
	system = id
	_library = library
	_art = art
	_games = library.shown(id)
	for i in _games.size():
		if _games[i].key() == on:
			_at = i
	art.loaded.connect(_art_came)
	art.fetching.connect(_on_fetching)
	resized.connect(refresh)
	set_process(false)
	_press.held.connect(_on_hold)
	add_child(_press, false, INTERNAL_MODE_BACK)
	refresh()


func hints() -> Array:
	var out := [["back", "Home"], ["bigger", ""], ["smaller", "Square covers" if _whole else "Whole covers"], ["page_left", ""], ["page_right", "Letter"]]
	if not _games.is_empty():
		out.append_array([["accept", "Look"]] if current() is RommGame else [["options", "More"], ["accept", "Play"]])
	return out


## The games changed: stay on the same one.
func use_library() -> void:
	var was := current()
	_games = _library.shown(system)
	_at = clampi(_at, 0, maxi(0, _games.size() - 1))
	for i in _games.size():
		if was and _is_same(_games[i], was):
			_at = i
	refresh()


## The same game, also after it came from the server or was removed again.
static func _is_same(a: Game, b: Game) -> bool:
	if a is RommGame and not b is RommGame:
		return a.is_same_as(b)
	if b is RommGame and not a is RommGame:
		return b.is_same_as(a)
	return a.key() == b.key()


func current() -> Game:
	return _games[_at] if _at < _games.size() else null


func is_at_top() -> bool:
	return _at < _cols


func rest(on: bool) -> void:
	resting = on


func move(way: Vector2i) -> void:
	var to := _at + way.x + way.y * _cols
	if way.x != 0 and floori(to / float(_cols)) != floori(_at / float(_cols)):
		return
	@warning_ignore("integer_division")
	if way.y > 0 and to >= _games.size() and (_games.size() - 1) / _cols > _at / _cols:
		to = _games.size() - 1
	_go(to)


func press(action: String) -> void:
	match action:
		"accept":
			if current():
				chosen.emit(current())
		"options":
			if current():
				more.emit(current())
		# Menu opens Uchii's menu here too, see main.gd.
		"search":
			if _library.state_of(system)[0] != "ready":
				fix.emit(system)
		"back": closed.emit()
		"page_left": _letter(-1)
		"page_right": _letter(1)
		# As on the home screen, where they change the size of the tiles.
		"bigger", "smaller":
			CoverShape.flip(system)
			refresh()
			ticked.emit()


## To the first game with the next letter, or the one before.
func _letter(way: int) -> void:
	if _games.is_empty():
		return
	var here := _first_letter(_at)
	var to := _at
	while to + way >= 0 and to + way < _games.size() and _first_letter(to) == here:
		to += way
	if way < 0:
		var there := _first_letter(to)
		while to > 0 and _first_letter(to - 1) == there:
			to -= 1
	_go(to)


func _first_letter(i: int) -> String:
	var c := _games[i].title.left(1).to_upper()
	return c if c > "9" else "0"


func _go(to: int) -> void:
	if to < 0 or to >= _games.size() or to == _at:
		return
	_at = to
	if _hop:
		_hop.kill()
	_hop = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var round_ := _pic_box(_at).grow(RING)
	_hop.tween_property(_ring, "position", round_.position, 0.14)
	_hop.tween_property(_ring, "size", round_.size, 0.14)
	if not Mouse.hovering:
		_scroll_to(_wanted(), true)
	_mark_names()
	ticked.emit()


# ---- drawing


func refresh() -> void:
	_empty()
	_cells.clear()
	_view = Control.new()
	_strip = Control.new()
	_ring = Panel.new()
	if size.x <= 0:
		return
	var head := HBoxContainer.new()
	head.set_anchors_preset(PRESET_TOP_WIDE)
	head.offset_left = EDGE
	head.offset_right = -EDGE - _room
	head.offset_top = 24
	head.offset_bottom = 88
	head.add_theme_constant_override("separation", 16)
	add_child(head)
	_head = head
	var pic := Panel.new()
	pic.add_theme_stylebox_override("panel", Look.box(SystemPicture.tint(system), 18))
	pic.custom_minimum_size = Vector2(64, 64)
	var shape := SystemPicture.new(system, false)
	shape.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	pic.add_child(shape)
	head.add_child(pic)
	var title := Look.label(RomSystems.name_of(system), 32, 900)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(title)
	var state := _library.state_of(system)
	if state[0] not in ["ready", "some"]:
		var b := Look.pill([HintButton.new("search", Look.on_accent, Look.c.accent), Look.label(state[1], 18, 900, Look.on_accent)], 46, Look.c.accent, 14, 22)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		on_tap(b, func() -> void: fix.emit(system))
		head.add_child(b)
	var t := _library.tile(system)
	if t.count > 0 or t.away == 0:
		head.add_child(Look.label(t.count_text(), 20, 700, Look.c.muted))
	if t.away > 0:
		var away := HBoxContainer.new()
		away.add_theme_constant_override("separation", 8)
		away.mouse_filter = MOUSE_FILTER_IGNORE
		away.add_child(Look.icon("cloud", 24, Look.c.muted))
		# The title needs the room.
		away.add_child(Look.label(t.away_text() if t.count == 0 else "%d more" % t.away, 20, 700, Look.c.muted))
		head.add_child(away)
	_view.clip_contents = true
	_view.position = Vector2(0, TOP - ROOM)
	_view.size = Vector2(size.x, size.y - TOP - 85 + ROOM)
	_view.gui_input.connect(_touch)
	add_child(_view)
	_strip.mouse_filter = MOUSE_FILTER_IGNORE
	_view.add_child(_strip)
	var was := _whole
	_whole = CoverShape.is_whole(system)
	# Not when a cover comes in: the page would jump about.
	if _whole != was or not _whole:
		_shape = CoverShape.of(system, _games) if _whole else 1.0
	# Each shape gets about as much room as a square.
	_cols = maxi(2, int((size.x - EDGE * 2 + GAP) / (178 * sqrt(_shape) + GAP)))
	var before := _tile
	_tile.x = floorf((size.x - EDGE * 2 - GAP * (_cols - 1)) / _cols)
	_tile.y = floorf(_tile.x / _shape)
	_ring.mouse_filter = MOUSE_FILTER_IGNORE
	_ring.add_theme_stylebox_override("panel", Look.ring(_radius() + RING, true))
	_fit_ring()
	_ring.visible = not _games.is_empty() and not resting
	_strip.add_child(_ring)
	if _games.is_empty():
		var none := Look.label("No games here now", 24, 800, Look.c.muted)
		none.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_view.add_child(none)
	# Under the mouse it stays where it is, or it would run away.
	_scroll_to(clampf(_scroll, 0.0, _max_scroll()) if Mouse.in_use and _tile == before and _is_in_sight() else _wanted(), false)


## At least a part of the chosen game can be seen.
func _is_in_sight() -> bool:
	return not _games.is_empty() and Rect2(0, _scroll, size.x, _view.size.y).intersects(_box(_at))


func _radius() -> float:
	# A box has nearly sharp corners, and something printed in them.
	return minf(minf(_tile.x, _tile.y) * (0.06 if _whole else 0.16), 30.0)


func _pitch() -> Vector2:
	return Vector2(_tile.x + GAP, _tile.y + NAME_TALL + GAP)


func _box(i: int) -> Rect2:
	@warning_ignore("integer_division")
	return Rect2(Vector2(EDGE, ROOM) + Vector2(i % _cols, i / _cols) * _pitch(), _tile)


## Where the picture itself is. A box of another shape stands in the middle of
## its place, on the name.
func _pic_box(i: int) -> Rect2:
	var b := _box(i)
	var t: Texture2D = _cells[i].get_node("Picture").texture if _whole and _cells.has(i) else null
	if t == null:
		return b
	var px := (t.get_size() * minf(b.size.x / t.get_width(), b.size.y / t.get_height())).round()
	return Rect2(b.position + Vector2(roundf((b.size.x - px.x) / 2), b.size.y - px.y), px)


func _fit_ring() -> void:
	if _hop:
		_hop.kill()
	if not _games.is_empty():
		var round_ := _pic_box(_at).grow(RING)
		_ring.position = round_.position
		_ring.size = round_.size


func _fit_picture(i: int) -> void:
	var pic: Control = _cells[i].get_node("Picture")
	var b := _pic_box(i)
	pic.position = b.position - _box(i).position
	pic.size = b.size
	if _cells[i].has_node("Cloud"):
		_cells[i].get_node("Cloud").sit_in(Rect2(pic.position, pic.size))
	if i == _at:
		_fit_ring()


func _max_scroll() -> float:
	return maxf(0.0, ceilf(_games.size() / float(_cols)) * _pitch().y + ROOM - _view.size.y)


## The least movement that keeps the chosen row, and a bit of the next, in view.
func _wanted() -> float:
	var b := _box(_at)
	var peek := _pitch().y * 0.3
	return clampf(clampf(_scroll, b.end.y + NAME_TALL + peek - _view.size.y, b.position.y - ROOM - peek), 0.0, _max_scroll())


## The wheel moves the page, half a row at a time, and not the ring. That goes to
## what is under the mouse then.
func _roll(way: float) -> void:
	var from := _goal if _slide and _slide.is_running() else _scroll
	_goal = clampf(from + way * _pitch().y / 2, 0.0, _max_scroll())
	_scroll_to(_goal, true)
	_slide.tween_callback(func() -> void: get_tree().call_group(Pointer.GROUP, "look"))


func _scroll_to(y: float, smooth: bool) -> void:
	if _slide:
		_slide.kill()
	_glide.speed = 0.0
	if smooth:
		_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide.tween_method(_set_scroll, _scroll, y, 0.18)
	else:
		_set_scroll(y)


func _set_scroll(y: float) -> void:
	_scroll = y
	_strip.position.y = -y
	var from := maxi(0, int((y - ROOM) / _pitch().y)) * _cols
	var to := mini(_games.size(), (int((y + _view.size.y) / _pitch().y) + 1) * _cols)
	for i: int in _cells.keys():
		if i < from or i >= to:
			_cells[i].queue_free()
			_cells.erase(i)
	for i in range(from, to):
		if not _cells.has(i):
			_cell(i)


func _kind() -> String:
	return "whole" if _whole else "tile"


## Makes the tile of a game.
func _cell(i: int) -> void:
	var g := _games[i]
	var b := _box(i)
	var c := Control.new()
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.position = b.position
	c.size = b.size + Vector2(0, NAME_TALL)
	var back := MadeUpCover.new(g, _radius())
	back.size = b.size
	c.add_child(back)
	var pic := RoundedPicture.new(_radius())
	pic.name = "Picture"
	pic.size = b.size
	if g.cover != "" or g.square != "":
		pic.texture = _art.want(_kind(), g)
	back.visible = pic.texture == null
	back.name = "Back"
	c.add_child(pic)
	var name_ := Look.label(g.title, 16, 800, Look.c.text if i == _at else Look.c.muted)
	name_.name = "Name"
	# Before the size: until then a label is never narrower than its text.
	name_.clip_text = true
	name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_.position = Vector2(2, _tile.y + RING)
	name_.size = Vector2(_tile.x - 4, NAME_TALL - RING)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# A made-up cover says it already.
	name_.visible = not back.visible
	c.add_child(name_)
	if g is RommGame:
		var cloud := CloudMark.new(_tile.y)
		cloud.show_value(progress_of.call(g))
		c.add_child(cloud)
	_strip.add_child(c)
	_art.show_loader(c, g, _tile.y)
	_cells[i] = c
	_fit_picture(i)
	shown.emit.call_deferred(g)


func _mark_names() -> void:
	for i: int in _cells:
		_cells[i].get_node("Name").add_theme_color_override("font_color", Look.c.text if i == _at else Look.c.muted)


func _art_came(id: String, texture: Texture2D) -> void:
	if texture == null or not (id.begins_with(_kind() + "/rom:") or id.begins_with(_kind() + "/romm:")):
		return
	for i: int in _cells:
		if _kind() + "/" + _games[i].key() == id:
			var pic: Control = _cells[i].get_node("Picture")
			pic.texture = texture
			_fit_picture(i)
			_cells[i].get_node("Name").visible = true
			_art.show_loader(_cells[i], _games[i], _tile.y)
			if _fresh.erase(_games[i].key()):
				pic.modulate.a = 0.0
				var t := pic.create_tween()
				t.tween_property(pic, "modulate:a", 1.0, 0.3)
				t.tween_callback(_cells[i].get_node("Back").hide)
			else:
				_cells[i].get_node("Back").visible = false


func is_showing(g: Game) -> bool:
	return _cells.keys().any(func(i: int) -> bool: return _games[i] == g)


## What comes from the server got further.
func show_progress() -> void:
	for i: int in _cells:
		if _cells[i].has_node("Cloud"):
			_cells[i].get_node("Cloud").show_value(progress_of.call(_games[i]))


## `g` has a cover now, or another one.
func refresh_game(g: Game) -> void:
	# After another look at the library these are other objects.
	for one in _games:
		if one.key() == g.key():
			one.cover = g.cover
	for i: int in _cells:
		if _games[i].key() == g.key():
			_fresh[g.key()] = true
			var t := _art.want(_kind(), _games[i])
			if t:
				_art_came(_kind() + "/" + g.key(), t)


## Leaves `wide` free for the status pill.
func leave_room(wide: float) -> void:
	_room = wide
	if is_instance_valid(_head):
		_head.offset_right = -EDGE - wide


func _on_fetching(key: String, _on: bool) -> void:
	for i: int in _cells:
		if _games[i].key() == key:
			_art.show_loader(_cells[i], _games[i], _tile.y)


# ---- touch: drag to scroll, tap to choose, tap again to play, hold for more.
# The mouse chooses where it goes, so one click plays.


func _touch(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = true
			_from = e.position
			# Caught while it rolled: that was to stop it, not to choose.
			_dragged = _glide.catch_at(e.position.y)
			if not _dragged:
				_press.begin()
		else:
			_press.stop()
			var rolls := _glide.let_go() and _dragged
			if not rolls:
				# Or the next tap would only seem to stop it.
				_glide.speed = 0.0
			if _down and not _dragged:
				_tap(e.position)
			_down = false
			set_process(rolls)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_roll(-e.factor if e.button_index == MOUSE_BUTTON_WHEEL_UP else e.factor)
	elif Mouse.is_over(e):
		_hover(_game_at(e.position))
	elif e is InputEventMouseMotion and _down:
		_glide.follow(e.position.y)
		if not _dragged and e.position.distance_to(_from) <= 14.0:
			return
		_dragged = true
		_press.stop()
		if _slide:
			_slide.kill()
		_set_scroll(clampf(_scroll - e.relative.y, 0.0, _max_scroll()))


## A flick rolls on for a moment.
func _process(delta: float) -> void:
	var next := _scroll + _glide.step(delta)
	_set_scroll(clampf(next, 0.0, _max_scroll()))
	if _scroll != next:
		_glide.speed = 0.0
	if _glide.speed == 0.0:
		set_process(false)


func _game_at(at: Vector2) -> int:
	for i: int in _cells:
		if _box(i).grow_individual(0, 0, 0, NAME_TALL).has_point(at + Vector2(0, _scroll)):
			return i
	return -1


func _hover(i: int) -> void:
	if i >= 0 and i != _at:
		Mouse.hover(_go.bind(i))
	elif i >= 0 and resting:
		# Back from the status pill to the same game.
		Mouse.hover(ticked.emit)


func _tap(at: Vector2) -> void:
	var i := _game_at(at)
	if i >= 0 and Mouse.in_use:
		_hover(i)
	if i >= 0 and i == _at:
		chosen.emit(_games[i])
	elif i >= 0:
		_go(i)


func _on_hold() -> void:
	var i := _game_at(_from)
	if not _down or _dragged or i < 0:
		return
	_down = false
	_go(i)
	more.emit(_games[i])


## Shows while there is no real cover: the title on the system's colour.
class MadeUpCover:
	extends Panel


	func _init(g: Game, radius: float) -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", Look.box(SystemPicture.tint(g.system), radius))
		var shape := SystemPicture.new(g.system, false)
		# Beside the cloud, if there is one, on a narrow cover too.
		var aside := 0.4 if g is RommGame else 0.0
		shape.anchor_left = 0.5 - aside
		shape.anchor_top = 0.5
		shape.anchor_right = 1.0 - aside
		shape.anchor_bottom = 1.0
		shape.modulate.a = 0.35
		add_child(shape)
		var title := Look.label(g.title, 18, 900)
		title.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.clip_text = true
		title.max_lines_visible = 4
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		# Last, as with the names under covers.
		title.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 14)
		add_child(title)
