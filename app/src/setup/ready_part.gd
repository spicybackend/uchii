class_name ReadyPart
extends SetupPart
## The last page: three buttons to remember, two questions that need a clear
## yes, and where the guides are.


func _init(from: SetupDesk) -> void:
	super("ready", from)


func title() -> String:
	return SetupWords.DONE


func sub() -> String:
	return SetupWords.ready_sub(desk.count(), desk.is_looking.call())


func buttons() -> Array:
	return [{"id": "next", "text": SetupWords.TO_GAMES if desk.count() > 0 else SetupWords.TO_HOME, "icon": "house-simple", "main": true}]


func look() -> Array:
	return [sub(), _going(), GamesPart._rows_look(_rows()), _quick()]


## What is being installed: `[text, more, 0 to 1]`, or how it ended.
func _going() -> Array:
	var q := desk.queue
	if q.is_busy():
		var at: Array = q.counts()
		return ["Installing " + Emulators.name_of(q.now()) if q.now() != "" else "Installing", "%d of %d" % at, snappedf(desk.installer.progress, 0.01)]
	if not q.failed.is_empty():
		return ["%s not installed" % (Emulators.name_of(q.failed.keys()[0]) + " was" if q.failed.size() == 1 else "%d emulators were" % q.failed.size()), "See Activity", "bad"]
	# Some can have been stopped.
	var here := desk.installed()
	return [] if here == 0 else [SetupWords.INSTALLED if here == desk.asked.size() else SetupWords.SOME_INSTALLED % [here, desk.asked.size()], "", "good"]


func _rows() -> Array[SettingRow]:
	var out: Array[SettingRow] = [SettingRow.head(SetupWords.LAST)]
	if GameModeStart.is_possible():
		var start_ := SettingRow.toggle("start", "power", SetupWords.GAME_MODE, GameModeStart.is_on(), func() -> void: GameModeStart.set_on(not GameModeStart.is_on()))
		start_.below = SetupWords.GAME_MODE_SUB
		out.append(start_)
	var every := NewVersion.chosen()
	var tell := SettingRow.toggle("versions", "sparkle", SetupWords.VERSIONS, every != "off", func() -> void: Prefs.write(NewVersion.PREF, "week" if every == "off" else "off"))
	tell.below = SetupWords.VERSIONS_SUB % (every if every != "off" else "week")
	out.append(tell)
	return out


## The buttons for the quick settings, as names or as signs of Uchii.
func _quick() -> Array:
	if KeyHints.on:
		return []
	if desk.buttons.is_here():
		return [ButtonsPart.name_of(desk.buttons)]
	match PanelHold.other():
		PanelHold.GUIDE: return [PanelHold.guide_name()]
		PanelHold.OFF: return []
	return [ButtonIcons.mark("view"), ButtonIcons.mark("menu")]


func draw() -> void:
	var gap := 22.0
	var wide := (on._wide() - gap * 2) / 3
	var i := 0
	for action: String in SetupWords.TIPS:
		_tip(action, Rect2(SetupLayer.LEFT + i * (wide + gap), 172, wide, 184))
		i += 1
	var left := wide * 2 + gap
	card("last", _rows(), Rect2(SetupLayer.LEFT, 380, left, 252))
	_guides(Rect2(SetupLayer.LEFT + left + gap, 380, wide, 252))
	var going := _going()
	if going.is_empty():
		return
	var mark: Control = ProgressRing.new(28, going[2]) if going[2] is float else StatusPill.badge(going[2], 28)
	var parts: Array = [mark, Look.label(going[0], 18)]
	if going[1] != "":
		parts.append(Look.label(going[1], 18, 700, Look.c.muted))
	var pill := Look.pill(parts, 50, Look.c.panel, 12, 20, 12)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on._put(pill, Vector2.ZERO)
	pill.position = Vector2(on.size.x - SetupLayer.LEFT - pill.get_combined_minimum_size().x, 76)


func _panel(at: Rect2) -> Panel:
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(Look.c.panel, 34, 24))
	on._put(back, at.position, at.size)
	return back


func _tip(action: String, at: Rect2) -> void:
	var back := _panel(at)
	var signs := HBoxContainer.new()
	signs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	signs.add_theme_constant_override("separation", 6)
	signs.position = Vector2(28, 24)
	var words: Array = SetupWords.TIPS[action].duplicate()
	var own := _quick() if action == "quick" else []
	if own.is_empty():
		signs.add_child(HintButton.new(action))
	for mark: String in own:
		signs.add_child(Look.glyph(mark))
	if action == "quick":
		# What it says has to be true where this runs.
		if own.is_empty() or (desk.buttons.is_here() and not ButtonMap.can_cover_games()) or (desk.buttons.is_here() and not Prefs.read("controls/own_in_games")):
			words[1] = SetupWords.QUICK_HERE
		elif not desk.buttons.is_here():
			words[1] = SetupWords.QUICK_HELD
	back.add_child(signs)
	on._words(back, words[0], 23, Vector2(28, 58), at.size.x - 50, Look.c.text, 900)
	on._words(back, words[1], 18, Vector2(28, 94), at.size.x - 50, Look.c.muted)


func _guides(at: Rect2) -> void:
	var back := _panel(at)
	var p := AccountsLayer.CodePicture.new(QrCode.make(HelpSettings.GUIDES))
	p.custom_minimum_size = Vector2.ONE * 168
	p.size = p.custom_minimum_size
	p.position = Vector2(20, (at.size.y - 168) / 2)
	back.add_child(p)
	on._words(back, SetupWords.GUIDES, 23, Vector2(204, 62), at.size.x - 216, Look.c.text, 900)
	on._words(back, SetupWords.GUIDES_SUB, 17, Vector2(204, 98), at.size.x - 216, Look.c.muted)
