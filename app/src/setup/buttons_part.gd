class_name ButtonsPart
extends SetupPart
## The button that opens the quick settings, and the same choices for it as on
## ButtonsPage. On a handheld with a drawing of where it is, elsewhere for the
## controller in use. Whoever has only a keyboard learns the key.

## How long it stays lit after another one was pressed.
const STAYS := 2.5
const BOTH := ["view", "menu"]
## Seconds between two looks for controllers.
const LOOK := 2.0
## How large the drawing is, so that the choices fit below it.
const SCALE := 0.88
## Where the choices begin, and how tall what is above them is.
const LOW := 414.0
const HIGH := 234.0
const CARD := Vector2(300, 124)

## The button of the handheld that is lit, and whether the right one was pressed.
var _lit := ""
var _tried := false
## Beside the screen or on the back, and not View or Menu, sent the last press.
var _is_extra := false
## View and Menu that are down where the two are held, and whether Menu waits to
## see if View comes too.
var _down := {}
var _waits := false
## On a handheld: the name of another controller that just got its button.
var _for_other := ""
## The choices of connected controllers, to see which one got another.
var _kept := {}
## Stays while the page is drawn anew: a layer that asks for a button answers it.
var _picker: ButtonPicker
var _place: SetupPicker
## That layer, while it is open.
var _asks: Layer
var _off := Timer.new()
var _long := Timer.new()
var _look := Timer.new()


func _init(from: SetupDesk) -> void:
	super("buttons", from)
	_picker = ButtonPicker.new(desk.buttons, _ask, _about())
	_picker.ticked.connect(func() -> void:
		if is_instance_valid(_place):
			_place.moved())
	_picker.chose.connect(_chose)
	_kept = Prefs.read(UchiiButton.PADS).duplicate(true)
	_off.one_shot = true
	_off.timeout.connect(_light.bind(""))
	add_child(_off)
	_long.one_shot = true
	_long.timeout.connect(_held_long)
	add_child(_long)
	_look.wait_time = LOOK
	_look.autostart = true
	_look.timeout.connect(changed.emit)
	add_child(_look)


## In and out of the tree and not of the page, so that the buttons get their own
## work back however this goes away. See ButtonsPage.
func _enter_tree() -> void:
	desk.buttons.look_for(self, is_open)
	desk.buttons.heard.connect(_heard)


func _exit_tree() -> void:
	desk.buttons.heard.disconnect(_heard)
	desk.buttons.look_for(self, false)


func _opened() -> void:
	# What was tried counts while the player is there.
	if not is_open:
		_start_over()
	if is_inside_tree():
		desk.buttons.look_for(self, is_open)


func _notification(what: int) -> void:
	# One that is let go over another window is never heard of.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_down.clear()
		_waits = false
		_long.stop()
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_picker) and _picker.get_parent() == null:
		_picker.free()


# ---- which it is


## As UchiiButton has it, for the handheld or the controller in use. "" where
## there is only a keyboard.
static func use_of(from: SetupDesk) -> String:
	if from.buttons.is_here():
		return UchiiButton.on_handheld()
	return "" if from.pad().is_empty() else UchiiButton.of_pad(from.pad().id)


## Its name: "Legion R", "View + Menu", "F1".
static func name_of(from: SetupDesk) -> String:
	var use := use_of(from)
	return KeyHints.word("quick") if use == "" else ButtonWords.name_of(use, from.buttons.device())


## For the list of parts.
static func in_words(from: SetupDesk) -> String:
	var use := use_of(from)
	if use == UchiiButton.OFF:
		return "Nothing opens quick settings in a game"
	return "%s %s quick settings" % [name_of(from), "open" if use == PanelHold.BOTH else "opens"]


## A button of the handheld that is Steam's in games here.
static func is_only_here(from: SetupDesk) -> bool:
	return from.buttons.is_here() and UchiiButton.is_mapped(use_of(from)) and not ButtonMap.can_cover_games()


func title() -> String:
	return {"": SetupWords.ONE_KEY, PanelHold.BOTH: SetupWords.TWO_BUTTONS, UchiiButton.OFF: SetupWords.NO_BUTTON}.get(use_of(desk), SetupWords.ONE_BUTTON)


