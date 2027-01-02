extends RefCounted
## The controls: the page with the buttons of the handheld, and starting again.

const CHOICES := UchiiButton.KEYS

var t: SceneTree


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	removing()
	resetting()
	handhelds()
	back_buttons()
	drawings()
	lines()
	sentences()
	what_was_pressed()
	setting_them()
	no_note()
	await page()
	await menu_rows()
	over()


func over() -> void:
	ControlsReset.run(ControlsReset.ALL)
	ExtraButtons.device = {}
	ExtraButtons.failed = false
	ExtraButtons.sits = UchiiButton.OFF
	UchiiButton.backs = []
	ExtraButtons.looks_like = ExtraButtons.UNKNOWN
	ButtonIcons._maker = ""
	ButtonIcons._seen = ""


# ---- starting again


func removing() -> void:
	Prefs.write("controls/fast_button", "x")
	Prefs.remove("controls/fast_button")
	var kept := ConfigFile.new()
	kept.load(Prefs.FILE)
	t.eq([Prefs.read("controls/fast_button"), kept.has_section_key("controls", "fast_button")], ["rt", false], "a removed choice is not in the file, so a later default counts")
	Prefs.remove("controls/fast_button")
	t.eq(Prefs.read("controls/fast_button"), "rt", "removing nothing does no harm")


func resetting() -> void:
	var all := Prefs.DEFAULTS.keys().filter(func(key: String) -> bool: return key.begins_with("controls/") or key.begins_with("wii/"))
	var covered := ControlsReset.ALL.duplicate()
	all.sort()
	covered.sort()
	t.eq(covered, all, "every choice about the controls goes back")
	var other := {"controls/icons": "nintendo", "controls/icons_colour": true, "controls/swap_confirm": true, "controls/uchii_button": "menu", "controls/uchii_button_others": "guide", "controls/uchii_button_pads": {"2dc8:6012": {"name": "8BitDo", "use": "off"}}, "controls/fast_how": "toggle", "controls/fast_button": "a", "controls/save_button": "b", "controls/load_button": "off", "controls/fast_speed": 2.0, "wii/controller": "classic"}
	for key: String in other:
		Prefs.write(key, other[key])
	Prefs.write("sound/on", false)
	t.eq(ControlsReset.is_needed(ControlsReset.BUTTONS), true, "something differs")
	ControlsReset.run(ControlsReset.BUTTONS)
	t.eq([ControlsReset.is_needed(ControlsReset.BUTTONS), Prefs.read("controls/swap_confirm"), Prefs.read("controls/fast_button")], [false, true, "a"], "only the Uchii button, on every controller")
	ControlsReset.run(ControlsReset.ALL)
	t.eq([ControlsReset.is_needed(ControlsReset.ALL), Prefs.read("sound/on")], [false, false], "all of the controls, and nothing else")
	Prefs.remove("sound/on")
	t.eq(ControlsReset.words(true), "These go back to how they were at first: the Uchii button, on every controller, the button that confirms, the button icons and their colours, the shortcuts in emulated games, and the controllers for Wii games.", "said before")
	t.eq(ControlsReset.words(false).contains("shortcuts"), false, "only what is there")


# ---- the handhelds


