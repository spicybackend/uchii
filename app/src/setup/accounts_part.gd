class_name AccountsPart
extends SetupPart
## The accounts: one code for the phone, and how each service took its key. The
## page for the phone runs only while the player is here and nothing covers it.

const TALL := 466.0

var _accounts: AccountsDesk


func _init(from: SetupDesk) -> void:
	super("accounts", from)


func _enter_tree() -> void:
	on.visibility_changed.connect(_opened)
	_opened()


func _exit_tree() -> void:
	on.visibility_changed.disconnect(_opened)


func _opened() -> void:
	var is_here := is_open and is_inside_tree() and on.visible
	if is_here and _accounts == null:
		_accounts = desk.accounts.call()
		_accounts.changed.connect(func() -> void: changed.emit())
		# The phone sent something: the ring goes there, as the words are about
		# the one it is on.
		_accounts.came.connect(func(service: String) -> void:
			on.be_on("services", service)
			changed.emit())
		add_child(_accounts)
		_accounts.start()
	elif not is_here and _accounts:
		# At once: a second one may open in this same moment.
		var was := _accounts
		_accounts = null
		remove_child(was)
		was.queue_free()


func title() -> String:
	return SetupWords.ACCOUNTS


func sub() -> String:
	return SetupWords.ACCOUNTS_SUB


func look() -> Array:
	return [_code(), _words(), Accounts.SERVICES.keys().map(_state)]


## What the words beside the code are about.
func _about() -> String:
	return on._was.get("services", "") if on._on == "services" else ""


func _code() -> String:
	return _accounts.code() if _accounts else ""


func _words() -> Array:
	if _accounts == null:
		return ["", SetupWords.OPEN_TO_SCAN]
	if _code() == "":
		return ["", AccountsDesk.NO_WIFI]
	if _accounts.says() != "":
		return ["", _accounts.says()]
	return [SetupWords.SCAN, SetupWords.PASTE]


## `[words, good]`.
func _state(service: String) -> Array:
	if _accounts == null:
		return [AccountsLayer.SAYS["ok" if Accounts.has(service) else ""], Accounts.has(service)]
	return [_accounts.short(service), _accounts.state[service] == "ok"]


func _services(at: Rect2, tall: float, gap: float) -> void:
	var s := Services.new("services")
	s.is_small = is_small
	s.position = at.position
	s.size = at.size
	for service: String in Accounts.SERVICES:
		var f := Service.new(service, _state(service), is_small)
		f.size = Vector2(at.size.x, tall)
		f.position.y = s.items.size() * (tall + gap)
		s.add(service, f)
	on._put_place(s)


func draw() -> void:
	var left := Rect2(SetupLayer.LEFT, SetupLayer.TOP, 400, TALL)
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(Look.c.panel, 34, 24))
	on._put(back, left.position, left.size)
	var words := _words()
	if _code() != "":
		on._put(_picture(268), left.position + Vector2(66, 24))
	var y := 302.0 if _code() != "" else 150.0
	if words[0] != "":
		var head := Look.label(words[0], 22, 900)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		on._put(head, left.position + Vector2(20, y), Vector2(360, 32))
		y += 38
	var l := on._words(on._page, words[1], 17, left.position + Vector2(30, y), 340, Look.c.muted)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_services(Rect2(left.end.x + 24, left.position.y, on._wide() - 424, TALL), 150, 8)


func draw_small(at: Rect2) -> void:
	var tall := 66.0
	_services(Rect2(at.position, Vector2(at.size.x, tall * 3 + 8)), tall, 4)
	var y := at.position.y + tall * 3 + 20
	var left := at.position.x + 18
	if _code() != "":
		on._put(_picture(150), Vector2(left, y))
		left += 172
	var words := _words()
	if words[0] != "":
		on._put(Look.label(words[0], 20, 900), Vector2(left, y + 8), Vector2(at.end.x - left, 30))
	on._words(on._page, words[1], 16, Vector2(left, y + (46 if words[0] != "" else 8)), at.end.x - left - 14, Look.c.muted)


func _picture(wide: float) -> Control:
	var p := AccountsLayer.CodePicture.new(QrCode.make(_code()))
	p.custom_minimum_size = Vector2.ONE * wide
	p.size = p.custom_minimum_size
	return p


func did(place: SetupPlace, _by: int) -> bool:
	if place.id != "services":
		return false
	if _accounts:
		_accounts.press(place.item(), "accept")
	return true


func does(place: SetupPlace) -> String:
	return "" if place.id == "services" else super(place)


func hints() -> Array:
	return _accounts.hints(_about()) if _accounts and _about() != "" else []


func press(action: String) -> bool:
	if action == "options" and _accounts and _about() != "":
		_accounts.press(_about(), action)
		return true
	return false


class Services:
	extends SetupTiles
	var is_small := false

	func mark() -> void:
		for i in faces.size():
			var on_it := is_here and i == at
			var b := Look.row_box(on_it)
			if not is_small:
				b = Look.box(Look.c.panel, 34, 24)
				b.content_margin_left = 30
				b.content_margin_right = 30
				if on_it:
					b.border_color = Look.c.line
					b.set_border_width_all(4)
			faces[i].add_theme_stylebox_override("panel", b)


## One of the services, large enough for a finger.
class Service:
	extends PanelContainer

	func _init(service: String, how: Array, small: bool) -> void:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14 if small else 22)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(row)
		var icon: String = Accounts.SERVICES[service].icon
		if small:
			row.add_child(Look.icon(icon, 28))
		else:
			var round_ := Panel.new()
			round_.add_theme_stylebox_override("panel", Look.box(Look.c.well, 32))
			round_.custom_minimum_size = Vector2(64, 64)
			round_.size_flags_vertical = SIZE_SHRINK_CENTER
			round_.mouse_filter = MOUSE_FILTER_IGNORE
			var i := Look.icon(icon, 34)
			i.position = Vector2(15, 15)
			i.size = Vector2(34, 34)
			round_.add_child(i)
			row.add_child(round_)
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", -2 if small else 2)
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		words.mouse_filter = MOUSE_FILTER_IGNORE
		words.add_child(Look.label(Accounts.SERVICES[service].name, 21 if small else 24, 900))
		words.add_child(Look.label(SetupWords.FOR[service], 16 if small else 18, 700, Look.c.muted))
		for l: Label in words.get_children():
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(words)
		if how[1]:
			row.add_child(StatusPill.badge("good", 28))
		row.add_child(Look.label(how[0], 18, 800, Look.c.text if how[1] else Look.c.muted))
