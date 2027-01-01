class_name PocketWidget
extends Panel
## Draws a widget the Pocket way: a soft card with a round face. Another theme
## has its own class like this one, over the same HomeWidget and WidgetFacts.

const UNIT := Vector2(131, 131)
const GAP := 20.0

var _art: Art
var _facts: WidgetFacts
var _widget: HomeWidget
## How large to draw: 1 is a card of the size it was designed for.
var _u := 1.0
var _ink: Color
var _soft: Color
var _body: MarginContainer
var _time: Label
var _date: Label
var _face: ClockFace
## The round play button and the sign on it.
var _play_sign: Array[Control] = []
var _ring: Ring
var _left: Label
var _left_note: Label
## Of the tile, for what fills it to the edge.
var _radius := 0.0
var _pictures := {}


func _init(w: HomeWidget, rows: int, px: Vector2, radius: float, facts: WidgetFacts, art: Art, now: Dictionary) -> void:
	_art = art
	_facts = facts
	_widget = w
	size = px
	_radius = radius
	mouse_filter = MOUSE_FILTER_IGNORE
	# With one row a wide widget gets a square tile, so it shows its large form.
	var form := "L" if rows == 1 and w.size == "M" else w.size
	var cells: Vector2i = HomeLayout.CELLS[2][form]
	var designed := UNIT * Vector2(cells) + Vector2(cells - Vector2i.ONE) * GAP
	_u = minf(px.x / designed.x, px.y / designed.y)
	_ink = Look.c.text
	_soft = Color(_ink, 0.78)
	add_theme_stylebox_override("panel", Look.box(Look.c.tints[w.tint], radius, 8))
	_body = MarginContainer.new()
	_body.set_anchors_preset(PRESET_FULL_RECT)
	_body.mouse_filter = MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		_body.add_theme_constant_override("margin_" + side, int((12 if form == "S" else 18) * _u))
	add_child(_body)
	call("_%s_%s" % [w.kind, form.to_lower()])
	art.loaded.connect(_art_came)
	tick(now)


