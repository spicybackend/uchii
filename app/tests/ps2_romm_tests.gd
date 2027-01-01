extends "res://tests/saves_tests.gd"
## Checks for saves of a PlayStation 2 on the player's server, against the
## stand-in, with a second device. Another game's save is on the same card all
## the time, and must never change.

const M := preload("res://tests/ps2_made.gd")
const Cards := preload("res://tests/ps2_saves_tests.gd")

var emulator_runs := false
var second: Game


func run() -> void:
	if not _start("60"):
		t.eq(false, true, "the stand-in starts")
		return
	Cards.clean(t)
	Ps2Saves.stand_in = func() -> bool: return emulator_runs
	Prefs.write("emulators/settings", {"retroarch": "ours", "pcsx2": "ours"})
	Prefs.write(RommSaves.KEEP, true)
	Prefs.write(RommSaves.STATES, false)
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
	await _put_game()
	s = _new_saves()
	await rounds()
	await asked()
	await theirs_from_another_app()
	await reasons()
	await in_use()
	await second_disc()
	s.free()
	roms.free()
	l.forget()
	l.free()
	api.free()
	Accounts.forget("romm")
	for key: String in [RommSaves.KEEP, RommSaves.STATES, RommSaves.LEFT_OUT, "emulators/settings"]:
		Prefs.remove(key)
	Ps2Saves.stand_in = Callable()
	Cards.clean(t)
	t.wipe(OS.get_user_data_dir() + "/test-saves")
	OS.kill(server.pid)


## The server's first two SNES games become discs.
func _put_game() -> void:
	var some := []
	for r: Dictionary in l._list.games.values():
		if r.system == "snes" and not r.folder and some.size() < 2:
			some.append(r)
	var all: Array[Game] = []
	for i in 2:
		var r: Dictionary = some[i]
		r.system = "ps2"
		r.name = ["Moon (Europe).iso", "Sun (USA).iso"][i]
		r.files[0][1] = r.name
		r.files[0][2] = 40960
		var path: String = OS.get_user_data_dir() + "/test-saves/ps2/" + r.name
		SafeFile.write(path, M.disc([M.A, M.B][i]))
		all.append(M.game(path))
	g = all[0]
	second = all[1]
	number = some[0].id
	roms._by_system = {"ps2": all}
	roms.roms = all
	l.use_local(roms.roms)
	await _until(func() -> bool: return SaveIndex.new(l).twin(g) != null and SaveIndex.new(l).twin(second) != null, "the server's games are found here")


func _card() -> String:
	return Pcsx2State.cards() + "/Mcd001.ps2"


## The game here saves, as on a console: only its own part of the card.
func _play(save: String, _state := "", _slot := 0) -> void:
	var packs := {M.B: M.other(), M.A: M.one(save)}
	SafeFile.write(_card(), M.card(packs))


func _begin() -> bool:
	told.clear()
	return await s.before(g, "pcsx2")


func _is_here(save: String, _state := "") -> bool:
	return _mark() == Ps2Pack.mark(M.one(save)) and _mark(second) == Ps2Pack.mark(M.other())


func _mark(of := g) -> String:
	return SaveUnit.read("ps2", of.path, of.key(), "pcsx2", false).save


func _anew() -> void:
	await _until(func() -> bool: return not s._busy, "it is still")
	s.free()
	Cards.clean(t)
	await _demo("wipe=1&forget=1")
	s = _new_saves()


