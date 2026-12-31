extends RefCounted
## Checks for which messages the player wants, and that every id has a kind.

var t: SceneTree
var now := 0


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	_clean()
	every_id()
	as_before()
	by_kind()
	always()
	ring()
	many()
	rows()
	_clean()


func _clean() -> void:
	for key: String in MessageKinds.KINDS.keys() + [MessageKinds.RING]:
		Prefs.remove(key)


func _files(dir := "res://src") -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir + "/" + d))
	return out


## Looks for each call that tells Activity something, and what id it gives. A
## name is followed to where its file says what it is.
func every_id() -> void:
	var call_ := RegEx.create_from_string("activity\\.(?:go|add|end|say)\\(([^,]+),")
	var found := {}
	for f in _files():
		var code := FileAccess.get_file_as_string(f)
		for m in call_.search_all(code):
			var what := m.get_string(1).strip_edges()
			var ids := _ids_of(what, code)
			t.eq(ids.is_empty(), false, "%s: which id is “%s”?" % [f.get_file(), what])
			for id: String in ids:
				found[id] = true
				t.eq(MessageKinds.is_known(id), true, "%s: “%s” has a kind in MessageKinds" % [f.get_file(), id])
	t.eq(found.size() > 15, true, "the ids were found")
	var all := MessageKinds.ALWAYS.duplicate()
	for key: String in MessageKinds.KINDS:
		all.append_array(MessageKinds.KINDS[key].ids)
		t.eq(Prefs.DEFAULTS.get(key), "all", key + " is a setting, and starts with all")
	for id: String in all:
		t.eq(all.count(id), 1, id + " has one kind")
	t.eq([MessageKinds.is_known("nobody/knows"), MessageKinds.wants("nobody/knows", Activity.past("good", "x"))], [false, true], "one that was forgotten is said")


static func _ids_of(what: String, code: String) -> Array:
	var literal := RegEx.create_from_string("^\"([^\"]+)\"")
	if literal.search(what):
		return [literal.search(what).get_string(1)]
	var name_ := what.get_slice("(", 0).get_slice(".", 0) if what.contains("(") else what
	var out := []
	for m in RegEx.create_from_string("\\b%s :?= \"([^\"]+)\"" % name_).search_all(code):
		out.append(m.get_string(1))
	var function := RegEx.create_from_string("func %s\\([^\\n]*\\n\\treturn \"([^\"]+)\"" % name_).search(code)
	if function:
		out.append(function.get_string(1))
	return out


func _activity() -> Activity:
	now = 0
	var a := Activity.new()
	a.clock = func() -> int: return now
	return a


## What the pill says about one that ended like this.
func _pill(id: String, how: String) -> String:
	var a := _activity()
	a.end(id, how, "Words")
	var said: String = a.look().text
	t.eq(a.earlier.size(), 1, "Activity has it: %s, %s" % [id, how])
	a.free()
	return said


func as_before() -> void:
	for id: String in ["look", "covers/snes", "store/Getting covers", "install/x", "download/x", "saves/now", "closing", "version", "unlocked/1", "start/x", "offline", "full"]:
		t.eq([_pill(id, "good"), _pill(id, "bad"), _pill(id, "wait")], ["Words", "Words", "Words"], id + " is said when nothing was chosen")


func by_kind() -> void:
	Prefs.write("messages/downloads", MessageKinds.PROBLEMS)
	t.eq([_pill("download/x", "good"), _pill("download/x", "bad"), _pill("download/x", "wait"), _pill("covers/x", "good")], ["", "Words", "Words", "Words"], "only the problems of one kind")
	Prefs.write("messages/downloads", MessageKinds.OFF)
	t.eq([_pill("download/x", "good"), _pill("download/x", "bad"), _pill("removed/x", "good"), _pill("covers/x", "bad")], ["", "", "", "Words"], "none of that kind, and all of the others")
	var a := _activity()
	a.end("download/x", "bad", "Words")
	t.eq([a.look().mark, a.unseen, a.summary()], ["dot", true, "Something went wrong"], "its dot stays")
	a.go("download/y", "Downloading", "", "5%", 0.05)
	now = 600
	t.eq([a.look().mark, a.look().text], ["ring", "Downloading"], "what the player started has its words while it runs")
	a.free()
	Prefs.write("messages/downloads", "nonsense")
	t.eq(_pill("download/x", "good"), "Words", "an odd value hides nothing")
	_clean()


