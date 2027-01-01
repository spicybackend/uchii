extends RefCounted
## Checks for opening the quick settings over a game by holding buttons of a
## controller. What the kernel says is made up after real ones.

const PAD_KEYS := "7cdb000000000000 0 0 0 0"
const ONE := "I: Bus=%s Vendor=%s Product=%s Version=0110\nN: Name=\"%s\"\nP: Phys=x\nS: Sysfs=%s\nU: Uniq=\nH: Handlers=%s js0 \nB: PROP=0\nB: EV=20000b\nB: KEY=%s\nB: ABS=3003f\n"

var t: SceneTree


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	choices()
	lists()
	# Windows hears them in helper/windows.c.
	if OS.get_name() == "Linux":
		holding()
		await under_steam()
	map()
	windows()
	settings()
	await over_the_game()


func _reset() -> void:
	for key: String in PanelHold.KEYS + ["controls/own_in_games", "controls/icons"]:
		Prefs.remove(key)


func choices() -> void:
	t.eq([PanelHold.other(), PanelHold.own()], ["both", "button"], "View and Menu on other controllers, the spare button on the handheld")
	t.eq([PanelHold.opens("both", false), PanelHold.opens("guide", false), PanelHold.opens("both", true), PanelHold.opens("guide", true)], [true, false, false, false], "and nothing else at first")
	for one: Array in [["guide", false, true], ["either", true, true], ["off", false, false], ["both", true, false]]:
		Prefs.write(PanelHold.OTHER, one[0])
		t.eq([PanelHold.opens("both", false), PanelHold.opens("guide", false)], one.slice(1), "other controllers: " + one[0])
	Prefs.write(PanelHold.OTHER, "a later choice")
	t.eq(PanelHold.other(), "both", "one this version does not know is the usual one")
	Prefs.write(PanelHold.OTHER, "off")
	PanelHold.choose_own("both")
	t.eq([PanelHold.own(), Prefs.read("controls/own_in_games"), PanelHold.opens("both", true), PanelHold.opens("both", false)], ["both", false, true, false], "the handheld's own are chosen apart")
	t.eq([PanelHold.is_any(true), PanelHold.is_any(false)], [true, false], "without a handheld that choice counts for nothing")
	PanelHold.choose_own("off")
	t.eq([PanelHold.own(), PanelHold.is_any(true)], ["off", false], "all off: nobody has to listen")
	PanelHold.choose_own("button")
	t.eq([PanelHold.own(), Prefs.read("controls/own_in_games")], ["button", true], "the spare button is the choice of the other page")
	for one: Array in [["xbox", "Hold View + Menu", "Hold Xbox button"], ["playstation", "Hold Create + Options", "Hold PS button"], ["nintendo", "Hold Minus + Plus", "Hold Home button"]]:
		Prefs.write("controls/icons", one[0])
		t.eq([PanelHold.names().both, PanelHold.names().guide], one.slice(1), "named as on " + one[0])
	_reset()


func _said(bus: String, vendor: String, product: String, name_: String, sys: String, event: String, keys := PAD_KEYS) -> String:
	return ONE % [bus, vendor, product, name_, sys, event, keys]


func lists() -> void:
	var usb := _said("0003", "045e", "028e", "Xbox pad", "/devices/pci0000:00/usb1/input/input30", "event20")
	var blue := _said("0005", "2dc8", "6012", "8BitDo", "/devices/virtual/misc/uhid/0005:2DC8:6012.0009/input/input31", "event21")
	var steam := _said("0003", "28de", "11ff", "Microsoft X-Box 360 pad 0", "/devices/virtual/input/input40", "event22")
	var plumber := _said("0003", "045e", "0b00", "Xbox Elite", "/devices/virtual/input/input12", "event9")
	var second := _said("0003", "045e", "0b00", "Xbox Elite", "/devices/virtual/input/input44", "event25")
	var legion := _said("0003", "17ef", "6182", "Legion Controller", "/devices/pci0000:00/usb3/input/input8", "event8")
	var keyboard := _said("0003", "1234", "0001", "Keyboard", "/devices/pci0000:00/usb2/input/input3", "event3", "1000000000007 ff9f207ac14057ff febeffdfffefffff fffffffffffffffe")
	var all := "\n".join([keyboard, usb, blue, steam, second, plumber, legion])
	var own := func(list: Array) -> Array: return list.map(func(p: Dictionary) -> Array: return [p.node.get_file(), p.own])
	t.eq(own.call(PadWatch.pads(all, true)), [["event20", false], ["event21", false], ["event22", true], ["event25", false], ["event9", true], ["event8", true]], "the handheld's own are known, others stay others, Steam's copy counts for the handheld, and a keyboard is none")
	t.eq(own.call(PadWatch.pads(all, false)), [["event20", false], ["event21", false], ["event25", false], ["event9", false], ["event8", false]], "on a PC none is the computer's own, and Steam's copy would only say all twice")
	t.eq([PadWatch.pads("", true), PadWatch.pads("I: Bus=\nB: KEY=\n\nrubbish", true)], [[], []], "nothing from nothing")
	if OS.get_name() == "Linux":
		t.eq(PadWatch.text_of("/proc/self/mountinfo").contains("/proc"), true, "a list of the kernel can be read")
	t.eq(PadWatch.text_of("/proc/none"), "", "or is not there")
	t.eq([PadWatch.has_bit("7cdb000000000000 0 0 0 0", 0x130), PadWatch.has_bit("7cdb000000000000 0 0 0 0", 0x132), PadWatch.has_bit("1 0", 64), PadWatch.has_bit("1", 64), PadWatch.has_bit("", 0)], [true, false, true, false, false], "single bits")


