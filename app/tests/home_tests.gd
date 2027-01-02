extends "res://tests/by_hand.gd"
## The whole home screen with made-up games, used with a mouse, a finger and a
## keyboard. No program is on its PATH, so nothing can really start.

var base := OS.get_user_data_dir() + "/test-home"
var main: Control


func run() -> void:
	t.wipe(base)
	for n in 30:
		t.app(base + "/steam", 100 + n, "Game %02d" % n, 4, 1000000 - n)
	var here := {"UCHII_STEAM_DIR": base + "/steam", "UCHII_HEROIC_DIR": base + "/none", "UCHII_EPIC_DIR": base + "/none", "UCHII_XBOX": "off", "UCHII_START": "off" if WindowsEmulators.is_here() else "", "UCHII_ROM_BASES": base + "/none", "UCHII_REPORTS": "off", "PATH": base + "/none"}
	var before := {}
	for name_: String in here:
		before[name_] = OS.get_environment(name_)
		OS.set_environment(name_, here[name_])
	await t.process_frame
	t.root.size = Vector2i(1280, 800)
	Prefs.write("home/rows", 2)
	Prefs.write("home/sort", "own")
	Prefs.remove("home/places")
	Prefs.remove("home/widgets")
	main = load("res://src/main.gd").new()
	main.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.root.add_child(main)
	for i in 600:
		await t.process_frame
		if main.state == main.HOME and main.games.size() == 30:
			break
	t.eq(main.games.size(), 30, "the made-up games are there")
	await wait(0.2)
	if main.games.size() == 30:
		await buttons_only()
		hints_fit()
		await ring_follows()
		await one_click()
		await finger()
		await half_seen()
		await wheel()
		await menu_under_a_mouse()
		await pill()
		await calendar()
		back_in_the_game()
		slept()
	main.free()
	Mouse.stop()
	KeyHints.on = false
	for key_: String in ["home/rows", "home/sort", "home/places", "home/widgets", "home/last_started"]:
		Prefs.remove(key_)
	for name_: String in before:
		if before[name_] == "":
			OS.unset_environment(name_)
		else:
			OS.set_environment(name_, before[name_])
	t.wipe(base)


# ---- what there is


## The middle of a game's tile, on the screen.
func tile(n: int) -> Vector2:
	var g: PocketGrid = main._grid
	return g.position + g._box(g.layout.find(HomeLayout.GAME, n)).get_center() - Vector2(g._scroll, 0)


func on() -> String:
	var here: Game = main._game_here()
	return here.title if here else ""


func started() -> String:
	var was: String = main._started.title if main._started else ""
	main._started = null
	return was


## From the page of a game that starts.
func back_home() -> void:
	main._go_home()
	main._drop_all()
	started()
	await wait(0.1)


## The games with a tile that can be seen whole.
func in_view() -> Array:
	return range(30).filter(func(n: int) -> bool: return tile(n).x > 100 and tile(n).x < 1180)


func words() -> Array:
	return main._view.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)


# ---- checks


func buttons_only() -> void:
	button(JOY_BUTTON_DPAD_RIGHT)
	await wait(0.1)
	var parts := [main._view, main._banner, main._grid, main._banner._play, main._grid.focus_key(), main._game]
	t.eq([words().has("A"), words().has("Enter")], [true, false], "buttons at first")
	main._pad._keys_from = 0
	key(KEY_F1)
	await t.process_frame
	main._drop_all()
	await t.process_frame
	t.eq([words().has("A"), words().has("Enter"), words().has("F3")], [false, true, true], "keys for a keyboard")
	t.eq([main._view, main._banner, main._grid, main._banner._play, main._grid.focus_key(), main._game], parts, "the page, the banner and where the player is stay")
	var play: Control = main._banner._play
	t.eq(play.position.x + play.size.x, main._banner.size.x - 20.0, "Play grows to the left")
	button(JOY_BUTTON_RIGHT_STICK)
	await t.process_frame
	t.eq([words().has("A"), words().has("Enter"), main._grid == parts[2]], [true, false, true], "and the buttons again")
	t.eq(play.position.x + play.size.x, main._banner.size.x - 20.0, "Play shrinks again")


