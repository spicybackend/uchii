extends RefCounted
## Checks for taking one PlayStation 2 game's save off a memory card and putting
## another in its place. Above all: whatever happens, no save is lost, and the
## other games on the card stay as they are to the last byte.

const M := preload("res://tests/ps2_made.gd")

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-ps2"
var g: Game
var second: Game


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	Prefs.write("emulators/settings", {"pcsx2": "ours"})
	g = M.game(base + "/roms/ps2/Moon (Europe).iso")
	second = M.game(base + "/roms/ps2/Sun (USA).iso")
	parity()
	words()
	replacing()
	several_folders()
	full()
	many_folders()
	odd_cards()
	for one: Callable in [discs, finding, kinds_of_cards, own_cards, placing, disturbed, held, reaches_the_drive, another_card_since, begun_anew, cut_short, kept_cards, units, shelf, somebody_runs]:
		clean(t)
		Ps2Saves.stand_in = func() -> bool: return false
		SafeFile.write(g.path, M.disc(M.A))
		SafeFile.write(second.path, M.disc(M.B))
		one.call()
	Ps2Saves.stand_in = Callable()
	clean(t)
	t.wipe(base)
	Prefs.write("emulators/settings", {})


static func clean(t_: SceneTree) -> void:
	for dir: String in ["user://saves/ps2", "user://emulators/pcsx2", "user://earlier", "user://romm/coming", Ps2Saves.BEFORE]:
		t_.wipe(ProjectSettings.globalize_path(dir))
	for f: String in [Ps2Disc.NOTES, KeptState.NOTES, SaveNotes.FILE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _card(n := 1) -> String:
	return Pcsx2State.cards() + "/Mcd00%d.ps2" % n


func _read(of := g) -> SaveUnit.Here:
	return SaveUnit.read("ps2", of.path, of.key(), "pcsx2", false)


func _to(files: Dictionary, here: Array, of := g) -> Dictionary:
	return {"system": "ps2", "path": of.path, "key": of.key(), "choice": "pcsx2", "states": false, "here": here, "files": files, "state": {}}


# ---- the card itself


func parity() -> void:
	var page := PackedByteArray()
	page.resize(512)
	t.eq(Ps2Image.check(page).hex_encode(), "777f7f777f7f777f7f777f7f00000000", "the bytes for finding errors of an empty page, as PCSX2 has them")
	var head := Ps2Image.fresh().slice(0, 528)
	t.eq(Ps2Image.is_checked(head.slice(0, 512), head.slice(512)), true, "and of one with something in it")
	head[7] ^= 4
	t.eq(Ps2Image.is_checked(head.slice(0, 512), head.slice(512)), false, "one bit is enough to notice")


## Two devices with the same save have to come to the same word.
func words() -> void:
	var a := Ps2Image.read(M.card({M.A: M.one("level 1")}))
	# Another order, another place, another time.
	var b := Ps2Image.read(M.card({M.B: M.other(), M.A: M.one("first".repeat(999)), "x": M.pack({"BESLES-00003": {"a": "b"}})}))
	b.replace(M.A, M.one("level 1", 20))
	b = Ps2Image.read(b.bytes())
	t.eq([Ps2Pack.mark(a.take(M.A)) == Ps2Pack.mark(b.take(M.A)), a.take(M.A) == b.take(M.A)], [true, false], "the same save is the same on every card, whenever and wherever it was written")
	t.eq(Ps2Pack.mark(M.one("level 1")) == Ps2Pack.mark(M.one("level 2")), false, "and another one is not")
	t.eq(Ps2Pack.mark(M.pack({M.FOLDER_A: {"a": "1"}, "BESLES-00001X": {"b": "2"}})), Ps2Pack.mark(M.pack({"BESLES-00001X": {"b": "2"}, M.FOLDER_A: {"a": "1"}})), "nor does the order of its folders count")
	t.eq([Ps2Pack.mark(M.pack({M.FOLDER_A: {}})), Ps2Pack.mark(PackedByteArray())], ["", ""], "folders with nothing in them are no save")
	var at := Ps2Pack.at(M.one("x"))
	t.eq(Time.get_datetime_string_from_unix_time(at), "2026-06-05T03:00:30", "a console's clock runs on Japanese time")


func replacing() -> void:
	var raw := M.card({M.B: M.other(), M.A: M.pack({M.FOLDER_A: {"save": "old".repeat(2000)}, "BESLES-00001SYS": {"s": "1"}}), "x": M.pack({"BADATA-SYSTEM": {"history": "h"}})})
	var before := Ps2Image.read(raw)
	var new := M.one("new".repeat(5000))
	var i := Ps2Image.read(raw)
	t.eq(i.replace(M.A, new), true, "a save goes on a card that has others")
	var after := i.bytes()
	t.eq(Ps2Saves.is_right(raw, after, M.A, new), true, "read again it is right")
	var j := Ps2Image.read(after)
	t.eq([j.take(M.A) == new, j.folders.map(func(f: Ps2Image.Folder) -> String: return f.name)], [true, [M.FOLDER_B, M.FOLDER_A, "BADATA-SYSTEM"]], "the game has the new save only")
	t.eq([j.take(M.B) == before.take(M.B), j.lost()], [true, 0], "the other game has what it had, and nothing is left over")
	# PCSX2's own reading has to agree with ours.
	SafeFile.write(base + "/a.ps2", raw)
	SafeFile.write(base + "/b.ps2", after)
	t.eq(Ps2Card.changed({"c": Ps2Card.of_file(base + "/a.ps2")}, {"c": Ps2Card.of_file(base + "/b.ps2")}), [M.FOLDER_A, "BESLES-00001SYS"], "no other folder counts as changed")
	t.eq(raw.slice(528, 536) == after.slice(528, 536), false, "PCSX2 sees that it is another card than the one of its states")
	# Each of these has to be noticed.
	var bad := []
	for at: int in [0x30, 528 * 2 * 9 + 9]:
		var b := after.duplicate()
		b[at] ^= 1
		bad.append(Ps2Saves.is_right(raw, b, M.A, new))
	var moved := Ps2Image.read(after)
	moved.replace(M.B, M.other("something else"))
	bad.append(Ps2Saves.is_right(raw, moved.bytes(), M.A, new))
	bad.append(Ps2Saves.is_right(raw, raw, M.A, new))
	bad.append(Ps2Saves.is_right(raw, after, M.A, M.one("another")))
	t.eq(bad, [false, false, false, false, false], "anything wrong on the new card is noticed")
	# Away and back.
	i = Ps2Image.read(after)
	i.replace(M.A, PackedByteArray())
	t.eq([Ps2Image.read(i.bytes()).has(M.A), Ps2Image.read(i.bytes()).take(M.B) == before.take(M.B)], [false, true], "a game's folders can go, and only those")


## A game can have a folder for each of its slots, and the other device others.
func several_folders() -> void:
	var of := func(names: Array) -> PackedByteArray:
		var out := {}
		for n: String in names:
			out["BESLES-00001" + n] = {"d": n.repeat(700)}
		return M.pack(out)
	for pair: Array in [[["2"], ["1", "2"]], [["2", "3"], ["1", "2"]], [["3", "1"], ["1", "2", "3"]], [["1", "2"], ["2"]], [["1"], ["4", "5"]]]:
		var raw := M.card({M.B: M.other(), M.A: of.call(pair[0])})
		var i := Ps2Image.read(raw)
		t.eq([i.replace(M.A, of.call(pair[1])), Ps2Saves.is_right(raw, i.bytes(), M.A, of.call(pair[1]))], [true, true], "folders %s in the place of %s" % [pair[1], pair[0]])


func full() -> void:
	var raw := M.card({M.B: M.pack({M.FOLDER_B: {"data": "x".repeat(7000 * 1024)}}), M.A: M.one("old")})
	var i := Ps2Image.read(raw)
	t.eq(i.replace(M.A, M.one("y".repeat(1500 * 1024))), false, "what does not fit is not put on")
	i = Ps2Image.read(raw)
	t.eq([i.replace(M.A, M.one("y".repeat(900 * 1024))), Ps2Saves.is_right(raw, i.bytes(), M.A, M.one("y".repeat(900 * 1024)))], [true, true], "what just fits is")


## The top folder grows, and gaps are used again.
func many_folders() -> void:
	var all := {}
	for n in 25:
		all["SLES-%05d" % (100 + n)] = M.pack({"BESLES-%05d" % (100 + n): {"a": "n%d" % n, "b": "", "c": "z".repeat(1024)}})
	var raw := M.card(all)
	var i := Ps2Image.read(raw)
	t.eq([i.folders.size(), all.keys().all(func(s: String) -> bool: return i.take(s) == all[s])], [25, true], "a card with many games, with empty files and whole kilobytes")
	i.replace("SLES-00105", PackedByteArray())
	i = Ps2Image.read(i.bytes())
	i.replace(M.A, M.one("new"))
	var after := Ps2Image.read(i.bytes())
	t.eq([after.folders.size(), after.folders[5].name, after.lost()], [25, M.FOLDER_A, 0], "a place that is free is used again")


## Nothing that we do not know in every detail is ever changed.
func odd_cards() -> void:
	var good := M.card({M.A: M.one("x"), M.B: M.other()})
	var odd := []
	for change: Array in [[0x28, 1], [0x2C, 8], [0x30, 99], [0x34, 0], [0x3C, 7], [0x50, 4000], [0xD0, 5]]:
		var b := good.duplicate()
		b.encode_u32(change[0], change[1])
		odd.append(Ps2Image.read(b))
	t.eq(odd, [null, null, null, null, null, null, null], "a head that says something else")
	var tangled := Ps2Image.read(good)
	var f := tangled.folders[0]
	var e := f.files[0][0].duplicate() as PackedByteArray
	e.encode_u32(0x10, tangled.folders[1].files[0][1][0])
	tangled._put_entry(f.chain, 2, e)
	t.eq(Ps2Image.read(tangled.bytes()), null, "two files in the same place")
	var spare := good.duplicate()
	spare[1022 * 16 * 528] = 0
	t.eq(Ps2Image.read(spare), null, "a card that was in the middle of something")
	t.eq([Ps2Image.read(good.slice(0, -528)), Ps2Image.read(PackedByteArray())], [null, null], "half of one, and none")
	var old := good.duplicate()
	# As the consoles of PCSX2's first BIOS write it.
	old.encode_u32(0x38, 8176)
	var sums := Ps2Image.check(old.slice(0, 512))
	for k in 16:
		old[512 + k] = sums[k]
	var i := Ps2Image.read(old)
	t.eq([i != null and i.take(M.A) == M.one("x"), i != null and i.replace(M.A, M.one("z"))], [true, true], "older consoles write another end, which is fine")


# ---- a game and its card


func discs() -> void:
	t.eq([Ps2Disc.of(g.path), Ps2Disc.of(second.path)], [M.A, M.B], "a disc says its number")
	t.eq(["SLES_123.45", "sles-12345", "SLPM12345", "SLES-1234", "", "../x", "SLES-123456"].map(Ps2Disc.clean), ["SLES-12345", "SLES-12345", "SLPM-12345", "", "", "", ""], "only a number of that shape counts")
	var packed := base + "/roms/ps2/Packed.chd"
	t.put(packed, "chd")
	t.eq(Ps2Disc.of(packed), "", "a packed one cannot be read")
	Ps2Disc.learn([[packed, "SLES-77777"]])
	t.eq(Ps2Disc.of(packed), "SLES-77777", "the server knows it")
	Ps2Disc.ran(packed, "SLES-88888 (0123ABCD)")
	Ps2Disc.learn([[packed, "SLES-77777"]])
	t.eq(Ps2Disc.of(packed), "SLES-88888", "but what PCSX2 said counts more")
	t.put(packed, "another game")
	t.eq(Ps2Disc.of(packed), "", "another file with that name is another game")
	t.eq(RomSniff.system_of(g.path), "ps2", "the system is still told by it")


func finding() -> void:
	t.eq([_read().is_empty(), _read().why, SaveUnit.is_any("ps2", g.path)], [true, "", false], "no card yet, so no save")
	SafeFile.write(_card(), M.card({M.A: M.one("one"), M.B: M.other()}))
	var h := _read()
	t.eq([h.save, h.card, h.why, h.files.keys()], [Ps2Pack.mark(M.one("one")), 1, "", ["psu"]], "a game's save is found among the others")
	SafeFile.write(_card(2), M.card({M.A: M.one("one")}))
	t.eq(_read().why, "two_cards", "on both cards nobody knows which one counts")
	SafeFile.write(_card(2), M.card({M.B: M.other()}))
	t.eq([_read().why, _read(second).why], ["", "two_cards"], "which is about that game only")
	DirAccess.remove_absolute(_card())
	SafeFile.write(_card(2), M.card({M.A: M.one("one")}))
	t.eq(_read().card, 2, "the second slot is fine")
	SafeFile.write(_card(2), M.card({M.A: M.pack({M.FOLDER_A: {"a": ""}})}))
	t.eq(_read().is_empty(), true, "a folder without anything in it is no save")
	SafeFile.write(base + "/roms/ps2/Moon again.iso", M.disc(M.A))
	t.eq(Ps2Disc.of(base + "/roms/ps2/Moon again.iso"), M.A, "a second copy of the game")
	t.eq([_read().why, _read(second).why], ["twice", ""], "two games never claim one save")
	DirAccess.remove_absolute(base + "/roms/ps2/Moon again.iso")
	t.eq(_read().why, "", "until one of them is gone")
	t.put(base + "/roms/ps2/New.chd", "x")
	t.eq(SaveUnit.read("ps2", base + "/roms/ps2/New.chd", "", "pcsx2", false).why, "disc", "without the number of its disc nothing is claimed")


func kinds_of_cards() -> void:
	var good := M.card({M.A: M.one("one")})
	var bare := PackedByteArray()
	for p in good.size() / 528:
		bare.append_array(good.slice(p * 528, p * 528 + 512))
	var here := Ps2Pack.mark(M.one("one"))
	SafeFile.write(_card(), bare)
	t.eq([_read().why, SavePlace.prepare(_to({"psu": M.one("two")}, [here, ""]))[0]], ["odd_card", "inuse"], "a card without the bytes for finding errors is left alone")
	SafeFile.write(_card(), "no card".repeat(1000).to_ascii_buffer())
	t.eq(_read().why, "odd_card", "and one that is broken")
	DirAccess.remove_absolute(_card())
	t.put(_card() + "/" + M.FOLDER_A + "/save", "x")
	t.eq(_read().why, "odd_card", "and one that is kept as a folder")
	t.eq([_read(second).why, Ps2Saves.prepare(second.path, M.other(), "")[0]], ["", "odd_card"], "where nothing is put in either")
	t.wipe(_card())
	# More files than any game makes. Put on with the writer itself.
	var most := Ps2Image.read(Ps2Image.fresh())
	most._add({"entry": M.entry(M.FOLDER_A, 0x8427, 0), "self": M.entry(".", 0x8427, 0), "parent": M.entry("..", 0x8427, 0), "files": range(999).map(func(n: int) -> Array: return [M.entry("f%d" % n, 0x8497, 1), "x".to_utf8_buffer()])}, -1)
	most._put_table()
	SafeFile.write(_card(), most.bytes())
	t.eq(_read().why, "odd_card", "a save of 999 files is not taken for none")
	# One bit that fell over in the save.
	var bad := good.duplicate()
	var i := Ps2Image.read(good)
	bad[(i._first + i.folders[0].files[1][1][0]) * 2 * 528] ^= 1
	SafeFile.write(_card(), bad)
	t.eq(_read().why, "odd_card", "a save with a fault in it is not sent")
	t.put(Pcsx2State._data() + "/inis/PCSX2.ini", "[MemoryCards]\nSlot1_Enable = false\nSlot2_Filename = Mine.ps2\n")
	t.eq(Ps2Saves.in_use(), ["", Pcsx2State.cards() + "/Mine.ps2"], "the cards are those PCSX2 uses")
	t.put(Pcsx2State._data() + "/inis/PCSX2.ini", "[MemoryCards]\nSlot1_Filename = ../../x.ps2\nSlot2_Filename = C:\\x.ps2\n")
	t.eq(Ps2Saves.in_use(), ["", ""], "and never one somewhere else")


## PCSX2 has settings for one game, which can name other cards.
func own_cards() -> void:
	SafeFile.write(_card(), M.card({M.A: M.one("before"), M.B: M.other()}))
	SafeFile.write(_card(2), M.card({}))
	SafeFile.write(Pcsx2State.cards() + "/Moon.ps2", M.card({M.A: M.one("its own")}))
	var file := Pcsx2State._data() + "/gamesettings/SLES-00001_0123ABCD.ini"
	for plain: String in ["[EmuCore/GS]\nupscale_multiplier = 2\n", "[MemoryCards]\nSlot1_Filename = Mcd001.ps2\nSlot2_Enable = true\n", "[MemoryCards]\nSlot1_Filename = Mcd002.ps2\nSlot2_Filename = Mcd001.ps2\n"]:
		t.put(file, plain)
		t.eq([_read().why, _read().save], ["", Ps2Pack.mark(M.one("before"))], "settings of one game that name no other card change nothing")
	t.put(file, "[MemoryCards]\nSlot1_Filename = Moon.ps2\n")
	t.eq([_read().why, _read().save, _read(second).why], ["own_card", Ps2Pack.mark(M.one("its own")), ""], "a game with a card of its own stays out, and that is the save it has")
	t.eq(SavePlace.prepare(_to({"psu": M.one("two")}, [_read().save, ""]))[0], "inuse", "nothing is put on any card for it")
	if not WindowsEmulators.is_here():
		# Something else the player keeps there.
		var backup := Pcsx2State._data() + "/gamesettings/backup.zip"
		t.put(backup, "x")
		FileAccess.set_unix_permissions(backup, 0)
		t.eq(Ps2Saves.can_play(g.path), true, "only settings are read there")
		DirAccess.remove_absolute(backup)
		for held_one: String in [_card(), Pcsx2State.cards() + "/Moon.ps2"]:
			FileAccess.set_unix_permissions(held_one, 0)
			t.eq([Ps2Saves.can_play(g.path), Ps2Saves.can_play(second.path)], [held_one == _card(), held_one != _card()], "only who uses a card waits for it: " + held_one.get_file())
			FileAccess.set_unix_permissions(held_one, 0x180)
	var found := SavesHere.read([g, second])
	t.eq(found.here[g.key()].why, "own_card", "and the list knows why")
	for off: String in ["Slot2_Enable = false", "Slot1_Filename = "]:
		t.put(file, "[MemoryCards]\n%s\n" % off)
		t.eq(_read().why, "own_card", "so does one with a slot turned off: " + off)
	t.put(Pcsx2State._data() + "/inis/PCSX2.ini", "[MemoryCards]\nSlot1_Filename = \n")
	t.eq(Ps2Saves.in_use(), ["", _card(2)], "a card that was taken out is not in use")


func placing() -> void:
	var before := M.card({M.B: M.other(), M.A: M.one("one")})
	SafeFile.write(_card(), before)
	var was := _read(second).save
	var got := SavePlace.prepare(_to({"psu": M.one("two")}, [_read().save, ""]))
	t.eq([got[0], FileAccess.get_file_as_bytes(_card()) == before, FileAccess.file_exists(_card() + SavePlace.PART)], ["ok", true, true], "first the new card lies beside the old one")
	t.eq(SavePlace.is_note(JSON.parse_string(JSON.stringify(got[1]))), true, "and that is noted")
	t.eq(SavePlace.finish(got[1]), [Ps2Pack.mark(M.one("two")), ""], "then it takes its place")
	t.eq([_read(second).save == was, FileAccess.file_exists(_card() + SavePlace.PART)], [true, false], "the other game keeps its save")
	t.eq(SavePlace.finish(got[1]), [Ps2Pack.mark(M.one("two")), ""], "doing it twice changes nothing")
	var e := SaveShelf.all("ps2", SaveUnit.stem(g.path))
	t.eq([e.size(), SaveShelf.files_of(e[0]).get("psu") == M.one("one")], [1, true], "the save from before is among the earlier ones")
	t.eq(FileAccess.get_file_as_bytes(Ps2Saves.BEFORE + "/Mcd001.ps2/1.ps2") == before, true, "and the whole card is kept")
	# The same progress again needs no new card.
	var now := FileAccess.get_md5(_card())
	got = SavePlace.prepare(_to({"psu": M.one("two", 22)}, [_read().save, ""]))
	t.eq([got[0], got[1].card, SavePlace.finish(got[1]).size(), FileAccess.get_md5(_card()) == now], ["ok", {}, 2, true], "the same save with another time changes no card")
	for i: int in [0, 1]:
		# None yet, and one that PCSX2 made but no game prepared.
		clean(t)
		if i == 1:
			var unused := PackedByteArray()
			unused.resize(8192 * 2 * 528)
			unused.fill(0xFF)
			SafeFile.write(_card(), unused)
		got = SavePlace.prepare(_to({"psu": M.one("two")}, ["", ""]))
		t.eq([got[0], SavePlace.finish(got[1]), _read().card], ["ok", [Ps2Pack.mark(M.one("two")), ""], 1], "on a new device the card is made")
	var long := M.pack({M.FOLDER_B: {"data": "x".repeat(7800 * 1024)}})
	SafeFile.write(_card(), M.card({M.B: long}))
	var md5 := FileAccess.get_md5(_card())
	t.eq([SavePlace.prepare(_to({"psu": M.one("y".repeat(999999))}, ["", ""]))[0], FileAccess.get_md5(_card()) == md5, FileAccess.file_exists(_card() + SavePlace.PART)], ["card_full", true, false], "a full card stays as it is")


## Somebody is at the card between the look and the last step.
func disturbed() -> void:
	SafeFile.write(_card(), M.card({M.A: M.one("one"), M.B: M.other()}))
	t.eq(SavePlace.prepare(_to({"psu": M.one("two")}, ["something else", ""]))[0], "inuse", "the save is not what it was when it was looked at")
	var got := SavePlace.prepare(_to({"psu": M.one("two")}, [_read().save, ""]))
	var newer := M.card({M.A: M.one("one"), M.B: M.other("played since")})
	SafeFile.write(_card(), newer)
	t.eq([SavePlace.finish(got[1]), FileAccess.get_file_as_bytes(_card()) == newer, FileAccess.file_exists(_card() + SavePlace.PART)], [[], true, false], "another game saved meanwhile: its card stays")
	got = SavePlace.prepare(_to({"psu": M.one("two")}, [_read().save, ""]))
	Ps2Saves.stand_in = func() -> bool: return true
	t.eq([SavePlace.finish(got[1]), FileAccess.get_file_as_bytes(_card()) == newer], [[], true], "PCSX2 was started meanwhile: the same")
	t.eq(SavePlace.prepare(_to({"psu": M.one("two")}, [_read().save, ""]))[0], "inuse", "nothing is begun while it runs")
	Ps2Saves.stand_in = func() -> bool: return false
	got = SavePlace.prepare(_to({"psu": M.one("two")}, [_read().save, ""]))
	var part := FileAccess.get_file_as_bytes(_card() + SavePlace.PART)
	part[9000] ^= 1
	SafeFile.write(_card() + SavePlace.PART, part)
	t.eq([SavePlace.finish(got[1]), FileAccess.get_file_as_bytes(_card()) == newer], [[], true], "the copy was damaged meanwhile: the same")


## Somebody else holds a file for a moment, as a virus scanner does.
func held() -> void:
	if WindowsEmulators.is_here():
		return
	SafeFile.write(_card(), M.card({M.A: M.one("one"), M.B: M.other()}))
	var here := _read().save
	var md5 := FileAccess.get_md5(_card())
	FileAccess.set_unix_permissions(_card(), 0)
	t.eq([_read().why, _read(second).why], ["unread", "unread"], "a card that cannot be read is not a missing one")
	t.eq([Ps2Saves.prepare(g.path, M.one("two"), "")[0], SavePlace.prepare(_to({"psu": M.one("two")}, ["", ""]))[0]], ["unread", "unread"], "so nothing takes its place")
	FileAccess.set_unix_permissions(_card(), 0x180)
	t.eq([FileAccess.get_md5(_card()) == md5, FileAccess.file_exists(_card() + SavePlace.PART), _read().save == here], [true, false, true], "and later it is as it was")
	for file: String in ["/inis/PCSX2.ini", "/gamesettings/SLES-00001_0123ABCD.ini"]:
		t.put(Pcsx2State._data() + file, "[MemoryCards]\nSlot1_Filename = Moon.ps2\n")
		FileAccess.set_unix_permissions(Pcsx2State._data() + file, 0)
		t.eq(_read().why, "unread", "nobody knows which card it is: " + file)
		DirAccess.remove_absolute(Pcsx2State._data() + file)
	# The state it writes as it ends.
	KeptState.begin("pcsx2", g, true)
	var state := Pcsx2State.folder() + "/SLES-00001 (0123ABCD)" + Pcsx2State.END
	t.put(state, "state")
	FileAccess.set_unix_permissions(state, 0)
	KeptState.finish("pcsx2", g, int(Time.get_unix_time_from_system()) - 60, true, true)
	t.eq(FileAccess.file_exists(state), true, "a place that cannot be read is not thrown away")


func reaches_the_drive() -> void:
	SafeFile.write(_card(), M.card({M.A: M.one("one"), M.B: M.other()}))
	var raw := FileAccess.get_file_as_bytes(_card())
	var p: Dictionary = SavePlace.prepare(_to({"psu": M.one("two")}, [_read().save, ""]))[1]
	var files := SavePlace._fresh(p.moves, p.card)
	t.eq([files.size(), files[0], FileAccess.get_file_as_bytes(files[1]) == raw], [2, ProjectSettings.globalize_path(_card() + SavePlace.PART), true], "the new card and the copy of the old one are on the drive before the old one goes")
	SavePlace.give_up(p)


## The card was away, and the player started a game without it.
func another_card_since() -> void:
	var dir := Ps2Saves.BEFORE + "/Mcd001.ps2"
	for since: Dictionary in [{"x": M.pack({"BEDATA-SYSTEM": {"history": "x"}})}, {M.A: M.one("on the new card")}]:
		clean(t)
		SafeFile.write(_card(), M.card({M.A: M.one("one"), M.B: M.other()}))
		var p: Dictionary = SavePlace.prepare(_to({"psu": M.one("two")}, [_read().save, ""]))[1]
		var whole := FileAccess.get_file_as_bytes(_card() + SavePlace.PART)
		SafeFile.write(_card(), M.card(since))
		var is_saved := since.has(M.A)
		t.eq([Ps2Saves.finish(p.card), FileAccess.get_file_as_bytes(_card()) == whole], [not is_saved, not is_saved], "a new card with a save stays, one with only what the console notes gives way, saved: %s" % is_saved)
		if is_saved:
			for i in 5:
				Ps2Saves._keep(_card(), ("card %d" % i).to_utf8_buffer())
			var all := Array(DirAccess.get_files_at(dir)).map(func(f: String) -> bool: return FileAccess.get_file_as_bytes(dir + "/" + f) == whole)
			t.eq([all.count(true), FileAccess.file_exists(_card() + SavePlace.PART)], [1, false], "and the one with all other games on it is kept for good")


## The same game, begun anew on the card that PCSX2 made: the same folder, and
## the years before are only in the copy.
func begun_anew() -> void:
	var whole := M.card({M.B: M.other("50 hours"), M.A: M.one("one")})
	SafeFile.write(_card() + SavePlace.PART, whole)
	SafeFile.write(_card(), M.card({M.B: M.other("first minute"), M.A: M.one("new")}))
	var got := SavePlace.prepare(_to({"psu": M.one("two")}, [_read().save, ""]))
	SavePlace.finish(got[1])
	var dir := Ps2Saves.BEFORE + "/Mcd001.ps2"
	var kept := Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.begins_with("was away") and FileAccess.get_file_as_bytes(dir + "/" + f) == whole)
	t.eq([got[0], kept.size(), _read(second).save], ["ok", 1, Ps2Pack.mark(M.other("first minute"))], "a copy with another save in the same folder is kept for good")
	# Others were put aside in the same second.
	var now := int(Time.get_unix_time_from_system())
	for i in 30:
		t.put("%s/was away %d.ps2" % [dir, now + i], "another %d" % i)
	SafeFile.write(_card() + SavePlace.PART, whole)
	Ps2Saves._put_aside(_card() + SavePlace.PART, Ps2Saves._read(_card()))
	var others := range(30).filter(func(i: int) -> bool: return FileAccess.get_file_as_string("%s/was away %d.ps2" % [dir, now + i]) == "another %d" % i)
	t.eq([others.size(), FileAccess.file_exists(_card() + SavePlace.PART), FileAccess.file_exists("%s/was away %d.ps2" % [dir, now + 30])], [30, false, true], "and takes the place of no other one")
	if WindowsEmulators.is_here():
		return
	SafeFile.write(_card() + SavePlace.PART, whole)
	FileAccess.set_unix_permissions(_card() + SavePlace.PART, 0)
	t.eq(Ps2Saves.mend(), false, "a copy that cannot be read still waits, so no game starts without a word")
	FileAccess.set_unix_permissions(_card() + SavePlace.PART, 0x180)
	t.eq([Ps2Saves.mend(), FileAccess.get_file_as_bytes(_card() + SavePlace.PART) == whole], [true, true], "and is whole after that")


