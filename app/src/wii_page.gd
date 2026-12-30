class_name WiiPage
extends Layer
## Which controller Wii games get, for all or for one game, and what each button
## of the player's own controller does then. Being on a kind shows its buttons;
## only confirming chooses it. On a button, confirming asks for another one.

## Something was chosen, and is saved.
signal chose
## Opens another layer over this one.
signal opened(l: Layer)

const EDGE := 36.0
const TOP := 100.0
const LEFT := 412.0
const GAP := 16.0
const ROW := 54.0
## Room for the player's button, so that all names stand in one line.
const YOURS := 158.0
const SAME := "same"
const RESET := "reset"
## One line for each kind: what it is good for.
const ABOUT := {
	"nunchuk": "Most Wii games take this one. The right stick points at the screen.",
	"sideways": "For games that show 1 and 2 on screen, such as many jump and run games.",
	"classic": "Only some games take it. It has two sticks, like yours.",
	"gamecube": "Only some games take it. Others ask for a Wii Remote and do not go on.",
	WiiControls.OWN: "What you set up inside Dolphin yourself.",
}
## In place of the buttons, when Dolphin's own settings are used.
const NOT_OURS := "Dolphin uses your own settings, so what you chose there counts.\n\nTo choose here, let Uchii set Dolphin up: Settings > Emulated games > Emulators > Dolphin."

## The key of one game, or "" for all.
var _game: String
var _title: String
var _dir: String
## Where the ring is: a kind or SAME on the left, an id or RESET on the right.
var _at := ""
var _is_right := false
## The one whose buttons show.
var _kind := ""
var _rest := Timer.new()


## `title`: of the game. `dir`: Uchii's folder for Dolphin.
func _init(game := "", title := "", dir := WiiSetup.folder()) -> void:
	super()
	covers = true
	_game = game
	_title = title
	_dir = dir
	_at = _used()
	_kind = _shown()
	_rest.one_shot = true
	_rest.wait_time = SettingsPage.RESTS
	_rest.timeout.connect(func() -> void: get_tree().call_group(Pointer.GROUP, "look"))
	add_child(_rest)
	resized.connect(refresh)


func _ready() -> void:
	refresh()


# ---- what there is


static func is_ours() -> bool:
	return Emulators.uses_ours("dolphin")


## For the row that opens this page.
static func value(game := "", dir := WiiSetup.folder()) -> String:
	if not is_ours():
		return "Set in Dolphin"
	if game != "" and WiiControls.chosen(game) == "":
		return "Same as all Wii games"
	return WiiControls.SHORT[WiiSetup.now(dir, game)]


func _kinds() -> Array:
	if not is_ours():
		return []
	var out: Array = WiiControls.TABLES.keys()
	if WiiSetup.has_own(_dir):
		out.append(WiiControls.OWN)
	return ([SAME] if _game != "" else []) + out


## The row with the check.
func _used() -> String:
	return SAME if _game != "" and WiiControls.chosen(_game) == "" else WiiSetup.now(_dir, _game)


## The kind behind the row the ring is on, or was on last.
func _shown() -> String:
	return WiiSetup.now(_dir, "") if _at == SAME else _at


func _entries() -> Array:
	return WiiControls.TABLES.get(_kind, []) if is_ours() else []


## Top to bottom, then the second column. The last one is starting again.
func _ids() -> Array:
	var out := _entries().map(func(e: Array) -> String: return e[0])
	return out + ([RESET] if not out.is_empty() and WiiControls.is_changed(_kind) else [])


# ---- the player's own buttons


## The names of View and Menu, which another button can be in games.
static func _beside() -> Dictionary:
	return SpeedUp.names(ExtraButtons.names() if ButtonIcons.is_own() else [], ExtraButtons.is_swapped())


## What is on the button at this place, for Look.glyph, or "" for a stick.
static func mark(place: String) -> String:
	if place in ["view", "menu"] and ExtraButtons.is_swapped():
		return Handheld.brief(_beside()[place])
	return ButtonIcons.mark(place)


static func word(place: String) -> String:
	match place:
		"": return "No button"
		"ls": return "Left stick"
		"rs": return "Right stick"
		"dpad": return "D-pad"
		"dpad_ls": return "D-pad, left stick"
		"l3": return "Press left stick"
		"r3": return "Press right stick"
	return Handheld.brief(_beside()[place]) if place in ["view", "menu"] else ButtonIcons.word(place)


# ---- the controller


