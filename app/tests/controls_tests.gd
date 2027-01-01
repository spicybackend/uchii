extends RefCounted
## The controls: the page with the buttons of the handheld, and starting again.

const CHOICES := ["controls/own_menus", "controls/own_in_games", "controls/swap_legion"]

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
	ExtraButtons.sits_swapped = false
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
	var other := {"controls/icons": "nintendo", "controls/icons_colour": true, "controls/swap_confirm": true, "controls/own_menus": false, "controls/own_in_games": false, "controls/swap_legion": true, "controls/fast_how": "toggle", "controls/fast_with": "menu", "controls/fast_button": "a", "controls/save_button": "b", "controls/load_button": "off", "controls/fast_speed": 2.0, "wii/controller": "classic"}
	for key: String in other:
		Prefs.write(key, other[key])
	Prefs.write("sound/on", false)
	t.eq(ControlsReset.is_needed(ControlsReset.BUTTONS), true, "something differs")
	ControlsReset.run(ControlsReset.BUTTONS)
	t.eq([ControlsReset.is_needed(ControlsReset.BUTTONS), Prefs.read("controls/swap_confirm"), Prefs.read("controls/fast_with")], [false, true, "menu"], "only the three of these buttons")
	ControlsReset.run(ControlsReset.ALL)
	t.eq([ControlsReset.is_needed(ControlsReset.ALL), Prefs.read("sound/on")], [false, false], "all of the controls, and nothing else")
	Prefs.remove("sound/on")
	t.eq(ControlsReset.words(Handheld.ALL["Lenovo Legion Go"], true), "These go back to how they were at first: the buttons on your Legion Go, the button that confirms, the button icons and their colours, the shortcuts in emulated games, what opens the quick settings over a game, and the controllers for Wii games.", "said before")
	t.eq(ControlsReset.words({}, false), "These go back to how they were at first: the button that confirms, the button icons and their colours, what opens the quick settings over a game, and the controllers for Wii games.", "only what is there")


# ---- the handhelds


func handhelds() -> void:
	for one: Array in [
		[["Lenovo Legion Go"], "83E1", "Legion Go", "Legion L"], [["Lenovo Legion Go 2"], "", "Legion Go 2", "Legion L"],
		[["Lenovo Legion Go S"], "", "Legion Go S", "Left system button"], [["ASUS ROG Ally X"], "", "ROG Ally X", "Command Center"],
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
		[["menu", "steam"], "Legion L opens Uchii's menu. In games it opens Steam's menu."],
		[["quick", "quick"], "Legion L opens Uchii's quick settings, in games too."],
		[["quick", "view"], "Legion L opens Uchii's quick settings. In games it is the game's View."],
		[["menu", "start"], "Legion L opens Uchii's menu. In games it is the game's Menu."],
	]:
		t.eq(ExtraButtons.sentence("Legion L", one[0]), one[1], "said of a press")
	t.eq(ExtraButtons.WORDS.values().has("Menu"), false, "never only Menu")
	t.eq(ButtonsPage.layout_words("swapped", "Legion L and Legion R", true), ["In games, View and Menu open Steam and Uchii.", "Legion L and Legion R are the game's View and Menu."], "swapped")
	t.eq(ButtonsPage.layout_words("built", "Legion L and Legion R", false), ["In games, Legion L and Legion R open Steam's menus.", "View and Menu are the game's."], "as built, on the desktop")
	for one: Array in [["set", "As built"], ["setting", "Setting them"], ["failed", "Could not be set"]]:
		t.eq(ButtonsPage.value(one[0]), one[1], "in the row when it is " + one[0])


