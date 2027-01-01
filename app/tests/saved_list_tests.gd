extends "res://tests/saves_tests.gd"
## Checks for the list of saves: what each row says in each case, that this is
## what a sync would then do, and that looking changes nothing.

var some: Array[Game] = []
var page: GamesPage
var shelf: SavedShelf
var art: Art


func run() -> void:
	if not _start("60"):
		t.eq(false, true, "the stand-in starts")
		return
	_clean()
	Prefs.write("emulators/settings", {"retroarch": "ours"})
	reading()
	standing()
	Prefs.write(RommSaves.KEEP, true)
	Prefs.write(RommSaves.STATES, true)
	api = RommApi.new()
	t.root.add_child(api)
	other = await _with_rights("another-device", "Uchii on Legion Go")
	mine = await _with_rights("this-device", "Uchii")
	_use(mine)
	DirAccess.remove_absolute(LIST)
	l = _start_library()
	await _over(l)
	roms = RomLibrary.new()
	roms.installed = {"retroarch": {"kind": "program", "at": "/bin/true"}, "pcsx2": {"kind": "program", "at": "/bin/true"}}
	art = Art.new()
	t.root.add_child(art)
	await _put_games()
	s = _new_saves()
	await asking()
	await every_state()
	await server_away()
	await nonsense()
	await details()
	await while_playing()
	await without_server()
	s.free()
	art.free()
	roms.free()
	l.forget()
	l.free()
	api.free()
	Accounts.forget("romm")
	for key: String in [RommSaves.KEEP, RommSaves.STATES, RommSaves.LEFT_OUT, "emulators/settings"]:
		Prefs.remove(key)
	_clean()
	GamesPage.last.clear()
	OS.kill(server.pid)


func _clean() -> void:
	Rules.clean()
	for system: String in ["nds", "ps2", "psp"]:
		t.wipe(ProjectSettings.globalize_path("user://saves/" + system))
	if FileAccess.file_exists(KeptState.NOTES):
		DirAccess.remove_absolute(KeptState.NOTES)


## Eight of the server's SNES games, here under the same names.
func _put_games() -> void:
	for r: Dictionary in l._list.games.values():
		if r.system == "snes" and not r.folder and some.size() < 8:
			var o := Rules.game("/roms/snes/" + r.name)
			o.title = r.title
			some.append(o)
			l._here[r.id] = o.key()
	var strange := Rules.game("/roms/snes/Not There.sfc")
	strange.title = "Not There"
	some.append(strange)
	roms._by_system = {"snes": some}
	roms.roms = some
	l._local = some.map(func(o: Game) -> Array: return ["snes", o.path, o.key()])
	l._here = l._here.duplicate()
	for system: String in l._missing:
		l._missing[system] = l._missing[system].filter(func(o: RommGame) -> bool: return not l._here.has(o.number))


func _open() -> void:
	GamesPage.last.clear()
	shelf = SavedShelf.new(roms, l, s, t.root)
	page = GamesPage.new(shelf, art)
	page.size = Vector2(1280, 720)
	t.root.add_child(page)


func _settled() -> bool:
	return shelf.is_ready() and shelf._coming.is_empty() and shelf._queue.is_empty() and shelf._soon.is_stopped() and not page._is_stale and not shelf.ask.is_busy() and shelf._entries.values().all(func(e: SavedShelf.Entry) -> bool: return e.is_marked)


func _shut() -> void:
	page.free()
	page = null
	shelf = null


func _how(o: Game) -> String:
	return shelf.entry(o).how if shelf.entry(o) else ""