## At 16:10, where the screen is narrowest.
func hints_fit() -> void:
	var art := Art.new()
	var one: Game = main.games[0]
	var layers: Array[Layer] = [SearchLayer.new(main.games, art), CommandLayer.new("x", ""), ArtworkLayer.new(one, main._sgdb, art, true), ArtSearch.new(main._sgdb, "", false), AccentLayer.new(), FolderPicker.new("x"), SettingsPage.new(main._settings.groups)]
	var all := layers.map(func(l: Layer) -> Array: return l.hints())
	# The longest there are.
	all.append([["back", "Home"], ["bigger", ""], ["smaller", "Square covers"], ["page_left", ""], ["page_right", "Letter"], ["options", "More"], ["accept", "Play"]])
	all.append([["back", "Close"], ["search", "Search"], ["page_left", ""], ["page_right", "Cover, banner, logo, border"], ["accept", "Use this"]])
	all.append([["back", "Close"], ["bigger", "Small letters"], ["smaller", "The game"], ["options", "Delete"], ["menu", "Keep"], ["accept", "Type"]])
	for with_keys: bool in [false, true]:
		KeyHints.on = with_keys
		for hints: Array in all:
			var row: Control = main._hints(hints)
			t.eq(row.get_combined_minimum_size().x <= 1280 - 72, true, "the hints fit, keys %s: %s" % [with_keys, hints[-1][1]])
			row.free()
		# On the home screen they share the line with the name in the middle.
		var left: Control = main._hints([["bigger", "Bigger"], ["smaller", "Smaller"], ["search", "Search"]])
		var right: Control = main._hints([["menu", "Menu"], ["options", "Change"], ["accept", "Add a widget"]])
		var middle := Look.pill([Look.label("RetroAchievements", 17)], 44, Look.c.panel, 22, 22)
		t.eq(maxf(left.get_combined_minimum_size().x, right.get_combined_minimum_size().x) + middle.get_combined_minimum_size().x / 2 < 604, true, "and beside the middle, keys %s" % with_keys)
		for n: Control in [left, right, middle]:
			n.free()
	KeyHints.on = false
	for l in layers:
		l.free()
	art.free()


func ring_follows() -> void:
	var some := in_view()
	await glide(tile(some[3]))
	t.eq([Mouse.in_use, on()], [true, main.games[some[3]].title], "the ring is where the mouse is, at once")
	await wait(0.15)
	t.eq(main._game.title, on(), "the banner follows")
	var shown: Game = main._game
	for n: int in [some[4], some[5], some[6], some[2]]:
		await glide(tile(n), 3)
	t.eq([main._game, on() != shown.title], [shown, true], "not for every tile on the way")
	await wait(0.15)
	t.eq(main._game.title, on(), "but where it stays")
	# Between two tiles.
	var was := on()
	var g: PocketGrid = main._grid
	move(at + Vector2(g._tile / 2 + g._gap_x / 2, 0))
	t.eq(on(), was, "between things it stays on the last one")
	button(JOY_BUTTON_DPAD_RIGHT)
	await t.process_frame
	t.eq([Mouse.in_use, on() != was], [false, true], "the controller goes on from there")


func one_click() -> void:
	started()
	var n: int = in_view()[5]
	await glide(tile(n))
	await click()
	t.eq(started(), main.games[n].title, "one click plays")
	await back_home()
	# The mouse rests and the ring is elsewhere: what is clicked is what plays.
	await glide(tile(in_view()[2]))
	var other: int = in_view()[7]
	main._grid.focus(main.games[other].key())
	await click()
	t.eq(started(), main.games[in_view()[2]].title, "what is under the mouse, wherever the ring is")
	await back_home()
	await glide(tile(in_view()[3]))
	await click()
	started()
	await click(true)
	t.eq([main.state, started()], [main.STARTING, ""], "a double click starts it once, and does not stop it again")
	await back_home()
	# A long frame just before a click is no holding.
	await glide(tile(in_view()[4]))
	press(true)
	OS.delay_msec(100)
	main._grid._press.timeout.emit()
	t.eq(main._layers.size(), 0, "a short press opens no menu, however long the frame before it was")
	await wait(Pad.HOLD + 0.1)
	t.eq(main._layers.size(), 1, "holding the mouse button opens it")
	press(false)
	await t.process_frame
	t.eq([main._layers.size(), started()], [1, ""], "and letting go does nothing more")
	await back_home()
	# The click that brings the window to the front has no end.
	await glide(tile(in_view()[4]))
	press(true)
	main._grid._press.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await wait(Pad.HOLD + 0.1)
	t.eq(main._layers.size(), 0, "bringing the window to the front opens no menu")
	press(false)
	await back_home()
	# Dragging is no click.
	await glide(tile(in_view()[6]))
	press(true)
	for i in 8:
		move(at + Vector2(-15, 0), true)
		await t.process_frame
	press(false)
	await wait(0.1)
	t.eq([started(), main._grid._scroll > 0], ["", true], "dragging scrolls and plays nothing")
	main._grid.page(-1)
	await wait(0.4)