func always() -> void:
	for key: String in MessageKinds.KINDS:
		Prefs.write(key, MessageKinds.OFF)
	Prefs.write(MessageKinds.RING, false)
	for id: String in ["start/steam:1", "full", "key/romm", "ask/saves"]:
		t.eq([_pill(id, "bad"), _pill(id, "wait")], ["Words", "Words"], id + " is said with everything off")
	t.eq([_pill(ClosingNews.ID, "good"), _pill(ClosingNews.ID, "bad")], ["", "Words"], "and that a place in a game was not saved")
	var a := _activity()
	var g := Game.new()
	g.title = "Counter"
	a.add(ClosingNews.ID, ClosingNews.about(g, "ra:gambatte", "cannot"))
	t.eq(a.look().text, "", "not what is no fault and cannot be helped")
	a.say("ask/saves", "bad", "Two saves to choose from")
	t.eq(a.look().text, "Two saves to choose from", "a choice between two saves")
	a.free()
	_clean()


func ring() -> void:
	Prefs.write(MessageKinds.RING, false)
	var a := _activity()
	a.go("covers/x", "Getting covers", "", "1 of 4", 0.25, Callable(), Callable(), false)
	now = 600
	t.eq([a.look().mark, a.summary()], ["", "1 running"], "no ring for what Uchii does by itself, and Activity has it")
	a.go("install/x", "Installing", "", "5%", 0.05)
	now = 1200
	t.eq([a.look().mark, a.look().text], ["ring", "Installing"], "what the player started has ring and words")
	a.free()
	_clean()


## One line and one message for many downloads, and for the covers of a list.
func many() -> void:
	var a := _activity()
	var feed := ActivityFeed.new(a, null)
	Prefs.write("messages/downloads", MessageKinds.OFF)
	Prefs.write("messages/covers", MessageKinds.OFF)
	var g := RommGame.new()
	g.system = "snes"
	g.name_there = "Moss Hollow.sfc"
	var end := func(why: String) -> Array:
		feed.batch.begin([g] as Array[Game])
		if why == "":
			feed.batch.arrived(g)
		else:
			feed.batch.failed(g, why)
		feed._batch_moved()
		return [a.look().text, a.earlier[0].id]
	t.eq(end.call(""), ["", ActivityFeed.BATCH], "many downloads: off")
	t.eq(end.call(RommDownload.GONE), ["", ActivityFeed.BATCH], "and their problems")
	t.eq(end.call(RommDownload.FULL), ["1 game did not arrive", ActivityFeed.BATCH], "but a full drive is always said")
	t.eq([RommDownload.is_full(RommDownload.NO_ROOM + ": it needs 2 GB, and 1 GB are free."), RommDownload.is_full(RommDownload.TOO_LARGE)], [true, false], "what is about room")
	a.see()
	Prefs.write("messages/downloads", MessageKinds.PROBLEMS)
	t.eq(end.call("")[0], "", "many downloads: only problems")
	t.eq(end.call(RommDownload.GONE)[0], "1 game did not arrive", "and one")
	a.see()
	for one: Array in [[CoverRun.ID, "good", "covers"], [CoverRun.ID, "bad", "covers"], [ActivityFeed.BATCH, "good", "downloads"]]:
		t.eq(MessageKinds.of(one[0]), "messages/" + one[2], one[0] + " belongs to " + one[2])
	t.eq(_pill(CoverRun.ID, "bad"), "", "covers of a list: off")
	var p := Activity.past("bad", "This device is full")
	p.is_yours = true
	a.add(CoverRun.ID, p)
	feed.trouble.unwritten(true)
	t.eq([a.look().text, a._news.size(), a.earlier.size()], ["This device is full", 1, 3], "a full device is said, and only once for two parts of Uchii")
	a.see()
	Accounts.write("retro", {"user": "Ann", "key": "k"})
	feed.trouble.key("retro", "refused")
	feed.trouble.key("retro", "refused")
	t.eq([a._news.size(), RetroGames.can_ask()], [1, false], "a refused key is said once, whoever asked, and nobody asks again")
	Accounts.forget("retro")
	a.free()
	_clean()


func rows() -> void:
	var sounds := SoundSettings.new(SettingsTools.new())
	var all := sounds.rows()
	var row: SettingRow = all.filter(func(r: SettingRow) -> bool: return r.id == "messages/saves")[0]
	t.eq([row.value, row.says.contains("always")], ["All", true], "a row says what is always shown")
	row.press()
	t.eq(Prefs.read("messages/saves"), "problems", "to the next choice")
	row.turn(-1)
	t.eq(Prefs.read("messages/saves"), "off", "and round the other way")
	t.eq(all[-1].id, "ring", "the ring comes last")
	_clean()
