extends "res://tests/romm_tests.gd"
## Checks for the server's games among the others: on the page of a system, on
## its tile, in the search, and with their covers.


func run() -> void:
	words()
	apart()
	if not _start("60"):
		t.eq(false, true, "the stand-in starts")
		return
	api = RommApi.new()
	t.root.add_child(api)
	DirAccess.remove_absolute(LIST)
	var l := await _library()
	await _over(l)
	await not_yet()
	var roms := _roms(l)
	mixed(l, roms)
	page(l, roms)
	hidden(l, roms)
	menu(l)
	await covers(l)
	await without_change(l)
	await becomes_local(l, roms)
	roms.free()
	l.forget()
	t.eq([l.of("gba"), RommCovers.all_kept()], [[], {}], "a forgotten server leaves no covers")
	l.free()
	Accounts.forget("romm")
	api.free()
	OS.kill(server.pid)


func words() -> void:
	t.eq([0, 400, 1500, 999999, 1500000, 62914560, 4123456789].map(RommWords.size), ["1 KB", "1 KB", "2 KB", "1000 KB", "1.5 MB", "63 MB", "4.1 GB"], "sizes")
	var g := Game.new()
	g.store = "system"
	t.eq([[0, 0], [1, 0], [5, 9], [0, 9]].map(func(n: Array) -> String:
		g.count = n[0]
		g.away = n[1]
		return g.count_text()), ["0 games", "1 game", "5 games", "9 on your server"], "how many games a system has")
	for one: Array in [["snes", "A.sfc", true], ["snes", "A.rar", false], ["psx", "A (DLC).chd", false], ["ps3", "PS3_GAME/x.bin", true], ["arcade", "nothing-known.zip", true], ["arcade", "neogeo.zip", false], ["neogeo", "A.neo", true]]:
		var r := RommGame.new()
		r.system = one[0]
		r.files = [[1, one[1], 5, ""]]
		t.eq(r.fits(), one[2], "would show after the download: " + one[1])


func apart() -> void:
	var l := RommList.new()
	for one: Array in [[1, "Amber (USA).sfc"], [2, "Amber (Europe).sfc"], [3, "Copper (USA).sfc"]]:
		l.games[one[0]] = {"id": one[0], "title": String(one[1]).get_slice(" (", 0), "system": "snes", "name": one[1], "folder": false, "files": [[1, one[1], 5, ""]], "cover": ""}
	t.eq(l.missing({}).snes.map(func(g: Game) -> String: return g.title), ["Amber (Europe)", "Amber (USA)", "Copper"], "two with one title are told apart")


func _roms(l: RommLibrary) -> RomLibrary:
	var roms: RomLibrary = load("res://tests/library_tests.gd").new(t).filled([_local("snes", "Aaa"), _local("snes", "Mmm"), _local("snes", "Zzz"), _local("ps2", "Only here")])
	roms.romm = l
	return roms


func _local(system: String, title: String) -> Game:
	return load("res://tests/library_tests.gd").new(t).rom(system, title)


func not_yet() -> void:
	# The list from last time is read before the games here are found.
	var l := RommLibrary.new(LIST)
	t.root.add_child(l)
	await _over(l)
	t.eq([l.count() > 0, l.systems(), l.of("snes"), l.all()], [true, [], [], []], "nobody knows yet what is only on the server")
	var told := [0]
	l.settled.connect(func() -> void: told[0] += 1)
	l.use_local([] as Array[Game])
	await _until(func() -> bool: return told[0] == 1, "it is found out")
	t.eq(l.of("snes").size() > 0, true, "then it shows")
	l.free()
	l = RommLibrary.new(LIST + ".none")
	l.settled.connect(func() -> void: told[0] += 1)
	l.use_local([] as Array[Game])
	t.eq(told[0], 2, "without a server there is nothing to wait for")
	l.free()


func mixed(l: RommLibrary, roms: RomLibrary) -> void:
	var shown := roms.shown("snes")
	var titles := shown.map(func(g: Game) -> String: return g.title)
	var sorted := titles.duplicate()
	sorted.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	t.eq([shown.size(), titles], [3 + l.of("snes").size(), sorted], "among the others, by title")
	t.eq([roms.roms.size(), roms.of("snes").size(), roms.systems()], [4, 3, ["snes", "ps2"]], "but not counted as here")
	t.eq(roms.shown("ps2"), roms.of("ps2"), "a system that is only here stays as it was")
	t.eq(roms.systems_shown(), ["snes", "n64", "gba", "gc", "switch", "psx", "ps2", "megadrive", "sega32x"], "and systems that are only there")
	var tiles := roms.tiles()
	var by := {}
	for g in tiles:
		by[g.id] = [g.count, g.away]
	t.eq([by.snes, by.ps2, by.gba, by.has("ps3")], [[3, l.of("snes").size()], [1, 0], [0, l.of("gba").size()], false], "each has a tile, with both numbers")
	t.eq(tiles.any(func(g: Game) -> bool: return g is RommGame), false, "a game on the server has no tile of its own")
	var away := l.of("snes")[0]
	roms.pin(away, true)
	t.eq(roms.tiles().size(), tiles.size(), "even if something wanted to pin it")
	roms.pin(away, false)
	var c := RomCovers.new()
	c.want(away)
	t.eq(c._queue.is_empty(), true, "libretro is not asked for its cover")
	c.free()
	var found := GameSearch.find(roms.roms + l.all(), l.of("gba")[0].title)
	t.eq([found[0] is RommGame, SearchLayer._about(found[0])], [true, "Game Boy Advance, on your server"], "the search finds it")


