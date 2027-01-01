class_name ControlSettings
extends SettingsGroup
## The controls: what the buttons do and how they look.

var _buttons: ButtonMap
var in_games: ShortcutSettings


func _init(tools: SettingsTools, buttons: ButtonMap) -> void:
	super(tools)
	_buttons = buttons
	in_games = ShortcutSettings.new(tools, buttons)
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
	out.append(SettingRow.page("over", "sliders-horizontal", "Open quick settings over a game", _over_value(), func() -> void: _tools.menu.call("Open quick settings over a game", _over_rows, _over_picked, false, _about_over), "Which buttons of a controller do it, in games you start from Uchii."))
	if OS.get_name() == "Linux":
		out.append(in_games.row())
	out.append(SettingRow.page("wii", "disc", "Wii controller", WiiPage.value(), _open_wii, "What Wii games in Dolphin think you hold, and what each of your buttons does. One game can have its own: look in its menu."))
	out.append(_tools.reset_row("Reset controls", "Everything on this page, and the pages in it", ControlsReset.ALL, ControlsReset.words(_buttons.device(), OS.get_name() == "Linux"), _changed))
	return out


func _open_own() -> void:
	var p := ButtonsPage.new(_buttons)
	p.chose.connect(func() -> void:
		_tools.sound.call("pick")
		_changed())
	_tools.open.call(p)


func _open_wii() -> void:
	open_wii(_tools.open, _buttons, _tools.sound)


## For all Wii games, or for one from its menu. The buttons beside the screen
## have to be the game's while one is chosen.
static func open_wii(open: Callable, buttons: ButtonMap, sound: Callable, game := "", title := "") -> void:
	var p := WiiPage.new(game, title)
	p.chose.connect(func() -> void: sound.call("pick"))
	p.opened.connect(func(l: Layer) -> void:
		buttons.learning = true
		l.tree_exited.connect(func() -> void: buttons.learning = false)
		open.call(l))
	open.call(p)


# ---- quick settings over a game


func _over_value() -> String:
	return PanelHold.names()[PanelHold.other()]


## What can be chosen for the handheld's own buttons, the spare one first.
func _own_names() -> Dictionary:
	return {"button": _buttons.device().called.buttons.right, PanelHold.BOTH: "Hold " + PanelHold.both_name(), PanelHold.OFF: "Off"}


func _over_rows() -> Array:
	var out := []
	if _buttons.is_here():
		out.append(["own", "game-controller", "On your " + _buttons.device().name, _own_names()[PanelHold.own()]])
	out.append(["other", "game-controller", "Connected controllers", _over_value()])
	return out


func _over_picked(pick: String) -> void:
	if pick == "own":
		PanelHold.choose_own(_after(_own_names().keys(), PanelHold.own()))
	else:
		Prefs.write(PanelHold.OTHER, _after(PanelHold.names().keys(), PanelHold.other()))
	_buttons.apply()


static func _after(all: Array, now: String) -> String:
	return all[(all.find(now) + 1) % all.size()]


func _about_over() -> String:
	var out := "Hold for about half a second, and press %s to close." % ButtonIcons.word("right" if not Prefs.read("controls/swap_confirm") else "bottom")
	if PanelHold.other() in [PanelHold.BOTH, PanelHold.EITHER]:
		out += " The game gets %s too, so it may pause." % PanelHold.both_name()
	if PanelHold.other() in [PanelHold.GUIDE, PanelHold.EITHER]:
		out += " A short press of the %s stays as it is." % PanelHold.guide_name()
	return out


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
