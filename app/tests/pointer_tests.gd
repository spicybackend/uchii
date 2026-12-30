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


## When it does is in mouse_tests.gd.
func comes_and_goes() -> void:
	var p := Pointer.new()
	p.hide()
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(4, 0)
	for i in 3:
		p._input(e)
	t.eq(p.shown, true, "a mouse that moves shows the hand")
	p._input(InputEventScreenTouch.new())
	t.eq([p.shown, p.get_children().any(func(n: Node) -> bool: return n is CanvasItem or n is CanvasLayer)], [false, false], "a finger hides it, and has none itself")
	p.free()


## What a button of the handheld becomes in the map of now.
func becomes(profile: String, button: String) -> String:
	for block in profile.split("\n- "):
		if block.get_slice("target_events:", 0).contains("button: " + button + "\n"):
			return block.get_slice("target_events:", 1).strip_edges().trim_prefix("- ").replace("\n", " ").replace("  ", "").strip_edges()
	return ""


## The word ExtraButtons has for it.
func does(target: String) -> String:
	if target.contains(ButtonMap.SIGNAL) or target.contains("KeyF13"):
		return "quick"
	if target.contains("KeyF14"):
		return "menu"
	return {"button: Select": "view", "button: Start": "start", "button: Guide": "steam", "button: QuickAccess": "steam_quick"}.get(target.trim_prefix("gamepad:").strip_edges(), "?" + target)


## The cards and the hints on screen against the map that InputPlumber really
## gets, for every choice, in Game Mode and on the desktop.
func named_as_they_work() -> void:
	const PLACES := {"view": "Select", "menu": "Start", "left": "Guide", "right": "QuickAccess"}
	# What Uchii does with View and Menu themselves.
	const IN_UCHII := {"view": "quick", "start": "menu"}
	var map := "name: Default\nmapping:\n"
	for b: String in PLACES.values():
		map += "- name: %s\n  source_event:\n    gamepad:\n      button: %s\n  target_events:\n  - gamepad:\n      button: %s\n" % [b, b, b]
	ExtraButtons.device = Handheld.ALL["Lenovo Legion Go"]
	Prefs.write("controls/icons", "xbox")
	var called := {"view": "View", "menu": "Menu", "left": "Left Legion button", "right": "Right Legion button"}
	for game_mode: bool in [true, false]:
		for swap: bool in [false, true]:
			for ours: bool in [true, false]:
				for wanted: bool in [true, false]:
					Prefs.write("controls/swap_legion", swap)
					Prefs.write("controls/own_menus", ours)
					# As ButtonMap._work and ButtonsPage decide it.
					var over := wanted and game_mode
					var front := ButtonMap.remapped(map, "front" if ours else "away", swap)
					var about := "game mode %s, swap %s, ours %s, over games %s: " % [game_mode, swap, ours, wanted]
					var said := ExtraButtons.does(ours, over, swap)
					for mode: String in ["game", "combo"]:
						var game := ButtonMap.remapped(map, mode if over else "away", swap)
						for id: String in PLACES:
							var here := does(becomes(front, PLACES[id]))
							t.eq(said[id], [IN_UCHII.get(here, here), does(becomes(game, PLACES[id]))], about + mode + " " + called[id])
					# What the hints name has to do it.
					for action: String in ["menu", "quick"]:
						var physical: String = called.find_key(Pad.word(action))
						t.eq(said[physical][0], action, about + "the hint for " + action)
	Prefs.write("controls/swap_legion", true)
	Prefs.write("controls/own_menus", true)
	t.eq([Pad.glyph("menu"), Pad.glyph("quick")], ["icon:copy", "icon:list"], "the hints change places too")
	Prefs.write("controls/own_menus", false)
	t.eq([Pad.glyph("menu"), Pad.glyph("quick")], ["Right Legion", "Left Legion"], "short on the hints")
	Prefs.write("controls/own_menus", true)
	var hold := {"how": "hold", "with": "view", "button": "rt"}
	var names := SpeedUp.names(ExtraButtons.names(), true)
	var all := {"with": "view", "fast": hold, "save": "x", "load": "y"}
	var one := {"with": "view", "fast": hold, "save": "", "load": ""}
	t.eq([Shortcuts.reminder(all, names, false), Shortcuts.reminder(all, names, true)], ["Hold Left Legion and press RT to fast forward, X to save, Y to load.", "RT alone is fast forward. Hold Left Legion and press X to save, Y to load."], "and over a game")
	t.eq([Shortcuts.reminder(one, names, false), Shortcuts.reminder(one, names, true)], ["Hold Left Legion and press RT to fast forward.", "RT alone is fast forward."], "only what is on")
	hold.how = "toggle"
	t.eq([Shortcuts.reminder(one, names, false), Shortcuts.reminder(one, names, true)], ["Hold Left Legion and press RT to start or stop fast forward.", "RT alone starts and stops fast forward."], "on and off")
	t.eq(Shortcuts.reminder({"with": "", "fast": {}, "save": "", "load": ""}, names, false), "", "nothing when all are off")


func other_controllers() -> void:
	# Still swapped from above, but a DualSense has no part in that.
	Prefs.write("controls/icons", "auto")
	ExtraButtons.looks_like = ""
	t.eq(ButtonIcons.notice("DualSense Wireless Controller", {"vendor_id": 0x054c}), true, "another controller")
	t.eq([ExtraButtons.is_swapped(), Pad.word("menu")], [false, "Options"], "keeps its own buttons")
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
	ExtraButtons.device = {}
	t.eq([ExtraButtons.is_swapped(), Pad.word("menu")], [false, "Menu"], "nothing to swap on a computer")
	for key: String in ["controls/icons", "controls/swap_legion", "controls/own_menus"]:
		Prefs.write(key, Prefs.DEFAULTS[key])
	ButtonIcons._seen = ""
	ButtonIcons._maker = ""
