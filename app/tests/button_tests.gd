extends RefCounted
## Checks for the names and signs on the buttons. The controllers are made up.

const LEGION := Handheld.ALL["Lenovo Legion Go"]

var t: SceneTree


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	marks()
	words()
	settings()
	colours()
	kinds()
	last_used()


func use(kind: String, swapped := false) -> void:
	Prefs.write("controls/icons", kind)
	Prefs.write("controls/swap_confirm", swapped)


func over() -> void:
	use("auto")
	ButtonIcons._seen = ""
	ButtonIcons._model = null


func marks() -> void:
	const ACTIONS := ["accept", "back", "options", "search", "page_left", "page_right", "bigger", "smaller", "menu"]
	for one: Array in [
		["xbox", ["A", "B", "X", "Y", "LB", "RB", "LT", "RT", "icon:list"]],
		["playstation", ["icon:x", "icon:circle", "icon:square", "icon:triangle", "L1", "R1", "L2", "R2", "icon:list"]],
		["nintendo", ["B", "A", "Y", "X", "L", "R", "ZL", "ZR", "icon:plus"]],
		["deck", ["A", "B", "X", "Y", "L1", "R1", "L2", "R2", "icon:list"]],
	]:
		use(one[0])
		t.eq(ACTIONS.map(Pad.glyph), one[1], "the buttons of " + one[0])
		use(one[0], true)
		t.eq(ACTIONS.map(Pad.glyph).slice(0, 3), [one[1][1], one[1][0], one[1][2]], "confirm and back swapped on " + one[0])
	var font := Look.font(900)
	for kind: String in ButtonIcons.WORDS:
		t.eq(ButtonIcons.WORDS[kind].keys(), ButtonIcons.WORDS.xbox.keys(), kind + " has every button")
		for place: String in ButtonIcons.WORDS[kind]:
			var mark := ButtonIcons.mark(place, kind)
			var there := ResourceLoader.exists("res://icons/%s.svg" % mark.trim_prefix("icon:")) if mark.begins_with("icon:") else Array(mark.split("")).all(func(c: String) -> bool: return font.has_char(c.unicode_at(0)))
			t.eq(there, true, "%s can be drawn" % mark)
	var sizes := ["X", "icon:x", "L", "ZL"].map(func(mark: String) -> float:
		var pill := Look.glyph(mark)
		var wide := pill.custom_minimum_size.x
		pill.free()
		return wide)
	t.eq(sizes, [26.0, 26.0, 36.0, 36.0], "face buttons are round, shoulder buttons are not")
	over()


func words() -> void:
	for one: Array in [
		["xbox", "A", "X", "View + RT", "Menu + X"],
		["playstation", "Cross", "Square", "Create + R2", "Options + Square"],
		["nintendo", "B", "Y", "Minus + ZR", "Plus + Y"],
		["deck", "A", "X", "View + R2", "Menu + X"],
	]:
		use(one[0])
		var first := {"how": "hold", "with": "view", "button": "rt"}
		var right := {"how": "hold", "with": "right", "button": "x"}
		t.eq([Pad.word("accept"), Pad.word("options"), _words(first, ExtraButtons.in_games(UchiiButton.OFF, {})), _words(right, ExtraButtons.in_games("menu", LEGION))], one.slice(1), "in words on " + one[0])
		t.eq([_words(first, ExtraButtons.in_games("menu", LEGION)), ExtraButtons.in_games("right", LEGION).right], [Handheld.short(LEGION, "left") + " + " + ButtonIcons.word("rt"), Handheld.short(LEGION, "right")], "the buttons beside the screen keep their names")
		t.eq([SpeedUp.retroarch(right, right.with).input_hold_fast_forward_btn, SpeedUp.pcsx2(first).HoldTurbo], ["2", "SDL-0/Back & SDL-0/+RightTrigger"], "the emulators keep their numbers")
	use("nintendo", true)
	t.eq([Pad.word("accept"), Pad.word("back")], ["A", "B"], "on Nintendo's the right button is A")
	over()


func settings() -> void:
	t.eq([Prefs.DEFAULTS["controls/icons"], ButtonIcons.chosen()], ["auto", "auto"], "Automatic at first")
	ButtonIcons._model = "Some PC"
	for wrong: Variant in ["gamecube", "", "name", 7]:
		Prefs.write("controls/icons", wrong)
		t.eq([ButtonIcons.chosen(), ButtonIcons.now()], ["auto", "xbox"], "%s is not a choice" % [wrong])
	t.eq(ButtonIcons.NAMES.keys(), ["auto"] + ButtonIcons.WORDS.keys(), "each kind can be chosen")
	var samples := ButtonIcons.WORDS.keys().map(ButtonIcons.sample)
	for i in samples.size():
		t.eq(samples.count(samples[i]), 1, "the preview of %s is like no other" % ButtonIcons.WORDS.keys()[i])
	var m := UchiiMenu.new("Button icons", func() -> Array: return [["auto", "circle", "Automatic", ""], ["xbox", "circle", "Xbox", "", {"buttons": "xbox"}]])
	t.eq(m._rows.map(func(row: Control) -> int: return row.find_children("*", "PanelContainer", true, false).size()), [0, samples[0].size()], "a menu row draws the buttons it gets")
	m.free()
	over()