func cut_short() -> void:
	var before := M.card({M.A: M.one("one"), M.B: M.other()})
	SafeFile.write(_card(), before)
	var got := SavePlace.prepare(_to({"psu": M.one("two")}, [_read().save, ""]))
	var n := SaveNotes.new()
	var note := n.of(SaveNotes.id_of(g))
	note.placing = got[1]
	n.keep(SaveNotes.id_of(g), note)
	var again: Dictionary = SaveNotes.new().of(SaveNotes.id_of(g)).placing
	t.eq(SavePlace.finish(again), [Ps2Pack.mark(M.one("two")), ""], "ended before the last step, the next start does it")
	# Windows takes the old card away first.
	SafeFile.write(_card(), before)
	got = SavePlace.prepare(_to({"psu": M.one("two")}, [_read().save, ""]))
	DirAccess.remove_absolute(_card())
	t.eq([SavePlace.finish(got[1]), _read(second).save], [[Ps2Pack.mark(M.one("two")), ""], Ps2Pack.mark(M.other())], "ended within it on Windows too")
	SafeFile.write(_card(), before)
	got = SavePlace.prepare(_to({"psu": M.one("two")}, [_read().save, ""]))
	DirAccess.remove_absolute(_card())
	Ps2Saves.stand_in = func() -> bool: return true
	t.eq([SavePlace.finish(got[1]), FileAccess.file_exists(_card() + SavePlace.PART)], [[], true], "and the only whole card is never thrown away")
	Ps2Saves.stand_in = func() -> bool: return false
	for bad: Dictionary in [{"card": "/etc/x"}, {"card": _card().get_base_dir() + "/../x", "old": "", "new": "0".repeat(32)}, {"card": _card(), "old": "", "new": "x"}]:
		t.eq(SavePlace.finish(got[1].merged({"card": bad}, true)), [], "a note that makes no sense does nothing")


