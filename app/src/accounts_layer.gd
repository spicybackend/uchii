class_name AccountsLayer
extends Layer
## Shows the code to scan for adding keys, and whether each service took them.

## A key was accepted, or removed.
signal account_changed(service: String)
## How a service took its key.
signal checked(service: String, how: String)

const SAYS := {
	"": "Not set up", "checking": "Checking", "ok": "Connected",
	"refused": "Key not accepted", "offline": "Could not be reached",
}

var _link := PhoneLink.new()
var _pair: RommPair
var _romm: RommLibrary
var _check: Dictionary
var _state := {}
var _at := 0
var _rows: Array[PanelContainer] = []
## What there is to say about the row the player is on.
var _notes: Array[Label] = []


## `check`: for each service, a function that calls back with how it went.
## `on`: the service to begin at.
func _init(check: Dictionary, romm: RommLibrary, on := "") -> void:
	super()
	_at = maxi(0, Accounts.SERVICES.keys().find(on))
	_check = check
	_romm = romm
	_pair = RommPair.new(romm.api)
	for id: String in Accounts.SERVICES:
		_state[id] = ""
	_link.pages["romm"] = func() -> Array: return RommPhone.page(_pair, _link.form_of("romm", {"address": _pair.typed}))
	_link.got.connect(func(service: String, values: Dictionary) -> void:
		if service == "romm":
			_at = Accounts.SERVICES.keys().find("romm")
			_pair.start(values.get("address", ""))
			return
		Accounts.write(service, values)
		_try(service))
	_pair.changed.connect(func() -> void:
		_state.romm = _pair.state
		refresh()
		# The player looks at the phone, and the footer has other buttons now.
		ticked.emit())
	_romm.changed.connect(_mark)
	_pair.paired.connect(func() -> void: account_changed.emit("romm"))
	add_child(_link)
	add_child(_pair)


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
		if not is_instance_valid(self) or _state[service] != "checking":
			return
		_state[service] = how
		refresh()
		checked.emit(service, how)
		if how == "ok":
			account_changed.emit(service))


func hints() -> Array:
	if _is_pairing():
		return [["back", "Close"], ["options", "Stop"]]
	if Accounts.has(_id()):
		return [["back", "Close"], ["options", "Remove" if _id() == "romm" else "Remove key"], ["accept", "Check again"]]
	if _id() == "romm" and _pair.can_repeat():
		return [["back", "Close"], ["accept", "Try again"]]
	return [["back", "Close"]]


func _is_pairing() -> bool:
	return _id() == "romm" and _pair.is_busy()


func move(way: Vector2i) -> void:
	_go(clampi(_at + way.y, 0, _rows.size() - 1))


func _go(to: int) -> void:
	if to != _at:
		_at = to
		_mark()
		ticked.emit()


func press(action: String) -> void:
	match action:
		"back", "menu": closed.emit()
		"accept":
			if _is_pairing():
				return
			if Accounts.has(_id()):
				_try(_id())
			elif _id() == "romm" and _pair.can_repeat():
				_pair.repeat()
		"options":
			if _is_pairing():
				_pair.stop()
				ticked.emit()
			elif Accounts.has("romm") and _id() == "romm":
				_pair.forget()
				account_changed.emit("romm")
				ticked.emit()
			elif Accounts.has(_id()):
				Accounts.forget(_id())
				_state[_id()] = ""
				refresh()
				account_changed.emit(_id())
				ticked.emit()


func _id() -> String:
	return Accounts.SERVICES.keys()[_at]


func refresh() -> void:
	for n in get_children():
		if n not in [_link, _pair]:
			remove_child(n)
			n.queue_free()
	_rows.clear()
	_notes.clear()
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
	# Room for the longest of them, so that the card does not change its size
	# from row to row.
	for one: Array in [[17, 76], [15, 44]]:
		var note := _words("", one[0])
		note.custom_minimum_size.y = one[1]
		note.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		left.add_child(note)
		_notes.append(note)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 12)
	both.add_child(right)
	if _pair.state == "waiting":
		right.add_child(CodePicture.new(QrCode.make(_pair.link)))
		right.add_child(_address(_pair.link))
	elif _link.url == "":
		right.add_child(_words("Connect to Wi-Fi first, then open this screen again.", 18))
	else:
		right.add_child(CodePicture.new(QrCode.make(_link.url)))
		right.add_child(_address(_link.url))
	_mark()


func _address(url: String) -> Label:
	var l := _words(url, 14)
	l.custom_minimum_size.x = 300
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## The key is good for games, but the player wants to keep saves there too, or
## to send games: what to say about that, or "". A key that was asked for and
## refused by the server is not worth another try.
func _wants_more() -> String:
	if not Accounts.has("romm") or _state.romm not in ["ok", "checking", ""]:
		return ""
	if Prefs.read(RommSaves.KEEP) and Accounts.read("romm", "saves") != "yes":
		return RommWords.SAVES_AGAIN
	return SendMenus.AGAIN if Prefs.read(RommSend.SEND) and Accounts.read("romm", "send") == "" else ""


## The two lines below the rows.
func _about() -> Array[String]:
	if _id() != "romm":
		return ["To add or change a key, scan the code with your phone and paste it there. The phone must be on the same Wi-Fi. Any computer on it works too.",
			"Keys stay on this device and are only sent to their own service. The page closes when you leave this screen."]
	if _state.romm in ["left", "left_here"]:
		return [RommWords.long(_state.romm), ""]
	if _wants_more() != "":
		return [_wants_more(), RommWords.PLAIN if RommAddress.is_plain(Accounts.read("romm", "address")) else RommWords.PRIVATE]
	var says: String = RommWords.found(_romm) if _state.romm in ["ok", "checking"] else RommWords.long(_state.romm)
	var address := _pair.link if _pair.link != "" else Accounts.read("romm", "address")
	return [says, RommWords.PLAIN if RommAddress.is_plain(address) else RommWords.PRIVATE]


static func _words(text: String, points: int) -> Label:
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
	var how: String = RommWords.short("rights" if _wants_more() != "" else _state[id]) if id == "romm" else SAYS[_state[id]]
	row.add_child(Look.label(how, 17, 800, Look.c.text if _state[id] == "ok" else Look.c.muted))
	var p := PanelContainer.new()
	p.custom_minimum_size.y = 80
	p.add_child(row)
	p.gui_input.connect(func(e: InputEvent) -> void:
		if clicked(e):
			_at = i
			_mark()
			ticked.emit()
			if Mouse.in_use:
				press("accept"))
	on_hover(p, _go.bind(i))
	_rows.append(p)
	return p


func _mark() -> void:
	for i in _rows.size():
		_rows[i].add_theme_stylebox_override("panel", Look.row_box(i == _at))
	for i in _notes.size():
		_notes[i].text = _about()[i]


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
