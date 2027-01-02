extends RefCounted
## Saving and loading a state with two buttons in a game: which buttons, when
## it counts, and what is kept.

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-states"
var did := []


func _init(runner: SceneTree) -> void:
	t = runner


## Notes what it is asked for instead of doing it.
class Player:
	extends RomPlayer
	var did: Array
	var busy := false
	var late := false
	var front := true

	func is_in_front() -> bool:
		return front

	func is_busy() -> bool:
		return busy

	func hears_later() -> bool:
		return late

	func by_button(what: String) -> void:
		did.append(what)


func run() -> void:
	t.wipe(base)
	_reset()
	at_first()
	from_before()
	on_and_off()
	page()
	only_what_it_can()
	settings_files()
	replaced()
	if not WindowsEmulators.is_here():
		not_for_romm()
	front()
	await listening()
	hold_ends()
	_reset()
	t.wipe(base)


func _reset() -> void:
	ControlsReset.run(ControlsReset.ALL)


func three(right := true) -> Array:
	var c := Shortcuts.chosen(right)
	return [c.with, c.fast.get("button", ""), c.save, c.load]


# ---- which buttons


func at_first() -> void:
	t.eq(three(), ["right", "rt", "x", "y"], "with the handheld's own button all three are on")
	t.eq(three(false), ["view", "rt", "", ""], "where the game sees the button too, states wait until they are wanted")
	_reset()


## Choices from before there were buttons for states stay as they are.
func from_before() -> void:
	for button: String in ["x", "y"]:
		Prefs.write("controls/fast_button", button)
		t.eq(three(), ["right", button, "", ""], "fast forward with %s stays, and states start as off" % button)
		Shortcuts.turn_on("save", true)
		Shortcuts.turn_on("load", true)
		var now := three()
		t.eq([now[1], "" in now, now[2] != now[3], button in now.slice(2)], [button, false, true, false], "turned on they get free buttons")
		_reset()
	Prefs.write("controls/fast_button", "a")
	t.eq(three(), ["right", "a", "x", "y"], "any other leaves them theirs")
	_reset()


func on_and_off() -> void:
	Prefs.write("controls/fast_how", "off")
	t.eq(three(), ["right", "", "x", "y"], "fast forward off leaves the others on")
	Shortcuts.turn_off("save")
	Shortcuts.next_fast(true)
	t.eq(three(), ["right", "rt", "", "y"], "and saving off leaves the others on")
	Shortcuts.turn_on("save", true)
	t.eq([three(), ControlsReset.is_needed(ControlsReset.SHORTCUTS)], [["right", "rt", "x", "y"], false], "on again as at first")
	# Its button is given away while it is off.
	Prefs.write("controls/fast_how", "off")
	Shortcuts.choose("save", "rt")
	Shortcuts.next_fast(true)
	t.eq(three(), ["right", "rb", "rt", "y"], "coming back it takes a free one")
	_reset()
	Shortcuts.turn_on("load", false)
	t.eq(three(false), ["view", "rt", "", "y"], "with View when the player wants it")
	_reset()
	# From a file that was changed by hand.
	Prefs.write("controls/save_button", "rt")
	Prefs.write("controls/load_button", "nonsense")
	t.eq(three(), ["right", "rt", "", ""], "never two for one button")
	Prefs.write("controls/save_button", "b")
	Prefs.write("controls/load_button", "b")
	t.eq(three(), ["right", "rt", "b", ""], "nor two for states")
	_reset()
	Prefs.write("controls/save_button", "y")
	t.eq(three(), ["right", "rt", "y", ""], "what the player chose goes before what is usual")
	_reset()


