class_name ButtonsPage
extends Layer
## The four special buttons of this handheld: where they are, and what each
## opens in Uchii and in games. Being on one of the two layouts shows it on the
## cards; only confirming puts it to use. While the page is open the four do
## nothing but light up.

## Something was chosen, and is saved.
signal chose

const EDGE := 36.0
const GAP := 16.0
const CARD := Vector2(286, 106)
const TOP := 100.0
## Where the drawing starts, and where the lower half does.
const DRAWING := 112.0
const LOWER := 456.0
const LAYOUTS := ["built", "swapped"]
const LAYOUT_NAMES := {"built": "As built", "swapped": "Swapped"}
const SIGNS := {"view": "icon:copy", "menu": "icon:list"}
## How long a button that was let go stays lit, to read what it does.
const STAYS := 2.5
const FAILED := "Uchii could not set these buttons"

var _buttons: ButtonMap
var _device: Dictionary
var _at := ""
## The button that was pressed last, while it is lit.
var _lit := ""
## A press came from a controller that is not the handheld's.
var _other := false
var _off := Timer.new()


func _init(buttons: ButtonMap) -> void:
	super()
	covers = true
	_buttons = buttons
	_device = buttons.device()
	_at = _used()
	_off.one_shot = true
	_off.timeout.connect(_light.bind(""))
	add_child(_off)
	resized.connect(refresh)
	buttons.changed.connect(refresh)


## Here and not where it is opened and closed, so that the buttons get their
## own work back however the page goes away.
func _enter_tree() -> void:
	_buttons.learning = true


func _ready() -> void:
	refresh()


func _exit_tree() -> void:
	_buttons.learning = false


func _notification(what: int) -> void:
	# A button that is let go over another window is never heard of. Not at
	# once: nothing can be taken off the page while everyone is being told.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and (_lit != "" or _other):
		_light.call_deferred("")


# ---- what it says


## For the row that opens this page. `how`: see ButtonMap.
static func value(how: String) -> String:
	return {"failed": "Could not be set", "setting": "Setting them"}.get(how, LAYOUT_NAMES[_used()])


static func _used() -> String:
	return "swapped" if Prefs.read("controls/swap_legion") else "built"


## The one on the cards.
func _shown() -> String:
	return _at if _at in LAYOUTS else _used()


func _is_preview() -> bool:
	return _shown() != _used()


static func _opens_over_games() -> bool:
	return ButtonMap.can_cover_games() and Prefs.read("controls/own_in_games")


func _does() -> Dictionary:
	return ExtraButtons.does(Prefs.read("controls/own_menus"), _opens_over_games(), _shown() == "swapped")


## Two lines for each layout: whose the four are in games.
static func layout_words(id: String, both: String, over: bool) -> Array:
	var opens := "Steam and Uchii" if over else "Steam's menus"
	if id == "built":
		return ["In games, %s open %s." % [both, opens], "View and Menu are the game's."]
	return ["In games, View and Menu open %s." % opens, "%s are the game's View and Menu." % (both.left(1).to_upper() + both.substr(1))]


## The button for quick settings also fast forwards, see SpeedUp.
func _fast() -> Dictionary:
	var c := SpeedUp.chosen(_opens_over_games())
	return c if c.get("with") == "right" else {}


func _fast_button() -> String:
	return ButtonIcons.word(SpeedUp.BUTTONS[_fast().button], "xbox")


func _tip() -> String:
	if _other:
		return "That is another controller. It keeps its own buttons."
	if _lit == "":
		return "Press one of the four, and it lights up."
	var what: Array = _does()[_lit]
	var out := ExtraButtons.sentence(Handheld.in_words(_device, _lit), what)
	if what[1] != "quick" or _fast().is_empty():
		return out.replace(". ", ".\n")
	return out + "\nIn emulated games, press it briefly. Hold it and press %s to fast forward." % _fast_button()


## On the screen of the drawing: what the player has to know before the rest.
func _notice() -> Array:
	var used: String = LAYOUT_NAMES[_used()]
	if _is_preview():
		return ["Preview: " + LAYOUT_NAMES[_shown()].to_lower(), "%s is chosen, but could not be set" % used if _buttons.how == "failed" else used + " is still in use"]
	if _buttons.how == "failed":
		return [FAILED, "They may do something else for now. Uchii keeps trying."]
	if _device.shape.keys.is_empty():
		return ["Press one to find it", "The drawing does not show where they are on yours."]
	return []


# ---- the controller


func keeps(action: String) -> bool:
	return action in ["menu", "quick"]


func hints() -> Array:
	var does: String = {"menus": "Change", "games": "Change", "reset": "Reset" if ControlsReset.is_needed(ControlsReset.BUTTONS) else ""}.get(_at, "Use this" if _is_preview() else "")
	return [["back", "Back"]] + ([["accept", does]] if does != "" else [])