func handhelds() -> void:
	for one: Array in [
		[["Lenovo Legion Go"], "83E1", "Legion Go", "Legion L"], [["Lenovo Legion Go 2"], "", "Legion Go 2", "Legion L"],
		[["Lenovo Legion Go S"], "", "Legion Go S", "Legion L" if OS.get_name() == "Windows" else "Left system button"], [["ASUS ROG Ally X"], "", "ROG Ally X", "Command Center"],
		[["ASUS ROG Xbox Ally"], "", "ROG Xbox Ally", "Xbox"], [["Another name"], "ROG Ally RC71L_RC71L", "ROG Ally", "Command Center"],
		[["Horipad Steam", "Lenovo Legion Go"], "", "Legion Go", "Legion L"],
		[["GPD Win4"], "G1618-04", "GPD Win4", "System button 1"], [[""], "", "handheld", "System button 1"], [[], "", "handheld", "System button 1"],
		[["A handheld with a very long name"], "", "handheld", "System button 1"],
	]:
		var got := Handheld.of(one[0], one[1])
		t.eq([Handheld.title(got), Handheld.short(got, "left")], ["Buttons on your " + one[2], one[3]], "%s, %s" % [one[0], one[1]])
	t.eq(["Lenovo Legion Go", "ASUS ROG Xbox Ally", ""].map(func(name_: String) -> String: return Handheld.in_words(Handheld.of([name_], ""), "right")), ["Legion R", "The Library button", "System button 2"], "in a sentence")
	# By InputPlumber's name and by what the computer or its mainboard says.
	for one: Array in [
		["Steam Deck", "Jupiter", "", "Steam Deck", "Steam", "Quick Access"], ["Steam Deck", "Galileo", "", "Steam Deck", "Steam", "Quick Access"],
		["MSI Claw", "Claw A1M", "MS-1T41", "MSI Claw", "MSI Button", "Quick Settings Button"],
		["MSI Claw 7 AI+ A2VM", "Claw 7 AI+ A2VM", "MS-1T42", "MSI Claw 7 AI+", "MSI Button", "Quick Settings Button"],
		["MSI Claw 8 AI+ A2VM", "Claw 8 AI+ A2VM", "MS-1T52", "MSI Claw 8 AI+", "MSI Button", "Quick Settings Button"],
		["MSI Claw A8 BZ2EM", "Claw A8 BZ2EM", "MS-1T8K", "MSI Claw A8", "MSI Button", "Quick Settings Button"],
		["MSI Claw 8 EX AI+ CG3EM", "Claw 8 EX AI+ CG3EM", "MS-1T91", "MSI Claw 8 EX AI+", "Quick Settings Button", "MSI Button"],
		["Zotac Zone", "", "G0A1W", "ZOTAC ZONE", "ZONE Button", "MORE Button"], ["Zotac Zone", "", "G1A1W", "ZOTAC ZONE", "ZONE Button", "MORE Button"],
		["Acer Atlas 8", "Predator PA08-I51", "F900_PTG", "Predator Atlas 8", "Home Button", "PredatorSense Button"],
	]:
		for got: Dictionary in [Handheld.of([one[0]], "", ""), Handheld.of([], one[1], one[2])]:
			t.eq([got.name, Handheld.short(got, "left"), Handheld.short(got, "right")], one.slice(3), "%s, %s" % [one[0], one[2]])
	var air := Handheld.of(["AYANEO Air"], "", "")
	t.eq([air.name, Handheld.in_words(air, "left"), Handheld.in_words(air, "right"), air.shape.keys], ["AYANEO AIR", "The AYA Button", "The = Button", {}], "names without a drawing")
	t.eq([Handheld.of([], "MacBookAir10,1", "").name, Handheld.of([], "", "").name], ["handheld", "handheld"], "another computer is none of them")
	# Lenovo sells the same model numbers with Windows and with SteamOS.
	for code: String in ["83L3", "83N6", "83Q2", "83Q3"]:
		t.eq(["Windows", "Linux"].map(func(system: String) -> String: return Handheld.short(Handheld.of([], code, "", system), "left")), ["Legion L", "Left system button"], code + ": only Windows tells what is printed there")
	t.eq(Handheld.of([], "83L3", "", "Windows").shape, HandheldShapes.LEGION_GO_S, "the drawing stays the same")
	t.eq([Handheld.short(Handheld.of([], ""), "view"), Handheld.of([], "").shape.ways], ["View", {}], "an unknown one shows no places")


func back_buttons() -> void:
	for one: Array in [
		["Lenovo Legion Go", {"LeftPaddle1": "Y1", "LeftPaddle2": "Y2", "RightPaddle1": "Y3", "RightPaddle2": "M3", "RightStickTouch": "M2", "RightPaddle3": ""}],
		["Lenovo Legion Go 2", {"LeftPaddle1": "Y1", "RightPaddle1": "Y3", "LeftStickTouch": "M1", "Keyboard": "Desktop button", "QuickAccess2": "Page button"}],
		["Lenovo Legion Go S", {"LeftPaddle1": "Y1", "RightPaddle1": "Y2", "LeftPaddle2": ""}],
		["ASUS ROG Ally", {"LeftPaddle1": "M2", "RightPaddle1": "M1", "Keyboard": ""}], ["ASUS ROG Xbox Ally", {"LeftPaddle1": "M2", "RightPaddle1": "M1", "Keyboard": "Command Center button"}],
		["Steam Deck", {"LeftPaddle1": "L4", "LeftPaddle2": "L5", "RightPaddle1": "R4", "RightPaddle2": "R5"}],
		["MSI Claw", {"LeftPaddle1": "M2", "RightPaddle1": "M1"}], ["MSI Claw 8 EX AI+ CG3EM", {"LeftPaddle1": "M2", "RightPaddle1": "M1"}],
		["Zotac Zone", {"LeftPaddle1": "M2", "RightPaddle1": "M1", "QuickAccess2": "HOME Button"}], ["Acer Atlas 8", {"LeftPaddle1": "M2", "RightPaddle1": "M1"}],
		["AYANEO Air", {"LeftTop": "LC", "RightTop": "RC"}], ["GPD Win4", {"LeftPaddle1": ""}],
	]:
		for button: String in one[1]:
			t.eq(Handheld.back_name(Handheld.of([one[0]], "", ""), button), one[1][button], "%s: %s" % [one[0], button])
	t.eq([Handheld.back_name(Handheld.ALL["Steam Deck"], "Gamepad:Button:RightPaddle2"), Handheld.back_name({}, "LeftPaddle1")], ["R5", ""], "InputPlumber's long word, and no handheld")
	for name_: String in Handheld.ALL:
		var named: Array = Handheld.ALL[name_].back.values()
		t.eq(named.size(), named.reduce(func(all: Dictionary, one: String) -> Dictionary: return all.merged({one: true}), {}).size(), "no two with one name: " + name_)
		t.eq(Handheld.ALL[name_].back.has("Guide") or Handheld.ALL[name_].back.has("QuickAccess"), false, "the two beside the screen have their own names: " + name_)


