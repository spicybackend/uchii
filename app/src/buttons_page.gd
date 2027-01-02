class_name ButtonsPage
extends Layer
## The Uchii button. On a handheld: where its four special buttons are, what
## each does now, and the choices. Beside those the other controllers. While the
## page is open the four do nothing but light up.

## Something was chosen, and is saved.
signal chose

const EDGE := 36.0
const GAP := 16.0
const CARD := Vector2(286, 106)
const TOP := 100.0
## Where the drawing starts, and where the lower half does.
const DRAWING := 112.0
const LOWER := 452.0
const LOW := 270.0
## The cards below each other at a side, and where the one of a back button is.
const STEP := CARD.y + 10
const BACK_ROW := 2
const RIGHT := 448.0
const PAD := 18.0
const SIGNS := {"view": "icon:copy", "menu": "icon:list"}
## How long a button that was let go stays lit, to read what it does.
const STAYS := 2.5
const FAILED := "Uchii could not set these buttons"
## Seconds between two looks for controllers.
const LOOK := 2.0

## Opens a layer, and a menu as SettingsTools has it. And the page with the
## shortcuts, on systems that have it.
var _open: Callable
var _menu: Callable
var _shortcuts: Callable
## `func() -> String`: their buttons in a few words.
var _shortcut_words: Callable
var _buttons: ButtonMap
var _device: Dictionary
var _picker: ButtonPicker
## The row at the right the player is on, -1 for the tiles.
var _row := -1
## The button that was pressed last, while it is lit.
var _lit := ""
## A press came from a controller that is not the handheld's.
var _other := false
var _pads: Array = []
var _resting := false
var _off := Timer.new()
var _look := Timer.new()


func _init(buttons: ButtonMap, open: Callable, menu := Callable(), shortcuts := Callable(), shortcut_words := Callable()) -> void:
	super()
	covers = true
	has_pill = true
	_buttons = buttons
	_open = open
	_menu = menu
	_shortcuts = shortcuts
	_shortcut_words = shortcut_words
	_device = buttons.device()
	_picker = ButtonPicker.new(buttons, open, _about())
	_picker.chose.connect(chose.emit)
	_picker.ticked.connect(ticked.emit)
	_pads = PadList.all(buttons.is_here())
	_off.one_shot = true
	_off.timeout.connect(_light.bind(""))
	add_child(_off)
	_look.wait_time = LOOK
	_look.timeout.connect(_look_for_pads)
	add_child(_look)
	resized.connect(refresh)
	buttons.changed.connect(refresh)


## Here and not where it is opened and closed, so that the buttons get their
## own work back however the page goes away.
func _enter_tree() -> void:
	_buttons.look_for(self, true)


func _ready() -> void:
	_look.start()
	refresh()


func _exit_tree() -> void:
	_buttons.look_for(self, false)


func _notification(what: int) -> void:
	# A button that is let go over another window is never heard of. Not at
	# once: nothing can be taken off the page while everyone is being told.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and (_lit != "" or _other):
		_light.call_deferred("")
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_picker) and _picker.get_parent() == null:
		_picker.free()


## What the choices are for, see ButtonPicker.
func _about() -> Dictionary:
	return {} if _buttons.is_here() else {"id": "", "name": "Any controller"}


func _look_for_pads() -> void:
	var now := PadList.all(_buttons.is_here())
	if now != _pads:
		_pads = now
		refresh()


# ---- what it says


func _does() -> Dictionary:
	return UchiiButton.does(UchiiButton.on_handheld(), ButtonMap.can_cover_games())


## Under the drawing.
func _tip() -> Array:
	if _other:
		return ["That is another controller.", "It keeps its own buttons."]
	if _lit == "":
		if _buttons.how == "failed":
			# Nothing may sound as if it worked.
			return ["%s is chosen, but not set yet." % ExtraButtons.in_words(UchiiButton.on_handheld(), _device) if UchiiButton.is_mapped(UchiiButton.on_handheld()) else "Your choice is not set yet.", "It counts as soon as Uchii can set the buttons."]
		return ButtonWords.explain(UchiiButton.on_handheld(), _device)
	var id := _id_of(_lit)
	var said := ExtraButtons.sentence(ExtraButtons.in_words(_lit, _device), _does()[id] if id != "" else ["own", "own"])
	if id == "":
		said = "%s does nothing for Uchii." % ExtraButtons.name_of(_lit, _device)
	var out := said.split(". ", false, 1)
	return [out[0] + ("." if out.size() > 1 else ""), out[1] if out.size() > 1 else ""]


