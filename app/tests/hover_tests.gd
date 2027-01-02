extends "res://tests/by_hand.gd"
## The ring goes where the mouse is, on every page: at once, without scrolling
## and without a sound, and one click does what A does. A finger never moves it.


## Nothing here may ask a real server.
class Deaf:
	extends Web

	func ask(_url: String, _headers: PackedStringArray, _done: Callable) -> void:
		pass

	func fetch(_url: String, _done: Callable) -> void:
		pass

	func picture(_url: String, _file: String, _done: Callable) -> void:
		pass


## Nor may this computer say which rows there are.
class Still:
	extends SystemControl

	func read() -> void:
		pass


var _pointer: Pointer
var _page: Layer
var _web := Deaf.new()


func run() -> void:
	await t.process_frame
	t.root.size = Vector2i(1280, 800)
	_pointer = Pointer.new()
	t.root.add_child(_pointer)
	await menu()
	await quick()
	await activity()
	await searching()
	await colours()
	await artwork()
	await accounts()
	await folders()
	await buttons()
	await wii()
	await achievements()
	await system_page()
	await settings()
	_pointer.free()
	_web.free()
	Mouse.stop()


func show(page: Layer) -> void:
	if _page:
		_page.free()
	_page = page
	t.root.add_child(page)
	await t.process_frame
	await t.process_frame
	Mouse.stop()
	# Away from every row, and known as a mouse.
	at = Vector2(4, 4)
	await glide(Vector2(16, 10))


func middle(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func done() -> void:
	_page.free()
	_page = null


## Goes to each row in turn. `at_of` says where the ring is.
func over_rows(rows: Array, at_of: Callable, what: String) -> void:
	for i: int in rows:
		if _page._rows[i].get_global_rect().get_center().y < 780:
			await glide(middle(_page._rows[i]), 3)
			t.eq(at_of.call(), i, "%s: the ring on row %d" % [what, i])


func menu() -> void:
	var picked := []
	var m := UchiiMenu.new("x", func() -> Array: return range(20).map(func(i: int) -> Array: return [str(i), "circle", "Row %d" % i, ""]))
	m.picked.connect(func(id: String) -> void:
		picked.append(id)
		m.refresh())
	await show(m)
	var ticks := [0]
	m.ticked.connect(func() -> void: ticks[0] += 0 if Mouse.hovering else 1)
	await over_rows([3, 1, 5], func() -> int: return m._at, "a menu")
	t.eq(ticks[0], 0, "no sound for the mouse")
	# Half of a row under the edge.
	m._scroll.scroll_vertical = 100
	await t.process_frame
	var last: int = range(20).filter(func(i: int) -> bool: return m._rows[i].get_global_rect().position.y < m._scroll.get_global_rect().end.y - 4)[-1]
	await glide(Vector2(640, m._scroll.get_global_rect().end.y - 3))
	await wait(0.05)
	t.eq([m._at, m._scroll.scroll_vertical], [last, 100], "a row that is half seen is chosen, and the list stays")
	await click()
	await wait(0.05)
	t.eq([picked, m._at, m._scroll.scroll_vertical], [[str(last)], last, 100], "also when a click makes it again")
	await click()
	t.eq(picked, [str(last), str(last)], "so that a second click is for the same row")
	var wheel := InputEventMouseButton.new()
	for down: bool in [true, false]:
		wheel = wheel.duplicate()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = down
		wheel.position = at
		wheel.global_position = at
		t.root.push_input(wheel)
	await wait(0.1)
	t.eq([m._scroll.scroll_vertical > 100, m._rows[m._at].get_global_rect().has_point(at)], [true, true], "the wheel scrolls, and the ring goes along")
	button(JOY_BUTTON_DPAD_DOWN)
	m.move(Vector2i.DOWN)
	await t.process_frame
	await t.process_frame
	t.eq(m._scroll.get_global_rect().encloses(m._rows[m._at].get_global_rect().grow(-1)), true, "the controller goes on from there, and scrolls")
	picked.clear()
	await tap(middle(m._rows[m._at]) + Vector2(0, -70))
	t.eq(picked.size(), 1, "a finger picks a row as before")
	done()


func quick() -> void:
	var system := Still.new()
	system.volume = 0.5
	var panel := QuickPanel.new(system, [80, false], false, true, null, {"rows": ["slot", "save", "load", "restart"], "slot": 1, "slots": [0, 9], "saved": range(1, 11), "fast": false, "menu": "x"})
	var picked := []
	panel.picked.connect(func(id: String) -> void: picked.append(id))
	await show(panel)
	await over_rows(range(panel._ids.size()), func() -> int: return panel._at, "quick settings")
	var bar: Control = panel._rows[0].find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c is QuickPanel.SliderBar)[0]
	await glide(middle(bar))
	t.eq(panel._at, 0, "over the bar too")
	# As low as the rows get with a full list.
	for r: Control in panel._rows:
		r.custom_minimum_size.y = 36
	var tall := func() -> Array: return panel._rows.map(func(r: Control) -> float: return r.get_combined_minimum_size().y)
	var on_it: Array = tall.call()
	panel._go(1)
	t.eq(tall.call(), on_it, "no row grows or shrinks when the ring comes or goes")
	panel._go(0)
	panel.refresh()
	await t.process_frame
	var close := panel._ids.find("close_game")
	await glide(middle(panel._rows[close]))
	await click()
	t.eq([picked, panel._sure], [[], "close_game"], "what can be lost is asked for once more")
	await glide(middle(panel._rows[close]) + Vector2(20, 2))
	await click()
	t.eq(picked, ["close_game"], "and done with the second click")
	await click()
	await glide(middle(panel._rows[close - 1]))
	t.eq(panel._sure, "", "the question goes when the mouse goes")
	panel._go(0)
	picked.clear()
	await tap(middle(panel._rows[close]))
	t.eq([picked.size(), panel._sure, Mouse.in_use], [0, "close_game", false], "a finger is asked as well")
	done()
	system.free()


