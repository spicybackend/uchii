extends RefCounted
## Checks for what Uchii tells about its work: what needs the player, what
## happened when, what is told once, and pictures on a full drive.

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-feedback"
var now := 0


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	by_itself()
	hidden()
	entries()
	times()
	needs()
	await panel()
	trouble()
	keys()
	files()
	await full_covers()
	await steam_grid()
	installs()
	t.wipe(base)


func _activity() -> Activity:
	now = 0
	var a := Activity.new()
	a.clock = func() -> int: return now
	return a


func _said(a: Activity) -> Array:
	var l := a.look()
	return [l.mark, l.text, l.more]


func _need(id: String, act := Callable()) -> Activity.Need:
	var n := Activity.Need.new()
	n.id = id
	n.title = id
	n.does = "Answer"
	n.act = act
	return n


func by_itself() -> void:
	var a := _activity()
	a.go("x", "Getting covers", "", "1 of 4", 0.25, Callable(), Callable(), false)
	t.eq(_said(a), ["", "", ""], "nothing for a moment")
	now = 600
	t.eq(_said(a), ["ring", "", ""], "work Uchii started has a ring and no words")
	a.go("y", "Looking for games", "", "Steam", -1.0)
	now = 1200
	t.eq([_said(a), a.look().value], [["ring", "Looking for games", "Steam"], -1.0], "the words and the ring are for what the player started")
	a.end("y", "good", "No new games")
	t.eq(_said(a), ["good", "No new games", ""], "an answer also when nothing changed")
	now = 5300
	t.eq(_said(a), ["ring", "", ""], "and back to the ring")
	a.go("z", "Looking for games", "", "", -1.0)
	a.end("z", "good", "3 new games")
	t.eq(_said(a), ["good", "3 new games", ""], "a quick one has only its end")
	a.free()


## The pill cannot be seen, so its time must not run.
func hidden() -> void:
	for what: String in ["hidden", "quiet", "away"]:
		var a := _activity()
		a.set(what, true)
		a.end("x", "good", "Dolphin is ready")
		now = 60000
		t.eq(_said(a), ["", "", ""], "nothing is told while %s" % what)
		a.set(what, false)
		t.eq(_said(a), ["good", "Dolphin is ready", ""], "but afterwards")
		now += 500
		a.set(what, true)
		now += 60000
		a.set(what, false)
		t.eq(_said(a), ["good", "Dolphin is ready", ""], "what was cut short is told again")
		now += 3500
		a.set(what, true)
		a.set(what, false)
		t.eq(_said(a), ["", "", ""], "not what was nearly over")
		a.free()


func entries() -> void:
	var a := _activity()
	a.end("x", "bad", "Comet did not start", "Steam gave no answer")
	a.end("x", "bad", "Comet did not start", "Steam gave no answer")
	t.eq(a.earlier.size(), 1, "the same trouble twice is one line")
	a.forget("x")
	t.eq([a.earlier.size(), _said(a)], [0, ["", "", ""]], "and gone when it is not true any more, with its dot")
	var log := []
	var p := Activity.past("good", "3 new games")
	p.show = func() -> void: log.append("shown")
	var able := [false]
	p.can = func() -> bool: return able[0]
	a.add("new", p)
	a.act(p)
	t.eq([Activity.word(p), log], ["", []], "no action that would do nothing")
	able[0] = true
	a.act(p)
	t.eq([Activity.word(p), log, a.earlier.size()], ["Show", ["shown"], 1], "showing it leaves it in the list")
	a.see()
	a.end("quiet", "good", "Done", "", Callable(), false)
	t.eq([_said(a), a.earlier[0].title], [["", "", ""], "Done"], "what ends silently is still in the list")
	a.free()


