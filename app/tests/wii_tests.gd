extends RefCounted
## The controller a Wii game gets: every button of each kind has its place, the
## player's changes last, and what they set up inside Dolphin is never lost.
## That Dolphin understands it was seen by running it, see NOTES.md.

const GAME := "rom:made-up.rvz"

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-wii"
var dir := base + "/emulators/dolphin"
var remote := dir + "/user/Config/WiimoteNew.ini"
var cube := dir + "/user/Config/GCPadNew.ini"


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	clear()
	tables()
	choosing()
	changing()
	odd_choices()
	what_dolphin_gets()
	from_before()
	theirs()
	theirs_for_one_game()
	their_pad()
	names_on_windows()
	another_controller()
	ports()
	reset()
	await page()
	await page_with_a_mouse()
	await pressing()
	clear()


func clear() -> void:
	ControlsReset.run(ControlsReset.WII)
	Prefs.write("emulators/settings", {})
	t.wipe(base)


func start(game := GAME, system := "wii", pad := "Made-up pad") -> Array:
	return Array(WiiSetup.write(dir, system, game, pad))


func here(path := remote, name := "Wiimote1") -> Dictionary:
	return WiiSetup.section_in(path, name)


# ---- the tables


func tables() -> void:
	# Every button and stick the real ones have, as Dolphin calls them.
	var all := {
		"nunchuk": ["Buttons/A", "Buttons/B", "Buttons/1", "Buttons/2", "Buttons/-", "Buttons/+", "Buttons/Home", "D-Pad/", "IR/", "Shake/X", "Shake/Y", "Shake/Z", "Nunchuk/Buttons/C", "Nunchuk/Buttons/Z", "Nunchuk/Stick/", "Nunchuk/Shake/X", "Nunchuk/Shake/Y", "Nunchuk/Shake/Z"],
		"sideways": ["Buttons/A", "Buttons/B", "Buttons/1", "Buttons/2", "Buttons/-", "Buttons/+", "Buttons/Home", "D-Pad/", "Shake/X", "Shake/Y", "Shake/Z", "Tilt/", "Tilt/Left", "Tilt/Right"],
		"classic": ["A", "B", "X", "Y", "ZL", "ZR", "-", "+", "Home"].map(func(b: String) -> String: return "Classic/Buttons/" + b) + ["Classic/Triggers/L", "Classic/Triggers/L-Analog", "Classic/Triggers/R", "Classic/Triggers/R-Analog", "Classic/Left Stick/", "Classic/Right Stick/", "Classic/D-Pad/"],
		"gamecube": ["A", "B", "X", "Y", "Z", "Start"].map(func(b: String) -> String: return "Buttons/" + b) + ["Triggers/L", "Triggers/L-Analog", "Triggers/R", "Triggers/R-Analog", "Main Stick/", "C-Stick/", "D-Pad/"],
	}
	t.eq(WiiControls.TABLES.keys(), all.keys(), "four kinds")
	for kind: String in all:
		var has := []
		var ids := []
		var used := []
		for e: Array in WiiControls.TABLES[kind]:
			has += e[2]
			ids.append(e[0])
			t.eq(e[3] == "" or (WiiControls.WAYS if WiiControls.is_ways(e) else WiiControls.PRESSED).has(e[3]), true, "%s, %s is on a button there is" % [kind, e[1]])
			if e[3] != "":
				used.append(e[3])
		has.sort()
		all[kind].sort()
		t.eq(has, all[kind], kind + ": every button of the real one, once")
		for one: String in ids + used:
			t.eq(ids.count(one) < 2 and used.count(one) < 2, true, "%s: %s is there once" % [kind, one])
		t.eq(WiiControls.NAMES.has(kind) and WiiControls.SHORT.has(kind) and WiiControls.REST.has(kind) and WiiPage.ABOUT.has(kind), true, kind + " has its words")
	var side := WiiControls.usual("sideways")
	t.eq([side["2"], side["1"], side.shake, side.dpad], ["bottom", "left", "rb", "dpad_ls"], "sideways: jump and run under one thumb, shaking under a finger, both ways to steer")


