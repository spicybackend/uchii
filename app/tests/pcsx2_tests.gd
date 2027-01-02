extends RefCounted
## Checks for saving a PlayStation 2 game as it closes: which state PCSX2 may
## start with, whose folders on a memory card changed, and that no card is cut
## short. The states and cards here are made up.

const WITH := "pcsx2"
const DISC := "SLES-00001 (0123ABCD)"
const OWN := "BESLES-00001GAME"
const OTHER := "BESLUS-20002SAVE"

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-pcsx2"
var g := Game.new()


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	_clean()
	g.store = "rom"
	g.system = "ps2"
	g.path = "/roms/ps2/Made-up game (Europe).iso"
	Prefs.write("emulators/settings", {"pcsx2": "ours", "retroarch": "ours"})
	whole()
	cards()
	broken_cards()
	whose()
	for one: Callable in [taking_in, clock_set_back, starting, damaged, apart, held, pads, other_games, own_folders, slots, clock_ahead, left_open, dropped, refused, asked]:
		_clean()
		one.call()
	_clean()
	await closing()
	_clean()
	command()
	for_romm()
	_clean()
	Prefs.write("emulators/settings", {})
	Prefs.write(RomResume.PREF, false)


func _clean() -> void:
	for dir: String in ["user://saves/ps2", "user://emulators/pcsx2"]:
		t.wipe(ProjectSettings.globalize_path(dir))
	t.wipe(base)
	DirAccess.remove_absolute(KeptState.NOTES)
	Prefs.write(RomResume.PREF, true)


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _put(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _time(path: String, at: int) -> void:
	t.touch(path, at)


## As PCSX2 packs one. `text` tells them apart.
func state(text: String) -> PackedByteArray:
	var file := base + "/made.zip"
	DirAccess.make_dir_recursive_absolute(base)
	var z := ZIPPacker.new()
	z.open(file)
	for name_: String in ["PCSX2 Savestate Version.id", "eeMemory.bin"]:
		z.start_file(name_)
		z.write_file((text + name_).to_ascii_buffer())
		z.close_file()
	z.close()
	return FileAccess.get_file_as_bytes(file)


func _is(path: String, text: String) -> bool:
	var z := ZIPReader.new()
	if not FileAccess.file_exists(path) or z.open(path) != OK:
		return false
	# Not the whole file: it holds the time it was made.
	return z.read_file("eeMemory.bin").get_string_from_ascii() == text + "eeMemory.bin"


## A small card as a PlayStation 2 lays it out. `folders`: `{ name: { file:
## what is in it } }`. `apart`: 528 with the bytes for finding errors.
static func card(folders: Dictionary, apart := 528) -> PackedByteArray:
	const ALL := 256
	const FIRST := 8
	var clusters: Array[PackedByteArray] = []
	for i in ALL:
		var empty := PackedByteArray()
		empty.resize(1024)
		clusters.append(empty)
	var head := clusters[0]
	var magic := Ps2Card.MAGIC.to_ascii_buffer()
	for i in magic.size():
		head[i] = magic[i]
	head.encode_u16(0x28, 512)
	head.encode_u16(0x2A, 2)
	head.encode_u32(0x30, ALL)
	head.encode_u32(0x34, FIRST)
	head.encode_u32(0x50, 1)
	clusters[1].encode_u32(0, 2)
	# All in use, each cluster the end of a chain unless it is said below.
	for i in 256:
		clusters[2].encode_u32(i * 4, 0x7FFFFFFF)
	var next := [0]
	var take := func(count: int) -> int:
		var first: int = next[0]
		for i in count:
			clusters[2].encode_u32((first + i) * 4, 0xFFFFFFFF if i == count - 1 else 0x80000000 | (first + i + 1))
		next[0] += count
		return first
	var entry := func(name_: String, is_folder: bool, long: int, at: int) -> PackedByteArray:
		var e := PackedByteArray()
		e.resize(512)
		e.encode_u16(0, 0x8427 if is_folder else 0x8497)
		e.encode_u32(4, long)
		e.encode_u32(0x10, at)
		var raw := name_.to_ascii_buffer()
		for i in raw.size():
			e[0x40 + i] = raw[i]
		return e
	var fill := func(first: int, data: PackedByteArray) -> void:
		for i in ceili(data.size() / 1024.0):
			var part := data.slice(i * 1024, (i + 1) * 1024)
			part.resize(1024)
			clusters[FIRST + first + i] = part
	var top: int = take.call(ceili((folders.size() + 2) / 2.0))
	var list: PackedByteArray = entry.call(".", true, folders.size() + 2, 0) + entry.call("..", true, 0, 0)
	for f: String in folders:
		var files: Dictionary = folders[f]
		var at: int = take.call(ceili((files.size() + 2) / 2.0))
		var inner: PackedByteArray = entry.call(".", true, 0, 0) + entry.call("..", true, 0, 0)
		for n: String in files:
			var data: PackedByteArray = files[n].to_ascii_buffer()
			var where: int = take.call(ceili(data.size() / 1024.0))
			fill.call(where, data)
			inner += entry.call(n, false, data.size(), where)
		fill.call(at, inner)
		list += entry.call(f, true, files.size() + 2, at)
	fill.call(top, list)
	var out := PackedByteArray()
	var check := PackedByteArray()
	check.resize(apart - 512)
	for c in clusters:
		out += c.slice(0, 512) + check + c.slice(512) + check
	return out


func _card(folders: Dictionary) -> void:
	_put(Pcsx2State.cards() + "/Mcd001.ps2", card(folders))


## PCSX2's log of a time that ran this disc.
func _log(disc := DISC, more := "") -> void:
	var p := disc.split(" (")
	t.put(Pcsx2State._data() + "/logs/emulog.txt", "[    0.02] PCSX2 v2.8.2\n[    0.15] Serial 'x' not found in GameDB.\n[    0.16]   Serial: %s\n[    0.16]   Version: 1.00\n[    0.16]   CRC: %s\n%s" % [p[0], p[1].trim_suffix(")"), more])


## The game ran for a minute, PCSX2 wrote `text` as it ended, and the cards
## were left like this.
func _plays(text: String, folders: Variant = null, choice := "", seconds := 60, disc := DISC) -> Dictionary:
	KeptState.begin(WITH, g, true)
	if choice != "":
		KeptState.choose(g, choice)
	if folders != null:
		_card(folders)
	_log(disc)
	if text != "":
		_put(Pcsx2State.folder() + "/" + disc + Pcsx2State.END, state(text))
	return KeptState.finish(WITH, g, _now() - seconds, true, true)


func whole() -> void:
	var is_whole := func(b: PackedByteArray) -> bool:
		_put(base + "/s", b)
		return Pcsx2State.is_whole(base + "/s")
	var s := state("x")
	t.eq([is_whole.call(s), is_whole.call(s.slice(0, -1)), is_whole.call(s.slice(0, 60)), is_whole.call(s + PackedByteArray([0])), is_whole.call(PackedByteArray()), Pcsx2State.is_whole(base + "/none")], [true, false, false, false, false, false], "a state of PCSX2 is whole with its list at the end")
	var other := s.duplicate()
	var at := other.size() - 22 - 12
	other[at] = 0x7A
	t.eq(is_whole.call(other), false, "and only with the memory of the console in it")


func cards() -> void:
	var one := {OWN: {"icon.sys": "i", "save": "level 1".repeat(400)}, OTHER: {"data": "x"}}
	_put(base + "/a.ps2", card(one))
	_put(base + "/b.ps2", card(one, 512))
	var a: Dictionary = Ps2Card.of_file(base + "/a.ps2")
	t.eq([a.keys(), a == Ps2Card.of_file(base + "/b.ps2")], [[OWN, OTHER], true], "the folders on a card, with and without the bytes for errors")
	one[OWN].save = "level 1".repeat(399) + "level 2"
	_put(base + "/b.ps2", card(one))
	t.eq(Ps2Card.changed({"c": a}, {"c": Ps2Card.of_file(base + "/b.ps2")}), [OWN], "the end of a long file counts")
	one[OTHER].data = "y"
	_put(base + "/b.ps2", card(one))
	t.eq(Ps2Card.changed({"c": a}, {"c": Ps2Card.of_file(base + "/b.ps2")}), [OWN, OTHER], "both changed")
	t.eq([Ps2Card.changed({"c": a}, {}), Ps2Card.changed({}, {"c": {}})], [[OWN, OTHER], []], "a card that is gone, and one with nothing on it")
	t.put(base + "/f/Card.ps2/" + OWN + "/save", "1")
	t.put(base + "/f/Card.ps2/" + OWN + "/_pcsx2_index", "1")
	var before := Ps2Card.marks(base + "/f")
	t.put(base + "/f/Card.ps2/" + OWN + "/_pcsx2_index", "2")
	t.eq(Ps2Card.marks(base + "/f"), before, "a card kept as a folder, without PCSX2's own notes")
	t.put(base + "/f/Card.ps2/" + OWN + "/save", "2")
	t.eq(Ps2Card.changed(before, Ps2Card.marks(base + "/f")), [OWN], "but with the saves")


## Whatever is in the file, the answer is "nobody knows", never a crash or a
## guess.
func broken_cards() -> void:
	var good := card({OWN: {"save": "x"}})
	var read := func(b: PackedByteArray) -> Variant:
		_put(base + "/c.ps2", b)
		return Ps2Card.of_file(base + "/c.ps2")
	var blank := PackedByteArray()
	blank.resize(8192)
	t.eq(read.call(blank), null, "zeros are no card")
	blank.fill(0xFF)
	t.eq(read.call(blank), {}, "one that no game prepared yet is empty")
	t.eq([read.call(good.slice(0, 9000)), read.call(PackedByteArray()), Ps2Card.of_file(base + "/none.ps2")], [null, null, null], "half of one, an empty file, none")
	var bad := []
	for change: Array in [[0x30, 0xFFFFFFFF], [0x34, 0x7FFFFFF], [0x3C, 5000], [0x50, 0xFFFFFF], [528 * 2, 90000]]:
		var b := good.duplicate()
		b.encode_u32(change[0], change[1])
		bad.append(read.call(b))
	t.eq(bad, [null, null, null, null, null], "numbers that lead out of it")
	# The first link of the top folder leads back to itself.
	var round_ := good.duplicate()
	round_.encode_u32(528 * 4, 0x80000000)
	round_.encode_u32(528 * 16 + 4, 5000)
	t.eq(read.call(round_), null, "a chain without an end")
	t.eq(Ps2Card.changed({"c": null}, {"c": {}}), null, "and what changed is not known then")


func whose() -> void:
	var is_other := func(f: String) -> bool: return Ps2Card.is_of_another(f, "SLES-00001")
	t.eq([OWN, "BESLES00001", OTHER, "BISLPM-65002", "BADATA-SYSTEM", "SAVEGAME", "", "4142ff"].map(is_other), [false, false, true, true, true, false, false, false], "whose a folder is goes by its number, and one without is nobody's")
	t.eq(Ps2Card.is_of_another(OTHER, ""), false, "without the game's own number nothing is sure")


func taking_in() -> void:
	var slot := Pcsx2State.folder() + "/" + DISC + ".01.p2s"
	_put(slot, state("slot"))
	_put(slot + ".backup", state("slot before"))
	_time(slot, _now() - 5000)
	t.eq(_plays("one").how, "kept", "a state from the end is taken in")
	t.eq([_is(KeptState.file(g), "one"), Pcsx2State.fresh(0)], [true, ""], "in a place of its own")
	_plays("two")
	t.eq([_is(KeptState.file(g), "two"), _is(KeptState.older(g), "one")], [true, true], "and the one before stays")
	t.eq([_plays("title", null, "", 3).how, _is(KeptState.file(g), "two"), Pcsx2State.fresh(0)], ["", true, ""], "a few seconds do not replace it")
	t.eq([_plays("").how, KeptState.promise(WITH, g)], ["", "yes"], "a player who left it without saving is not told that it cannot")
	t.eq([_plays("", null, KeptState.SAVE).how, _is(KeptState.file(g), "two")], ["broken", true], "but one who asked for it hears that nothing came")
	t.eq([_plays("wanted", null, KeptState.SAVE, 3).how, _is(KeptState.file(g), "wanted")], ["kept", true], "unless the player asked for it")
	KeptState.begin(WITH, g, true)
	_put(Pcsx2State.folder() + "/" + DISC + Pcsx2State.END, state("half").slice(0, 80))
	t.eq([KeptState.finish(WITH, g, _now() - 60, true, true).how, _is(KeptState.file(g), "wanted")], ["broken", true], "half a state replaces nothing")
	_put(Pcsx2State.folder() + "/" + DISC + Pcsx2State.END + ".Ab12Cd", state("cut short"))
	_put(Pcsx2State.folder() + "/" + DISC + Pcsx2State.END + ".63arht.part", state("cut short"))
	_put(Pcsx2State.folder() + "/" + DISC + Pcsx2State.END + ".backup", state("player's"))
	KeptState.begin(WITH, g, true)
	t.eq([DirAccess.get_files_at(Pcsx2State.folder()).size(), _is(slot, "slot"), _is(slot + ".backup", "slot before")], [3, true, true], "what was left half made goes, and nothing of the player's")
	KeptState.finish(WITH, g, _now(), true, false)
	Prefs.write("emulators/settings", {"pcsx2": "own"})
	t.eq([KeptState.is_possible(WITH), KeptState.promise(WITH, g), KeptStart.to_start(WITH, g)], [false, "no", ""], "nothing with the player's own settings")
	Prefs.write("emulators/settings", {"pcsx2": "ours", "retroarch": "ours"})


## It was 13 hours ahead when the game started, and was set back after that.
func clock_set_back() -> void:
	_plays("before", {OWN: {"s": "1"}})
	# From another game, by the clock as it was, and not ours to take.
	var other := Pcsx2State.folder() + "/SLUS-20002 (00000001)" + Pcsx2State.END
	_put(other, state("another game"))
	_time(other, _now() + 10 * 3600)
	for one: Array in [["two hours", 7200, "kept", "two hours"], ["title", 3, "", "two hours"]]:
		KeptState.begin(WITH, g, true)
		KeptState._began[g.key()] = Time.get_ticks_msec() - one[1] * 1000
		_log()
		_put(Pcsx2State.folder() + "/" + DISC + Pcsx2State.END, state(one[0]))
		var how: String = KeptState.finish(WITH, g, _now() + 13 * 3600 - one[1], true, true).how
		t.eq([how, _is(KeptState.file(g), one[3]), KeptStart.to_start(WITH, g) == KeptState.file(g)], [one[2], true, true], "the clock was set back during the game: " + one[0])
	# Set back after PCSX2 wrote it, before Uchii looked.
	KeptState.begin(WITH, g, true)
	_log()
	var new := Pcsx2State.folder() + "/" + DISC + Pcsx2State.END
	_put(new, state("just before"))
	_time(new, _now() + 7200)
	t.eq([KeptState.finish(WITH, g, _now() - 60, true, true).how, _is(KeptState.file(g), "just before")], ["kept", true], "a state from before the clock was set back is the newest all the same")
	t.eq(_is(other, "another game"), true, "and the state of another game stays where it is")


func starting() -> void:
	_card({OWN: {"save": "1"}})
	t.eq([KeptStart.to_start(WITH, g), KeptState.promise(WITH, g)], ["", "maybe"], "nothing yet")
	_plays("one")
	t.eq([KeptStart.to_start(WITH, g) == KeptState.file(g), KeptState.promise(WITH, g)], [true, "yes"], "it goes on where it closed")
	t.eq([KeptStart.slot(WITH, g), FileAccess.file_exists(InGame.state_file("retroarch", g, 0) + "0.entry")], [-1, false], "with the file itself, not by a slot as in RetroArch")
	Prefs.write(RomResume.PREF, false)
	t.eq(KeptStart.to_start(WITH, g), "", "not unless the player wants it")
	Prefs.write(RomResume.PREF, true)
	# PCSX2 writes a sum into the card every time it ends, and its time changes.
	var raw := card({OWN: {"save": "1"}})
	raw[0x210] = 77
	_put(Pcsx2State.cards() + "/Mcd001.ps2", raw)
	_time(Pcsx2State.cards() + "/Mcd001.ps2", _now() + 100)
	t.eq(KeptStart.to_start(WITH, g), KeptState.file(g), "the time of a card says nothing")
	_card({OWN: {"save": "2"}})
	t.eq(KeptStart.to_start(WITH, g), "", "not when this game has saved since")
	_card({})
	t.eq(KeptStart.to_start(WITH, g), "", "nor when its save is gone")
	_put(Pcsx2State.cards() + "/Mcd001.ps2", state("no card"))
	t.eq(KeptStart.to_start(WITH, g), "", "nor when nobody can read the card")
	_card({OWN: {"save": "1"}})
	t.put(Pcsx2State._data() + "/inis/PCSX2.ini", "[MemoryCards]\nSlot1_Filename = Mine.ps2\n")
	t.eq(KeptStart.to_start(WITH, g), "", "nor with another card in it")
	t.put(Pcsx2State._data() + "/inis/PCSX2.ini", "[MemoryCards]\nSlot1_Filename = Mcd001.ps2\n[Achievements]\nEnabled = true\nChallengeMode = true\n")
	t.eq([KeptStart.to_start(WITH, g), KeptState.promise(WITH, g)], ["", "no"], "nor in hardcore, and there nothing is promised")
	t.put(Pcsx2State._data() + "/inis/PCSX2.ini", "[Achievements]\nEnabled = true\nChallengeMode = false\n")
	t.eq(KeptStart.to_start(WITH, g), KeptState.file(g), "all as it was")
	_time(KeptState.file(g), _now() - 50)
	t.eq(KeptStart.to_start(WITH, g), "", "not one that is not ours")
	_plays("disc 2", null, "", 60, "SLES-00002 (0123ABCD)")
	t.put(Pcsx2State._data() + "/logs/emulog.txt", "[ 0.1]   Serial: SLES-00001\n[ 0.1]   CRC: 0123ABCD\n[ 9.1]   Serial: SLES-00002\n[ 9.1]   CRC: 0123ABCD\n")
	KeptState.begin(WITH, g, true)
	_put(Pcsx2State.folder() + "/SLES-00002 (0123ABCD)" + Pcsx2State.END, state("disc 2"))
	t.eq([KeptState.finish(WITH, g, _now() - 60, true, true).how, KeptStart.to_start(WITH, g)], ["kept", ""], "nor one from the second disc, as it begins with the first")


## Starting again for the picture has a place of its own.
func apart() -> void:
	_card({OWN: {"save": "1"}})
	_plays("first", null, KeptState.AGAIN)
	t.eq([KeptState.promise(WITH, g), KeptStart.to_start(WITH, g), KeptState.made_at(WITH, g)], ["yes", KeptState.again(g), 0], "it can be done, also when the game was never closed with its place")
	_clean()
	_card({OWN: {"save": "1"}})
	_plays("last night")
	t.eq([_plays("again", null, KeptState.AGAIN, 3).how, _is(KeptState.file(g), "last night"), _is(KeptState.again(g), "again"), FileAccess.file_exists(KeptState.older(g))], ["kept", true, true, false], "it pushes no other place aside")
	t.eq(KeptStart.to_start(WITH, g), KeptState.again(g), "the game goes on there")
	KeptState.begin(WITH, g, true)
	t.eq(KeptStart.to_start(WITH, g), KeptState.again(g), "also when it was cut off after that")
	KeptState.finish(WITH, g, _now(), true, false)
	_plays("", null, KeptState.DROP)
	t.eq([KeptStart.to_start(WITH, g), _is(KeptState.again(g), "again")], [KeptState.file(g), true], "closed without saving, it goes back to the last place, and the file is still there")
	_plays("again", null, KeptState.AGAIN)
	KeptState.forget_again(g)
	t.eq(KeptStart.to_start(WITH, g), KeptState.file(g), "the same when PCSX2 does not take it")
	_plays("again", null, KeptState.AGAIN)
	_plays("closed", null, KeptState.SAVE)
	t.eq([_is(KeptState.file(g), "closed"), _is(KeptState.older(g), "last night"), FileAccess.file_exists(KeptState.again(g))], [true, true, false], "a place that was saved on closing takes over")


## A virus scanner holds the new state. PCSX2 would never be asked for it again.
func held() -> void:
	var was := SafeFile.in_two_steps
	var Closing := load("res://tests/closing_tests.gd")
	_card({OWN: {"save": "1"}})
	_plays("yesterday")
	for times: int in [1, SafeFile.TRIES + 1, SafeFile.TRIES * 2 + 2]:
		Closing.refuse(KeptState.file(g), times)
		var how: String = _plays("today %d" % times).how
		SafeFile.stand_in = Callable()
		t.eq([how, _is(KeptStart.to_start(WITH, g), "today 1")], ["kept" if times == 1 else "broken", true], "the game goes on at the last place that could be kept, refused %d times" % times)
		DirAccess.remove_absolute(Pcsx2State.folder() + "/" + DISC + Pcsx2State.END)
	SafeFile.in_two_steps = was


## The clock was 13 hours ahead when a slot was saved, by our button or not.
func clock_ahead() -> void:
	for is_noted: bool in [false, true]:
		_clean()
		_card({OWN: {"save": "1"}})
		var slot := Pcsx2State.folder() + "/" + DISC + ".03.p2s"
		_log()
		_put(slot, state("slot"))
		_time(slot, _now() + 13 * 3600)
		if is_noted:
			Pcsx2State.note_slot(g, ["", 0], _now() - 60)
		_plays("two hours later")
		t.eq(KeptStart.to_start(WITH, g) == KeptState.file(g), true, "a slot from before is not newer, noted: %s" % is_noted)
		var all := KeptState.notes()
		all.games[g.key()].now.erase("slot_at")
		t.put(KeptState.NOTES, JSON.stringify(all))
		t.eq(KeptStart.to_start(WITH, g), slot if is_noted else "", "a note of 0.8.1 does as before")
		_plays("later still")
		_time(slot, _now() + 14 * 3600)
		t.eq(KeptStart.to_start(WITH, g), "", "a slot that was saved again is newer")


## Steam gives a handheld's controller another number after sleep.
func pads() -> void:
	var file := base + "/pads.ini"
	var lines := func(part: String) -> Array:
		var at := ""
		var out := []
		for line in FileAccess.get_file_as_string(file).split("\n", false):
			if line.begins_with("["):
				at = line
			elif at == part:
				out.append(line)
		return out
	var one := "[Pad1]\nType = DualShock2\nCross = SDL-0/FaceSouth\nUp = Keyboard/Up\n\n[Hotkeys]\nHoldTurbo = SDL-0/Back & SDL-0/+RightTrigger\n\n[Folders]\nBios = /SDL-0/x\n"
	# PCSX2 has eight pads, and anything after that is no pad.
	t.put(file, one + "[Pad9]\nType = DualShock2\n")
	Pcsx2Pads.spread(file)
	t.eq(lines.call("[Pad1]").size(), 6, "only a pad that PCSX2 has counts as a second one")
	t.put(file, one)
	Pcsx2Pads.spread(file)
	t.eq(lines.call("[Pad1]"), ["Type = DualShock2", "Cross = SDL-0/FaceSouth", "Cross = SDL-1/FaceSouth", "Cross = SDL-2/FaceSouth", "Cross = SDL-3/FaceSouth", "Up = Keyboard/Up"], "a button counts from whichever number the controller has")
	t.eq([lines.call("[Hotkeys]").size(), lines.call("[Hotkeys]")[1], lines.call("[Folders]")], [4, "HoldTurbo = SDL-1/Back & SDL-1/+RightTrigger", ["Bios = /SDL-0/x"]], "two together stay with one controller, and nothing else changes")
	var was := FileAccess.get_file_as_string(file)
	Pcsx2Pads.spread(file)
	t.eq(FileAccess.get_file_as_string(file), was, "once is enough")
	Pcsx2Pads.fold(file)
	t.eq(FileAccess.get_file_as_string(file), one, "and it can be read as before")
	t.put(file, "[Pad1]\nCross = SDL-1/FaceSouth\n")
	Pcsx2Pads.fold(file)
	Pcsx2Pads.spread(file)
	t.eq(lines.call("[Pad1]").size(), 4, "one that was set up for another number too")
	var two := "[Pad1]\nCross = SDL-1/FaceSouth\n[Pad2]\nType = DualShock2\nCross = SDL-0/FaceSouth\n"
	t.put(file, two)
	Pcsx2Pads.fold(file)
	Pcsx2Pads.spread(file)
	t.eq(FileAccess.get_file_as_string(file), two, "with a second pad each one keeps its own")
	t.put(file, was + "[Pad2]\nType = DualShock2\nCross = SDL-0/FaceSouth\n")
	Pcsx2Pads.fold(file)
	t.eq(lines.call("[Pad1]")[1], "Cross = SDL-1/FaceSouth", "and the first gets a number that is free")


func damaged() -> void:
	_card({OWN: {"save": "1"}})
	_plays("one")
	_plays("two")
	var file := KeptState.file(g)
	var at := FileAccess.get_modified_time(file)
	var b := FileAccess.get_file_as_bytes(file)
	b[50] = b[50] ^ 0xFF
	_put(file, b)
	_time(file, at)
	t.eq([Pcsx2State.is_whole(file), KeptStart.to_start(WITH, g)], [true, KeptState.older(g)], "one that a bad drive changed is not used, but the one before it")


func other_games() -> void:
	_card({OWN: {"save": "1"}, OTHER: {"save": "1"}})
	_plays("one")
	_card({OWN: {"save": "1"}, OTHER: {"save": "2"}, "BADATA-SYSTEM": {"history": "x"}, "BASLUS-20003": {"new": "x"}})
	t.eq(KeptStart.to_start(WITH, g), KeptState.file(g), "what other games save does not matter")
	_card({OWN: {"save": "1"}, OTHER: {"save": "1"}, "NOBODYS": {"save": "x"}})
	t.eq(KeptStart.to_start(WITH, g), "", "a folder nobody can tell whose it is does")


## Some games save under the number of another one.
func own_folders() -> void:
	_card({OTHER: {"save": "1"}})
	_plays("one", {OTHER: {"save": "2"}})
	t.eq(KeptStart.to_start(WITH, g), KeptState.file(g), "it wrote there itself")
	_card({OTHER: {"save": "3"}})
	t.eq(KeptStart.to_start(WITH, g), "", "so that folder is known to be its own")


func slots() -> void:
	_card({OWN: {"save": "1"}})
	_plays("one")
	var slot := Pcsx2State.folder() + "/" + DISC + ".03.p2s"
	_put(slot, state("slot"))
	_time(slot, _now() + 60)
	t.eq(KeptStart.to_start(WITH, g), "", "not when a slot is newer and nobody knows about it")
	var other := Pcsx2State.folder() + "/SLES-00009 (0123ABCD).03.p2s"
	DirAccess.rename_absolute(slot, other)
	t.eq(KeptStart.to_start(WITH, g), KeptState.file(g), "that of another game is no matter")
	DirAccess.remove_absolute(other)
	# Saved by our button.
	_log()
	_put(slot, state("slot"))
	_time(slot, _now() + 60)
	t.eq([Pcsx2State.note_slot(g, ["", 0], _now() - 60), KeptStart.to_start(WITH, g) == slot], [true, true], "one that Uchii saved is where it starts")
	_card({OWN: {"save": "2"}})
	t.eq(KeptStart.to_start(WITH, g), "", "until the game saves itself")


## Uchii was ended before the game was.
func left_open() -> void:
	_card({OWN: {"save": "1"}})
	KeptState.begin(WITH, g, true)
	_log()
	_age_open(g, 100)
	_put(Pcsx2State.folder() + "/" + DISC + Pcsx2State.END, state("alone"))
	var last := KeptState.begin(WITH, g, true)
	t.eq([last.how, last.with, _is(KeptState.file(g), "alone"), KeptStart.to_start(WITH, g) == KeptState.file(g)], ["kept", WITH, true, true], "the next start takes it in")
	# Another game runs before that.
	_age_open(g, 100)
	var other := Game.new()
	other.store = "rom"
	other.system = "ps2"
	other.path = "/roms/ps2/Second.iso"
	other.id = "second"
	KeptState.begin(WITH, other, true)
	var all := KeptState.notes()
	all.games[g.key()].open.until = str(_now() - 20)
	t.put(KeptState.NOTES, JSON.stringify(all))
	_put(Pcsx2State.folder() + "/SLUS-20002 (0123ABCD)" + Pcsx2State.END, state("second"))
	last = KeptState.finish_late(g)
	t.eq([last.how, _is(KeptState.file(g), "alone"), Pcsx2State.fresh(0) != ""], ["", true, true], "and never the state of that one")
	t.eq(KeptState.finish(WITH, other, _now() - 10, true, true).how, "kept", "which gets its own")
	KeptState.begin(WITH, g, true)
	KeptState.finish(WITH, g, _now(), true, false)


func _age_open(of: Game, seconds: int) -> void:
	var all := KeptState.notes()
	all.games[of.key()].open.since = str(_now() - seconds)
	t.put(KeptState.NOTES, JSON.stringify(all))


func dropped() -> void:
	_card({OWN: {"save": "1"}})
	_plays("one")
	var files := _plays("not wanted", null, KeptState.DROP)
	t.eq([files.how, files.state, files.dropped, _is(KeptState.file(g), "one"), Pcsx2State.fresh(0)], ["", "", true, true, ""], "closed without saving, the place from before stays")
	t.eq(KeptStart.to_start(WITH, g), KeptState.file(g), "and the game goes on there")
	_plays("not wanted", {OWN: {"save": "2"}}, KeptState.DROP)
	t.eq(KeptStart.to_start(WITH, g), "", "but not if the game itself has saved meanwhile")


## A state from another version of PCSX2.
func refused() -> void:
	_card({OWN: {"save": "1"}})
	_plays("one")
	_plays("two")
	_log(DISC, "[ 0.8] ReportErrorAsync: Startup Error: This save state was created with PCSX2 version v9\n")
	t.eq([Pcsx2State.did_not_load(9000, 0), Pcsx2State.did_not_load(1500, 0), Pcsx2State.did_not_load(90000, 0)], [true, true, false], "PCSX2 ended by itself instead of loading it")
	_log(DISC, "[ 0.9]   Loading GS\n")
	t.eq([Pcsx2State.did_not_load(9000, 0), Pcsx2State.did_not_load(9000, 139), Pcsx2State.did_not_load(14000, 137)], [false, true, false], "the player left early, it crashed on the state, or much later in the game")
	KeptState.forget(g, true)
	t.eq([KeptStart.to_start(WITH, g), _is(KeptState.file(g), "two"), _is(KeptState.older(g), "one")], ["", true, true], "it is not tried again, and nothing is deleted")
	var p := ClosingNews.about(g, WITH, "refused")
	t.eq([p.is_mild, p.detail.contains("PCSX2")], [true, true], "and the player hears why")


func asked() -> void:
	var says := func(c: String) -> String: return InGame.advice(InGame.about(c, g, false, 1).rows, c)
	Prefs.write("emulators/settings", {"pcsx2": "ours", "dolphin": "own"})
	t.eq(says.call("dolphin"), "Sure? Save in the game first", "with the player's own settings only the game can save")
	Prefs.write("emulators/settings", {"dolphin": "ours", "ppsspp": "ours", "cemu": "ours", "melonds": "ours", "pcsx2": "ours", "retroarch": "ours"})
	for one: Array in [["dolphin", "Sure? Use Save state first"], ["melonds", "Sure? Use Save state first"], ["ppsspp", "Sure? Save in its menu first"], ["cemu", "Sure? Save in the game first"], ["azahar", "Sure? Save in the game first"]]:
		# Some have no settings of ours on Windows, and no rows then.
		t.eq(says.call(one[0]), one[1] if Emulators.can_use_ours(one[0]) else "Sure? Save in the game first", "what helps in " + one[0])
	t.eq(InGame.advice([]), "Sure? Save in the game first", "nothing is named that the panel does not have")
	t.eq(["yes", "maybe", "no"].map(func(p: String) -> Array: return [ClosingRows.asks(ClosingRows.SAVE, p), ClosingRows.asks(ClosingRows.DROP, p)]), [[false, true], [true, true], [true, true]], "what can lose something asks")


## A stand-in for PCSX2 and a card that is being written.
func closing() -> void:
	if WindowsEmulators.is_here():
		return
	var cards_ := base + "/cards"
	var log_ := base + "/asked"
	t.put(cards_ + "/Mcd001.ps2", "x")
	t.put(log_, "")
	t.eq([Pcsx2End.rested(cards_) < 2.0, Pcsx2End.rested(base + "/none") > 1000.0], [true, true], "how long a card has been quiet")
	_time(cards_ + "/Mcd001.ps2", _now() + 5000)
	t.eq(Pcsx2End.rested(cards_), INF, "a time in the future is no reason to wait")
	# It writes for a second and a half, and every TERM is noted. On a busy
	# machine two of its writes can be far apart.
	var pid := OS.create_process("bash", ["-c", "trap 'echo asked >> \"$1\"; date +%s%N >> \"$1\"; exit 0' TERM; for i in 1 2 3 4 5; do touch \"$0/Mcd001.ps2\"; sleep 0.3; done; date +%s%N > \"$1\"; while :; do sleep 0.05; done", cards_, log_])
	# Until its first write the card has the time from above.
	for i in 200:
		if Pcsx2End.rested(cards_) < 100.0:
			break
		await t.create_timer(0.05).timeout
	var start := Time.get_ticks_msec()
	var how := Pcsx2End.end(pid, cards_, 5.0, 3.0)
	var told := FileAccess.get_file_as_string(log_).split("\n", false)
	t.eq([how, told.size(), told.size() == 3 and told[2].to_int() > told[0].to_int()], ["closed", 3, true], "it is asked once, and only when the card is quiet")
	t.eq(Time.get_ticks_msec() - start < 15000, true, "and then at once")
	# One that hangs.
	_time(cards_ + "/Mcd001.ps2", _now() - 100)
	pid = OS.create_process("bash", ["-c", "trap '' TERM; while :; do sleep 0.05; done"])
	await t.create_timer(0.2).timeout
	t.eq(Pcsx2End.end(pid, cards_, 0.4, 1.5), "stopped", "one that hangs is ended")


func command() -> void:
	var s := EmulatorSetup.Start.new()
	s.game = g
	s.rom = g.path
	s.dir = base + "/e"
	s.saves = base + "/saves"
	s.keeps = true
	var args := EmulatorSetup.arguments(WITH, s)
	var ini := s.dir + "/data/PCSX2/inis/PCSX2.ini"
	t.eq([args.has("-statefile"), args[-2], EmulatorFiles.read(ini, "EmuCore", "SaveStateOnShutdown")], [false, "--", "true"], "PCSX2 is told to save as it ends")
	s.state = "/a place/x.state"
	args = EmulatorSetup.arguments(WITH, s)
	t.eq(args.slice(-4), PackedStringArray(["-statefile", s.state, "--", s.rom]), "and which state to start with")


## The place a game was closed at, never a slot of the player.
func for_romm() -> void:
	if WindowsEmulators.is_here():
		t.eq([WindowsEmulators.runs(WITH, OS.get_process_id()), WindowsEmulators.runs("nothing", 4)], [false, false], "a number that belongs to another program now")
	_card({OWN: {"save": "1"}})
	_plays("one")
	t.eq(SaveState.find(WITH, g), {"file": KeptState.file(g), "slot": InGame.CLOSED}, "the place goes to RomM")
	Prefs.write(RomResume.PREF, false)
	t.eq(SaveState.find(WITH, g).is_empty(), false, "also when the game does not start there here")
	Prefs.write(RomResume.PREF, true)
	var slot := Pcsx2State.folder() + "/" + DISC + ".03.p2s"
	_log()
	_put(slot, state("slot"))
	_time(slot, _now() + 60)
	Pcsx2State.note_slot(g, ["", 0], _now() - 60)
	t.eq([KeptStart.to_start(WITH, g) == slot, SaveState.find(WITH, g)], [true, {}], "a slot of the player never does, nor a place that is older than that")
	DirAccess.remove_absolute(slot)
	_card({OWN: {"save": "2"}})
	t.eq(SaveState.find(WITH, g), {}, "nor one from before the game saved")
	forms()
	packed()


## A file packed as PCSX2 does it, which nothing else here can read.
func packed() -> void:
	var text := "memory ".repeat(500).to_utf8_buffer()
	var inner := text.compress(FileAccess.COMPRESSION_ZSTD)
	var make := func(how: int, data: PackedByteArray, size: int) -> PackedByteArray:
		var name_ := "eeMemory.bin".to_ascii_buffer()
		var head := PackedByteArray()
		head.resize(30)
		head.encode_u32(0, 0x04034b50)
		head.encode_u16(26, name_.size())
		var list := PackedByteArray()
		list.resize(46)
		list.encode_u32(0, Pcsx2Zip.LIST)
		list.encode_u16(10, how)
		list.encode_u32(20, data.size())
		list.encode_u32(24, size)
		list.encode_u16(28, name_.size())
		var end := PackedByteArray()
		end.resize(22)
		end.encode_u32(0, Pcsx2Zip.OVER)
		end.encode_u16(10, 1)
		end.encode_u32(12, 46 + name_.size())
		end.encode_u32(16, 30 + name_.size() + data.size())
		return head + name_ + data + list + name_ + end
	var word := func(b: PackedByteArray) -> String:
		_put(base + "/z", b)
		var z := Pcsx2Zip.open(base + "/z")
		return z.word() if z else "no"
	var good: PackedByteArray = make.call(93, inner, text.size())
	var right := ("eeMemory.bin:" + SaveUnit.md5(text)).md5_text()
	t.eq([word.call(good), word.call(make.call(0, text, text.size()))], [right, right], "a state is known by what is in it, however it is packed")
	t.eq([word.call(make.call(14, inner, text.size())), word.call(good.slice(0, -1)), word.call(make.call(0, text, 1 << 30)), word.call(PackedByteArray())], ["", "no", "no", "no"], "one packed in a way we do not know, half of one, one that says it is huge, none")


## Which states of another PCSX2 this one can take.
func forms() -> void:
	_log()
	Pcsx2State.look_for_form()
	t.eq([Pcsx2State.form_here, Pcsx2State.takes("12345678")], ["", true], "an unknown version leaves it to PCSX2")
	t.put(Pcsx2State._data() + "/logs/emulog.txt", "[    0.0346] PCSX2 v2.8.2\n[    0.0346] Savestate version: 0x9a590003\r\n")
	Pcsx2State.look_for_form()
	t.eq([Pcsx2State.version(), Pcsx2State.form_here], ["v2.8.2", "9a590003"], "PCSX2 says which form it writes")
	t.eq(["9a590003", "9a590001", "9a590004", "9a580001", "9b590000"].map(Pcsx2State.takes), [true, true, false, false, false], "older ones of the same kind are fine, as PCSX2 itself decides")
	t.eq(Pcsx2State.tagged("Moon (save 0123456789ab) (pcsx2 9a590000 SLES-00001 0123ABCD) [2027-01-01_02-04-57-274].p2s"), ["9a590000", DISC], "the name says it")
	t.eq([Pcsx2State.tagged("Moon (save 0123456789ab).p2s"), Pcsx2State.tagged("x (pcsx2 9a590000 ../x 0123ABCD)")], [[], []], "or nothing")
	Pcsx2State.form_here = ""
