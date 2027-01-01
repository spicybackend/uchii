extends RefCounted
## Checks for what the home screen and settings make of ROMs and emulators.

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-library"


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	library()
	page()
	long_names()
	shapes()
	glide()
	rolling()
	own()
	finding()
	choosing()
	paths()
	plays()
	t.wipe(base)


func rom(system: String, title: String) -> Game:
	var g := Game.new()
	g.store = "rom"
	g.system = system
	g.id = system + "-" + title.md5_text().left(16)
	g.title = title
	g.path = "/roms/%s/%s.x" % [system, title]
	return g


func filled(games: Array) -> RomLibrary:
	var l := RomLibrary.new()
	var s := RomScan.new()
	s.games.assign(games)
	l.plays = RomPlays.new(base + "/none.json")
	l._looked(s, Bios.list(), {}, {"retroarch": {"kind": "program", "at": "/x"}, "pcsx2": {"kind": "program", "at": "/y"}})
	return l


func library() -> void:
	# This computer may have a PCSX2 that somebody set up.
	Prefs.write("emulators/settings", {"retroarch": "ours", "pcsx2": "ours"})
	var l := filled([rom("snes", "B"), rom("snes", "a"), rom("ps2", "C"), rom("switch", "D"), rom("psp", "E"), rom("saturn", "F")])
	t.eq(l.of("snes").map(func(g: Game) -> String: return g.title), ["a", "B"], "by name")
	t.eq(l.tiles().map(func(g: Game) -> String: return "%s %d" % [g.key(), g.count]), ["system:snes 2", "system:ps2 1", "system:psp 1", "system:saturn 1"], "one tile for each system that something can start")
	t.eq(["snes", "ps2", "switch", "psp", "saturn"].map(func(s: String) -> String: return l.state_of(s)[0]), ["ready", "bios", "own", "emulator", "some"], "what each system misses")
	var a := l.of("snes")[0]
	l.pin(a, true)
	l.pin(a, true)
	t.eq([l.is_pinned(a), l.tiles().size(), l.tiles()[-1].title], [true, 5, "a"], "a pinned game has a tile, once")
	l.pin(a, false)
	t.eq([l.is_pinned(a), l.tiles().size()], [false, 4], "and can be taken off")
	var id := OwnEmulators.add("Mine", "program", "/opt/mine", "switch")
	t.eq([l.tiles().size(), l.state_of("switch")[0]], [5, "emulator"], "a system with an added emulator gets a tile")
	l.installed[id] = {"kind": "program", "at": "/opt/mine"}
	t.eq(l.state_of("switch"), ["ready", "Ready"], "and is ready once that is there")
	OwnEmulators.remove(id)
	l.free()
	Prefs.write("emulators/settings", {})
	# New tiles go after the last one.
	var places := HomePlaces.new()
	places.keep(2, {"steam:1": Vector2i(3, 0), "system:snes": Vector2i(0, 0)})
	var spots := HomeLayout.arrange(["system:psp", "system:snes", "steam:1"] as Array[String], [] as Array[HomeWidget], 2, 6, places.of(2))
	t.eq([spots.find(HomeLayout.GAME, 0).rect.position, spots.find(HomeLayout.GAME, 1).rect.position], [Vector2i(3, 1), Vector2i(0, 0)], "a new system goes after the last tile")
	var tiles: Array[Game] = []
	for name: String in ["snes", "gc"]:
		var g := Game.new()
		g.store = "system"
		g.id = name
		g.title = RomSystems.name_of(name)
		tiles.append(g)
	t.eq(GameSearch.find(tiles, "snes").map(func(g: Game) -> String: return g.id), ["snes"], "a system is found by its short name")


func long_names() -> void:
	var games := []
	for part in ["Mask of the Longest Night", "Song of the Longest Day"]:
		games.append(rom("n64", "The Legend of Somebody Very Far Away - " + part))
	var l := filled(games)
	var art := Art.new()
	var p := RomPage.new("n64", l, art)
	t.root.add_child(p)
	p.size = Vector2(1280, 800)
	p.refresh()
	for i: int in p._cells:
		var name_: Label = p._cells[i].get_node("Name")
		t.eq([name_.size.x <= p._tile.x, name_.get_minimum_size().x <= p._tile.x], [true, true], "a long name stays under its own cover")
		var made_up: Label = p._cells[i].get_node("Back").get_children().filter(func(n: Node) -> bool: return n is Label)[0]
		t.eq(Rect2(Vector2.ZERO, p._tile).encloses(made_up.get_rect()), true, "and on a made-up one")
	p.free()
	art.free()


