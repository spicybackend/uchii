class_name GamesPage
extends Layer
## A long list in detail, laid out like the settings: groups on the left, the
## rows of one on the right, and a line about the row the player is on below.
## What is in it comes from a GameShelf.
##
## Right goes from the groups into the rows, left goes back, and LB and RB go to
## another group from anywhere.

## The player wants the menu of this game.
signal chosen(game: Game)
## And the one for all games that are in the list now.
signal all_chosen(games: Array[Game])
## Something opens over this page.
signal opens(layer: Layer)
## These came into sight.
signal seen(games: Array)
## The list changed by itself, and with it what the buttons do.
signal moved_on

const EDGE := SettingsPage.EDGE
const TOP := SettingsPage.TOP
const BELOW := SettingsPage.BELOW
const GROUPS := SettingsPage.GROUPS
const BETWEEN := SettingsPage.BETWEEN
const PAD := SettingsPage.PAD
const FOOT := SettingsPage.FOOT
## The row with search, filter and order.
const TOOLS := 46.0
## Holding a direction goes faster after so many steps, or the end of a few
## thousand games is minutes away.
const FASTER := {12: 2, 30: 5, 60: 12}

## Where the player was in each of these lists, while Uchii runs: the group,
## the game, and the order.
static var last := {}

var shelf: GameShelf
var filter := GameShelf.EVERY
var sort := GameShelf.BY_NAME
var text := ""
## The games in the list now.
var shown: Array[Game] = []

var _filters := []
var _learned: Array[Game] = []
var _art: Art
var _groups: Array[GameShelf.Group] = []
var _group := GameShelf.ALL
var _inside := false
var _resting := false
var _searching := false
var _room := 0.0
var _steps := 0
var _frame := Control.new()
var _left := GroupList.new()
var _list := LongList.new()
var _title: Label
var _says: Label
var _tools: HBoxContainer
var _none: Label
var _rest := Timer.new()
var _is_stale := false


func _init(shelf_: GameShelf, art: Art) -> void:
	super()
	covers = true
	has_pill = true
	shelf = shelf_
	_art = art
	var was: Dictionary = last.get(shelf.id, {})
	_group = was.get("group", GameShelf.ALL)
	sort = was.get("sort", GameShelf.BY_NAME)
	_frame.set_anchors_preset(PRESET_FULL_RECT)
	_frame.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_frame)
	add_child(_left)
	add_child(_list)
	_list.row_of = func(i: int) -> ListRow: return shelf.row(shown[i], _group)
	_list.picture_of = _picture_of
	_list.picked.connect(_tapped)
	_list.entered.connect(_over_row)
	_left.picked.connect(_group_tapped)
	_left.entered.connect(_over_group)
	_rest.one_shot = true
	_rest.wait_time = SettingsPage.RESTS
	_rest.timeout.connect(func() -> void: get_tree().call_group(Pointer.GROUP, "look"))
	add_child(_rest)
	art.loaded.connect(_art_came)
	shelf.changed.connect(_later)
	shelf.told.connect(show_progress)
	resized.connect(refresh)


func _ready() -> void:
	shelf.reload()
	_learn()
	_look_up(last.get(shelf.id, {}).get("game", ""))
	refresh()
	shelf.opened(_group)


func _exit_tree() -> void:
	_note()
	shelf.closed()
	GameSearch.forget()


# ---- what the player does


func current() -> Game:
	return shown[_list.at] if _list.at < shown.size() else null


func hints() -> Array:
	var out := [["page_left", ""], ["page_right", "Other group"]] if _groups.size() > 1 else []
	if shelf.for_all(shown.size()) != "":
		out.append(["options", shelf.for_all(shown.size())])
	out.append(["back", "Clear search" if text != "" else "Back" if _inside else "Close"])
	if not _inside and not shown.is_empty():
		out.append(["accept", "Choose"])
	elif current() and _inside:
		out.append(["accept", "Open"])
	return out


func is_at_top() -> bool:
	return _list.at == 0 if _inside else _at() == 0


func rest(on: bool) -> void:
	_resting = on
	_mark()