func holding() -> void:
	t.eq([PadWatch.is_held("both", {0x13a: true, 0x13b: true}), PadWatch.is_held("both", {0x13a: true}), PadWatch.is_held("both", {0x13a: true, 0x13b: true, 0x130: true})], [true, false, false], "View and Menu, and only those")
	t.eq([PadWatch.is_held("guide", {0x13c: true}), PadWatch.is_held("guide", {0x13c: true, 0x130: true})], [true, false], "with another button it is a shortcut of Steam's")
	var heard := []
	var w := PadWatch.new()
	w.held = func(what: String, is_own: bool) -> void: heard.append([what, is_own])
	var one := {"pad": {"own": false, "copy": false}, "down": {}, "since": {}, "both_at": -PadWatch.LATER}
	w.hear(one, PadWatch.GUIDE, true)
	OS.delay_msec(150)
	w.hear(one, PadWatch.GUIDE, false)
	w.hear(one, PadWatch.VIEW, true)
	OS.delay_msec(PanelHold.LONG + 250)
	t.eq(heard, [], "a short press, or only View, is nothing")
	w.hear(one, PadWatch.MENU, true)
	OS.delay_msec(PanelHold.LONG + 250)
	t.eq(heard, [["both", false]], "both for long enough count once")
	w.hear(one, PadWatch.MENU, false)
	w.hear(one, PadWatch.VIEW, false)
	w.hear(one, PadWatch.GUIDE, true)
	OS.delay_msec(300)
	w.hear(one, PadWatch.GUIDE, false)
	w.hear(one, PadWatch.GUIDE, true)
	OS.delay_msec(450)
	t.eq(heard.size(), 1, "two short ones are not one long one")
	OS.delay_msec(400)
	t.eq(heard, [["both", false], ["guide", false]], "the second one is long enough by itself")
	# Every worker is busy with something slow, as while pictures load.
	heard.clear()
	w.hear(one, PadWatch.GUIDE, false)
	var slow := range(OS.get_processor_count() * 2).map(func(_i: int) -> int: return WorkerThreadPool.add_task(OS.delay_msec.bind(400)))
	w.hear(one, PadWatch.GUIDE, true)
	OS.delay_msec(PanelHold.LONG + 250)
	t.eq(heard, [["guide", false]], "other work does not hold it up")
	for id: int in slow:
		WorkerThreadPool.wait_for_task_completion(id)
	# A Legion Go: its own controls come through Steam, and so do all others.
	heard.clear()
	w.hear(one, PadWatch.GUIDE, false)
	var copy := {"pad": {"own": true, "copy": true}, "down": {}, "since": {}, "both_at": -PadWatch.LATER}
	w._open = {"a": one, "b": copy}
	OS.delay_msec(PadWatch.LATER)
	for pad: Dictionary in [one, copy]:
		w.hear(pad, PadWatch.VIEW, true)
		w.hear(pad, PadWatch.MENU, true)
	OS.delay_msec(PanelHold.LONG + 250)
	t.eq(heard, [["both", false]], "held on another controller: Steam's copy of it is not taken for the handheld")
	for pad: Dictionary in [one, copy]:
		w.hear(pad, PadWatch.VIEW, false)
		w.hear(pad, PadWatch.MENU, false)
	OS.delay_msec(PadWatch.LATER + 50)
	heard.clear()
	w.hear(copy, PadWatch.VIEW, true)
	w.hear(copy, PadWatch.MENU, true)
	OS.delay_msec(PanelHold.LONG + 250)
	t.eq(heard, [["both", true]], "held on the handheld itself")
	w._open = {}
	w.free()


func map() -> void:
	t.eq([ButtonMap.may_open("both", 200), ButtonMap.may_open("both", PanelHold.REST), ButtonMap.may_open("guide", 200)], [false, true, true], "View closes the panel, and the rest of that press does not open it again")


