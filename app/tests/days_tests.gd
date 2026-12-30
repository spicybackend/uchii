extends RefCounted
## The widget Play calendar: which day is where, what fits which size, and that
## its squares are alike and can be told apart.

var t: SceneTree


func _init(tests: SceneTree) -> void:
	t = tests


func run() -> void:
	days_right()
	clock_jumps()
	known()
	steps()
	table()
	week_start()
	choice()
	places()
	shades()
	wide_ones()
	await drawing()


static func unix(text: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(text))


## Minutes by day, as they are in the file.
func log_of(days: Dictionary, since := "") -> PlayLog:
	var file := OS.get_user_data_dir() + "/test-days.json"
	var noted := {}
	for day: String in days:
		noted[day] = {"steam:1": days[day]}
	FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify({"seen": {}, "days": noted, "since": since}))
	return PlayLog.new(file)


func facts_of(log: PlayLog, now: int, offset := 0) -> WidgetFacts:
	var none: Array[Game] = []
	return WidgetFacts.from(none, log, now, offset)


## Some minutes on every day of a long time.
func full(now: int) -> WidgetFacts:
	var days := {}
	for back in 400:
		days[PlayLog.date(PlayLog.day_number(now, 0) - back)] = [0, 20, 50, 100, 400][back % 5]
	return facts_of(log_of(days, "2020-01-01"), now)


# ---- days


func days_right() -> void:
	# New Zealand: summer time ends on 5 April 2026, a day of 25 hours, and
	# starts on 27 September, one of 23.
	var log := log_of({"2026-04-04": 1, "2026-04-05": 2, "2026-04-06": 3})
	for hour: String in ["00:00:00", "00:30:00", "12:00:00", "23:30:00", "23:59:59"]:
		var now := unix("2026-04-06T" + hour) - 12 * 3600
		t.eq(log.last_days(4, now, 12 * 3600), [0, 1, 2, 3] as Array[int], "no day twice after one of 25 hours, at " + hour)
	log = log_of({"2026-09-26": 1, "2026-09-27": 2, "2026-09-28": 3})
	for hour: String in ["00:00:00", "00:30:00", "23:59:59"]:
		var now := unix("2026-09-28T" + hour) - 13 * 3600
		t.eq(log.last_days(4, now, 13 * 3600), [0, 1, 2, 3] as Array[int], "none left out after one of 23 hours, at " + hour)
	log = log_of({"2028-02-28": 1, "2028-02-29": 2, "2028-03-01": 3})
	t.eq(log.last_days(3, unix("2028-03-01T00:00:00"), 0), [1, 2, 3] as Array[int], "29 February is a day")
	t.eq(log.last_days(1, unix("2028-02-29T23:59:59"), 0) + log.last_days(1, unix("2028-02-29T23:59:59") + 1, 0), [2, 3] as Array[int], "midnight is where the next day begins")
	t.eq([PlayLog.number_of("1970-01-02"), PlayLog.date(1), PlayLog.day_number(-1, 0)], [1, "1970-01-02", -1], "days by number")


func clock_jumps() -> void:
	var g := Game.new()
	g.store = "steam"
	g.id = "1"
	g.title = "A"
	var some: Array[Game] = [g]
	var now := unix("2027-06-10T12:00:00")
	var log := log_of({"2027-01-02": 60, "2027-06-01": 30})
	log.note(some, now, 0)
	t.eq(log.known_from(now, 0), PlayLog.number_of("2027-01-02"), "a file from before knows its first day")
	g.minutes = 10
	var far := unix("2035-01-01T00:00:00")
	g.last_played = far
	log.note(some, far, 0)
	t.eq([log.last_days(10, now, 0)[0], log.known_from(now, 0)], [30, PlayLog.number_of("2027-01-02")], "a clock that jumps ahead loses nothing")
	g.minutes = 20
	g.last_played = 0
	log.note(some, 100, 0)
	t.eq(log.known_from(now, 0), PlayLog.number_of("2027-01-02"), "nor does one that is not set yet make it older")
	log = log_of({})
	g.minutes = 0
	log.note(some, 100, 0)
	t.eq(log.known_from(now, 0), PlayLog.day_number(now, 0), "but such a clock is not when Uchii began")
	log.note(some, far, 0)
	log.note(some, now, 0)
	t.eq(log.known_from(now + 86400, 0), PlayLog.day_number(now, 0), "a start noted in the future is put right")
	var many := {}
	for i in 450:
		many[PlayLog.date(20000 + i)] = 1
	log = log_of(many)
	g.minutes = 40
	log.note(some, now, 0)
	g.minutes = 50
	g.last_played = now
	log.note(some, now, 0)
	var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(log.path)).days
	t.eq([kept.size(), kept.has(PlayLog.date(20000)), kept.has(PlayLog.date(20449))], [PlayLog.KEEP_DAYS, false, true], "the oldest go")