func page() -> void:
	var buttons := ButtonMap.new()
	var opened := []
	var tools := SettingsTools.new()
	tools.menu = func(title: String, rows: Callable, _pick: Callable, _bright: bool, note: Variant) -> void: opened.append([title, rows.call(), note.call() if note is Callable else note])
	tools.open = func(l: Layer) -> void: opened.append(l)
	var p := ShortcutSettings.new(tools, buttons)
	t.eq([p.row().value, p.rows().map(func(r: Array) -> Array: return [r[0], r[3]])], ["With View", [["fast", "View + RT"], ["save", "Off"], ["load", "Off"]]], "one page for all three")
	p.open()
	t.eq(opened[-1][2].ends_with("Save and load: RetroArch, Dolphin, melonDS and PCSX2."), true, "it says where states work")
	Prefs.write(UchiiButton.OTHERS, PanelHold.GUIDE)
	t.eq(p._about().begins_with("Here you hold View, whatever your Uchii button is."), true, "and that an emulator cannot know every button")
	t.eq(p.in_short(), "RT", "for the page of the Uchii button")
	Prefs.remove(UchiiButton.OTHERS)
	p.picked("save")
	t.eq(opened[-1][2].contains("reacts"), false, "nothing about the game while it is off")
	t.eq([opened[-1][0], opened[-1][1].size()], ["Save state", 1], "off, there are no buttons to set")
	p.state_picked("on", "save")
	t.eq([p.rows()[1][3], p.state_rows("save").size(), p.rows()[-1][0]], ["View + X", 2, "usual"], "turned on")
	t.eq(p._about_state("save").ends_with("The game reacts to View too, and in PCSX2 and melonDS also to X."), true, "and a word about what the game gets")
	t.eq(Shortcuts.also_hears("right", "y", {}), "In PCSX2 and melonDS the game reacts to Y too.", "less with the button a game never sees")
	t.eq(Shortcuts.LETS_THROUGH.all(func(id: String) -> bool: return InGame.ALL[id].has("save")), true, "only emulators where it can happen")
	p.state_picked("on", "save")
	t.eq(p.rows()[1][3], "Off", "and off")
	p.fast_picked("how")
	p.fast_picked("how")
	t.eq([p.row().value, p.rows()[0][3], p.fast_rows().size()], ["Off", "Off", 2], "all of them off")
	p.picked("usual")
	p.fast_picked("how")
	t.eq(three(false), ["view", "rt", "", ""], "the usual ones again")
	p.state_picked("buttons", "load")
	var l: ShortcutLayer = opened[-1]
	t.eq([l._what, buttons.learning], ["load", true], "each is set by pressing")
	l.chose.emit("b")
	t.eq(three(false), ["view", "rt", "", "b"], "and saved")
	for one: Variant in opened:
		if one is Layer:
			one.free()
	buttons.free()
	_reset()


func only_what_it_can() -> void:
	var c := Shortcuts.chosen(true)
	Prefs.write("emulators/settings", {"retroarch": "ours", "ppsspp": "ours", "cemu": "ours", "dolphin": "own"})
	var got := func(choice: String) -> Array:
		var h := Shortcuts.here(c, choice)
		return [h.with, h.fast.get("button", ""), h.save, h.load]
	t.eq([got.call("ra:snes9x"), got.call("ppsspp"), got.call("cemu"), got.call("dolphin")], [["right", "rt", "x", "y"], ["right", "rt", "", ""], ["", "", "", ""], ["", "", "", ""]], "each emulator only what it can, and nothing with the player's own settings")
	c.fast = {}
	t.eq([got.call("ra:snes9x"), got.call("ppsspp")], [["right", "", "x", "y"], ["", "", "", ""]], "without fast forward")
	Prefs.write("emulators/settings", {})


# ---- what the emulators are told


