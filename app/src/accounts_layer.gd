class_name AccountsLayer
extends Layer
## Shows the code to scan for adding keys, and whether each service took them.

## A key was accepted, or removed.
signal account_changed(service: String)

const SAYS := {
	"": "Not set up", "checking": "Checking", "ok": "Connected",
	"refused": "Key not accepted", "offline": "Could not be reached",
}

var _link := PhoneLink.new()
var _check: Dictionary
var _state := {}
var _at := 0
var _rows: Array[PanelContainer] = []


## `check`: for each service, a function that calls back with how it went.
func _init(check: Dictionary) -> void:
	super()
	_check = check
	for id: String in Accounts.SERVICES:
		_state[id] = ""
	_link.got.connect(func(service: String, values: Dictionary) -> void:
		Accounts.write(service, values)
		_try(service))
	add_child(_link)


func _ready() -> void:
	_link.start()
	refresh()
	for id: String in Accounts.SERVICES:
		if Accounts.has(id):
			_try(id)


func _try(service: String) -> void:
	_state[service] = "checking"
	refresh()
	_check[service].call(func(how: String) -> void:
		if not is_instance_valid(self):
			return
		_state[service] = how
		refresh()
		if how == "ok":
			account_changed.emit(service))


func hints() -> Array:
	if Accounts.has(_id()):
		return [["back", "Close"], ["options", "Remove key"], ["accept", "Check again"]]
	return [["back", "Close"]]


func move(way: Vector2i) -> void:
	var to := clampi(_at + way.y, 0, _rows.size() - 1)
	if to != _at:
		_at = to
		_mark()
		ticked.emit()


func press(action: String) -> void:
	match action:
		"back", "menu": closed.emit()
		"accept":
			if Accounts.has(_id()):
				_try(_id())
		"options":
			if Accounts.has(_id()):
				Accounts.forget(_id())
				_state[_id()] = ""
				refresh()
				account_changed.emit(_id())
				ticked.emit()


func _id() -> String:
	return Accounts.SERVICES.keys()[_at]


func refresh() -> void:
	for n in get_children():
		if n != _link:
			remove_child(n)
			n.queue_free()
	_rows.clear()
	_dim(0.6)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	var card := PanelContainer.new()
	var b := Look.box(Look.c.panel, 40, 24)
	b.set_content_margin_all(32)
	card.add_theme_stylebox_override("panel", b)
	middle.add_child(card)
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 40)
	card.add_child(both)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 620
	left.add_theme_constant_override("separation", 10)
	both.add_child(left)
	left.add_child(Look.label("Accounts", 28, 900))
	for i in Accounts.SERVICES.size():
		left.add_child(_row(i))
	left.add_child(_words("To add or change a key, scan the code with your phone and paste it there. The phone must be on the same Wi-Fi. Any computer on it works too.", 17))
	left.add_child(_words("Keys stay on this device and are only sent to their own service. The page closes when you leave this screen.", 15))
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 12)
	both.add_child(right)
	if _link.url == "":
		right.add_child(_words("Connect to Wi-Fi first, then open this screen again.", 18))
	else:
		right.add_child(CodePicture.new(QrCode.make(_link.url)))
		var address := _words(_link.url, 14)
		address.custom_minimum_size.x = 300
		address.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		address.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		right.add_child(address)
	_mark()


func _words(text: String, points: int) -> Label:
	var l := Look.label(text, points, 700, Look.c.muted)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 300
	return l


func _row(i: int) -> Control:
	var id: String = Accounts.SERVICES.keys()[i]
	var s: Dictionary = Accounts.SERVICES[id]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(Look.icon(s.icon, 30))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", -2)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_child(Look.label(s.name, 21, 900))
	col.add_child(Look.label(s["for"], 15, 700, Look.c.muted))
	row.add_child(col)
	var how: String = SAYS[_state[id]]
	row.add_child(Look.label(how, 17, 800, Look.c.text if _state[id] == "ok" else Look.c.muted))
	var p := PanelContainer.new()
	p.custom_minimum_size.y = 80
	p.add_child(row)
	p.gui_input.connect(func(e: InputEvent) -> void:
		if clicked(e):
			_at = i
			_mark()
			ticked.emit())
	_rows.append(p)
	return p


func _mark() -> void:
	for i in _rows.size():
		_rows[i].add_theme_stylebox_override("panel", Look.row_box(i == _at))


## Always dark on white, whatever the theme: some phones read nothing else.
class CodePicture:
	extends Control
	var _code: Array

	func _init(code: Array) -> void:
		_code = code
		custom_minimum_size = Vector2.ONE * 300
		size_flags_horizontal = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_style_box(Look.box(Color.WHITE, 24), Rect2(Vector2.ZERO, size))
		if _code.is_empty():
			return
		var dot := size.x / (_code.size() + 8)
		for y in _code.size():
			for x in _code.size():
				if _code[y][x]:
					draw_rect(Rect2((x + 4) * dot, (y + 4) * dot, dot + 0.3, dot + 0.3), Color.BLACK)
