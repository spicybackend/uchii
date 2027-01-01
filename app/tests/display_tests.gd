extends RefCounted
## The Display page: what each emulator offers, whose choice counts, what is
## written for a start, and the steps while a game runs.

const EMULATORS := ["retroarch", "pcsx2", "dolphin", "ppsspp", "melonds", "azahar", "cemu"]
const WITH := {"retroarch": "ra:genesis_plus_gx"}

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-display"


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	Prefs.write("emulators/settings", EMULATORS.reduce(func(d: Dictionary, id: String) -> Dictionary: return d.merged({id: "ours"}), {}))
	tables()
	whose_choice()
	steps()
	nothing_chosen()
	written()
	borders()
	keys()
	going_there()
	the_log()
	page()
	coming_back()
	restarting()
	await panel()
	effects()
	for key: String in ["emulators/settings", "display/for_game", "display/for_system", "display/opened"]:
		Prefs.remove(key)
	t.wipe(base)


func with(id: String) -> String:
	return WITH.get(id, id)


func a_game(system := "megadrive", name_ := "One") -> Game:
	var g := Game.new()
	g.store = "rom"
	g.system = system
	g.id = "%s-%s" % [system, name_]
	g.path = "/roms/%s/%s.bin" % [system, name_]
	return g


func a_start(id: String, display := {}, dir := "") -> EmulatorSetup.Start:
	var s := EmulatorSetup.Start.new()
	s.game = a_game({"pcsx2": "ps2", "dolphin": "gc", "ppsspp": "psp", "melonds": "nds", "azahar": "n3ds", "cemu": "wiiu"}.get(id, "megadrive"))
	s.rom = "/roms/One.bin"
	s.core = "/cores/x.so"
	s.dir = "%s/%s%s" % [base, id, dir]
	s.saves = base + "/saves" + dir
	s.pad = "Pad"
	s.pad_guid = "0300"
	s.choice = with(id)
	s.display = display
	return s


func tables() -> void:
	for id: String in EMULATORS:
		for choice: String in [with(id)] + (DisplayOptions.CORES.keys().map(func(c: String) -> String: return "ra:" + c) if id == "retroarch" else []):
			for o in DisplayOptions.of(choice):
				t.eq([DisplayOptions.has(o, o.usual), FileAccess.file_exists("res://icons/%s.svg.import" % o.icon), DisplayOptions.says(choice, o, o.usual) != ""], [true, true, true], "%s %s: its usual value is one of its own, with a picture and words" % [choice, o.id])
	var ids := func(choice: String) -> Array: return DisplayOptions.of(choice).map(func(o: Dictionary) -> String: return o.id)
	t.eq([ids.call("pcsx2"), ids.call("ra:snes9x"), ids.call("ra:flycast")], [["resolution", "shape", "effect", "flicker"], ["effect", "shape", "pixels"], ["effect", "resolution flycast", "shape", "pixels"]], "only cores that draw in 3D have a resolution")
	t.eq([ids.call("own-1"), ids.call("")], [[], []], "nothing for an emulator we do not know")
	var o := DisplayOptions.one("pcsx2", "resolution")
	t.eq([DisplayOptions.next(o, "1", -1), DisplayOptions.next(o, "8", 1), DisplayOptions.next(o, "8", 1, true), DisplayOptions.next(o, "6", 1)], ["1", "8", "1", "8"], "it stops at its ends, and A goes round")
	t.eq([DisplayOptions.next(o, "1.5", 1), DisplayOptions.next(o, "1.5", -1), DisplayOptions.next(o, "12", 1), DisplayOptions.next(o, null, 1)], ["2", "1", "8", "1"], "from one that is not ours it goes to the nearest")
	t.eq([DisplayOptions.words(o, "3"), DisplayOptions.words(o, "7"), DisplayOptions.words(o, null), DisplayOptions.words(DisplayOptions.one("pcsx2", "shape"), "10:7")], ["3x, 1080p", "7x", "Your own", "Your own"], "words for each")


func choice_with(own: Dictionary, every := {}, now := {}) -> DisplayChoice:
	var c := DisplayChoice.new()
	c.choice = "pcsx2"
	c.system = "ps2"
	c.base = {"resolution": "1", "shape": "Auto 4:3/3:2", "effect": "0", "flicker": "0"}
	c.own = own
	c.every = every
	c.now = c.base.merged(now, true)
	return c