func choosing() -> void:
	t.eq([WiiControls.wanted(GAME), WiiControls.wanted("")], ["", ""], "at first nobody chose")
	WiiControls.choose("classic")
	t.eq([WiiControls.wanted(GAME), WiiControls.chosen(GAME)], ["classic", ""], "one for all games")
	WiiControls.choose("sideways", GAME)
	t.eq([WiiControls.wanted(GAME), WiiControls.wanted("rom:other")], ["sideways", "classic"], "one game has its own")
	WiiControls.choose("", GAME)
	t.eq([WiiControls.wanted(GAME), Prefs.read(WiiControls.FOR_GAME)], ["classic", {}], "the same as all again")
	Prefs.write(WiiControls.KIND, "power glove")
	Prefs.write(WiiControls.FOR_GAME, {GAME: 3})
	t.eq(WiiControls.wanted(GAME), "", "one this version does not know is none")
	clear()


func changing() -> void:
	t.eq(WiiControls.give("sideways", "a", "lb"), "", "a free button")
	t.eq([WiiControls.places("sideways").a, WiiControls.is_changed("sideways"), WiiControls.is_changed("classic")], ["lb", true, false], "only of this kind")
	t.eq(WiiControls.give("sideways", "2", "left"), "1", "a button that is taken")
	t.eq([WiiControls.places("sideways")["2"], WiiControls.places("sideways")["1"]], ["left", "bottom"], "they trade places")
	t.eq(WiiControls.give("sideways", "2", "left"), "", "the one it has already")
	t.eq(WiiControls.give("sideways", "dpad", "rs"), "tilt", "the same with a stick")
	t.eq([WiiControls.places("sideways").dpad, WiiControls.places("sideways").tilt], ["rs", "dpad_ls"], "sticks trade too")
	WiiControls.give("nunchuk", "shake_nunchuk", "right")
	t.eq(WiiControls.places("nunchuk").shake, "", "what was on no button gives nothing back")
	WiiControls.reset("sideways")
	t.eq([WiiControls.is_changed("sideways"), WiiControls.is_changed("nunchuk")], [false, true], "back to the usual ones, of one kind")
	clear()


## A file from another version, or changed by hand.
func odd_choices() -> void:
	Prefs.write(WiiControls.BUTTONS, {"classic": {"a": "bottom", "b": "bottom", "x": 4, "ls": "top", "gone": "lb"}, "gamecube": "x"})
	var p := WiiControls.places("classic")
	t.eq([p.a, p.b, p.x, p.ls], ["bottom", "", "", ""], "no button does two things, and no nonsense")
	t.eq([p.y, p.dpad], ["left", "dpad"], "one it does not name is where it usually is")
	t.eq(WiiControls.places("gamecube"), WiiControls.usual("gamecube"), "all nonsense is no choice")
	clear()


# ---- Dolphin's files


func what_dolphin_gets() -> void:
	WiiControls.choose("sideways")
	WiiControls.give("sideways", "a", "lb")
	start()
	var s := here()
	t.eq([s["Options/Sideways Wiimote"], s.Extension, s["Buttons/2"], s["Buttons/A"], s.Device], ["True", "None", "`Button S`", "`Shoulder L`", "SDL/0/Made-up pad"], "sideways, with the player's change")
	t.eq([s["D-Pad/Up"], s["Tilt/Left"]], ["`Pad N` | `Left Y+`", "`Trigger L` | `Right X-`"], "two ways to steer and to tilt")
	WiiControls.choose("classic")
	start()
	s = here()
	t.eq([s.Extension, s.has("Options/Sideways Wiimote"), s.has("Buttons/A"), s["Classic/Buttons/A"]], ["Classic", false, false, "`Button E`"], "nothing of the kind before stays")
	start(GAME, "wii", "")
	t.eq(here().Device, "SDL/0/Made-up pad", "without a controller the last one stays")
	EmulatorFiles.ini(remote, {}, {"Wiimote2": {"Source": 1, "Buttons/A": "`Key`"}})
	WiiControls.choose("nunchuk")
	start()
	t.eq([here().Extension, here(remote, "Wiimote2")["Buttons/A"]], ["Nunchuk", "`Key`"], "a second player's Remote stays")
	WiiControls.give("gamecube", "a", "right")
	start(GAME, "gc")
	t.eq([here(cube, "GCPad1")["Buttons/A"], here(cube, "GCPad1")["Buttons/X"]], ["`Button E`", "`Button S`"], "GameCube games get the changed pad too")
	clear()