func finger() -> void:
	for before: bool in [false, true]:
		started()
		Mouse.stop()
		var n: int = in_view()[4 if before else 6]
		var other: int = in_view()[1]
		main._grid.focus(main.games[other].key())
		if before:
			await glide(tile(other) + Vector2(5, 5))
			t.eq(Mouse.in_use, true, "the trackpad was used")
		await tap(tile(n))
		t.eq([started(), on(), Mouse.in_use], ["", main.games[n].title, false], "a finger only chooses first, trackpad before: %s" % before)
		await tap(tile(n))
		t.eq(started(), main.games[n].title, "and plays with the second tap")
		await back_home()


func half_seen() -> void:
	var g: PocketGrid = main._grid
	g._scroll_to(0, false)
	await t.process_frame
	# So that the edge of the screen goes through it.
	var cut: int = range(30).filter(func(n: int) -> bool: return tile(n).x > 1290)[0]
	g._scroll_to(tile(cut).x - 1262, false)
	await t.process_frame
	var was := g._scroll
	await glide(Vector2(1262, tile(cut).y))
	await wait(0.3)
	t.eq([on(), g._scroll], [main.games[cut].title, was], "it is chosen, and nothing scrolls")
	g.rebuild()
	t.eq(g._scroll, was, "nor when the page is made again")
	button(JOY_BUTTON_DPAD_LEFT)
	button(JOY_BUTTON_DPAD_RIGHT)
	await wait(0.3)
	t.eq([on(), g._scroll > was], [main.games[cut].title, true], "with the controller it comes in whole")


func wheel() -> void:
	var g: PocketGrid = main._grid
	g._scroll_to(0, false)
	await t.process_frame
	await glide(tile(in_view()[4]))
	var was := on()
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = down
		e.position = at
		e.global_position = at
		t.root.push_input(e)
	await wait(0.4)
	t.eq(is_equal_approx(g._scroll, minf(g._pitch().x, g._max_scroll())), true, "the wheel scrolls by a column")
	t.eq([g.spot() == g.layout.at(g._cell_at(at - g.position)), on() != was], [true, true], "and the ring goes to what is under the mouse")


func menu_under_a_mouse() -> void:
	await glide(Vector2(640, 420))
	await click()
	await back_home()
	main._open_menu()
	await t.process_frame
	await t.process_frame
	var m: UchiiMenu = main._layers[-1]
	t.eq(m._at, 0, "a menu under a mouse at rest starts on its first row")
	move(at + Vector2(1, 1))
	t.eq(m._at, 0, "also when the hand trembles")
	await glide(m._rows[4].get_global_rect().get_center())
	t.eq(m._at, 4, "then the ring goes along")
	var picked := []
	m.picked.connect(func(id: String) -> void: picked.append(id))
	await click()
	t.eq(picked, ["settings"], "and one click picks it, once")
	await click(true)
	t.eq([main._layers.size(), main._layers[-1]._at], [2, 0], "the second half of a double click does nothing in the next menu")
	main._drop_all()
	await t.process_frame


## The widget Play calendar, from the menu.
func calendar() -> void:
	main._grid.facts.today = 5
	main._tick()
	t.eq(main._grid.facts.today, PlayLog.day_number(int(Time.get_unix_time_from_system()), main._utc_offset()), "past midnight the home screen shows the new day")
	main._add_widget("days")
	main._end_move(true)
	var w: HomeWidget = main._widgets[-1]
	main._open_widget_menu(w)
	await t.process_frame
	var m: UchiiMenu = main._layers[-1]
	t.eq(m._items.map(func(row: Array) -> String: return row[2]), ["Size", "Time shown", "Colour", "Move", "Remove"], "its menu")
	t.eq(m._rows[-1].get_global_rect().end.y < main._grid.position.y, true, "the menu ends above the tiles it changes")
	m.picked.emit("time")
	t.eq([w.time, m._items[1][3], Prefs.read("home/widgets")[-1].time], ["month", "Month", "month"], "another time, kept at once")
	for size: String in ["L", "XL", "S"]:
		m.picked.emit("size")
	t.eq([w.size, m._items.size()], ["S", 4], "the small one has only a month, so there is nothing to choose")
	m.picked.emit("remove")
	await t.process_frame
	t.eq([main._widgets.has(w), main._layers.size()], [false, 0], "and it can go")