## `{ file: MD5 and time }` of everything about saves.
func _files() -> Dictionary:
	var out := {}
	var todo := ["user://saves", "user://earlier", "user://romm"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for f in DirAccess.get_files_at(dir):
			out[dir + "/" + f] = [FileAccess.get_md5(dir + "/" + f), FileAccess.get_modified_time(dir + "/" + f)]
		for d in DirAccess.get_directories_at(dir):
			out[dir + "/" + d + "/"] = []
			todo.append(dir + "/" + d)
	for f: String in [KeptState.NOTES, RomResume.NOTES]:
		if FileAccess.file_exists(f):
			out[f] = [FileAccess.get_md5(f), FileAccess.get_modified_time(f)]
	return out


# ---- what is here


func reading() -> void:
	var moon := Rules.game()
	var dots := Rules.game("/roms/snes/Moon.v2.sfc")
	var twice := Rules.game("/roms/snes/Moon.smc")
	var blank := Rules.game("/roms/snes/Opened.sfc")
	var none := Rules.game("/roms/snes/Never.sfc")
	SafeFile.write(DIR_("snes") + "/Moon.srm", Rules.bytes("one"))
	SafeFile.write(DIR_("snes") + "/Moon.v2.srm", Rules.bytes("other", 90))
	var nothing := PackedByteArray()
	nothing.resize(64)
	SafeFile.write(DIR_("snes") + "/Opened.srm", nothing)
	for f: String in ["Moon.state", "Moon.state3", "Moon.state3.png", "Moon.state.auto", "Moon.state999", "Moon.state1.entry", "Moon.v2.state5"]:
		SafeFile.write("user://saves/snes/states/" + f, Rules.bytes("s"))
	SafeFile.write("user://saves/snes/closed/Never.state", Rules.bytes("left"))
	SaveShelf.keep("snes", "Moon", {"srm": Rules.bytes("old")}, {}, "", 5)
	var got: Dictionary = SavesHere.read([moon, dots, blank, none])
	var one: SavesHere.One = got.here[moon.key()]
	t.eq([one.size, one.word, one.slots.map(func(n: Array) -> int: return n[0]), one.earlier, one.is_shared], [150, SaveUnit.md5(Rules.bytes("one")), [0, 3], 1, false], "the save, the slots that are used and the earlier ones, and nothing that is none of these")
	t.eq([got.here[dots.key()].size, got.here[dots.key()].slots.size()], [450, 1], "a name with dots is a game of its own")
	t.eq([got.here.has(blank.key()), got.here[none.key()].size, got.here[none.key()].closed_size], [false, 0, 200], "an empty file is no save, a kept place is something")
	t.eq(SavesHere.read([moon, twice]).here[moon.key()].is_shared, true, "two games of one name share it, and that is said")
	# A Nintendo DS game keeps its save under its name, a PSP game does not.
	var ds := Rules.game("/roms/nds/Star.nds")
	ds.system = "nds"
	var two := Rules.game("/roms/nds/Star.2.nds")
	two.system = "nds"
	two.id = "two"
	SafeFile.write(DIR_("nds") + "/Star.sav", Rules.bytes("ds"))
	SafeFile.write(DIR_("nds") + "/Star.2.sav", Rules.bytes("second"))
	SafeFile.write("user://saves/nds/states/Star.ml4", Rules.bytes("s"))
	var psp := Rules.game("/roms/psp/Sun.iso")
	psp.system = "psp"
	SafeFile.write("user://saves/psp/SAVEDATA/ULUS12345/DATA.BIN", Rules.bytes("x"))
	got = SavesHere.read([ds, two, psp])
	t.eq([got.here[ds.key()].size, got.here[ds.key()].slots[0][0], got.here[two.key()].size], [100, 4, 300], "a DS game by its name")
	t.eq([got.here.has(psp.key()), got.together], [false, {"psp": true}], "of saves that are kept together it says only that there are some")
	var disc := Rules.game("/roms/ps2/Star.iso")
	disc.system = "ps2"
	SafeFile.write("user://saves/ps2/states/SLES-12345 (0123ABCD).03.p2s", Rules.bytes("s"))
	SafeFile.write("user://saves/ps2/states/SLES-99999 (0123ABCD).01.p2s", Rules.bytes("s"))
	t.eq([SavesHere.read([disc]).here, SavesHere.read([disc]).together], [{}, {}], "a state of a disc nobody knows is of no game")
	KeptState.change(func(all: Dictionary) -> void: all.games[disc.key()] = {"now": {"disc": "SLES-12345 (0123ABCD)", "fits": "yes"}})
	t.eq(SavesHere.read([disc]).here[disc.key()].slots.map(func(n: Array) -> int: return n[0]), [3], "once it is known, those are the game's")
	_clean()


func DIR_(system: String) -> String:
	return "user://saves/%s/saves" % system


# ---- the rules


func _channel(save: String, id := 5, core := "snes9x", at := 1000) -> SaveChannel:
	var c := SaveChannel.new()
	c.id = "c"
	c.label = "default"
	c.file = 1
	if save != "":
		c.now = SaveSnap.new()
		c.now.id = id
		c.now.at = at
		c.now.save_id = 1
		c.now.save_name = "x.srm"
		c.now.save_size = 9
		c.now.save_hash = save
		c.now.shape = "SINGLE"
		c.now.format = "native"
		c.now.core = core
	return c


func standing() -> void:
	var none := SaveNotes.EMPTY
	var met := none.duplicate(true)
	met.merge({"channel": "c", "id": 5, "was": ["a", ""]}, true)
	var waits := met.duplicate(true)
	waits.waits = true
	var asks := met.duplicate(true)
	asks.ask = {"id": 6}
	var tried := none.duplicate(true)
	tried.tried = ["b", ""]
	for one: Array in [
		# note, save here, what is there, how
		[none, "", [], SaveStanding.NONE, "nothing at all"],
		[none, "a", [], SaveStanding.HERE, "only here"],
		[none, "a", [_channel("")], SaveStanding.HERE, "an empty channel has no save"],
		[none, "", [_channel("a")], SaveStanding.THERE, "only there"],
		[none, "a", [_channel("a")], SaveStanding.SAME, "the same for the first time"],
		[none, "a", [_channel("b")], SaveStanding.ASK, "different for the first time"],
		[met, "a", [_channel("a")], SaveStanding.SAME, "nothing happened"],
		[met, "b", [_channel("a")], SaveStanding.NEWER_HERE, "changed here"],
		[waits, "b", [_channel("a")], SaveStanding.WAITS, "and it has to be sent"],
		[waits, "a", [_channel("a")], SaveStanding.SAME, "waiting for nothing"],
		[met, "a", [_channel("b", 6)], SaveStanding.NEWER_THERE, "changed there"],
		[met, "c", [_channel("b", 6)], SaveStanding.ASK, "changed on both"],
		[asks, "a", [_channel("b", 6)], SaveStanding.ASK, "the question stays until it is answered"],
		[met, "a", [], SaveStanding.HERE, "deleted there"],
		[tried, "c", [_channel("b", 6)], SaveStanding.NEWER_HERE, "what we sent had arrived"],
		[none, "a", [_channel("b", 6, "mgba")], SaveStanding.HERE, "another kind of emulator, beside ours"],
		[none, "", [_channel("b", 6, "mgba")], SaveStanding.THERE, "another kind of emulator, only there"],
	]:
		var before: String = str(one[0])
		var got := SaveStanding.live(one[0], [one[1], ""], one[2], "snes", "snes9x", true)
		t.eq([got[0], str(one[0]) == before], [one[3], true], "how it stands: " + one[4])
	t.eq(SaveStanding.live(none, ["a", ""], [_channel("b", 6, "mgba")], "snes", "snes9x", true)[2], true, "and that is said")
	t.eq([SaveStanding.remembered(met, ["a", ""])[1], SaveStanding.remembered(met, ["b", ""])[1], SaveStanding.remembered(met, ["", ""])[1], SaveStanding.remembered(none, ["a", ""])[1]], ["On both last time", "Changed here since", "On your server last time", "Not checked yet"], "without an answer nothing sounds as if it was just checked")
	t.eq([met, asks].map(func(n: Dictionary) -> String: return SaveStanding.remembered(n, ["a", ""])[0]), [SaveStanding.LATER, SaveStanding.ASK], "but a question is one")
	t.eq(SaveStanding.NAMES.keys().all(func(how: String) -> bool: return SaveStanding.ICONS.has(how)), true, "each has its sign")
	var a := SavesAsk.Answer.new()
	a.at = 5000
	a.at_there = 9000
	t.eq(SaveStanding.made(_channel("a", 5, "snes9x", 8900).now, a), 4900, "the clock of the server may be another one")
	a.at_there = 0
	t.eq(SaveStanding.made(_channel("a").now, a), 0, "or not known")


# ---- asking


func _ask_all(a: SavesAsk, files: Array) -> void:
	a.want(files)
	await _until(func() -> bool: return not a.is_busy(), "all is answered")


func asking() -> void:
	var a := SavesAsk.new()
	t.root.add_child(a)
	var files: Array = l._list.games.values().map(func(r: Dictionary) -> int: return r.files[0][0])
	await _demo("forget=1")
	await _ask_all(a, files)
	var asked: Array = (await _demo()).asked
	t.eq([asked.size(), a.answers.size() == files.size(), a.problem], [ceili(files.size() / 50.0), true, ""], "fifty games in one question")
	t.eq(asked.all(func(q: Dictionary) -> bool: return q.method == "GET"), true, "and it only asks")
	# One that the server does not know spoils only its own answer.
	a.answers.clear()
	await _ask_all(a, files.slice(0, 20) + [999999])
	t.eq([a.answers[999999].how, a.answers.values().filter(func(x: SavesAsk.Answer) -> bool: return x.how == "ok").size(), a.problem], ["gone", 20, ""], "a game that is gone spoils no other")
	a.answers.clear()
	await _demo("odd=1&forget=1")
	await _ask_all(a, files)
	t.eq([a.problem, a.answers.values().any(func(x: SavesAsk.Answer) -> bool: return x.how == "ok"), (await _demo()).asked.size() < 20], ["broken", false, true], "a server that says odd things is not asked for ever, and has not said that there is no save")
	await _demo("odd=0")
	a.answers.clear()
	OS.set_environment("UCHII_ROMM", "http://127.0.0.1:1")
	await _ask_all(a, files)
	t.eq([a.problem, a.answers], ["offline", {}], "without an answer nothing is known")
	OS.set_environment("UCHII_ROMM", "")
	# Stopped in the middle, then asked again.
	a.want(files)
	a.stop()
	await _ask_all(a, files.slice(0, 3))
	t.eq([a.answers.size(), a.problem], [3, ""], "one that was stopped can ask again")
	a.free()


# ---- the list


## A game for each state, made as it would come about.
func every_state() -> void:
	await _demo("wipe=1")
	for i in 7:
		g = some[i]
		if i in [0, 3, 4, 5]:
			_play("first %d" % i, "state" if i == 0 else "")
			await _close()
		if i in [1, 5]:
			_play("only here" if i == 1 else "mine")
		if i in [2, 4, 5]:
			await _other_plays("theirs %d" % i, "their state" if i == 4 else "")
	# The fourth was played on and not sent.
	g = some[3]
	_play("later")
	# This one's save cannot be there.
	g = some[8]
	_play("strange")
	# One that is only on the server, the game too.
	var away: RommGame = l._missing.snes[0]
	some.append(Rules.game("/roms/snes/" + away.name_there))
	l._here[away.number] = some[9].key()
	g = some[9]
	s._index = SaveIndex.new(l)
	await _other_plays("far away")
	l._here.erase(away.number)
	some.pop_back()
	s._index = SaveIndex.new(l)
	await _demo("forget=1")
	var before := _files()
	var there := JSON.stringify((await _saves()).channels)
	_open()
	t.eq([shelf.is_ready(), page._none.text], [false, "One moment"], "it reads on a worker")
	await _until(_settled, "all is compared")
	var how := some.slice(0, 9).map(_how)
	t.eq(how, [SaveStanding.SAME, SaveStanding.HERE, SaveStanding.THERE, SaveStanding.NEWER_HERE, SaveStanding.NEWER_THERE, SaveStanding.ASK, "", "", SaveStanding.NOT_KEPT], "each game says how its save stands")
	t.eq([_how(away), shelf.row(away, "all").below.begins_with("SNES, saved "), shelf.row(away, "all").below.ends_with(" on Legion Go")], [SaveStanding.THERE, true, true], "also one that is only on the server")
	t.eq([page.shown.size(), shelf.entry(some[6])], [8, null], "a game without a save has no row")
	shelf.entry(some[4]).here.at -= 60
	t.eq(shelf.row(some[4], "snes").below.ends_with(" on Legion Go"), true, "the time in a row is that of the newer save")
	t.eq(shelf.row(some[0], "all").note, "The same on both", "the row says it")
	t.eq(shelf.row(some[8], "snes").says.contains("Your server does not have this game"), true, "and why one is not kept there")
	t.eq(shelf.row(some[8], "snes").note, "Not sent to your server", "in words that are true as well when an older one is there")
	var filters := shelf.filters().map(func(f: Array) -> String: return f[0])
	t.eq(filters, ["all", SaveStanding.ASK, SaveStanding.NEWER_THERE, SaveStanding.NEWER_HERE, SaveStanding.SAME, SaveStanding.HERE, SaveStanding.THERE, SaveStanding.NOT_KEPT], "a filter for each that something is in")
	page.press("smaller")
	t.eq([page.shown, page.filter], [[some[5]] as Array[Game], SaveStanding.ASK], "and it shows those")
	for i in filters.size() - 1:
		page.press("smaller")
	t.eq(shelf.nothing("snes", SaveStanding.WAITS, ""), "No game here is under “Waits to be sent”", "an empty filter does not say that there are no saves")
	page.press("page_right")
	page.search(some[1].title.left(5))
	t.eq(page.shown.has(some[1]), true, "the search finds one")
	page.search("")
	shelf.look_at(some[0])
	await _until(_settled, "one is asked about again")
	_shut()
	await t.process_frame
	t.eq(_files() == before, true, "looking, searching and leaving left every file as it was")
	t.eq([JSON.stringify((await _saves()).channels) == there, (await _demo()).asked.all(func(q: Dictionary) -> bool: return q.method == "GET")], [true, true], "here and on the server")
	# A round does what the list said.
	var went := {}
	s.went.connect(func(what: String, title: String, _by: String) -> void: went[title] = what)
	s.look_at_all()
	await _until(func() -> bool: return not s._busy, "all are looked at")
	t.eq([went.get(some[1].title), went.get(some[2].title), went.get(some[3].title), went.get(some[4].title), went.has(some[0].title), s.choices().size()], ["sent", "fetched", "sent", "fetched", false, 1], "a sync then does what the list said")
	_open()
	await _until(_settled, "all is compared again")
	t.eq(range(5).map(func(i: int) -> String: return _how(some[i])), range(5).map(func(_i: int) -> String: return SaveStanding.SAME), "after it they are the same")
	t.eq([_how(some[5]), shelf.why(shelf.entry(some[5])).contains("until you choose")], [SaveStanding.ASK, true], "but for the one with a question")
	# A game without a row saves for the first time, while an answer from before
	# that is still on its way.
	await _demo("slow=1")
	shelf.ask.answers.clear()
	shelf.opened("all")
	g = some[6]
	_play("brand new")
	await _close()
	await _demo("slow=0")
	await _until(_settled, "the list follows")
	t.eq(_how(g), SaveStanding.SAME, "an answer from before a save was sent does not count")


## The page is open, with answers in it, and then the server is gone.
func server_away() -> void:
	OS.set_environment("UCHII_ROMM", "http://127.0.0.1:1")
	g = some[0]
	_play("while away")
	await _close()
	await _until(_settled, "the list follows")
	t.eq([_how(some[0]), shelf.row(some[0], "all").note], [SaveStanding.WAITS, "Waits to be sent"], "a save that could not go waits")
	shelf.ask.answers.clear()
	shelf.opened("snes")
	await _until(func() -> bool: return shelf.ask.problem != "", "no answer")
	t.eq([shelf.about("all").begins_with("Your server does not answer"), shelf.can_ask()], [true, true], "the page says that the server is away")
	shelf._notes_changed()
	await _until(func() -> bool: return shelf._coming.is_empty() and _settled(), "read again")
	t.eq([_how(some[1]), shelf.row(some[1], "all").note], [SaveStanding.LATER, "On both last time"], "what is remembered does not look as if it was just checked")
	t.eq(_how(some[5]), SaveStanding.ASK, "a question is still one")
	OS.set_environment("UCHII_ROMM", "")
	shelf.opened("all")
	await _until(_settled, "it is back")
	t.eq([_how(some[1]), shelf.ask.problem], [SaveStanding.SAME, ""], "and then it is known again")


func nonsense() -> void:
	await _demo("odd=1")
	shelf.ask.answers.clear()
	shelf._notes_changed()
	await _until(func() -> bool: return shelf.ask.problem != "" and shelf._coming.is_empty(), "odd answers")
	t.eq([_how(some[1]), shelf.entry(some[2]) != null, some.any(func(o: Game) -> bool: return _how(o) == SaveStanding.HERE)], [SaveStanding.LATER, true, false], "an answer that makes no sense never means that there is no save")
	t.eq(shelf.about("all").contains("does not understand"), true, "and the page says so")
	await _demo("odd=0")
	shelf.opened("all")
	await _until(_settled, "it is well again")


# ---- one game


func details() -> void:
	var opened := []
	var closed := [0]
	var menus := SavesMenus.new(s, func(title: String, fill: Callable, pick: Callable, _bright := false, note: Variant = "") -> void: opened.append([title, fill, pick, note]), func() -> void: closed[0] += 1, func() -> void: pass)
	var d := SaveDetails.new(shelf, menus, menus._menu, func(o: Game) -> void: opened.append(["game", o]))
	d.open(some[4])
	var rows: Array = opened[-1][1].call()
	t.eq([opened[-1][0], rows.map(func(r: Array) -> String: return r[0])], ["Saves of " + some[4].title, ["here", "closed", "there", "keep", "earlier"]], "what is here, the place that was kept, the server, and the earlier ones")
	t.eq([rows[0][3].contains(" KB"), rows[2][4].below, rows[4][3]], [true, "From Legion Go, with a save state", "1"], "how large, and from which device")
	t.eq(opened[-1][3].call().begins_with("The same on both."), true, "and how it stands")
	var before := _files()
	for id: String in ["here", "closed", "there"]:
		opened[0][2].call(id)
	t.eq([opened.size(), closed[0], _files() == before], [1, 0, true], "rows that only say something do nothing")
	opened[0][2].call("earlier")
	t.eq([opened[-1][0], _files() == before], ["Earlier saves", true], "the earlier ones open their own menu")
	d.open(some[5])
	t.eq(opened[-1][1].call()[0][0], "choose", "two saves can be chosen from")
	opened[-1][2].call("choose")
	t.eq([opened[-1][0].begins_with("Which save of"), _files() == before], [true, true], "with the question there is already")
	d.open(some[8])
	t.eq([opened[-1][1].call().map(func(r: Array) -> String: return r[3])[1], opened[-1][3].call().contains(SavesMenus.WHY.server)], ["Game is not there", true], "why one stays here")
	var away: Game = page.shown.filter(func(o: Game) -> bool: return o is RommGame)[0]
	d.open(away)
	t.eq(opened[-1][1].call().map(func(r: Array) -> String: return r[0]), ["there", "game"], "a game that is only on the server")
	opened[-1][2].call("game")
	t.eq(opened[-1], ["game", away], "leads to the game")
	t.eq(d.rows(some[7])[0][0], "none", "one that has nothing any more says so")
	menus.all()
	t.eq([opened[-1][1].call()[0][2], opened[-1][3].contains("every game")], ["Look at all saves now", true], "and one row is for all")
	await _until(_settled, "it is still")


func while_playing() -> void:
	running = true
	shelf._beat()
	await _demo("forget=1")
	shelf._is_old = true
	page.refresh()
	shelf.opened("snes")
	shelf.look_at(some[0])
	t.eq([shelf._coming, shelf.ask.is_busy(), (await _demo()).asked, shelf.about("all").contains("after the game")], [[], false, [], true], "nothing is read or asked while a game runs")
	running = false
	shelf._beat()
	await _until(func() -> bool: return shelf._coming.is_empty() and _settled(), "after it all is looked at again")
	_shut()


func without_server() -> void:
	await _demo("forget=1")
	Prefs.write(RommSaves.KEEP, false)
	_open()
	await _until(func() -> bool: return shelf.is_ready(), "it opens")
	var words := [shelf.about("all"), shelf.about("snes"), shelf.nothing("all", "all", "")]
	for o in page.shown:
		var r := shelf.row(o, "all")
		words.append_array([r.note, r.says, r.below])
	t.eq([page.shown.size(), shelf.filters().size(), shelf.for_all(3), page.hints().any(func(h: Array) -> bool: return h[0] == "options")], [8, 1, "", false], "without saves on a server there is only what is here")
	t.eq(words.any(func(w: String) -> bool: return w.to_lower().contains("server") or w.contains("RomM")), false, "and no word about a server")
	var menus := SavesMenus.new(s, func(_a: String, _b: Callable, _c: Callable, _d := false, _e: Variant = "") -> void: pass, func() -> void: pass, func() -> void: pass)
	var d := SaveDetails.new(shelf, menus, menus._menu, func(_o: Game) -> void: pass)
	t.eq([d.rows(some[4]).map(func(r: Array) -> String: return r[0]), d.note(some[4])], [["here", "closed", "earlier"], ""], "nor in a game's details")
	t.eq((await _demo()).asked, [], "and nothing was asked")
	Prefs.write("emulators/settings", {"retroarch": "own"})
	t.eq([d.note(some[4]).contains("your own settings"), shelf.about("all").contains("your own settings")], [true, true], "with the player's own settings it says that it does not know")
	Prefs.write("emulators/settings", {"retroarch": "ours"})
	_shut()
	Prefs.write(RommSaves.KEEP, true)