## Files of Uchii 0.4.0, which kept no notes.
func from_before() -> void:
	t.eq([WiiControls.section("nunchuk"), WiiControls.section("gamecube")], [WiiSetup.FIRST_REMOTE, WiiSetup.FIRST_PAD], "the usual buttons are those of before")
	EmulatorFiles.ini(remote, {"Wiimote1": WiiSetup.FIRST_REMOTE}, {"Wiimote1": {"Device": "SDL/0/Old pad"}})
	var before := FileAccess.get_file_as_string(remote)
	t.eq([start(GAME, "wii", "Old pad"), WiiSetup.now(dir, GAME)], [[], "nunchuk"], "nothing chosen: started as before")
	t.eq(here().size(), WiiSetup.FIRST_REMOTE.size() + 1, "the same buttons")
	t.eq(before.contains("Old pad") and here().Device == "SDL/0/Old pad", true, "and the same controller")
	WiiControls.choose("classic")
	start()
	t.eq([WiiSetup.has_own(dir), WiiSetup.kept_as(dir)], [false, ""], "Uchii's own buttons are nobody's to keep")
	clear()


func theirs() -> void:
	EmulatorFiles.ini(remote, {"Wiimote1": WiiSetup.FIRST_REMOTE}, {"Wiimote1": {"Buttons/A": "`Button E`", "Device": "SDL/0/Old pad"}})
	start()
	t.eq([here()["Buttons/A"], here().Device, WiiSetup.now(dir, GAME)], ["`Button E`", "SDL/0/Made-up pad", "own"], "changed in Dolphin and nothing chosen here: it stays")
	WiiControls.choose("classic")
	start()
	var kept := dir + "/user/Config/Profiles/Wiimote/Before Uchii 1.ini"
	t.eq([here().Extension, here(kept, "Profile")["Buttons/A"], WiiSetup.kept_as(dir)], ["Classic", "`Button E`", "Before Uchii 1"], "a choice counts, and theirs is kept where Dolphin finds it")
	start()
	t.eq(DirAccess.get_files_at(kept.get_base_dir()).size(), 1, "kept once")
	WiiControls.choose("own")
	start()
	t.eq([here()["Buttons/A"], here().Extension, here().Source], ["`Button E`", "Nunchuk", "1"], "and comes back when they choose it")
	EmulatorFiles.ini(remote, {}, {"Wiimote1": {"Buttons/B": "`Button N`"}})
	start()
	t.eq(here()["Buttons/B"], "`Button N`", "what they change after that stays too")
	WiiControls.choose("sideways")
	start()
	t.eq(WiiSetup.kept_as(dir), "Before Uchii 2", "and is kept beside the first")
	clear()


## One game gets a kind of its own; the others go on with what is in Dolphin.
func theirs_for_one_game() -> void:
	EmulatorFiles.ini(remote, {"Wiimote1": WiiSetup.FIRST_REMOTE}, {"Wiimote1": {"Buttons/A": "`Button E`"}})
	WiiControls.choose("sideways", GAME)
	start()
	t.eq(here().Extension, "None", "this game")
	EmulatorFiles.ini(remote, {}, {"Wiimote1": {"Buttons/B": "`Shoulder L`"}})
	start("rom:other")
	t.eq([here().Extension, here()["Buttons/A"], here()["Buttons/B"]], ["Nunchuk", "`Button E`", "`Trigger R`"], "the others as they were, not as this one was changed")
	t.eq(here(dir + "/user/Config/Profiles/Wiimote/Before Uchii 2.ini", "Profile")["Buttons/B"], "`Shoulder L`", "that change is kept as well")
	clear()
	WiiControls.choose("sideways", GAME)
	start()
	EmulatorFiles.ini(remote, {}, {"Wiimote1": {"Buttons/B": "`Shoulder L`"}})
	start("rom:other")
	t.eq([here().Extension, WiiSetup.has_own(dir)], ["Nunchuk", true], "without one of their own before, the others get Uchii's")
	WiiControls.choose("own", GAME)
	start()
	t.eq([here().Extension, here()["Buttons/B"]], ["None", "`Shoulder L`"], "and it is there to choose")
	clear()


