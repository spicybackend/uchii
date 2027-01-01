extends RefCounted
## Checks for the long lists of games: what is in them, how the player moves in
## them, and what is done for many games at once. All names are made up.

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-lists"


class Shelf extends GameShelf:
	var all: Array[Game] = []
	var sizes := {}
	var looked: Array[String] = []

	func _init(all_: Array[Game]) -> void:
		id = "test"
		title = "Test"
		all = all_

	func groups() -> Array[Group]:
		return by_system(all.size(), {"snes": games("snes").size(), "gba": games("gba").size()})

	func games(group: String) -> Array[Game]:
		return all if group == ALL else all.filter(func(g: Game) -> bool: return g.system == group)

	func kinds() -> Array:
		return [["cover", "No cover"], ["none", "Nothing is this"]]

	func passes(g: Game, filter: String) -> bool:
		return filter == EVERY or (filter == "cover" and g.cover == "")

	func has_sizes() -> bool:
		return true

	func size_of(g: Game) -> int:
		return sizes.get(g.id, 0)

	func row(g: Game, _group: String) -> ListRow:
		var r := ListRow.new()
		r.title = g.title
		r.game = g
		r.system = g.system
		return r

	func opened(group: String) -> void:
		looked.append(group)


## Answers at once, in the way it is told.
class Service extends Web:
	var asked: Array[String] = []
	## `func(url) -> [code, bytes]`
	var answer: Callable

	func _add(url: String, _headers: PackedStringArray, done: Callable, _first := false) -> void:
		asked.append(url)
		var a: Array = answer.call(url)
		done.call_deferred(a[0], a[1])


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	sifting()
	facts()
	sizes()
	plans()
	batches()
	await covers()
	await store_art()
	retro_words()
	await retro_asks()
	await page()
	await long()
	t.wipe(base)


func _game(title: String, system := "snes", n := 0) -> Game:
	var g := Game.new()
	g.store = "rom"
	g.system = system
	g.title = title
	g.id = "%s-lists-%s-%d" % [system, title.md5_text().left(8), n]
	g.path = "/roms/%s/%s (World).sfc" % [system, title]
	return g


func _some() -> Array[Game]:
	var out: Array[Game] = [_game("Amber Comet"), _game("Brass Harbour", "gba"), _game("Copper Comet"), _game("Dusty Lantern", "gba"), _game("Ember Comet")]
	return out


func _titles(all: Array) -> Array:
	return all.map(func(g: Game) -> String: return g.title)


func sifting() -> void:
	var all := _some()
	all[0].cover = "x"
	var s := Shelf.new(all)
	s.sizes = {all[1].id: 10, all[2].id: 5 << 30, all[4].id: 10}
	t.eq(s.groups().map(func(g: GameShelf.Group) -> Array: return [g.id, g.count]), [["all", 5], ["snes", 3], ["gba", 2]], "all come first, then each system")
	t.eq(s.filters().map(func(f: Array) -> String: return f[0]), ["all", "cover"], "a filter nothing is in is left out")
	t.eq(_titles(s.sift("snes", "cover", "", "name")), ["Copper Comet", "Ember Comet"], "system and filter together")
	t.eq(_titles(s.sift("all", "all", "comet", "name")), ["Amber Comet", "Copper Comet", "Ember Comet"], "the search is across the group")
	t.eq(_titles(s.sift("gba", "all", "comet", "name")), [], "and not beyond it")
	t.eq(_titles(s.sift("all", "all", "", "size")), ["Copper Comet", "Brass Harbour", "Ember Comet", "Amber Comet", "Dusty Lantern"], "the largest first, the rest by name")
	GameSearch._known = {}
	var before := _titles(GameSearch.find(all, "co"))
	for g in all:
		GameSearch._known[g.title] = GameSearch._apart(g.title)
	t.eq(_titles(GameSearch.find(all, "co")), before, "titles taken apart ahead of time are found the same way")
	GameSearch.forget()