func page() -> void:
	var games := []
	for i in 3000:
		games.append(rom("snes", "%s game %04d" % ["ABC"[i % 3], i]))
	var l := filled(games)
	var art := Art.new()
	var p := RomPage.new("snes", l, art, l.of("snes")[40].key())
	t.root.add_child(p)
	p.size = Vector2(1280, 800)
	p.refresh()
	t.eq([p.current().title, p._cells.size() < 40], [l.of("snes")[40].title, true], "opens at a game, with only what is on screen")
	p.press("page_right")
	t.eq(p.current().title, "B game 0001", "on to the next letter")
	p.press("page_right")
	p.press("page_left")
	t.eq(p.current().title, "B game 0001", "and back to where it starts")
	p._go(2999)
	p.move(Vector2i.DOWN)
	p.move(Vector2i.RIGHT)
	t.eq(p._at, 2999, "stops at the end")
	var at := Time.get_ticks_usec()
	for i in 200:
		p._set_scroll(i * 60.0)
	print("a step of a page with 3000 games: %d us" % ((Time.get_ticks_usec() - at) / 200))
	p.free()
	at = Time.get_ticks_msec()
	GameSearch.find(l.roms, "game 12")
	print("a search in 3000 games: %d ms" % (Time.get_ticks_msec() - at))
	l.free()
	art.free()


## Makes a cover in the folder where fetched ones are kept.
func cover(g: Game, px: Vector2i) -> void:
	t.put("user://made/%s.webp" % g.id, "")
	var i := Image.create_empty(px.x, px.y, false, Image.FORMAT_RGB8)
	i.save_webp("user://made/%s.webp" % g.id, px.x % 2 == 0)
	g.cover = "user://made/%s.webp" % g.id


func shapes() -> void:
	t.eq(RomSystems.ALL.keys().filter(func(id: String) -> bool: return not CoverShape.BOX.has(id)), [], "every system has a shape")
	var games := []
	for i in 40:
		games.append(rom("n64", "Game %02d" % i))
	var l := filled(games)
	var of := l.of("n64")
	var art := Art.new()
	var p := RomPage.new("n64", l, art)
	t.root.add_child(p)
	p.size = Vector2(1280, 800)
	p.refresh()
	t.eq([p._tile.x == p._tile.y, p.hints()[2][1]], [true, "Whole covers"], "square at first")
	p.move(Vector2i.RIGHT)
	p.press("smaller")
	t.eq([CoverShape.is_whole("n64"), CoverShape.is_whole("snes"), p._at, p.hints()[2][1]], [true, false, 1, "Square covers"], "for this system only, and on the same game")
	t.eq(absf(p._tile.x / p._tile.y - 1.4) < 0.02, true, "wider than tall, like the box")
	t.eq(p._box(p._cols - 1).end.x <= 1280 - RomPage.EDGE, true, "still inside the screen")

	# A tall box among the wide ones stands in the middle, on its name.
	var tall := Image.create_empty(70, 100, false, Image.FORMAT_RGB8)
	art._have["whole/" + of[1].key()] = ImageTexture.create_from_image(tall)
	of[1].cover = "x.webp"
	p.refresh()
	var place := p._box(1)
	var pic := p._pic_box(1)
	t.eq([pic.size.y, pic.end.y, absf(pic.get_center().x - place.get_center().x) <= 1.0, absf(pic.size.x / pic.size.y - 0.7) < 0.02], [place.size.y, place.end.y, true, true], "a box of another shape is whole too")
	t.eq(Rect2(p._ring.position, p._ring.size), pic.grow(RomPage.RING), "the ring is round the picture")
	p.press("bigger")
	t.eq([CoverShape.is_whole("n64"), p._tile.x == p._tile.y], [false, true], "and back")

	t.eq([CoverShape.of("n64", of), CoverShape.of("psp", of), CoverShape.of("nope", of)], [1.4, 0.58, 1.0], "without covers it goes by the system")
	for i in 5:
		cover(of[i], Vector2i(140 + i % 2, 200))
	t.eq([CoverShape.size_of(of[0].cover), CoverShape.size_of(of[1].cover)], [Vector2i(140, 200), Vector2i(141, 200)], "the size of a picture, packed either way")
	t.eq(absf(CoverShape.of("n64", of) - 0.7) < 0.01, true, "with some it goes by them")
	t.eq(CoverShape.size_of("user://settings.cfg"), Vector2i.ZERO, "what is no picture has no size")
	p.free()
	l.free()
	art.free()


