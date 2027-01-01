class_name SetupFresh
extends SetupLayer
## Asks before Uchii starts fresh: what goes back, what does too if the player
## ticks it, and what stays anyway. The ring is on the button that keeps all.

signal wanted(parts: Array)

const TALL := 418.0

var _ticked := {}
var _did_not_work := false


func _init() -> void:
	super()
	_on = "buttons"
	_was.buttons = "keep"


func _look() -> Array:
	return [_ticked.keys(), _did_not_work]


## It could not be written, and everything is as it was.
func say_it_did_not_work() -> void:
	_did_not_work = true
	update()


func _rows() -> Array[SettingRow]:
	var always := SettingRow.fact("always", "check", SetupWords.GOES_ALWAYS[0], "")
	always.below = SetupWords.GOES_ALWAYS[1]
	always.sign = "good"
	var out: Array[SettingRow] = [SettingRow.head(SetupWords.GOES), always, SettingRow.head(SetupWords.GOES_TICKED)]
	for id: String in SetupWords.PARTS:
		var p: Array = SetupWords.PARTS[id]
		var r := SettingRow.tick(id, p[0], p[1], _ticked.has(id), func() -> void:
			if not _ticked.erase(id):
				_ticked[id] = true)
		r.below = p[2]
		out.append(r)
	return out


func _draw_page() -> void:
	_put_title(SetupWords.FRESH_ASK, SetupWords.FRESH_SUB)
	var wide := 700.0
	_put_place(SetupCard.new("goes", _rows(), Rect2(LEFT, TOP, wide, TALL)))
	var stays: Array[SettingRow] = [SettingRow.head(SetupWords.STAYS)]
	for one: Array in SetupWords.STAYS_ALL:
		stays.append(SettingRow.fact(one[1], one[0], one[1], ""))
	_page.add_child(SetupCard.new("stays", stays, Rect2(LEFT + wide + 24, TOP, _wide() - wide - 24, TALL)))
	if _did_not_work:
		_words(_page, SetupWords.FRESH_FAILED, 18, Vector2(LEFT, size.y - BUTTONS + 22), 640, Look.c.text, 800)
	_put_place(SetupButtons.new("buttons", [{"id": "fresh", "text": SetupWords.FRESH, "icon": "arrow-counter-clockwise"}, {"id": "keep", "text": SetupWords.KEEP, "main": true}], Vector2(size.x - LEFT, size.y - BUTTONS)))


func _did(place: SetupPlace, by: int) -> void:
	if place.id != "buttons":
		place.press(by)
	elif place.item() == "keep":
		closed.emit()
	else:
		wanted.emit(_ticked.keys())


func press(action: String) -> void:
	if action in ["back", "menu"]:
		closed.emit()
	else:
		super(action)


func hints() -> Array:
	var does_ := does()
	if _on == "buttons":
		does_ = "Keep" if here() and here().item() == "keep" else SetupWords.FRESH
	return [["back", "Back"]] + ([["accept", does_]] if does_ != "" else [])