func their_pad() -> void:
	EmulatorFiles.ini(cube, {"GCPad1": WiiSetup.FIRST_PAD}, {"GCPad1": {"Buttons/A": "`Button N`"}})
	WiiControls.choose("sideways")
	start()
	t.eq(here(cube, "GCPad1")["Buttons/A"], "`Button N`", "a GameCube pad changed in Dolphin stays")
	WiiControls.give("gamecube", "a", "lb")
	start()
	t.eq([here(cube, "GCPad1")["Buttons/A"], here(dir + "/user/Config/Profiles/GCPad/Before Uchii 1.ini", "Profile")["Buttons/A"]], ["`Shoulder L`", "`Button N`"], "until it is changed in Uchii, and then it is kept")
	clear()


const XBOX := "XInput Controller"


## What Uchii 0.4.0 left behind on Windows, and what the version after it made
## of that, are both Uchii's own.
func names_on_windows() -> void:
	t.eq(["`Button A` | `Pad N`", "`Motor L` | `Motor R`", "`Trigger L`", "`Button S`"].map(WiiSetup._common), ["`Button S` | `Pad N`", "Motor", "`Trigger L`", "`Button S`"], "back to the names the others have")
	var win := WindowsEmulators.is_here()
	for kind: String in WiiControls.TABLES:
		var pad := kind == "gamecube"
		var file := cube if pad else remote
		var name := "GCPad1" if pad else "Wiimote1"
		WiiControls.choose(kind)
		WiiControls.give(kind, "a", "top")
		start(GAME, "wii", XBOX)
		var s := here(file, name)
		var key: String = WiiControls.entry(kind, "a")[2][0]
		t.eq([s.Device, s[key], s["Rumble/Motor"]], ["XInput/0/Gamepad", "`Button Y`", "`Motor L` | `Motor R`"] if win else ["SDL/0/" + XBOX, "`Button N`", "Motor"], kind + ": an Xbox controller, with a button that was changed")
		t.eq([s.values().any(func(v: String) -> bool: return v.contains("Button S") or v.contains("Button W")), WiiSetup.has_own(dir)], [not win, false], kind + ": no name of the other kind is left, and it is nobody's own")
		start(GAME, "wii", "Made-up pad")
		s = here(file, name)
		t.eq([s.Device, s[key], s["Rumble/Motor"]], ["SDL/0/Made-up pad", "`Button N`", "Motor"], kind + ": and then another controller")
		start(GAME, "wii", XBOX)
		start(GAME, "wii", "")
		t.eq(here(file, name)[key], "`Button Y`" if win else "`Button N`", kind + ": without one the names stay those of the last")
		t.eq([WiiSetup.has_own(dir), WiiSetup.is_pad_own(dir), DirAccess.dir_exists_absolute(dir + "/user/Config/Profiles")], [false, false, false], kind + ": nothing was taken for the player's")
		clear()
	var fixed := func(first: Dictionary) -> Dictionary:
		var out := {}
		for key: String in first:
			var v: String = first[key]
			for one: Array in [["Button S", "Button A"], ["Button E", "Button B"], ["Button W", "Button X"], ["Button N", "Button Y"]]:
				v = v.replace(one[0], one[1])
			out[key] = "`Motor L` | `Motor R`" if v == "Motor" else v
		return out
	for repaired: bool in [false, true]:
		var device := {"Device": "XInput/0/Gamepad" if repaired else "SDL/0/" + XBOX}
		for one: Array in [[remote, "Wiimote1", WiiSetup.FIRST_REMOTE], [cube, "GCPad1", WiiSetup.FIRST_PAD]]:
			EmulatorFiles.ini(one[0], {one[1]: fixed.call(one[2]) if repaired else one[2]}, {one[1]: device})
			# Dolphin ends lines as Windows does, and 0.4.0 then wrote a section twice.
			EmulatorFiles.write(one[0], FileAccess.get_file_as_string(one[0]).replace("\n", "\r\n") + "[%s]\nDevice = %s\n" % [one[1], device.Device])
		var about := "a file put right by the version after 0.4.0" if repaired else "a file of 0.4.0"
		t.eq([WiiSetup.now(dir, GAME), WiiSetup.is_pad_own(dir)], ["nunchuk", false], about + " is Uchii's")
		start(GAME, "wii", XBOX)
		t.eq([here()["Buttons/A"], here(cube, "GCPad1")["Buttons/B"], here().Device], ["`Button A`", "`Button X`", "XInput/0/Gamepad"] if win else ["`Button S`", "`Button W`", "SDL/0/" + XBOX], about + " is right after a start")
		t.eq([FileAccess.get_file_as_string(remote).count("[Wiimote1]"), FileAccess.get_file_as_string(cube).count("[GCPad1]")], [1, 1], about + " has its section once")
		clear()


