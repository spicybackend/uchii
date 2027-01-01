extends RefCounted
## Checks for what the status pill says, and for fetching all covers of a
## system. The names and the server are made up.

var t: SceneTree
var now := 0


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	says()
	pill()
	list()
	many()
	await covers()


func _said(a: Activity) -> Array:
	var l := a.look()
	return [l.mark, l.text, l.more]


func says() -> void:
	var a := Activity.new()
	a.clock = func() -> int: return now
	t.eq(_said(a), ["", "", ""], "nothing goes on")
	var stopped := [0]
	a.go("x", "Getting covers", "SNES", "1 of 4", 0.25, func() -> void: stopped[0] += 1, func() -> void: stopped[0] += 10)
	t.eq(_said(a), ["", "", ""], "what may be over at once is not told")
	now = 600
	t.eq(_said(a), ["ring", "Getting covers", "1 of 4"], "then it says what it is")
	a.go("x", "Getting covers", "SNES", "2 of 4", 0.5)
	t.eq([_said(a), a.look().value], [["ring", "Getting covers", "2 of 4"], 0.5], "and counts along")
	now = 4600
	t.eq(_said(a), ["ring", "Getting covers", "2 of 4"], "for as long as it goes on, as the player started it")
	a.go("y", "Installing Dolphin", "", "0%", 0.0)
	now = 5200
	t.eq([_said(a), a.look().value], [["ring", "2 things going on", ""], 0.25], "two share one ring")
	a.end("x", "good", "SNES has its covers")
	t.eq(_said(a), ["good", "SNES has its covers", ""], "it worked")
	a.end("y", "bad", "Dolphin was not installed", "No space")
	now = 9100
	t.eq(_said(a), ["good", "SNES has its covers", ""], "one after the other")
	now = 9300
	t.eq(_said(a), ["bad", "Dolphin was not installed", ""], "then what went wrong")
	now = 17400
	t.eq([_said(a), a.summary()], [["dot", "", ""], "Something went wrong"], "a dot stays")
	a.see()
	t.eq([_said(a), a.earlier.size()], [["", "", ""], 2], "until the player has looked")
	a.quiet = true
	a.end("z", "good", "N64 has its covers")
	now = 60000
	t.eq(_said(a), ["", "", ""], "a game is not disturbed")
	a.quiet = false
	t.eq(_said(a), ["good", "N64 has its covers", ""], "it is told afterwards")
	a.see()
	a.go("x", "Getting covers", "SNES", "3 of 4", 0.75, func() -> void: stopped[0] += 1, func() -> void: stopped[0] += 10)
	a.stop(a.running[0])
	t.eq([stopped[0], a.running.size(), a.earlier[0].how, a.earlier[0].detail, _said(a)], [1, 0, "stopped", "SNES, stopped at 3 of 4", ["", "", ""]], "the player stops it, and need not be told")
	a.again(a.earlier[0])
	t.eq([stopped[0], a.earlier[0].title], [11, "N64 has its covers"], "and lets it go on")
	for i in 20:
		a.end("n%d" % i, "good", "x", "", Callable(), false)
	t.eq(a.earlier.size(), Activity.MOST, "old ones go")
	a.free()


func list() -> void:
	var a := Activity.new()
	var log := []
	var start := func() -> void: a.go("x", "Getting covers", "SNES", "1 of 4", 0.25, func() -> void: log.append("stop"))
	a.end("x", "bad", "No covers", "Check the internet connection", func() -> void:
		log.append("start")
		start.call())
	var p := ActivityPanel.new(a)
	t.eq([a.unseen, p.hints()[1][1], p._rows.size()], [false, "Try again", 1], "opening the list is looking at it")
	p.press("accept")
	p.press("accept")
	t.eq([log, p.hints()[1][1]], [["start"], "Stop"], "pressing twice starts it, and does not stop it at once")
	p._again_at = -1000
	p.press("accept")
	t.eq([log, a.earlier[0].how], [["start", "stop"], "stopped"], "a later press does")
	p.free()
	a.free()


