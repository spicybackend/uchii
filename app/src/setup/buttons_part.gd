class_name ButtonsPart
extends SetupPart
## The button that opens the quick settings. On a handheld that is one of its
## own, shown where it is. Anywhere else View and Menu are held together.

## How long it stays lit after another one was pressed.
const STAYS := 2.5
const BOTH := ["view", "menu"]

## The one of the four that is lit, and whether the right one was pressed.
var _lit := ""
var _tried := false
## Beside the screen, and not View or Menu, sent the last press.
var _is_extra := false
## View and Menu that are down, on a controller without buttons of its own, and
## whether Menu waits to see if View comes too.
var _down := {}
var _waits := false
var _off := Timer.new()
var _long := Timer.new()


func _init(from: SetupDesk) -> void:
	super("buttons", from)
	_off.one_shot = true
	_off.timeout.connect(_light.bind(""))
	add_child(_off)
	_long.one_shot = true
	_long.timeout.connect(_held_long)
	add_child(_long)


## In and out of the tree and not of the page, so that the buttons get their own
## work back however this goes away. See ButtonsPage.
func _enter_tree() -> void:
	desk.buttons.learning = is_open


func _exit_tree() -> void:
	desk.buttons.learning = false


func _opened() -> void:
	if is_inside_tree():
		desk.buttons.learning = is_open


func _notification(what: int) -> void:
	# One that is let go over another window is never heard of.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_down.clear()
		_waits = false


# ---- which it is


## The one of the four that opens the quick settings on this handheld, or ""
## where two are held.
static func opener(buttons: ButtonMap) -> String:
	if not buttons.is_here():
		return ""
	return "menu" if _is_traded(buttons) else "right"


static func _is_traded(buttons: ButtonMap) -> bool:
	return buttons.sits_swapped if buttons.how == "failed" else bool(Prefs.read("controls/swap_legion"))


## Its name: "Right Legion", "View + Menu".
static func name_of(buttons: ButtonMap) -> String:
	if buttons.is_here():
		return Handheld.short(buttons.device(), opener(buttons))
	return PanelHold.guide_name() if PanelHold.other() == PanelHold.GUIDE else PanelHold.both_name()


## For the list of parts.
static func in_words(buttons: ButtonMap) -> String:
	if not buttons.is_here() and PanelHold.other() == PanelHold.OFF:
		return "Nothing opens quick settings in a game"
	return "%s %s quick settings" % [name_of(buttons), "opens" if buttons.is_here() or PanelHold.other() == PanelHold.GUIDE else "open"]


func _is_steams() -> bool:
	return ButtonMap.can_cover_games() and not Prefs.read("controls/own_in_games")


func title() -> String:
	return SetupWords.TWO_BUTTONS if not desk.buttons.is_here() and PanelHold.other() in [PanelHold.BOTH, PanelHold.EITHER] else SetupWords.ONE_BUTTON


func sub() -> String:
	if desk.buttons.is_here():
		return SetupWords.OPENS_HERE if _is_steams() else SetupWords.OPENS
	return {PanelHold.GUIDE: SetupWords.OPENS_HELD, PanelHold.OFF: SetupWords.OPENS_NOT}.get(PanelHold.other(), SetupWords.OPEN_TOGETHER)


func look() -> Array:
	return [desk.buttons.device(), desk.buttons.how, title(), sub(), GamesPart._rows_look(_rows()), _lit, _tried, PanelHold.other(), _down.keys()]


func _rows() -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	if not desk.buttons.is_here():
		var names := PanelHold.names()
		var over := SettingRow.choice("over", "sliders-horizontal", SetupWords.OVER, names.values(), names.keys().find(PanelHold.other()), func(to: int) -> void:
			Prefs.write(PanelHold.OTHER, names.keys()[to])
			desk.use_controls.call())
		over.below = SetupWords.SHORT_PRESS
		return [over]
	var device := desk.buttons.device()
	if ButtonMap.can_cover_games():
		var ours := not _is_steams()
		var r := SettingRow.choice("games", "sliders-horizontal", SetupWords.IN_GAMES, SetupWords.IN_GAMES_CHOICES, 0 if ours else 1, func(to: int) -> void:
			Prefs.write("controls/own_in_games", to == 0)
			desk.use_controls.call())
		r.below = "Steam's own menu is then on %s." % SetupWords.inside(Handheld.in_words(device, "view" if _is_traded(desk.buttons) else "left")) if ours else SetupWords.IN_GAMES_STEAM
		out.append(r)
	var trade := SettingRow.toggle("trade", "swap", SetupWords.TRADE_SHORT if is_small else SetupWords.TRADE % device.called.both, Prefs.read("controls/swap_legion"), func() -> void:
		Prefs.flip("controls/swap_legion")
		_lit = ""
		_tried = false
		desk.use_controls.call())
	trade.below = ButtonsPage.FAILED if desk.buttons.how == "failed" else SetupWords.TRADE_SUB
	out.append(trade)
	return out


