extends RefCounted
## The one button for the quick settings: what follows from each choice, and
## what older versions had.

const PADS := {"8BitDo": "2dc8:6012"}

var t: SceneTree


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	if OS.get_name() == "Linux":
		kept_safe()
	table()
	choosing()
	before()
	before_in_the_file()
	switched()
	switched_maps()
	untouched()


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
		[{"swap_legion": false, "own_in_games": true}, {H: "right"}, "not swapped, ours in games, and said so"],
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


# ---- where the button called Quick Settings is the left one


const EX := "MSI Claw 8 EX AI+ CG3EM"
const GO := "Lenovo Legion Go"
## What the player chose, or "" for nothing.
const CHOSEN := ["", "right", "left", "LeftPaddle1", "off", "both", "view", "menu"]
## For each of those the left and the right one, `[in Uchii, in games]`.
const ON_EX := {
	"": [["quick", "quick"], ["menu", "steam"]], "right": [["menu", "steam"], ["quick", "quick"]], "left": [["quick", "quick"], ["menu", "steam"]],
	"LeftPaddle1": [["quick", "steam_quick"], ["menu", "steam"]], "off": [["steam_quick", "steam_quick"], ["steam", "steam"]], "both": [["steam_quick", "steam_quick"], ["steam", "steam"]],
	"view": [["quick", "view"], ["menu", "start"]], "menu": [["quick", "view"], ["menu", "start"]],
}
const ON_GO := {
	"": [["menu", "steam"], ["quick", "quick"]], "right": [["menu", "steam"], ["quick", "quick"]], "left": [["quick", "quick"], ["menu", "steam"]],
	"LeftPaddle1": [["menu", "steam"], ["quick", "steam_quick"]], "off": [["steam", "steam"], ["steam_quick", "steam_quick"]], "both": [["steam", "steam"], ["steam_quick", "steam_quick"]],
	"view": [["quick", "view"], ["menu", "start"]], "menu": [["quick", "view"], ["menu", "start"]],
}


func on(name: String) -> Dictionary:
	var device := Handheld.of([name], "", "")
	UchiiButton.switched = device.get("switched", false)
	return device


func choose(what: String) -> void:
	if what == "":
		ControlsReset.run([UchiiButton.HANDHELD])
	else:
		Prefs.write(UchiiButton.HANDHELD, what)


func switched() -> void:
	for name: String in Handheld.ALL:
		on(name)
		choose("")
		t.eq([UchiiButton.on_handheld(), UchiiButton.switched], ["left", true] if name == EX else ["right", false], "only on that one is it the left one: " + name)
	for name: String in [EX, GO]:
		var device := on(name)
		var want: Dictionary = ON_EX if name == EX else ON_GO
		for what: String in CHOSEN:
			choose(what)
			var does := UchiiButton.does(UchiiButton.on_handheld(), true)
			t.eq([does.left, does.right], want[what], "%s with \"%s\"" % [name, what])
			var games := does.values().map(func(one: Array) -> String: return one[1])
			t.eq([games.count("view"), games.count("start")], [1, 1], "and the game has one View and one Menu")
			# Without our map each does what it is for InputPlumber.
			var away := UchiiButton.does(UchiiButton.on_handheld(), false)
			t.eq([away.left[1], away.right[1]], ["view", "start"] if what in ["view", "menu"] else ["steam", "steam_quick"], "%s with \"%s\", in other games" % [name, what])
		choose("")
		t.eq([UchiiButton.on_handheld(), ControlsReset.is_needed(UchiiButton.KEYS)], ["left" if name == EX else "right", false], "after a reset it is the usual one again: " + name)
		choose("right")
		t.eq(ControlsReset.is_needed(UchiiButton.KEYS), name == EX, "only another one than that can be reset: " + name)
		choose("")
		var b := ButtonMap.new()
		b._devices.append("x")
		b._names = {"x": name}
		var listens := ButtonPicker.can_listen
		t.eq(listens, OS.get_name() == "Linux", "only Linux hears any button")
		ButtonPicker.can_listen = false
		var without := ButtonPicker.new(b, Callable())
		t.eq(without._ids().has(ButtonPicker.ANOTHER), false, "so elsewhere none is offered that cannot work: " + name)
		without.free()
		ButtonPicker.can_listen = true
		var p := ButtonPicker.new(b, Callable())
		var first := "left" if name == EX else "right"
		t.eq([p._ids()[0], p._ids()[3], p._at], [first, "right" if name == EX else "left", 0], "the usual one comes first: " + name)
		t.eq([p._tile("left")[1], p._tile("right")[1]], ["As its name says", "The other way round"] if name == EX else ["As built", "As built"], "true of both: " + name)
		p.free()
		ButtonPicker.can_listen = listens
		b.free()
		t.eq(ButtonWords.explain(UchiiButton.on_handheld(), device)[0], "The Quick Settings Button opens quick settings." if name == EX else "Legion R opens quick settings.", "said so")
		t.eq(ExtraButtons.sentence(ExtraButtons.in_words("right", device), UchiiButton.does(UchiiButton.on_handheld(), true).right), "The MSI Button opens Uchii's menu. In games it opens Steam's menu." if name == EX else "Legion R opens quick settings, in games too.", "and of a press")
		t.eq(UchiiButton.does(UchiiButton.OFF, true).menu, ["menu", "start"], "View and Menu are not touched")
	on(GO)
	choose("")