## The event each button sends while the page is open, by the map itself.
func what_was_pressed() -> void:
	const PLACES := {"view": "Select", "menu": "Start", "left": "Guide", "right": "QuickAccess"}
	var was := FileAccess.get_file_as_string("res://tests/legion_go_map.yaml")
	for swap: bool in [false, true]:
		var front := ButtonMap.remapped(was, "front", swap)
		for id: String in PLACES:
			var e: InputEvent = {"KeyF13": key(KEY_F13), "KeyF14": key(KEY_F14), "Select": pad(JOY_BUTTON_BACK), "Start": pad(JOY_BUTTON_START), "itself": pad(JOY_BUTTON_BACK if id == "view" else JOY_BUTTON_START)}[t.sent(front, PLACES[id])]
			t.eq(ExtraButtons.pressed_by(e, swap), id, "%s lights up, swapped: %s" % [id, swap])
	t.eq([ExtraButtons.pressed_by(pad(JOY_BUTTON_A), true), ExtraButtons.pressed_by(key(KEY_TAB), false)], ["", ""], "no other button does")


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
	b.changed.connect(func() -> void: said.append([b.how, b.sits_swapped]))
	b._devices.append("x")
	b._names = {"x": "Lenovo Legion Go"}
	b.apply()
	t.eq([b.how, said], ["setting", []], "nothing is claimed before InputPlumber answered")
	b._note({"ok": true, "swapped": true})
	b._note({"ok": true, "swapped": true})
	b._note({"ok": false, "swapped": true})
	t.eq(said, [["set", true], ["failed", true]], "each change is told once")
	t.eq([ButtonMap.is_swapped("name: Uchii menus swapped\n"), ButtonMap.is_swapped("name: Uchii menus\n"), ButtonMap.is_swapped("name: Mine swapped\n")], [true, false, false], "how a map sits is in its name")
	t.eq(b.device().name, "Legion Go", "the handheld by its name")
	b._over = true
	t.eq([b._work("front"), b._look], [{"ok": true, "swapped": false}, true], "a worker that comes after the end does nothing")
	b.free()
	var none := ButtonMap.new()
	none._look = false
	none.look()
	t.eq([none._look, none.device()], [true, {}], "not there yet: looked for again")
	none.apply()
	t.eq(none.how, "", "without the buttons there is nothing to set")
	none.free()
	ExtraButtons.device = Handheld.ALL["Lenovo Legion Go"]
	Prefs.write("controls/swap_legion", true)
	t.eq(Pad.word("menu"), "View", "swapped")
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