func kept_cards() -> void:
	for i in 6:
		SafeFile.write(_card(), M.card({M.A: M.one("n%d" % i)}))
		SavePlace.finish(SavePlace.prepare(_to({"psu": M.one("there %d" % i)}, [_read().save, ""]))[1])
	t.eq(Ps2Saves._kept(Ps2Saves.BEFORE + "/Mcd001.ps2"), [4, 5, 6], "the last three whole cards are kept")
	t.eq(SaveShelf.all("ps2", SaveUnit.stem(g.path)).size(), 6, "and of the game itself the last eight")


## What goes to the server.
func units() -> void:
	SafeFile.write(_card(), M.card({M.B: M.other(), M.A: M.one("one")}))
	var p := SaveUnit.pack(_read().files, "Moon", base + "/x.zip")
	t.eq([p[0], p[1].size(), p[2] == SaveUnit.md5(p[1]), p[3]], ["Moon (save %s).ps2" % _read().save.left(12), 8650752, true, "SINGLE"], "a whole card with the save in its name")
	var alone := Ps2Image.read(p[1])
	t.eq([alone.folders.size(), alone.take(M.A) == M.one("one")], [1, true], "and only this game on it")
	t.eq(SaveUnit.pack(_read().files, "Moon", "")[2], p[2], "the same save makes the same card")
	SafeFile.write(base + "/in", p[1])
	t.eq(SaveUnit.unpack(base + "/in", p[0], "SINGLE", p[2], "ps2", M.A), {"psu": M.one("one")}, "and comes back the same")
	t.eq([SaveUnit.unpack(base + "/in", p[0], "SINGLE", p[2], "ps2", M.B), SaveUnit.unpack(base + "/in", p[0], "SINGLE", "0", "ps2", M.A)], [{}, {}], "not for another disc, nor when it is not what was sent")
	# As others send them, with more than one game.
	var theirs := M.card({M.B: M.other(), M.A: M.one("one")})
	SafeFile.write(base + "/in", theirs)
	t.eq(SaveUnit.unpack(base + "/in", "x.ps2", "SINGLE", SaveUnit.md5(theirs), "ps2", M.A), {"psu": M.one("one")}, "from a card with more on it only this game's save is taken")