func activity() -> void:
	var a := Activity.new()
	for i in 14:
		a.end(str(i), "good", "Thing %d" % i, "Done")
	var p := ActivityPanel.new(a)
	await show(p)
	await over_rows([2, 0, 4], func() -> int: return p._at, "Activity")
	p._scroll.scroll_vertical = 40
	await t.process_frame
	await glide(Vector2(middle(p._rows[0]).x, p._scroll.get_global_rect().end.y - 3))
	await wait(0.05)
	t.eq([p._scroll.scroll_vertical, p._rows[p._at].get_global_rect().has_point(at)], [40, true], "Activity does not scroll by itself either")
	p.refresh()
	await wait(0.05)
	t.eq(p._scroll.scroll_vertical, 40, "nor when something new is told")
	done()
	a.free()


func searching() -> void:
	var games: Array[Game] = []
	for i in 9:
		var g := Game.new()
		g.store = "steam"
		g.id = str(i + 1)
		g.title = "Game %d" % i
		games.append(g)
	var art := Art.new()
	var s := SearchLayer.new(games, art)
	var chosen := []
	s.chosen.connect(func(g: Game) -> void: chosen.append(g.title))
	await show(s)
	await glide(middle(s._list.get_child(2)))
	t.eq([s._at, s._pad._active], [2, false], "on a result")
	await glide(middle(s._pad._keys[Vector2i(3, 1)]))
	t.eq([s._at, s._pad._at, s._pad._active], [-1, Vector2i(3, 1), true], "back on the letters")
	await click()
	await click(true)
	t.eq(s._text, "jj", "each click types")
	s._erase()
	s._erase()
	await t.process_frame
	await glide(middle(s._list.get_child(4)))
	await click()
	t.eq(chosen, ["Game 4"], "one click goes to the game")
	done()
	art.free()
	var grid := SteamGrid.new()
	grid.web = _web
	var other := ArtSearch.new(grid, "x", true)
	await show(other)
	await glide(middle(other._list.get_child(0)))
	t.eq(other._at, 0, "the search for artwork too")
	done()
	grid.free()


