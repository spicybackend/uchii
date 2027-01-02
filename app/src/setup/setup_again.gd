class_name SetupAgain
extends SetupLayer
## The setup once more, on one page: how everything is now, and each part to
## change by itself. Nothing changes by looking at it.

## Go through all of it, step by step.
signal all_wanted
signal fresh_wanted

const LIST := 560.0
const TALL := 466.0
const PARTS: Array[String] = ["games", "emulators", "look", "buttons", "accounts"]

var desk: SetupDesk
var part: SetupPart


func _init(from: SetupDesk) -> void:
	super()
	desk = from
	_on = "list"
	_was.list = PARTS[0]
	_show_part(PARTS[0])


func _show_part(id: String) -> void:
	if part and part.id == id:
		return
	if part:
		remove_child(part)
		part.queue_free()
	part = SetupWalk.make(id, desk)
	part.on = self
	part.is_small = true
	part.is_open = false
	part.changed.connect(update)
	add_child(part)
	# What the ring was on belongs to the other part.
	for place: String in _was.keys():
		if place not in ["list", "fresh", "all"]:
			_was.erase(place)
	_scrolls = {}


func _is_in_part(place: String) -> bool:
	return place not in ["", "list", "fresh", "all"]


## The player is in the part now, or has left it. The mouse only passes over.
func _follow() -> void:
	if _on == "list" and here():
		_show_part(here().item())
	part.is_open = _is_in_part(_on)
	update()


# ---- the controller


## What is tried there opens nothing.
func keeps(action: String) -> bool:
	return action == "quick" and part is ButtonsPart and part.is_open


func move(way: Vector2i) -> void:
	super(way)
	_follow()


func press(action: String) -> void:
	if part.is_open and part.press(action):
		return
	match action:
		"back", "menu", "leave":
			if _is_in_part(_on):
				_to_list()
			else:
				closed.emit()
		_: super(action)


func _to_list() -> void:
	be_on("list", part.id)
	_follow()
	ticked.emit()


func _did(place: SetupPlace, by: int) -> void:
	# A finger or the mouse can come here straight from inside the part.
	if not _is_in_part(place.id):
		part.is_open = false
	match place.id:
		"list":
			_show_part(place.item())
			update()
			_enter_part()
		"all": all_wanted.emit()
		"fresh": fresh_wanted.emit()
		_:
			part.is_open = true
			if not part.did(place, by):
				place.press(by)


## Into the part from its row: the first thing in it.
func _enter_part() -> void:
	for p in _places:
		if _is_in_part(p.id) and p.can_be_in():
			p.come_in(Rect2(p.position, Vector2.ZERO), Vector2i.DOWN)
			be_on(p.id, p.item())
			break
	_follow()


func hints() -> Array:
	var out := [["back", "Back to the list" if _is_in_part(_on) else "Back"]]
	if _is_in_part(_on):
		out.append_array(part.hints())
	var does_ := part.does(here()) if here() and _is_in_part(_on) else "Change" if _on == "list" else "Choose"
	return out + ([["accept", does_]] if does_ != "" else [])


# ---- how it looks


func _look() -> Array:
	return [GamesPart._rows_look(_rows()), part.id, part.is_open, part.look()]


func _rows() -> Array[SettingRow]:
	var icons := {"games": "storefront", "emulators": "disc", "look": "palette", "buttons": "game-controller", "accounts": "key"}
	var out: Array[SettingRow] = []
	for id in PARTS:
		var r := SettingRow.page(id, icons[id], SetupWords.STEPS[id], "", Callable())
		r.below = SetupWords.now(id, desk)
		out.append(r)
	return out


func _draw_page() -> void:
	_put_title(SetupWords.SET_UP_AGAIN, SetupWords.AGAIN_TOP)
	var list := _put_place(SetupCard.new("list", _rows(), Rect2(LEFT, TOP, LIST, TALL))) as SetupCard
	list.marks = part.id
	var at := Rect2(LEFT + LIST + 24, TOP, _wide() - LIST - 24, TALL)
	var back := Panel.new()
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(Look.c.panel, 34, 24))
	_put(back, at.position, at.size)
	_put(Look.label(SetupWords.STEPS[part.id], 24, 900), at.position + Vector2(32, 16), Vector2(at.size.x - 64, 40))
	part.draw_small(Rect2(at.position + Vector2(14, 62), at.size - Vector2(28, 62 + 14)))
	var low := size.y - BUTTONS
	_put_place(SetupButtons.new("fresh", [{"id": "fresh", "text": SetupWords.FRESH, "icon": "arrow-counter-clockwise"}], Vector2(LEFT, low), true))
	_put_place(SetupButtons.new("all", [{"id": "all", "text": SetupWords.ALL_OF_IT, "main": true}], Vector2(size.x - LEFT, low)))