func whose_choice() -> void:
	var c := choice_with({"resolution": "3"}, {"resolution": "2", "effect": "1"})
	t.eq([c.value("resolution"), c.value("resolution", true), c.value("effect"), c.value("shape")], ["3", "2", "1", "Auto 4:3/3:2"], "a game's own choice, then that of its system, then what is there")
	t.eq(c.applied(), {"resolution": "3", "effect": "1"}, "and only what was chosen is for the start")
	c.reset(false)
	t.eq([c.own, c.every, c.value("resolution")], [{}, {"resolution": "2", "effect": "1"}, "2"], "back to the usual ones takes only the game's")
	c.reset(true)
	t.eq([c.applied(), c.value("resolution")], [{}, "1"], "or those for all")
	c.choose("resolution", "3", false)
	c.choose("resolution", "1", false)
	t.eq(c.own, {}, "what is there already is no choice")
	c.choose("resolution", "3", false)
	c.choose("resolution", "4", true)
	t.eq([c.own, c.every, c.value("resolution")], [{}, {"resolution": "4"}, "4"], "one for all games is for this one too")
	c.choose("resolution", "1", false)
	t.eq(c.own, {"resolution": "1"}, "and a game can go back to less than the others")
	var one := a_game("ps2")
	var two := a_game("ps2", "Two")
	t.eq([Prefs.read(DisplayChoice.FOR_GAME), Prefs.read(DisplayChoice.FOR_SYSTEM)], [{}, {}], "nothing is kept to begin with")
	c.save(one)
	t.eq([DisplayChoice.for_game("pcsx2", one).value("resolution"), DisplayChoice.for_game("pcsx2", two).value("resolution"), DisplayChoice.for_game("ra:snes9x", one).applied()], ["1", "4", {}], "kept for each game, its system, and by emulator")
	c.reset(false)
	c.reset(true)
	c.save(one)
	t.eq([Prefs.read(DisplayChoice.FOR_GAME), Prefs.read(DisplayChoice.FOR_SYSTEM)], [{}, {}], "and nothing is left of it after that")
	Prefs.write(DisplayChoice.FOR_GAME, {one.key(): {"pcsx2": {"resolution": "77", "no": "1", "effect": "5"}}, "x": 3})
	t.eq(DisplayChoice.for_game("pcsx2", one).own, {"effect": "5"}, "a value there is not counts as none")
	Prefs.write(DisplayChoice.FOR_GAME, {})
	var fly := DisplayChoice.for_game("ra:flycast", one)
	fly.own = {"resolution flycast": "1280x960", "effect": "Smooth"}
	fly.save(one)
	var other := DisplayChoice.for_game("ra:snes9x", one)
	t.eq(other.own, {"effect": "Smooth"}, "an effect is for every core, a resolution is not")
	other.reset(false)
	other.save(one)
	t.eq(DisplayChoice.for_game("ra:flycast", one).own, {"resolution flycast": "1280x960"}, "and stays for the core it is for")
	Prefs.write(DisplayChoice.FOR_GAME, {})
	c = choice_with({"resolution": "3", "effect": "1"})
	t.eq([c.waits(), c.summary()], [true, "3x, scanlines"], "without keys it waits for the next start")
	c.live = ["resolution", "effect"]
	t.eq([c.waits(), c.summary()], [false, "1x"], "with them it does not, and the row says what is on the screen")
	c.now.effect = "5"
	t.eq(c.summary(), "1x, Old TV", "a name keeps its capitals")
	t.eq(DisplayChoice.from_words(JSON.parse_string(JSON.stringify(c.to_words()))).to_words(), c.to_words(), "the panel gets all of it")
	t.eq([DisplayChoice.from_words(null).options(), DisplayChoice.from_words({"choice": 3, "own": 1}).own], [[], {}], "and takes nothing for granted")