## The one in DOES, or "" for a back button that was not chosen.
func _id_of(button: String) -> String:
	return button if button in UchiiButton.FOUR else "back" if button == UchiiButton.on_handheld() else ""


## On the screen of the drawing: what the player has to know before the rest.
func _notice() -> Array:
	if _buttons.how == "failed":
		return [FAILED, "They may do something else for now. Uchii keeps trying."]
	if _device.shape.keys.is_empty():
		return ["Press one to find it", "The drawing does not show where they are on yours."]
	return []


# ---- the rows at the right


## `[id, icon, name, below, value]`.
func _rows() -> Array:
	var out := []
	# On a handheld there is room for one of them, and a list for more.
	var room := 1 if _buttons.is_here() else 2
	if _pads.size() > room:
		out.append(["pads", "game-controller", "Your controllers", "", str(_pads.size())])
	else:
		for pad: Dictionary in _pads:
			# Below its name, as names of controllers are long.
			out.append([pad.id, "game-controller", pad.name, ButtonWords.on_pad(UchiiButton.of_pad(pad.id)) + ("" if pad.is_here else ", not connected"), ""])
	if _buttons.is_here():
		out.append(["any", "game-controller", "Any other", "", ButtonWords.on_pad(UchiiButton.others())])
	if _shortcuts.is_valid():
		out.append(["shortcuts", "fast-forward", "Shortcuts", "Emulated games", _shortcut_words.call()])
	return out


func _open_row(id: String) -> void:
	match id:
		"shortcuts": _shortcuts.call()
		"any": _open_pad({"id": "", "name": "Any other controller"})
		"pads": _menu.call("Your controllers", _pad_rows, func(pick: String) -> void: _open_row(pick))
		_:
			for pad: Dictionary in _pads:
				if pad.id == id:
					_open_pad(pad)


func _pad_rows() -> Array:
	return _pads.map(func(pad: Dictionary) -> Array:
		return [pad.id, "game-controller", pad.name, ButtonWords.on_pad(UchiiButton.of_pad(pad.id)), {"opens": true, "below": "Connected now" if pad.is_here else "Not connected"}])


func _open_pad(pad: Dictionary) -> void:
	var l := PadButtonLayer.new(_buttons, _open, pad)
	l.chose.connect(chose.emit)
	_open.call(l)


# ---- the controller


func keeps(action: String) -> bool:
	return action in ["menu", "quick"]


func hints() -> Array:
	var does := _picker.does() if _row < 0 else "Open"
	return [["back", "Back"]] + ([["accept", does]] if does != "" else [])


func is_at_top() -> bool:
	return _row == 0 or (_row < 0 and _picker.is_at_top())


func rest(on: bool) -> void:
	_resting = on
	refresh()


func move(way: Vector2i) -> void:
	if _row < 0:
		if not _picker.move(way) and way.x > 0 and not _rows().is_empty():
			_go(0)
	elif way.x < 0:
		_go(-1)
	elif way.y != 0:
		_go(clampi(_row + way.y, 0, _rows().size() - 1))


func _go(to: int) -> void:
	if to != _row:
		_row = to
		refresh()
		ticked.emit()


func press(action: String) -> void:
	if action != "accept":
		super(action)
	elif _row < 0:
		_picker.press()
	else:
		_open_row(_rows()[_row][0])


func _tapped(n: int) -> void:
	_go(n)
	_open_row(_rows()[n][0])