func _rows() -> Array:
	return ["menus", "games", "reset"] if ButtonMap.can_cover_games() else ["menus", "reset"]


func move(way: Vector2i) -> void:
	var rows := _rows()
	var column := LAYOUTS if _at in LAYOUTS else rows
	var to: String = column[clampi(column.find(_at) + way.y, 0, column.size() - 1)]
	if way.x > 0 and _at in LAYOUTS:
		to = rows[0] if _at == "built" else rows[-1]
	elif way.x < 0 and _at in rows:
		to = "built" if _at == rows[0] else "swapped"
	_go(to)


func _go(to: String) -> void:
	if to != _at:
		_at = to
		_lit = ""
		_other = false
		refresh()
		ticked.emit()


func press(action: String) -> void:
	if action == "accept":
		_choose()
	else:
		super(action)


func _choose() -> void:
	match _at:
		"menus": Prefs.flip("controls/own_menus")
		"games": Prefs.flip("controls/own_in_games")
		"reset":
			if not ControlsReset.is_needed(ControlsReset.BUTTONS):
				return
			ControlsReset.run(ControlsReset.BUTTONS)
		_:
			if not _is_preview():
				return
			Prefs.write("controls/swap_legion", _at == "swapped")
	chose.emit()


## A finger looks first too: the second tap uses the layout. The mouse looked
## when it came there.
func _tapped(id: String) -> void:
	if id in LAYOUTS and id != _at and not Mouse.in_use:
		_go(id)
		return
	_go(id)
	_choose()


func _input(e: InputEvent) -> void:
	var id := ExtraButtons.pressed_by(e, _buttons.sits_swapped)
	if id == "" or not is_visible_in_tree():
		return
	var other := e is InputEventJoypadButton and not ButtonIcons.is_own_pad(e.device)
	if e.is_pressed():
		_light("" if other else id, other)
		ticked.emit()
	elif other or id == _lit:
		_off.start(STAYS)


func _light(id: String, other := false) -> void:
	_lit = id
	_other = other
	_off.stop()
	refresh()


# ---- how it looks


func refresh() -> void:
	if not is_inside_tree() or size.x <= 0:
		return
	for n in get_children():
		if n != _off:
			remove_child(n)
			n.queue_free()
	if _at not in LAYOUTS + _rows():
		_at = "menus"
	_put(Look.label(Handheld.title(_device), 30, 900), Vector2(54, 34))
	_draw_device()
	_draw_layouts()
	_draw_rows()
	_put(Look.label("“In games” is for games you start from Uchii. Other controllers keep their own buttons.", 16, 700, Look.c.muted), Vector2(54, size.y - 62), Vector2(0, 40))


func _put(what: Control, at: Vector2, wide := Vector2.ZERO) -> void:
	what.position = at
	if wide != Vector2.ZERO:
		what.size = wide
	add_child(what)


func _draw_device() -> void:
	var picture := HandheldPicture.new(_device.shape)
	var at := Vector2(roundf((size.x - Handheld.SIZE.x) / 2), DRAWING)
	picture.lit = _lit
	var cards := []
	for side in 2:
		for i in _device.shape.cards[side].size():
			var id: String = _device.shape.cards[side][i]
			var place := Rect2(Vector2(EDGE if side == 0 else size.x - EDGE - CARD.x, TOP + i * (CARD.y + 10)), CARD)
			cards.append([id, place])
			if _device.shape.ways.has(id):
				picture.cards[id] = Rect2(place.position - at, place.size)
	_put(picture, at)
	for one: Array in cards:
		_put(_card(one[0]), one[1].position, one[1].size)
	var screen: Rect2 = _device.shape.screen
	var notice := _notice()
	if not notice.is_empty():
		var middle := VBoxContainer.new()
		middle.alignment = BoxContainer.ALIGNMENT_CENTER
		middle.mouse_filter = MOUSE_FILTER_IGNORE
		for l: Label in [Look.label(notice[0], 21, 900), Look.label(notice[1], 17, 700, Look.c.muted)]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			middle.add_child(l)
		_put(middle, at + screen.position + Vector2(14, 8), screen.size - Vector2(28, 16))
	var tip := Look.label(_tip(), 17, 800, Look.c.text if _lit != "" or _other else Look.c.muted)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_constant_override("line_spacing", -2)
	_put(tip, Vector2(EDGE + CARD.x + 12, DRAWING + Handheld.SIZE.y + 6), Vector2(size.x - 2 * (EDGE + CARD.x + 12), LOWER - DRAWING - Handheld.SIZE.y - 10))


