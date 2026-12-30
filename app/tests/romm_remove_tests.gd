extends RefCounted
## Checks for removing downloads: only ours, only as they came, and never what
## lies beside them.

var t: SceneTree
var home := ""
var dir := ""


func _init(tests: SceneTree) -> void:
	t = tests


func run() -> void:
	home = OS.get_user_data_dir() + "/test-remove"
	t.wipe(home)
	dir = home + "/ROMs/psx"
	DirAccess.make_dir_recursive_absolute(dir)
	dir = RomPlaces.real(dir)
	RommRecord._data = {"games": [], "queue": [], "parts": {}}
	one_file()
	whole_folder()
	changed()
	links()
	locked()
	await asks()
	RommRecord._data = {"games": [], "queue": [], "parts": {}}
	RommRecord._save()
	t.wipe(home)


## A download as RommDownload leaves it. Gives back what Uchii would show.
func _here(name_: String, files := {}) -> Game:
	var r := RommGame.new()
	r.system = "psx"
	r.name_there = name_
	r.in_folder = not files.is_empty()
	var list := []
	for f: String in files if r.in_folder else {"": "the game"}:
		var path := name_ + "/" + f if r.in_folder else name_
		var text: String = files.get(f, "the game")
		t.put(dir + "/" + path, text)
		list.append([path, text.length(), FileAccess.get_modified_time(dir + "/" + path), text.md5_text()])
	RommRecord.add(r, dir, list)
	var g := Game.new()
	g.store = "rom"
	g.system = "psx"
	g.title = name_.get_basename()
	g.path = dir + "/" + list[0][0]
	return g


func _exists(path: String) -> bool:
	return FileAccess.file_exists(dir + "/" + path)


func one_file() -> void:
	var g := _here("A.chd")
	t.put(dir + "/A.srm", "save")
	t.put(dir + "/B.chd", "the game")
	var other := Game.new()
	other.store = "rom"
	other.system = "psx"
	other.path = dir + "/B.chd"
	t.eq(RommRecord.of(other), {}, "a game the player put there is not a download")
	t.eq([RommRemove.look(RommRecord.of(g)), _exists("A.chd")], [["ok", 8], true], "a look removes nothing")
	t.eq(RommRemove.remove(RommRecord.of(g)), ["ok", 8], "it goes, and says how much that frees")
	t.eq([_exists("A.chd"), _exists("A.srm"), _exists("B.chd"), RommRecord.of(g)], [false, true, true, {}], "the save and other games stay, and it is no longer ours")
	t.put(dir + "/A.chd", "the game")
	t.eq(RommRecord.of(g), {}, "nor is one the player puts there later")


func whole_folder() -> void:
	var g := _here("Two", {"Two (Disc 1).chd": "one", "Two (Disc 2).chd": "two", "extra/a.bin": "three"})
	t.put(dir + "/Two/Two.srm", "save")
	t.eq([RommRemove.remove(RommRecord.of(g)), DirAccess.get_files_at(dir + "/Two"), DirAccess.dir_exists_absolute(dir + "/Two/extra")], [["ok", 11], PackedStringArray(["Two.srm"]), false], "a save in its folder stays")
	g = _here("Three", {"x.chd": "one"})
	RommRemove.remove(RommRecord.of(g))
	t.eq(DirAccess.dir_exists_absolute(dir + "/Three"), false, "an empty folder goes")
	g = _here("Four", {"x.chd": "one", "y.chd": "two"})
	DirAccess.remove_absolute(dir + "/Four/x.chd")
	t.eq([RommRemove.remove(RommRecord.of(g)), DirAccess.dir_exists_absolute(dir + "/Four")], [["ok", 3], false], "what the player removed already does not matter")


func changed() -> void:
	var g := _here("C.chd")
	t.put(dir + "/C.chd", "the game, patched")
	t.eq([RommRemove.remove(RommRecord.of(g)), _exists("C.chd"), RommRecord.of(g).is_empty()], [["changed", 0], true, false], "one of another size stays")
	t.put(dir + "/C.chd", "the gamE")
	t.age(dir + "/C.chd")
	t.eq([RommRemove.remove(RommRecord.of(g)), _exists("C.chd")], [["changed", 0], true], "and one with other content")
	t.put(dir + "/C.chd", "the game")
	t.age(dir + "/C.chd")
	t.eq(RommRemove.remove(RommRecord.of(g)), ["ok", 8], "another time alone is no change")
	g = _here("Five", {"x.chd": "one", "y.chd": "two"})
	t.put(dir + "/Five/y.chd", "patched")
	t.eq([RommRemove.remove(RommRecord.of(g)), _exists("Five/x.chd")], [["changed", 0], true], "if one file changed all of them stay")