func known() -> void:
	var now := unix("2026-12-30T12:00:00")
	var two := PlayDays.new(facts_of(log_of({"2026-12-29": 95, "2026-12-30": 25}), now), "month", 1)
	# 30 December 2026 is a Wednesday.
	t.eq([two.level(4, 0), two.level(4, 1), two.level(4, 2), two.level(4, 3)], [PlayDays.UNKNOWN, 3, 1, PlayDays.LATER], "before Uchii, two days, and tomorrow")
	t.eq([two.words("month"), two.total()], ["since 29 Dec", 120], "it says since when")
	t.eq(PlayDays.new(facts_of(log_of({}), now), "month", 1).words("month"), "today", "the first day")
	t.eq(PlayDays.new(full(now), "year", 1).words("year"), "in a year", "once it knows all of it")
	t.eq(PlayDays.new(full(now), "year", 1).level(0, 0) >= 0, true, "the notes go back far enough")
	var quiet := facts_of(log_of({}, "2026-12-01"), now)
	t.eq(PlayDays.new(quiet, "month", 1).level(4, 0), 0, "a day without playing is not an unknown one")


func steps() -> void:
	t.eq([0, 1, 30, 31, 60, 61, 120, 121, 900].map(PlayDays.strength), [0, 1, 1, 2, 2, 3, 3, 4, 4], "up to half an hour, one hour, two hours, more")


func table() -> void:
	for text: String in ["2026-12-30", "2027-01-01", "2028-02-29", "2027-03-07", "2027-03-08"]:
		var now := unix(text + "T12:00:00")
		var f := full(now)
		for start: int in [0, 1, 6]:
			for time: String in PlayDays.TIMES:
				var d := PlayDays.new(f, time, start)
				var row := d.row_of(PlayDays.weekday(d.today))
				t.eq([d.first + (d.weeks - 1) * 7 + row, PlayDays.weekday(d.first)], [f.today, start], "today is in the last week, %s %s %d" % [text, time, start])
				t.eq(d.level(d.weeks - 1, row), 0, "and has a square")
				var names := d.months(0, d.weeks)
				for week: int in names:
					var first_ones := range(7).filter(func(r: int) -> bool: return PlayLog.date(d.first + week * 7 + r).ends_with("-01"))
					t.eq([first_ones.size(), names[week]], [1, PlayDays.month(d.first + week * 7 + 6)], "a month begins there")
	t.eq(["month", "quarter", "half", "year"].map(func(time: String) -> bool: return PlayDays.TIMES[time].weeks * 7 - 6 >= {"month": 29, "quarter": 92, "half": 184, "year": 366}[time]), [true, true, true, true], "long enough, whatever day it is")


func week_start() -> void:
	t.eq(["en_NZ.UTF-8", "en_US.UTF-8", "de_DE", "ar_EG", "pt-BR", "zh_Hans_HK", "sr_RS@latin", "C", "", "en"].map(WeekStart.of), [1, 0, 1, 6, 0, 0, 1, 1, 1, 1], "the first day of the week by country")


# ---- what the player chose