func sub() -> String:
	match use_of(desk):
		"": return SetupWords.OPENS_KEY
		PanelHold.BOTH: return SetupWords.OPEN_TOGETHER
		PanelHold.GUIDE: return SetupWords.OPENS_HELD
		UchiiButton.OFF: return SetupWords.OPENS_NOT % ButtonIcons.word("view")
	return SetupWords.OPENS_HERE if is_only_here(desk) else SetupWords.OPENS


func look() -> Array:
	return [desk.buttons.device(), desk.buttons.how, desk.pad(), use_of(desk), _lit, _tried, _for_other, _down.keys()]


# ---- choosing


## What the choices are about, see ButtonPicker.
func _about() -> Dictionary:
	return {} if desk.buttons.is_here() else {"id": "", "name": "", "for_all": true}.merged(desk.pad(), true)


func _ask(layer: Layer) -> void:
	_asks = layer
	_start_over()
	desk.tools.open.call(layer)


func _is_asking() -> bool:
	return is_instance_valid(_asks) and not _asks.is_queued_for_deletion()


func _chose() -> void:
	var now: Dictionary = Prefs.read(UchiiButton.PADS)
	_start_over()
	if desk.buttons.is_here():
		for id_: Variant in now:
			if now[id_] != _kept.get(id_):
				_for_other = str(now[id_].name)
	_kept = now.duplicate(true)
	desk.use_controls.call()
	changed.emit()
	# The page says so by itself when a button confirmed it.
	if on and not (is_instance_valid(_place) and _place.is_busy):
		on.picked.emit()


func _start_over() -> void:
	_lit = ""
	_tried = false
	_for_other = ""
	_down.clear()
	_waits = false
	_long.stop()


# ---- trying it


func _input(e: InputEvent) -> void:
	if not is_open or _is_asking():
		return
	# The page keeps this key from opening anything.
	if use_of(desk) == "" and e is InputEventKey and e.pressed and not e.echo and e.keycode == KeyHints.key_of("quick"):
		_held_long()
		return
	var id_ := ExtraButtons.pressed_by(e)
	if e.is_pressed():
		_is_extra = id_ != "" and id_ not in BOTH
	if id_ == "":
		return
	if desk.buttons.is_here() and e is InputEventJoypadButton and not ButtonIcons.is_own_pad(e.device):
		return
	if use_of(desk) == PanelHold.BOTH and id_ in BOTH:
		_hold(id_, e.is_pressed())
	elif desk.buttons.is_here():
		if e.is_pressed():
			_light(id_)
		elif id_ == _lit:
			_off.start(STAYS)


## A button of a connected controller, which Godot may know nothing of.
func _heard(pad: Dictionary, button: int, down: bool) -> void:
	if pad.own or pad.copy:
		return
	if down:
		desk.use_pad(pad.id)
	if not is_open or _is_asking() or desk.buttons.is_here():
		return
	var use := use_of(desk)
	if use == PanelHold.GUIDE and button == PadWatch.GUIDE:
		if down:
			_long.start(PanelHold.LONG / 1000.0)
		else:
			_long.stop()
	elif down and UchiiButton.key_of(use) == button:
		_held_long()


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
	_for_other = ""
	_tried = _tried or id_ == use_of(desk)
	changed.emit()


## Menu leaves the setup, but not when it is one of the two to hold: that is
## clear only once it is let go. And the handheld's own buttons do nothing here
## but light up.
func press(action: String) -> bool:
	if action != "menu" or KeyHints.on:
		return false
	if desk.buttons.is_here() and (_is_extra or (_lit != "" and _lit == use_of(desk))):
		return true
	if use_of(desk) == PanelHold.BOTH and _down.has("menu"):
		_waits = not _down.has("view")
		return true
	return false


# ---- how it looks


func _put_picker(at: Rect2) -> void:
	_place = SetupPicker.new("choices", _picker, at, is_small)
	on._put_place(_place)


## Out of the last drawing, which goes away with all that is in it. There may be
## no place for it in the next one.
func _take_picker() -> void:
	if _picker.get_parent():
		_picker.get_parent().remove_child(_picker)