func steps() -> void:
	t.eq([DisplayKeys.step("pcsx2", "resolution", "1", "3"), DisplayKeys.step("pcsx2", "resolution", "3", "1"), DisplayKeys.step("pcsx2", "resolution", "3", "3")], ["up", "down", ""], "up, down and there")
	t.eq([DisplayKeys.step("pcsx2", "resolution", "1.5", "3"), DisplayKeys.step("dolphin", "resolution", "0", "3"), DisplayKeys.step("melonds", "large", "0", "1"), DisplayKeys.step("pcsx2", "effect", null, "1")], ["", "", "", ""], "no key leads there from those")
	for what: String in DisplayKeys.ROUND:
		var id := what.get_slice(" ", 0)
		var o := DisplayOptions.one(id, what.get_slice(" ", 1))
		for v: Array in o["values"]:
			if v[0] not in DisplayKeys.ROUND[what]:
				t.eq(what + v[0], "melonds large0", "only that one has no key")
				continue
			var at: String = DisplayKeys.ROUND[what][-1]
			var n := 0
			while at != v[0] and n < 20:
				at = DisplayKeys.after(id, o.id, at, DisplayKeys.step(id, o.id, at, v[0]))
				n += 1
			t.eq([at, n < 10], [v[0], true], "%s gets to %s" % [what, v[1]])
	for id: String in DisplayKeys.KEYS:
		var taken := []
		for what: String in InGame.ALL[id] if InGame.ALL.has(id) else {}:
			for slot in range(1, 9) if InGame.SLOTS.has(id) else [1]:
				taken.append(InGame.keys(id, what, slot)[-1])
		t.eq(DisplayKeys.KEYS[id].values().filter(func(k: int) -> bool: return k in taken), [], id + ": none of the keys for states and the menu")


func files(dir: String) -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at(dir):
		out[f] = FileAccess.get_file_as_string(dir + "/" + f).replace(dir, "")
	for d in DirAccess.get_directories_at(dir):
		if not DirAccess.open(dir).is_link(dir + "/" + d):
			out[d] = files(dir + "/" + d)
	return out


## The same as without this page: the functions below it are those of before.
func nothing_chosen() -> void:
	for id: String in EMULATORS:
		var was := a_start(id, {}, "-was")
		var plain := EmulatorSetup._arguments(id, was)
		FastSpeed.set_up(id, was.dir, was.speed)
		AchievementPopups.set_up(id, was.dir)
		if id == "pcsx2":
			Pcsx2Pads.spread(was.dir + DisplayFiles.FILES.pcsx2)
		var now := a_start(id, {}, "-now")
		var args := EmulatorSetup.arguments(id, now)
		t.eq(" ".join(args).replace("-now", ""), " ".join(plain).replace("-was", ""), id + ": the same command")
		t.eq(str(files(now.dir)).replace("-now", ""), str(files(was.dir)).replace("-was", ""), id + ": and the same settings")
		t.eq(now.live, [], id + ": no keys before the page was ever open")