func choice() -> void:
	var w := HomeWidget.make("days")
	var shown := []
	for i in 4:
		shown.append(w.size + " " + w.time_shown())
		w.next_size()
	t.eq(shown, ["M quarter", "L half", "XL year", "S month"], "each size shows what suits it")
	t.eq([w.size, w.write().has("time")], ["M", false], "sizes go round, and nothing was chosen")
	w.next_time()
	t.eq(w.write().time, "month", "chosen")
	w.size = "XL"
	t.eq([w.time_shown(), w.time], ["half", "month"], "the nearest that fits, without losing the choice")
	w.size = "L"
	t.eq(w.time_shown(), "month", "and back")
	w.time = "year"
	t.eq(["S", "M", "L", "XL"].map(func(s: String) -> String: return PlayDays.fitting("year", s)), ["month", "quarter", "year", "year"], "a year in each size")
	var c := ConfigFile.new()
	c.set_value("home", "widgets", [w.write()])
	var d := ConfigFile.new()
	d.parse(c.encode_to_text())
	t.eq(HomeWidget.read(d.get_value("home", "widgets")[0]).write(), w.write(), "it survives the settings file")
	for odd: Variant in [3, null, "decade", ["year"], {}]:
		t.eq(HomeWidget.read({"kind": "days", "size": "L", "tint": "sky", "time": odd}).time_shown(), "half", "an odd time")
	t.eq(HomeWidget.read({"kind": "clock", "size": "M", "tint": "sky", "time": "year"}).write().has("time"), false, "a clock has none")
	t.eq(HomeWidget.read({"kind": "clock", "size": "XL", "tint": "sky"}).size, "M", "nor the widest size")


# ---- where everything goes


func places() -> void:
	var now := unix("2026-12-30T12:00:00")
	var short := facts_of(log_of({"2026-09-28": 7000, "2026-12-30": 25}), now)
	for f: WidgetFacts in [full(now), short]:
		for rows: int in [1, 2, 3]:
			var tile: float = {1: 282.0, 2: 131.0, 3: 80.0}[rows]
			for form: String in PlayDays.FITS:
				var card := Vector2(HomeLayout.CELLS[rows][form]) * (tile + 20) - Vector2(20, 20)
				var designed := Vector2(HomeLayout.CELLS[2][form]) * 151 - Vector2(20, 20)
				var u := minf(card.x / designed.x, card.y / designed.y)
				for time: String in PlayDays.FITS[form]:
					for k: float in [0.9, 1.0, 1.35, 1.5, 2.0]:
						_placed(DayPlan.new(PlayDays.new(f, time, 1), time, form, card * k, u, k), card * k, k, "%s %s, %d rows, %.2f" % [form, time, rows, k])


func _placed(p: DayPlan, card: Vector2, k: float, what: String) -> void:
	t.eq([p.square >= 8.5 * k, p.pitch > p.square, p.parts * p.cols], [true, true, p.days.weeks], "squares can be seen: " + what)
	var inside := Rect2(Vector2.ZERO, card).grow(-7 * k)
	var all: Array[Rect2] = []
	for part in p.parts:
		var a := Vector2(p.at(part * p.cols, 0))
		var b := Vector2(p.at((part + 1) * p.cols - 1, 6)) + Vector2.ONE * p.square
		all.append(Rect2(a, b - a))
		t.eq(b - a, Vector2(p.cols, 7) * p.pitch - Vector2.ONE * (p.pitch - p.square), "evenly spaced: " + what)
	for w in p.words:
		# Without the empty space above and below the letters.
		var high := w.size * k * 0.8
		all.append(Rect2(w.rect.position.x, w.rect.get_center().y - high / 2, w.rect.size.x, high))
	for one in p.key:
		all.append(Rect2(one, Vector2.ONE * p.key_square))
	var clear := true
	for i in all.size():
		clear = clear and inside.encloses(all[i])
		for j in i:
			clear = clear and not all[i].intersects(all[j])
	t.eq(clear, true, "nothing touches or sticks out: " + what)


func shades() -> void:
	var tried: Array = Themes.ACCENTS.keys() + [Look.LIGHT.tints.peach, Look.DARK.tints.sky, Color.WHITE, Color.BLACK, Color.YELLOW, Color("#8A8A8A")]
	for hue in 8:
		tried.append(Color.from_hsv(hue / 8.0, 0.5, 0.8))
	for dark: bool in [false, true]:
		for accent: Variant in tried:
			Themes.trying = accent
			Themes.apply(dark)
			for tint: String in HomeWidget.TINTS:
				var card: Color = Look.c.tints[tint]
				var all := DayShades.steps(card)
				var least := 9.0
				for i in 4:
					least = minf(least, Themes.contrast(all[i], all[i + 1]))
				var rises := range(4).all(func(i: int) -> bool: return Themes.contrast(all[i + 1], card) > Themes.contrast(all[i], card))
				t.eq([rises, least >= 1.25, Themes.contrast(all[4], card) >= 3.0], [true, true, true], "each step can be told from the next: %s on %s, dark %s" % [accent, tint, dark])
	Themes.trying = null
	Themes.apply(false)


