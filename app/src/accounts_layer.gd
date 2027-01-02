class_name AccountsLayer
extends Layer
## Shows the code to scan for adding keys, and whether each service took them.

## A key was accepted, or removed.
signal account_changed(service: String)
## How a service took its key.
signal checked(service: String, how: String)

const SAYS := AccountsDesk.SAYS

var _desk: AccountsDesk
var _link: PhoneLink
var _pair: RommPair
var _romm: RommLibrary
var _state: Dictionary
var _at := 0
var _rows: Array[PanelContainer] = []
## What there is to say about the row the player is on.
var _notes: Array[Label] = []


## `check`: for each service, a function that calls back with how it went.
## `on`: the service to begin at.
func _init(check: Dictionary, romm: RommLibrary, on := "") -> void:
	super()
	_at = maxi(0, Accounts.SERVICES.keys().find(on))
	_romm = romm
	_desk = AccountsDesk.new(check, romm)
	_link = _desk.link
	_pair = _desk.pair
	_state = _desk.state
	_desk.came.connect(func(service: String) -> void:
		# RomM has more to say, which shows on its row.
		if service == "romm":
			_at = Accounts.SERVICES.keys().find("romm"))
	_desk.changed.connect(refresh)
	# The player looks at the phone, and the footer has other buttons now.
	_pair.changed.connect(ticked.emit)
	_desk.account_changed.connect(account_changed.emit)
	_desk.checked.connect(checked.emit)
	_romm.changed.connect(_mark)
	add_child(_desk)


func _ready() -> void:
	refresh()
	_desk.start()
	refresh()


func hints() -> Array:
	return [["back", "Close"]] + _desk.hints(_id())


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
		"accept", "options":
			if _desk.press(_id(), action):
				ticked.emit()


func _id() -> String:
	return Accounts.SERVICES.keys()[_at]


func refresh() -> void:
	for n in get_children():
		if n != _desk:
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
	if _desk.code() == "":
		right.add_child(_words(AccountsDesk.NO_WIFI, 18))
	else:
		right.add_child(CodePicture.new(QrCode.make(_desk.code())))
		right.add_child(_address(_desk.code()))
	_mark()


func _address(url: String) -> Label:
	var l := _words(url, 14)
	l.custom_minimum_size.x = 300
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## The two lines below the rows.
func _about() -> Array[String]:
	if _id() != "romm":
		return ["To add or change a key, scan the code with your phone and paste it there. The phone must be on the same Wi-Fi. Any computer on it works too.",
			"Keys stay on this device and are only sent to their own service. The page closes when you leave this screen."]
	if _state.romm in ["left", "left_here"]:
		return [RommWords.long(_state.romm), ""]
	if _desk.wants_more() != "":
		return [_desk.wants_more(), RommWords.PLAIN if RommAddress.is_plain(Accounts.read("romm", "address")) else RommWords.PRIVATE]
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
	row.add_child(Look.label(_desk.short(id), 17, 800, Look.c.text if _state[id] == "ok" else Look.c.muted))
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