func shelf() -> void:
	SafeFile.write(_card(), M.card({M.A: M.one("one"), M.B: M.other()}))
	t.eq(SaveShelf.keep("ps2", "Moon", _read().files, {}, "", 5), true, "a save goes to the earlier ones")
	var e: Dictionary = SaveShelf.all("ps2", "Moon")[0]
	t.eq([e.ends, SaveShelf.files_of(e)], [["psu"], {"psu": M.one("one")}], "and can be read again")
	var found := SavesHere.read([g, second])
	var o: SavesHere.One = found.here[g.key()]
	t.eq([o.size, o.card, o.word, found.together], [7, 1, _read().save, {}], "the list of saves tells each game's own")
	t.eq(found.here.has(second.key()), true, "for every game on the card")


func somebody_runs() -> void:
	Ps2Saves.stand_in = Callable()
	if WindowsEmulators.is_here():
		return
	var at := base + "/bin/PCSX2-test"
	t.put(at, "#!/bin/sh\nsleep 20\n")
	t.eq(Ps2Saves._is_pcsx2(OS.get_process_id()), false, "Uchii is not PCSX2")
	DirAccess.copy_absolute("/bin/sleep", at)
	FileAccess.set_unix_permissions(at, 0x1ED)
	var pid := OS.create_process(at, ["20"])
	OS.delay_msec(200)
	t.eq([Ps2Saves._is_pcsx2(pid), Ps2Saves.is_running()], [true, true], "a PCSX2 that somebody else started is seen")
	OS.kill(pid)