func draw() -> void:
	_take_picker()
	_picker.columns = 3
	_picker.about(_about())
	if desk.buttons.is_here():
		_draw_device()
	else:
		_draw_keys(Rect2(SetupLayer.LEFT, SetupLayer.TOP, on._wide(), HIGH))
	# Nothing to choose without a controller.
	if use_of(desk) != "":
		_put_picker(Rect2(SetupLayer.LEFT, LOW, on._wide(), _picker.tall() + SetupPicker.PAD * 2))


## Here the choices need the room, so the drawing is left out.
func draw_small(at: Rect2) -> void:
	_take_picker()
	if use_of(desk) == "":
		_draw_keys(Rect2(at.position, Vector2(at.size.x, 200)))
		return
	_picker.columns = 2
	_picker.about(_about())
	var tall := _picker.tall()
	if desk.buttons.is_here():
		var words := _tip()
		_words_in(on._page, words[0], words[1] if _is_tip_first() else _then(), at.position + Vector2(18, 0), at.size.x - 30, _is_it())
	else:
		_draw_keys(Rect2(at.position, Vector2(at.size.x, at.size.y - tall - 12)))
	_put_picker(Rect2(at.position.x, at.end.y - tall, at.size.x, tall))


## The player just did something that the tip answers.
func _is_tip_first() -> bool:
	return _lit != "" or _tried or _for_other != "" or desk.buttons.how == "failed"


func _is_it() -> bool:
	return _tried and _for_other == "" and _lit in ["", use_of(desk)]


func _tip() -> Array:
	var use := use_of(desk)
	var name_ := name_of(desk)
	if _for_other != "":
		return [_for_other, SetupWords.FOR_OTHER]
	if desk.buttons.how == "failed":
		return [name_, SetupWords.NOT_SET]
	if _lit != "" and _lit != use:
		var said := ButtonWords.inside(ExtraButtons.in_words(_lit, desk.buttons.device()))
		return [name_, (SetupWords.NOT_ANY if use == UchiiButton.OFF else SetupWords.NOT_IT) % said]
	if use == UchiiButton.OFF:
		return [name_, SetupWords.CHOOSE_ONE]
	if use == PanelHold.BOTH:
		return [name_, SetupWords.TRIED_BOTH if _tried else SetupWords.TRY_BOTH]
	return [name_, SetupWords.TRIED if _tried else SetupWords.TRY]


## What came of the others.
func _then() -> String:
	return SetupWords.ONLY_HERE if is_only_here(desk) else " ".join(ButtonWords.explain(use_of(desk), desk.buttons.device()))


func _draw_device() -> void:
	var device := desk.buttons.device()
	var use := use_of(desk)
	var at := Vector2(roundf((on.size.x - Handheld.SIZE.x * SCALE) / 2), SetupLayer.TOP)
	var picture := HandheldPicture.new(device.shape)
	picture.scale = Vector2.ONE * SCALE
	picture.lit = _lit if _lit != "" else use
	var left := Rect2(Vector2(SetupLayer.LEFT, at.y), CARD)
	var right := Rect2(Vector2(on.size.x - SetupLayer.LEFT - CARD.x, at.y), CARD)
	# What is said about it stands on the side where it is.
	var has_line: bool = device.shape.ways.has(use)
	var is_left: bool = has_line and device.shape.keys[use].get_center().x < Handheld.SIZE.x / 2
	var tip := left if is_left else right
	if has_line:
		picture.cards[use] = Rect2((tip.position - at) / SCALE, tip.size / SCALE)
	on._put(picture, at)
	if device.shape.keys.is_empty():
		var l := Look.label("The drawing does not show where it is on yours.", 17, 700, Look.c.muted)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		on._put(l, at + device.shape.screen.position * SCALE + Vector2(20, 0), device.shape.screen.size * SCALE - Vector2(40, 0))
	var words := _tip()
	_card(tip, words[0], words[1], _is_it())
	_card(Rect2((right if is_left else left).position, Vector2(CARD.x, HIGH)), SetupWords.THEN, _then())


func _card(at: Rect2, head: String, text: String, is_it := false) -> void:
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(Look.c.panel.lerp(Look.c.accent, 0.28) if is_it else Look.c.panel, 26, 24))
	on._put(back, at.position, at.size)
	_words_in(back, head, text, Vector2(20, 12), at.size.x - 36, is_it)