func _input(e: InputEvent) -> void:
	var id := ExtraButtons.pressed_by(e)
	if id == "" or not _buttons.is_here() or not is_visible_in_tree():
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
		if n not in [_off, _look]:
			if n.is_ancestor_of(_picker):
				_picker.get_parent().remove_child(_picker)
			remove_child(n)
			n.queue_free()
	# The handheld can be found while the page is open.
	_device = _buttons.device()
	_picker.about(_about())
	_row = mini(_row, _rows().size() - 1)
	_put(Look.label("Uchii button", 30, 900), Vector2(54, 34))
	if _buttons.is_here():
		_draw_device()
	else:
		_draw_plain()
	_draw_choices()
	_draw_rows()


func _put(what: Control, at: Vector2, wide := Vector2.ZERO) -> void:
	what.position = at
	if wide != Vector2.ZERO:
		what.size = wide
	add_child(what)


func _draw_device() -> void:
	var picture := HandheldPicture.new(_device.shape)
	var at := Vector2(roundf((size.x - Handheld.SIZE.x) / 2), DRAWING)
	var choice := UchiiButton.on_handheld()
	picture.lit = _lit if _lit != "" else choice if _buttons.how != "failed" else ""
	var cards := []
	for side in 2:
		for i in _device.shape.cards[side].size():
			var id: String = _device.shape.cards[side][i]
			var place := Rect2(Vector2(EDGE if side == 0 else size.x - EDGE - CARD.x, TOP + i * STEP), CARD)
			cards.append([id, id, place])
			if _device.shape.ways.has(id):
				picture.cards[id] = Rect2(place.position - at, place.size)
	if UchiiButton.is_back(choice):
		cards.append(["back", choice, Rect2(Vector2(size.x - EDGE - CARD.x, TOP + BACK_ROW * STEP), CARD)])
	_put(picture, at)
	for one: Array in cards:
		_put(_card(one[0], one[1]), one[2].position, one[2].size)
	var screen: Rect2 = _device.shape.screen
	var notice := _notice()
	if not notice.is_empty():
		_put(_lines(notice, 21, 17), at + screen.position + Vector2(14, 8), screen.size - Vector2(28, 16))
	var tip := _tip()
	# The names some makers have need a line more.
	var is_long: bool = tip[0].length() > 66 or tip[1].length() > 66
	_put(_lines(tip, 15 if is_long else 18, 15 if is_long else 17), Vector2(EDGE + CARD.x + 8, DRAWING + Handheld.SIZE.y + 4), Vector2(size.x - 2 * (EDGE + CARD.x + 8), LOWER - DRAWING - Handheld.SIZE.y - 8))


## Two lines in the middle, the second one pale.
func _lines(text: Array, large: int, small: int) -> Control:
	var middle := VBoxContainer.new()
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", -3)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	for l: Label in [Look.label(text[0], large, 900), Look.label(text[1], small, 700, Look.c.muted)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.visible = l.text != ""
		middle.add_child(l)
	return middle


## The name of a button and the two things it does. Lit it is filled, as the
## ring is only for where the player is.
func _card(id: String, button: String) -> Control:
	var is_lit := button == _lit
	var p := PanelContainer.new()
	var b := Look.box(Look.c.panel.lerp(Look.c.accent, 0.28) if is_lit else Look.c.panel, 22)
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
	var name_ := ExtraButtons.name_of(button, _device) + (", extra" if id == "back" else "")
	var title := Look.label(name_, 16 if name_.length() > ButtonPicker.ONE_LINE else 19, 900)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	head.add_child(title)
	if button == UchiiButton.on_handheld():
		head.add_child(_state())
	var what: Array = _does()[id]
	for i in 2:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		var when := Look.label(["In Uchii", "In games"][i], 15, 700, Look.c.text if is_lit else Look.c.muted)
		when.custom_minimum_size.x = 66
		row.add_child(when)
		# Pale while nobody can promise it.
		row.add_child(Look.label(ExtraButtons.WORDS[what[i]], 17, 800, Look.c.muted if _buttons.how == "failed" else Look.c.text))
		list.add_child(row)
	on_tap(p, func() -> void:
		_light(button)
		_off.start(STAYS)
		ticked.emit())
	return p