# ---- trying it


func _input(e: InputEvent) -> void:
	if not is_open:
		return
	var id_ := ExtraButtons.pressed_by(e, desk.buttons.sits_swapped)
	if e.is_pressed():
		_is_extra = id_ in ["left", "right"]
	if id_ == "":
		return
	if desk.buttons.is_here():
		if e is InputEventJoypadButton and not ButtonIcons.is_own_pad(e.device):
			return
		if e.is_pressed():
			_light(id_)
		elif id_ == _lit:
			_off.start(STAYS)
		return
	_hold(id_, e.is_pressed())


func _hold(id_: String, down: bool) -> void:
	if down:
		_down[id_] = true
	else:
		_down.erase(id_)
	if _down.size() == BOTH.size():
		_waits = false
		_long.start(PanelHold.LONG / 1000.0)
	else:
		_long.stop()
	if id_ == "menu" and not down and _waits:
		_waits = false
		on.press("leave")
		return
	changed.emit()


func _held_long() -> void:
	_tried = true
	changed.emit()


func _light(id_: String) -> void:
	_off.stop()
	_lit = id_
	_tried = _tried or id_ == opener(desk.buttons)
	changed.emit()


## Menu leaves the setup, but not when it is one of the two to hold: that is
## clear only once it is let go. And the buttons beside the screen do nothing
## here but light up.
func press(action: String) -> bool:
	if action != "menu" or KeyHints.on:
		return false
	if desk.buttons.is_here():
		return _is_extra or _lit == opener(desk.buttons)
	if _down.has("menu"):
		_waits = not _down.has("view")
		return true
	return false


# ---- how it looks


func draw() -> void:
	var rows := _rows()
	var tall := SetupCard.tall(rows)
	var low := Rect2(SetupLayer.LEFT, 460, on._wide(), tall)
	if desk.buttons.is_here():
		_draw_device(Vector2(roundf((on.size.x - Handheld.SIZE.x) / 2), 176), 1.0, Rect2(on.size.x - SetupLayer.LEFT - 276, 168, 276, 124))
	else:
		_draw_both(Rect2(SetupLayer.LEFT, SetupLayer.TOP, on._wide(), 268))
	card("choices", rows, low)


func draw_small(at: Rect2) -> void:
	var rows := _rows()
	var need := SetupCard.tall(rows) - 32
	if desk.buttons.is_here():
		# What the rows and the words below it leave.
		var k := minf(0.68, (at.size.y - need - 72 - 26) / Handheld.SIZE.y)
		_draw_device(at.position + Vector2(roundf((at.size.x - Handheld.SIZE.x * k) / 2), 4), k, Rect2(at.position + Vector2(8, Handheld.SIZE.y * k + 12), Vector2(at.size.x - 16, 72)))
	else:
		_draw_both(Rect2(at.position, Vector2(at.size.x, at.size.y - need - 20)))
	plain("choices", rows, Rect2(at.position.x, at.end.y - need, at.size.x, need))


func _tip() -> Array:
	var which := opener(desk.buttons)
	if _lit != "" and _lit != which:
		return [Handheld.short(desk.buttons.device(), _lit), "Not this one. Look for %s." % SetupWords.inside(Handheld.in_words(desk.buttons.device(), which))]
	return [name_of(desk.buttons), SetupWords.TRIED if _tried else SetupWords.TRY]