## What the player set up in Dolphin goes along to the controller of now.
func another_controller() -> void:
	var win := WindowsEmulators.is_here()
	EmulatorFiles.ini(remote, {"Wiimote1": WiiSetup.FIRST_REMOTE}, {"Wiimote1": {"Buttons/A": "`Button E`", "Device": "SDL/0/Made-up pad"}})
	for i in 2:
		start(GAME, "wii", XBOX)
		t.eq([here()["Buttons/A"], WiiSetup.now(dir, GAME)], ["`Button B`" if win else "`Button E`", "own"], "theirs, on an Xbox controller")
		start()
		t.eq([here()["Buttons/A"], here().Device, WiiSetup.now(dir, GAME)], ["`Button E`", "SDL/0/Made-up pad", "own"], "and on another one")
	WiiControls.choose("sideways")
	start(GAME, "wii", XBOX)
	WiiControls.choose("own")
	start(GAME, "wii", XBOX)
	t.eq([here()["Buttons/A"], here().Extension], ["`Button B`" if win else "`Button E`", "Nunchuk"], "also when it comes back")
	clear()


## A game must not hear one press from two controllers.
func ports() -> void:
	t.eq(start(), [], "nothing chosen: as before")
	WiiControls.choose("nunchuk")
	t.eq(start(), ["-C", "Dolphin.Core.SIDevice0=0"], "a Remote, and no pad in port 1")
	t.eq(start(GAME, "gc"), [], "a GameCube game has its pad")
	WiiControls.choose("gamecube", GAME)
	t.eq(start(), ["-C", "Wiimote.Wiimote1.Source=0"], "the pad, and no Remote")
	t.put(dir + "/user/Config/Dolphin.ini", "[Core]\nSIDevice0 = 0\n")
	t.eq(start(), ["-C", "Wiimote.Wiimote1.Source=0", "-C", "Dolphin.Core.SIDevice0=6"], "plugged in when it was not")
	t.put(dir + "/user/Config/Dolphin.ini", "[Core]\nSIDevice0 = 12\n")
	t.eq([start(), start("rom:other")], [["-C", "Wiimote.Wiimote1.Source=0"], []], "a real adapter stays in its port")
	clear()


func reset() -> void:
	WiiControls.choose("classic")
	WiiControls.choose("sideways", GAME)
	WiiControls.give("classic", "a", "lb")
	t.eq(ControlsReset.is_needed(ControlsReset.ALL), true, "there is something to put back")
	ControlsReset.run(ControlsReset.ALL)
	t.eq([WiiControls.wanted(GAME), WiiControls.is_taken("classic")], ["", false], "Reset controls covers it")


# ---- the page