func hints() -> Array:
	var does := ""
	if _is_right:
		does = "Put back" if _at == RESET else "Change"
	elif is_ours() and _at != _used():
		does = "Use this"
	return [["back", "Back"]] + ([["accept", does]] if does != "" else [])


func move(way: Vector2i) -> void:
	if not _is_right:
		if way.x > 0 and not _ids().is_empty():
			_go(_ids()[0], true)
		elif way.y != 0:
			var all := _kinds()
			if not all.is_empty():
				_go(all[clampi(all.find(_at) + way.y, 0, all.size() - 1)], false)
		return
	var ids := _ids()
	var half := _half()
	var i := ids.find(_at)
	if _at == RESET:
		if way.y < 0:
			_go(ids[half - 1], true)
		elif way.x < 0:
			_leave()
		return
	var last := _entries().size()
	if way.x < 0 and i < half:
		_leave()
	elif way.x < 0:
		_go(ids[i - half], true)
	elif way.x > 0 and i < half:
		_go(ids[mini(i + half, last - 1)], true)
	elif way.y < 0 and i != 0 and i != half:
		_go(ids[i - 1], true)
	elif way.y > 0 and i != half - 1 and i != last - 1:
		_go(ids[i + 1], true)
	elif way.y > 0 and RESET in ids:
		_go(RESET, true)


## How many stand in the first column.
func _half() -> int:
	return ceili(_entries().size() / 2.0)


## The row on the left whose buttons show.
func _left() -> String:
	return SAME if _used() == SAME and _kind == WiiSetup.now(_dir, "") else _kind


func _leave() -> void:
	_go(_left(), false)


func _go(to: String, right: bool) -> void:
	_rest.stop()
	if to == _at and right == _is_right:
		return
	_at = to
	_is_right = right
	if not right:
		_kind = _shown()
	refresh()
	ticked.emit()


## The mouse passes over other kinds on its way to the buttons of this one, so
## to the right that one stays until the mouse rests, as in the settings.
func _over_kind(id: String) -> void:
	if id != _left() and Mouse.heads_right():
		_rest.start()
		return
	_rest.stop()
	_go(id, false)


func press(action: String) -> void:
	if action == "accept":
		_choose()
	elif action == "back" and _is_right:
		_leave()
	else:
		super(action)


func _choose() -> void:
	if not is_ours():
		return
	if not _is_right:
		if _at == _used():
			return
		WiiControls.choose("" if _at == SAME else _at, _game)
	elif _at == RESET:
		WiiControls.reset(_kind)
		_at = _ids()[0]
	else:
		var l := WiiPressLayer.new(_kind, _at)
		l.chose.connect(func() -> void:
			refresh()
			chose.emit())
		opened.emit(l)
		return
	refresh()
	chose.emit()


## A finger looks first: the second tap uses the kind.
func _tapped(id: String, right: bool) -> void:
	var is_first := not right and id != _at and not Mouse.in_use
	_go(id, right)
	if not is_first:
		_choose()


# ---- how it looks


func refresh() -> void:
	if not is_inside_tree() or size.x <= 0:
		return
	for n in get_children():
		if n != _rest:
			remove_child(n)
			n.queue_free()
	_put(Look.label("Wii controller", 30, 900), Vector2(54, 24))
	_put(_cut(Look.label("For %s" % (_title if _game != "" else "all Wii games"), 17, 700, Look.c.muted)), Vector2(54, 64), Vector2(size.x - 108, 24))
	if not is_ours():
		var l := _long(Look.label(NOT_OURS, 21, 800))
		_put(l, Vector2(54, 130), Vector2(minf(size.x - 108, 760), 200))
		return
	_draw_kinds()
	_draw_buttons()


func _put(what: Control, at: Vector2, wide := Vector2.ZERO) -> void:
	what.position = at
	if wide != Vector2.ZERO:
		what.size = wide
	add_child(what)