func colours() -> void:
	var was: Variant = Themes.read("accent")
	var a := AccentLayer.new()
	var ended := [0]
	a.closed.connect(func() -> void: ended[0] += 1)
	await show(a)
	await glide(middle(a._dots[3]))
	t.eq([a._at, a._row, ended[0]], [3, 0, 0], "a colour is tried where the mouse is")
	await glide(middle(a._dots[-1]), 12)
	t.eq([a._names[a._at], a._bar_rows.size()], [Themes.CUSTOM, 3], "the bars come for an own one")
	await t.process_frame
	await t.process_frame
	await glide(middle(a._bars.strength))
	t.eq(a._row, 2, "and get the ring")
	press(true)
	press(false)
	t.eq([ended[0], absf(a._custom.strength - 0.5) < 0.05], [0, true], "a click there sets it")
	await glide(middle(a._dots[2]), 12)
	Mouse.stop()
	await tap(middle(a._dots[4]))
	t.eq([a._at, ended[0]], [4, 0], "a finger only tries")
	await glide(middle(a._dots[1]), 6)
	await click()
	t.eq([Themes.read("accent"), ended[0]], [a._names[1], 1], "one click uses it")
	Themes.write("accent", was)
	Themes.trying = null
	done()


func artwork() -> void:
	Accounts.write("steamgriddb", {"key": "made up"})
	var g := Game.new()
	g.store = "steam"
	g.id = "1"
	g.title = "Moss"
	var grid := SteamGrid.new()
	var art := Art.new()
	grid.web = _web
	art.web = _web
	var a := ArtworkLayer.new(g, grid, art)
	await show(a)
	a._found.square = range(30).map(func(i: int) -> Dictionary: return {"thumb": "", "url": "", "by": "Someone %d" % i})
	a.refresh()
	await t.process_frame
	await t.process_frame
	await glide(middle(a._cells[8]))
	t.eq([a._at, a._note.text, a._scroll.scroll_vertical], [8, "8 of 30, by Someone 7", 0], "a picture")
	await tap(middle(a._cells[2]))
	t.eq([a._at, a._busy], [2, []], "a finger only chooses")
	var tab: PanelContainer = a.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text == "Banner")[0].get_parent().get_parent()
	var usual := tab.get_theme_stylebox("panel")
	await glide(middle(tab))
	t.eq([a._part(), tab.get_theme_stylebox("panel") != usual], ["square", true], "a tab gets a line, and opens nothing yet")
	button(JOY_BUTTON_DPAD_UP)
	t.eq(tab.get_theme_stylebox("panel"), usual, "which goes with the mouse")
	await glide(middle(tab) + Vector2(8, 4))
	await click()
	t.eq(a._part(), "hero", "one click opens it")
	done()
	grid.free()
	art.free()
	Accounts.forget("steamgriddb")


func accounts() -> void:
	Accounts.write("retro", {"user": "x", "key": "made up"})
	var asked := []
	var ask := func(service: String) -> Callable: return func(_back: Callable) -> void: asked.append(service)
	var romm := RommLibrary.new()
	var a := AccountsLayer.new({"steamgriddb": ask.call("steamgriddb"), "retro": ask.call("retro"), "romm": ask.call("romm")}, romm)
	await show(a)
	asked.clear()
	var i := Accounts.SERVICES.keys().find("retro")
	await tap(middle(a._rows[i]))
	t.eq([a._at, asked], [i, []], "a finger looks at an account")
	a._go(0)
	await over_rows([2, 0, i], func() -> int: return a._at, "accounts")
	await click()
	t.eq(asked, ["retro"], "one click checks it again, as A does")
	done()
	romm.free()
	Accounts.forget("retro")