func _draw_device(at: Vector2, k: float, tip: Rect2) -> void:
	var device := desk.buttons.device()
	var which := opener(desk.buttons)
	var picture := HandheldPicture.new(device.shape)
	picture.scale = Vector2.ONE * k
	picture.lit = _lit if _lit != "" else which
	# Small it has no line, as the words are below it.
	if k == 1.0 and device.shape.ways.has(which):
		picture.cards[which] = _beside(tip, at, device.shape, which)
	on._put(picture, at)
	if device.shape.keys.is_empty() and k == 1.0:
		var l := Look.label("The drawing does not show where it is on yours.", 17, 700, Look.c.muted)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		on._put(l, at + device.shape.screen.position + Vector2(20, 0), device.shape.screen.size - Vector2(40, 0))
	if k == 1.0 and device.shape.ways.has(which) and picture.cards[which].position.x < 0:
		tip.position.x = SetupLayer.LEFT
	var words := _tip()
	var is_it := _tried and (_lit == "" or _lit == which)
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(Look.c.panel.lerp(Look.c.accent, 0.28) if is_it else Look.c.panel if k == 1.0 else Look.c.well, 26, 24 if k == 1.0 else 0))
	on._put(back, tip.position, tip.size)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 10)
	head.add_child(Look.label(words[0], 22, 900))
	if is_it:
		head.add_child(StatusPill.badge("good", 24))
	head.position = Vector2(20, 12 if k == 1.0 else 6)
	back.add_child(head)
	on._words(back, words[1], 16, Vector2(20, 46 if k == 1.0 else 38), tip.size.x - 32, Look.c.text if is_it else Look.c.muted)


## The card seen from the picture, on the side where the button is.
func _beside(tip: Rect2, at: Vector2, shape: Dictionary, which: String) -> Rect2:
	var place := tip
	if shape.keys[which].get_center().x < Handheld.SIZE.x / 2:
		place.position.x = SetupLayer.LEFT
	return Rect2(place.position - at, place.size)


## View and Menu, large, without a place on any controller.
func _draw_both(at: Rect2) -> void:
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(Look.c.panel, 34, 0 if is_small else 24))
	on._put(back, at.position, at.size)
	var what := PanelHold.other()
	var names: Array = [PanelHold.guide_name()] if what == PanelHold.GUIDE else [ButtonIcons.word("view"), ButtonIcons.word("menu")]
	var big := 84.0 if is_small else 104.0
	var x := 20.0 if is_small else 60.0
	var middle := at.size.y / 2 - (40.0 if is_small else 14.0)
	for i in names.size():
		var lit: bool = names.size() == 2 and (_down.has(BOTH[i]) or _tried)
		var key := Panel.new()
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key.add_theme_stylebox_override("panel", Look.box(Look.c.accent if lit else Look.c.text, big / 2))
		key.size = Vector2.ONE * big
		key.position = Vector2(x, middle - big / 2)
		back.add_child(key)
		var ink: Color = Look.on_accent if lit else Look.c.bg
		var mark := ButtonIcons.mark(BOTH[i]) if names.size() == 2 else "icon:power"
		if mark.begins_with("icon:"):
			var sign_ := Look.icon(mark.trim_prefix("icon:"), big * 0.48, ink)
			sign_.position = Vector2.ONE * big * 0.26
			sign_.size = Vector2.ONE * big * 0.48
			key.add_child(sign_)
		var l := Look.label(names[i], 17, 800, Look.c.muted)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(x - 20, middle + big / 2 + 4)
		l.size = Vector2(big + 40, 26)
		back.add_child(l)
		x += big
		if i < names.size() - 1:
			var plus := Look.icon("plus", 30, Look.c.muted)
			plus.position = Vector2(x + 16, middle - 15)
			plus.size = Vector2(30, 30)
			back.add_child(plus)
			x += 62
	var has_both := names.size() == 2
	var lines := ["Hold %s" % (PanelHold.both_name() if has_both else names[0]), "For about half a second, in a game. " + (SetupWords.TRIED_BOTH if _tried else SetupWords.TRY_BOTH if has_both and HelloPart.has_pad() else "")]
	if what == PanelHold.OFF:
		lines = ["Off", "Nothing opens them in a game."]
	x += 24 if is_small else 60
	var wide := at.size.x - x - 20
	on._words(back, lines[0], 20 if is_small else 30, Vector2(x, middle - (44 if is_small else 46)), wide, Look.c.text, 900)
	on._words(back, lines[1].strip_edges(), 16 if is_small else 20, Vector2(x, middle + (12 if is_small else 2)), wide, Look.c.muted)