func shapes() -> Dictionary:
	var out := {"plain": HandheldShapes.PLAIN}
	for name_: String in Handheld.ALL:
		out[name_] = Handheld.ALL[name_].shape
	return out


func drawings() -> void:
	var whole := Rect2(Vector2.ZERO, Handheld.SIZE)
	var all := shapes()
	for name_: String in all:
		var s: Dictionary = all[name_]
		var named: Array = s.cards[0] + s.cards[1]
		named.sort()
		t.eq(named, ["left", "menu", "right", "view"], "each of the four has a card: " + name_)
		var parts: Array = s.keys.values() + s.soft + [s.cross] + s.round.map(circle)
		t.eq(parts.all(func(r: Rect2) -> bool: return whole.encloses(r) and s.body.any(func(b: Array) -> bool: return b[0].encloses(r))), true, "everything is on the body: " + name_)
		var touching := []
		for i in parts.size():
			for j in i:
				if parts[i].grow(-1).intersects(parts[j]) and not (s.round.map(circle).has(parts[i]) and s.round.map(circle).has(parts[j])):
					touching.append([parts[i], parts[j]])
		t.eq(touching, [], "nothing lies over another: " + name_)
		if not s.keys.is_empty():
			t.eq([s.keys.size(), s.ways.size()], [4, 4], "all four have their place: " + name_)
			for side in 2:
				t.eq(s.cards[side].all(func(id: String) -> bool: return (s.keys[id].get_center().x < whole.size.x / 2) == (side == 0)), true, "a card is on the side of its button: " + name_)
	var go: Dictionary = HandheldShapes.LEGION_GO.keys
	t.eq([go.menu.position.y < go.view.position.y, go.view.position.y > HandheldShapes.LEGION_GO.cross.end.y, go.menu.end.x < 96], [true, true, true], "Legion Go: Menu above View, below the D-pad, on the left")

	# What the makers' front views show. `right` of the screen or `left` of it is
	# checked with the cards.
	for one: Array in [["LEGION_GO_2", "left", "view"], ["LEGION_GO_S", "left", "view"], ["ROG_ALLY", "view", "left"], ["ROG_ALLY", "menu", "right"], ["STEAM_DECK", "view", "left"], ["STEAM_DECK", "menu", "right"], ["MSI_CLAW", "view", "left"], ["MSI_CLAW", "menu", "right"], ["MSI_CLAW_EX", "view", "left"], ["MSI_CLAW_EX", "menu", "right"], ["ZOTAC_ZONE", "view", "left"], ["ZOTAC_ZONE", "menu", "right"], ["PREDATOR_ATLAS", "left", "view"], ["PREDATOR_ATLAS", "right", "menu"]]:
		var keys: Dictionary = _shape(one[0]).keys
		t.eq(keys[one[1]].end.y <= keys[one[2]].position.y, true, "%s: %s above %s" % one)
	var deck := HandheldShapes.STEAM_DECK
	t.eq([deck.soft[0].end.y < deck.keys.left.position.y, deck.soft[1].end.y < deck.keys.right.position.y], [true, true], "Steam Deck: both below the trackpads")
	var zone := HandheldShapes.ZOTAC_ZONE
	t.eq(zone.keys.right.end.x < zone.soft[2].position.x, true, "ZOTAC ZONE: MORE is nearer to the screen than HOME")


func _shape(name_: String) -> Dictionary:
	return (load("res://src/handheld_shapes.gd") as Script).get_script_constant_map()[name_]