func folders() -> void:
	var base := OS.get_user_data_dir() + "/test-hover"
	for i in 16:
		DirAccess.make_dir_recursive_absolute(base + "/f%02d" % i)
	OS.set_environment("UCHII_ROM_BASES", base)
	var f := FolderPicker.new("x")
	var picked := []
	f.picked.connect(func(path: String) -> void: picked.append(path))
	await show(f)
	await over_rows([4, 2, 6], func() -> int: return f._at, "folders")
	await glide(Vector2(640, f._scroll.get_global_rect().end.y - 3))
	await wait(0.05)
	t.eq(f._scroll.scroll_vertical, 0, "the list of folders stays")
	await glide(middle(f._rows[2]))
	await click()
	await t.process_frame
	t.eq(f._path.get_file(), "f01", "one click opens a folder")
	done()
	OS.unset_environment("UCHII_ROM_BASES")
	t.wipe(base)


func buttons() -> void:
	var b := ButtonMap.new()
	b._devices.append("x")
	b._names = {"x": "Lenovo Legion Go"}
	b.how = "set"
	var p := ButtonsPage.new(b, func(_l: Layer) -> void: pass)
	var chosen := [0]
	p.chose.connect(func() -> void: chosen[0] += 1)
	await show(p)
	# The second of the tiles, which is Menu.
	var other := Vector2(ButtonsPage.EDGE + ButtonsPage.PAD + 340, ButtonsPage.LOWER + 52 + 40)
	await glide(other)
	t.eq([p._picker._at, chosen[0]], [1, 0], "the ring goes to the tile under the mouse")
	await click()
	t.eq([UchiiButton.on_handheld(), chosen[0]], ["menu", 1], "one click uses it")
	Prefs.remove(UchiiButton.HANDHELD)
	p._picker._go(0)
	await tap(other + Vector2(30, 30))
	t.eq([p._picker._at, chosen[0]], [1, 1], "a finger looks first")
	await tap(at)
	t.eq([UchiiButton.on_handheld(), chosen[0]], ["menu", 2], "and uses it with the second tap")
	Prefs.remove(UchiiButton.HANDHELD)
	done()
	b.free()


func label_of(text: String) -> Vector2:
	for l: Label in _page.find_children("*", "Label", true, false):
		if l.text == text:
			return middle(l)
	return Vector2.INF


func wii() -> void:
	var dir := OS.get_user_data_dir() + "/test-wii-page"
	await show(WiiPage.new("", "", dir))
	var asked := []
	_page.opened.connect(func(l: Layer) -> void: asked.append(l))
	await glide(label_of("Wii Remote sideways"))
	await wait(0.25)
	t.eq([_page._at, WiiControls.chosen()], ["sideways", ""], "wii: the ring is where the mouse is, and nothing is chosen yet")
	await click()
	t.eq(WiiControls.chosen(), "sideways", "wii: one click uses it")
	# To its lowest button, which crosses the kinds below.
	var seen := {}
	var from := at
	var to := label_of("Minus")
	for i in 30:
		move(from.lerp(to, (i + 1) / 30.0))
		seen[_page._kind] = true
		await t.process_frame
	t.eq([seen.keys(), _page._at], [["sideways"], "minus"], "wii: the way to its buttons shows no other kind")
	await glide(label_of("Shake"))
	t.eq([_page._at, _page._is_right], ["shake", true], "wii: on a button")
	await click()
	t.eq(asked.size(), 1, "wii: one click asks for another button")
	asked[0].free()
	Mouse.stop()
	await tap(label_of("Classic Controller"))
	t.eq([_page._kind, WiiControls.chosen()], ["classic", "sideways"], "wii: a finger looks first")
	await tap(label_of("Classic Controller"))
	t.eq(WiiControls.chosen(), "classic", "wii: and the second tap uses it")
	done()
	ControlsReset.run(ControlsReset.WII)


func achievements() -> void:
	var g := Game.new()
	g.title = "Moss"
	g.achievements = 20
	var art := Art.new()
	var a := AchievementsLayer.new(g, {"list": range(20).map(func(i: int) -> Dictionary: return {"icon": "", "name": "A%d" % i, "about": "", "got": 0, "share": 5.0})}, art)
	await show(a)
	await over_rows([3, 1, 5], func() -> int: return a._at, "achievements")
	done()
	art.free()