func move(way: Vector2i) -> void:
	_steps = _steps + 1 if Pad.repeats else 0
	if way.y != 0:
		if _inside:
			var by := 1
			for n: int in FASTER:
				by = FASTER[n] if _steps >= n else by
			if _list.step(way.y * by):
				_mark()
				ticked.emit()
		elif _at() + way.y in range(_groups.size()):
			_to_group(_at() + way.y)
	elif not Pad.repeats and _inside != (way.x > 0):
		_enter(way.x > 0)


func press(action: String) -> void:
	match action:
		"menu": closed.emit()
		"back":
			if text != "":
				search("")
			elif _inside:
				_enter(false)
			else:
				closed.emit()
		"accept":
			if not _inside:
				_enter(true)
			elif current():
				chosen.emit(current())
		"options":
			if shelf.for_all(shown.size()) != "":
				all_chosen.emit(shown.duplicate())
		"search": _open_search(text)
		"smaller": _next_filter()
		"bigger": _next_sort()
		"page_left": _to_group(posmod(_at() - 1, _groups.size()))
		"page_right": _to_group(posmod(_at() + 1, _groups.size()))


## A letter on a keyboard starts the search.
func typed(letter: String) -> bool:
	_open_search(text + letter.to_lower())
	return true


func _open_search(with: String) -> void:
	var s := ListSearch.new(with)
	_searching = true
	s.typing.connect(search)
	s.closed.connect(func() -> void:
		_searching = false
		_inside = not shown.is_empty()
		refresh())
	var on := current().key() if current() and with == text else ""
	text = with
	_look_up(on)
	refresh()
	_list.reveal_here(false)
	opens.emit(s)


func search(for_: String) -> void:
	text = for_
	var on := current()
	_look_up(on.key() if for_ == "" and on else "")
	_list.reveal_here(false)
	_inside = _inside and not shown.is_empty()
	_draw_tools()
	_mark()
	ticked.emit()


func _next_filter() -> void:
	var all := _filters.map(func(f: Array) -> String: return f[0])
	if all.size() < 2:
		return
	filter = all[posmod(all.find(filter) + 1, all.size())]
	_changed_view()


func _next_sort() -> void:
	if shelf.has_sizes():
		sort = GameShelf.BY_SIZE if sort == GameShelf.BY_NAME else GameShelf.BY_NAME
		_changed_view()


func _changed_view() -> void:
	_look_up("")
	_list.scroll_to(0.0, false)
	_inside = _inside and not shown.is_empty()
	_draw_tools()
	_mark()
	ticked.emit()


func _at() -> int:
	return maxi(0, _groups.find_custom(func(g: GameShelf.Group) -> bool: return g.id == _group))


func _enter(inside: bool) -> void:
	if inside and shown.is_empty():
		return
	_inside = inside
	_mark()
	if inside:
		_list.reveal_here()
	ticked.emit()


func _to_group(to: int) -> void:
	if to == _at():
		return
	_group = _groups[to].id
	_look_up("")
	_list.scroll_to(0.0, false)
	_inside = _inside and not shown.is_empty()
	_title.text = _groups[to].name
	_draw_tools()
	_mark()
	if not Mouse.hovering:
		_left.reveal_here()
	shelf.opened(_group)
	ticked.emit()


## The mouse on its way to the rows crosses other groups, and those must not
## open, see SettingsPage.
func _over_group(i: int) -> void:
	if i != _at() and Mouse.heads_right():
		_rest.start()
		return
	_rest.stop()
	if i == _at() and not _inside and not _resting:
		return
	_inside = false
	if i != _at():
		_to_group(i)
	else:
		_enter(false)


func _group_tapped(i: int) -> void:
	_rest.stop()
	_inside = false
	if Mouse.in_use:
		Mouse.hover(_to_group.bind(i))
		_enter(true)
	elif i == _at():
		_enter(false)
	else:
		_to_group(i)


func _over_row(i: int) -> void:
	_rest.stop()
	if i == _list.at and _inside and not _resting:
		return
	_inside = true
	_list.at = i
	_mark()
	ticked.emit()


## A finger chooses first, so that what is said about the game can be read, and
## opens it with the next tap. The mouse has chosen it already.
func _tapped(i: int) -> void:
	var was_here := _inside and i == _list.at
	_inside = true
	_list.at = i
	_mark()
	if was_here or Mouse.in_use:
		chosen.emit(shown[i])
	else:
		ticked.emit()


