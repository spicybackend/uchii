extends RefCounted
## Checks for finding new games, for a store game that does not start, and for
## answers about ROM folders. All games and stores are made up.

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-looks"
var now := 0


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	counting()
	quietly()
	await watching()
	signs()
	await starting()
	answers()
	t.wipe(base)


func _game(store: String, id: String, title: String, path := "") -> Game:
	var g := Game.new()
	g.store = store
	g.id = id
	g.title = title
	g.path = path
	g.system = "snes" if store == "rom" else ""
	return g


func counting() -> void:
	var a := Activity.new()
	a.clock = func() -> int: return now
	var l := GameLooks.new(a)
	l.has = func(_key: String) -> bool: return true
	var opened := []
	l.open = func(key: String, system: String) -> void: opened.append([key, system])
	var said := func() -> Array: return [a.look().text, a.look().more]
	var one := _game("steam", "1", "Comet")
	l.begin("stores")
	l.begin("roms")
	l.done("stores", [one] as Array[Game])
	l.done("roms", [] as Array[Game])
	t.eq([a.running.size(), a.earlier.size()], [0, 0], "the first look of a session counts nothing")
	l.ask(["stores", "roms"])
	now = 600
	t.eq(said.call(), ["Looking for games", "Steam and Epic"], "it says that it looks")
	l.done("stores", [one] as Array[Game])
	t.eq(said.call(), ["Looking for games", "Emulated games"], "and where")
	l.done("roms", [] as Array[Game])
	t.eq([said.call(), a.running.size()], [["No new games", ""], 0], "an answer also when nothing is new")
	a.see()
	var more: Array[Game] = [one, _game("steam", "2", "Moss"), _game("epic", "x", "Tide")]
	l.ask(["stores"])
	l.done("stores", more)
	t.eq([said.call(), a.earlier[0].detail], [["2 new games", ""], "Steam, Epic"], "so many are new")
	a.act(a.earlier[0])
	t.eq(opened, [["steam:2", ""]], "Show leads to the first of them")
	a.see()
	# From Heroic to Epic's own launcher.
	more[2] = _game("epic", "x", "Tide")
	more[2].by_epic = true
	l.ask(["stores", "roms"])
	l.done("stores", more)
	l.done("roms", [_game("rom", "r1", "Paper Comet", "/roms/a.iso")] as Array[Game])
	t.eq([said.call(), a.earlier[0].detail], [["One new game", "Paper Comet"], "Paper Comet, Super Nintendo"], "a single one is named, and one that moved is not new")
	a.see()
	l.ask(["roms"])
	l.done("roms", [_game("rom", "r1-other-system", "Paper Comet", "/roms/a.iso")] as Array[Game])
	t.eq(said.call()[0], "No new games", "nor is a file that is for another system now")
	a.see()
	l.ask(["roms"])
	l.done("roms", [] as Array[Game], false)
	t.eq(a.running.size(), 1, "another look follows, so it is not over")
	l.done("roms", [_game("rom", "r2", "Moss", "/roms/b.iso")] as Array[Game])
	t.eq(said.call()[0], "One new game", "then it is")
	a.see()
	now += 10000
	l.begin("stores")
	l.done("stores", more + ([_game("steam", "3", "Late")] as Array[Game]))
	t.eq(said.call(), ["One new game", "Late"], "found without being asked: that is news too")
	a.see()
	l.begin("stores")
	l.done("stores", more + ([_game("steam", "3", "Late")] as Array[Game]))
	t.eq(said.call(), ["", ""], "a look by itself that finds nothing says nothing")
	l.ask(["roms"], func() -> Array: return ["12 games for Dreamcast", "Classics"])
	l.done("roms", [] as Array[Game])
	t.eq(said.call()[0], "12 games for Dreamcast", "other words for an answer")
	a.free()