func system_page() -> void:
	var library := RomLibrary.new()
	var games: Array[Game] = []
	for i in 60:
		var g := Game.new()
		g.store = "rom"
		g.system = "snes"
		g.id = str(i)
		g.path = "/x/%d.sfc" % i
		g.title = "Game %02d" % i
		games.append(g)
	library._by_system = {"snes": games}
	var art := Art.new()
	var p := RomPage.new("snes", library, art)
	var chosen := []
	p.chosen.connect(func(g: Game) -> void: chosen.append(g.title))
	await show(p)
	var place := func(i: int) -> Vector2: return p._view.position + p._box(i).get_center() - Vector2(0, p._scroll)
	await glide(place.call(3))
	t.eq([p._at, p._scroll], [3, 0.0], "a game on the page of a system")
	var low := p._cols * 3 + 2
	p._scroll_to(p._box(low).position.y + 30 - p._view.size.y, false)
	var was := p._scroll
	await glide(Vector2(place.call(low).x, p._view.position.y + p._view.size.y - 6))
	await wait(0.25)
	t.eq([p._at, p._scroll], [low, was], "half seen it is chosen, and the page stays")
	await click()
	t.eq(chosen, [games[low].title], "one click plays")
	p.refresh()
	t.eq(p._scroll, was, "it stays when it is made again")
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP
		e.pressed = down
		e.position = at
		e.global_position = at
		t.root.push_input(e)
	await wait(0.4)
	t.eq([p._scroll < was, p._game_at(at - p._view.position)], [true, p._at], "the wheel scrolls, and the ring goes to what is under the mouse")
	await tap(place.call(p._cols * 2))
	t.eq([p._at, chosen.size()], [p._cols * 2, 1], "a finger only chooses")
	await wait(0.3)
	await tap(place.call(p._cols * 2))
	t.eq(chosen.size(), 2, "and plays with the second tap")
	for i in 3:
		# A finger is never quite still.
		await wait(0.35)
		move(place.call(p._cols * 2))
		press(true)
		await t.process_frame
		move(at + Vector2(0, 6), true)
		press(false)
		await t.process_frame
	t.eq(chosen.size(), 5, "each tap counts, also after one that moved a little")
	done()
	art.free()
	library.free()


## Twenty rows in the first of seven groups, as many as there are in Uchii.
class Group:
	extends SettingsGroup
	var did: Array
	var value := 1

	func _init(n: int, log_: Array) -> void:
		super(SettingsTools.new())
		id = "g%d" % n
		name = "Group %d" % n
		icon = "clock"
		did = log_

	func rows() -> Array[SettingRow]:
		var out: Array[SettingRow] = [
			SettingRow.choice("c", "clock", "Value", ["A", "Something long", "Off"], value, func(to: int) -> void:
				value = to
				did.append(to)),
			SettingRow.toggle("s", "clock", "Switch", did.count("s") % 2 == 1, func() -> void: did.append("s")),
			SettingRow.head("More")]
		for i in 17:
			out.append(SettingRow.page("p%d" % i, "clock", "Page %d" % i, "", func() -> void: did.append("p%d" % i)))
		return out