func times() -> void:
	# 30 December 2026, 11:36 in New Zealand.
	var at := int(Time.get_unix_time_from_datetime_string("2026-12-29T22:36:00"))
	const HERE := 13 * 3600
	t.eq([0, 3600, 13 * 3600, 48 * 3600].map(func(later: int) -> String: return Activity.when(at, at + later, HERE)), ["11:36 am", "11:36 am", "Yesterday", "30 December"], "when it was")
	var p := Activity.past("good", "3 new games", "Steam")
	p.at = at
	t.eq(Activity.detail(p, at, HERE), "Steam, 11:36 am", "the time follows")
	p.detail = "There is no room."
	t.eq(Activity.detail(p, at, HERE), "There is no room. 11:36 am", "also after a sentence")
	p.detail = "Is it on?"
	t.eq(Activity.detail(p, at, HERE), "Is it on? 11:36 am", "or a question")
	p.detail = ""
	t.eq(Activity.detail(p, at + 86400, HERE), "Yesterday", "or alone")


func needs() -> void:
	var a := _activity()
	var kept := []
	a.saw.connect(func(ids: Array) -> void: kept.append(ids))
	a.need([_need("folder")] as Array[Activity.Need])
	t.eq([_said(a)[0], a.summary(), a.is_empty()], ["dot", "Needs you", false], "a question leaves a dot, without a word")
	a.see()
	t.eq([_said(a)[0], a.needs.size(), kept], ["", 1, [["folder"]]], "looking takes the dot away, not the question")
	a.need([] as Array[Activity.Need])
	t.eq(a.is_empty(), true, "the answer does")
	a.free()
	# From how things are.
	var l := RomLibrary.new()
	l.unclear = {"/roms/Classics": ["a.iso", "b.iso"], "/roms/One": ["c.iso"]}
	var asked := []
	var does := {"ask": func(path: String) -> void: asked.append(path), "ask_all": func() -> void: asked.append("all"), "fix": func(s: String) -> void: asked.append(s), "downloads": Callable()}
	var all := Needs.list(l, null, "", does)
	t.eq(all.map(func(n: Activity.Need) -> Array: return [n.title, n.detail, n.does]), [["Which system is the folder “Classics” for?", "2 games wait for your answer", "Answer"], ["Which system is the folder “One” for?", "1 game waits for your answer", "Answer"]], "each folder asks")
	all[1].act.call()
	for i in 4:
		l.unclear["/roms/%d" % i] = ["a.iso"]
	all = Needs.list(l, null, "", does)
	all[0].act.call()
	t.eq([all.size(), asked], [1, ["/roms/One", "all"]], "many are one question")
	l.unclear = {}
	Accounts.write("retro", {"user": "Ann", "key": "k"})
	Accounts.refuse("retro", true)
	all = Needs.list(l, null, "", does)
	all[0].act.call()
	t.eq([all.size(), all[0].does, asked[-1]], [1, "Fix", "retro"], "a refused key leads to its account")
	Accounts.write("retro", {"user": "Ann", "key": "k2"})
	t.eq(Needs.list(l, null, "", does).size(), 0, "a new key gets a new chance")
	Accounts.forget("retro")
	l.free()
	# Downloads that wait for the server.
	Accounts.write("romm", {"address": "http://127.0.0.1:1", "token": "x"})
	var r := RommLibrary.new(base + "/list.json")
	var d := RommDownload.new(r)
	var g := RommGame.new()
	g.system = "snes"
	g.name_there = "Comet.sfc"
	d.add(g)
	var titles := func(state: String) -> Array: return Needs.list(RomLibrary.new(), d, state, does).map(func(n: Activity.Need) -> String: return n.title)
	t.eq(titles.call("offline"), [], "a download that goes on needs nobody")
	d._wait_for_server("offline")
	t.eq([titles.call("offline"), titles.call("")], [["1 download waits"], []], "one that waits does, once the server was asked")
	d.clear()
	t.eq(titles.call("offline"), [], "and not when it is taken off")
	Accounts.forget("romm")
	d.free()
	r.free()