## Called every few seconds while the home screen shows.
func tick(now: Dictionary) -> void:
	if _time:
		_time.text = SystemStatus.digits(now)
	if _date:
		_date.text = "%s %d %s" % [["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][now.weekday], now.day, PlayDays.MONTHS[now.month - 1]]
	if _face:
		_face.show_time(now.hour, now.minute)
	if _ring:
		_show_battery()


# ---- clock


func _clock_s() -> void:
	_face = ClockFace.new(_ink)
	_body.add_child(_face)


func _clock_m() -> void:
	var col := _column(-4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	# The digits sit low in their line.
	_body.add_theme_constant_override("margin_bottom", int(30 * _u))
	_time = _text(col, "", 58, 900)
	_date = _text(col, "", 19, 800, _soft)
	_center([_time, _date])


func _clock_l() -> void:
	var col := _column(10)
	_face = ClockFace.new(_ink)
	_face.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(_face)
	_date = _text(col, "", 20, 800)
	_center([_date])


# ---- continue playing


func _resume_s() -> void:
	if _facts.last == null:
		_say("Nothing to continue yet")
		return
	_fill_with(_facts.last, "tile")
	_badge(44)


func _resume_m() -> void:
	if _facts.last == null:
		_say("Play something, then continue it from here")
		return
	var g := _facts.last
	var pic := _picture(g, 95)
	_one(pic, "Continue", g.plain_title(), WidgetFacts.hours(g.minutes) if g.minutes > 0 else "")
	_badge(38)


func _resume_l() -> void:
	if _facts.last == null:
		_say("Play something, then continue it from here")
		return
	_fill_with(_facts.last, "tile")
	_badge(64)
	_tag(_facts.last.plain_title(), 96)


## The game's picture over the whole card.
func _fill_with(g: Game, kind: String) -> void:
	var pic := RoundedPicture.new(_radius, 6 * _u, Look.c.panel)
	pic.set_anchors_preset(PRESET_FULL_RECT)
	pic.texture = _art.want(kind, g)
	_pictures[kind + "/" + g.key()] = pic
	add_child(pic)
	move_child(pic, 0)


## A round play sign in the lower right corner.
func _badge(points: float) -> void:
	var px := points * _u
	var b := Panel.new()
	b.mouse_filter = MOUSE_FILTER_IGNORE
	b.size = Vector2.ONE * px
	b.position = size - b.size - Vector2.ONE * 14 * _u
	add_child(b)
	var sign_ := Look.icon("play", px * 0.5, Color.WHITE)
	sign_.size = Vector2.ONE * px * 0.5
	# A triangle looks centred a little to the right.
	sign_.position = Vector2(px * 0.27, px * 0.25)
	b.add_child(sign_)
	_play_sign = [b, sign_]
	tint_play_sign()


## In the accent colour of now, which can change while the player tries some.
func tint_play_sign() -> void:
	if not _play_sign.is_empty():
		_play_sign[0].add_theme_stylebox_override("panel", Look.box(Look.c.accent, _play_sign[0].size.x / 2, 6))
		_play_sign[1].modulate = Look.on_accent


# ---- play time


func _play_time_s() -> void:
	var col := _column(-4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var big := _text(col, "%d" % (_facts.total_minutes / 60.0), 44, 900)
	_center([big, _text(col, "hours", 17, 800, _soft)])


func _play_time_m() -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(16 * _u))
	_body.add_child(row)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", int(-3 * _u))
	row.add_child(col)
	_text(col, WidgetFacts.hours(_facts.total_minutes), 34, 900)
	_text(col, "all time", 15, 800, _soft)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", int(4 * _u))
	row.add_child(right)
	_center([_text(right, "Last 7 days", 14, 800, _soft)])
	var bars := WeekBars.new(_facts, _u, _ink)
	bars.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(bars)


func _play_time_l() -> void:
	var col := _column(8)
	_text(col, "Play time", 20, 900)
	var bars := WeekBars.new(_facts, _u, _ink)
	bars.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(bars)
	for line: Array in [["Last 7 days", _facts.week_minutes], ["All time", _facts.total_minutes]]:
		var row := HBoxContainer.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		col.add_child(row)
		_text(row, line[0], 17, 800, _soft).size_flags_horizontal = SIZE_EXPAND_FILL
		_text(row, WidgetFacts.hours(line[1]), 19, 900)


# ---- play calendar


func _days_s() -> void:
	if _facts.days.any(func(m: int) -> bool: return m > 0) and size.x > UNIT.x * 2:
		# The only row there is: as large as a large one, so with its words.
		_u = size.x / (UNIT.x * 2 + GAP)
		_days("L")
	else:
		_days("S", "Fills up as\nyou play")


func _days_m() -> void:
	_days("M")


func _days_l() -> void:
	_days("L")


func _days_xl() -> void:
	_days("XL")


func _days(form: String, none := "Your days fill up here\nas you play") -> void:
	if not _facts.days.any(func(m: int) -> bool: return m > 0):
		_say(none)
		return
	var time := _widget.time_shown()
	add_child(DayChart.new(PlayDays.new(_facts, time, WeekStart.here()), time, form, size, _u, Look.c.tints[_widget.tint]))


# ---- most played


func _most_played_m() -> void:
	if _nothing_played():
		return
	var g := _facts.top[0]
	_one(_picture(g, 95), "Most played", g.plain_title(), WidgetFacts.hours(g.minutes))


func _most_played_l() -> void:
	if _nothing_played():
		return
	var col := _column(8)
	_text(col, "Most played", 20, 900)
	for g in _facts.top.slice(0, 4):
		_bar_row(col, _picture(g, 44), g.plain_title(), WidgetFacts.hours(g.minutes), float(g.minutes) / _facts.top[0].minutes)
	_fill_up(col, _facts.top.size())


func _nothing_played() -> bool:
	if not _facts.top.is_empty():
		return false
	_say("Play something and it shows up here")
	return true


# ---- achievements


func _achievements_m() -> void:
	if _facts.near.is_empty():
		_say("Unlock an achievement in Steam and it shows up here")
		return
	var g := _facts.near[0]
	_one(_picture(g, 95), "Achievements", g.plain_title(), "%d of %d" % [g.unlocked, g.achievements])


func _achievements_l() -> void:
	if _facts.near.is_empty():
		_say("Unlock an achievement in Steam and it shows up here")
		return
	var col := _column(8)
	_text(col, "Achievements", 20, 900)
	for g in _facts.near.slice(0, 4):
		_bar_row(col, _picture(g, 44), g.plain_title(), "%d of %d" % [g.unlocked, g.achievements], float(g.unlocked) / g.achievements)
	_fill_up(col, _facts.near.size())


func _retro_m() -> void:
	if _no_retro():
		return
	var r := _facts.retro
	if r.recent.is_empty():
		_one(_web_picture("", 95), r.user, "%s points" % _grouped(r.points), "RetroAchievements")
	else:
		_one(_web_picture("/Badge/%s.png" % r.recent.badge, 95), "%s points" % _grouped(r.points), r.recent.title, r.recent.game)


func _retro_l() -> void:
	if _no_retro():
		return
	var r := _facts.retro
	var col := _column(8)
	var head := HBoxContainer.new()
	head.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_child(head)
	var user := _text(head, r.user, 20, 900)
	user.size_flags_horizontal = SIZE_EXPAND_FILL
	user.clip_text = true
	user.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_text(head, "%s points" % _grouped(r.points), 17, 800, _soft)
	for g: Dictionary in r.games.slice(0, 4):
		_bar_row(col, _web_picture(g.icon, 44), g.title, "%d of %d" % [g.done, g.total], float(g.done) / maxi(1, int(g.total)))
	_fill_up(col, r.games.size())


func _no_retro() -> bool:
	if not _facts.retro.is_empty():
		return false
	_say({
		"refused": "RetroAchievements did not accept your key. Change it in Settings, under Games and accounts",
		"waiting": "Your RetroAchievements points come here once you are online",
	}.get(_facts.no_retro, "Add RetroAchievements in Settings, under Games and accounts"))
	return true


## 12345 as "12,345".
static func _grouped(n: int) -> String:
	var s := str(n)
	for at in range(s.length() - 3, 0, -3):
		s = s.insert(at, ",")
	return s


# ---- battery, photo, surprise


func _battery_s() -> void:
	_ring = Ring.new(_ink)
	_body.add_child(_ring)
	var middle := CenterContainer.new()
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	_body.add_child(middle)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(-5 * _u))
	middle.add_child(col)
	_left = _text(col, "", 23, 900)
	_left_note = _text(col, "", 13, 800, _soft)
	_center([_left, _left_note])


func _show_battery() -> void:
	var percent: int = _facts.battery[0]
	_ring.show_share(percent / 100.0 if percent >= 0 else 0.0)
	_left.text = "%d%%" % percent
	_left_note.text = "charging" if _facts.battery[1] else "plugged in" if _facts.battery[2] else ""
	if percent < 0:
		_left.text = "None"
		_left_note.text = "found"
	elif _facts.minutes_left > 0:
		@warning_ignore("integer_division")
		_left.text = "%d h %02d" % [_facts.minutes_left / 60, _facts.minutes_left % 60] if _facts.minutes_left >= 60 else "%d min" % _facts.minutes_left
		_left_note.text = "left"
	_left_note.visible = _left_note.text != ""


func _photo_m() -> void:
	_photo_l()


func _photo_l() -> void:
	if _facts.photo.is_empty():
		_say("A picture from one of your games comes here")
		return
	var pic := RoundedPicture.new(_radius, 6 * _u, Look.c.panel)
	pic.set_anchors_preset(PRESET_FULL_RECT)
	pic.texture = _art.want_file(_facts.photo.file)
	_pictures["file/" + _facts.photo.file] = pic
	add_child(pic)
	move_child(pic, 0)
	if _facts.photo.title == "":
		return
	_tag(_facts.photo.title, 0)


## A name in the lower left corner, leaving `spare` free beside it.
func _tag(text: String, spare: float) -> void:
	var holder := VBoxContainer.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	holder.alignment = BoxContainer.ALIGNMENT_END
	_body.add_child(holder)
	var words := Look.label(text, maxi(1, roundi(14 * _u)), 800)
	var most := size.x - (80 + spare) * _u
	if Look.font(800).get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(1, roundi(14 * _u))).x > most:
		words.clip_text = true
		words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.custom_minimum_size.x = most
	var tag := Look.pill([words], 30 * _u, Look.c.panel, int(13 * _u), int(13 * _u))
	tag.mouse_filter = MOUSE_FILTER_IGNORE
	tag.size_flags_horizontal = SIZE_SHRINK_BEGIN
	holder.add_child(tag)


func _surprise_s() -> void:
	var col := _column(4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var die := Look.icon("dice-five", 52 * _u, _ink)
	die.size_flags_horizontal = SIZE_SHRINK_CENTER
	col.add_child(die)
	_center([_text(col, "Surprise me", 15, 900)])


# ---- parts


## A picture with three lines beside it.
func _one(picture: Control, above: String, middle: String, below: String) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(14 * _u))
	_body.add_child(row)
	row.add_child(picture)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(col)
	_text(col, above, 15, 800, _soft)
	var name_label := _text(col, middle, 18, 900)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.max_lines_visible = 2
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var last := _text(col, below, 17, 900)
	last.clip_text = true
	last.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


## A small picture, a name, a number and a bar.
func _bar_row(col: Control, picture: Control, title: String, says: String, share: float) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(12 * _u))
	col.add_child(row)
	row.add_child(picture)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", int(4 * _u))
	row.add_child(right)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", int(8 * _u))
	right.add_child(line)
	var name_label := _text(line, title, 15, 800)
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_text(line, says, 15, 900)
	right.add_child(ShareBar.new(share, 7 * _u, _ink))