## The player's map can only come back from the note.
func no_note() -> void:
	var m := Map.new()
	m._look = false
	m._devices.append("x")
	var was := m.loaded
	var note := ProjectSettings.globalize_path(m._saved("x"))
	# Something in the way, as if the drive were full.
	DirAccess.make_dir_absolute(note)
	t.eq([m._work("front"), m.loaded == was], [{"ok": false, "swapped": false}, true], "without a note of it the player's map stays")
	DirAccess.remove_absolute(note)
	t.eq([m._work("front"), ButtonMap.is_ours(m.loaded), FileAccess.get_file_as_string(note) == was], [{"ok": true, "swapped": false}, true, true], "with one ours is loaded")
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
	t.root.size = Vector2i(1280, 800)
	OS.set_environment("GAMESCOPE_WAYLAND_DISPLAY", "x")
	OS.set_environment("SteamGamepadUI", "1")
	var b := ButtonMap.new()
	b._devices.append("x")
	b._names = {"x": "Lenovo Legion Go"}
	b.how = "set"
	Prefs.write("controls/swap_legion", true)
	b.sits_swapped = true
	var p := ButtonsPage.new(b)
	var chosen := [0]
	var ended := [0]
	p.chose.connect(func() -> void: chosen[0] += 1)
	p.closed.connect(func() -> void: ended[0] += 1)
	t.root.add_child(p)
	await t.process_frame
	t.eq([b.learning, p._at, p._notice(), p.hints()], [true, "swapped", [], [["back", "Back"]]], "it opens on the one in use")
	t.eq(p.keeps("menu") and p.keeps("quick") and not p.keeps("back"), true, "the four open nothing meanwhile")
	p.move(Vector2i.UP)
	t.eq([p._shown(), p._notice(), p.hints()[1], Prefs.read("controls/swap_legion")], ["built", ["Preview: as built", "Swapped is still in use"], ["accept", "Use this"], true], "the other one is only shown")
	t.eq(p._does().right, ["quick", "quick"], "on the cards too")
	p.move(Vector2i.RIGHT)
	t.eq([p._at, p._shown()], ["menus", "swapped"], "away from it the cards are true again")
	p.move(Vector2i.LEFT)
	p._input(key(KEY_F13))
	t.eq([p._lit, p._tip().begins_with("Menu opens Uchii's menu.")], ["menu", true], "a press is told as the cards show it")
	p.press("back")
	t.eq([ended[0], chosen[0], Prefs.read("controls/swap_legion")], [1, 0, true], "leaving changes nothing")
	p.move(Vector2i.DOWN)
	for one: Array in [["view", key(KEY_F14)], ["menu", key(KEY_F13)], ["left", pad(JOY_BUTTON_BACK)], ["right", pad(JOY_BUTTON_START)]]:
		p._input(one[1])
		t.eq([p._lit, p._tip().contains("is for shortcuts")], [one[0], one[0] == "menu"], "lights up: " + one[0])
	t.root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await t.process_frame
	t.eq(p._lit, "", "nothing stays down when another window comes")
	ExtraButtons.looks_like = "playstation"
	p._input(pad(JOY_BUTTON_START))
	t.eq(p._lit, "right", "a controller without a name counts as the handheld's")
	ExtraButtons.looks_like = ExtraButtons.UNKNOWN
	p._tapped("built")
	t.eq([p._at, chosen[0]], ["built", 0], "a tap looks first")
	p._tapped("built")
	t.eq([chosen[0], Prefs.read("controls/swap_legion"), p._is_preview()], [1, false, false], "the second one uses it")
	p.press("accept")
	t.eq(chosen[0], 1, "what is in use already is not chosen again")
	p._tapped("menus")
	p._tapped("games")
	t.eq([Prefs.read("controls/own_menus"), Prefs.read("controls/own_in_games"), chosen[0]], [false, false, 3], "a row changes at once")
	t.eq([p._does().left, p._does().right], [["steam", "steam"], ["steam_quick", "steam_quick"]], "and the cards follow")
	p._tapped("reset")
	t.eq([ControlsReset.is_needed(CHOICES), chosen[0]], [false, 4], "all three go back")
	p._tapped("reset")
	t.eq(chosen[0], 4, "once is enough")
	b._note({"ok": false, "swapped": false})
	t.eq([p._notice()[0], p.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "In use")], [ButtonsPage.FAILED, false], "a refusal is said, and nothing is in use")
	OS.unset_environment("GAMESCOPE_WAYLAND_DISPLAY")
	t.eq([p._rows(), p._does().right], [["menus", "reset"], ["quick", "steam_quick"]], "on the desktop games have Steam's")
	OS.set_environment("GAMESCOPE_WAYLAND_DISPLAY", "x")
	for name_: String in shapes():
		for wide: int in [1280, 1422]:
			p._device = Handheld.of([name_], "")
			t.root.size = Vector2i(wide, 800)
			for n in 8:
				for i in 3:
					Prefs.write(CHOICES[i], bool(n >> i & 1))
				for id: String in ["left", "right", "view", "menu"]:
					p._light(id)
					await t.process_frame
					t.eq(outside(p), [], "%s at %d, %s: every word fits" % [name_, wide, id])
	ControlsReset.run(CHOICES)
	OS.unset_environment("GAMESCOPE_WAYLAND_DISPLAY")
	OS.unset_environment("SteamGamepadUI")
	t.root.remove_child(p)
	t.eq(b.learning, false, "the buttons are Steam's and the game's again however it closes")
	p.free()
	b.free()
	t.root.size = Vector2i(1280, 800)


## Labels that are larger than the card or the space they are in.
func outside(p: Control) -> Array:
	var out := []
	for one: Node in p.get_children():
		if not one is Control:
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