func facts() -> void:
	var g := _game("Amber Comet")
	t.eq([GameFacts.cover_from(g), GameFacts.has_cover(g)], ["", false], "no cover")
	g.cover = RomCovers.file_of(g)
	t.eq([GameFacts.cover_from(g), GameFacts.cover_from(g, true)], ["libretro", "server"], "from libretro, or along from the server")
	g.square = SteamGrid.folder(g) + "/auto.png"
	t.eq([GameFacts.cover_from(g), GameFacts.has_chosen(g)], ["steamgriddb", false], "fetched from SteamGridDB")
	g.square = SteamGrid.folder(g) + "/square.png"
	t.eq([GameFacts.cover_from(g), GameFacts.has_chosen(g)], ["own", true], "chosen by the player")
	g.minutes = 90
	g.last_played = 1_800_000_000
	t.eq([GameFacts.never_played(g), GameFacts.played(g, 1_800_000_000, 0).begins_with(g.playtime_text() + ", ")], [false, true], "when and how long it was played")
	var s := Game.new()
	s.store = "steam"
	t.eq([GameFacts.missing_art(s), GameFacts.none_of(GameFacts.missing_art(s))], [["cover", "banner", "logo"] as Array[String], "No cover or banner or logo"], "what art a store game lacks")
	s.hero = "x"
	s.square = "/own/square.png"
	t.eq(GameFacts.missing_art(s), ["logo"] as Array[String], "a chosen cover counts")


func sizes() -> void:
	t.put(base + "/a/one.sfc", "12345")
	t.put(base + "/psx/Game.m3u", "disc1.cue\r\ndisc2.cue\r\n")
	t.put(base + "/psx/disc1.cue", "FILE \"disc1.bin\" BINARY\n")
	t.put(base + "/psx/disc1.bin", "0123456789")
	t.put(base + "/psx/disc2.cue", "FILE \"disc2.bin\" BINARY\n")
	t.put(base + "/psx/disc2.bin", "0123456789")
	var g := _game("One")
	g.path = base + "/a/one.sfc"
	t.eq(RomFacts.bytes_of(g), 5, "the size of a file")
	g.path = base + "/a"
	t.eq(RomFacts.bytes_of(g), 5, "of a folder")
	g.system = "psx"
	g.path = base + "/psx/Game.m3u"
	var all := 0
	for f in DirAccess.get_files_at(base + "/psx"):
		all += FileAccess.get_size(base + "/psx/" + f)
	t.eq(RomFacts.bytes_of(g), all, "of a game on two discs, also with Windows line ends")
	g.path = base + "/gone.sfc"
	t.eq(RomFacts.bytes_of(g), 0, "and nothing for one that is gone")


func plans() -> void:
	var none := _game("None")
	var ours := _game("Ours")
	ours.cover = RomCovers.file_of(ours)
	var own := _game("Own")
	own.cover = RomCovers.file_of(own)
	own.square = SteamGrid.folder(own) + "/square.png"
	var grid := _game("Grid")
	grid.square = SteamGrid.folder(grid) + "/auto.png"
	var there := RommGame.new()
	there.store = "romm"
	var all: Array[Game] = [none, ours, own, grid]
	var p := CoverRun.plan(all, false, true)
	t.eq([_titles(p.libretro), _titles(p.grid)], [["None"], ["None"]], "only what has no cover is looked for")
	p = CoverRun.plan(all, true, true)
	t.eq([_titles(p.libretro), _titles(p.grid)], [["Ours"], ["Grid"]], "again only for what Uchii fetched, from where it was, and never for a chosen one")
	t.eq(CoverRun.plan(all, true, false).grid, [] as Array[Game], "without a key SteamGridDB is not asked")
	var s := Game.new()
	s.store = "steam"
	s.id = "4100001"
	s.title = "Shop"
	s.art_urls = {"cover": "http://127.0.0.1/c", "hero": "http://127.0.0.1/h"}
	s.cover = "/steam/own.jpg"
	t.eq([CoverRun.size_of(CoverRun.plan([s] as Array[Game], false, false)), CoverRun.size_of(CoverRun.plan([s] as Array[Game], true, false))], [1, 0], "a store's own picture is not ours to fetch again")
	s.hero = ArtDownload.file_of(s, "hero")
	t.eq([CoverRun.size_of(CoverRun.plan([s] as Array[Game], false, false)), CoverRun.size_of(CoverRun.plan([s] as Array[Game], true, false))], [0, 1], "one that Uchii fetched is")
	t.eq(CoverRun.words(12, 20, false, "", "covers"), ["good", "Found covers for 12 games", "8 still without"], "one message at the end says how many")
	t.eq(CoverRun.words(0, 20, true, "offline", "covers")[1], "No internet", "or what went wrong")
	t.eq(CoverRun.words(1, 1, true, "", "artwork"), ["good", "New artwork for 1 game", ""], "one game is one game")
	t.eq(BulkActions.title(all), "4 games shown", "the menu says how many it is about")