## What InputPlumber gets, for the same.
func switched_maps() -> void:
	var was := "name: Default\nmapping:\n"
	for b: String in UchiiButton.CAPABILITY.values() + ["LeftPaddle1"]:
		was += "- name: %s\n  source_event:\n    gamepad:\n      button: %s\n  target_events:\n  - gamepad:\n      button: %s\n" % [b, b, b]
	const SAYS := {"ui_r3": "quick", "ui_r3 KeyPause": "quick", "KeyF13": "quick", "KeyF14": "menu", "Guide": "steam", "QuickAccess": "steam_quick", "Select": "view", "Start": "start"}
	for name: String in [EX, GO]:
		on(name)
		var want: Dictionary = ON_EX if name == EX else ON_GO
		for what: String in CHOSEN:
			choose(what)
			var choice := UchiiButton.on_handheld()
			var got := func(mode: String) -> Array:
				var map := ButtonMap.remapped(was, mode, choice)
				return ["Guide", "QuickAccess"].map(func(b: String) -> String:
					var sent: String = t.sent(map, b)
					return SAYS.get(b if sent == "itself" else sent, sent))
			var about := "%s with \"%s\", the map " % [name, what]
			# Uchii itself reads View and Menu as these.
			t.eq(got.call("front").map(func(one: String) -> String: return {"view": "quick", "start": "menu"}.get(one, one)), want[what].map(func(one: Array) -> String: return one[0]), about + "in Uchii")
			for mode: String in ["game", "combo"]:
				t.eq(got.call(mode), want[what].map(func(one: Array) -> String: return one[1]), about + "in games, " + mode)
			t.eq(got.call("away"), ["view", "start"] if what in ["view", "menu"] else ["steam", "steam_quick"], about + "in other games")
			var combo := ButtonMap.remapped(was, "combo", choice)
			t.eq(combo.contains(SpeedUp.KEY), UchiiButton.is_mapped(choice), about + "has the key for emulators only with a Uchii button")
			if what in ["off", "both"]:
				t.eq([combo == was, t.sent(combo, "Start"), t.sent(combo, "Select")], [name != EX, "Start", "Select"], about + "changes nothing else")
				if name == EX:
					t.eq(ButtonMap.sits_of(combo), what, about + "says for which choice it is")
	on(GO)
	choose("")


## The handheld is known only once InputPlumber said so.
func untouched() -> void:
	choose("")
	UchiiButton.switched = false
	var before_: Variant = SafeFile.read(Prefs.FILE)
	t.eq(UchiiButton.on_handheld(), "right", "until then it is the one of most")
	on(EX)
	t.eq([UchiiButton.on_handheld(), SafeFile.read(Prefs.FILE) == before_], ["left", true], "then the usual one follows, and nothing is written")
	t.eq(UchiiButton.valid("nonsense"), "left", "what it does not know is the usual one too")
	on(GO)


## The player's map comes back even when Uchii is killed, or ours is not loaded.
func kept_safe() -> void:
	var out := []
	var script := ButtonMap.watcher(1, {"x": "/tmp/it's $HOME.yaml"})
	t.eq(OS.execute("sh", ["-n", "-c", ButtonMap.for_shell(script)], out, true), 0, "a folder with an apostrophe does not break it")
	t.eq(script.contains("$(cat '/tmp/it'\\''s $HOME.yaml')"), true, "and is read as it is")
	var path := OS.get_environment("PATH")
	var bin := ProjectSettings.globalize_path("user://no_watcher")
	DirAccess.make_dir_recursive_absolute(bin)
	for made: Array in [["systemd-run", "exit 1"], ["busctl", "case \"$*\" in *GetProfileYaml*) cat '%s/has';; *Load*) echo load >> '%s/log';; esac" % [bin, bin]]]:
		FileAccess.open(bin + "/" + made[0], FileAccess.WRITE).store_string("#!/bin/sh\n" + made[1] + "\n")
		OS.execute("chmod", ["+x", bin + "/" + made[0]])
	FileAccess.open(bin + "/has", FileAccess.WRITE).store_string(JSON.stringify({"data": [FileAccess.get_file_as_string("res://tests/legion_go_map.yaml")]}))
	OS.set_environment("PATH", bin + ":" + path)
	Prefs.write(UchiiButton.HANDHELD, "menu")
	var b := ButtonMap.new()
	b._devices.append("x")
	t.eq([b._work("front").ok, FileAccess.file_exists(bin + "/log")], [false, false], "without somebody to put it back ours is not loaded")
	FileAccess.open(bin + "/systemd-run", FileAccess.WRITE).store_string("#!/bin/sh\nexit 0\n")
	t.eq([b._work("front").ok, FileAccess.file_exists(bin + "/log")], [true, true], "and with one it is")
	b.free()
	OS.set_environment("PATH", path)
	Prefs.remove(UchiiButton.HANDHELD)