func settings_files() -> void:
	var off := SpeedUp.retroarch({}, "right")
	t.eq([off.input_enable_hotkey, off.input_hold_fast_forward_axis], ["pause", "nul"], "RetroArch keeps the buttons from the game without fast forward too")
	t.eq(SpeedUp.retroarch({}, "").input_enable_hotkey, "nul", "and leaves them alone when all are off")
	t.eq(["right", "view", "menu", ""].map(func(hold: String) -> String: return SpeedUp.retroarch({}, hold).input_hotkey_block_delay), ["0", "5", "5", "5"], "from the first picture on, unless the held button is the game's too")
	var tab := "TAB" if WindowsEmulators.is_here() else "Tab"
	var fast := {"how": "hold", "with": "right", "button": "rt"}
	t.eq(SpeedUp.dolphin(fast, "Pad", "right", ["x", "y"]).values(), [tab + " | @(Pause+`SDL/0/Pad:Trigger R`) | (@(Pause+`SDL/0/Pad:Button W`) & 0) | (@(Pause+`SDL/0/Pad:Button N`) & 0)"], "Dolphin keeps all of them from the game")
	t.eq(SpeedUp.dolphin({}, "Pad", "view", ["lb"]).values(), [tab + " | (@(`SDL/0/Pad:Back`+`SDL/0/Pad:Shoulder L`) & 0)"], "without fast forward too")
	t.eq(SpeedUp.dolphin({}, "Pad", "", []).values(), [tab], "and none when all are off")
	t.eq(Shortcuts.states({"with": "right", "fast": fast, "save": "", "load": "y"}), ["y"], "only those that are on")
	t.eq([InGame.keys("dolphin", "undo", 4), InGame.keys("melonds", "undo", 1)], [[96], [96]], "undo has one key, whatever the slot")
	t.eq(SpeedUp.dolphin_first()[SpeedUp.DOLPHIN_UNDO], "F12", "and Dolphin knows it")
	var s := EmulatorSetup.Start.new()
	s.game = Game.new()
	s.rom = "/roms/x"
	s.dir = base + "/dolphin"
	s.saves = base + "/saves"
	var file := s.dir + "/user/Config/Hotkeys.ini"
	t.put(file, "[Hotkeys]\nGeneral/Stop = Escape\n")
	EmulatorSetup.arguments("dolphin", s)
	t.eq(EmulatorFiles.read(file, "Hotkeys", SpeedUp.DOLPHIN_UNDO), "F12", "one set up before gets it too")
	EmulatorFiles.ini(file, {}, {"Hotkeys": {SpeedUp.DOLPHIN_UNDO: "F11"}})
	EmulatorSetup.arguments("dolphin", s)
	t.eq(EmulatorFiles.read(file, "Hotkeys", SpeedUp.DOLPHIN_UNDO), "F11", "but not over the player's own")
	const SPEED := SpeedUp.DOLPHIN_FAST
	s.pad = "Pad"
	s.hold = "right"
	s.states = ["x"]
	EmulatorSetup.arguments("dolphin", s)
	t.eq(str(EmulatorFiles.read(file, "Hotkeys", SPEED)).contains("Button W"), true, "saving stays out of the game without fast forward")
	s.hold = ""
	s.states = []
	EmulatorSetup.arguments("dolphin", s)
	t.eq(str(EmulatorFiles.read(file, "Hotkeys", SPEED)).contains("Pad"), false, "and is taken out when all are off")
	EmulatorFiles.ini(file, {}, {"Hotkeys": {SPEED: "F7"}})
	s.hold = "right"
	s.states = ["x"]
	EmulatorSetup.arguments("dolphin", s)
	t.eq(EmulatorFiles.read(file, "Hotkeys", SPEED), "F7", "a key of the player's own stays")


## The state that is replaced stays, one step back.
func replaced() -> void:
	var state := base + "/saves/snes/states/Made-up (World) v1.2.state"
	var kept := func(n: String) -> String: return FileAccess.get_file_as_string(StateBefore.file(state + n)) if FileAccess.file_exists(StateBefore.file(state + n)) else ""
	StateBefore.keep("")
	StateBefore.keep(state)
	t.eq(DirAccess.dir_exists_absolute(base + "/saves/snes/replaced"), false, "a first save replaces nothing")
	t.put(state, "one")
	StateBefore.keep(state)
	t.put(state, "two")
	t.eq([kept.call(""), StateBefore.file(state).contains("/states/")], ["one", false], "kept, and in no slot")
	t.put(base + "/saves/snes/replaced/Made-up (World).state", "another game")
	t.put(state + "3", "three")
	StateBefore.keep(state + "3")
	t.eq([kept.call(""), kept.call("3")], ["", "three"], "one for a game")
	t.eq([FileAccess.file_exists(base + "/saves/snes/replaced/Made-up (World).state"), DirAccess.get_files_at(base + "/saves/snes/replaced").size()], [true, 2], "others keep theirs")