func _there(n: int) -> RommGame:
	var g := RommGame.new()
	g.store = "romm"
	g.system = "snes"
	g.name_there = "%d.sfc" % n
	g.size = 1000000
	return g


func batches() -> void:
	var b := DownloadBatch.new()
	var all: Array[Game] = [_there(1), _there(2), _there(3)]
	b.begin(all)
	t.eq([b.of, b.came, b.is_over(), b.has(all[0]), b.has(_there(9))], [3, 0, false, true, false], "three are on their way")
	t.eq([b.arrived(all[0]), b.arrived(_there(9)), b.came], [true, false, 1], "one that is not of these does not count")
	t.eq([b.about(500000), b.value(500000)], ["1 of 3 here, 1.5 MB of 3.0 MB", 0.5], "how far all of them are, with half of the next one")
	b.failed(all[1], "Too big.")
	t.eq([b.about(0), b.value(0)], ["1 of 3 here, 1 did not arrive, 1.0 MB of 2.0 MB", 0.5], "one that did not arrive is not waited for")
	b.stopped(all[2])
	t.eq([b.is_over(), b.of, b.words()], [true, 2, ["bad", "1 game did not arrive", "1 game is here. Too big."]], "and one message at the end")
	b.begin([all[2]] as Array[Game])
	b.arrived(all[2])
	t.eq(b.words(), ["good", "1 game is here", "From your server"], "the next ones start from nothing")
	b.begin([all[2]] as Array[Game])
	b.stopped(all[2])
	t.eq(b.words(), [], "stopped ones need no word")


# ---- covers for many


func _png(c: Color) -> PackedByteArray:
	var i := Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
	i.fill(c)
	return i.save_png_to_buffer()


func _color_of(g: Game) -> Color:
	return Art.read(RomCovers.file_of(g)).get_pixel(4, 4)


func _run_list(c: RomCovers, games: Array[Game]) -> Array:
	var out := []
	c.list_ended.connect(func(found: int, of: int, problem: String) -> void: out.append_array([found, of, problem]), CONNECT_ONE_SHOT)
	c.want_list(games)
	var end := Time.get_ticks_msec() + 10000
	while out.is_empty() and Time.get_ticks_msec() < end:
		await t.process_frame
	return out


