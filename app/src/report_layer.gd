class_name ReportLayer
extends Layer
## Shows a report as it is, before anything is sent, and the two ways to send it.

var _kind: String
var _text: String
var _reports: Reports
var _link := ReportLink.new()
## "" before, then "sending", "sent" or "failed".
var _state := ""
var _scroll: ScrollContainer


func _init(kind: String, reports: Reports) -> void:
	super()
	covers = true
	_kind = kind
	_text = Problems.report(kind)
	_reports = reports
	_link.kind = kind
	_link.text = _text
	add_child(_link)


func _ready() -> void:
	_link.start()
	refresh()


func hints() -> Array:
	return [["back", "Close"]] + ([["accept", "Try again" if _state == "failed" else "Send"]] if _can_send() else [])


func _can_send() -> bool:
	return Reports.is_possible() and _state in ["", "failed"]


func move(way: Vector2i) -> void:
	_scroll.scroll_vertical += way.y * 90


func press(action: String) -> void:
	match action:
		"back", "menu": closed.emit()
		"accept":
			if _can_send():
				_show("sending")
				_reports.send(_kind, _text, func(good: bool) -> void:
					if is_instance_valid(self):
						_show("sent" if good else "failed"))


func _show(state: String) -> void:
	_state = state
	refresh()
	ticked.emit()


func refresh() -> void:
	var at := _scroll.scroll_vertical if _scroll else 0
	for n in get_children():
		if n != _link:
			remove_child(n)
			n.queue_free()
	var both := HBoxContainer.new()
	both.set_anchors_preset(PRESET_FULL_RECT)
	both.offset_left = 36
	both.offset_right = -36
	both.offset_top = 28
	both.offset_bottom = -84
	both.add_theme_constant_override("separation", 36)
	both.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(both)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 12)
	both.add_child(left)
	left.add_child(Look.label("Report a problem", 28, 900))
	left.add_child(_words("This is all it says. Names of games, files and people are left out.", 18))
	var card := PanelContainer.new()
	var b := Look.box(Look.c.panel, 24)
	b.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", b)
	card.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(card)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	card.add_child(_scroll)
	var text := _words(_text, 15)
	text.add_theme_color_override("font_color", Look.c.text)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(text)
	_scroll.set_deferred("scroll_vertical", at)

	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 320
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 12)
	both.add_child(right)
	if Reports.is_possible():
		var says: String = {"": "Send", "sending": "Sending", "sent": "Sent, thank you", "failed": "Try again"}[_state]
		var send := Look.pill([Look.icon("check" if _state == "sent" else "paper-plane-tilt", 24, Look.on_accent), Look.label(says, 20, 900, Look.on_accent)], 56, Look.c.accent, 24, 28)
		send.size_flags_horizontal = SIZE_SHRINK_CENTER
		on_tap(send, press.bind("accept"))
		right.add_child(send)
		right.add_child(_middle(_words("It could not be sent. Are you online?" if _state == "failed" else "It goes to Uchii's maker only. No account needed.", 16)))
	if _link.url != "":
		right.add_child(_middle(_words("Or scan this with your phone, to say more on GitHub.", 16)))
		right.add_child(AccountsLayer.CodePicture.new(QrCode.make(_link.url)))


func _middle(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _words(text: String, points: int) -> Label:
	var l := Look.label(text, points, 700, Look.c.muted)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 300
	return l
