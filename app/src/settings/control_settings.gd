class_name ControlSettings
extends SettingsGroup
## The controls: what the buttons do and how they look.

var _buttons: ButtonMap


func _init(tools: SettingsTools, buttons: ButtonMap) -> void:
	super(tools)
	_buttons = buttons
	id = "controls"
	name = "Controls"
	icon = "game-controller"
	about = "What the buttons do, and how they look on screen."


## What came of a choice: the hints and the button map follow it.
func _changed() -> void:
	_buttons.apply()
	_tools.redraw.call()


## Without the extra buttons there is nothing to choose about them, so a PC
## has no row for them.
func rows() -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	if _buttons.is_here():
		out.append(SettingRow.page("own", "game-controller", Handheld.title(_buttons.device()), ButtonsPage.value(_buttons.how), _open_own, "What the special buttons open, in Uchii and in games, and whether they are swapped."))
	out.append(SettingRow.choice("swap_confirm", "swap", "Confirm in Uchii with", ["Bottom button (%s)" % ButtonIcons.word("bottom"), "Right button (%s)" % ButtonIcons.word("right")], int(Prefs.read("controls/swap_confirm")), func(to: int) -> void:
		Prefs.write("controls/swap_confirm", to == 1)
		_tools.redraw.call()
	, "The other one goes back. In games, both stay as they are."))
	out.append(SettingRow.page("icons", "circles-four", "Button icons", ButtonIcons.NAMES[ButtonIcons.chosen()], func() -> void: _tools.menu.call("Button icons", _icon_rows, _icon_picked), "The names and signs on screen, for the kind of controller you use."))
	if OS.get_name() == "Linux":
		out.append(SettingRow.page("fast", "fast-forward", "Fast forward in emulated games", SpeedUp.words(fast_buttons(), hold_names()), _open_fast, "Two buttons together that speed up a game, and how fast it goes."))
	out.append(_tools.reset_row("Reset controls", "Everything on this page, and the pages in it", ControlsReset.ALL, ControlsReset.words(_buttons.device(), OS.get_name() == "Linux"), _changed))
	return out


func _open_own() -> void:
	var p := ButtonsPage.new(_buttons)
	p.chose.connect(func() -> void:
		_tools.sound.call("pick")
		_changed())
	_tools.open.call(p)


# ---- button icons


func _icon_rows() -> Array:
	var all := ButtonIcons.NAMES.keys().map(func(kind: String) -> Array:
		var sign_ := "check-circle" if kind == ButtonIcons.chosen() else "circle"
		if kind == ButtonIcons.AUTO:
			return [kind, sign_, ButtonIcons.NAMES[kind], "Follows the controller you use"]
		return [kind, sign_, ButtonIcons.NAMES[kind], "", {"buttons": kind}])
	return all + [["colour", "check-square" if Prefs.read("controls/icons_colour") else "square", "In colour", ""]]


func _icon_picked(pick: String) -> void:
	if pick == "colour":
		Prefs.flip("controls/icons_colour")
	else:
		Prefs.write("controls/icons", pick)
	_tools.redraw.call()


# ---- fast forward


func fast_buttons() -> Dictionary:
	return SpeedUp.chosen(has_quick_button())


## The button that opens our quick settings in games is there, on the
## controller that is used.
func has_quick_button() -> bool:
	return _buttons.is_here() and ButtonIcons.is_own() and ButtonMap.can_cover_games() and Prefs.read("controls/own_in_games")


## What to call the buttons to hold.
func hold_names() -> Dictionary:
	return SpeedUp.names(ExtraButtons.names() if ButtonIcons.is_own() else [], ExtraButtons.is_swapped())


func _open_fast() -> void:
	_tools.menu.call("Fast forward", _fast_rows, _fast_picked, false, func() -> String: return "Hold the first button and press the second. Changes apply the next time you start a game. In DS games, only %s is needed." % ButtonIcons.word("rt"))


func _fast_rows() -> Array:
	var c := fast_buttons()
	var out := [["how", "fast-forward", "Fast forward", SpeedUp.HOW[Prefs.read("controls/fast_how")]]]
	if not c.is_empty():
		out.append(["buttons", "game-controller", "Buttons", SpeedUp.words(c, hold_names())])
		var usual := SpeedUp.usual(has_quick_button())
		if [c.with, c.button] != [usual.with, usual.button]:
			out.append(["usual", "arrow-counter-clockwise", "Use the usual buttons", SpeedUp.words(usual, hold_names())])
	out.append(FastSpeed.row())
	return out


func _fast_picked(pick: String) -> void:
	match pick:
		"how":
			var all := SpeedUp.HOW.keys()
			Prefs.write("controls/fast_how", all[(all.find(Prefs.read("controls/fast_how")) + 1) % all.size()])
		"usual": ControlsReset.run(ControlsReset.FAST_BUTTONS)
		"speed": FastSpeed.choose_next()
		"buttons":
			_buttons.learning = true
			var l := ShortcutLayer.new(hold_names(), has_quick_button(), fast_buttons())
			l.chose.connect(func(with: String, button: String) -> void:
				Prefs.write("controls/fast_with", with)
				Prefs.write("controls/fast_button", button))
			l.tree_exited.connect(func() -> void: _buttons.learning = false)
			_tools.open.call(l)