func covers() -> void:
	var a := _game("Amber Comet")
	var b := _game("Brass Harbour")
	var all: Array[Game] = [a, b]
	var folder := RomCovers.FOLDER + "/snes"
	var names := folder + "/names.txt"
	var kept := FileAccess.get_file_as_bytes(names) if FileAccess.file_exists(names) else PackedByteArray()
	DirAccess.remove_absolute(names)
	for g in all:
		for end: String in [".webp", ".none", ".server"]:
			DirAccess.remove_absolute(RomCovers.file_of(g).get_basename() + end)
	var how := {"color": Color.RED, "code": 200, "page": "<a href=\"Amber%20Comet%20%28World%29.png\">"}
	var web := Service.new()
	web.answer = func(url: String) -> Array:
		if how.code != 200:
			return [how.code, PackedByteArray()]
		return [200, how.page.to_utf8_buffer() if url.ends_with("/") else _png(how.color)]
	var c := RomCovers.new()
	c._web.free()
	c._web = web
	t.root.add_child(c)
	t.eq(await _run_list(c, all), [1, 2, ""], "one of two is found")
	t.eq([a.cover, b.cover, FileAccess.file_exists(RomCovers.file_of(b).get_basename() + ".none")], [RomCovers.file_of(a), "", true], "the other is remembered as having none")
	how.page += "<a href=\"Brass%20Harbour%20%28World%29.png\">"
	c._names.clear()
	DirAccess.remove_absolute(names)
	t.eq(await _run_list(c, [b] as Array[Game]), [1, 1, ""], "when the player asks, that one is asked for again")
	how.color = Color.BLUE
	t.eq([await _run_list(c, all), _color_of(a).b > 0.8], [[2, 2, ""], true], "again gets another picture")
	how.code = 0
	how.color = Color.GREEN
	t.eq([(await _run_list(c, all))[2], a.cover, _color_of(a).b > 0.8], ["offline", RomCovers.file_of(a), true], "offline the old one stays")
	how.code = 404
	t.eq([(await _run_list(c, all))[0], _color_of(b).b > 0.8, FileAccess.file_exists(RomCovers.file_of(b).get_basename() + ".none")], [0, true, false], "also when there is none any more")
	how.code = 200
	web.asked.clear()
	how.page = "<html>Sign in</html>"
	DirAccess.remove_absolute(names)
	c._names.clear()
	t.eq([(await _run_list(c, all))[2], _color_of(a).b > 0.8, FileAccess.file_exists(names)], ["server", true, false], "the page of a hotel changes nothing")
	c.free()
	for g in all:
		for end: String in [".webp", ".none", ".server"]:
			DirAccess.remove_absolute(RomCovers.file_of(g).get_basename() + end)
	if kept.is_empty():
		DirAccess.remove_absolute(names)
	else:
		SafeFile.write(names, kept)


func store_art() -> void:
	t.eq([Art.is_picture(_png(Color.RED)), Art.is_picture("<html>Sign in here</html>".to_utf8_buffer()), Art.is_picture(PackedByteArray())], [true, false, false], "a page is no picture")
	var d := ArtDownload.new()
	t.root.add_child(d)
	var g := Game.new()
	g.store = "steam"
	g.id = "4100002"
	g.art_urls = {"cover": "no address"}
	var far := []
	d.going.connect(func(done: int, of: int) -> void: far.append([done, of]))
	d.fetch([g] as Array[Game], false)
	t.eq(far[-1], [1, 1], "an address that cannot be asked does not hang")
	await t.process_frame
	d.free()


# ---- achievements


func retro_words() -> void:
	var list := RetroGames.read_list([{"ID": 7.0, "Title": "Amber Comet, The", "NumAchievements": 20.0}, {"ID": 8.0, "Title": "~Hack~ Amber Comet", "NumAchievements": 5.0}, {"ID": 9.0, "Title": "Brass Red | Brass Blue", "NumAchievements": 8.0}, {"ID": 10.0, "Title": "Amber Comet [Subset - Bonus]", "NumAchievements": 3.0}, {"ID": 11.0, "Title": "Nothing", "NumAchievements": 0.0}, "odd"])
	var by := RetroGames.by_name(list)
	t.eq([by.get(RomCovers.short_name("The Amber Comet")), by.get(RomCovers.short_name("Brass Blue")), by.size()], [[7, 20], [9, 8], 3], "games by name, a hack or a part never in place of the game")
	t.eq(RetroGames.by_name("odd"), {}, "anything else is nothing")
	t.eq(RetroGames.CONSOLES.keys().filter(func(s: String) -> bool: return not RomSystems.ALL.has(s)), [], "every system is one of ours")
	var r := RetroGames.new()
	Accounts.forget("retro")
	t.eq([r.words(_game("Amber Comet")).contains("RetroAchievements key"), RetroGames.can_ask()], [true, false], "without a key it says where to add one")
	r.free()