func _words_in(to: Control, head: String, text: String, at: Vector2, wide: float, is_it: bool) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	row.add_child(Look.label(head, 18 if head.length() > 20 else 22, 900))
	if is_it:
		row.add_child(StatusPill.badge("good", 24))
	row.position = at
	to.add_child(row)
	on._words(to, text, 17, at + Vector2(0, 34), wide, Look.c.text if is_it else Look.c.muted)


## What to press or hold, large, without a place on any controller.
func _draw_keys(at: Rect2) -> void:
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(Look.c.panel, 34, 0 if is_small else 24))
	on._put(back, at.position, at.size)
	var use := use_of(desk)
	var big := 72.0 if is_small else 104.0
	var x := 20.0 if is_small else 60.0
	var middle := at.size.y / 2 - (0.0 if is_small else 14.0)
	var marks: Array = ["icon:hand-pointing"]
	match use:
		"": marks = [KeyHints.short("quick")]
		PanelHold.BOTH: marks = BOTH.map(func(id_: String) -> String: return ButtonIcons.mark(id_))
		PanelHold.GUIDE: marks = ["icon:power"]
		UchiiButton.OFF: marks = ["icon:prohibit"]
	for i in marks.size():
		var lit: bool = _tried or (use == PanelHold.BOTH and _down.has(BOTH[i]))
		var fill: Color = Look.c.accent if lit else Look.c.well if use == UchiiButton.OFF else Look.c.text
		var ink: Color = Look.on_accent if lit else Look.c.muted if use == UchiiButton.OFF else Look.c.bg
		var key := Panel.new()
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# A key is less round than a button.
		key.add_theme_stylebox_override("panel", Look.box(fill, big / 5 if use == "" else big / 2))
		key.size = Vector2.ONE * big
		key.position = Vector2(x, middle - big / 2)
		back.add_child(key)
		if marks[i].begins_with("icon:"):
			var sign_ := Look.icon(marks[i].trim_prefix("icon:"), big * 0.48, ink)
			sign_.position = Vector2.ONE * big * 0.26
			sign_.size = Vector2.ONE * big * 0.48
			key.add_child(sign_)
		else:
			_centred(key, marks[i], roundi(big * 0.34), ink, Rect2(Vector2.ZERO, key.size))
		if use == PanelHold.BOTH and not is_small:
			_centred(back, ButtonIcons.word(BOTH[i]), 17, Look.c.muted, Rect2(x - 20, middle + big / 2 + 4, big + 40, 26))
		x += big
		if i < marks.size() - 1:
			var plus := Look.icon("plus", 30, Look.c.muted)
			plus.position = Vector2(x + 16, middle - 15)
			plus.size = Vector2(30, 30)
			back.add_child(plus)
			x += 62
	x += 24 if is_small else 60
	var lines := _lines()
	var wide := at.size.x - x - 20
	on._words(back, lines[0], 20 if is_small else 30, Vector2(x, middle - (50 if is_small else 46)), wide, Look.c.text, 900)
	on._words(back, lines[1], 16 if is_small else 20, Vector2(x, middle - (18 if is_small else -2)), wide, Look.c.muted)


func _centred(to: Control, text: String, points: int, ink: Color, at: Rect2) -> void:
	var l := Look.label(text, points, 800, ink)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = at.position
	l.size = at.size
	to.add_child(l)


## Beside them: what to do, and when.
func _lines() -> Array:
	var use := use_of(desk)
	match use:
		"": return ["Press " + KeyHints.word("quick"), (SetupWords.TRIED if _tried else SetupWords.TRY) + " " + SetupWords.CONNECT]
		UchiiButton.OFF: return ["None", SetupWords.CHOOSE_ONE]
		PanelHold.BOTH: return ["Hold " + PanelHold.both_name(), SetupWords.HALF_A_SECOND + " " + (SetupWords.TRIED_BOTH if _tried else SetupWords.TRY_BOTH)]
		# Steam may hear this one too, so nothing promises that it only lights up.
		PanelHold.GUIDE: return ["Hold the " + PanelHold.guide_name(), SetupWords.HALF_A_SECOND + (" " + SetupWords.TRIED if _tried else "")]
	return ["Press " + ButtonWords.name_of(use, {}), "On your %s. %s" % [desk.pad().name, SetupWords.TRIED if _tried else SetupWords.TRY]]