func windows() -> void:
	t.eq(WindowsButtons.hold("held guide other 1234"), ["guide", false, "1234"], "what the helper says")
	t.eq(WindowsButtons.hold("held both own 7"), ["both", true, "7"], "on the handheld itself")
	t.eq([WindowsButtons.hold("held guide other"), WindowsButtons.hold("shortcut 12"), WindowsButtons.hold("held x own 7"), WindowsButtons.read("held guide other 1234")], [[], [], [], []], "and nothing else")
	var source := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../helper/windows.c"))
	if source != "":
		t.eq(source.contains("#define LONG_ENOUGH %d " % PanelHold.LONG), true, "as long on Windows")


func settings() -> void:
	var b := ButtonMap.new()
	var c := ControlSettings.new(SettingsTools.new(), b)
	var has := func() -> Array: return c._over_rows().map(func(r: Array) -> Array: return [r[0], r[3]])
	t.eq(has.call(), [["other", "Hold View + Menu"]], "a PC has one row")
	c._over_picked("other")
	t.eq([has.call(), c._about_over().contains("may pause")], [[["other", "Hold Xbox button"]], false], "the next choice")
	c._over_picked("other")
	t.eq(c._about_over().contains("may pause") and c._about_over().contains("short press"), true, "both are explained")
	c._over_picked("other")
	c._over_picked("other")
	t.eq(PanelHold.other(), "both", "round again")
	b._devices.append("x")
	b._names["x"] = "Lenovo Legion Go"
	t.eq(has.call()[0], ["own", "Right Legion button"], "a handheld has its own row")
	c._over_picked("own")
	t.eq([has.call()[0][1], PanelHold.own()], ["Hold View + Menu", "both"], "and its own choice")
	b._devices.clear()
	b.free()
	_reset()


func over_the_game() -> void:
	var game_of := func(pid: int) -> String: return "fort" if pid == 50 else ""
	var all := {2: {"parent": 1, "command": "uchii"}, 10: {"parent": 2, "command": "retroarch"}, 20: {"parent": 1, "command": "firefox"}, 30: {"parent": 1, "command": "reaper SteamLaunch AppId=7 -- x"}, 31: {"parent": 30, "command": "game"}, 50: {"parent": 1, "command": "wine"}}
	t.eq([10, 20, 31, 50].map(func(pid: int) -> bool: return GameCloser.is_game(pid, all, 2, game_of)), [true, false, true, true], "on a desktop, Close game never ends another program")
	var p := Pad.new()
	t.root.add_child(p)
	var got := []
	p.pressed.connect(func(what: String) -> void: got.append(what))
	var hears := {"on": false}
	p.may_hear = func(_e: InputEvent) -> bool: return hears.on
	for on: bool in [false, true]:
		hears.on = on
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_B
		e.pressed = true
		p._input(e)
	t.eq(got, ["back"], "the press that opened the panel does nothing in it")
	var quiet := {}
	var over := []
	for held: bool in [true, true, false, false, false, false, true]:
		PanelWindow.note(quiet, 0, held, 0.5)
		over.append(quiet[0] >= PanelWindow.QUIET)
	t.eq(over, [false, false, false, false, true, true, true], "until it has been let go for a moment, and then the next one counts at once")
	p.queue_free()
	await t.process_frame


## Steam asks every program to load its overlay, and one it does not fit says so
## when it starts.
func under_steam() -> void:
	var file := OS.get_user_data_dir() + "/test-events"
	var bytes := PackedByteArray()
	for button: int in [PadWatch.VIEW, PadWatch.MENU]:
		var e := PackedByteArray()
		e.resize(PadWatch.SIZE)
		e.encode_u16(16, PadWatch.KEY)
		e.encode_u16(18, button)
		e.encode_s32(20, 1)
		bytes.append_array(e)
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	var was := OS.get_environment("LD_PRELOAD")
	OS.set_environment("LD_PRELOAD", "/nowhere/overlay.so")
	var heard := []
	var w := PadWatch.new()
	w.held = func(what: String, is_own: bool) -> void: heard.append([what, is_own])
	w._listen_to({"node": file, "name": "test", "own": true, "copy": false, "number": 1})
	await t.create_timer((PanelHold.LONG + 900) / 1000.0).timeout
	t.eq(heard, [["both", true]], "buttons are heard under Steam too")
	if was == "":
		OS.unset_environment("LD_PRELOAD")
	else:
		OS.set_environment("LD_PRELOAD", was)
	w._stop_all()
	for thread in w._ending:
		thread.wait_to_finish()
	w._ending.clear()
	w.free()
	DirAccess.remove_absolute(file)