func _asked_retro(w: Service) -> Array:
	return w.asked.map(func(u: String) -> String: return u.get_file().get_slice("?", 0))


func _settle(r: RetroGames) -> void:
	var end := Time.get_ticks_msec() + 5000
	while (r._busy or not r._queue.is_empty()) and Time.get_ticks_msec() < end:
		await t.process_frame


func retro_asks() -> void:
	Accounts.write("retro", {"user": "tester", "key": "made-up"})
	t.wipe(ProjectSettings.globalize_path(RetroGames.FOLDER))
	var how := {"code": 200}
	var w := Service.new()
	w.answer = func(url: String) -> Array:
		if how.code != 200:
			return [how.code, "{}".to_utf8_buffer()]
		if url.contains("GameList"):
			return [200, JSON.stringify([{"ID": 7, "Title": "Amber Comet", "NumAchievements": 20}, {"ID": 9, "Title": "Copper Comet", "NumAchievements": 4}]).to_utf8_buffer()]
		var page_ := int(url.get_slice("&o=", 1))
		return [200, JSON.stringify({"Total": 501, "Results": [{"GameID": 7 if page_ == 500 else 1, "NumAwarded": 12, "MaxPossible": 20}]}).to_utf8_buffer()]
	var r := RetroGames.new()
	r.web = w
	t.root.add_child(r)
	r.want("3ds")
	r.want("wii")
	t.eq(w.asked, [] as Array[String], "a system that has none is not asked for")
	r.want("snes")
	await _settle(r)
	t.eq(_asked_retro(w), ["API_GetGameList.php", "API_GetUserCompletionProgress.php", "API_GetUserCompletionProgress.php"], "the list of that system, and every page of the progress")
	t.eq([r.of(_game("Amber Comet")), r.of(_game("Copper Comet")), r.of(_game("Amber Comet", "gba"))], [Vector2i(12, 20), Vector2i(0, 4), Vector2i.ZERO], "how many of how many")
	t.eq(r.words(_game("Amber Comet")), "12 of 20 achievements, found by name", "and that the name was all it had")
	r.free()
	r = RetroGames.new()
	r.web = w
	t.root.add_child(r)
	w.asked.clear()
	r.want("snes")
	await _settle(r)
	t.eq([w.asked, r.of(_game("Amber Comet"))], [[] as Array[String], Vector2i(12, 20)], "after a restart nothing is asked for again")
	how.code = 401
	var said := []
	r.answered.connect(func(h: String) -> void: said.append(h))
	r.want("gba")
	r.want("nes")
	await _settle(r)
	r.want("n64")
	await _settle(r)
	t.eq([w.asked.size(), said], [1, ["refused"]], "the first refusal ends it")
	t.eq(r.of(_game("Amber Comet")), Vector2i(12, 20), "and what is known stays")
	r.free()
	w.free()
	t.wipe(ProjectSettings.globalize_path(RetroGames.FOLDER))
	Accounts.forget("retro")


# ---- the page


func _open(s: Shelf, art: Art) -> GamesPage:
	var p := GamesPage.new(s, art)
	p.size = Vector2(1280, 720)
	t.root.add_child(p)
	return p