func settings() -> void:
	SettingsPage.last_group = ""
	SettingsPage.last_rows.clear()
	var did := []
	var all: Array[SettingsGroup] = []
	for i in 7:
		all.append(Group.new(i, did))
	var s := SettingsPage.new(all)
	await show(s)
	var group := func(i: int) -> Vector2: return middle(s._column.get_child(i))
	var row := func(i: int) -> Vector2: return s._list.global_position + s._list.place_of(i).get_center() - Vector2(0, s._list.scroll)
	t.eq([s._at, s._inside], [0, false], "settings start on a group")
	# From above, straight down over them.
	await glide(group.call(0) + Vector2(0, -50))
	for i: int in [0, 1, 2, 3, 4]:
		await glide(group.call(i), 4)
		t.eq([s._at, s._inside], [i, false], "down the groups, each opens at once")
	# To the first row, which crosses the groups above.
	var seen := {}
	var from := at
	for i in 30:
		move(from.lerp(row.call(0), (i + 1) / 30.0))
		seen[s._at] = true
		await t.process_frame
	t.eq([seen.keys(), s._inside, s._list.at], [[4], true, 0], "the way to the rows crosses other groups and opens none")
	from = at
	for i in 30:
		move(from.lerp(row.call(1), (i + 1) / 30.0))
		await t.process_frame
	t.eq([s._list.at, did], [1, []], "the ring is on the row")
	await click()
	await click()
	t.eq(did, ["s", "s"], "one click turns a switch, and the next one turns it back")
	did.clear()
	# The arrows, with the mouse where it is.
	await glide(row.call(0))
	var value: Control = s._list._views[0].find_child("Value", true, false)
	await glide(Vector2(value.global_position.x - 19, row.call(0).y))
	await click()
	await click()
	await click()
	t.eq(did, [0, 2, 1], "the arrow to the left goes back each time, though it moves")
	did.clear()
	await glide(Vector2(s._list.get_global_rect().end.x - 24, row.call(0).y))
	await click()
	await click()
	t.eq(did, [2, 0], "and the one to the right goes on")
	did.clear()
	# The last row that is half in sight.
	var low := s._list._row_at(Vector2(100, s._list.size.y - 4))
	await glide(Vector2(row.call(1).x, s._list.get_global_rect().end.y - 4))
	await wait(0.25)
	t.eq([s._list.at, s._list.scroll], [low, 0.0], "a row that is half seen is chosen, and the list stays")
	for i in 3:
		for down: bool in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_WHEEL_DOWN
			e.pressed = down
			e.position = at
			e.global_position = at
			t.root.push_input(e)
	await wait(0.4)
	t.eq([s._list.scroll, s._list.at], [DragList.WHEEL * 3, s._list._row_at(at - s._list.global_position + Vector2(0, s._list.scroll))], "the wheel scrolls, and the ring goes to what is under the mouse")
	t.eq(s._list.at > low, true, "which is another one")
	await click()
	t.eq(did, ["p%d" % (s._list.at - 3)], "one click opens it")
	did.clear()
	# Back over the groups.
	await glide(group.call(5))
	t.eq([s._at, s._inside], [5, false], "from the rows to a group: it opens at once")
	await wait(0.35)
	await glide(group.call(5) + Vector2(60, 0))
	from = at
	for i in 8:
		move(from.lerp(group.call(3) + Vector2(125, 0), (i + 1) / 8.0))
		await t.process_frame
	t.eq(s._at, 5, "still on its way")
	await wait(0.3)
	t.eq([s._at, s._inside], [3, false], "but where it rests is what it wants")
	await click()
	t.eq([s._at, s._inside, s._list.at], [3, true, 0], "one click goes into the rows, as A does")
	s.move(Vector2i.DOWN)
	t.eq(s._list.at, 1, "and the controller goes on there")
	# The status pill had the ring.
	s.rest(true)
	var ticks := [0]
	s.ticked.connect(func() -> void: ticks[0] += 1)
	await glide(row.call(1))
	t.eq(ticks[0] > 0, true, "back from the status pill")
	s.rest(false)
	# A finger does what it did.
	await tap(group.call(1))
	t.eq([s._at, s._inside, Mouse.in_use], [1, false, false], "a finger opens a group and stays there")
	await tap(row.call(1))
	t.eq([did, s._inside], [["s"], true], "and a tap on a row does it")
	did.clear()
	await tap(row.call(0))
	value = s._list._views[0].find_child("Value", true, false)
	await tap(Vector2(value.global_position.x - 19, row.call(0).y))
	t.eq(did, [2, 1], "also on the arrows")
	done()
	SettingsPage.last_group = ""
	SettingsPage.last_rows.clear()