func open(game := "") -> WiiPage:
	t.root.size = Vector2i(1280, 800)
	var p := WiiPage.new(game, "Made-up game", dir)
	t.root.add_child(p)
	await t.process_frame
	return p


func page() -> void:
	var p := await open()
	t.eq([p._at, p._kind, p.hints()], ["nunchuk", "nunchuk", [["back", "Back"]]], "on the kind that is used")
	p.move(Vector2i.DOWN)
	t.eq([p._kind, p.hints()[-1], WiiControls.chosen()], ["sideways", ["accept", "Use this"], ""], "going to another one only shows it")
	p.press("accept")
	t.eq([WiiControls.chosen(), WiiPage.value("", dir), p.hints().size()], ["sideways", "Remote sideways", 1], "A uses it")
	p.move(Vector2i.RIGHT)
	t.eq([p._at, p._is_right, p.hints()[-1]], ["2", true, ["accept", "Change"]], "right goes to its buttons")
	# Every button can be reached, and left leads out again.
	for kind: String in WiiControls.TABLES:
		WiiControls.give(kind, WiiControls.TABLES[kind][0][0], "l3")
		p._go(kind, false)
		p.move(Vector2i.RIGHT)
		var seen := {}
		for side in 2:
			for i in 12:
				seen[p._at] = true
				p.move(Vector2i.DOWN)
			t.eq(p._at, WiiPage.RESET, kind + ": the last row puts the buttons back")
			for i in 12:
				p.move(Vector2i.UP)
			p.move(Vector2i.RIGHT)
		t.eq(seen.keys().filter(func(id: String) -> bool: return id != WiiPage.RESET).size(), WiiControls.TABLES[kind].size(), kind + ": every button is reached")
		p.move(Vector2i.LEFT)
		p.move(Vector2i.LEFT)
		t.eq([p._at, p._is_right], [kind, false], kind + ": and left leads back to it")
	p.move(Vector2i.RIGHT)
	p._go(WiiPage.RESET, true)
	p.press("accept")
	t.eq([WiiControls.is_changed("gamecube"), p._at], [false, "a"], "put back")
	var closed := [false]
	p.closed.connect(func() -> void: closed[0] = true)
	p.press("back")
	t.eq([closed[0], p._is_right], [false, false], "B goes back to the kinds first")
	p.press("back")
	t.eq(closed[0], true, "and then out")
	p.free()
	p = await open(GAME)
	t.eq([p._at, p._kind, p._kinds()], ["same", "sideways", ["same", "nunchuk", "sideways", "classic", "gamecube"]], "one game is the same as all at first")
	t.eq(WiiPage.value(GAME, dir), "Same as all Wii games", "and its menu says so")
	p._go("classic", false)
	p.press("accept")
	t.eq([WiiControls.chosen(GAME), WiiControls.chosen(), WiiPage.value(GAME, dir)], ["classic", "sideways", "Classic Controller"], "its own")
	p._go("same", false)
	p.press("accept")
	t.eq(WiiControls.chosen(GAME), "", "and the same as all again")
	p.free()
	Prefs.write("emulators/settings", {"dolphin": "own"})
	p = await open()
	t.eq([p._kinds(), p.hints().size(), WiiPage.value()], [[], 1, "Set in Dolphin"], "with their own settings for Dolphin there is nothing to choose")
	p.move(Vector2i.DOWN)
	p.move(Vector2i.RIGHT)
	p.press("accept")
	t.eq(WiiControls.chosen(), "sideways", "and nothing changes")
	p.free()
	clear()
	t.put(remote, "[Wiimote1]\nSource = 1\nButtons/A = `Key`\n")
	p = await open()
	t.eq([p._at, p._kinds()[-1], WiiPage.value("", dir), p._ids()], ["own", "own", "As set in Dolphin", []], "what was set in Dolphin has a row of its own")
	p.free()
	clear()


