extends RefCounted
## The hand of the mouse, and what the four buttons beside it are called.

var t: SceneTree


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	hand()
	comes_and_goes()
	named_as_they_work()
	other_controllers()


func hand() -> void:
	for scale: float in [0.5, 1.0, 2.5]:
		var i := Hand.picture(Color.RED, Color.BLUE, scale)
		t.eq(i.get_size(), Vector2i((Hand.SIZE * scale).round()), "the hand at %s" % scale)
		var tip := Vector2i((Hand.TIP * scale).round())
		t.eq([i.get_pixelv(tip + Vector2i(0, ceili(3 * scale))).a > 0.95, i.get_pixel(0, tip.y).a, i.get_pixel(i.get_width() - 1, i.get_height() - 1).a], [true, 0.0, 0.0], "it points with its finger, and its glow is not cut off")
	t.eq(Hand.SIZE.y * (Hand.MOST / Hand.SIZE.y) <= Hand.MOST, true, "never larger than a pointer can be")


func motion(by: Vector2, held := false, device := 0) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.relative = by
	e.device = device
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	return e


func comes_and_goes() -> void:
	var p := Pointer.new()
	p.hide()
	for i in 3:
		p._input(motion(Vector2(4, 0)))
	t.eq(p.shown, true, "a mouse that moves shows the hand")
	var a := InputEventJoypadButton.new()
	a.pressed = true
	var stick := InputEventJoypadMotion.new()
	stick.axis_value = 0.9
	var key := InputEventKey.new()
	key.pressed = true
	for e: InputEvent in [a, stick, key, InputEventScreenTouch.new(), InputEventScreenDrag.new()]:
		p.shown = true
		p._input(e)
		t.eq(p.shown, false, "hidden after " + e.get_class())
	p.shown = true
	stick.axis_value = 0.1
	p._input(stick)
	t.eq(p.shown, true, "a stick at rest hides nothing")
	p.hide()
	# In Game Mode a finger is a mouse that jumps, presses and moves while down.
	for tap in 5:
		p._input(motion(Vector2(300, 200)))
		var press := InputEventMouseButton.new()
		press.pressed = true
		p._input(press)
		p._input(motion(Vector2(2, 0), true))
		t.eq(p.finger.visible, false, "a finger that taps has no hand")
		for i in 5:
			var by := motion(Vector2(20, 0), true)
			by.position = Vector2(100 + 20 * i, 50)
			p._input(by)
		t.eq([p.finger.visible, p.finger.position, p.shown], [true, Vector2(180, 50), false], "one that drags has, where it is")
		p._input(InputEventMouseButton.new())
		t.eq(p.finger.visible, false, "until it lets go")
	t.eq(p.shown, false, "a finger does not bring back the hand of the mouse")
	var drag := InputEventScreenDrag.new()
	drag.position = Vector2(30, 40)
	drag.relative = Vector2(0, 30)
	p._input(drag)
	t.eq([p.finger.visible, p.finger.position], [true, Vector2(30, 40)], "also on a touchscreen that says so")
	p._input(a)
	t.eq(p.finger.visible, false, "and the controller hides it at once")
	for i in 9:
		p._input(motion(Vector2(9, 9), false, InputEvent.DEVICE_ID_EMULATION))
	t.eq(p.shown, false, "nor one that comes as a finger")
	for i in 9:
		p._input(motion(Vector2.ZERO))
	t.eq(p.shown, false, "nor a window that opens under it")
	p.free()


## What a button of the handheld becomes in the map of now.
func becomes(profile: String, button: String) -> String:
	for block in profile.split("\n- "):
		if block.get_slice("target_events:", 0).contains("button: " + button + "\n"):
			return block.get_slice("target_events:", 1).strip_edges().trim_prefix("- ").replace("\n", " ").replace("  ", "").strip_edges()
	return ""


func does(target: String) -> String:
	if target.contains(ButtonMap.SIGNAL) or target.contains("KeyF13"):
		return "Quick settings"
	if target.contains("KeyF14"):
		return "Menu"
	return {"button: Select": "view", "button: Start": "menu", "button: Guide": "Steam menu", "button: QuickAccess": "Steam quick access"}.get(target.trim_prefix("gamepad:").strip_edges(), "?" + target)