## For each: chosen, written, given back for the next game.
func written() -> void:
	for id: String in EMULATORS:
		var s := a_start(id)
		EmulatorSetup.arguments(id, s)
		var before := files(s.dir)
		var chosen := {}
		for o in DisplayOptions.of(with(id)):
			chosen[o.id] = DisplayOptions.next(o, o.usual, 1) if DisplayOptions.next(o, o.usual, 1) != o.usual else DisplayOptions.next(o, o.usual, -1)
			t.eq(DisplayFiles.read(with(id), o, s.dir), o.usual, "%s %s: the usual one is read" % [id, o.id])
		var args := EmulatorSetup.arguments(id, a_start(id, chosen))
		for o in DisplayOptions.of(with(id)):
			if id == "dolphin":
				t.eq("Graphics.%s.%s=%s" % [o.at[0], o.at[1], chosen[o.id]] in args, true, "dolphin gets %s for this time only" % o.id)
			elif o.has("at"):
				t.eq([DisplayFiles.read(with(id), o, s.dir), DisplayFiles.base(with(id), o, s.dir)], [chosen[o.id], o.usual], "%s %s: written, and what was before is known" % [id, o.id])
		EmulatorSetup.arguments(id, a_start(id, chosen))
		EmulatorSetup.arguments(id, a_start(id))
		var after := files(s.dir)
		if id == "retroarch":
			after.erase("shaders")
			before.erase("shaders")
		for o in DisplayOptions.of(with(id)):
			t.eq(DisplayFiles.read(with(id), o, s.dir), o.usual, "%s %s: the next game has it as it was" % [id, o.id])
		t.eq(after.has("display.json"), false, id + ": and no note is left")
	# What the player set in the emulator.
	var p := a_start("ppsspp")
	var ini: String = p.dir + DisplayFiles.FILES.ppsspp
	EmulatorFiles.ini(ini, {}, {"Graphics": {"InternalResolution": "2"}})
	EmulatorSetup.arguments("ppsspp", a_start("ppsspp", {"resolution": "4"}))
	EmulatorSetup.arguments("ppsspp", a_start("ppsspp"))
	t.eq(EmulatorFiles.read(ini, "Graphics", "InternalResolution"), "2", "what the player set in the emulator comes back")
	EmulatorSetup.arguments("ppsspp", a_start("ppsspp", {"resolution": "4"}))
	EmulatorFiles.ini(ini, {}, {"Graphics": {"InternalResolution": "5"}})
	EmulatorSetup.arguments("ppsspp", a_start("ppsspp"))
	t.eq(EmulatorFiles.read(ini, "Graphics", "InternalResolution"), "5", "and what they changed there since stays")
	# melonDS writes what our keys did.
	var m := a_start("melonds", {"large": "1"})
	EmulatorSetup.arguments("melonds", m)
	var large := DisplayOptions.one("melonds", "large")
	DisplayFiles.also("melonds", large, "2", m.dir)
	EmulatorFiles.ini(m.dir + DisplayFiles.FILES.melonds, {}, {"Instance0.Window0": {"ScreenSizing": "2"}})
	t.eq(DisplayFiles.base("melonds", large, m.dir), "0", "what a key did is not what was there before")
	EmulatorSetup.arguments("melonds", a_start("melonds"))
	t.eq(DisplayFiles.read("melonds", large, m.dir), "0", "and does not stay for the next game")
	DisplayFiles.also("melonds", DisplayOptions.one("melonds", "first"), "true", m.dir)
	EmulatorFiles.ini(m.dir + DisplayFiles.FILES.melonds, {}, {"Instance0.Window0": {"ScreenSwap": "true"}})
	EmulatorSetup.arguments("melonds", a_start("melonds"))
	t.eq(DisplayFiles.read("melonds", DisplayOptions.one("melonds", "first"), m.dir), "false", "nor when it was the first change ever")
	t.put(base + "/qt.ini", "[Renderer]\nresolution_factor=@Variant(\\0\\0\\0\\x84\\0\\0\\0\\0\\0\\0\\0\\x3)\nresolution_factor\\default=false\n")
	t.eq(DisplayFiles._plain(DisplayFiles._value(base + "/qt.ini", "Renderer", "resolution_factor")), "3", "Azahar's own way to write a number")
	var x := base + "/cemu/config/Cemu/settings.xml"
	t.put(x, "<content>\n    <Graphic>\n        <api>1</api>\n        <UpscaleFilter>1</UpscaleFilter>\n    </Graphic>\n    <Audio><UpscaleFilter>9</UpscaleFilter></Audio>\n</content>\n")
	EmulatorSetup.arguments("cemu", a_start("cemu", {"scaling": "3"}))
	t.eq([DisplayFiles._value(x, "Graphic", "UpscaleFilter"), DisplayFiles._value(x, "Audio", "UpscaleFilter"), DisplayFiles._value(x, "Graphic", "api")], ["3", "9", "1"], "only its own place in Cemu's file")
	EmulatorSetup.arguments("cemu", a_start("cemu"))
	t.eq(DisplayFiles._value(x, "Graphic", "UpscaleFilter"), "1", "and back")


