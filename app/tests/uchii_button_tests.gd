extends RefCounted
## The one button for the quick settings: what follows from each choice, and
## what older versions had.

const PADS := {"8BitDo": "2dc8:6012"}

var t: SceneTree


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	table()
	choosing()
	before()
	before_in_the_file()


func choices() -> Array:
	return UchiiButton.FOUR + ["LeftPaddle1", "RightPaddle3", UchiiButton.SIDE, UchiiButton.OFF, PanelHold.BOTH]


# ---- what follows


func table() -> void:
	for choice: String in choices():
		var does := UchiiButton.does(choice, true)
		var games := does.values().map(func(what: Array) -> String: return what[1])
		var about := "with %s: " % choice
		t.eq([games.count("view"), games.count("start")], [1, 1], about + "the game has one View and one Menu")
		var quick := does.keys().filter(func(id: String) -> bool: return does[id][1] == "quick").map(func(id: String) -> String: return UchiiButton.capability(id, choice))
		var want := [] if choice in [UchiiButton.OFF, PanelHold.BOTH] else [choice if UchiiButton.is_back(choice) else UchiiButton.CAPABILITY[choice]]
		t.eq(quick, want, about + "quick settings open with just that one")
		if not want.is_empty():
			t.eq(does["back" if UchiiButton.is_back(choice) else choice], ["quick", "quick"], about + "in Uchii too")
		var here := does.values().map(func(what: Array) -> String: return what[0])
		t.eq([here.has("quick"), here.has("menu"), games.has("steam")], [true, true, true], about + "no menu is out of reach")
		t.eq(does.values().all(func(what: Array) -> bool: return what.all(func(w: String) -> bool: return ExtraButtons.WORDS.has(w))), true, about + "all in words")
		t.eq(does.keys().filter(func(id: String) -> bool: return UchiiButton.is_traded(choice) and (does[id][1] == {"view": "view", "menu": "start"}.get(id))), [], about + "a button that was taken is not the game's as well")
		var away := UchiiButton.does(choice, false).values().map(func(what: Array) -> String: return what[1])
		t.eq([away.count("view"), away.count("start"), away.count("steam"), away.count("steam_quick"), away.has("quick")], [1, 1, 1, 1, false], about + "in other games all four are somewhere")
	t.eq(UchiiButton.DOES.right, {"left": ["menu", "steam"], "menu": ["menu", "start"], "view": ["quick", "view"], "right": ["quick", "quick"]}, "the table is not changed by asking")
	t.eq([UchiiButton.is_mapped(UchiiButton.OFF), UchiiButton.is_mapped(PanelHold.BOTH), UchiiButton.is_mapped("LeftPaddle1")], [false, false, true], "without a button all stay Steam's")
	var said := JSON.stringify(["Gamepad:Button:LeftPaddle1", "Gamepad:Button:RightPaddle3", "Gamepad:Button:RightStickTouch", "Gamepad:Button:Guide"])
	t.eq([UchiiButton.backs_in(said, "Lenovo Legion Go"), UchiiButton.backs_in(said, "Steam Deck")], [["LeftPaddle1", "RightPaddle3", "RightStickTouch"], ["LeftPaddle1", "RightPaddle3"]], "a thumb on the stick is no button, but M2 of a Legion Go is")


# ---- choosing