func _note() -> void:
	last[shelf.id] = {"group": _group, "sort": sort, "game": current().key() if current() else ""}


# ---- what there is


## Something changed. Many things often do at once: one look is enough.
func _later() -> void:
	if not _is_stale:
		_is_stale = true
		_catch_up.call_deferred()


func _catch_up() -> void:
	_is_stale = false
	if is_inside_tree() and not is_queued_for_deletion():
		_learn()
		_filters = shelf.filters()
		_look_up(current().key() if current() else last.get(shelf.id, {}).get("game", ""))
		_draw_groups()
		_draw_tools()
		_mark()
		moved_on.emit()


## So that the search is quick from the first letter on.
func _learn() -> void:
	var all := shelf.games(GameShelf.ALL)
	if not is_same(all, _learned):
		_learned = all
		GameSearch.learn(all)


## Works out what is in the list. `on` is the game to be on, by its key. When
## that is gone, the player is on what took its place.
func _look_up(on: String) -> void:
	_groups = shelf.groups()
	if not _groups.any(func(g: GameShelf.Group) -> bool: return g.id == _group) and shelf.is_ready():
		_group = GameShelf.ALL
	var was := _list.at
	shown = shelf.sift(_group, filter, text, sort)
	var to := shown.find_custom(func(g: Game) -> bool: return g.key() == on) if on != "" else 0
	_list.show_rows(shown.size(), was if to < 0 else to, to - was if on != "" and to >= 0 and _list.count > 0 else 0)
	if shown.is_empty():
		_inside = false


func is_showing(g: Game) -> bool:
	return _list.in_sight().any(func(i: int) -> bool: return i < shown.size() and shown[i].key() == g.key())


## Downloads got further, or facts came in.
func show_progress() -> void:
	_list.update()
	_mark()


## `g` has another picture now.
func refresh_game(g: Game) -> void:
	# The library's own games have it already, see main.gd. A search through
	# thousands for each cover that comes would be felt while scrolling.
	for i: int in _list.in_sight():
		var one := shown[i]
		if one != g and one.key() == g.key():
			for part: String in ["cover", "square", "hero", "logo"]:
				one.set(part, g.get(part))
	_list.update()
	_list.renew_picture(g.key())
	_mark()


func _picture_of(g: Game) -> Texture2D:
	seen.emit([g])
	if not GameFacts.has_cover(g) and g.hero == "":
		return null
	return _art.want("tile", g)


func _art_came(id: String, t: Texture2D) -> void:
	if t and id.begins_with("tile/"):
		_list.show_picture(id.trim_prefix("tile/"), t)


# ---- how it looks


func leave_room(wide: float) -> void:
	_room = wide
	if is_instance_valid(_title):
		_title.size.x = maxf(100, size.x - _title.position.x - EDGE - wide)