## The page is made again only when a quiet look found something.
func quietly() -> void:
	var l := RomLibrary.new()
	l.plays = RomPlays.new(base + "/plays.json")
	var log := []
	l.changed.connect(func() -> void: log.append("changed"))
	l.looked.connect(func(last: bool) -> void: log.append(last))
	var s := RomScan.new()
	s.games.assign([_game("rom", "a", "A", "/roms/a.sfc")])
	l._looked(s, [] as Array[Bios.Entry], {}, {}, [], 7)
	l._loud = false
	l._looked(s, [] as Array[Bios.Entry], {}, {}, [], 7)
	t.eq(log, ["changed", true, true], "nothing new, nothing moves")
	l._looked(s, [] as Array[Bios.Entry], {}, {}, [], 8)
	l._loud = true
	l._looked(s, [] as Array[Bios.Entry], {}, {}, [], 8)
	t.eq(log.slice(3), ["changed", true, "changed", true], "something new, or somebody waits for it")
	l.free()


func _touch(path: String, at: String) -> void:
	OS.execute("touch", ["-d", at, path])


func watching() -> void:
	if OS.get_name() != "Linux":
		return
	var roms := base + "/roms"
	t.put(roms + "/snes/Comet.sfc", "x")
	t.put(roms + "/snes/deep/Moss.sfc", "x")
	var s := RomScan.scan([roms] as Array[String], {}, base + "/seen.json")
	t.eq([s.folders.size(), LibraryWatch.fits([roms], s.folders, [roms])], [3, true], "every folder is known, and nothing changed")
	t.eq(LibraryWatch.fits([roms], s.folders, [roms, "/run/media/card/roms"]), false, "a card was put in")
	var later := base + "/card/mine"
	var without := RomScan.scan([roms, later] as Array[String], {}, base + "/seen.json")
	var fits := [LibraryWatch.fits([roms, later], without.folders, [roms, later])]
	t.put(later + "/gba/Late.gba", "x")
	fits.append(LibraryWatch.fits([roms, later], without.folders, [roms, later]))
	t.eq(fits, [true, false], "the card with a folder the player added came later")
	t.put(roms + "/snes/deep/Tide.sfc", "x")
	_touch(roms + "/snes/deep", "2031-01-01")
	t.eq(LibraryWatch.fits([roms], s.folders, [roms]), false, "a file was added")
	t.eq(s.mark() == RomScan.scan([roms] as Array[String], {}, base + "/seen.json").mark(), false, "so the look finds something else")
	var many := {}
	for i in LibraryWatch.MOST + 50:
		many["%s/none/%d" % [roms, i]] = 0
	many[roms] = int(FileAccess.get_modified_time(roms))
	var most := {}
	for f: String in many:
		most[f] = many[f]
	most[roms] = 5
	t.eq([LibraryWatch.fits([], many, []), LibraryWatch.fits([], most, [])], [true, false], "of many folders the ones highest up are asked about")
	# The stores.
	var steam := base + "/steam"
	OS.set_environment("UCHII_STEAM_DIR", steam)
	OS.set_environment("UCHII_HEROIC_DIR", base + "/heroic")
	OS.set_environment("UCHII_EPIC_DIR", base + "/epic")
	t.app(steam, 11, "Beta")
	var marks := [LibraryWatch.stores_now(), LibraryWatch.stores_now()]
	t.app(steam, 12, "Gamma")
	marks.append(LibraryWatch.stores_now())
	t.put(base + "/epic/installations.jsonl", "{}")
	marks.append(LibraryWatch.stores_now())
	t.eq([marks[0] == marks[1], marks[1] == marks[2], marks[2] == marks[3]], [true, false, false], "an installed game changes the lists")
	t.eq(GameLibrary.scan().mark == GameLibrary.scan().mark, true, "two looks at the same are the same")
	# Coming back, more than once.
	var w := LibraryWatch.new()
	t.root.add_child(w)
	var log := []
	w.stale.connect(func(stores: bool, roms_: bool) -> void: log.append([stores, roms_]))
	w.stores_seen = marks[0]
	w.may = func() -> bool: return false
	w._look()
	t.eq(w._busy, false, "not while a game runs")
	w.may = func() -> bool: return true
	w._look()
	await _until(func() -> bool: return not w._busy)
	t.eq(log, [[true, false]], "only what differs is read again")
	w.came_back()
	t.eq(w._wait.time_left > LibraryWatch.SOON + 1, true, "going to and fro does not make it look each time")
	w.stores_seen = LibraryWatch.stores_now()
	w._look()
	await _until(func() -> bool: return not w._busy)
	t.eq(log.size(), 1, "nothing new")
	await _drive_comes(w, log, roms)
	await _card_with_store_games(w, log)
	w.queue_free()
	LibraryWatch._mounts = LibraryWatch.MOUNTS
	for name_: String in ["STEAM", "HEROIC", "EPIC"]:
		OS.unset_environment("UCHII_%s_DIR" % name_)