## The copy of a replaced state is newer than all others for a moment, and must
## never go to the server as the player's place.
func not_for_romm() -> void:
	const WITH := "ra:snes9x"
	Prefs.write("emulators/settings", {"retroarch": "ours"})
	var g := Game.new()
	g.store = "rom"
	g.system = "snes"
	g.path = "/roms/snes/Made-up kept.sfc"
	var slot := InGame.state_file("retroarch", g, 3)
	t.put("user://saves/snes/saves/Made-up kept.srm", "level 1")
	t.put(slot, "one")
	StateBefore.keep(slot)
	t.put(slot, "two")
	RomResume.note(WITH, g, 3)
	t.touch(StateBefore.file(slot), int(Time.get_unix_time_from_system()) + 3600)
	t.eq([FileAccess.file_exists(StateBefore.file(slot)), SaveState.find(WITH, g)], [true, {"file": slot, "slot": 3}], "the slot goes to RomM, not what it replaced")
	var unit := SaveUnit.read(g.system, g.path, g.key(), WITH, true)
	t.eq([unit.state_file, unit.state], [slot, "two".md5_text()], "with what is in it now")
	DirAccess.remove_absolute(slot)
	t.eq(SaveState.find(WITH, g), {}, "and it does not step in when the slot is empty")
	t.wipe(ProjectSettings.globalize_path("user://saves/snes"))
	DirAccess.remove_absolute(RomResume.NOTES)
	# The others are asked what changed while the game ran.
	var ds := base + "/saves/nds"
	t.put(ds + "/saves/Game.sav", "x")
	t.put(ds + "/replaced/Game.ml1", "x")
	t.eq(GameSaves.changed(ds, 0), PackedStringArray([ds + "/saves/Game.sav"]), "a replaced state is no save of the game")
	Prefs.write("emulators/settings", {})


func front() -> void:
	t.eq(XWindows.said(GameCloser.PROPS, ""), "", "nor what gamescope shows")
	t.eq(XWindows.front(""), -1, "without an X server nobody can say who is in front")
	t.put(base + "/proc/30/stat", "30 (a b) c) S 20 30")
	t.put(base + "/proc/20/stat", "20 (bwrap) S 10 20")
	t.put(base + "/proc/10/stat", "10 (uchii) S 1 10")
	var part := func(pid: int, top: int) -> bool: return EmulatorRun.is_part_of(pid, top, base + "/proc")
	t.eq([part.call(30, 20), part.call(20, 20), part.call(10, 20), part.call(99, 20), part.call(0, 0)], [true, true, false, false, false], "a window of the emulator, and not of another program")


# ---- when it counts


func pad(index: JoyButton, down := true) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = index
	e.pressed = down
	return e