func page(l: RommLibrary, roms: RomLibrary) -> void:
	var art := Art.new()
	var p := RomPage.new("snes", roms, art)
	t.root.add_child(p)
	p.size = Vector2(1280, 800)
	var chosen := []
	p.chosen.connect(func(g: Game) -> void: chosen.append(g))
	p.refresh()
	t.eq([p.current().title, p.hints()[-1]], ["Aaa", ["accept", "Play"]], "one that is here is played")
	t.eq(p._cells[0].has_node("Cloud"), false, "and has no cloud")
	p.move(Vector2i.RIGHT)
	t.eq([p.current() is RommGame, p.hints()[-1], p.hints().any(func(h: Array) -> bool: return h[0] == "options")], [true, ["accept", "Look"], false], "one on the server is looked at")
	p._fit_ring()
	var cloud: CloudMark = p._cells[1].get_node("Cloud")
	t.eq(Rect2(Vector2.ZERO, p._tile).encloses(cloud.get_rect()), true, "with a cloud inside its cover")
	t.eq([Rect2(p._ring.position, p._ring.size), p._ring.get_theme_stylebox("panel").border_color], [p._pic_box(1).grow(PocketGrid.RING), Look.c.accent], "and the same ring")
	for box: Vector2 in [Vector2(200, 200), Vector2(150, 210)]:
		var c := CloudMark.new(box.y)
		var made := RomPage.MadeUpCover.new(p._games[1], 8)
		c.sit_in(Rect2(Vector2.ZERO, box))
		t.eq(made.get_child(0).anchor_right * box.x <= c.position.x, true, "the picture of the system is beside the cloud, %d wide" % box.x)
		c.free()
		made.free()
	p.progress_of = func(g: Game) -> float: return 0.4 if g == p._games[1] else CloudMark.NOT_COMING
	p.show_progress()
	t.eq([cloud.get_child(0) is ProgressRing, cloud.get_child_count(), p._cells[2].get_node("Cloud").get_child(0) is ProgressRing], [true, 1, false], "a ring while it comes")
	p.progress_of = func(_g: Game) -> float: return CloudMark.NOT_COMING
	p.show_progress()
	t.eq(cloud.get_child(0) is ProgressRing, false, "and the cloud again")
	p.press("page_right")
	t.eq(p.current().title.left(1) > "A", true, "the letters go through both")
	p.press("accept")
	t.eq(chosen, [p.current()], "choosing one tells who it was")
	t.eq(_texts(p).has("%d more" % l.of("snes").size()), true, "the page says how many are there")
	p.free()
	art.free()


func hidden(l: RommLibrary, roms: RomLibrary) -> void:
	Prefs.write(RommLibrary.SHOW, false)
	t.eq([roms.systems_shown(), roms.shown("snes").size(), l.all(), roms.tile("snes").away], [["snes", "ps2"], 3, [], 0], "the player can hide them")
	Prefs.write(RommLibrary.SHOW, true)
	t.eq(roms.shown("snes").size() > 3, true, "and have them back")


func menu(l: RommLibrary) -> void:
	var opened := []
	var d := RommDownload.new(l)
	var m := RommMenus.new(l, d, func(title: String, fill: Callable, _pick: Callable, _bright: bool, note: Variant) -> void: opened.append([title, fill, note]), Callable(), func() -> void: opened.append("closed"), func() -> void: opened.append("again"))
	var g: RommGame = l.of("gba")[0]
	m.game(g)
	t.eq([opened[0][0], opened[0][2].call()], [g.title, "Game Boy Advance, %s. It is on your server, not on this device yet." % RommWords.size(g.size)], "what it is, and how large")
	m._answered("ok", "", m._turn)
	m._answered("offline", null, m._turn - 1)
	t.eq(opened.size(), 1, "an answer about another one changes nothing")
	m._answered("offline", null, m._turn)
	t.eq([opened[-1], opened[0][2].call().ends_with(RommWords.LONG.offline)], ["again", true], "a server that is off is said")
	# One that waits for the server.
	var job := RommDownload.Job.new()
	job.game = g
	d._put_in(job)
	d._waits = "offline"
	var ids := func() -> Array: return opened[-1][1].call().map(func(r: Array) -> String: return r[0])
	m.game(g)
	t.eq([ids.call(), opened[-1][2].call().ends_with("It waits for your server.")], [["again", "stop"], true], "a waiting one can be tried again")
	m._answered("ok", "", m._turn)
	t.eq([d.is_stuck(), opened.pop_back(), ids.call()], [false, "again", ["keep", "stop"]], "and goes on when the server answers")
	d.stop_all(d.waiting_games())
	g = RommGame.new()
	g.system = "gba"
	g.files = [[1, "A.rar", 5, ""]]
	m.game(g)
	t.eq([opened[-1][2].call().ends_with(RommWords.NOT_FOR_US), opened[-1][1].call().map(func(r: Array) -> String: return r[0])], [true, ["close"]], "and so is a file that is of no use, which cannot be fetched")
	d.free()