func choosing() -> void:
	t.eq([UchiiButton.on_handheld(), UchiiButton.others(), UchiiButton.of_pad("2dc8:6012")], ["right", "both", "both"], "at first")
	Prefs.write(UchiiButton.HANDHELD, "from a later version")
	Prefs.write(UchiiButton.OTHERS, "LeftPaddle1")
	t.eq([UchiiButton.on_handheld(), UchiiButton.others()], ["right", "both"], "what this version does not know is the usual one")
	Prefs.write(UchiiButton.HANDHELD, "LeftPaddle2")
	t.eq(UchiiButton.on_handheld(), "LeftPaddle2", "a back button")
	UchiiButton.backs = ["LeftPaddle1"]
	t.eq(UchiiButton.on_handheld(), "right", "but not one of another handheld")
	UchiiButton.backs = []
	UchiiButton.choose_for(PADS["8BitDo"], "8BitDo Ultimate 2", "key:306")
	Prefs.write(UchiiButton.OTHERS, "guide")
	t.eq([UchiiButton.of_pad(PADS["8BitDo"]), UchiiButton.of_pad("045e:028e"), UchiiButton.of_pad("")], ["key:306", "guide", "guide"], "one controller has its own")
	t.eq([UchiiButton.opens("key:306", false, PADS["8BitDo"]), UchiiButton.opens("guide", false, PADS["8BitDo"]), UchiiButton.opens("key:306", false, ""), UchiiButton.opens("guide", false, "")], [true, false, false, true], "and only that opens anything there")
	t.eq([UchiiButton.wants(false, PADS["8BitDo"], false), UchiiButton.wants(false, "", false), UchiiButton.wants(false, "", true), UchiiButton.wants(true, "", true)], [true, false, true, false], "while Uchii shows it listens only for a button nobody else hears")
	Prefs.write(UchiiButton.HANDHELD, PanelHold.BOTH)
	t.eq([UchiiButton.wants(true, "", true), UchiiButton.opens("both", true, ""), UchiiButton.opens("guide", true, "")], [true, true, false], "View and Menu on the handheld itself")
	for bad: Variant in [{"use": "key:x"}, {"use": 7}, {}, "both", null]:
		Prefs.write(UchiiButton.PADS, {"a": bad})
		t.eq(UchiiButton.of_pad("a"), "guide", "a broken choice is none: %s" % [bad])
	UchiiButton.choose_for("a", "", "")
	t.eq(Prefs.read(UchiiButton.PADS), {}, "back to what all others do")
	ControlsReset.run(UchiiButton.KEYS)


# ---- from older versions


func before() -> void:
	const H := UchiiButton.HANDHELD
	const O := UchiiButton.OTHERS
	for one: Array in [
		[{}, {}, "nothing chosen"],
		[{"swap_legion": true}, {H: "menu"}, "swapped"],
		[{"swap_legion": true, "own_in_games": false}, {H: "menu"}, "swapped, whatever games had"],
		[{"swap_legion": false, "own_in_games": true}, {}, "not swapped, ours in games"],
		[{"own_in_games": false}, {H: "off"}, "not swapped, Steam's in games"],
		[{"own_in_games": false, "open_own": "off"}, {H: "off"}, "the same, said outright"],
		[{"own_in_games": false, "open_own": "both"}, {H: "both"}, "View and Menu held on the handheld"],
		[{"open_own": "both"}, {}, "which the spare button went before"],
		[{"open_other": "both"}, {}, "other controllers: both"],
		[{"open_other": "guide"}, {O: "guide"}, "other controllers: guide"],
		[{"open_other": "off"}, {O: "off"}, "other controllers: off"],
		[{"open_other": "either"}, {}, "either of them is View and Menu now"],
		[{"fast_with": "right"}, {}, "the same button to hold"],
		[{"fast_with": "view"}, {"controls/save_button": "off", "controls/load_button": "off"}, "what was off with View stays off"],
		[{"fast_with": "menu", "save_button": "b"}, {"controls/load_button": "off"}, "and what was on stays on"],
		[{"swap_legion": "yes", "own_in_games": 0, "open_other": 3}, {}, "a broken file"],
		# Jordane's own.
		[{"swap_legion": true, "own_menus": true, "own_in_games": true, "open_other": "guide", "fast_how": "toggle"}, {H: "menu", O: "guide"}, "both at once"],
	]:
		t.eq(UchiiButton.carried(one[0]), one[1], "before: " + one[2])


func before_in_the_file() -> void:
	var was: Variant = SafeFile.read(Prefs.FILE)
	var start := func(text: String) -> void:
		SafeFile.write_text(Prefs.FILE, text)
		Prefs._file = null
	start.call("[controls]\n\nswap_legion=true\nown_menus=true\nown_in_games=true\nopen_other=\"guide\"\nfast_how=\"toggle\"\n")
	t.eq([UchiiButton.on_handheld(), UchiiButton.others(), Prefs.read("controls/fast_how")], ["menu", "guide", "toggle"], "his own settings work as before")
	Prefs.write(UchiiButton.OTHERS, "off")
	Prefs.remove(UchiiButton.HANDHELD)
	Prefs._file = null
	t.eq([UchiiButton.on_handheld(), UchiiButton.others()], ["right", "off"], "carried over once: after a reset the old ones do not come back")
	t.eq(SafeFile.read(Prefs.FILE).contains("swap_legion=true"), true, "and they stay in the file")
	start.call(was if was is String else "")
