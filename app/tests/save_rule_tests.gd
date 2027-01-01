extends RefCounted
## Checks for the rules about saves, without a server: what counts as a save,
## what to do in each case, and what stays of it when something breaks.

const DIR := "user://saves/snes/saves"
const STATES := "user://saves/snes/states"

var t: SceneTree


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	Prefs.write("emulators/settings", {"retroarch": "ours"})
	judging()
	what_is_a_save()
	opened_only()
	cards()
	packing()
	names()
	snapshots()
	channels()
	notes()
	shelf()
	placing()
	no_mix()
	held()
	cut_short()
	played_since()
	held_notes()
	odd_names()
	clean()


static func clean() -> void:
	for dir: String in ["user://saves/snes", "user://saves/psx", "user://earlier", "user://romm/coming"]:
		load("res://tests/run_tests.gd").wipe(ProjectSettings.globalize_path(dir))
	for f: String in [SaveNotes.FILE, RomResume.NOTES]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


static func bytes(text: String, times := 50) -> PackedByteArray:
	return text.repeat(times).to_utf8_buffer()


static func game(path := "/roms/snes/Moon.sfc") -> Game:
	var g := Game.new()
	g.store = "rom"
	g.system = "snes"
	g.path = path
	g.id = path.md5_text()
	g.title = "Moon"
	return g


static func read(g: Game, states := true) -> SaveUnit.Here:
	return SaveUnit.read(g.system, g.path, g.key(), "ra:snes9x", states)


## The state `g` would start with now, or "".
static func starts_with(g: Game) -> String:
	Prefs.write(RomResume.PREF, true)
	var out := KeptStart.to_start("ra:snes9x", g)
	Prefs.write(RomResume.PREF, false)
	return out


# ---- the table in docs/romm-plan.md


## Somebody else holds the save for a moment.
func held() -> void:
	if WindowsEmulators.is_here():
		return
	var g := game("/roms/snes/Held.sfc")
	var file := SaveUnit.file_of("snes", "Held", "srm")
	SafeFile.write(file, bytes("mine"))
	FileAccess.set_unix_permissions(file, 0)
	t.eq(read(g).why, "unread", "a save that cannot be read is not a missing one")
	t.eq(SavePlace.prepare({"system": "snes", "path": g.path, "key": g.key(), "choice": "ra:snes9x", "states": false, "here": ["", ""], "files": {"srm": bytes("theirs")}, "state": {}})[0], "unread", "and no other takes its place")
	FileAccess.set_unix_permissions(file, 0x180)
	t.eq([read(g).save, FileAccess.file_exists(file + SavePlace.PART)], [SaveUnit.md5(bytes("mine")), false], "later it is as it was")