func _long(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _cut(l: Label) -> Label:
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	return l


func _card(margin: int) -> PanelContainer:
	var p := PanelContainer.new()
	var b := Look.box(Look.c.panel, 30)
	b.set_content_margin_all(margin)
	p.add_theme_stylebox_override("panel", b)
	return p


func _draw_kinds() -> void:
	var card := _card(12)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	card.add_child(list)
	for id: String in _kinds():
		list.add_child(_kind_row(id))
	_put(card, Vector2(EDGE, TOP), Vector2(LEFT, 0))
	var kept := WiiSetup.kept_as(_dir)
	var words := [ABOUT[_kind], "If a game shows 1 and 2 on screen, try Wii Remote sideways.", "Changes count from the next start of a game."]
	if _kind == "sideways":
		words.remove_at(1)
	if _at == SAME and not _is_right:
		words.push_front("All Wii games use: %s." % WiiControls.NAMES[_kind])
	if kept != "" and _kind == WiiControls.OWN:
		words.insert(1, "In Dolphin it is the profile \"%s\"." % kept)
	var under := VBoxContainer.new()
	under.add_theme_constant_override("separation", 8)
	under.mouse_filter = MOUSE_FILTER_IGNORE
	for i in words.size():
		var l := _long(Look.label(words[i], 17, 800 if i == 0 else 700, Look.c.text if i == 0 else Look.c.muted))
		l.custom_minimum_size.x = LEFT - 36
		under.add_child(l)
	_put(under, Vector2(EDGE + 18, TOP + _kinds().size() * (ROW + 2) + 22 + 14), Vector2(LEFT - 36, 0))


func _kind_row(id: String) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size.y = ROW
	var b := Look.row_box(id == _at and not _is_right)
	if _is_right and id == _left():
		# Its buttons are the ones that show.
		b.bg_color = Look.c.well
	p.add_theme_stylebox_override("panel", b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(row)
	row.add_child(Look.icon("check-circle" if id == _used() else "circle", 26))
	row.add_child(Look.label("Same as all Wii games" if id == SAME else WiiControls.NAMES[id], 20))
	on_tap(p, _tapped.bind(id, false), _over_kind.bind(id))
	return p


func _draw_buttons() -> void:
	var at := Vector2(EDGE + LEFT + GAP, TOP)
	var wide := size.x - at.x - EDGE
	var card := _card(16)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	card.add_child(list)
	_put(card, at, Vector2(wide, 0))
	var head: String = WiiControls.NAMES[_kind]
	if _entries().is_empty():
		list.add_child(_margin(_long(Look.label("Uchii leaves the buttons as you chose them in Dolphin.", 19, 800))))
		return
	if _game != "":
		head += ": changes here count for all Wii games"
	list.add_child(_margin(Look.label(head, 16, 800, Look.c.muted)))
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 6)
	both.mouse_filter = MOUSE_FILTER_IGNORE
	list.add_child(both)
	var now := WiiControls.places(_kind)
	var all := _entries()
	for side in 2:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 2)
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		column.mouse_filter = MOUSE_FILTER_IGNORE
		both.add_child(column)
		column.add_child(_heads())
		for e: Array in all.slice(0, _half()) if side == 0 else all.slice(_half()):
			column.add_child(_button_row(e, now[e[0]]))
	if RESET in _ids():
		var p := PanelContainer.new()
		p.custom_minimum_size.y = ROW
		p.add_theme_stylebox_override("panel", Look.row_box(_is_right and _at == RESET))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(row)
		row.add_child(Look.icon("arrow-counter-clockwise", 24))
		row.add_child(Look.label("Use the usual buttons", 19))
		on_tap(p, _tapped.bind(RESET, true), _go.bind(RESET, true))
		list.add_child(p)


func _margin(l: Label) -> Control:
	var p := MarginContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_theme_constant_override("margin_left", 18)
	p.add_theme_constant_override("margin_bottom", 6)
	p.add_child(l)
	return p


func _heads() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	var yours := Look.label("You press", 15, 700, Look.c.muted)
	yours.custom_minimum_size.x = YOURS
	row.add_child(yours)
	row.add_child(Look.label("The Wii gets", 15, 700, Look.c.muted))
	var p := MarginContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_theme_constant_override("margin_left", 18)
	p.add_child(row)
	return p


## The player's button, and what it is on the Wii's.
func _button_row(e: Array, place: String) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size.y = ROW
	var b := Look.row_box(_is_right and e[0] == _at)
	b.content_margin_right = 12
	p.add_theme_stylebox_override("panel", b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(row)
	var yours := HBoxContainer.new()
	yours.add_theme_constant_override("separation", 8)
	yours.custom_minimum_size.x = YOURS
	yours.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(yours)
	var sign_ := mark(place) if place != "" else ""
	if sign_ != "":
		yours.add_child(Look.glyph(sign_))
	# A sign alone, like that of View, is not known by everyone.
	if sign_ == "" or (sign_.begins_with("icon:") and place in ["view", "menu"]):
		yours.add_child(Look.label(word(place), 17, 700, Look.c.muted))
	var name_ := _cut(Look.label(e[1], 19))
	name_.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(name_)
	on_tap(p, _tapped.bind(e[0], true), _go.bind(e[0], true))
	return p
