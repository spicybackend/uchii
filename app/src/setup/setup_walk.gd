class_name SetupWalk
extends SetupLayer
## The setup step by step. A step with nothing to ask is left out, which is
## decided only when the player comes to it: what Uchii still finds never takes
## a page away.

## It is over. `skipped`: before the last page.
signal ended(skipped: bool)
## The player is at this step now.
signal came_to(step: String)

## After the first page nothing is heard for so long, in milliseconds: one press
## can arrive twice, as a button and as a key, and must not go on to the next.
const DEAF := 300

var desk: SetupDesk
## It is not the first time: nothing is noted, and leaving goes back.
var is_again := false
var part: SetupPart
var step := ""
var _deaf_until := 0
## The player leaves this step at the end of the frame. Nothing more counts then.
var _is_leaving := false
## The steps the player went through, for the ticks at the top.
var _seen := {}


func _init(from: SetupDesk, at: String, again := false) -> void:
	super()
	desk = from
	is_again = again
	_to(at)


static func make(id: String, from: SetupDesk) -> SetupPart:
	match id:
		"hello": return HelloPart.new(from)
		"games": return GamesPart.new(from)
		"emulators": return EmulatorsPart.new(from)
		"look": return LookPart.new(from)
		"buttons": return ButtonsPart.new(from)
		"accounts": return AccountsPart.new(from)
	return ReadyPart.new(from)


func _to(id: String) -> void:
	if part:
		remove_child(part)
		part.queue_free()
	step = id
	_seen[id] = true
	part = make(id, desk)
	part.on = self
	part.changed.connect(update)
	part.done.connect(_done_with.bind(part))
	_is_leaving = false
	_was = {}
	_scrolls = {}
	_on = ""
	_drawn = []
	add_child(part)
	var from := part.start()
	_on = from[0]
	_was[_on] = from[1]
	update()
	came_to.emit(id)


## The next step that way which has something to ask, or "".
func _beside_step(by: int) -> String:
	var at := SetupStart.STEPS.find(step) + by
	while at in range(SetupStart.STEPS.size()):
		var id := SetupStart.STEPS[at]
		if id != "emulators" or EmulatorsPart.is_needed(desk):
			return id
		at += by
	return ""


## One press can come as a button and as a key, both in one frame: the second
## would skip a step.
func _done_with(from: SetupPart) -> void:
	if from == part and not _is_leaving:
		_is_leaving = true
		_next.call_deferred()


func _end(skipped: bool) -> void:
	_is_leaving = true
	ended.emit(skipped)


func _next() -> void:
	if is_queued_for_deletion():
		return
	var to := _beside_step(1)
	if step == "hello":
		_deaf_until = Time.get_ticks_msec() + DEAF
		Mouse.page_changed()
	if to == "":
		_end(false)
	else:
		_to(to)
		picked.emit()


func _back() -> void:
	var to := _beside_step(-1)
	if to != "":
		_to(to)
		ticked.emit()


# ---- the controller


func keeps(action: String) -> bool:
	return action == "quick"


func press(action: String) -> void:
	if _is_leaving or Time.get_ticks_msec() < _deaf_until:
		return
	if part.press(action):
		return
	match action:
		"menu", "leave": _end(true)
		"back": _back()
		"page_left":
			if step != "hello":
				_back()
		"page_right":
			if step not in ["hello", "ready"]:
				_next()
		_: super(action)


func move(way: Vector2i) -> void:
	if Time.get_ticks_msec() >= _deaf_until:
		super(way)


func _did(place: SetupPlace, by: int) -> void:
	if _is_leaving or part.did(place, by):
		return
	if place.id == "buttons":
		part.pressed_button(place.item())
	else:
		place.press(by)


func left_hints() -> Array:
	return [["menu", SetupWords.LEAVE if is_again else SetupWords.SKIP]] if step != "ready" else []


func hints() -> Array:
	if step == "hello":
		return part.hints()
	var out := [["back", "Back"]]
	if step != "ready":
		out = [["page_left", ""], ["page_right", "Step"]] + out
	out.append_array(part.hints())
	var does_ := _does()
	return out + ([["accept", does_]] if does_ != "" else [])


func _does() -> String:
	if _on == "buttons" and here():
		return {"next": "Done" if step == "ready" else "Next", "later": "Next", "install": "Install"}.get(here().item(), "Choose")
	return part.does(here()) if here() else ""


# ---- how it looks


func _look() -> Array:
	return [step, part.title(), part.sub(), part.look(), part.buttons(), _names()]


## The steps at the top. That of the emulators only when it is needed, or the
## player is there.
func _names() -> Array:
	return SetupWords.STEPS.keys().filter(func(id: String) -> bool: return id != "emulators" or step == id or EmulatorsPart.is_needed(desk))


func _draw_page() -> void:
	if step not in ["hello", "ready"]:
		_draw_steps()
	if part.title() != "":
		_put_title(part.title(), part.sub())
	part.draw()
	var all := part.buttons()
	if not all.is_empty():
		_put_place(SetupButtons.new("buttons", all, Vector2(size.x - LEFT, size.y - BUTTONS)))


func _draw_steps() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	var now := SetupStart.STEPS.find(step)
	for id: String in _names():
		var here_ := id == step
		var ink: Color = Look.c.text if here_ else Look.c.muted
		var mark: Control
		if SetupStart.STEPS.find(id) < now:
			mark = Look.icon("check", 17, ink)
		else:
			mark = Panel.new()
			mark.custom_minimum_size = Vector2(9, 9)
			mark.size_flags_vertical = SIZE_SHRINK_CENTER
			mark.mouse_filter = MOUSE_FILTER_IGNORE
			mark.add_theme_stylebox_override("panel", Look.box(Look.c.line if here_ else Color(Look.c.muted, 0.5), 5))
		var side := 16 if here_ else 10
		var pill := Look.pill([mark, Look.label(SetupWords.STEPS[id], 16, 800, ink)], 40, Look.c.panel if here_ else Color(Look.c.panel, 0.0), side, side, 7)
		if not here_:
			on_tap(pill, _jump.bind(id))
			light(pill)
		row.add_child(pill)
	_put(row, Vector2(size.x - LEFT - 720, 26), Vector2(720, 40))


func _jump(id: String) -> void:
	if _is_leaving:
		return
	_is_leaving = true
	_to.call_deferred(id)
	ticked.emit()