## As on a Legion Go: Uchii looked at 14:25:16, the card came at 14:25:35.
func _drive_comes(w: LibraryWatch, log: Array, roms: String) -> void:
	var list := base + "/mounts"
	t.put(list, "22 1 0:20 / / rw - btrfs /dev/a rw\n")
	var marks := [LibraryWatch.drives(list), LibraryWatch.drives(list)]
	t.put(list, "22 1 0:20 / / rw - btrfs /dev/a rw\n99 22 179:1 / /run/media/me/546B-6466 rw - exfat /dev/b rw\n")
	marks.append(LibraryWatch.drives(list))
	t.eq([marks[0] == marks[1], marks[1] == marks[2]], [true, false], "a card was put in")
	t.put(list, "22 1 0:20 / / rw - btrfs /dev/a rw\n23 22 0:97 / /var/lib/docker/overlay2/a/merged rw - overlay overlay rw\n24 22 0:3 / /run/user/1000/doc rw - fuse.portal portal rw\n")
	t.eq(LibraryWatch.drives(list) == marks[0], true, "what containers and the system mount is no drive")
	t.eq(LibraryWatch.drives() != LibraryWatch.drives(base + "/none"), true, "the real list can be read")
	log.clear()
	w._mounts = list
	var ready_ := [[]]
	w.roms_seen = func() -> Array: return ready_[0]
	w._drives = 1
	w._ask_drives()
	t.eq([w._busy, w._drives], [false, 1], "before the first look is over it waits")
	ready_[0] = [[roms], {}]
	w.may = func() -> bool: return false
	w._ask_drives()
	t.eq([w._busy, w._drives], [false, 1], "and while a game runs")
	w.may = func() -> bool: return true
	w._ask_drives()
	await _until(func() -> bool: return not w._busy)
	t.eq([log, w._drives == marks[0]], [[[true, true]], true], "then the games on it are looked for, without anybody coming back")
	w._ask_drives()
	t.eq(w._busy, false, "once")


## Heroic's list is at home and the game on the card, so the list stays the same.
func _card_with_store_games(w: LibraryWatch, log: Array) -> void:
	log.clear()
	w.roms_seen = func() -> Array: return [RomPlaces.games(), {}]
	w.stores_seen = LibraryWatch.stores_now()
	w._ask_drives()
	t.eq(w._busy, false, "no drive came or went")
	for with_card: bool in [true, false]:
		t.put(base + "/mounts", "22 1 0:20 / / rw - btrfs /dev/a rw\n" + ("99 22 179:1 / /run/media/me/546B-6466 rw - exfat /dev/b rw\n" if with_card else ""))
		log.clear()
		w._ask_drives()
		await _until(func() -> bool: return not w._busy)
		t.eq(log, [[true, false]], "store games on it are looked for, card %s" % ("in" if with_card else "out"))
		w.stores_seen = LibraryWatch.stores_now()