func page_with_a_mouse() -> void:
	var p := await open()
	Mouse.in_use = false
	p._tapped("classic", false)
	t.eq([p._kind, WiiControls.chosen()], ["classic", ""], "a finger looks first")
	p._tapped("classic", false)
	t.eq(WiiControls.chosen(), "classic", "and the second tap uses it")
	var asked := []
	p.opened.connect(func(l: Layer) -> void: asked.append(l))
	p._tapped("a", true)
	t.eq([asked.size(), p._at], [1, "a"], "one tap on a button asks for another")
	asked[0].free()
	p.free()
	clear()


func _button(which: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = which
	e.pressed = true
	return e


func _axis(which: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = which
	e.axis_value = value
	return e


func pressing() -> void:
	var places := []
	for i: int in WiiPressLayer.BUTTONS:
		places.append(WiiPressLayer.pressed_by(_button(i)))
	for i: int in WiiPressLayer.TRIGGERS:
		places.append(WiiPressLayer.pressed_by(_axis(i, 1.0)))
	places.sort()
	var all := WiiControls.PRESSED.keys()
	all.sort()
	t.eq(places, all, "every place can be pressed")
	t.eq([WiiPressLayer.pressed_by(_axis(JOY_AXIS_TRIGGER_LEFT, 0.2)), WiiPressLayer.pressed_by(_axis(JOY_AXIS_RIGHT_Y, -0.9)), WiiPressLayer.pressed_by(_axis(JOY_AXIS_LEFT_X, 0.3))], ["", "rs", ""], "a stick that is pushed, not one at rest")
	var l := WiiPressLayer.new("sideways", "a")
	var closed := [0]
	l.closed.connect(func() -> void: closed[0] += 1)
	t.root.add_child(l)
	l._input(_axis(JOY_AXIS_LEFT_X, 1.0))
	t.eq([closed[0], WiiControls.is_changed("sideways")], [0, false], "a stick is no button")
	var beside := InputEventKey.new()
	beside.physical_keycode = KEY_F13
	beside.pressed = true
	l._input(beside)
	t.eq([closed[0], l._words.text.begins_with("That one opens a menu")], [0, true], "one that a game never gets")
	l._input(_button(JOY_BUTTON_X))
	t.eq([WiiControls.places("sideways").a, WiiControls.places("sideways")["1"], l._words.text], ["left", "right", "Done. It works the next time you start a game.\n1 was there, and is on B now."], "chosen, and it says what moved")
	l._input(_button(JOY_BUTTON_Y))
	t.eq(WiiControls.places("sideways").a, "left", "one press, one choice")
	l.free()
	for pair: Array in [["a", JOY_BUTTON_DPAD_UP], ["tilt", JOY_BUTTON_A]]:
		l = WiiPressLayer.new("sideways", pair[0])
		closed[0] = 0
		l.closed.connect(func() -> void: closed[0] += 1)
		t.root.add_child(l)
		var before := WiiControls.places("sideways")
		t.root.push_input(_button(pair[1]))
		t.eq([closed[0], WiiControls.places("sideways") == before], [1, true], "a way out without a keyboard: " + pair[0])
		t.eq(t.root.is_input_handled(), true, "and nothing below hears that press")
		l.free()
	l = WiiPressLayer.new("sideways", "tilt")
	t.root.add_child(l)
	l._input(_button(JOY_BUTTON_DPAD_LEFT))
	t.eq([WiiControls.places("sideways").tilt, WiiControls.places("sideways").dpad], ["dpad_ls", "rs"], "where the D-pad and the stick are one, they stay one")
	l.free()
	await t.process_frame
	clear()
	# In games the swapped buttons are where the player finds them.
	ExtraButtons.device = Handheld.ALL["Lenovo Legion Go"]
	Prefs.write(UchiiButton.HANDHELD, "menu")
	t.eq([WiiPage.word("view"), WiiPage.word("menu"), WiiPage.word("bottom")], [Handheld.short(ExtraButtons.device, "left"), Handheld.short(ExtraButtons.device, "right"), "A"], "named as the buttons that do it")
	Prefs.remove(UchiiButton.HANDHELD)
	t.eq(WiiPage.word("view"), "View", "and not when they are not swapped")
	ExtraButtons.device = {}
