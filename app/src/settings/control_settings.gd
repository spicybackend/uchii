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


func rows() -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	var is_linux := OS.get_name() == "Linux"
	var says := "Opens quick settings, in Uchii and over a game." + (" Hold it and press another button to fast forward, save or load." if _buttons.is_here() else "")
	out.append(SettingRow.page("button", "circle", "Uchii button", ButtonWords.value(_buttons), _open_button, says))
	if is_linux:
		out.append(in_games.row())
	out.append(SettingRow.page("wii", "disc", "Wii controller", WiiPage.value(), _open_wii, "What Wii games in Dolphin think you hold, and what each of your buttons does. One game can have its own: look in its menu."))
	out.append(SettingRow.choice("swap_confirm", "swap", "Confirm in Uchii with", ["Bottom button (%s)" % ButtonIcons.word("bottom"), "Right button (%s)" % ButtonIcons.word("right")], int(Prefs.read("controls/swap_confirm")), func(to: int) -> void:
		Prefs.write("controls/swap_confirm", to == 1)
		_tools.redraw.call()
	, "The other one goes back. In games, both stay as they are."))
	out.append(SettingRow.page("icons", "circles-four", "Button icons", ButtonIcons.NAMES[ButtonIcons.chosen()], func() -> void: _tools.menu.call("Button icons", _icon_rows, _icon_picked), "The names and signs on screen, for the kind of controller you use."))
	out.append(_tools.reset_row("Reset controls", "Everything on this page, and the pages in it", ControlsReset.ALL, ControlsReset.words(is_linux), _changed))
	return out


func _open_button() -> void:
	var is_linux := OS.get_name() == "Linux"
	var p := ButtonsPage.new(_buttons, _tools.open, _tools.menu, in_games.open if is_linux else Callable(), in_games.in_short if is_linux else Callable())
	p.chose.connect(func() -> void:
		_tools.sound.call("pick")
		_changed())
	_tools.open.call(p)


func _open_wii() -> void:
	open_wii(_tools.open, _buttons, _tools.sound)


## For all Wii games, or for one from its menu. Each button has to be what it is
## in a game while one is chosen.
static func open_wii(open: Callable, buttons: ButtonMap, sound: Callable, game := "", title := "") -> void:
	var p := WiiPage.new(game, title)
	p.chose.connect(func() -> void: sound.call("pick"))
	p.opened.connect(func(l: Layer) -> void:
		buttons.learning = true
		l.tree_exited.connect(func() -> void: buttons.learning = false)
		open.call(l))
	open.call(p)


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