## The names on screen against the map that InputPlumber really gets.
func named_as_they_work() -> void:
	const PLACES := {"view": "Select", "menu": "Start", "left": "Guide", "right": "QuickAccess"}
	const IN_UCHII := {"view": "Quick settings", "menu": "Menu"}
	var map := "name: Default\nmapping:\n"
	for b: String in PLACES.values():
		map += "- name: %s\n  source_event:\n    gamepad:\n      button: %s\n  target_events:\n  - gamepad:\n      button: %s\n" % [b, b, b]
	ExtraButtons.here = "Legion buttons"
	Prefs.write("controls/icons", "xbox")
	var called := {"view": "View", "menu": "Menu", "left": "Left Legion button", "right": "Right Legion button"}
	for swap: bool in [false, true]:
		for ours: bool in [true, false]:
			for over: bool in [true, false]:
				Prefs.write("controls/swap_legion", swap)
				Prefs.write("controls/own_menus", ours)
				var front := ButtonMap.remapped(map, "front" if ours else "away", swap)
				var game := ButtonMap.remapped(map, "game" if over else "away", swap)
				var about := "swap %s, ours %s, over games %s: " % [swap, ours, over]
				for row: Array in ExtraButtons.rows(over):
					var here := does(becomes(front, PLACES[row[0]]))
					var there := does(becomes(game, PLACES[row[0]]))
					here = IN_UCHII.get(here, here)
					there = ButtonIcons.word(there) if there in ["view", "menu"] else there
					t.eq([row[2], row[3]], [called[row[0]], here if here == there else "%s, in games: %s" % [here, there]], about + called[row[0]])
				# What the hints name has to do it.
				for action: String in ["menu", "quick"]:
					var physical: String = called.find_key(Pad.word(action))
					t.eq(does(becomes(front, PLACES[physical])) in ([action, "Menu"] if action == "menu" else ["view", "Quick settings"]), true, about + action)
	Prefs.write("controls/swap_legion", true)
	Prefs.write("controls/own_menus", true)
	t.eq([Pad.glyph("menu"), Pad.glyph("quick")], ["icon:copy", "icon:list"], "the hints change places too")
	t.eq(ExtraButtons.note("Left Legion button + RT"), "Swapped: View opens Uchii's menu, and Menu its quick settings. To fast forward, hold Left Legion button and press RT.", "said in the settings")
	t.eq(ExtraButtons.note("Off").contains("fast"), false, "without what is off")
	Prefs.write("controls/own_menus", false)
	t.eq([Pad.glyph("menu"), Pad.glyph("quick")], ["Right Legion", "Left Legion"], "short on the hints")
	Prefs.write("controls/own_menus", true)
	var hold := {"how": "hold", "with": "view", "button": "rt"}
	var names := SpeedUp.names("Legion buttons", true)
	t.eq([SpeedUp.reminder(hold, names, false), SpeedUp.reminder(hold, names, true)], ["Hold Left Legion button and press RT to fast forward", "Hold RT to fast forward"], "and over a game")
	hold.how = "toggle"
	t.eq(SpeedUp.reminder(hold, names, true), "Press RT to fast forward, and again to stop", "on and off")


func other_controllers() -> void:
	# Still swapped from above, but a DualSense has no part in that.
	Prefs.write("controls/icons", "auto")
	ExtraButtons.looks_like = ""
	t.eq(ButtonIcons.notice("DualSense Wireless Controller", {"vendor_id": 0x054c}), true, "another controller")
	t.eq([ExtraButtons.is_swapped(), Pad.word("menu"), ExtraButtons.note("x")], [false, "Options", ""], "keeps its own buttons")
	t.eq(ButtonIcons.notice("#SettingsController_SteamController", {}), true, "back to the handheld")
	t.eq([ExtraButtons.is_swapped(), Pad.word("menu")], [true, "View"], "where they are swapped")
	# InputPlumber can make the handheld's own look like any of these.
	t.eq(["deck-uhid", "xbox-elite", "xb360", "ds5-edge", "hori-steam", ""].map(ButtonMap.pretends), ["", "xbox", "xbox", "playstation", "", "?"], "what the handheld pretends to be")
	var xbox := ["Microsoft X-Box One Elite pad", {"vendor_id": 0x045e}]
	for one: Array in [["?", true], ["xbox", true], ["", false], ["playstation", false]]:
		ExtraButtons.looks_like = one[0]
		ButtonIcons.notice(xbox[0], xbox[1])
		t.eq(ExtraButtons.is_swapped(), one[1], "an Xbox controller where the handheld is '%s'" % one[0])
	ExtraButtons.looks_like = ExtraButtons.UNKNOWN
	ExtraButtons.here = ""
	t.eq([ExtraButtons.is_swapped(), Pad.word("menu")], [false, "Menu"], "nothing to swap on a computer")
	for key: String in ["controls/icons", "controls/swap_legion", "controls/own_menus"]:
		Prefs.write(key, Prefs.DEFAULTS[key])
	ButtonIcons._seen = ""
	ButtonIcons._maker = ""