## The name of a button and the two things it does. Lit it is filled, as the
## ring is only for where the player is.
func _card(id: String) -> Control:
	var p := PanelContainer.new()
	var b := Look.box(Look.c.panel.lerp(Look.c.accent, 0.28) if id == _lit else Look.c.panel, 22)
	b.content_margin_left = 16
	b.content_margin_right = 10
	b.content_margin_top = 9
	b.content_margin_bottom = 9
	p.add_theme_stylebox_override("panel", b)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 1)
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(list)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.mouse_filter = MOUSE_FILTER_IGNORE
	list.add_child(head)
	if SIGNS.has(id):
		head.add_child(Look.glyph(SIGNS[id], Look.c.text, Look.c.bg, "xbox"))
	head.add_child(Look.label(Handheld.short(_device, id), 19, 900))
	var what: Array = _does()[id]
	for i in 2:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		var when := Look.label(["In Uchii", "In games"][i], 15, 700, Look.c.text if id == _lit else Look.c.muted)
		when.custom_minimum_size.x = 66
		row.add_child(when)
		# Pale while nobody can promise it.
		row.add_child(Look.label(ExtraButtons.WORDS[what[i]], 17, 800, Look.c.muted if _buttons.how == "failed" else Look.c.text))
		list.add_child(row)
	on_tap(p, func() -> void:
		_light(id)
		_off.start(STAYS)
		ticked.emit())
	return p


func _half() -> float:
	return (size.x - 2 * EDGE - GAP) / 2


func _draw_layouts() -> void:
	for i in LAYOUTS.size():
		var id: String = LAYOUTS[i]
		var is_used := id == _used()
		var p := PanelContainer.new()
		var b := Look.row_box(id == _at)
		if id != _at:
			b.bg_color = Look.c.panel
		b.set_corner_radius_all(30)
		b.content_margin_left = 24
		b.content_margin_right = 24
		p.add_theme_stylebox_override("panel", b)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(row)
		row.add_child(Look.icon("check-circle" if is_used else "circle", 30))
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", 0)
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		words.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(words)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 12)
		head.mouse_filter = MOUSE_FILTER_IGNORE
		head.add_child(Look.label(LAYOUT_NAMES[id], 22, 900))
		if is_used:
			head.add_child(_state())
		words.add_child(head)
		for line: String in layout_words(id, _device.called.both, _opens_over_games()):
			var l := Look.label(line, 17, 700, Look.c.muted)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.add_child(l)
		on_tap(p, _tapped.bind(id), _go.bind(id))
		_put(p, Vector2(EDGE, LOWER + i * 138), Vector2(_half(), 128))


## Only InputPlumber can say that it is in use.
func _state() -> Control:
	var how := _buttons.how
	var text: String = {"set": "In use", "failed": "Not set"}.get(how, "Setting it")
	var fill: Color = {"set": Look.GREEN, "failed": Look.AMBER}.get(how, Color(Look.c.text, 0.12))
	var pill := Look.pill([Look.label(text, 15, 900, Look.INK if how in ["set", "failed"] else Look.c.text)], 26, fill, 11, 11)
	pill.size_flags_vertical = SIZE_SHRINK_CENTER
	pill.mouse_filter = MOUSE_FILTER_IGNORE
	return pill


func _draw_rows() -> void:
	var card := PanelContainer.new()
	var b := Look.box(Look.c.panel, 30)
	b.content_margin_left = 16
	b.content_margin_right = 16
	b.content_margin_top = 16
	b.content_margin_bottom = 14
	card.add_theme_stylebox_override("panel", b)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	card.add_child(list)
	var head := PanelContainer.new()
	var room := StyleBoxEmpty.new()
	room.content_margin_left = 18
	head.add_theme_stylebox_override("panel", room)
	head.add_child(Look.label("What they open", 16, 800, Look.c.muted))
	list.add_child(head)
	for id: String in _rows():
		match id:
			"menus": list.add_child(_row(id, "house-simple", "In Uchii", "Uchii's menus" if Prefs.read("controls/own_menus") else "Steam's menus"))
			"games": list.add_child(_row(id, "sliders-horizontal", "Quick settings in games", "Uchii's" if Prefs.read("controls/own_in_games") else "Steam's", "" if _fast().is_empty() else "Emulated games: a short press. With %s: fast forward." % _fast_button()))
			"reset": list.add_child(_row(id, "arrow-counter-clockwise", "Reset these buttons", "" if ControlsReset.is_needed(ControlsReset.BUTTONS) else "Nothing to reset"))
	_put(card, Vector2(EDGE + _half() + GAP, LOWER), Vector2(_half(), 266))


func _row(id: String, icon: String, text: String, now: String, below := "") -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size.y = 60
	p.add_theme_stylebox_override("panel", Look.row_box(id == _at))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(row)
	row.add_child(Look.icon(icon, 28))
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -4)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_child(Look.label(text, 21))
	if below != "":
		words.add_child(Look.label(below, 15, 700, Look.c.muted))
	row.add_child(words)
	row.add_child(Look.label(now, 19, 700, Look.c.muted))
	on_tap(p, _tapped.bind(id), _go.bind(id))
	return p