## Many games in one line, which opens. Its stop is inside.
func many() -> void:
	var a := Activity.new()
	var log := []
	var go := func(title: String, value: float, names: Array) -> void:
		var m := Activity.Many.new()
		m.title = title
		m.detail = "SNES, 1 MB of 2 MB"
		m.value = value
		m.then(names[0] if not names.is_empty() else "", names.size())
		m.stop_title = "Stop sending"
		m.stop_detail = "What was sent stays"
		a.go("upload", "Sending 4 games", "1 of 4 sent, 3 MB of 8 MB", "1 of 4", 0.375, func() -> void: log.append("stop"), Callable(), true, m)
	go.call("Fuse Fox", 0.5, ["Pivot Pup", "Moss Hollow"])
	var p := ActivityPanel.new(a)
	var text := func(id: String) -> String: return p.find_child(id, true, false).text
	t.eq([p._rows.size(), p.hints()[1][1], text.call("Detail"), p.find_child("Does", true, false) == null], [1, "Details", "1 of 4 sent, 3 MB of 8 MB", true], "one line for all, and A does not stop them")
	p.press("accept")
	t.eq([p._rows.size(), p._at, p.hints()[1][1], log], [2, 0, "Hide details", []], "it opens")
	t.eq(["OneTitle", "OneFar", "OneDetail", "AfterNames"].map(text), ["Fuse Fox", "50%", "SNES, 1 MB of 2 MB", "Pivot Pup, then 1 more"], "with the game now and the next one")
	var row: Control = p._rows[1]
	p.move(Vector2i.DOWN)
	go.call("Pivot Pup", 0.25, ["Moss Hollow"])
	t.eq([text.call("OneTitle"), text.call("OneFar"), text.call("AfterNames"), p._rows[1] == row, p._at], ["Pivot Pup", "25%", "Moss Hollow", true, 1], "the next game changes the words, not the rows")
	go.call("", 0.0, [])
	t.eq(p.find_child("Room", true, false).visible, false, "nothing between them while none is on its way")
	go.call("Moss Hollow", 0.5, [])
	t.eq([p.find_child("Room", true, false).visible, p.find_child("After", true, false).visible], [true, false], "and nothing after the last one")
	t.eq(p.hints()[1][1], "Stop", "the stop is below it")
	p.press("accept")
	t.eq([log, a.earlier[0].detail, p._rows.size()], [["stop"], "Stopped at 1 of 4", 1], "and stops them all")
	p.free()
	a.free()


func pill() -> void:
	var p := StatusPill.new()
	p.corner = Vector2(1000, 44)
	p.show_status("10:29 pm", 80, false)
	var small := p.size.x
	t.eq(p.position.x + p.size.x, 1000.0, "it ends in its corner")
	p.show_news({"mark": "ring", "value": 0.1, "text": "Getting covers", "more": "9 of 150"})
	var wide := p.size.x
	t.eq([wide > small + 150, is_equal_approx(p.position.x + wide, 1000.0)], [true, true], "it grows to the left")
	p.show_news({"mark": "ring", "value": 0.8, "text": "Getting covers", "more": "120 of 150"})
	t.eq(p.size.x, wide, "counting does not move it")
	p.show_news({"mark": "ring", "value": 0.8, "text": "", "more": ""})
	t.eq(p.size.x < wide and p.size.x > small, true, "only the ring")
	var at := p._mark.position
	p.show_news({"mark": "dot", "value": 0.0, "text": "", "more": ""})
	t.eq([at.y, p._mark.position], [(StatusPill.TALL - StatusPill.MARK) / 2, at], "what comes after the ring is in its place, level with the time")
	p.show_news({"mark": "", "value": 0.0, "text": "", "more": ""})
	t.eq(p.size.x, small, "and as it was")
	t.eq(p._focus.visible, false, "no ring around it")
	p.chosen = true
	p.show_news({"mark": "ring", "value": 0.1, "text": "Getting covers", "more": "9 of 150"})
	t.eq([p._focus.visible, p._focus.get_rect()], [true, Rect2(Vector2.ZERO, p.size).grow(StatusPill.RING)], "with the player on it a ring goes around, also when it grows")
	p.free()