func links() -> void:
	var far := home + "/far"
	t.put(far + "/D.chd", "the game")
	t.put(far + "/x.chd", "one")
	if not WindowsEmulators.is_here():
		linked_file(far)
	var g := _here("Six", {"x.chd": "one"})
	t.wipe(dir + "/Six")
	t.link(dir + "/Six", far)
	var r: Dictionary = RommRecord._data.games.filter(func(o: Dictionary) -> bool: return o.name == "Six")[0]
	t.eq([RommRemove.remove(r)[0], FileAccess.file_exists(far + "/x.chd")], ["changed", true], "nor is a folder followed that is a link now")
	# The folder with ROMs may be one: then our record has the real place.
	t.link(home + "/card", dir.get_base_dir())
	g = _here("E.chd")
	g.path = home + "/card/psx/E.chd"
	t.eq(RommRemove.remove(RommRecord.of(g)), ["ok", 8], "through a link of the player to the ROMs it works")


## Windows lets players make no links to files.
func linked_file(far: String) -> void:
	var g := _here("D.chd")
	DirAccess.remove_absolute(dir + "/D.chd")
	DirAccess.open(dir).create_link(far + "/D.chd", dir + "/D.chd")
	var r: Dictionary = RommRecord._data.games.filter(func(o: Dictionary) -> bool: return o.name == "D.chd")[0]
	t.eq([RommRecord.of(g), RommRemove.remove(r), FileAccess.file_exists(far + "/D.chd"), _exists("D.chd")], [{}, ["changed", 0], true, true], "a link that took its place stays, and what it leads to")

func locked() -> void:
	if WindowsEmulators.is_here():
		return
	var g := _here("F.chd")
	FileAccess.set_unix_permissions(dir, 0b101101101)
	t.eq([RommRemove.remove(RommRecord.of(g))[0], _exists("F.chd")], ["stuck", true], "a locked folder is said")
	FileAccess.set_unix_permissions(dir, 0b111101101)
	t.eq([RommRemove.remove(RommRecord.of(g))[0], _exists("F.chd")], ["ok", false], "and later it works")


func asks() -> void:
	var l := RommLibrary.new(home + "/none.json")
	var d := RommDownload.new(l)
	var opened := []
	var closed := [0]
	var again := [0]
	var ended := []
	var m := RommMenus.new(l, d, func(_title: String, fill: Callable, pick: Callable, _bright: bool, note: Variant) -> void: opened.append([fill, pick, note]), Callable(), func() -> void: closed[0] += 1, func() -> void: again[0] += 1)
	m.removed.connect(func(g: Game, how: String, bytes: int) -> void: ended.append([g.title, how, bytes]))
	var g := _here("G.chd")
	var ids := func() -> Array: return opened[-1][0].call().map(func(r: Array) -> String: return r[0])
	m.remove(g)
	t.eq([ids.call(), opened[-1][2].call()], [["keep"], "Looking at G."], "first it looks")
	while again[0] == 0:
		await t.process_frame
	t.eq([ids.call(), opened[-1][2].call()], [["keep", "remove"], "This frees 1 KB. Your saves stay. It is not on your server now, so you could not download it again."], "then it asks, with keeping it first")
	opened[-1][1].call("keep")
	t.eq([_exists("G.chd"), closed[0]], [true, 1], "keeping it closes the question")
	opened[-1][1].call("remove")
	while ended.is_empty():
		await t.process_frame
	t.eq([ended, _exists("G.chd"), closed[0]], [[["G", "ok", 8]], false, 3], "removing it closes both menus")
	g = _here("H.chd")
	t.put(dir + "/H.chd", "patched!!")
	again[0] = 0
	m.remove(g)
	while again[0] == 0:
		await t.process_frame
	t.eq([ids.call(), opened[-1][2].call()], [["keep"], RommRemove.WHY.changed], "a changed one is not offered")
	var count := opened.size()
	g.path = dir + "/B.chd"
	m.remove(g)
	t.eq(opened.size(), count, "nor is one that is not ours")
	d.free()
	l.free()