func panel() -> void:
	t.root.size = Vector2i(1280, 800)
	var a := _activity()
	var log := []
	a.need([_need("Which system?", func() -> void: log.append("asked"))] as Array[Activity.Need])
	a.go("x", "Getting covers", "SNES", "1 of 4", 0.25, func() -> void: log.append("stopped"))
	for i in 18:
		a.end("n%d" % i, "good", "Thing %d" % i, "", Callable(), false)
	var again := func() -> void: log.append("again")
	a.end("bad", "bad", "Dolphin was not installed", "No room", again, false)
	var p := ActivityPanel.new(a)
	t.root.add_child(p)
	await t.process_frame
	await t.process_frame
	var words := func() -> Array:
		var out := []
		for l in p.find_children("*", "Label", true, false):
			if l.text in ["Needs you", "Now", "Earlier"]:
				out.append(l.text)
		return out
	t.eq([words.call(), p._rows.size()], [["Needs you", "Now", "Earlier"], 21], "three parts")
	var hints := []
	for i in 4:
		hints.append(p.hints()[1][1] if p.hints().size() > 1 else "")
		p.move(Vector2i.DOWN)
	t.eq(hints, ["Answer", "Stop", "Try again", ""], "the footer names what the row does")
	for i in 30:
		p.move(Vector2i.DOWN)
	await t.process_frame
	await t.process_frame
	var view := p._scroll.get_global_rect()
	t.eq([p._at, view.encloses(p._rows[-1].get_global_rect())], [20, true], "the last row comes into sight")
	for i in 30:
		p.move(Vector2i.UP)
	await t.process_frame
	await t.process_frame
	t.eq([p._at, p._scroll.scroll_vertical], [0, 0], "and the first with its heading")
	var row := p._rows[1]
	a.go("x", "Getting covers", "SNES", "2 of 4", 0.5, func() -> void: log.append("stopped"))
	t.eq([p._rows[1] == row, row.find_child("Detail", true, false).text], [true, "SNES, 2 of 4"], "counting keeps the row, so a tap is not lost")
	p.press("accept")
	t.eq(log, ["asked"], "the question opens")
	a.need([] as Array[Activity.Need])
	t.eq([words.call(), p.hints()[1][1]], [["Now", "Earlier"], "Stop"], "once answered its part is gone")
	p._again_at = -1000
	p.press("accept")
	t.eq([log[-1], words.call(), a.earlier[0].how], ["stopped", ["Earlier"], "stopped"], "stopped")
	a.end("late", "good", "Late", "")
	t.eq([_said(a), p._rows.size()], [["", "", ""], Activity.MOST], "what comes while it is open is seen there")
	p.free()
	a.end("later", "good", "Later", "")
	t.eq(_said(a)[1], "Later", "and told again once it is closed")
	a.free()


func trouble() -> void:
	var a := _activity()
	var tr := Trouble.new(a)
	var log := []
	tr.offline("covers/snes", func() -> void: log.append("snes"))
	tr.offline("store", func() -> void: log.append("store"))
	t.eq([_said(a), a.unseen, a.earlier.size()], [["bad", "No internet", ""], false, 1], "no internet is one line")
	now = 9000
	tr.offline("covers/snes", func() -> void: log.append("snes"))
	t.eq(_said(a), ["", "", ""], "told once, and no dot stays")
	a.act(a.earlier[0])
	t.eq([log, a.earlier.size()], [["snes", "store"], 0], "Try again tries all of it")
	tr.offline("store", Callable())
	t.eq(_said(a)[1], "No internet", "then the player asked, and gets an answer")
	now = 20000
	tr.unwritten(true)
	tr.unwritten(true)
	t.eq([_said(a)[1], a.unseen, a.earlier.size()], ["This device is full", true, 2], "a full drive is told once")
	a.see()
	Accounts.write("steamgriddb", {"key": "k"})
	var changes := [0]
	tr.changed.connect(func() -> void: changes[0] += 1)
	for how: String in ["ok", "offline", "server"]:
		tr.key("steamgriddb", how)
	t.eq([Accounts.is_refused("steamgriddb"), changes[0]], [false, 0], "only a refusal says that a key is bad")
	tr.key("steamgriddb", "refused")
	tr.key("steamgriddb", "refused")
	t.eq([_said(a)[1], changes[0], a.earlier.size()], ["SteamGridDB key not accepted", 1, 2], "told once, and it is no line under Earlier")
	Accounts._file = null
	t.eq(Accounts.is_refused("steamgriddb"), true, "it is known after a restart, so that it is not told again")
	tr.key("steamgriddb", "ok")
	t.eq([Accounts.is_refused("steamgriddb"), changes[0]], [false, 2], "until it is good again")
	Accounts.forget("steamgriddb")
	a.free()