func judging() -> void:
	const NONE := ["", ""]
	const A := ["a", ""]
	const B := ["b", ""]
	const C := ["c", ""]
	for one: Array in [
		# here, was, there, moved, what, which row
		[A, A, A, false, SaveJudge.SAME, "same and same"],
		[A, A, ["x", ""], false, SaveJudge.NOTHING, "the server says it differently, but nothing changed"],
		[B, A, A, false, SaveJudge.SEND, "only here"],
		[A, A, B, true, SaveJudge.FETCH, "only there"],
		[B, A, C, true, SaveJudge.ASK, "both"],
		[B, A, B, true, SaveJudge.SAME, "both, to the same"],
		[NONE, [], A, true, SaveJudge.FETCH, "nothing here, first time"],
		[NONE, A, A, false, SaveJudge.FETCH, "it is gone here"],
		[NONE, [], [], false, SaveJudge.NOTHING, "nothing anywhere"],
		[A, [], [], false, SaveJudge.SEND, "nothing there, first time"],
		[A, [], B, true, SaveJudge.ASK, "both, first time"],
		[A, [], A, true, SaveJudge.SAME, "the same on both, first time"],
		[A, A, [], false, SaveJudge.NOTHING, "deleted there"],
		[B, A, [], false, SaveJudge.SEND, "deleted there, but played on here"],
		[A, A, ["a", "s"], true, SaveJudge.FETCH, "a state more there"],
		[A, [], ["a", "s"], true, SaveJudge.FETCH, "a state more there, first time"],
		[["a", "s"], [], A, true, SaveJudge.SEND, "a state more here"],
		[["a", "s"], ["a", "r"], ["a", "q"], true, SaveJudge.ASK, "two states of the same save"],
		[["a", "s"], ["a", "r"], ["a", "r"], false, SaveJudge.SEND, "only a new state here"],
		[["a", "s"], ["a", "s"], B, true, SaveJudge.FETCH, "only there, with a state here"],
		[A, A, ["", "s"], true, SaveJudge.ASK, "only a state there: ours would have to go"],
		[["", "s"], ["", "s"], ["", "r"], true, SaveJudge.FETCH, "a game that only has states"],
		[["", "s"], [], A, true, SaveJudge.ASK, "a state here, a save there"],
		[["0123456789abcdef", ""], [], ["0123456789ab", ""], true, SaveJudge.SAME, "a zip only says the first part"],
	]:
		t.eq(SaveJudge.judge(one[0], one[1], one[2], one[3]), one[4], "saves: " + one[5])
	# Whatever happens, a save that changed here is never fetched over without
	# asking, and one that changed there never sent over.
	var wrong := []
	var all := [NONE, A, B, ["a", "s"], ["a", "r"], ["b", "s"], ["", "s"]]
	for here: Array in all:
		for was: Array in all + [[]]:
			for there: Array in all.slice(1) + [[]]:
				for moved: bool in [true, false]:
					var how := SaveJudge.judge(here, was, there, moved)
					var loses_here: bool = how == SaveJudge.FETCH and here != NONE and here != was and not (here[0] == there[0] and here[1] == "")
					var loses_there: bool = how == SaveJudge.SEND and moved and not there.is_empty() and not (here[0] == there[0] and there[1] == "")
					if loses_here or loses_there:
						wrong.append([here, was, there, moved, how])
	t.eq(wrong, [], "saves: no case loses either of the two")


# ---- what counts


func what_is_a_save() -> void:
	clean()
	var g := game()
	t.eq([read(g).save, read(g).files], ["", {}], "no file, no save")
	SafeFile.write(DIR + "/Moon.srm", PackedByteArray([0, 0, 0, 0]))
	t.eq(read(g).is_empty(), true, "a game that was only opened has none")
	var full := PackedByteArray()
	full.resize(8192)
	full.fill(255)
	SafeFile.write(DIR + "/Moon.srm", full)
	t.eq(read(g).is_empty(), true, "nor with FF in it")
	SafeFile.write(DIR + "/Moon.srm", bytes("one"))
	SafeFile.write(DIR + "/Moon.2.srm", bytes("of Moon 2"))
	SafeFile.write(DIR + "/Moon.srm.coming", bytes("not yet"))
	var one := read(g)
	t.eq([one.save, one.files.keys(), one.at > 0], [SaveUnit.md5(bytes("one")), ["srm"], true], "one file, and none of another game")
	SafeFile.write(DIR + "/Moon.rtc", bytes("clock"))
	t.eq([read(g).save == one.save, read(g).files.keys()], [true, ["srm", "rtc"]], "a clock comes along, but is no change")
	DirAccess.remove_absolute(DIR + "/Moon.srm")
	t.eq(read(g).files, {}, "a clock alone is no save")
	SafeFile.write(DIR + "/Moon.srm", bytes("one"))
	SafeFile.write(STATES + "/Moon.state3", bytes("state"))
	t.eq(read(g).state, "", "a state nobody noted does not count")
	RomResume.note("ra:snes9x", g, 3)
	t.eq([read(g).state, read(g).slot, read(g, false).state], [SaveUnit.md5(bytes("state")), 3, ""], "one that was noted does, if states are wanted")
	SafeFile.write(DIR + "/Moon.srm", bytes("two"))
	t.eq(read(g).state, "", "but only with its own save")
	RomResume.note("ra:snes9x", g, 3)
	t.eq(SaveUnit.read("snes", g.path, g.key(), "ra:bsnes", true).state, "", "and only for its core")
	RomResume.forget(g)
	t.eq(read(g).state, "", "one that did not start is let go")