func circle(one: Array) -> Rect2:
	return Rect2(one[0], Vector2.ZERO).grow(one[1])


## Each line begins at its card, ends at the edge of its button and crosses
## neither another line nor anything else on the way.
func lines() -> void:
	var all := shapes()
	for name_: String in all:
		var s: Dictionary = all[name_]
		for wide: float in [1280.0, 1422.0]:
			var page_ := {}
			var left := roundf((wide - Handheld.SIZE.x) / 2)
			for side in 2:
				for i in s.cards[side].size():
					page_[s.cards[side][i]] = Rect2(Vector2(ButtonsPage.EDGE if side == 0 else wide - ButtonsPage.EDGE - ButtonsPage.CARD.x, ButtonsPage.TOP + i * (ButtonsPage.CARD.y + 10)) - Vector2(left, ButtonsPage.DRAWING), ButtonsPage.CARD)
			# And the one of a back button, in its place at the right.
			page_["back"] = Rect2(Vector2(wide - ButtonsPage.EDGE - ButtonsPage.CARD.x - left, ButtonsPage.TOP + ButtonsPage.BACK_ROW * ButtonsPage.STEP - ButtonsPage.DRAWING), ButtonsPage.CARD)
			t.eq([s.cards[1].size() <= ButtonsPage.BACK_ROW, ButtonsPage.TOP + 3 * ButtonsPage.STEP - 10 <= ButtonsPage.LOWER], [true, true], "room for a back button: " + name_)
			var drawn := {}
			for id: String in s.ways:
				var points := HandheldPicture.line(s.ways[id], page_[id])
				drawn[id] = points
				var key: Rect2 = s.keys[id]
				var end: Vector2 = points[-1]
				var about := "%s at %d, %s: " % [name_, wide, id]
				t.eq(key.grow(1).has_point(end) and not key.grow(-2).has_point(end), true, about + "meets its button")
				t.eq(page_[id].grow(1).has_point(points[0]), true, about + "begins at its card")
				var others: Array = s.round.map(circle) + s.soft + [s.cross] + s.keys.values().filter(func(r: Rect2) -> bool: return r != key) + page_.values().filter(func(r: Rect2) -> bool: return r != page_[id])
				var hit := []
				for i in points.size() - 1:
					t.eq(is_equal_approx(points[i].x, points[i + 1].x) or is_equal_approx(points[i].y, points[i + 1].y), true, about + "is straight")
					hit += others.filter(func(r: Rect2) -> bool: return r.intersects(Rect2(points[i], Vector2.ZERO).expand(points[i + 1]).grow(1.4)))
				t.eq(hit, [], about + "runs over nothing")
			for a: String in drawn:
				for b: String in drawn:
					if a < b:
						t.eq(cross(drawn[a], drawn[b]), false, "%s at %d: %s and %s do not cross" % [name_, wide, a, b])


