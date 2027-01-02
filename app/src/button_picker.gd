class_name ButtonPicker
extends Control
## The choices for the Uchii button as tiles, for the handheld itself or for a
## connected controller. One of them is any other button, which is pressed to
## choose it, see ButtonFinder. It saves the choice and says so; what page it is
## on, it does not know.

## Something was chosen, and is saved. ButtonMap.apply puts it to use.
signal chose
signal ticked

const TALL := 88.0
const GAP := 12.0
## A longer name takes two lines.
const ONE_LINE := 16
const ANOTHER := "another"
## For one controller: no choice of its own.
const SAME := "same"

## Pressing any button needs something that hears them all.
static var can_listen := OS.get_name() == "Linux"

## How many stand side by side.
var columns := 3
## Opens a layer over the page.
var open: Callable
## The player is here, so one of the tiles has the ring.
var active := true:
	set(on):
		if on != active:
			active = on
			refresh()

var _buttons: ButtonMap
## Empty for the handheld, else `{ id, name }`, with "" for any other controller.
## With `for_all` it shows what this one does, and a choice is for every one
## without its own. Only a button that was pressed stays with its controller.
var _pad: Dictionary
var _at := 0


func _init(buttons: ButtonMap, open_: Callable, pad := {}) -> void:
	_buttons = buttons
	open = open_
	_pad = pad
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size.y = tall()
	_at = maxi(_ids().find(_used()), 0)
	resized.connect(refresh)


func _ready() -> void:
	refresh()


## It is about another controller now.
func about(pad: Dictionary) -> void:
	if pad != _pad:
		_pad = pad
		_at = maxi(_ids().find(_used()), 0)
		refresh()


func tall() -> float:
	var lines := ceili(float(_ids().size()) / columns)
	return lines * TALL + (lines - 1) * GAP


# ---- for a page with a ring of its own


func items() -> Array:
	return _ids()


func item() -> String:
	return _ids()[clampi(_at, 0, _ids().size() - 1)]


## Without a word to anybody.
func be_on(id: String) -> void:
	if id in _ids() and _at != _ids().find(id):
		_at = _ids().find(id)
		refresh()


## Where each of them is, in here.
func places() -> Array:
	var wide := floorf((size.x - (columns - 1) * GAP) / columns)
	return range(_ids().size()).map(func(i: int) -> Rect2: return Rect2(i % columns * (wide + GAP), i / columns * (TALL + GAP), wide, TALL))


# ---- the choices


func _ids() -> Array:
	# The usual one first.
	var first := UchiiButton.usual()
	var out := [first, "menu", ANOTHER, "left" if first == "right" else "right", "view", UchiiButton.OFF]
	if not _pad.is_empty():
		out = [PanelHold.BOTH, PanelHold.GUIDE, ANOTHER, UchiiButton.OFF] + ([SAME] if _has_same() else [])
	return out.filter(func(id: String) -> bool: return id != ANOTHER or can_listen)


func _has_same() -> bool:
	return not _pad.is_empty() and _pad.id != "" and not _pad.get("for_all", false)


## What is chosen now, as UchiiButton has it.
func _use() -> String:
	return UchiiButton.on_handheld() if _pad.is_empty() else UchiiButton.of_pad(_pad.id)


func _used() -> String:
	if _has_same() and not UchiiButton.has_own(_pad.id):
		return SAME
	var use := _use()
	return use if use in _ids() else ANOTHER


## `[name, what it means, mark for Look.glyph, icon]`.
func _tile(id: String) -> Array:
	var use := _use()
	if id == ANOTHER:
		if _used() != ANOTHER:
			return ["Another button", "Any, just press it", "", "hand-pointing"]
		if use == PanelHold.BOTH:
			return [PanelHold.both_name(), "Hold both", "", "hand-pointing"]
		return [ButtonWords.name_of(use, _buttons.device()), "Press for another", "", "hand-pointing"]
	if not _pad.is_empty():
		return {
			PanelHold.BOTH: [PanelHold.both_name(), "Hold both", "", "circle"],
			PanelHold.GUIDE: [PanelHold.guide_name(), "Hold it", "", "circle"],
			UchiiButton.OFF: ["None", "Opens nothing", "", "prohibit"],
			SAME: ["Like any other", ButtonWords.on_pad(UchiiButton.others()), "", "circle"],
		}[id]
	var device := _buttons.device()
	match id:
		"right", "left": return [Handheld.short(device, id), _as_built(id), "", "circle"]
		"menu", "view":
			var other := Handheld.short(device, "right" if id == "menu" else "left")
			return [Handheld.short(device, id), "Trades with " + other if other.length() < 10 else "Trades places", ButtonIcons.mark(id), ""]
	return ["None", "All stay Steam's", "", "prohibit"]