func borders() -> void:
	# The note cannot be written, as on a full drive.
	var stuck := base + "/retroarch-stuck"
	t.put(stuck + DisplayFiles.FILES.retroarch, "aspect_ratio_index = \"21\"\n")
	DirAccess.make_dir_recursive_absolute(stuck + DisplayFiles.NOTE + SafeFile.PART)
	EmulatorSetup.arguments("retroarch", a_start("retroarch", {"shape": "0"}, "-stuck"))
	t.eq(EmulatorFiles.values(stuck + "/game.cfg", ["aspect_ratio_index", "state_slot"]).keys(), ["state_slot"], "RetroArch gets no shape that it would keep for good")
	var dir := base + "/retroarch"
	var cfg: String = dir + DisplayFiles.FILES.retroarch
	var border := dir + "/borders/x" + Borders.MARK
	t.put(border, "# game 10 20 300 400\noverlays = 1\n")
	var shape := DisplayOptions.one("ra:snes9x", "shape")
	EmulatorSetup.arguments("retroarch", a_start("retroarch", {"shape": "0"}))
	t.eq(EmulatorFiles.values(dir + "/game.cfg", ["aspect_ratio_index"]), {"aspect_ratio_index": "0"}, "the shape is for this game")
	var framed := a_start("retroarch")
	framed.border = border
	EmulatorSetup.arguments("retroarch", framed)
	t.eq(EmulatorFiles.values(dir + "/before_border.cfg", ["aspect_ratio_index"]).get("aspect_ratio_index", "22"), "22", "the border does not take our shape for the player's")
	# RetroArch keeps all it was given.
	EmulatorFiles.ini(cfg, {}, {"": {"input_overlay": "\"%s\"" % border, "aspect_ratio_index": "\"23\""}})
	EmulatorSetup.arguments("retroarch", a_start("retroarch", {"shape": "1"}))
	t.eq([EmulatorFiles.values(dir + "/game.cfg", ["aspect_ratio_index", "input_overlay_enable"]), DisplayFiles.base("ra:snes9x", shape, dir)], [{"aspect_ratio_index": "1", "input_overlay_enable": "false"}, "22"], "after a border the shape counts, and what was before both is known")
	var l := DisplayLive.of(framed, 0, "")
	t.eq([l.about().out, l.about().why != ""], [["shape", "pixels"], true], "with a border the page leaves its shape to that, and says so")
	t.eq(DisplayChoice.from_words(l.about()).options().map(func(o: Dictionary) -> String: return o.id), ["effect"], "and has no row that does nothing")


func keys() -> void:
	Prefs.write(DisplayKeys.OPENED, true)
	var live := func(id: String) -> Array:
		var s := a_start(id, {}, "-keys")
		EmulatorSetup.arguments(id, s)
		return s.live
	t.eq([live.call("pcsx2"), live.call("dolphin"), live.call("melonds"), live.call("azahar")], [["resolution", "effect", "shape", "flicker"], ["resolution", "shape"], ["first", "large"], ["layout", "large"]], "once the page was open there are keys")
	t.eq([live.call("ppsspp"), live.call("cemu")], [[], []], "but not in these")
	var ini: String = base + "/pcsx2-keys" + DisplayFiles.FILES.pcsx2
	t.eq([EmulatorFiles.read(ini, "Hotkeys", "CycleTVShader"), EmulatorFiles.read(ini, "Hotkeys", "SaveStateToSlot")], ["Keyboard/F7", "Keyboard/F1"], "beside those that were there")
	EmulatorFiles.ini(ini, {}, {"Hotkeys": {"Mute": "Keyboard/F7", "CycleTVShader": null, "CycleAspectRatio": "SDL-0/Back"}})
	t.eq([live.call("pcsx2"), EmulatorFiles.read(ini, "Hotkeys", "CycleTVShader"), EmulatorFiles.read(ini, "Hotkeys", "CycleAspectRatio")], [["resolution", "flicker"], null, "SDL-0/Back"], "a key the player uses stays theirs, and that row waits for the next start")
	Prefs.remove(DisplayKeys.OPENED)


## With a stand-in for the emulator, on the worker as in a game.
func live_with(id: String, start: Dictionary, options: Array) -> DisplayLive:
	var s := a_start(id, start, "-live")
	s.live = options
	return DisplayLive.of(s, 0, "")