class Server:
	extends Web
	var answers := {}
	var asked: Array[String] = []
	var open := 0
	var most := 0

	func fetch(url: String, done: Callable) -> void:
		asked.append(url.get_file().uri_decode())
		open += 1
		most = maxi(most, open)
		await get_tree().process_frame
		open -= 1
		var a: Variant = answers.get(asked[-1] if url.ends_with("/") else url.get_file().uri_decode(), 404)
		done.call(a if a is int else 200, PackedByteArray() if a is int else a)


func _games(n: int) -> Array[Game]:
	var out: Array[Game] = []
	for i in n:
		var g := Game.new()
		g.store = "rom"
		g.system = "snes"
		g.id = "snes-many-%d" % i
		g.title = "Comet %d" % (i + 1)
		g.path = "/roms/snes/Comet %d.sfc" % (i + 1)
		out.append(g)
	return out


func covers() -> void:
	var image := Image.create_empty(20, 20, false, Image.FORMAT_RGB8).save_png_to_buffer()
	var server := Server.new()
	var page := ""
	for i in 8:
		page += "<a href=\"Comet%%20%d.png\">" % (i + 1)
		server.answers["Comet %d.png" % (i + 1)] = image
	server.answers[""] = page.to_utf8_buffer()
	var c := RomCovers.new()
	c._web = server
	c.is_seen = func(_g: Game) -> bool: return false
	t.root.add_child(c)
	var far := []
	var ended := []
	var marks := [0]
	c.going.connect(func(_s: String, done: int, of: int) -> void: far.append([done, of]))
	c.ended.connect(func(s: String, found: int, of: int, problem: String) -> void: ended.append([s, found, of, problem]))
	c.busy.connect(func(_g: Game, on: bool) -> void: marks[0] += 1 if on else -1)
	var games := _games(10)
	games[0].cover = "here already"
	c.want_all("snes", games)
	t.eq(far, [[0, 9]], "only what is missing counts")
	await _until(func() -> bool: return not ended.is_empty())
	t.eq(ended, [["snes", 7, 9, ""]], "all were asked for, two have none")
	t.eq(far.map(func(f: Array) -> int: return f[0]), range(9), "it counts every one")
	t.eq([server.asked[1], server.most, marks[0], games[5].cover != ""], ["Comet 2.png", 3, 0, true], "from the first on, three at a time")
	ended.clear()
	c.want_all("snes", games)
	t.eq([far.size(), ended], [9, []], "nothing is left to ask for")
	# Another system's worth, without internet half way.
	for f in DirAccess.get_files_at(RomCovers.FOLDER + "/snes"):
		DirAccess.remove_absolute(RomCovers.FOLDER + "/snes/" + f)
	games = _games(8)
	for i in 8:
		server.answers["Comet %d.png" % (i + 1)] = 0
	c.forgive()
	c.want_all("snes", games)
	await _until(func() -> bool: return not ended.is_empty())
	t.eq([ended[0][3] != "", ended.size(), c._queue.size() + c._now.size() < 8], [true, 1, true], "offline it gives up, and says so once")
	await _until(func() -> bool: return c._now.is_empty())
	t.eq(marks[0], 0, "no tile keeps its loader")
	for i in 8:
		server.answers["Comet %d.png" % (i + 1)] = image
	ended.clear()
	c.paused = true
	c.forgive()
	c.want_all("snes", games)
	var before := server.asked.size()
	await t.process_frame
	t.eq(server.asked.size(), before, "nothing is fetched during a game")
	c.paused = false
	await _until(func() -> bool: return games.any(func(g: Game) -> bool: return g.cover != ""))
	c.stop("snes")
	await _until(func() -> bool: return c._now.is_empty())
	t.eq([ended, games.any(func(g: Game) -> bool: return g.cover == ""), marks[0]], [[], true, 0], "stopped by the player")
	c.queue_free()
	server.queue_free()


func _until(done: Callable) -> void:
	for i in 600:
		if done.call():
			return
		await t.process_frame
	t.eq(false, true, "it ends")