## Only InputPlumber can say that it is in use.
func _state() -> Control:
	var how := _buttons.how
	var text: String = {"set": "Uchii", "failed": "Not set"}.get(how, "Setting it")
	var fill: Color = {"set": Look.c.accent, "failed": Look.AMBER}.get(how, Color(Look.c.text, 0.12))
	var pill := Look.pill([Look.label(text, 14, 900, Look.on_accent if how == "set" else Look.INK if how == "failed" else Look.c.text)], 24, fill, 10, 10)
	pill.size_flags_vertical = SIZE_SHRINK_CENTER
	pill.mouse_filter = MOUSE_FILTER_IGNORE
	return pill


## Without a handheld: the buttons to hold, large.
func _draw_plain() -> void:
	var use := UchiiButton.others()
	var marks := {PanelHold.BOTH: [ButtonIcons.mark("view"), ButtonIcons.mark("menu")], PanelHold.GUIDE: ["icon:power"]}.get(use, ["icon:prohibit"]) as Array
	var middle := VBoxContainer.new()
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 22)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	middle.add_child(row)
	for i in marks.size():
		if i > 0:
			row.add_child(Look.icon("plus", 30, Look.c.muted))
		var key := PanelContainer.new()
		key.custom_minimum_size = Vector2(104, 104)
		key.mouse_filter = MOUSE_FILTER_IGNORE
		key.add_theme_stylebox_override("panel", Look.box(Look.c.text if use != UchiiButton.OFF else Look.c.well, 52))
		var sign_ := Look.icon(marks[i].trim_prefix("icon:"), 50, Look.c.bg if use != UchiiButton.OFF else Look.c.muted)
		sign_.size_flags_horizontal = SIZE_SHRINK_CENTER
		key.add_child(sign_)
		row.add_child(key)
	var says := ["Nothing opens quick settings in a game.", "In Uchii, %s still does." % ButtonIcons.word("view")]
	if use != UchiiButton.OFF:
		says = ["%s for about half a second, and quick settings open over a game." % ButtonWords.on_pad(use), "In Uchii, %s opens them at once." % ButtonIcons.word("view")]
	middle.add_child(_lines(says, 22, 18))
	_put(middle, Vector2(EDGE, TOP), Vector2(size.x - 2 * EDGE, LOWER - TOP - 20))


func _panel(head: String, at: Vector2, wide: Vector2) -> Control:
	var back := Panel.new()
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(Look.c.panel, 34))
	_put(back, at, wide)
	var l := Look.label(head, 16, 800, Look.c.muted)
	l.position = Vector2(PAD + 16, 12)
	back.add_child(l)
	return back


func _draw_choices() -> void:
	var wide := size.x - 2 * EDGE - GAP - RIGHT
	var back := _panel("On your " + _device.name if _buttons.is_here() else "Any controller", Vector2(EDGE, LOWER), Vector2(wide, LOW))
	_picker.active = _row < 0 and not _resting
	_picker.position = Vector2(PAD, 52)
	_picker.size = Vector2(wide - 2 * PAD, 2 * ButtonPicker.TALL + ButtonPicker.GAP)
	back.add_child(_picker)
	_picker.refresh()


func _draw_rows() -> void:
	var back := _panel("Other controllers" if _buttons.is_here() else "With a choice of their own", Vector2(size.x - EDGE - RIGHT, LOWER), Vector2(RIGHT, LOW))
	var y := 44.0
	var rows := _rows()
	for i in rows.size():
		var p := _draw_row(rows[i], i)
		p.position = Vector2(14, y)
		p.size = Vector2(RIGHT - 28, 66)
		back.add_child(p)
		y += 70


func _draw_row(what: Array, n: int) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.row_box(n == _row and not _resting))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(row)
	row.add_child(Look.icon(what[1], 28))
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -4)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.mouse_filter = MOUSE_FILTER_IGNORE
	var name_ := Look.label(what[2], 19)
	name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_.clip_text = true
	words.add_child(name_)
	if what[3] != "":
		words.add_child(Look.label(what[3], 15, 700, Look.c.muted))
	row.add_child(words)
	row.add_child(Look.label(what[4], 17, 700, Look.c.muted))
	row.add_child(Look.icon("caret-right", 20, Look.c.muted))
	on_tap(p, _tapped.bind(n), _go.bind(n))
	return p