# ---- on the home screen


## Pictures of the home screen as in run_tests.gd: digits are widgets.
func wide_ones() -> void:
	const L := Vector2i.LEFT
	const RT := Vector2i.RIGHT
	const D := Vector2i.DOWN
	var w: HomeWidget = t.widget("days", "XL", {2: Vector2i(1, 0)})
	var one: Array[HomeWidget] = [w]
	t.eq(t.drawn(HomeLayout.arrange(t.keys(6), one, 2, 6)), "a0000./bcdef.", "games flow round an extra wide one")
	t.eq(t.drawn(HomeLayout.arrange(t.keys(3), one, 1, 4)), "a00bc", "two tiles in one row")
	w.cells = {2: Vector2i(0, 0)}
	t.eq(t.drawn(HomeLayout.arrange(t.keys(3), one, 2, 3)), "0000/abc.", "wider than the screen: it scrolls")
	var clock: HomeWidget = t.widget("clock", "M", {2: Vector2i(0, 0)})
	t.eq(t.drawn(HomeLayout.arrange(t.keys(0), [clock, w] as Array[HomeWidget], 2, 3)), "00../1111", "and finds a place beside others there")
	t.eq(t.moved("a0000b/cdefgh", ["XL"], "a", [RT]), "0000ab/cdefgh", "a game steps over it")
	t.eq(t.moved("a0000b/cdefgh", ["XL"], "a", [RT, L]), "a0000b/cdefgh", "and back")
	t.eq(t.moved("a0000b/cdefgh", ["XL"], "0", [RT]), "ab0000/cdefgh", "it steps over a game")
	t.eq(t.moved("a0000b/cdefgh", ["XL"], "0", [D]), "adefgb/c0000h", "and changes rows")
	t.eq(t.moved("000011/abcdef", ["XL", "M"], "1", [L]), "110000/abcdef", "a wide one steps over it")
	t.eq(t.moved("a00b", ["XL"], "a", [RT]), "00ab", "in one row")
	t.eq(t.moved("a000000b/c000000d/efghijkl", ["XL"], "a", [RT]), "000000ab/000000cd/efghijkl", "in three rows")
	t.eq(t.moved("11000000/11000000/abcdefgh", ["XL", "S"], "1", [RT]), "00000011/00000011/abcdefgh", "a small one over it in three rows")
	# On a narrow screen.
	var g: PocketGrid = t.grid_of("0000ab/cdefgh", ["XL"], "0")
	g.size = Vector2(500, 330)
	g.rebuild()
	t.eq([g._fit < 4, g._scroll >= 0.0, g._scroll <= g._max_scroll(), g._is_in_sight()], [true, true, true, true], "wider than the screen, it can be seen")
	t.eq([g.shift(RT), g.shift(L), g.widgets[0].cells[2]], [true, true, Vector2i(0, 0)], "and moved")
	t.shown(g, 6)


func drawing() -> void:
	var now := unix("2026-12-30T12:00:00")
	var chart := DayChart.new(PlayDays.new(full(now), "year", 1), "year", "XL", Vector2(584, 131), 1.0, Look.c.tints.plain)
	var drawn := [0]
	chart.draw.connect(func() -> void: drawn[0] += 1)
	var strip := Control.new()
	strip.add_child(chart)
	t.root.add_child(strip)
	for i in 3:
		await t.process_frame
	t.eq(drawn, [1], "drawn once")
	var k := chart._to_screen().get_scale().x
	for i in 5:
		strip.position.x -= 7 / k
		await t.process_frame
	t.eq(drawn, [1], "not again while it scrolls")
	strip.position.x += 0.4 / k
	await t.process_frame
	await t.process_frame
	t.eq(drawn, [2], "but when it stands between two pixels")
	strip.propagate_call("queue_redraw")
	await t.process_frame
	await t.process_frame
	t.eq(drawn, [3], "and for another colour")
	strip.free()
	for whole: bool in [true, false]:
		var image := DayChart.stamp(13, whole).get_image()
		t.eq([image.get_pixel(6, 6).a > 0.9, image.get_pixel(6, 0).a > 0.9, image.get_pixel(0, 0).a < 0.5, image.get_pixel(0, 6) == image.get_pixel(12, 6)], [whole, true, true, true], "a square, whole %s" % whole)
