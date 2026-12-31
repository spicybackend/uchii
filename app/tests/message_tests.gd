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
