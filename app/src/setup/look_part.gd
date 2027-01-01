class_name LookPart
extends SetupPart
## Light and dark, the accent colour, the size of the tiles, the clock and the
## sounds. All of Uchii changes at once.

const LEFT := 430.0
const TALL := 462.0


func _init(from: SetupDesk) -> void:
	super("look", from)


func title() -> String:
	return SetupWords.LOOK


func sub() -> String:
	return SetupWords.LOOK_SUB


func look() -> Array:
	return [Themes.read("mode"), Themes.read("accent"), Themes.read("custom"), GamesPart._rows_look(_rows()), [] if is_small else CoverStrip.look(desk.tiles.call())]


func draw() -> void:
	var at := Rect2(SetupLayer.LEFT, SetupLayer.TOP, LEFT, TALL)
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(Look.c.panel, 34, 24))
	on._put(back, at.position, at.size)
	_choices(at.grow_individual(-14, -16, -14, -12), 122)
	var parts: Array = desk.home.call()
	if not parts.is_empty():
		on._put(HomePreview.new(parts, Vector2(on._wide() - LEFT - 27, TALL - 6)), Vector2(at.end.x + 27, at.position.y + 3))


func draw_small(at: Rect2) -> void:
	_choices(at, 100)


func _choices(at: Rect2, modes: float) -> void:
	var y := at.position.y
	if Themes.has_modes():
		on._put_place(SetupModes.new("modes", Rect2(at.position, Vector2(at.size.x, modes))))
		y += modes + 6
	if Themes.ALL[Themes.current()].accent:
		on._put(Look.label(SetupWords.ACCENT, 16, 800, Look.c.muted), Vector2(at.position.x + 18, y), Vector2(200, 30))
		on._put_place(SetupAccents.new("accents", Rect2(at.position.x + 6, y + 30, at.size.x - 12, 62)))
		y += 98
	plain("choices", _rows(), Rect2(at.position.x, y, at.size.x, at.end.y - y))


func _rows() -> Array[SettingRow]:
	var sizes := SetupWords.SIZES.keys()
	return [
		SettingRow.choice("size", "squares-four", "Games", SetupWords.SIZES.values(), sizes.find(clampi(Prefs.read("home/rows"), 1, 3)), func(to: int) -> void: desk.use_rows.call(sizes[to])),
		SettingRow.choice("clock", "clock", "Clock", ["12-hour", "24-hour"], int(Prefs.read(SystemStatus.PREF)), func(to: int) -> void:
			Prefs.write(SystemStatus.PREF, to == 1)
			desk.tools.redraw.call()),
		SettingRow.toggle("sound", "speaker-high" if Prefs.read("sound/on") else "speaker-slash", "Sounds", Prefs.read("sound/on"), Prefs.flip.bind("sound/on")),
	]


func did(place: SetupPlace, by: int) -> bool:
	if place is not SetupTiles or place.id not in ["modes", "accents"]:
		return false
	place.press(by)
	desk.tools.redraw.call()
	return true
