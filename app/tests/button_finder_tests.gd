extends RefCounted
## Pressing the button one wants: what is heard, what Uchii says to it, and that
## nobody is trapped meanwhile.

const DO := {"node": "/dev/input/event5", "name": "8BitDo 8BitDo Ultimate 2 Wireless Controller for PC", "own": false, "copy": false, "id": "2dc8:6012", "keys": "", "number": 5}
const XBOX := {"node": "/dev/input/event6", "name": "Microsoft Xbox One pad", "own": false, "copy": false, "id": "045e:02ea", "keys": "", "number": 6}
const SONY := {"node": "/dev/input/event7", "name": "DualSense", "own": false, "copy": false, "id": "054c:0ce6", "keys": "", "number": 7}
const STEAM := {"node": "/dev/input/event9", "name": "Microsoft X-Box 360 pad 0", "own": true, "copy": true, "id": "28de:11ff", "keys": "", "number": 9}
## Has BTN_C and BTN_Z, as one that only numbers its buttons.
const OLD := {"node": "/dev/input/event8", "name": "USB Gamepad", "own": false, "copy": false, "id": "0079:0006", "keys": "ffff000000000000 0 0 0 0", "number": 8}

var t: SceneTree
var go: Dictionary = Handheld.ALL["Lenovo Legion Go"]


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	names()
	answers()
	judging()
	await listening()


func names() -> void:
	t.eq([DO.name, "Microsoft X-Box 360 pad", "Xbox Wireless Controller", "", "Sony Interactive Entertainment DualSense Edge"].map(PadList.nice), ["8BitDo Ultimate 2", "Microsoft X-Box 360 pad", "Xbox Wireless", "Controller", "Sony Interactive Entertai…"], "names short enough for a row")
	t.eq([PadList.id_of(0x2dc8, 0x6012), PadList.id_of(0, 5)], ["2dc8:6012", ""], "maker and product")


func answers() -> void:
	for one: Array in [
		[DO, [0x132], true, "key:306", "Short press"], [DO, [0x2c4], true, "key:708", "Short press"], [XBOX, [0xa7], true, "key:167", "Short press"],
		[DO, [0x13a, 0x13b], true, "both", "Hold them"], [XBOX, [0x13c], true, "guide", "Hold it"],
		[DO, [0x130], false, "", "Cannot be used"], [XBOX, [0x13a], false, "", "Cannot be used"], [XBOX, [0x13b], false, "", "Cannot be used"],
		[XBOX, [0x136], false, "", "Cannot be used"], [XBOX, [0x13d], false, "", "Cannot be used"], [XBOX, [0x220], false, "", "Cannot be used"],
		[OLD, [0x132], false, "", "Cannot be used"], [OLD, [0x135], false, "", "Cannot be used"],
		[DO, [0x130, 0x2c4], false, "", "Cannot be used"],
	]:
		var got := ButtonAnswer.on_pad(one[0], one[1])
		t.eq([got.good, got.use, got.how, got.id, got.is_own], [one[2], one[3], one[4], one[0].id, false], "%s on %s" % [one[1], one[0].name])
		t.eq(got.title != "" and got.text != "" and got.name != "", true, "and says why: %s" % [one[1]])
	t.eq(ButtonAnswer.on_pad({"id": "057e:2009", "name": "Pro", "keys": "1000000000000 0 0 0 0", "own": false, "copy": false}, [0x135]).good, true, "one with only Z has its Capture button there")
	t.eq([ButtonAnswer.on_pad(DO, [0x130]).text.contains("D mode"), ButtonAnswer.on_pad(XBOX, [0x130]).text.contains("D mode")], [true, false], "D mode is for 8BitDo")
	t.eq([ButtonAnswer.on_pad(XBOX, [0x133]).title, ButtonAnswer.place_of(0x133, SONY.id), ButtonAnswer.place_of(0x134, SONY.id)], ["Games need X", "top", "left"], "X is at the left on one and on top on another")
	t.eq(ButtonAnswer.on_pad(XBOX, [0x2c0], ["dpad"]).good, false, "a D-pad that comes as buttons is known by what Steam or Godot makes of it")
	t.eq(ButtonAnswer.on_pad(DO, [0x2c4], ["ls"]).good, true, "but a thumb on the stick does not matter")
	for use: String in UchiiButton.FOUR + ["LeftPaddle1", PanelHold.BOTH]:
		var got := ButtonAnswer.on_handheld(use, go)
		t.eq([got.good, got.use, got.is_own], [true, use, true], "on the handheld: " + use)
	t.eq(ButtonAnswer.on_handheld("menu", go).text.begins_with("%s becomes the game's Menu" % Handheld.in_words(go, "right")), true, "Menu says who takes its place")
	t.eq(ButtonAnswer.on_handheld("view", go).text.begins_with("%s becomes the game's View" % Handheld.in_words(go, "left")), true, "and View")


func judging() -> void:
	t.eq(ButtonFinder.judge([[STEAM, 0x130], [DO, 0x132]], [], go).use, "key:306", "the real one goes before Steam's copy")
	t.eq(ButtonFinder.judge([[STEAM, 0x13b]], [], go).use, "menu", "which stands for the handheld otherwise")
	t.eq(ButtonFinder.judge([[STEAM, 0x13b], [STEAM, 0x13a]], [], go).use, PanelHold.BOTH, "both of them held")
	t.eq(ButtonFinder.judge([[STEAM, 0x130]], ["bottom"], go).title, "Games need A", "A of the handheld")
	t.eq(ButtonFinder.judge([[{}, "LeftPaddle2"], [STEAM, 0x130]], [], go).use, "LeftPaddle2", "a button that InputPlumber told us about")
	t.eq(ButtonFinder.judge([], ["rt"], go).title, "Games need RT", "a trigger is no button to the kernel")
	t.eq(ButtonFinder.judge([], ["ls"], {}).good, false, "nor a stick")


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