## The library may be another one now, too: main.gd draws all pages again then.
func refresh() -> void:
	if size.x <= 0 or not is_inside_tree():
		return
	shelf.reload()
	_filters = shelf.filters()
	for n in _frame.get_children():
		_frame.remove_child(n)
		n.queue_free()
	var name_ := Look.label(shelf.title, 28, 900)
	name_.position = Vector2(54, 37)
	_frame.add_child(name_)
	var side := ListSearch.wide() if _searching else GROUPS
	var left := EDGE + side + BETWEEN
	_title = Look.label("", 24, 900, Look.c.muted)
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.position = Vector2(maxf(left + PAD, 54 + name_.get_combined_minimum_size().x + 24), 41)
	_frame.add_child(_title)
	leave_room(_room)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", Look.box(Look.c.panel, 40, 24))
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.position = Vector2(left, TOP)
	card.size = Vector2(size.x - left - EDGE, size.y - TOP - BELOW)
	_frame.add_child(card)
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 10)
	_tools.position = Vector2(PAD, PAD - 6)
	_tools.size = Vector2(card.size.x - PAD * 2, TOOLS)
	_tools.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(_tools)
	var line := ColorRect.new()
	line.color = Look.c.well
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.position = Vector2(PAD, card.size.y - FOOT)
	line.size = Vector2(card.size.x - PAD * 2, 2)
	card.add_child(line)
	var sign_ := Look.icon("info", 24, Look.c.muted)
	sign_.position = Vector2(PAD + 20, card.size.y - FOOT + 2 + (FOOT - 2 - 24) / 2)
	sign_.size = Vector2(24, 24)
	card.add_child(sign_)
	_says = Look.label("", 16, 700, Look.c.muted)
	_says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_says.max_lines_visible = 3
	_says.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_says.position = Vector2(PAD + 60, card.size.y - FOOT + 2)
	_says.size = Vector2(card.size.x - PAD * 2 - 60 - 10, FOOT - 2)
	card.add_child(_says)
	_none = Look.label("", 20, 800, Look.c.muted)
	_none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_none.position = Vector2(PAD + 40, PAD + TOOLS)
	_none.size = Vector2(card.size.x - PAD * 2 - 80, card.size.y - PAD - TOOLS - FOOT)
	card.add_child(_none)
	_left.visible = not _searching
	_left.position = Vector2(EDGE, TOP)
	_left.size = Vector2(GROUPS, GroupList.fit(shelf.groups().size(), size.y - TOP - BELOW))
	_left.recolour()
	_list.position = Vector2(left + PAD, TOP + PAD + TOOLS)
	_list.size = Vector2(card.size.x - PAD * 2, card.size.y - PAD - TOOLS - FOOT - 6)
	_list.recolour()
	_look_up(current().key() if current() else "")
	_draw_groups()
	_left.reveal_here(false)
	if not Mouse.in_use:
		_list.reveal_here(false)
	_draw_tools()
	_mark()


func _draw_groups() -> void:
	_left.at = _at()
	_left.show_groups(_groups)
	if not _groups.is_empty():
		_title.text = _groups[_at()].name


## What the list is narrowed down to, each with its button.
func _draw_tools() -> void:
	for n in _tools.get_children():
		_tools.remove_child(n)
		n.queue_free()
	var field := _tool("search", "magnifying-glass", text if text != "" or _searching else "Search", text != "" or _searching)
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	_tools.add_child(field)
	if _filters.size() > 1 or filter != GameShelf.EVERY:
		_tools.add_child(_tool("smaller", "", "Show: " + shelf.name_of(filter), filter != GameShelf.EVERY))
	if shelf.has_sizes():
		_tools.add_child(_tool("bigger", "", "By size" if sort == GameShelf.BY_SIZE else "By name", false))
	var n := Look.label(GameShelf.count(shown.size()), 17, 800, Look.c.muted)
	n.custom_minimum_size.x = 96
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tools.add_child(n)
	_none.visible = shown.is_empty()
	_none.text = shelf.nothing(_group, filter, text) if shown.is_empty() else ""


func _tool(action: String, icon: String, says: String, is_on: bool) -> PanelContainer:
	var parts: Array[Control] = []
	if not (_searching and action == "search"):
		parts.append(HintButton.new(action, Look.c.text, Look.c.panel))
	if icon != "":
		parts.append(Look.icon(icon, 22, Look.c.muted))
	var l := Look.label(says, 17, 800, Look.c.text if is_on else Look.c.muted)
	if action == "search":
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		l.clip_text = true
		# The end is what was typed last.
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parts.append(l)
	var p := Look.pill(parts, TOOLS - 6, Look.c.well, 12, 16, 8)
	if is_on:
		var b: StyleBoxFlat = p.get_theme_stylebox("panel")
		b.border_color = Look.c.line
		b.set_border_width_all(2)
	on_tap(p, press.bind(action))
	light(p)
	return p


## Where the player is.
func _mark() -> void:
	# While searching, the player is on the letters.
	_list.is_here = _inside and not _resting and not _searching
	_left.at = _at()
	_left.mark(not _inside and not _resting)
	if not is_instance_valid(_says):
		return
	if _resting:
		_says.text = "Activity: what goes on in Uchii, and what needs you."
	elif current() and (_inside or _searching):
		_says.text = shelf.row(current(), _group).says
	else:
		_says.text = shelf.about(_group)