func colours() -> void:
	t.eq(Prefs.read("controls/icons_colour"), false, "calm at first")
	t.eq(ButtonIcons.COLOURS.keys(), ButtonIcons.WORDS.keys(), "each kind has its colours")
	for kind: String in ButtonIcons.COLOURS:
		var all: Dictionary = ButtonIcons.COLOURS[kind]
		t.eq(all.keys().map(func(place: String) -> Color: return ButtonIcons.colour(ButtonIcons.mark(place, kind), kind)), all.values(), "the face buttons of " + kind)
		t.eq(ButtonIcons.colour(ButtonIcons.mark("menu", kind), kind), Color.WHITE, "not the others of " + kind)
		for palette: Dictionary in [Look.LIGHT, Look.DARK]:
			t.eq(all.values().all(func(c: Color) -> bool: return Themes.contrast(c, palette.button) >= 4.5), true, "every colour of %s can be read" % kind)
	use("playstation")
	Prefs.write("controls/icons_colour", true)
	for one: Array in [["", "playstation"], ["xbox", "xbox"]]:
		var place := "bottom"
		var pill := Look.glyph(ButtonIcons.mark(place, one[1]), Color.WHITE, Color.BLACK, one[0])
		var sign_: Control = pill.get_child(0)
		var ink: Color = sign_.modulate if sign_ is TextureRect else sign_.get_theme_color("font_color")
		t.eq(ink, ButtonIcons.COLOURS[one[1]][place], "drawn in the colour of " + one[1])
		pill.free()
	Prefs.write("controls/icons_colour", false)
	over()


func kinds() -> void:
	const PC := "Some PC"
	for one: Array in [
		["Whatever", 0x054c, PC, "playstation"], ["Whatever", 0x057e, PC, "nintendo"], ["Whatever", 0x045e, PC, "xbox"],
		["Fight Stick for PS5", 0x0f0d, PC, "playstation"], ["DualSense Edge", 0, PC, "playstation"],
		["Wired pad for Switch", 0x0e6f, PC, "nintendo"], ["Joy-Con (L)", 0, PC, "nintendo"],
		["Made-up Gamepad", 0x1234, PC, "xbox"], ["", 0, PC, "xbox"],
		["Lenovo Legion Controller for Windows", 0x17ef, "83E1", "xbox"], ["#SettingsController_SteamController", 0x28de, "83E1", "xbox"],
		["Steam Virtual Gamepad", 0x28de, PC, "xbox"], ["Steam Virtual Gamepad", 0x28de, "Jupiter", "deck"],
		["#SettingsController_SteamController", 0x28de, "Galileo", "deck"], ["", 0, "Galileo", "deck"],
		["Xbox Wireless Controller", 0x28de, "Galileo", "xbox"], ["PS4 Controller", 0x28de, "Galileo", "playstation"],
		["Made-up Gamepad", 0x1234, "Galileo", "xbox"], ["DualSense Wireless Controller", 0x054c, "Galileo", "playstation"],
	]:
		# Godot gives the number as text.
		var info := {"vendor_id": str(one[1])} if one[1] else {}
		t.eq(ButtonIcons.kind_of(one[0], info, one[2]), one[3], "“%s” by %04x on %s" % one.slice(0, 3))


func last_used() -> void:
	ButtonIcons._model = "Some PC"
	const SONY := {"vendor_id": "1356"}
	t.eq([ButtonIcons.notice("Pad", {}), ButtonIcons.now()], [false, "xbox"], "nothing to draw again")
	t.eq([ButtonIcons.notice("Pad", SONY), ButtonIcons.now()], [true, "playstation"], "another kind is used")
	t.eq(ButtonIcons.notice("Another pad", SONY), false, "another one of the same kind")
	use("nintendo")
	t.eq([ButtonIcons.notice("Pad", {}), ButtonIcons.now()], [false, "nintendo"], "what the player chose stays")
	over()
	# A real press, from a controller that is not there and so has no name.
	ButtonIcons._model = "Some PC"
	ButtonIcons._seen = "playstation"
	var pad := Pad.new()
	var said := []
	pad.icons_changed.connect(func() -> void: said.append(ButtonIcons.now()))
	var push := InputEventJoypadMotion.new()
	push.device = 5
	push.axis_value = 0.2
	pad._input(push)
	t.eq(said, [], "a stick at rest is not using it")
	var press := InputEventJoypadButton.new()
	press.device = 5
	press.button_index = JOY_BUTTON_Y
	press.pressed = true
	pad._input(press)
	pad._input(press)
	t.eq(said, ["xbox"], "said once, not for every press")
	pad.keys_only = true
	press.device = 6
	pad._input(press)
	t.eq(pad._device, 5, "presses meant for a game do not count")
	pad.free()
	over()


## The shortcut for fast forward in words.
func _words(c: Dictionary, called: Dictionary) -> String:
	return Shortcuts.words("fast", {"with": c.with, "fast": c}, called)