func going_there() -> void:
	var l := live_with("dolphin", {}, ["resolution", "shape"])
	l.waits_for_panel = false
	var heard := []
	var lose := [0]
	l.hands = func(which: String) -> bool:
		if lose[0] > 0:
			lose[0] -= 1
			return false
		OS.delay_msec(5)
		heard.append(which)
		return true
	for v: String in ["2", "3", "4", "5", "6", "2"]:
		l.change({"own": {"resolution": v}, "every": {}})
	_rest(l)
	var up: int = heard.count("up")
	t.eq([l._now.resolution, 1 + up - heard.count("down")], ["2", 2], "fast presses end where the last one was")
	heard.clear()
	l.change({"own": {"resolution": "2", "shape": "1"}, "every": {}})
	l.change({"own": {"shape": "0"}, "every": {"resolution": "3"}})
	_rest(l)
	t.eq([l._now.resolution, l._now.shape, heard.count("shape") % 4], ["3", "0", 0], "all the way round, and up for all games")
	lose[0] = 2
	l.change({"own": {}, "every": {}})
	_rest(l)
	t.eq([l._now.resolution, l._now.shape], ["1", "0"], "a press that did not go out is made again, and a reset goes back in the game too")
	lose[0] = 99
	l.change({"own": {"resolution": "3"}, "every": {}})
	_rest(l)
	t.eq([l._now.resolution, "resolution" in l.about().live, DisplayChoice.from_words(l.about()).waits()], ["1", false, true], "one that never goes out waits for the next start")
	l.change({"own": {}, "every": {}})
	var w := live_with("dolphin", {}, ["resolution"])
	w.waits_for_panel = true
	heard.clear()
	w.hands = func(which: String) -> bool:
		heard.append(which)
		return true
	w.panel(true)
	w.change({"own": {"resolution": "3"}, "every": {}})
	OS.delay_msec(30)
	t.eq(heard, [], "on Windows nothing is pressed while the panel is in front")
	w.panel(false)
	_rest(w)
	t.eq(heard, ["up", "up"], "and all of it once that has gone")
	w.change({"own": {}, "every": {}})
	_rest(w)
	var m := live_with("melonds", {}, ["first", "large"])
	t.eq("large" in m.about().live, false, "with both screens the same melonDS has no key for the large one")
	w.end()
	heard.clear()
	w.change({"own": {"resolution": "3"}, "every": {}})
	OS.delay_msec(30)
	t.eq(heard, [], "nothing for a game that ends")
	w.change({"own": {}, "every": {}})


func _rest(l: DisplayLive) -> void:
	for i in 400:
		if not l.is_busy():
			return
		OS.delay_msec(10)


func the_log() -> void:
	var first := {"resolution": "1", "shape": "4:3", "effect": "0", "flicker": "0"}
	var said := func(lines: Array, in_file := first) -> Dictionary:
		var all: Array[String] = []
		all.assign(lines)
		return DisplayLive.replay(all, first, in_file)
	t.eq(said.call([]), first, "nothing said, nothing changed")
	var up := "[ 9.1] OSD [UpscaleMultiplierChanged]: Upscale multiplier increased to %sx. (1280 x 896)"
	t.eq(said.call([up % 2, up % 3, "OSD [CycleTVShader]: a", "OSD [CycleTVShader]: b", "OSD [CycleAspectRatio]: c"]), {"resolution": "3", "shape": "16:9", "effect": "2", "flicker": "0"}, "PCSX2 says each step in its log")
	t.eq(said.call([up % 2, "OSD [UpscaleMultiplierChanged]: Multiplicador original."]).resolution, "1", "the first one has no number, in any language")
	t.eq(said.call([up % 4, "OSD [UpscaleMultiplierChanged]: Only with the hardware renderer."]).resolution, null, "no number from higher up: nobody knows")
	t.eq(said.call([up % 4, "OSD [CycleTVShader]: a", "Applying settings...", "OSD [CycleTVShader]: a"], first.merged({"resolution": "5", "effect": "5"}, true)), {"resolution": "5", "shape": "4:3", "effect": "6", "flicker": "0"}, "after its own menu it has what is in its settings")