func listening() -> void:
	await t.process_frame
	var b := ButtonMap.new()
	b._devices.append("x")
	b._names = {"x": "Lenovo Legion Go"}
	UchiiButton.backs = ["LeftPaddle1"]
	var ended := [0]
	var got := []
	var open := func() -> ButtonFinder:
		var f := ButtonFinder.new(b)
		f.closed.connect(func() -> void: ended[0] += 1)
		f.found.connect(func(answer: Dictionary) -> void: got.append(answer.use))
		t.root.add_child(f)
		f.set_process(false)
		return f
	var wait := func(f: ButtonFinder, time: float) -> void:
		for i in ceili(time / 0.05):
			f._process(0.05)
	var f: ButtonFinder = open.call()
	t.eq([b.finding, f.keeps("back"), f.keeps("accept"), f.hints()], [true, true, true, [["back", "Hold to cancel"]]], "every button belongs to it")
	b.heard.emit(DO, 0x130, true)
	b.heard.emit(DO, 0x130, false)
	wait.call(f, 0.4)
	t.eq(f._state, "listen", "the press that opened it does not count")
	b.heard.emit(DO, 0x132, true)
	wait.call(f, 0.1)
	b.heard.emit(DO, 0x132, false)
	t.eq(f._state, "listen", "another one may come with it")
	wait.call(f, 0.3)
	t.eq([f._state, f._answer.use, f.keeps("accept"), f.keeps("menu")], ["answer", "key:306", false, true], "heard")
	b.heard.emit(XBOX, 0x132, true)
	t.eq(f._tried, false, "the same on another controller is not it")
	b.heard.emit(DO, 0x132, true)
	t.eq(f._tried, true, "it can be tried")
	f.press("accept")
	t.eq([got, ended[0]], [["key:306"], 1], "and used")
	f.free()
	t.eq(b.finding, false, "then it listens no more")
	# Two together, the second one a little later.
	f = open.call()
	wait.call(f, 0.4)
	b.heard.emit(DO, 0x13a, true)
	wait.call(f, 0.3)
	b.heard.emit(DO, 0x13b, true)
	wait.call(f, 0.7)
	t.eq(f._answer.get("use"), PanelHold.BOTH, "two that are held")
	f.move(Vector2i.RIGHT)
	f.press("accept")
	t.eq([f._state, f._time], ["listen", 0.0], "press another")
	wait.call(f, 0.4)
	f._input(key(KEY_F17))
	f._input(key(KEY_F17, false))
	wait.call(f, 0.3)
	t.eq(f._answer.use, "LeftPaddle1", "a back button of the handheld")
	f.move(Vector2i.RIGHT)
	f.press("accept")
	wait.call(f, 0.4)
	# B is needed by games, and held it leaves.
	ended[0] = 0
	b.heard.emit(XBOX, 0x131, true)
	f._input(pad(JOY_BUTTON_B))
	wait.call(f, 0.2)
	b.heard.emit(XBOX, 0x131, false)
	f._input(pad(JOY_BUTTON_B, false))
	wait.call(f, 0.3)
	t.eq([f._answer.title, ended[0]], ["Games need B", 0], "a short press of B is an answer")
	f.press("accept")
	t.eq(f._state, "listen", "the first thing to do then is to try again")
	wait.call(f, 0.4)
	b.heard.emit(XBOX, 0x131, true)
	f._input(pad(JOY_BUTTON_B))
	wait.call(f, 0.7)
	t.eq(ended[0], 1, "held it leaves, and only once")
	f.free()
	f = open.call()
	f._input(key(KEY_ESCAPE))
	t.eq(ended[0], 2, "the keyboard leaves")
	f.free()
	f = open.call()
	f._input(pad(JOY_BUTTON_B))
	f.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	f._listen()
	wait.call(f, ButtonFinder.SILENT - 0.2)
	t.eq([f._state, ended[0]], ["listen", 2], "it waits, and a press that went to another window is over")
	wait.call(f, 0.4)
	t.eq([f._state, f._choices(), f.keeps("accept")], ["silent", ["Keep listening", "Stop"], false], "nothing heard: it says so, and the controller works again")
	f.press("accept")
	t.eq(f._state, "listen", "and goes on if the player likes")
	wait.call(f, 9.0)
	f.move(Vector2i.RIGHT)
	f.press("accept")
	t.eq(ended[0], 3, "or stops")
	f.free()
	# Every answer has room.
	for wide: int in [1280, 1422]:
		t.root.size = Vector2i(wide, 800)
		f = open.call()
		for answer: Dictionary in [ButtonAnswer.on_pad(DO, [0x130]), ButtonAnswer.on_pad(DO, [0x132]), ButtonAnswer.on_pad(DO, [0x13a]), ButtonAnswer.on_pad(DO, [0x13a, 0x13b]), ButtonAnswer.on_pad(XBOX, [0x13c]), ButtonAnswer.on_handheld("menu", go), ButtonAnswer.silence()]:
			f._say(answer)
			await t.process_frame
			t.eq([f._card.size.x, f._card.size.y <= 480, f._card.get_global_rect().end.y < 735], [760.0, true, true], "%s fits at %d" % [answer.title, wide])
		f.free()
	t.root.size = Vector2i(1280, 800)
	UchiiButton.backs = []
	b.free()