func listening() -> void:
	var buttons := ButtonMap.new()
	var player := Player.new()
	player.did = did
	player.keys = Shortcuts.chosen(true)
	var s := StateButtons.new(player, buttons)
	var press := func(b: JoyButton) -> Array:
		did.clear()
		s._input(pad(b))
		s._input(pad(b, false))
		return did.duplicate()
	var again := func() -> void: s._last = -StateButtons.AGAIN
	# Only as if: nothing here is a real controller.
	buttons._is_down = true
	buttons._down_at = 0
	t.eq(press.call(JOY_BUTTON_X), [], "nothing without a game of ours in front")
	s.listens = true
	t.eq(press.call(JOY_BUTTON_X), ["save"], "held, and the other pressed")
	t.eq([press.call(JOY_BUTTON_X), press.call(JOY_BUTTON_Y)], [[], []], "presses within a second count once")
	again.call()
	t.eq([press.call(JOY_BUTTON_Y), press.call(JOY_BUTTON_B)], [["load"], []], "the other one loads, and the rest do nothing")
	again.call()
	player.busy = true
	t.eq(press.call(JOY_BUTTON_Y), [], "not while the last one goes on")
	player.busy = false
	buttons._panel_open = true
	t.eq(press.call(JOY_BUTTON_Y), [], "not under the quick settings")
	buttons._panel_open = false
	buttons._is_down = false
	t.eq([press.call(JOY_BUTTON_X), press.call(JOY_BUTTON_Y)], [[], []], "alone they are the game's")
	# Both came since Uchii last looked.
	buttons._is_down = true
	buttons._down_at = Time.get_ticks_msec() + 5
	t.eq(press.call(JOY_BUTTON_Y), [], "loading needs to know which was first")
	t.eq(press.call(JOY_BUTTON_X), ["save"], "saving does not")
	# Let go right after the other one, before Uchii looked again.
	again.call()
	buttons._down_at = 0
	buttons._is_down = false
	buttons._up_at = s._looked + 1
	t.eq(press.call(JOY_BUTTON_Y), ["load"], "a button let go since the last look still counts")
	again.call()
	s._looked += 2
	t.eq([press.call(JOY_BUTTON_Y), press.call(JOY_BUTTON_X)], [[], []], "but not one from before that")
	buttons._is_down = true
	var sleeps := OS.low_processor_usage_mode_sleep_usec
	s._process(0.1)
	s._process(0.1)
	var held := OS.low_processor_usage_mode_sleep_usec
	buttons._is_down = false
	s._process(0.1)
	t.eq([held, OS.low_processor_usage_mode_sleep_usec], [StateButtons.HELD, sleeps], "it looks more often only while the button is held")
	buttons._is_down = true
	again.call()
	player.late = true
	t.eq([press.call(JOY_BUTTON_X), press.call(JOY_BUTTON_Y)], [[], []], "RetroArch hears us only later")
	s._process(0.1)
	t.eq(did, [], "so it waits as long as the button is held")
	buttons._is_down = false
	s._process(0.1)
	s._process(0.1)
	t.eq(did, ["save"], "and does the first of them, once")
	again.call()
	buttons._is_down = true
	press.call(JOY_BUTTON_X)
	s.listens = true
	buttons._is_down = false
	s._process(0.1)
	t.eq(did, ["save"], "a press that waits is not lost when Uchii learns just then that the game is in front")
	again.call()
	player.front = false
	buttons._is_down = true
	press.call(JOY_BUTTON_X)
	player.front = true
	buttons._is_down = false
	s._process(0.1)
	t.eq(did, [], "one from another game does not wait until the player is back in this one")
	again.call()
	buttons._is_down = true
	press.call(JOY_BUTTON_Y)
	s.listens = false
	buttons._is_down = false
	s._process(0.1)
	t.eq(did, [], "nothing is left over when the game is not in front any more")
	player.keys = {}
	s.listens = true
	t.eq(press.call(JOY_BUTTON_X), [], "nor before a game started")
	for one: Node in [s, player, buttons]:
		one.free()
	await t.process_frame


## The button beside the screen, as InputPlumber tells it.
func hold_ends() -> void:
	var b := ButtonMap.new()
	b._want = "combo"
	b.goes_with = ["rt", "x", "y"]
	b._down_at = 5
	b._input(pad(JOY_BUTTON_Y))
	t.eq(b._other_at > b._down_at, true, "after any of them the quick settings stay closed")
	b._other_at = 0
	b._input(pad(JOY_BUTTON_A))
	t.eq([b._other_at, b.down_at()], [0, -1], "and others do not matter")
	# The map of this computer is left alone.
	b._busy = true
	b.hears = true
	b.want("game")
	t.eq(Input.ignore_joypad_on_unfocused_application, false, "with View it listens behind the game")
	b.want("away")
	t.eq(Input.ignore_joypad_on_unfocused_application, true, "and nowhere else")
	b.hears = false
	b.want("game")
	t.eq(Input.ignore_joypad_on_unfocused_application, true, "nor in a game without shortcuts")
	b.free()