## Where the two are switched, neither works as on other handhelds.
static func _as_built(id: String) -> String:
	if not UchiiButton.switched:
		return "As built"
	return "As its name says" if id == UchiiButton.usual() else "The other way round"


func _choose() -> void:
	var id: String = _ids()[_at]
	if id == ANOTHER:
		var f := ButtonFinder.new(_buttons)
		f.found.connect(_save)
		open.call(f)
		return
	if id == _used():
		return
	if _pad.is_empty():
		Prefs.write(UchiiButton.HANDHELD, id)
	elif not _has_same():
		Prefs.write(UchiiButton.OTHERS, id)
		if UchiiButton.has_own(_pad.id):
			UchiiButton.choose_for(_pad.id, "", "")
	else:
		UchiiButton.choose_for(_pad.id, _pad.name, "" if id == SAME else id)
	_say()


## It is for the controller that was pressed, whichever this is about.
func _save(answer: Dictionary) -> void:
	if answer.is_own:
		Prefs.write(UchiiButton.HANDHELD, answer.use)
	else:
		UchiiButton.choose_for(answer.id, answer.pad, answer.use)
	_say()


func _say() -> void:
	chose.emit()
	refresh()


# ---- the controller


## False when there is nothing more that way.
func move(way: Vector2i) -> bool:
	var to := Vector2i(_at % columns, _at / columns) + way
	var n := to.y * columns + to.x
	if to.x < 0 or to.x >= columns or to.y < 0 or to.y * columns >= _ids().size():
		return false
	if n >= _ids().size():
		# The last line can be shorter.
		if way.x != 0:
			return false
		n = _ids().size() - 1
	_go(n)
	return true


func is_at_top() -> bool:
	return _at < columns


func _go(to: int) -> void:
	if to != _at or not active:
		_at = to
		active = true
		refresh()
		ticked.emit()


func press() -> void:
	_choose()


## What confirming does here, for the footer.
func does() -> String:
	var id: String = _ids()[_at]
	return "Press a button" if id == ANOTHER else "" if id == _used() else "Use this"


## A finger looks first: the second tap uses it. The mouse looked already.
func _tapped(n: int) -> void:
	var is_first := (n != _at or not active) and not Mouse.in_use
	_go(n)
	if not is_first:
		_choose()


# ---- how it looks


func refresh() -> void:
	if not is_inside_tree() or size.x <= 0:
		return
	for n in get_children():
		remove_child(n)
		n.queue_free()
	var ids := _ids()
	_at = clampi(_at, 0, ids.size() - 1)
	var at := places()
	for i in ids.size():
		var p := _draw_tile(ids[i], i)
		p.position = at[i].position
		p.size = at[i].size
		add_child(p)


func _draw_tile(id: String, n: int) -> Control:
	var is_used := id == _used()
	var what := _tile(id)
	var p := PanelContainer.new()
	var b := Look.row_box(active and n == _at)
	if not (active and n == _at):
		b.bg_color = Look.c.bg
	b.content_margin_left = 14
	b.content_margin_right = 10
	p.add_theme_stylebox_override("panel", b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(row)
	var place := CenterContainer.new()
	place.custom_minimum_size.x = 30
	place.mouse_filter = MOUSE_FILTER_IGNORE
	if is_used:
		place.add_child(Look.icon("check-circle", 28))
	elif what[2] != "":
		place.add_child(Look.glyph(what[2]))
	else:
		place.add_child(Look.icon(what[3], 28))
	row.add_child(place)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -2)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(words)
	var is_long: bool = what[0].length() > ONE_LINE
	for l: Label in [Look.label(what[0], 17 if is_long else 19, 900), Look.label(what[1], 15, 700, Look.c.muted)]:
		if is_long and l.text == what[0]:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_constant_override("line_spacing", -4)
		else:
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.clip_text = true
		words.add_child(l)
	Layer.on_tap(p, _tapped.bind(n), _go.bind(n))
	return p