## `name_`: without ours in it, as RomM's other apps send it.
func _sends(pack: PackedByteArray, name_ := "") -> void:
	_use(other)
	var a := RommSavesApi.new()
	t.root.add_child(a)
	var file := SaveIndex.new(l).twin(g).files[0][0] as int
	var c: Array = await _wait(a.channels.bind([file]))
	if c[1].is_empty():
		await _wait(a.new_channel.bind(file, "default"))
		c = await _wait(a.channels.bind([file]))
	var last: SaveChannel = c[1][0]
	var card := Ps2Pack.to_card(pack)
	var manifest := {"rom_file_id": file, "channel_id": last.id, "expected_current_id": last.now.id if last.now else null, "save": {"hash": SaveUnit.md5(card), "shape": "SINGLE", "format": "native"}, "emulator": "armsx2_refresh"}
	t.eq((await _wait(a.push.bind(RommSavesApi.form(manifest, [["save", name_ if name_ != "" else "x%s.ps2" % SaveUnit.tag(Ps2Pack.mark(pack)), card]], "edge"), "edge")))[0], "ok", "the other device sends its card")
	a.free()
	_use(mine)


# ----


func rounds() -> void:
	t.eq([s.why_not(g), await _begin(), told], ["", true, []], "nothing anywhere: the game just starts")
	_play("one")
	await _close()
	t.eq(told, [["sent", ""], ["ended", "ok"]], "after the game its save is sent")
	var c := await _current()
	t.eq([c.save.file_name.contains("(save %s)" % _mark().left(12)) and c.save.file_name.ends_with(".ps2"), int(c.save.file_size_bytes), c.save.emulator, SaveSnap.from(c).save()], [true, 8650752, "pcsx2", _mark().left(12)], "as a card of its own, which says what is on it")
	await _close()
	t.eq(told, [["ended", "ok"]], "nothing new, nothing sent")
	SafeFile.write(_card(), M.card({M.A: M.one("one", 20), M.B: M.other()}))
	await _close()
	t.eq(told, [["ended", "ok"]], "nor for another time or place on the card")
	for i in 3:
		await _sends(M.one("there %d" % i, 15))
		t.eq([await _begin(), _is_here("there %d" % i), told], [true, true, [["fetched", "Legion Go"]]], "round %d: the newer one is fetched, and the other game keeps its own" % i)
		await _close()
		t.eq(told, [["ended", "ok"]], "what was fetched is not sent back")
		_play("here %d" % i)
		await _close()
		t.eq((await _current()).save.file_name.contains(Ps2Pack.mark(M.one("here %d" % i)).left(12)), true, "round %d: ours goes there" % i)
	t.eq([s.earlier(g).size(), (await _saves()).snapshots.size()], [3, 7], "all of them are kept, here and there")
	s.bring_back(g, s.earlier(g)[-1], func(how: String) -> void: told.append(how))
	await _until(func() -> bool: return "ok" in told, "an earlier one comes back")
	await _until(func() -> bool: return not s._busy, "and is sent")
	t.eq([_is_here("one"), (await _current()).save.file_name.contains(Ps2Pack.mark(M.one("one")).left(12))], [true, true], "on the same card, beside the other game")
	# A new device.
	await _anew()
	await _sends(M.one("theirs"))
	t.eq([await _begin(), _mark() == Ps2Pack.mark(M.one("theirs"))], [true, true], "a device without any card gets one")


func asked() -> void:
	for pick: String in ["here", "there"]:
		await _anew()
		_play("base")
		await _close()
		await _sends(M.one("theirs"))
		_play("mine")
		t.eq([await _begin(), _is_here("mine"), s.choices().size()], [false, true, 1], "both changed: the game waits for the player")
		s.answer_with(SaveNotes.id_of(g), pick)
		t.eq([await _begin(), s.choices().size(), _is_here("mine" if pick == "here" else "theirs")], [true, 0, true], "the choice is made: " + pick)
		t.eq(s.earlier(g)[0].save, Ps2Pack.mark(M.one("theirs" if pick == "here" else "mine")), "and the other one is kept here")
		var kept: Array = (await _saves()).snapshots.filter(func(one: Dictionary) -> bool: return one.is_pinned or one.kind == "channel").map(func(one: Dictionary) -> String: return SaveSnap.from(one).save())
		t.eq([Ps2Pack.mark(M.one("mine")).left(12) in kept, Ps2Pack.mark(M.one("theirs")).left(12) in kept], [true, true], "and there")
	await _anew()
	_play("same")
	await _sends(M.one("same", 3))
	t.eq([await _begin(), s.choices().size(), s.earlier(g).size()], [true, 0, 0], "the same save on both is no question")