## One byte that is something else makes it a save.
func opened_only() -> void:
	t.eq([SaveUnit.is_blank("gb", PackedByteArray([255, 255])), SaveUnit.is_blank("gb", PackedByteArray([255, 0])), SaveUnit.is_blank("n64", PackedByteArray([255, 0]))], [true, false, false], "blank or not")


func _card(codes: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(128 << 10)
	b[0] = 0x4D
	b[1] = 0x43
	for i in range(1, 16):
		b[i * 128] = 0xA0
	for i in codes.size():
		b[(i + 1) * 128] = 0x51
		var name_: PackedByteArray = ("BE" + codes[i] + "SAVE").to_ascii_buffer()
		for k in name_.size():
			b[(i + 1) * 128 + 10 + k] = name_[k]
	return b


func cards() -> void:
	var g := game("/roms/psx/Moon.cue")
	g.system = "psx"
	var at := "user://saves/psx/saves/Moon"
	SafeFile.write(at + ".srm", _card([]))
	t.eq(read(g).is_empty(), true, "a memory card with nothing on it is no save")
	SafeFile.write(at + ".srm", _card(["SLES-00001", "SLES-00001"]))
	SafeFile.write(at + ".1.mcr", _card([]))
	t.eq([read(g).why, read(g).files.keys()], ["", ["srm"]], "one with two saves of the same game, and an empty second one")
	SafeFile.write(at + ".srm", _card(["SLES-00001", "SLES-00002"]))
	t.eq(read(g).why, "card", "one with another game's save stays out")


func packing() -> void:
	var one := SaveUnit.pack({"srm": bytes("a")}, "Moon: the/best?", "user://romm/coming/p.zip")
	t.eq([one[0], one[1] == bytes("a"), one[2], one[3]], ["Moon_ the_best_.srm", true, SaveUnit.md5(bytes("a")), "SINGLE"], "one file goes as it is")
	var files := {"srm": bytes("a"), "rtc": bytes("clock")}
	var two := SaveUnit.pack(files, "Moon", "user://romm/coming/p.zip")
	t.eq([two[0], two[2], two[3]], ["Moon (save %s).zip" % SaveUnit.md5(bytes("a")).left(12), ("save.rtc:%s\nsave.srm:%s" % [SaveUnit.md5(bytes("clock")), SaveUnit.md5(bytes("a"))]).md5_text(), "MULTI"], "two go as a zip, with RomM's own hash")
	var at := "user://romm/coming/u"
	SafeFile.write(at, two[1])
	t.eq(SaveUnit.unpack(at, two[0], "MULTI", two[2], "snes"), files, "and come out the same")
	t.eq(SaveUnit.unpack(at, two[0], "MULTI", "0".repeat(32), "snes"), {}, "not with another hash")
	t.eq(SaveUnit.unpack(at, two[0], "MULTI", two[2], "n64"), {}, "not for a system without such files")
	t.eq([SaveUnit.expands_to(two[1]), SaveUnit.expands_to(bytes("no zip")) > SaveUnit.MOST], [bytes("a").size() + bytes("clock").size(), true], "how large it gets is known before")
	SafeFile.write(at, bytes("a"))
	t.eq([SaveUnit.unpack(at, "x.srm", "SINGLE", SaveUnit.md5(bytes("a")), "snes").keys(), SaveUnit.unpack(at, "x.exe", "SINGLE", SaveUnit.md5(bytes("a")), "snes"), SaveUnit.unpack(at, "x.srm", "SINGLE", "1".repeat(32), "snes")], [["srm"], {}, {}], "a single one: its ending and its hash decide")
	for bad: String in ["../save.srm", "a/save.srm", "save.sh"]:
		var z := ZIPPacker.new()
		z.open(ProjectSettings.globalize_path(at))
		z.start_file(bad)
		z.write_file(bytes("a"))
		z.close_file()
		z.close()
		t.eq(SaveUnit.unpack(at, "x.zip", "MULTI", ("%s:%s" % [bad, SaveUnit.md5(bytes("a"))]).md5_text(), "snes"), {}, "a zip with " + bad)


func names() -> void:
	t.eq([SaveUnit.end_of("Moon [2026-12-30_05-56-30-351].srm", "snes"), SaveUnit.end_of("a.1.MCR", "psx"), SaveUnit.end_of("a.1.mcr", "snes"), SaveUnit.end_of("srm", "snes")], ["srm", "1.mcr", "", ""], "endings")
	t.eq([SaveUnit.tagged("Moon (save 0123456789ab) [2026].state"), SaveUnit.tagged("Moon (save none).state"), SaveUnit.tagged("Moon.state")], ["0123456789ab", "none", ""], "which save a state says it belongs to")
	t.eq([SaveUnit.safe("..\r\n\"x\"; é"), SaveUnit.safe("///"), SaveUnit.safe("a".repeat(300)).length()], ["___x__ é", "___", 80], "names for the server")


# ---- what the server says


static func snap(id: int, save: String, state := "", core := "snes9x", more := {}) -> Dictionary:
	var out := {"id": id, "created_at": "2026-12-30T05:56:30.2+00:00", "device": {"id": "d", "name": "Uchii on Legion Go"}, "save": null, "states": {}}
	if save != "":
		out.save = {"id": id, "file_name": "x.srm", "file_size_bytes": 10, "content_hash": save.md5_text(), "shape": "SINGLE", "format": "native", "emulator": "retroarch", "core": core}
		out.save.merge(more, true)
	if state != "":
		out.states = {core: {"uchii": {"id": id, "file_name": "x (save %s).state" % (save.md5_text().left(12) if save != "" else "none"), "file_size_bytes": 10, "content_hash": state.md5_text(), "screenshot": {"id": 4}}}}
	return out


func snapshots() -> void:
	var s := SaveSnap.from(snap(3, "a", "b"))
	t.eq([s.id, s.by, s.at, s.save(), s.state_for("snes9x")[3], s.state_for("bsnes")], [3, "Uchii on Legion Go", 1798610190, "a".md5_text(), "b".md5_text(), []], "a snapshot")
	var handed := snap(4, "c", "b")
	handed.states.snes9x.uchii.file_name = "x (save %s).state" % "a".md5_text().left(12)
	t.eq(SaveSnap.from(handed).state_for("snes9x"), [], "a state that RomM handed on to a newer save does not count")
	t.eq([s.fits("snes", "snes9x"), s.fits("snes", "bsnes"), SaveSnap.from(snap(1, "a", "", "mgba")).fits("snes", "snes9x")], [true, true, false], "which core wrote it")
	t.eq([SaveSnap.from(snap(1, "a", "", "genesis_plus_gx")).fits("megadrive", "picodrive"), SaveSnap.from(snap(1, "a", "", "picodrive")).fits("megadrive", "picodrive")], [false, true], "cores that write the same save differently")
	for more: Dictionary in [{"format": "neutral"}, {"file_name": "x.sav"}, {"file_size_bytes": 1 << 30}, {"shape": "FOLDER"}, {"shape": "MULTI", "file_name": "x.zip"}]:
		t.eq(SaveSnap.from(snap(1, "a", "", "snes9x", more)).fits("snes", "snes9x"), false, "of no use: %s" % more)
	for bad: Variant in [null, [], {}, {"id": "3"}, {"id": -1}, snap(1, "a", "", "", {"content_hash": "zz"}), snap(1, "a", "", "", {"id": 0}), {"id": 1, "save": "x"}, {"id": 1, "save": []}]:
		t.eq(SaveSnap.from(bad), null, "no snapshot: %s" % str(bad).left(30))
	t.eq(SaveSnap.from({"id": 1, "save": null, "states": {"snes9x": {"uchii": "x", "1": {"id": 1, "content_hash": 3}}, "b": 4}, "device": 3}).states, {}, "odd states are passed over")


static func channel(id: String, label: String, current: Variant = null, made := "2026-01-01") -> Dictionary:
	return {"id": "%s-0000-0000-0000-000000000000" % id.repeat(8), "label": label, "is_own": true, "rom_file_id": 5, "created_at": made, "current": current}


func channels() -> void:
	var read_ := func(all: Array) -> Array: return SaveChannel.read(all)
	var pick := func(all: Array, last := "") -> Array:
		var p := SaveChannel.pick(read_.call(all), last, "snes", "snes9x")
		return [p.channel.id.left(1) if p.channel else "", p.is_beside]
	t.eq(pick.call([]), ["", false], "none yet: the usual one is made")
	t.eq(pick.call([channel("a", "run"), channel("b", "Default", snap(1, "a"))]), ["b", false], "the usual one")
	t.eq(pick.call([channel("a", "default", snap(1, "a", "", "mgba"))]), ["", true], "it has a save of something else: ours goes beside")
	t.eq(pick.call([channel("a", "default", snap(1, "a")), channel("b", "Uchii", snap(2, "a"))], "a".repeat(8) + "-0000-0000-0000-000000000000"), ["b", false], "every device comes to the one beside")
	t.eq(pick.call([channel("b", "default", null, "2026-02"), channel("a", "default", null, "2026-03"), channel("c", "default", snap(1, "a"), "2026-04")]), ["c", false], "of two the one with something in it")
	t.eq(pick.call([channel("b", "default", null, "2026-02"), channel("a", "default", null, "2026-02")]), ["a", false], "else the same one everywhere")
	t.eq(pick.call([channel("a", "My run", snap(1, "a")), channel("b", "default")], "a".repeat(8) + "-0000-0000-0000-000000000000"), ["a", false], "one the player gave a name is followed")
	var foreign := channel("a", "default")
	foreign.is_own = false
	t.eq(read_.call([foreign]), [], "somebody else's is not ours")
	for bad: Variant in [null, {}, [3], [{"id": "x"}], [channel("a", "default", {"id": 0})]]:
		t.eq(SaveChannel.read(bad), null, "an odd answer is not an empty one: %s" % str(bad).left(30))


# ---- what is kept here


func notes() -> void:
	var file := "user://romm/test-saves.json"
	var n := SaveNotes.new(file)
	n.server = "http://nas"
	var one := n.of("snes/Moon")
	one.merge({"id": 7, "channel": "c", "was": ["a", "b"], "pins": [3], "waits": true}, true)
	t.eq(n.keep("snes/Moon", one), true, "a note is written")
	t.eq(SaveNotes.new(file).of("snes/Moon"), one, "and read again, with whole numbers")
	n.start_over("http://other")
	t.eq([SaveNotes.new(file).of("snes/Moon").id, SaveNotes.new(file).server], [0, "http://other"], "another server: as if for the first time")
	SafeFile.write_text(file, "{\"format\": 1, \"games\": {\"a\": 3, \"b\": {\"id\": \"x\", \"was\": [1, 2], \"waits\": 1, \"pins\": [0, \"x\", 4]}}}")
	t.eq([SaveNotes.new(file).has("a"), SaveNotes.new(file).of("b").was, SaveNotes.new(file).of("b").id, SaveNotes.new(file).of("b").pins], [false, [], 0, [4]], "what is odd in it counts as not known")
	SafeFile.write_text(file, "{\"format\": 1, \"ga")
	t.eq(SaveNotes.new(file).all(), {}, "a broken file is an empty one")
	DirAccess.remove_absolute(file)


func shelf() -> void:
	clean()
	SafeFile.write(STATES + "/Moon.state", bytes("s"))
	SafeFile.write(STATES + "/Moon.state.png", bytes("p"))
	var state := {"file": STATES + "/Moon.state", "slot": 0, "choice": "ra:snes9x", "md5": SaveUnit.md5(bytes("s"))}
	t.eq(SaveShelf.keep("snes", "Moon", {"srm": bytes("1")}, state, "", 100), true, "a save is put aside")
	SaveShelf.keep("snes", "Moon", {"srm": bytes("1")}, state, "", 200)
	t.eq(SaveShelf.all("snes", "Moon").size(), 1, "the same once more is not")
	var e: Dictionary = SaveShelf.all("snes", "Moon")[0]
	t.eq([SaveShelf.files_of(e), FileAccess.get_file_as_bytes(e.dir + "/state") == bytes("s"), FileAccess.file_exists(e.dir + "/state.png"), e.at], [{"srm": bytes("1")}, true, true, 100], "with everything that belongs to it")
	# The clock goes back a year in between.
	for i in range(2, 13):
		SaveShelf.keep("snes", "Moon", {"srm": bytes(str(i))}, {}, "", 1000 - i)
	t.eq(SaveShelf.all("snes", "Moon").map(func(x: Dictionary) -> int: return x.n), [12, 11, 10, 9, 8, 7, 6, 5], "the last ones stay, whatever the clock says")
	SaveShelf.keep("snes", "Moon", {"srm": bytes("5")}, {}, "", 1)
	t.eq(SaveShelf.all("snes", "Moon").map(func(x: Dictionary) -> int: return x.n), [13, 12, 11, 10, 9, 8, 7, 6], "one that was here again is the last one again")
	t.eq(SaveShelf.files_of(SaveShelf.all("snes", "Moon")[0]), {"srm": bytes("5")}, "with what was in it")
	t.eq(SaveShelf.all("snes", "Moon.2"), [], "another game has its own")
	e = SaveShelf.all("snes", "Moon")[0]
	SafeFile.write(e.dir + "/save.srm", bytes("damaged"))
	t.eq(SaveShelf.files_of(e), {}, "a damaged one is not used")
	t.eq(SaveShelf.keep("snes", "Moon", {"srm": bytes("x")}, {"file": STATES + "/none", "slot": 0, "choice": "", "md5": "0"}, "", 1), false, "what cannot be kept whole is not kept")
	t.eq(SaveShelf.all("snes", "Moon").size(), 8, "and leaves nothing behind")
	# On Windows a scanner can be at one of the new files for a moment.
	var was := [SafeFile.in_two_steps, 2]
	SafeFile.in_two_steps = true
	SafeFile.stand_in = func(from: String, to: String) -> Error:
		if DirAccess.dir_exists_absolute(from) and was[1] > 0:
			was[1] -= 1
			return FAILED
		return DirAccess.rename_absolute(from, to)
	t.eq([SaveShelf.keep("snes", "Held", {"srm": bytes("x")}, {}, "", 1), SaveShelf.all("snes", "Held").size(), was[1]], [true, 1, 0], "a folder that is held for a moment gets its name after that")
	SafeFile.stand_in = Callable()
	SafeFile.in_two_steps = was[0]


func _to(g: Game, files: Dictionary, state := {}) -> Dictionary:
	var now := read(g)
	return {"system": g.system, "path": g.path, "key": g.key(), "choice": "ra:snes9x", "states": true, "here": [now.save, now.state], "files": files, "state": state}


func placing() -> void:
	clean()
	var g := game()
	SafeFile.write(DIR + "/Moon.srm", bytes("old"))
	SafeFile.write(STATES + "/Moon.state", bytes("a state of the player's own"))
	SafeFile.write("user://romm/coming/state", bytes("new state"))
	var state := {"file": "user://romm/coming/state", "md5": SaveUnit.md5(bytes("new state"))}
	var to := _to(g, {"srm": bytes("new")}, state)
	var p := SavePlace.prepare(to)
	t.eq([p[0], read(g).save], ["ok", SaveUnit.md5(bytes("old"))], "until the last step nothing has changed")
	t.eq(SavePlace.finish(p[1]), [SaveUnit.md5(bytes("new")), SaveUnit.md5(bytes("new state"))], "then both are here")
	t.eq(SavePlace.finish(p[1]), [SaveUnit.md5(bytes("new")), SaveUnit.md5(bytes("new state"))], "once more does no harm")
	t.eq(FileAccess.get_file_as_bytes(STATES + "/Moon.state") == bytes("a state of the player's own"), true, "the player's own state is untouched")
	t.eq(SaveShelf.files_of(SaveShelf.all("snes", "Moon")[0]), {"srm": bytes("old")}, "and the old save is an earlier one")
	t.eq(FileAccess.get_file_as_bytes(starts_with(g)) == bytes("new state"), true, "the game starts at that state")
	to = _to(g, {"srm": bytes("newer")})
	SafeFile.write(DIR + "/Moon.srm", bytes("somebody plays"))
	t.eq([SavePlace.prepare(to)[0], read(g).save], ["inuse", SaveUnit.md5(bytes("somebody plays"))], "a save that changed meanwhile is left alone")
	to = _to(g, {"srm": bytes("newer")}, {"file": "user://romm/coming/none", "md5": "0"})
	t.eq([SavePlace.prepare(to)[0], FileAccess.file_exists(DIR + "/Moon.srm.coming")], ["full", false], "if one part cannot be written nothing is")
	for bad: Dictionary in [{}, p[1].merged({"moves": [["/etc/a.coming", "/etc/a"]]}, true), p[1].merged({"moves": [["user://saves/snes/../../x.coming", "user://saves/snes/../../x"]]}, true), p[1].merged({"system": "none"}, true)]:
		t.eq(SavePlace.finish(bad), [], "a note that leads elsewhere is not followed")


## Nothing of the one before is left beside the other.
func no_mix() -> void:
	clean()
	var g := game()
	SafeFile.write(DIR + "/Moon.srm", bytes("old"))
	SafeFile.write(DIR + "/Moon.rtc", bytes("clock"))
	SafeFile.write("user://romm/coming/state", bytes("new state"))
	SavePlace.finish(SavePlace.prepare(_to(g, {"srm": bytes("new")}))[1])
	t.eq(read(g).files, {"srm": bytes("new"), "rtc": bytes("clock")}, "the clock may stay")
	var state := {"file": "user://romm/coming/state", "md5": SaveUnit.md5(bytes("new state"))}
	t.eq(SavePlace.finish(SavePlace.prepare(_to(g, {}, state))[1]), ["", SaveUnit.md5(bytes("new state"))], "a state without a save does not come beside ours")
	t.eq([SaveShelf.files_of(SaveShelf.all("snes", "Moon")[0]), FileAccess.file_exists(DIR + "/Moon.rtc")], [{"srm": bytes("new"), "rtc": bytes("clock")}, false], "which is put aside")
	# A folder in its place: that never works, so nothing waits for it.
	var was := SafeFile.in_two_steps
	for two: bool in [false, true]:
		SafeFile.in_two_steps = two
		SafeFile.write(DIR + "/Moon.srm", bytes("old"))
		SafeFile.write("user://romm/coming/state", bytes("new state"))
		var p := SavePlace.prepare(_to(g, {"srm": bytes("new")}, state))
		DirAccess.remove_absolute(DIR + "/Moon.srm")
		SafeFile.write(DIR + "/Moon.srm/in the way", bytes("x"))
		t.eq([SavePlace.finish(p[1]), p[1].has("then"), FileAccess.file_exists(DIR + "/Moon.srm.coming"), FileAccess.file_exists(KeptState.file(g))], [[], false, false, false], "if the save cannot get its place, the state does not either, in two steps: %s" % two)
		t.wipe(ProjectSettings.globalize_path(DIR + "/Moon.srm"))
	SafeFile.in_two_steps = was
	t.wipe(ProjectSettings.globalize_path(DIR + "/Moon.srm"))


## Uchii is ended at every point of the last step.
func cut_short() -> void:
	for after in 4:
		clean()
		var g := game()
		SafeFile.write(DIR + "/Moon.srm", bytes("old"))
		SafeFile.write("user://romm/coming/state", bytes("new state"))
		var p := SavePlace.prepare(_to(g, {"srm": bytes("new")}, {"file": "user://romm/coming/state", "md5": SaveUnit.md5(bytes("new state"))}))
		# What a file says once it was written and read again.
		var note: Dictionary = JSON.parse_string(JSON.stringify(p[1]))
		for i in after:
			var m: Array = note.moves[i]
			if m[0] != "" and i < note.moves.size():
				DirAccess.rename_absolute(m[0], m[1])
		t.eq(SavePlace.finish(note), [SaveUnit.md5(bytes("new")), SaveUnit.md5(bytes("new state"))], "ended after %d files, the next start finishes it" % after)


## A full drive can keep a note from being taken back. The next start of Uchii
## then does all of it again.
func played_since() -> void:
	for is_old: bool in [false, true]:
		clean()
		var g := game()
		SafeFile.write(DIR + "/Moon.srm", bytes("old"))
		SafeFile.write("user://romm/coming/state", bytes("new state"))
		var note: Dictionary = SavePlace.prepare(_to(g, {}, {"file": "user://romm/coming/state", "md5": SaveUnit.md5(bytes("new state"))}))[1]
		if is_old:
			for k: String in ["was", "new", "save"]:
				note.erase(k)
		note = JSON.parse_string(JSON.stringify(note))
		t.eq([SavePlace.finish(note.duplicate(true)).size(), FileAccess.file_exists(DIR + "/Moon.srm")], [2, false], "only a place comes back, without a save")
		SafeFile.write(DIR + "/Moon.srm", bytes("played since"))
		t.eq([SavePlace.finish(note), FileAccess.get_file_as_bytes(DIR + "/Moon.srm") == bytes("played since")], [[], true], "what the player saved since is not taken away, with a note of 0.8.0: %s" % is_old)


## The notes are only there under their other name, and cannot get their own yet.
func held_notes() -> void:
	clean()
	var was := [SafeFile.in_two_steps, SafeFile.stand_in, SafeFile.failed]
	var file := "user://test-held-notes.json"
	SafeFile.write_text(file + SafeFile.PART, JSON.stringify({"format": SaveNotes.FORMAT, "server": "here", "last": 7, "games": {}}))
	SafeFile.write_text(KeptState.NOTES + SafeFile.PART, JSON.stringify({"games": {"a": {"x": "y"}}, "cannot": {}}))
	SafeFile.write_text(Ps2Disc.NOTES + SafeFile.PART, JSON.stringify({"a": "b"}))
	for f: String in [KeptState.NOTES, Ps2Disc.NOTES]:
		DirAccess.remove_absolute(f)
	SafeFile.failed = Callable()
	SafeFile.in_two_steps = true
	SafeFile.stand_in = func(_from: String, _to: String) -> Error: return FAILED
	t.eq([SaveNotes.new(file).server, KeptState.notes().games.has("a"), Ps2Disc._notes().get("a")], ["here", true, "b"], "notes that are held are read where they are")
	SafeFile.stand_in = was[1]
	SafeFile.in_two_steps = was[0]
	SafeFile.failed = was[2]
	for f: String in [file, KeptState.NOTES, Ps2Disc.NOTES]:
		for end: String in [SafeFile.PART, ""]:
			DirAccess.remove_absolute(f + end)
		SafeFile.mend(f)


## A shell must not read what a game is called.
func odd_names() -> void:
	if OS.get_name() != "Linux":
		return
	clean()
	for name_: String in ["Plain", "Ca$h Race", "Moon $(echo ran) `echo ran`", "A \\ \"B\""]:
		var g := game("/roms/snes/%s.sfc" % name_)
		SafeFile.write(KeptState.file(g), bytes("fetched"))
		SafeFile.write(InGame.state_file("retroarch", g, 1), bytes("from the future"))
		t.touch(InGame.state_file("retroarch", g, 1).replace("\\", "\\\\").replace("$", "\\$").replace("`", "\\`").replace("\"", "\\\""), int(Time.get_unix_time_from_datetime_string("2030-01-01")))
		SaveState.took("ra:snes9x", g, InGame.CLOSED)
		t.eq(FileAccess.get_modified_time(KeptState.file(g)) > FileAccess.get_modified_time(InGame.state_file("retroarch", g, 1)), true, "the state of \"%s\" gets its time" % name_)
		g.system = "ps2"
		var slot := Pcsx2State.folder() + "/SLES-00001 (0123ABCD).01.p2s"
		SafeFile.write(KeptState.file(g), bytes("fetched"))
		SafeFile.write(slot, bytes("from the future"))
		t.touch(slot, int(Time.get_unix_time_from_datetime_string("2030-01-01")))
		SaveState.took("pcsx2", g, InGame.CLOSED, "SLES-00001 (0123ABCD)")
		t.eq(FileAccess.get_modified_time(KeptState.file(g)) > FileAccess.get_modified_time(slot), true, "on a PlayStation 2 as well: \"%s\"" % name_)
	t.eq(DirAccess.get_files_at("user://saves/snes/closed").size(), 4, "and no other file appears")
	t.wipe(ProjectSettings.globalize_path("user://saves/ps2"))
	DirAccess.remove_absolute(KeptState.NOTES)
	var dir := OS.get_user_data_dir() + "/test-pipes $(echo ran)"
	DirAccess.make_dir_recursive_absolute(dir)
	t.eq([InGame.door(dir) != "", DisplayKeys._make_pipe(dir + "/keys"), DirAccess.get_files_at(dir).size()], [true, true, 2], "nor what a folder of the player is called")
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)