func signs() -> void:
	var g := _game("steam", "77", "Comet")
	g.folder = "/games/steamapps/common/Comet"
	var none := func(_pid: int) -> String: return ""
	var seen := func(command: String, game: Game, of := none) -> bool: return StartCheck.is_seen(game, {5: {"parent": 1, "command": command}}, of, 9)
	t.eq(["/x/reaper SteamLaunch AppId=77 -- /x/run", "/x/reaper SteamLaunch AppId=778 -- /x", "steam steam://rungameid/77", "fossilize_replay /x/shadercache/77/foz", "Z:\\games\\steamapps\\common\\Comet\\a.exe", "/games/steamapps/common/Comet 2/a"].map(func(c: String) -> bool: return seen.call(c, g)), [true, false, false, true, true, false], "Steam works on this game, not only on another")
	t.eq(StartCheck.is_seen(g, {9: {"parent": 1, "command": "/games/steamapps/common/Comet/a"}}, none, 9), false, "Uchii itself does not count")
	var h := _game("epic", "Moss", "Moss")
	t.eq([seen.call("wine a.exe", h, func(_pid: int) -> String: return "Moss"), seen.call("legendary launch Moss --x", h), seen.call("heroic", h)], [true, true, false], "Heroic does")
	t.eq(StartCheck.look(h, true), "busy", "Heroic stays while it works")
	# Steam's own marks.
	var out := []
	for flags: int in [4, 6, 4 | 1048576, 4 | 64]:
		t.app(base + "/s", 77, "Comet", flags)
		g.folder = base + "/s/steamapps/common/d77"
		out.append(StartCheck.waits_for_update(g))
	t.eq(out, [false, true, true, false], "an update is not a failure")
	t.eq(["silent", "failed", "updating"].map(func(how: String) -> Array: return [StartCheck.words(g, how).title, StartCheck.words(g, how).how]), [["Comet did not start", "bad"], ["Comet did not start", "bad"], ["Comet needs an update first", "wait"]], "what the player reads")


class Try:
	var over := []
	var came := []
	var runs := true
	var code := 0
	var sign := ""
	var w := StartWatch.new()


func _try(store: String) -> Try:
	var y := Try.new()
	now = 1000
	y.w.clock = func() -> int: return now
	y.w.runs = func(_pid: int) -> bool: return y.runs
	y.w.code_of = func(_pid: int) -> int: return y.code
	y.w.look = func(_g: Game, _runs: bool) -> String: return y.sign
	# As the home screen does it.
	y.w.over.connect(func(_g: Game, how: String) -> void:
		y.over.append(how)
		y.w.stop())
	y.w.came.connect(func(g: Game) -> void: y.came.append(g.id))
	t.root.add_child(y.w)
	y.w.begin(_game(store, "7", "Comet"), 4)
	y.w._beat.stop()
	return y


func _at(y: Try, seconds: float) -> void:
	now = 1000 + int(seconds * 1000)
	y.w._tick()
	await _until(func() -> bool: return not y.w._looking)


func starting() -> void:
	var y := _try("steam")
	y.runs = false
	await _at(y, 2)
	await _at(y, 59)
	t.eq(y.over, [], "Steam passes it on and ends, which says nothing")
	await _at(y, 61)
	t.eq(y.over, ["silent"], "after a minute without a sign")
	y.sign = "busy"
	now = 1000 + 100000
	y.w.left()
	await _until(func() -> bool: return not y.w._looking)
	t.eq(y.came, ["7"], "and taken back if it comes after all")
	y.w.queue_free()
	y = _try("steam")
	y.sign = "busy"
	await _at(y, 61)
	await _at(y, 70)
	t.eq([y.over, y.w._next], [[], 1000 + 61000 + StartWatch.AGAIN], "something works on it, so it is only slow")
	y.sign = "updating"
	await _at(y, 77)
	t.eq(y.over, ["updating"], "an update is told as one")
	y.w.queue_free()
	y = _try("steam")
	y.runs = false
	y.code = 127
	await _at(y, 1)
	t.eq(y.over, [], "it may have been passed on")
	await _at(y, 7)
	t.eq(y.over, ["failed"], "a program that is not there is told soon")
	y.w.queue_free()
	y = _try("epic")
	y.sign = "busy"
	await _at(y, 61)
	await _at(y, 200)
	y.runs = false
	await _at(y, 201)
	t.eq(y.over, ["ended"], "Heroic stayed, and is gone without a game")
	y.w.queue_free()
	y = _try("steam")
	y.w.look = func(_g: Game, _runs: bool) -> String:
		OS.delay_msec(60)
		return ""
	now = 1000 + 61000
	y.w._tick()
	y.w.stop()
	for i in 20:
		await t.process_frame
		OS.delay_msec(5)
	t.eq([y.over, y.w._game], [[], null], "the player went back meanwhile: not a word")
	y.w.queue_free()