func page() -> void:
	GamesPage.last.clear()
	Mouse.in_use = false
	var art := Art.new()
	t.root.add_child(art)
	var s := Shelf.new(_some())
	s.all[0].cover = "x"
	var p := _open(s, art)
	var got := []
	p.chosen.connect(func(g: Game) -> void: got.append(g.title))
	p.all_chosen.connect(func(all: Array[Game]) -> void: got.append(all.size()))
	p.closed.connect(func() -> void: got.append("closed"))
	p.opens.connect(func(l: Layer) -> void: got.append(l))
	t.eq([p._inside, p.shown.size(), s.looked], [false, 5, ["all"] as Array[String]], "it begins at the groups, with everything")
	p.move(Vector2i.RIGHT)
	p.move(Vector2i.DOWN)
	p.move(Vector2i.DOWN)
	p.press("accept")
	t.eq(got, ["Copper Comet"], "right goes into the rows, and A opens one")
	Pad.repeats = true
	p.move(Vector2i.LEFT)
	Pad.repeats = false
	t.eq(p._inside, true, "holding left does not run out of the rows")
	p.press("page_right")
	t.eq([p._group, _titles(p.shown), p._inside], ["snes", ["Amber Comet", "Copper Comet", "Ember Comet"], true], "RB shows the next system and stays in the rows")
	p.press("smaller")
	t.eq([p.filter, _titles(p.shown)], ["cover", ["Copper Comet", "Ember Comet"]], "one button changes the filter")
	got.clear()
	p.press("options")
	t.eq(got, [2], "and the actions are about exactly these")
	p.press("page_right")
	t.eq([p._group, p.filter], ["gba", "cover"], "the filter goes along")
	p.press("page_left")
	got.clear()
	p.typed("e")
	t.eq([p.text, got.size(), got[0] is ListSearch], ["e", 1, true], "a letter on a keyboard starts the search")
	(got[0] as ListSearch).typed("m")
	t.eq([p.text, _titles(p.shown)], ["em", ["Ember Comet"]], "and the list follows each letter")
	(got[0] as ListSearch).closed.emit()
	t.eq([p.current().title, p._inside], ["Ember Comet", true], "after it the player is in the rows")
	# As after closing the menu of a game: the library may be read again.
	s.changed.emit()
	await t.process_frame
	t.eq([p.current().title, p.text, p.filter, p._group], ["Ember Comet", "em", "cover", "snes"], "another look keeps the row, the filter and the search")
	(got[0] as ListSearch).free()
	p.press("search")
	t.eq([p.current().title, p._list.is_here], ["Ember Comet", false], "opening the search changes nothing yet, and the ring is on the letters")
	(got[1] as ListSearch).closed.emit()
	(got[1] as ListSearch).free()
	p.press("back")
	t.eq([p.text, p.current().title], ["", "Ember Comet"], "B clears the search first, and stays on the game")
	p.press("back")
	got.clear()
	p.press("back")
	t.eq([p._inside, got], [false, ["closed"]], "then goes to the groups, then closes")
	p.free()
	p = _open(s, art)
	t.eq([p._group, p.filter, p.current().title], ["snes", "all", "Ember Comet"], "the next time it opens at the same place")
	s.all.erase(p.current())
	s.changed.emit()
	await t.process_frame
	t.eq(p.current().title, "Copper Comet", "without its game the player is on the last one")
	s.all.clear()
	s.changed.emit()
	await t.process_frame
	t.eq([p.current(), p._none.visible, p.hints().any(func(h: Array) -> bool: return h[0] in ["accept", "options"])], [null, true, false], "an empty list says so and offers nothing")
	for a: String in ["accept", "options", "smaller", "bigger", "page_left", "back"]:
		p.press(a)
	p.free()
	art.free()
	GamesPage.last.clear()


func long() -> void:
	var all: Array[Game] = []
	for i in 6000:
		all.append(_game("Comet %04d" % i, "snes", i))
	var art := Art.new()
	t.root.add_child(art)
	var s := Shelf.new(all)
	var p := _open(s, art)
	t.eq(p._list.strip.get_child_count() < 20, true, "of 6000 games only those in sight are there")
	p.move(Vector2i.RIGHT)
	p._list.go(5999, false)
	t.eq([p._list.strip.get_child_count() < 20, p._list.in_sight().has(5999), p._list.in_sight().has(0)], [true, true, false], "at the end too")
	Pad.repeats = true
	p._list.go(0, false)
	for i in 70:
		p.move(Vector2i.DOWN)
	Pad.repeats = false
	t.eq(p._list.at > 200, true, "holding down gets faster")
	p.free()
	art.free()
	GamesPage.last.clear()