func page() -> void:
	var rows := func(p: DisplayPage) -> Array: return p._ids
	var c := choice_with({})
	c.live = ["resolution", "shape", "effect", "flicker"]
	var about := {"rows": ["save", "load", "menu"], "menu": "PCSX2", "closing": "yes", "again": true}
	var p := DisplayPage.new(c, about)
	var told := [0]
	var got := []
	p.changed.connect(func() -> void: told[0] += 1)
	p.picked.connect(func(id: String) -> void: got.append(id))
	t.eq(rows.call(p), ["resolution", "shape", "effect", "flicker", "menu", "where", "reset"], "PCSX2 changes all at once")
	p.move(Vector2i.LEFT)
	t.eq([told[0], c.own], [0, {}], "nothing below the first value")
	p.move(Vector2i.RIGHT)
	p.press("accept")
	t.eq([told[0], c.own, p._value("resolution")], [2, {"resolution": "3"}, "3"], "right and A go up")
	p._at = rows.call(p).find("where")
	p.move(Vector2i.LEFT)
	t.eq(p._for_all, false, "this game is the first of the two")
	p.move(Vector2i.RIGHT)
	t.eq([p._for_all, p._value("resolution"), told[0]], [true, "1", 2], "for all games it shows what counts for those, and changes nothing yet")
	p._at = rows.call(p).find("reset")
	p.press("accept")
	t.eq(told[0], 2, "nothing to take back there")
	p._at = rows.call(p).find("where")
	p.move(Vector2i.LEFT)
	p._at = rows.call(p).find("reset")
	p.press("accept")
	t.eq([told[0], c.own, c.now.resolution], [3, {}, "1"], "back to the usual ones")
	p._at = rows.call(p).find("menu")
	p.press("accept")
	t.eq(got, ["menu"], "the emulator's menu is here now")
	p.free()
	# Without keys all of it waits.
	c = choice_with({"resolution": "3"})
	p = DisplayPage.new(c, about.merged({"closing": "maybe"}, true))
	got.clear()
	p.picked.connect(func(id: String) -> void: got.append(id))
	t.eq(rows.call(p), ["resolution", "shape", "effect", "flicker", "again", "menu", "where", "reset"], "something waits, so it can start again")
	p._at = 4
	p.press("accept")
	t.eq([got, p._sure], [[], true], "never tried with this game: it asks")
	p.press("accept")
	t.eq(got, ["again"], "and then does it")
	p._at = 0
	p.move(Vector2i.LEFT)
	p.move(Vector2i.LEFT)
	t.eq("again" in rows.call(p), false, "nothing waits any more")
	p.free()
	p = DisplayPage.new(choice_with({"resolution": "3"}), about.merged({"closing": "no", "again": false}, true))
	t.eq("again" in rows.call(p), false, "not where the place cannot be saved")
	p.free()
	p = DisplayPage.new(choice_with({}, {"resolution": "3"}), about)
	t.eq(p._for_all, true, "whoever chose for all games goes on with that")
	p.free()


## Asks this computer nothing.
class Still:
	extends SystemControl

	func read() -> void:
		pass


## Some systems cannot start at a state, so nothing may promise that.
func coming_back() -> void:
	var p := RomPlayer.new()
	p._pid = 1
	var can := func(choice: String, system: String) -> bool:
		p._choice = choice
		p.game = a_game(system)
		p._keeps = KeptState.is_possible(choice)
		return p.can_come_back()
	t.eq([can.call("ra:genesis_plus_gx", "megadrive"), can.call("ra:flycast", "dreamcast"), can.call("dolphin", "gc"), can.call("ppsspp", "psp")], [true, false, false, false], "only what can go on where it was is started again for its picture")
	p._pid = 0
	p.free()


## Stays with what it is told, instead of ending a program.
class Told extends RomPlayer:
	var quits: Array = []
	func quit_game(choice := "") -> void:
		quits.append(choice)