func covers(l: RommLibrary) -> void:
	await _demo("forget=1&slow=0")
	var c := RommCovers.new(l.api)
	t.root.add_child(c)
	var with := l.of("snes").filter(func(g: Game) -> bool: return g.cover_there != "")
	var got := []
	var most := [0]
	c.got.connect(func(g: Game) -> void: got.append(g))
	c.busy.connect(func(_g: Game, _on: bool) -> void: most[0] = maxi(most[0], c._now.size()))
	c.paused = true
	for g: Game in with.slice(0, 5):
		c.want(g)
		c.want(g)
	await t.create_timer(0.2).timeout
	t.eq([got, (await _demo()).asked.filter(func(a: Dictionary) -> bool: return a.path.begins_with("/assets/"))], [[], []], "during a game no cover is fetched")
	c.paused = false
	await _until(func() -> bool: return got.size() == 5, "five covers come")
	t.eq([with.slice(2, 5).all(func(g: Game) -> bool: return got.find(g) < 4), most[0]], [true, 3], "the last asked for comes first, three at a time")
	t.eq(with.slice(0, 5).all(func(g: Game) -> bool: return CoverShape.size_of(g.cover) == Vector2i(132, 176)), true, "and are kept")
	t.eq((await _demo()).asked.any(func(a: Dictionary) -> bool: return a.token), false, "asked for without the key")
	c.want(with[0])
	c.want(l.of("snes").filter(func(g: Game) -> bool: return g.cover_there == "")[0])
	c.is_seen = func(_g: Game) -> bool: return false
	c.want(with[5])
	t.eq([c._queue, c._now], [[], {}], "no cover twice, none that is not there, none that is out of sight")
	c.is_seen = func(_g: Game) -> bool: return true
	t.eq(l._list.missing({}).snes.filter(func(g: Game) -> bool: return g.cover != "").size(), 5, "they are there the next time")
	await _demo("html=1&forget=1")
	for g: Game in l.of("gba"):
		c.want(g)
	await _until(func() -> bool: return c._now.is_empty() and c._queue.is_empty(), "it gives up")
	t.eq((await _demo()).asked.size() <= 5, true, "after three failures in a row")
	await _demo("html=0")
	c.forgive()
	c.want(l.of("gba").filter(func(g: Game) -> bool: return g.cover_there != "")[0])
	await _until(func() -> bool: return got.size() == 6, "later it tries again")
	c.free()
	RommCovers.tidy([with[0].cover_there])
	t.eq(RommCovers.all_kept().keys(), [RommCovers.file_of(with[0].cover_there).get_file()], "covers of games that are gone go too")


## A look that finds nothing new must not build the screen again.
func without_change(l: RommLibrary) -> void:
	var told := [0]
	var count := func() -> void: told[0] += 1
	l.changed.connect(count)
	var before_ := l.of("snes")
	l.look()
	await _over(l)
	t.eq([told[0], is_same(before_, l.of("snes"))], [0, true], "nothing new, nothing told")
	await _demo("add=Quiet%20Newcomer")
	l.look()
	await _over(l)
	t.eq(told[0], 1, "something new is told once")
	l.changed.disconnect(count)


func becomes_local(l: RommLibrary, roms: RomLibrary) -> void:
	var art := Art.new()
	var p := RomPage.new("snes", roms, art)
	t.root.add_child(p)
	p.size = Vector2(1280, 800)
	p.refresh()
	p._go(7)
	var there: RommGame = p.current()
	var here := _local("snes", "Another title")
	here.path = "/roms/snes/" + there.name_there
	l._missing.snes.erase(there)
	roms._by_system.snes.push_front(here)
	p.use_library()
	t.eq(p.current(), here, "the page stays on a game that came from the server")
	roms._by_system.snes.erase(here)
	l._missing.snes.append(there)
	p.use_library()
	t.eq(p.current(), there, "and on one that was removed again")
	p.free()
	art.free()