func keys() -> void:
	var page := {}
	t.eq([200, 404, 401, 403, 0, 500, 429].map(func(code: int) -> String: return SteamGrid.outcome(code, page)), ["ok", "ok", "refused", "refused", "offline", "server", "server"], "what SteamGridDB says")
	t.eq(SteamGrid.outcome(403, null), "server", "a wall in between is not a refused key")
	t.eq([[401, page], [200, []], [200, null], [0, null], [500, page]].map(func(a: Array) -> String: return Retro.outcome(a[0], a[1])), ["refused", "refused", "offline", "offline", "offline"], "what RetroAchievements says")
	Accounts.forget("retro")
	var out := [Retro.missing()]
	Accounts.write("retro", {"user": "Ann", "key": "k"})
	out.append(Retro.missing())
	Accounts.refuse("retro", true)
	out.append(Retro.missing())
	t.eq(out, ["none", "waiting", "refused"], "the widget does not ask for an account that is there")
	Accounts.forget("retro")


func files() -> void:
	var f := base + "/a/b.txt"
	t.eq([SafeFile.write_text(f, "one"), FileAccess.get_file_as_string(f), FileAccess.file_exists(f + SafeFile.PART)], [true, "one", false], "written, and nothing beside it")
	t.eq([SafeFile.write_text(f, "two"), FileAccess.get_file_as_string(f)], [true, "two"], "over the old one")
	t.put(base + "/empty.webp", "")
	t.eq([SafeFile.is_there(f), SafeFile.is_there(base + "/empty.webp"), SafeFile.is_there(base + "/none")], [true, false, false], "an empty file is none")
	if OS.get_name() != "Linux":
		return
	# Everything written to this one is refused for want of room.
	DirAccess.make_dir_recursive_absolute(base + "/full")
	DirAccess.open(base).create_link("/dev/full", base + "/full/c.txt" + SafeFile.PART)
	t.put(base + "/full/c.txt", "before")
	t.eq([SafeFile.write_text(base + "/full/c.txt", "after"), FileAccess.get_file_as_string(base + "/full/c.txt")], [false, "before"], "without room the old one stays whole")
	# A cover from a version that kept empty ones.
	var g := Game.new()
	g.store = "rom"
	g.system = "snes"
	g.id = "snes-empty"
	t.put(ProjectSettings.globalize_path(RomCovers.file_of(g)), "")
	RomCovers.dress([g] as Array[Game])
	t.eq(g.cover, "", "an empty cover is fetched again")
	DirAccess.remove_absolute(RomCovers.file_of(g))
	var s := Game.new()
	s.store = "steam"
	s.id = "77"
	var dir := ProjectSettings.globalize_path(SteamGrid.folder(s))
	t.put(dir + "/auto.png", "")
	t.put(dir + "/hero.png", "")
	t.put(dir + "/auto.jpg.new", "half")
	SteamGrid.dress(s, true)
	t.eq([s.square, s.hero], ["", ""], "nor are these used, or one that is only half there")
	t.put(dir + "/auto.jpg", "whole")
	SteamGrid.dress(s, true)
	t.eq(s.square.get_file(), "auto.jpg", "a whole one is")
	t.wipe(dir)


class Answers:
	extends Web
	## `{ part of the address: [code, bytes] }`
	var all := {}
	var asked: Array[String] = []

	func fetch(url: String, done: Callable) -> void:
		_answer(url, done)

	func ask(url: String, _headers: PackedStringArray, done: Callable) -> void:
		_answer(url, func(code: int, body: PackedByteArray) -> void:
			var j := JSON.new()
			done.call(code, j.data if j.parse(body.get_string_from_utf8()) == OK else null))

	func _answer(url: String, done: Callable) -> void:
		asked.append(url)
		await get_tree().process_frame
		for part: String in all:
			if url.contains(part):
				done.call(all[part][0], all[part][1])
				return
		done.call(0, PackedByteArray())


