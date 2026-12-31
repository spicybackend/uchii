class_name LookSettings
extends SettingsGroup
## Theme, light and dark, the accent colour and the clock. A theme brings only
## what it lets the player choose.

const NOTE := "Light and dark with its times, the accent colour with your own mix, and the clock go back to how they were at first."


func _init(tools: SettingsTools) -> void:
	super(tools)
	id = "look"
	name = "Look"
	icon = "palette"
	about = "Colours, light and dark, and the clock."


func rows() -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	var themes := Themes.ALL.keys()
	if themes.size() > 1:
		out.append(SettingRow.choice("theme", "squares-four", "Theme", themes.map(func(t: String) -> String: return Themes.ALL[t].name), themes.find(Themes.current()), func(to: int) -> void:
			Prefs.write("look/theme", themes[to])
			_tools.redraw.call()
		, "Changes how all of Uchii looks. Each theme keeps its own colours."))
	if Themes.has_modes():
		var modes := Themes.MODE_NAMES.keys()
		out.append(SettingRow.choice("mode", "moon" if Themes.wants_dark() else "sun", "Light and dark", Themes.MODE_NAMES.values(), modes.find(Themes.read("mode")), func(to: int) -> void:
			Themes.write("mode", modes[to])
			_tools.redraw.call()
		, "Changes over by itself at the times below." if Themes.read("mode") == "auto" else "The same all day."))
		if Themes.read("mode") == "auto":
			out.append(_time("dark_from", "moon", "Dark from", DayTimes.DARK))
			out.append(_time("light_from", "sun", "Light from", DayTimes.LIGHT))
	if Themes.ALL[Themes.current()].accent:
		out.append(SettingRow.page("accent", "paint-brush", "Accent colour", Themes.accent_name(), _open_accent, "Colours the ring around the chosen tile, the Play button and the switches."))
	out.append(SettingRow.choice("clock", "clock", "Clock", ["12-hour", "24-hour"], int(Prefs.read(SystemStatus.PREF)), func(to: int) -> void:
		Prefs.write(SystemStatus.PREF, to == 1)
		_tools.redraw.call()
	, "The time in the status bar, on the clock widget and in Activity."))
	out.append(_tools.reset_row("Reset look", "Only what is on this page", SettingsReset.LOOK, NOTE, func() -> void: _tools.redraw.call()))
	return out


func _time(row: String, icon_: String, text: String, key: String) -> SettingRow:
	var all := DayTimes.choices(key)
	var at := DayTimes.both()
	return SettingRow.choice(row, icon_, text, all.map(DayTimes.text), all.find(DayTimes.now(key)), func(to: int) -> void:
		DayTimes.set_to(key, all[to])
		_tools.redraw.call()
	, "Dark from %s to %s, light the rest of the day." % [DayTimes.text(at[0]), DayTimes.text(at[1])])


func _open_accent() -> void:
	var a := AccentLayer.new()
	a.tried.connect(func() -> void: _tools.try_accent.call())
	a.closed.connect(func() -> void: _tools.redraw.call())
	_tools.open.call(a)