func theirs_from_another_app() -> void:
	await _anew()
	_play("one")
	await _sends(M.one("one", 4), "Moon (Europe).ps2")
	t.eq([await _begin(), s.choices().size(), told], [true, 0, []], "a card without our name on it is read before anybody is asked")
	await _sends(M.one("two"), "Moon (Europe).ps2")
	t.eq([await _begin(), _is_here("two")], [true, true], "and fetched when it is newer")
	await _close()
	t.eq(told, [["ended", "ok"]], "without being sent back")
	_play("three")
	await _close()
	t.eq(told, [["sent", ""], ["ended", "ok"]], "ours goes on top of it, in the same channel")
	t.eq((await _saves()).channels.size(), 1, "of which there is one")
	await _sends(M.other(), "Moon (Europe).ps2")
	t.eq([await _begin(), _is_here("three"), told], [true, true, [["refused", "other_card"]]], "a card with another game on it is no save of this one")


func reasons() -> void:
	await _anew()
	Prefs.write("emulators/settings", {"retroarch": "ours", "pcsx2": "own"})
	t.eq(s.why_not(g), "own", "with the player's own settings it stays out")
	Prefs.write("emulators/settings", {"retroarch": "own", "pcsx2": "ours"})
	t.eq(s.why_not(g), "", "RetroArch's settings have nothing to do with it")
	Prefs.write("emulators/settings", {"retroarch": "ours", "pcsx2": "ours"})
	SafeFile.write(Pcsx2State.cards() + "/Mcd002.ps2", M.card({M.A: M.one("old")}))
	_play("new")
	await _close()
	t.eq([told, s.waiting(), (await _saves()).snapshots], [[["refused", "two_cards"], ["ended", "ok"]], 0, []], "on both cards: it is said once, and nothing is sent")
	for why: String in RommSaves.ONE + ["second_disc"]:
		t.eq(SavesMenus.WHY.has(why), true, "there are words for " + why)
	# A full card.
	await _anew()
	SafeFile.write(_card(), M.card({M.B: M.pack({M.FOLDER_B: {"data": "x".repeat(7900 * 1024)}})}))
	var md5 := FileAccess.get_md5(_card())
	await _sends(M.one("y".repeat(500000)))
	t.eq([await _begin(), told, FileAccess.get_md5(_card()) == md5], [true, [["refused", "card_full"]], true], "no room on the card: the game starts, and the card is as it was")


func in_use() -> void:
	await _anew()
	_play("one")
	await _close()
	await _sends(M.one("two"))
	emulator_runs = true
	t.eq([await _begin(), _is_here("one"), s.waiting()], [true, true, 1], "while PCSX2 runs nobody touches the card")
	emulator_runs = false
	t.eq([await _begin(), _is_here("two")], [true, true], "later it works")


## It saves where the first disc does.
func second_disc() -> void:
	await _anew()
	_play("one")
	await _close()
	t.eq((await _saves()).snapshots.size(), 1, "the first disc has its save there")
	_play("from disc two")
	told.clear()
	s.closed(second)
	await _until(func() -> bool: return told.has(["ended", "ok"]) and not s._busy and s.waiting() == 0, "another game was played")
	var names: Array = (await _saves()).snapshots.map(func(one: Dictionary) -> String: return one.save.file_name)
	t.eq(names.any(func(n: String) -> bool: return n.contains(Ps2Pack.mark(M.one("from disc two")).left(12))), true, "a save that changed while another disc ran is sent too")
	var there := RommGame.new()
	there.files = [[5, "Game (Disc 1).iso", 1, ""], [6, "Game (Disc 2).iso", 1, ""]]
	t.eq([RommSaves._is_main_file(M.game("/x/Game (Disc 1).iso"), there), RommSaves._is_main_file(M.game("/x/Game (Disc 2).iso"), there)], [true, false], "a game of several discs has its save with the first")