## The picture came, but there is no room for it.
func full_covers() -> void:
	if OS.get_name() != "Linux":
		return
	var web := Answers.new()
	web.all[".png"] = [200, Image.create_empty(20, 20, false, Image.FORMAT_RGB8).save_png_to_buffer()]
	web.all["Named_Boxarts/"] = [200, "<a href=\"Moss%201.png\"><a href=\"Moss%202.png\">".to_utf8_buffer()]
	var c := RomCovers.new()
	c._web = web
	t.root.add_child(c)
	var games: Array[Game] = []
	var dir := ProjectSettings.globalize_path(RomCovers.FOLDER + "/snes")
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 2:
		var g := Game.new()
		g.store = "rom"
		g.system = "snes"
		g.id = "snes-moss-%d" % i
		g.title = "Moss %d" % (i + 1)
		g.path = "/roms/snes/Moss %d.sfc" % (i + 1)
		games.append(g)
		DirAccess.open(dir).create_link("/dev/full", "%s/%s.webp%s" % [dir, g.id, SafeFile.PART])
	var ended := []
	c.ended.connect(func(_s: String, found: int, of: int, problem: String) -> void: ended.append([found, of, problem]))
	c.want_all("snes", games)
	await _until(func() -> bool: return not ended.is_empty() and c._now.is_empty())
	t.eq([ended, games.any(func(g: Game) -> bool: return g.cover != ""), FileAccess.file_exists(dir + "/snes-moss-0.none")], [[[0, 2, "full"]], false, false], "it ends, and no game counts as one without a cover")
	for i in 2:
		OS.execute("rm", ["-f", "%s/snes-moss-%d.webp%s" % [dir, i, SafeFile.PART]])
	c.forgive()
	ended.clear()
	c.want_all("snes", games)
	await _until(func() -> bool: return not ended.is_empty())
	t.eq(ended, [[2, 2, ""]], "with room again they come")
	c.queue_free()
	web.queue_free()
	for g in games:
		DirAccess.remove_absolute(RomCovers.file_of(g))


## Refused, offline and unknown are three things, and only the last is kept.
func steam_grid() -> void:
	var g := Game.new()
	g.store = "epic"
	g.id = "Moss"
	g.title = "Moss"
	var none := SteamGrid.folder(g) + "/auto.none"
	var out := []
	for answer: Array in [[0, ""], [401, "{}"], [503, ""], [200, "{\"data\": []}"]]:
		var web := Answers.new()
		web.all["/search/"] = [answer[0], String(answer[1]).to_utf8_buffer()]
		var s := SteamGrid.new()
		s.web = web
		t.root.add_child(web)
		t.root.add_child(s)
		var how := []
		var over := [false]
		s.stopped.connect(func(why: String) -> void: how.append(why))
		s.going.connect(func(done: int, of: int) -> void: over[0] = done == of)
		s.cover_all([g] as Array[Game], Callable())
		await _until(func() -> bool: return over[0])
		out.append([how, FileAccess.file_exists(none)])
		s.queue_free()
		web.queue_free()
	t.eq(out, [[["offline"], false], [["refused"], false], [["server"], false], [[], true]], "a game counts as unknown only when SteamGridDB said so")
	t.wipe(ProjectSettings.globalize_path(SteamGrid.folder(g)))


## "Try again" while another one is installed.
func installs() -> void:
	var a := _activity()
	var l := RomLibrary.new()
	var feed := ActivityFeed.new(a, l)
	var i := FlatpakInstall.new()
	feed.follow_installs(i)
	i.done.emit("org.ppsspp.PPSSPP", "There is not enough free space for it.")
	var p := a.earlier[0]
	i.id = "org.DolphinEmu.dolphin-emu"
	i.changed.emit()
	a.again(p)
	t.eq([Activity.word(p), a.earlier.has(p), a.running.size()], ["", true, 1], "it stays in the list until its turn can come")
	i.id = ""
	i.changed.emit()
	t.eq([Activity.word(p), a.running.size()], ["Try again", 0], "and can be tried then")
	SafeFile.failed = Callable()
	i.free()
	l.free()
	a.free()


func _until(done: Callable) -> void:
	for i in 600:
		if done.call():
			return
		await t.process_frame
	t.eq(false, true, "it ends")