func answers() -> void:
	var before: Dictionary = Prefs.read(RomAnswers.PREF)
	var dir := base + "/answers"
	for name_: String in ["Paper Comet", "Quiet Harbour"]:
		t.put(dir + "/Classics/%s.chd" % name_, "x")
	var folder := RomPlaces.real(dir + "/Classics")
	var look := func() -> RomScan: return RomScan.scan([dir] as Array[String], RomAnswers.all(), base + "/seen2.json")
	Prefs.write(RomAnswers.PREF, {})
	var s: RomScan = look.call()
	t.eq([s.unclear.keys(), s.answered], [[folder], {}], "it asks")
	# As an older version kept it.
	Prefs.write(RomAnswers.PREF, {folder: "psx", "/gone": "none", "/odd": 5, "/older": "nothing we know"})
	s = look.call()
	t.eq([RomAnswers.all(), s.games.map(func(g: Game) -> String: return g.system), s.answered.get(folder, []).size()], [{folder: "psx", "/gone": "none"}, ["psx", "psx"], 2], "an answer from before still counts, and shows what it is about")
	var rows := RomAnswers.rows(s.answered[folder], "psx")
	t.eq([rows.filter(func(r: Array) -> bool: return r[1] == "check-circle").map(func(r: Array) -> String: return r[0]), rows[-2][0], rows[-1][0]], [["psx"], RomScan.NOTHING, RomAnswers.FORGET], "the answer of now is marked")
	t.eq(rows.any(func(r: Array) -> bool: return r[0] == "gba"), false, "and only systems that take such files are offered")
	RomAnswers.give(folder, "dreamcast")
	s = look.call()
	t.eq(s.games.map(func(g: Game) -> String: return g.system), ["dreamcast", "dreamcast"], "another answer")
	var l := RomLibrary.new()
	l.plays = RomPlays.new(base + "/plays.json")
	l._looked(s, [] as Array[Bios.Entry], {}, {})
	t.eq([RomAnswers.words(l, folder, "dreamcast")[0], RomAnswers.words(l, folder, "psx")[0]], ["2 games for Dreamcast", "No games for PlayStation"], "what came of it")
	l.free()
	RomAnswers.give(folder, RomScan.NOTHING)
	s = look.call()
	t.eq([s.games.size(), s.unclear.size(), s.answered[folder].size()], [0, 0, 2], "not games, and it can still be changed")
	RomAnswers.give(folder, RomAnswers.FORGET)
	s = look.call()
	t.eq(s.unclear.keys(), [folder], "taken back, it asks again")
	t.eq([RomAnswers.rows([], "psx").size() > 5, RomAnswers.note("/gone/Old", [])], [true, "gone > Old is not here now"], "a card that is not here can be answered for too")
	Prefs.write(RomAnswers.PREF, before)


func _until(done: Callable) -> void:
	for i in 600:
		if done.call():
			return
		await t.process_frame
		OS.delay_msec(1)
	t.eq(false, true, "it ends")