func pill() -> void:
	await glide(tile(in_view()[1]))
	var p: StatusPill = main._pill
	await glide(p.get_global_rect().get_center())
	t.eq([main._on_pill, main._grid.resting], [true, true], "the status bar gets the ring too")
	await glide(tile(in_view()[1]), 3)
	t.eq([main._on_pill, main._grid.resting], [false, false], "and gives it back")
	await glide(p.get_global_rect().get_center())
	await click()
	t.eq(main._layers.size() == 1 and main._layers[0] is ActivityPanel, true, "one click opens Activity")
	main._drop_all()
	await t.process_frame


## The player looks at Uchii while an emulated game runs, and goes back to it.
func back_in_the_game() -> void:
	var g := Game.new()
	g.store = "rom"
	g.system = "snes"
	g.id = "made-up"
	g.title = "Made up"
	var p: RomPlayer = main._player
	p.game = g
	p._choice = "ra:snes9x"
	p.keys = {"with": "view", "save": "x", "load": "y", "fast": {}}
	# Something that runs.
	p._pid = OS.get_process_id()
	main._started = null
	var now := func() -> Array: return [main.state, main._activity.quiet, main._buttons._want, main._state_buttons.listens, main._pad.keys_only]
	main._go_home()
	p._stopping = true
	main._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.eq(now.call(), [main.HOME, false, "away", false, false], "a game that is closing is not played again")
	p._stopping = false
	for i in 2:
		main._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
		t.eq([now.call(), main._started], [[main.PLAYING, true, "game", true, true], g], "back in the game its shortcuts work, time %d" % (i + 1))
		main._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
		t.eq(now.call(), [main.HOME, false, "front", false, false], "and Uchii answers at once when it is in front again")
	GameCloser.title = "Notepad"
	GameCloser.emulator = FrontGame.YES
	t.eq(main._game_under_panel().about.has("closes"), false, "an emulated game ends by its own process, whatever is in front")
	GameCloser.emulator = FrontGame.NO
	t.eq(main._game_under_panel().about, {"rows": [], "closes": "Notepad"}, "behind another window it is left alone, and the panel names that one")
	p._pid = 0
	t.eq(main._game_under_panel().about.get("closes"), "Notepad", "the same without one")
	closing_what_was_named(p)
	GameCloser.title = ""
	t.eq(main._game_under_panel().about.has("closes"), false, "if anybody knows, which is only on Windows")
	main._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.eq(now.call(), [main.HOME, false, "away", false, false], "without a game it is only away")
	main._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	p.game = null
	main._started = null


## The game can end, or another one start, while the panel asks.
func closing_what_was_named(p: RomPlayer) -> void:
	var closer := func() -> int:
		main._closer = -1
		GameCloser.confirm()
		main._close_game()
		var id: int = main._closer
		if id >= 0:
			WorkerThreadPool.wait_for_task_completion(id)
			main._closer = -1
		return id
	# Nothing was in front, so that nothing can really end in here.
	GameCloser._front = {}
	GameCloser.window = "0"
	# No process can have this number.
	p._pid = 1 << 30
	p._stopping = true
	GameCloser.emulator = FrontGame.YES
	main._game_under_panel()
	p._pid = 0
	t.eq(closer.call(), -1, "the emulator it named has ended, and no window does in its place")
	GameCloser.emulator = FrontGame.NO
	main._game_under_panel()
	t.eq(closer.call() >= 0, true, "a window it named is closed")
	p._stopping = false
	p._keeps = false
	p._pid = 1 << 30
	closer.call()
	t.eq(p.is_ending(), false, "but not an emulator that came after that")
	p._pid = 0
	GameCloser.window = ""
	GameCloser.closes = {"pid": 0, "choice": ""}
	GameCloser._ends = {}


## Half an hour of an Xbox game, then eight hours of sleep, as Windows counts.
func slept() -> void:
	var g := Game.new()
	g.store = "xbox"
	g.id = "made-up"
	main._started = g
	var now := [5000]
	main._played.clock = func() -> int: return now[0]
	main._played.counts_sleep = true
	main._hand_over()
	for i in 1800:
		now[0] += 1000
		main._watch_game()
	now[0] += 8 * 3600 * 1000
	main._note_epic_play()
	main._epic_plays.dress([g] as Array[Game])
	t.eq(g.minutes, 30, "sleep is not play time")
	main._go_home()
	main._started = null
	main._may_follow = false