## A finger throws the list, but only one that is still moving.
func glide() -> void:
	var g := Glide.new()
	g.catch_at(500, 0.0)
	for i in 10:
		g.follow(500 - i * 16, i * 0.016)
	t.eq([g.let_go(0.150), roundi(g.speed / 100.0)], [true, 10], "as fast as the finger, the other way")
	var gone := 0.0
	var frames := 0
	while g.speed != 0.0 and frames < 1000:
		gone += g.step(1.0 / 60)
		frames += 1
	t.eq([gone > 200 and gone < 320, frames > 40 and frames < 90], [true, true], "it rolls on for about a second")
	g.catch_at(0, 0.0)
	g.follow(300, 0.05)
	t.eq([g.let_go(0.3), g.speed], [false, 0.0], "not after a rest")
	g.catch_at(0, 0.0)
	t.eq(g.let_go(0.02), false, "a tap throws nothing")
	g.follow(0, 0.0)
	g.follow(9000, 0.01)
	g.let_go(0.012)
	t.eq([g.speed, g.catch_at(0, 0.1), g.speed], [-Glide.FASTEST, true, 0.0], "never too fast, and a finger stops it")


func finger(on: Control, at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.device = InputEvent.DEVICE_ID_EMULATION
	e.button_index = button
	e.pressed = down
	e.position = at
	touch(on, e)


func touch(on: Control, e: InputEvent) -> void:
	if on is PocketGrid:
		on._gui_input(e)
	else:
		on._touch(e)


## The home screen and a page roll on after a flick, and after nothing else.
func rolling() -> void:
	var games: Array[Game] = []
	for i in 60:
		games.append(rom("snes", "Game %02d" % i))
	var l := filled(games)
	var art := Art.new()
	var home := PocketGrid.new(art)
	home.games = games
	var p := RomPage.new("snes", l, art)
	for on: Control in [home, p]:
		t.root.add_child(on)
		on.size = Vector2(1280, 800)
	home.rebuild()
	p.refresh()
	for on: Control in [home, p]:
		var way := Vector2.LEFT if on == home else Vector2.UP
		var name_ := "home" if on == home else "page"
		var at := Vector2(700, 500)
		finger(on, at, true)
		for i in 8:
			var e := InputEventMouseMotion.new()
			e.device = InputEvent.DEVICE_ID_EMULATION
			e.relative = way * 20
			at += e.relative
			e.position = at
			touch(on, e)
			OS.delay_msec(4)
		finger(on, at, false)
		var let_go_at: float = on._scroll
		on._process(0.016)
		t.eq([on.is_processing(), on._scroll > let_go_at], [true, true], name_ + ": rolls on after a flick")
		var chosen: Variant = on._cell if on == home else on._at
		finger(on, at, true)
		finger(on, at, false)
		t.eq([on._glide.speed, on._cell if on == home else on._at], [0.0, chosen], name_ + ": a touch stops it and chooses nothing")
		# Over a game that is not chosen: across the way the list goes.
		var across := InputEventMouseMotion.new()
		across.device = InputEvent.DEVICE_ID_EMULATION
		across.relative = Vector2(absf(way.y), absf(way.x)) * 40
		var before: float = on._scroll
		finger(on, at, true)
		across.position = at + across.relative
		touch(on, across)
		t.eq(on._press.is_stopped(), true, name_ + ": a finger that moves the other way is not one that rests")
		finger(on, across.position, false)
		t.eq([on._cell if on == home else on._at, on._scroll], [chosen, before], name_ + ": nor one that taps")
		finger(on, at, true, MOUSE_BUTTON_WHEEL_DOWN)
		on.move(Vector2i.RIGHT)
		t.eq(on._glide.speed, 0.0, name_ + ": the wheel and the D-pad do not roll on")
		on.free()
	l.free()
	art.free()


func own() -> void:
	for pair: Array in [["{game}", ["/r/a b.x"]], ["-f -g {game}", ["-f", "-g", "/r/a b.x"]], ["--rom={game} -q", ["--rom=/r/a b.x", "-q"]], ["-f", ["-f", "/r/a b.x"]],
		["\"two words\" '' {game}", ["two words", "", "/r/a b.x"]], ["", ["/r/a b.x"]], ["$(rm x); `y` {game}", ["$(rm", "x);", "`y`", "/r/a b.x"]]]:
		t.eq(Array(OwnEmulators.arguments(pair[0], "/r/a b.x")), pair[1], "arguments of " + pair[0])
	Prefs.write("emulators/own", [{"id": "own-1"}, "x", {"id": "own-2", "name": "n", "kind": "program", "at": "/a", "system": "nope", "command": "c"}])
	t.eq(OwnEmulators.all().size(), 0, "nonsense in the settings is left out")
	var id := OwnEmulators.add("A", "program", "/a", "gba")
	OwnEmulators.change(id, "command", "-x {game}")
	t.eq([OwnEmulators.of(id).command, Emulators.choices("gba")[0]], ["-x {game}", id], "changed, and first in line")
	OwnEmulators.remove(id)


func finding() -> void:
	if WindowsEmulators.is_here():
		return
	var was := {}
	for k: String in ["HOME", "PATH", "FLATPAK_USER_DIR"]:
		was[k] = OS.get_environment(k)
	OS.set_environment("HOME", base)
	OS.set_environment("PATH", base + "/bin:" + base + "/flatpak/exports/bin")
	OS.set_environment("FLATPAK_USER_DIR", base + "/flatpak")
	t.put(base + "/bin/retroarch", "")
	t.put(base + "/flatpak/exports/bin/org.ppsspp.PPSSPP", "")
	t.put(base + "/flatpak/app/org.ppsspp.PPSSPP/current/active/metadata", "")
	t.put(base + "/flatpak/app/info.cemu.Cemu/gone", "")
	t.put(base + "/Applications/PCSX2-v2.8.2-linux.AppImage", "")
	var f := Emulators.find()
	f.erase("dolphin")
	t.eq(f, {"retroarch": {"kind": "program", "at": base + "/bin/retroarch"}, "ppsspp": {"kind": "flatpak", "at": "org.ppsspp.PPSSPP"}, "pcsx2": {"kind": "image", "at": base + "/Applications/PCSX2-v2.8.2-linux.AppImage"}}, "on PATH, as a Flatpak and as an AppImage")
	t.eq(Emulators.uses_ours("ppsspp"), true, "a new emulator starts with Uchii's settings")
	t.put(base + "/.var/app/org.ppsspp.PPSSPP/config/ppsspp/PSP/SYSTEM/ppsspp.ini", "")
	t.eq(Emulators.uses_ours("ppsspp"), false, "one that was used before with the player's")
	Emulators.use_ours("ppsspp", true)
	t.eq(Emulators.uses_ours("ppsspp"), true, "until they choose")
	Prefs.write("emulators/settings", {})
	for k: String in was:
		OS.set_environment(k, was[k])


func choosing() -> void:
	var g := rom("snes", "x")
	var here := {"retroarch": {}}
	t.eq([Emulators.choice_for(g, here), Emulators.choice_for(g, {})], ["ra:snes9x", ""], "the first that is here")
	Emulators.choose("for_system", "snes", "ra:bsnes")
	t.eq(Emulators.choice_for(g, here), "ra:bsnes", "chosen for the system")
	Emulators.choose("for_game", g.key(), "ra:snes9x")
	t.eq(Emulators.choice_for(g, here), "ra:snes9x", "chosen for the game")
	Emulators.choose("for_game", g.key(), "own-9")
	t.eq(Emulators.choice_for(g, here), "ra:bsnes", "one that is gone is passed over")
	Emulators.choose("for_game", g.key(), "")
	Emulators.choose("for_system", "snes", "")
	t.eq([Prefs.read("emulators/for_game"), Prefs.read("emulators/for_system")], [{}, {}], "back to the usual one")
	for id: String in RomSystems.ALL:
		t.eq(RomSystems.ALL[id].run.all(func(c: String) -> bool: return Emulators.ALL.has(Emulators.program_of(c)) and (not c.begins_with("ra:") or Emulators.CORES.has(c.trim_prefix("ra:")))), true, id + ": only emulators we know")


func paths() -> void:
	t.eq(RomPlaces.short(RomPlaces.home() + "/Emulation/roms"), "Home > Emulation > roms", "from the home folder on")
	t.eq(RomPlaces.short("/mnt/games/roms"), "games > roms", "from the drive on")
	t.eq(RomPlaces.short("/mnt/a very long name of a drive/with folders/roms", 24), "… > with folders > roms", "the end of a long one")


func plays() -> void:
	DirAccess.make_dir_recursive_absolute(base)
	var p := RomPlays.new(base + "/plays.json")
	var g := rom("snes", "Sea Tale")
	p.add(g, 4, 1000)
	p.add(g, 90, 2000)
	p.add(g, 45, 3000)
	var again := rom("snes", "Sea Tale")
	RomPlays.new(base + "/plays.json").dress([again] as Array[Game])
	t.eq([again.minutes, again.last_played], [2, 3000], "seconds add up, a few are no play")
	t.put(base + "/plays.json", "{ cut")
	RomPlays.new(base + "/plays.json").dress([g] as Array[Game])
	t.eq(g.minutes, 0, "a broken file")
	var log := PlayLog.new(base + "/log.json")
	log.note([g, rom("snes", "Never")] as Array[Game], 100000, 0)
	t.eq(log._seen, {}, "games never played are not noted")
	g.minutes = 12
	g.last_played = 100000
	log.note([g] as Array[Game], 100000, 0)
	t.eq(log.last_days(1, 100000, 0), [12] as Array[int], "the first minutes of a ROM count for today")