## RetroArch does it by itself. All others end, without the player's place, and
## start from the beginning.
func restarting() -> void:
	var was: Dictionary = Prefs.read("emulators/settings")
	Prefs.write("emulators/settings", {"retroarch": "ours", "pcsx2": "ours", "dolphin": "ours", "ppsspp": "ours", "cemu": "own"})
	var p := Told.new()
	p._pid = 1
	var rows := func(choice: String, system: String) -> Array:
		p._choice = choice
		p.game = a_game(system)
		return p.about().rows
	t.eq([rows.call("dolphin", "gc"), rows.call("ppsspp", "psp"), rows.call("cemu", "wiiu")], [["slot", "save", "load", "restart"], ["restart", "menu"], ["screen", "restart", "menu"]], "each of them has it, also with the player's own settings")
	t.eq(rows.call("ra:genesis_plus_gx", "megadrive").count("restart"), 1, "RetroArch has it once")
	p.do("restart", -1)
	t.eq([p.quits, p._then], [[], ""], "and does it without ending")
	rows.call("pcsx2", "ps2")
	p.do("restart", -1)
	t.eq([p.quits, p._then], [[KeptState.DROP], "restart"], "PCSX2 ends, and the place from before stays")
	p._then = ""
	p._stopping = true
	p.do("restart", -1)
	t.eq([p.quits.size(), p._then], [1, ""], "a game that is closing already stays closed")
	var g := p.game
	RomResume.anew = g.key()
	t.eq([Prefs.read(RomResume.PREF), RomResume.is_on(g), RomResume.is_on(a_game("gc"))], [true, false, true], "it starts from the beginning, though others go on where they were")
	RomResume.settle()
	t.eq(RomResume.is_on(g), true, "for that one time")
	p._pid = 0
	p.free()
	Prefs.write("emulators/settings", was)


func panel() -> void:
	var system := Still.new()
	var about := {"rows": ["save", "load", "menu"], "menu": "PCSX2", "fast": false, "slot": 0, "slots": [], "saved": [-1], "closing": "no"}
	var q := QuickPanel.new(system, [80, false], false, true, null, about)
	t.eq(["menu" in q._ids, "display" in q._ids], [true, false], "with the player's own settings the menu stays where it was")
	q.free()
	var c := choice_with({}, {}, {"resolution": "3", "effect": "1"})
	c.live = ["resolution", "effect"]
	q = QuickPanel.new(system, [80, false], false, true, null, about.merged({"display": c.to_words()}))
	t.eq(["menu" in q._ids, "display" in q._ids, q.display.summary()], [false, true, "3x, scanlines"], "Display takes its place")
	q.come_back()
	t.eq(q._ids[q._at], "display", "and back from the page the ring is on it")
	q.free()
	q = QuickPanel.new(system, [80, false], false, true, null, {"rows": [], "display": c.to_words(), "closing": "no"})
	t.eq("display" in q._ids, true, "also where nothing else can be done")
	q.free()
	system.free()
	var b := ButtonMap.new()
	var said := []
	b.display_wanted.connect(func(d: Dictionary) -> void: said.append(d))
	for line: String in ["display {\"own\":{}}", "display x", "panel: y", "display 3"]:
		b.hear(line)
	await t.process_frame
	t.eq(said, [{"own": {}}], "Uchii hears what the panel changed, and nothing else")
	b.free()


func effects() -> void:
	var dir := base + "/effects"
	t.eq(DisplayFiles.bring_effects(dir), true, "our effects go where RetroArch can read them")
	for v: Array in DisplayOptions.one("ra:snes9x", "effect")["values"].slice(1):
		for new: bool in [false, true]:
			var f := DisplayFiles.effect_file(dir, v[0], new)
			var shader: String = EmulatorFiles.values(f, ["shader0"]).get("shader0", "")
			t.eq([FileAccess.file_exists(f), shader != "" and FileAccess.file_exists(f.get_base_dir() + "/" + shader)], [true, true], f.get_file() + " is whole")
	if not WindowsEmulators.is_here():
		# Only the folder of the app is there.
		t.eq(FileAccess.get_file_as_string("res://../packaging/libretro-shaders-notice.txt").contains("crt-easymode"), true, "with where they come from")
	var s := a_start("retroarch", {"effect": "Old-TV"})
	var args := EmulatorSetup.arguments("retroarch", s)
	t.eq([args[args.find("--set-shader") + 1].get_file(), args.find("--set-shader") < args.find("-L")], ["Old-TV.slangp" if WindowsEmulators.is_here() else "Old-TV.glslp", true], "it starts with the effect")
	t.eq(EmulatorFiles.values(s.dir + "/game.cfg", ["video_driver", "video_shader_enable"]), {"video_shader_enable": "true"}, "and draws the way it did before")