func cross(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for i in a.size() - 1:
		for j in b.size() - 1:
			if Geometry2D.segment_intersects_segment(a[i], a[i + 1], b[j], b[j + 1]) != null:
				return true
	return false


# ---- what it says


func sentences() -> void:
	for one: Array in [
		[["menu", "steam"], "L opens Uchii's menu. In games it opens Steam's menu."],
		[["quick", "quick"], "L opens quick settings, in games too."],
		[["quick", "view"], "L opens quick settings. In games it is the game's View."],
		[["menu", "start"], "L opens Uchii's menu. In games it is the game's Menu."],
	]:
		t.eq(ExtraButtons.sentence("L", one[0]), one[1], "said of a press")
	t.eq(ExtraButtons.WORDS.values().has("Menu"), false, "never only Menu")
	var go: Dictionary = Handheld.ALL["Lenovo Legion Go"]
	var l := ButtonWords.inside(Handheld.in_words(go, "left"))
	var r := ButtonWords.inside(Handheld.in_words(go, "right"))
	t.eq(ButtonWords.explain("menu", go), ["Menu opens quick settings, so %s is the game's Menu now." % r, "View and %s trade places too." % l], "what Menu does")
	t.eq(ButtonWords.explain("view", go), ["View opens quick settings, so %s is the game's View now." % l, "Menu and %s trade places too." % r], "what View does")
	t.eq(ButtonWords.explain("LeftPaddle1", go)[0], "%s opens quick settings. Nothing had to trade places." % ExtraButtons.back_name("LeftPaddle1", go), "what a back button does")
	t.eq(ButtonWords.explain("menu", Handheld.ALL["ASUS ROG Xbox Ally"])[0], "Menu opens quick settings, so the Library button is the game's Menu now.", "with a name that is none")
	t.eq([ButtonWords.explain("LeftPaddle1", go)[0], ExtraButtons.back_name(UchiiButton.SIDE, go), ExtraButtons.back_name("LeftPaddle1", {})], ["Y1 opens quick settings. Nothing had to trade places.", "M2", "Back button"], "back buttons by the name on them, where somebody looked")
	# There the one called Quick Settings is on the left, and opens them.
	var ex: Dictionary = Handheld.ALL["MSI Claw 8 EX AI+ CG3EM"]
	UchiiButton.switched = true
	t.eq(ButtonWords.explain(UchiiButton.usual(), ex), ["The Quick Settings Button opens quick settings.", "View and Menu stay the game's."], "a Claw 8 EX as built")
	t.eq(ButtonWords.explain("menu", ex), ["Menu opens quick settings, so the MSI Button is the game's Menu now.", "View and the Quick Settings Button trade places too."], "and with Menu, by place")
	t.eq(ExtraButtons.sentence(ExtraButtons.in_words("right", ex), UchiiButton.does("left", true).right), "The MSI Button opens Uchii's menu. In games it opens Steam's menu.", "and its right one")
	t.eq(ExtraButtons.sentence(ExtraButtons.in_words("left", ex), UchiiButton.does(UchiiButton.OFF, true).left), "The Quick Settings Button opens Steam's quick access, in games too.", "with none")
	UchiiButton.switched = false
	t.eq(ButtonWords.explain(UchiiButton.OFF, go)[0], "No button opens quick settings in a game.", "what none does")
	var b := ButtonMap.new()
	t.eq(ButtonWords.value(b), "Hold View + Menu", "in the row, without a handheld")
	b._devices.append("x")
	b._names = {"x": "Lenovo Legion Go"}
	for one: Array in [["set", Handheld.short(go, "right")], ["setting", "Setting it"], ["failed", "Could not be set"]]:
		b.how = one[0]
		t.eq(ButtonWords.value(b), one[1], "in the row when it is " + one[0])
	b.free()


## The event each button sends while the page is open, by the map itself.
func what_was_pressed() -> void:
	var was := FileAccess.get_file_as_string("res://tests/legion_go_map.yaml")
	UchiiButton.backs = ["LeftPaddle1", "RightPaddle2"]
	var find := ButtonMap.remapped(was, "find", "menu")
	var events := {"KeyF13": key(KEY_F13), "KeyF14": key(KEY_F14), "KeyF17": key(KEY_F17), "KeyF18": key(KEY_F18), "Select": pad(JOY_BUTTON_BACK), "Start": pad(JOY_BUTTON_START)}
	for id: String in UchiiButton.FOUR + UchiiButton.backs:
		t.eq(ExtraButtons.pressed_by(events[t.sent(find, UchiiButton.CAPABILITY.get(id, id))]), id, id + " is known")
	t.eq([ExtraButtons.pressed_by(pad(JOY_BUTTON_A)), ExtraButtons.pressed_by(key(KEY_TAB)), ExtraButtons.pressed_by(key(KEY_F19))], ["", "", ""], "no other button is")
	UchiiButton.backs = []


func pad(index: JoyButton, down := true) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = index
	e.pressed = down
	return e


func key(code: Key, down := true) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	return e


# ---- InputPlumber


## Without the real one: what Uchii makes of its answers.
func setting_them() -> void:
	var b := ButtonMap.new()
	var said := []
	b.changed.connect(func() -> void: said.append([b.how, b.sits]))
	b._devices.append("x")
	b._names = {"x": "Lenovo Legion Go"}
	b.apply()
	t.eq([b.how, said], ["setting", []], "nothing is claimed before InputPlumber answered")
	b._note({"ok": true, "sits": "menu"})
	b._note({"ok": true, "sits": "find"})
	b._note({"ok": false, "sits": "menu"})
	b._note({"ok": false, "sits": "menu"})
	t.eq(said, [["set", "menu"], ["failed", "menu"]], "each change is told once")
	t.eq(b.device().name, "Legion Go", "the handheld by its name")
	b._over = true
	t.eq([b._work("front"), b._look], [{"ok": true, "sits": "off"}, true], "a worker that comes after the end does nothing")
	b.free()
	var none := ButtonMap.new()
	none._look = false
	none.look()
	t.eq([none._look, none.device()], [true, {}], "not there yet: looked for again")
	none.apply()
	t.eq(none.how, "", "without the buttons there is nothing to set")
	none.free()
	ExtraButtons.device = Handheld.ALL["Lenovo Legion Go"]
	Prefs.write(UchiiButton.HANDHELD, "menu")
	t.eq(Pad.word("menu"), "View", "with Menu chosen")
	ExtraButtons.failed = true
	t.eq(Pad.word("menu"), "Menu", "refused: the hints name what still works")
	ExtraButtons.failed = false
	ControlsReset.run(CHOICES)


class Map extends ButtonMap:
	var loaded := FileAccess.get_file_as_string("res://tests/legion_go_map.yaml")

	func _profile(_device: String) -> String:
		return loaded

	func _call(_device: String, what: Array) -> bool:
		loaded = what[2]
		return true

	# Nothing of the computer that runs the tests.
	func _guard() -> bool:
		return true


## The player's map can only come back from the note.
func no_note() -> void:
	var m := Map.new()
	m._look = false
	m._devices.append("x")
	var was := m.loaded
	var note := ProjectSettings.globalize_path(m._saved("x"))
	# Something in the way, as if the drive were full.
	DirAccess.make_dir_absolute(note)
	t.eq([m._work("front"), m.loaded == was], [{"ok": false, "sits": "off"}, true], "without a note of it the player's map stays")
	DirAccess.remove_absolute(note)
	t.eq([m._work("front"), ButtonMap.is_ours(m.loaded), FileAccess.get_file_as_string(note) == was], [{"ok": true, "sits": "right"}, true, true], "with one ours is loaded")
	m._work("game")
	t.eq(FileAccess.get_file_as_string(note) == was, true, "ours is never noted as the player's")
	m._over = true
	m._work("off")
	t.eq(m.loaded == was, true, "and theirs comes back at the end")
	DirAccess.remove_absolute(note)
	m.free()


# ---- the page


func page() -> void:
	await t.process_frame
	# Not the controllers of the computer this runs on.
	PadWatch.list = "res://tests/no_controllers"
	# As on Linux. Windows leaves that one out, see UchiiButtonTests.
	var listens := ButtonPicker.can_listen
	ButtonPicker.can_listen = true
	t.root.size = Vector2i(1280, 800)
	OS.set_environment("GAMESCOPE_WAYLAND_DISPLAY", "x")
	OS.set_environment("SteamGamepadUI", "1")
	var b := ButtonMap.new()
	b._devices.append("x")
	b._names = {"x": "Lenovo Legion Go"}
	b.how = "set"
	Prefs.write(UchiiButton.HANDHELD, "menu")
	UchiiButton.backs = ["LeftPaddle1", "RightPaddle1"]
	var opened := []
	var p := ButtonsPage.new(b, func(l: Layer) -> void: opened.append(l), Callable(), func() -> void: opened.append("shortcuts"), func() -> String: return "RT, X, Y")
	var chosen := [0]
	var ended := [0]
	p.chose.connect(func() -> void: chosen[0] += 1)
	p.closed.connect(func() -> void: ended[0] += 1)
	t.root.add_child(p)
	await t.process_frame
	t.eq([b.finding, p._picker._ids()[p._picker._at], p._notice(), p.hints()], [true, "menu", [], [["back", "Back"]]], "it opens on the one in use")
	t.eq(p.keeps("menu") and p.keeps("quick") and not p.keeps("back"), true, "the four open nothing meanwhile")
	t.eq(p.is_at_top(), true, "up from here is the status pill")
	p.move(Vector2i.LEFT)
	t.eq([p.hints()[1], UchiiButton.on_handheld(), p._does().menu], [["accept", "Use this"], "menu", ["quick", "quick"]], "being on another one changes nothing")
	p.press("accept")
	t.eq([UchiiButton.on_handheld(), chosen[0], p._tip()[1]], ["right", 1, "View and Menu stay the game's."], "confirming does, and the page says what it means")
	p.press("accept")
	t.eq(chosen[0], 1, "what is in use already is not chosen again")
	for one: Array in [["left", key(KEY_F14)], ["right", key(KEY_F13)], ["view", pad(JOY_BUTTON_BACK)], ["menu", pad(JOY_BUTTON_START)], ["RightPaddle1", key(KEY_F18)]]:
		p._input(one[1])
		t.eq(p._lit, one[0], "lights up: " + one[0])
	t.eq(p._tip()[0].ends_with("does nothing for Uchii."), true, "a back button that was not chosen")
	p._input(key(KEY_F14))
	t.eq(p._tip(), [Handheld.in_words(p._device, "left") + " opens Uchii's menu.", "In games it opens Steam's menu."], "a press is told as the cards show it")
	t.root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await t.process_frame
	t.eq(p._lit, "", "nothing stays down when another window comes")
	ExtraButtons.looks_like = "playstation"
	p._input(pad(JOY_BUTTON_START))
	t.eq(p._lit, "menu", "a controller without a name counts as the handheld's")
	ExtraButtons.looks_like = ExtraButtons.UNKNOWN
	p._light("")
	# Any other button.
	p.move(Vector2i.RIGHT)
	p.move(Vector2i.RIGHT)
	t.eq(p.hints()[1], ["accept", "Press a button"], "the one that listens")
	p.press("accept")
	t.eq(opened[-1] is ButtonFinder, true, "asks for a press")
	opened[-1].found.emit(ButtonAnswer.on_handheld("LeftPaddle1", p._device))
	t.eq([UchiiButton.on_handheld(), chosen[0], p._picker._used()], ["LeftPaddle1", 2, ButtonPicker.ANOTHER], "what was found is used")
	opened[-1].found.emit(ButtonAnswer.on_pad({"id": "2dc8:6012", "name": "8BitDo Ultimate 2", "own": false, "copy": false, "keys": ""}, [306]))
	t.eq([UchiiButton.on_handheld(), UchiiButton.of_pad("2dc8:6012")], ["LeftPaddle1", "key:306"], "on another controller it is for that one")
	p._look_for_pads()
	t.eq(p._rows().map(func(row: Array) -> Array: return [row[2], row[3], row[4]]), [["8BitDo Ultimate 2", "Extra button 1, not connected", ""], ["Any other", "", "Hold View + Menu"], ["Shortcuts", "Emulated games", "RT, X, Y"]], "and has a row")
	p.move(Vector2i.RIGHT)
	t.eq([p._row, p._picker.active], [0, false], "to the right are the others")
	p.press("accept")
	var l: PadButtonLayer = opened[-1]
	t.root.add_child(l)
	await t.process_frame
	t.eq(l._picker._ids().size(), 5, "a controller can also do as all others")
	l._picker._at = 4
	l.press("accept")
	t.eq([UchiiButton.has_own("2dc8:6012"), chosen[0]], [false, 4], "and then has no choice of its own")
	l._picker._at = 1
	l.press("accept")
	t.eq([UchiiButton.of_pad("2dc8:6012"), UchiiButton.others()], ["guide", "both"], "only this one")
	l.free()
	p.move(Vector2i.DOWN)
	p.move(Vector2i.DOWN)
	p.press("accept")
	t.eq(opened[-1], "shortcuts", "the shortcuts are one press away")
	p.move(Vector2i.LEFT)
	t.eq([p._row, p._picker.active], [-1, true], "and back")
	p._picker._tapped(5)
	t.eq([p._picker._at, UchiiButton.on_handheld()], [5, "LeftPaddle1"], "a tap looks first")
	p._picker._tapped(5)
	t.eq(UchiiButton.on_handheld(), UchiiButton.OFF, "the second one uses it")
	p.press("back")
	t.eq(ended[0], 1, "back closes it")
	b._note({"ok": false, "sits": "menu"})
	t.eq(p._notice()[0], ButtonsPage.FAILED, "a refusal is said")
	t.eq(p._tip()[0], "Your choice is not set yet.", "and nothing sounds as if it worked")
	b._note({"ok": true, "sits": "right"})
	OS.unset_environment("GAMESCOPE_WAYLAND_DISPLAY")
	Prefs.write(UchiiButton.HANDHELD, "right")
	t.eq(p._does().right, ["quick", "steam_quick"], "on the desktop games have Steam's")
	OS.set_environment("GAMESCOPE_WAYLAND_DISPLAY", "x")
	for name_: String in shapes():
		for wide: int in [1280, 1422]:
			p._device = Handheld.of([name_], "")
			UchiiButton.switched = p._device.get("switched", false)
			b._names = {"x": name_}
			t.root.size = Vector2i(wide, 800)
			for choice: String in UchiiButton.FOUR + ["LeftPaddle1", UchiiButton.OFF, PanelHold.BOTH]:
				Prefs.write(UchiiButton.HANDHELD, choice)
				b.how = "failed"
				p._light("")
				await t.process_frame
				t.eq(outside(p), [], "%s at %d, %s, refused: every word fits" % [name_, wide, choice])
				b.how = "set"
				for lit: String in ["", "left", "right", "view", "menu", "RightPaddle1"]:
					p._light(lit)
					await t.process_frame
					t.eq(outside(p), [], "%s at %d, %s, %s pressed: every word fits" % [name_, wide, choice, lit])
				t.eq(cut(p), [], "%s at %d, %s: no name is cut short" % [name_, wide, choice])
	UchiiButton.switched = false
	t.root.remove_child(p)
	t.eq(b.finding, false, "the buttons are Steam's and the game's again however it closes")
	p.free()
	b._devices.clear()
	# A PC: only the controllers.
	p = ButtonsPage.new(b, func(layer: Layer) -> void: opened.append(layer))
	t.root.add_child(p)
	for wide: int in [1280, 1422]:
		t.root.size = Vector2i(wide, 800)
		for use: String in [PanelHold.BOTH, PanelHold.GUIDE, UchiiButton.OFF]:
			Prefs.write(UchiiButton.OTHERS, use)
			p.refresh()
			await t.process_frame
			t.eq(outside(p), [], "a PC at %d, %s: every word fits" % [wide, use])
			t.eq(cut(p), [], "a PC at %d, %s: no name is cut short" % [wide, use])
	t.eq([p._picker._ids()[0], p._rows()[0][3]], [PanelHold.BOTH, "Hold Xbox button, not connected"], "every controller, and the one with a choice of its own")
	# InputPlumber can be slow to start.
	b._devices.append("x")
	p.refresh()
	t.eq([p._device.get("shape") != null, UchiiButton.usual() in p._picker._ids()], [true, true], "a handheld that is found later is drawn, with its own choices")
	b._devices.clear()
	p.refresh()
	t.eq(p._picker._ids()[0], PanelHold.BOTH, "and a PC again after that")
	ButtonPicker.can_listen = false
	p.refresh()
	await t.process_frame
	t.eq([p._picker._ids(), outside(p), cut(p)], [[PanelHold.BOTH, PanelHold.GUIDE, UchiiButton.OFF], [], []], "and on Windows without any other button")
	ButtonPicker.can_listen = listens
	PadWatch.list = PadWatch.LIST
	p.free()
	ControlsReset.run(CHOICES)
	UchiiButton.backs = []
	OS.unset_environment("GAMESCOPE_WAYLAND_DISPLAY")
	OS.unset_environment("SteamGamepadUI")
	for one: Variant in opened:
		if is_instance_valid(one) and one is Layer:
			one.free()
	b.free()
	t.root.size = Vector2i(1280, 800)


## Words that end in dots, as there is no room for them.
func cut(p: Node) -> Array:
	var out := []
	for one: Node in p.find_children("*", "Label", true, false):
		var l: Label = one
		if l.clip_text and l.is_visible_in_tree() and l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 0.5:
			out.append(l.text)
	return out


## Labels that are larger than the card or the space they are in.
func outside(p: Control) -> Array:
	var out := []
	for one: Node in p.get_children():
		if not one is Control or not one.visible:
			continue
		if one.size.x > 0 and (one.get_combined_minimum_size().x > one.size.x + 0.5 or one.get_combined_minimum_size().y > one.size.y + 0.5):
			out.append([one, one.size])
		var edge := ButtonsPage.EDGE - 0.5 if one is PanelContainer else 0.0
		if not Rect2(Vector2.ZERO, p.size).grow_individual(-edge, 0, -edge, 0).encloses(one.get_rect()):
			out.append([one, one.get_rect()])
	# One that got smaller than asked for has grown over what is below it.
	var cards := p.get_children().filter(func(c: Node) -> bool: return c is Control and not c is HandheldPicture)
	for i in cards.size():
		for j in i:
			if cards[i].get_rect().intersects(cards[j].get_rect()):
				out.append([cards[i].get_rect(), cards[j].get_rect()])
	return out


# ---- rows of a menu


func menu_rows() -> void:
	var m := UchiiMenu.new("Controls", func() -> Array: return [
		["a", "gear-six", "One", "", {"opens": true}],
		["b", "gear-six", "Two", "", {"below": "And more about it", "apart": true}],
	])
	t.root.add_child(m)
	await t.process_frame
	await t.process_frame
	t.eq(m._rows.size(), 2, "the space is not a row")
	t.eq([m._rows[0].size.y, m._rows[1].size.y], [float(UchiiMenu.ROW), float(UchiiMenu.TALL)], "a second line has room")
	t.eq(m._rows[1].position.y - m._rows[0].position.y > UchiiMenu.ROW + UchiiMenu.APART, true, "one stands apart")
	t.eq(m._rows.map(func(row: Control) -> int: return row.find_children("*", "TextureRect", true, false).size()), [2, 1], "an arrow where a page opens")
	m.free()