## Keeps a short list at the top, as if four rows were there.
func _fill_up(col: Control, have: int) -> void:
	for i in range(have, 4):
		var gap := Control.new()
		gap.mouse_filter = MOUSE_FILTER_IGNORE
		gap.size_flags_vertical = SIZE_EXPAND_FILL
		col.add_child(gap)


func _say(text: String) -> void:
	var l := _text(_body, text, 17, 800, _soft)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_center([l])


## `path` on RetroAchievements' picture server.
func _web_picture(path: String, points: float) -> Control:
	var p := RoundedPicture.new(points * _u * 0.2)
	p.custom_minimum_size = Vector2.ONE * points * _u
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	if path.begins_with("/"):
		p.texture = _art.want_url(Retro.PICTURES + path)
		_pictures["url/" + Retro.PICTURES + path] = p
	return p


func _column(gap: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", int(gap * _u))
	_body.add_child(col)
	return col


func _text(to: Control, text: String, points: float, weight: int, color := _ink) -> Label:
	var l := Look.label(text, maxi(1, roundi(points * _u)), weight, color)
	to.add_child(l)
	return l


func _center(labels: Array) -> void:
	for l: Label in labels:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _picture(g: Game, points: float) -> Control:
	var p := RoundedPicture.new(points * _u * 0.28)
	p.custom_minimum_size = Vector2.ONE * points * _u
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.texture = _art.want("tile", g)
	_pictures["tile/" + g.key()] = p
	return p


func _art_came(id: String, texture: Texture2D) -> void:
	if _pictures.has(id) and texture:
		_pictures[id].texture = texture


class ClockFace:
	extends Control
	var _ink: Color
	var _minutes := 0

	func _init(ink: Color) -> void:
		_ink = ink
		mouse_filter = MOUSE_FILTER_IGNORE

	func show_time(hour: int, minute: int) -> void:
		if hour * 60 + minute != _minutes:
			_minutes = hour * 60 + minute
			queue_redraw()

	func _draw() -> void:
		var mid := size / 2
		var r := minf(size.x, size.y) / 2
		draw_circle(mid, r, Color(_ink, 0.09), true, -1.0, true)
		for i in 12:
			draw_circle(mid + Vector2.UP.rotated(TAU * i / 12) * r * 0.84, r * (0.055 if i % 3 == 0 else 0.028), Color(_ink, 0.6), true, -1.0, true)
		_hand(mid, TAU * _minutes / 720.0, r * 0.46, r * 0.13, _ink)
		_hand(mid, TAU * (_minutes % 60) / 60.0, r * 0.7, r * 0.1, Look.c.line)
		draw_circle(mid, r * 0.09, _ink, true, -1.0, true)

	func _hand(mid: Vector2, angle: float, length: float, width: float, color: Color) -> void:
		var tip := mid + Vector2.UP.rotated(angle) * length
		draw_line(mid, tip, color, width, true)
		draw_circle(tip, width / 2, color, true, -1.0, true)


class WeekBars:
	extends Control
	var _facts: WidgetFacts
	var _u: float
	var _ink: Color

	func _init(facts: WidgetFacts, u: float, ink: Color) -> void:
		_facts = facts
		_u = u
		_ink = ink
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var most := maxi(60, _facts.week.max())
		var pitch := size.x / 7
		var wide := minf(pitch * 0.66, 20 * _u)
		var foot := 20 * _u
		var tall := size.y - foot
		var font := Look.font(800)
		var points := roundi(14 * _u)
		for i in 7:
			var x := pitch * i + (pitch - wide) / 2
			draw_style_box(Look.box(Color(_ink, 0.1), wide / 2), Rect2(x, 0, wide, tall))
			if _facts.week[i] > 0:
				var h := maxf(wide, tall * _facts.week[i] / most)
				draw_style_box(Look.box(Look.c.accent if i == 6 else Look.c.accent.lerp(Look.c.tints.plain, 0.4), wide / 2), Rect2(x, tall - h, wide, h))
			draw_string(font, Vector2(pitch * i, size.y - 2 * _u), _facts.week_letters[i], HORIZONTAL_ALIGNMENT_CENTER, pitch, points, Color(_ink, 1.0 if i == 6 else 0.78))


class ShareBar:
	extends Control
	var _share: float
	var _ink: Color

	func _init(share: float, tall: float, ink: Color) -> void:
		_share = share
		_ink = ink
		custom_minimum_size.y = tall
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_style_box(Look.box(Color(_ink, 0.1), size.y / 2), Rect2(Vector2.ZERO, size))
		draw_style_box(Look.box(Look.c.accent, size.y / 2), Rect2(0, 0, maxf(size.y, size.x * _share), size.y))


class Ring:
	extends Control
	var _share := 0.0
	var _ink: Color

	func _init(ink: Color) -> void:
		_ink = ink
		mouse_filter = MOUSE_FILTER_IGNORE

	func show_share(share: float) -> void:
		if share != _share:
			_share = share
			queue_redraw()

	func _draw() -> void:
		var wide := size.x * 0.1
		var r := minf(size.x, size.y) / 2 - wide / 2
		var color: Color = Look.c.accent if _share <= 0.2 else Look.c.good
		draw_arc(size / 2, r, 0, TAU, 72, Color(_ink, 0.1), wide, true)
		if _share <= 0:
			return
		var to := -PI / 2 + TAU * _share
		draw_arc(size / 2, r, -PI / 2, to, 72, color, wide, true)
		for angle: float in [-PI / 2, to]:
			draw_circle(size / 2 + Vector2.from_angle(angle) * r, wide / 2, color, true, -1.0, true)
