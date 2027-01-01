extends "res://tests/saves_tests.gd"
## Checks for saves of a PlayStation 2 on the player's server, against the
## stand-in, with a second device. Another game's save is on the same card all
## the time, and must never change.

const M := preload("res://tests/ps2_made.gd")
const Cards := preload("res://tests/ps2_saves_tests.gd")

var emulator_runs := false
var two_steps := SafeFile.in_two_steps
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
	await places()
	await other_version()
	await another_card()
	await still_open()
	await deleted_here()
	await deleted_and_taken()
	await not_deleted()
	await begun_anew_here()
	await up_to_date()
	await card_of_its_own()
	await never_lost()
	await card_full()
	await card_gone()
	await card_away()
	await card_away_unnoted()
	await card_held()
	await place_finished_late()
	s.free()
	roms.free()
	l.forget()
	l.free()
	api.free()
	Accounts.forget("romm")
	for key: String in [RommSaves.KEEP, RommSaves.STATES, RommSaves.LEFT_OUT, "emulators/settings"]:
		Prefs.remove(key)
	Ps2Saves.stand_in = Callable()
	Pcsx2State.form_here = ""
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
func _sends(pack: PackedByteArray, name_ := "", state := PackedByteArray(), about := "") -> void:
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
	var parts := [["save", name_ if name_ != "" else "x%s.ps2" % SaveUnit.tag(Ps2Pack.mark(pack)), card]]
	if not state.is_empty():
		manifest.states = {"pcsx2": {"uchii": _word(state)}}
		parts.append(["state:pcsx2:uchii", "x%s%s.p2s" % [SaveUnit.tag(Ps2Pack.mark(pack)), about], state])
	t.eq((await _wait(a.push.bind(RommSavesApi.form(manifest, parts, "edge"), "edge")))[0], "ok", "the other device sends its card")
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
	# Another app can send one whole card for each game on it.
	await _anew()
	var whole := M.pack({M.FOLDER_A: {"save": "A"}, M.FOLDER_B: {"data": "B"}})
	var first := g
	for of: Game in [first, second]:
		g = of
		await _sends(whole, "Mcd001.ps2")
	for of: Game in [first, second]:
		told.clear()
		t.eq([await s.before(of, "pcsx2"), told], [true, [["fetched", "Legion Go"]]], "the same card for two games: each gets its own save")
	g = first
	t.eq([_mark() != "", _mark(second) != ""], [true, true], "and both are here")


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


# ---- the place where the game was closed


const DISC := "SLES-00001 (0123ABCD)"
var _states := {}
const ABOUT := " (pcsx2 9a590000 SLES-00001 0123ABCD)"


## As PCSX2 packs one. `text` tells them apart.
func _state(text: String, form := 0x9a590000) -> PackedByteArray:
	# A zip says when it was made, so the same one again would be another.
	if not _states.has([text, form]):
		_states[[text, form]] = _pack_state(text, form)
	return _states[[text, form]]


func _pack_state(text: String, form: int) -> PackedByteArray:
	var file := OS.get_user_data_dir() + "/test-saves/made.zip"
	var z := ZIPPacker.new()
	z.open(file)
	var number_ := PackedByteArray()
	number_.resize(36)
	number_.encode_u32(0, form)
	for one: Array in [[Pcsx2State.FORM, number_], [Pcsx2State.PICTURE, _png()], ["eeMemory.bin", text.to_utf8_buffer()]]:
		z.start_file(one[0])
		z.write_file(one[1])
		z.close_file()
	z.close()
	return FileAccess.get_file_as_bytes(file)


## What RomM calls it.
func _word(state: PackedByteArray) -> String:
	var file := OS.get_user_data_dir() + "/test-saves/word.zip"
	SafeFile.write(file, state)
	var z := Pcsx2Zip.open(file)
	return z.word() if z else SaveUnit.md5(state)


func _says(form := "9a590000") -> void:
	t.put(Pcsx2State._data() + "/logs/emulog.txt", "[ 0.1] PCSX2 v2.8.2\n[ 0.1] Savestate version: 0x%s\n[ 0.2]   Serial: SLES-00001\n[ 0.2]   CRC: 0123ABCD\n" % form)


## The game runs for a minute, saves `save` unless that is "", and is closed at
## a place. Gives that.
func _plays_to(save: String, place: String) -> PackedByteArray:
	KeptState.begin("pcsx2", g, true)
	if save != "":
		_play(save)
	_says()
	var bytes := _state(place)
	SafeFile.write(Pcsx2State.folder() + "/" + DISC + Pcsx2State.END, bytes)
	KeptState.finish("pcsx2", g, int(Time.get_unix_time_from_system()) - 60, true, true)
	return bytes


func _starts_at() -> PackedByteArray:
	Prefs.write(RomResume.PREF, true)
	var at := KeptStart.to_start("pcsx2", g)
	Prefs.write(RomResume.PREF, false)
	return FileAccess.get_file_as_bytes(at) if at != "" else PackedByteArray()


func places() -> void:
	await _anew()
	Prefs.write(RommSaves.STATES, true)
	var ours := _plays_to("one", "place one")
	t.eq(_starts_at() == ours, true, "here it goes on where it was closed")
	await _close()
	var c := await _current()
	var one: Dictionary = c.states.pcsx2.uchii
	t.eq([one.content_hash, one.file_name.contains("(save %s)%s" % [_mark().left(12), ABOUT]), one.screenshot != null], [_word(ours), true, true], "the place goes along with the save, and says which save, disc and PCSX2 it belongs to")
	var second_place := _plays_to("", "place two")
	await _close()
	t.eq([told, (await _current()).states.pcsx2.uchii.content_hash], [[["sent", ""], ["ended", "ok"]], _word(second_place)], "a new place alone is sent too")
	# From the other device.
	var slot := Pcsx2State.folder() + "/" + DISC + ".03.p2s"
	var own := _state("my own")
	SafeFile.write(slot, own)
	t.touch(slot, int(Time.get_unix_time_from_system()) - 500)
	var theirs := _state("their place")
	await _sends(M.one("two", 15), "", theirs, ABOUT)
	t.eq([await _begin(), _is_here("two"), _starts_at() == theirs], [true, true, true], "both come back together, and the game goes on there")
	t.eq(FileAccess.get_file_as_bytes(slot) == own, true, "the player's slots stay")
	t.eq(FileAccess.get_md5(KeptState.older(g)), SaveUnit.md5(second_place), "the place from before steps back")
	t.eq(SaveShelf.all("ps2", SaveUnit.stem(g.path))[0].state, SaveUnit.md5(second_place), "and is among the earlier ones with its save")
	await _close()
	t.eq(told, [["ended", "ok"]], "nothing goes back")
	# Only a save comes: the place here belongs to the one before.
	await _sends(M.one("three", 16))
	t.eq([await _begin(), _is_here("three"), _starts_at().is_empty()], [true, true, true], "a place that belongs to another save does not count")
	s.bring_back(g, s.earlier(g)[0], func(how: String) -> void: told.append(how))
	await _until(func() -> bool: return "ok" in told and not s._busy, "an earlier one comes back")
	t.eq([_is_here("two"), _starts_at() == theirs], [true, true], "with the place that belongs to it")
	# One that this PCSX2 cannot load.
	for about: String in [" (pcsx2 9a590001 SLES-00001 0123ABCD)", " (pcsx2 9b000000 SLES-00001 0123ABCD)"]:
		var n := about.hash()
		await _sends(M.one("v%d" % n), "", _state("newer %d" % n), about)
		t.eq([await _begin(), _is_here("v%d" % n), _starts_at().is_empty(), told], [true, true, true, [["fetched", "Legion Go"], ["refused", "other_form"]]], "from another PCSX2 only the save comes, and the player hears why")
	await _sends(M.one("four"), "", _state("other disc"), " (pcsx2 9a590000 SLES-00009 0123ABCD)")
	t.eq([await _begin(), _is_here("four"), _starts_at().is_empty()], [true, true, true], "nor does one of another disc")
	await _sends(M.one("five"), "", "not a state".to_utf8_buffer(), ABOUT)
	t.eq([await _begin(), _is_here("four"), told], [true, true, [["refused", "damaged"]]], "one that is not whole changes nothing here")
	await _sends(M.one("six"), "", _state("refused"), ABOUT)
	await _begin()
	KeptState.forget(g, true)
	t.eq([await _begin(), _starts_at().is_empty(), told], [true, true, []], "one that PCSX2 refused is not fetched again")
	# The card full, or PCSX2 at it: then no place without its save either.
	emulator_runs = true
	await _sends(M.one("seven"), "", _state("seven"), ABOUT)
	t.eq([await _begin(), _is_here("six"), _starts_at().is_empty()], [true, true, true], "while the card is in use neither comes")
	emulator_runs = false
	# Never saved in the game.
	await _anew()
	SafeFile.write(_card(), M.card({M.B: M.other()}))
	var alone := _plays_to("", "only a place")
	await _close()
	c = await _current()
	t.eq([c.save, c.states.pcsx2.uchii.content_hash], [null, _word(alone)], "a game that never saved has only its place")
	Cards.clean(t)
	s.free()
	s = _new_saves()
	SafeFile.write(_card(), M.card({M.B: M.other()}))
	t.eq([await _begin(), _starts_at() == alone, _mark(second) == Ps2Pack.mark(M.other())], [true, true, true], "which another device goes on from")
	Prefs.write(RommSaves.STATES, false)
	_plays_to("eight", "not sent")
	await _close()
	t.eq(SaveSnap.from(await _current()).state_for("pcsx2"), [], "without Save states too only the save goes")


func _look() -> void:
	told.clear()
	s.look_at_all()
	await _until(func() -> bool: return told.has(["ended", "ok"]) and not s._busy, "all are looked at")


## How the list of saves would say it.
func _stands() -> String:
	var a := RommSavesApi.new()
	t.root.add_child(a)
	var c: Array = await _wait(a.channels.bind([SaveIndex.new(l).twin(g).files[0][0]]))
	a.free()
	var h := SaveUnit.read("ps2", g.path, g.key(), "pcsx2", true)
	return SaveStanding.live(s.notes.of(SaveNotes.id_of(g)), [h.save, h.state], c[1], "ps2", "pcsx2", true)[0]


## The other device has a PCSX2 whose places do not load here. It went on from
## the same save and did not save in the game.
func other_version() -> void:
	const NEWER := " (pcsx2 9b000000 SLES-00001 0123ABCD)"
	Prefs.write(RommSaves.STATES, true)
	for pick: String in ["here", "there"]:
		await _anew()
		var old := _plays_to("one", "old place")
		await _close()
		await _look()
		var theirs := _state("later place", 0x9b000000)
		await _sends(M.one("one", 15), "", theirs, NEWER)
		var id: int = (await _current()).id
		t.eq([await _begin(), told, _starts_at() == old], [true, [["refused", "other_form"]], true], "a later place that does not load here: the player hears of it")
		t.eq(await _begin() and told.is_empty(), true, "once")
		await _look()
		t.eq([told, int((await _current()).id) == id, await _stands()], [[["ended", "ok"]], true, SaveStanding.NEWER_THERE], "the old place from here never goes on top of it")
		var on := _plays_to("", "gone on here")
		await _ended()
		var c := await _current()
		t.eq([told, int(c.id) == id, s.choices().size(), s.choices()[0][2].why if s.choices() else ""], [[["ended", "ok"]], true, 1, "form"], "both went on from the same save: the player is asked")
		var words := (await _saves()).snapshots.map(func(one: Dictionary) -> String: return one.states.get("pcsx2", {}).get("uchii", {}).get("content_hash", "")) as Array
		t.eq([_word(theirs) in words, _word(on) in words], [true, true], "and both are safe there")
		s.answer_with(SaveNotes.id_of(g), pick)
		t.eq([await _begin(), s.choices().size(), (await _current()).states.pcsx2.uchii.content_hash, _starts_at() == on], [true, 0, _word(on if pick == "here" else theirs), true], "what was chosen counts there, and here nothing is lost: " + pick)
		var kept: Array = (await _saves()).snapshots.filter(func(one: Dictionary) -> bool: return one.is_pinned or one.kind == "channel").map(func(one: Dictionary) -> String: return one.states.get("pcsx2", {}).get("uchii", {}).get("content_hash", ""))
		t.eq([_word(theirs) in kept, _word(on) in kept], [true, true], "the other one is kept")
	# Saved in the game after that was told: that is newer than both.
	await _anew()
	_says()
	await _sends(M.one("two"), "", _state("later place", 0x9b000000), NEWER)
	t.eq([await _begin(), told, _is_here_alone("two")], [true, [["fetched", "Legion Go"], ["refused", "other_form"]], true], "only the save comes")
	_plays_to("three", "here")
	await _close()
	t.eq(told, [["sent", ""], ["ended", "ok"]], "and going on from that save is no question")
	Prefs.write(RommSaves.STATES, false)


## "Decide later" stays that, until the player decides.
func still_open() -> void:
	# The place there is from another PCSX2, and then the game saves here.
	for off: bool in [false, true]:
		await _anew()
		Prefs.write(RommSaves.STATES, true)
		_plays_to("one", "old place")
		await _close()
		await _sends(M.one("one", 15), "", _state("later place", 0x9b000000), " (pcsx2 9b000000 SLES-00001 0123ABCD)")
		var id: int = (await _current()).id
		await _begin()
		_plays_to("", "gone on here")
		await _close()
		t.eq([await _begin(), s.choices().size()], [false, 1], "both went on from one save")
		s.answer_with(SaveNotes.id_of(g), "later")
		await _begin()
		if off:
			Prefs.write(RommSaves.STATES, false)
			await _look()
			t.eq(s.choices().size(), 1, "without states the question about a place is not settled by itself")
		_plays_to("saved in the game", "further")
		await _close()
		t.eq([int((await _current()).id) == id, s.choices().size()], [true, 1], "a new save here does not answer it, states off: %s" % off)
		t.eq((await _hashes()).size() >= 3, true, "and is safe there, beside theirs")
		s.answer_with(SaveNotes.id_of(g), "here")
		t.eq([await _begin(), s.choices().size(), SaveSnap.from(await _current()).save()], [true, 0, Ps2Pack.mark(M.one("saved in the game")).left(12)], "the answer does")
	Prefs.write(RommSaves.STATES, false)
	# Another card was in the slot, and then the usual one again.
	await _anew()
	_play("newest")
	await _close()
	var there: int = (await _current()).id
	SafeFile.write(Pcsx2State.cards() + "/Old.ps2", M.card({M.A: M.one("years ago")}))
	_use_card("Old.ps2")
	await _look()
	t.eq(s.choices().size(), 1, "another card is a question")
	_play_on("Old.ps2", "gone on")
	await _close()
	t.eq([int((await _current()).id) == there, s.choices().size()], [true, 1], "playing on with it is no answer")
	_use_card("Mcd001.ps2")
	_play("gone on here")
	await _close()
	t.eq([int((await _current()).id) == there, s.choices().size()], [true, 1], "nor with the other one")


func _delete(serial := M.A) -> void:
	var i := Ps2Image.read(FileAccess.get_file_as_bytes(_card()))
	i.replace(serial, PackedByteArray())
	SafeFile.write(_card(), i.bytes())


## Both games have theirs on the server too.
func _has_sent(save: String) -> void:
	await _anew()
	_play(save)
	await _look()


## The player makes room on the card.
func deleted_here() -> void:
	for is_old: bool in [false, true]:
		await _has_sent("one")
		if is_old:
			# A note of 0.8.1.
			var note := s.notes.of(SaveNotes.id_of(g))
			note.erase("gone")
			s.notes.keep(SaveNotes.id_of(g), note)
			s.free()
			s = _new_saves()
			await _until(func() -> bool: return not s._busy, "Uchii starts again")
		_delete()
		for i in 2:
			await _look()
			t.eq([told, _mark(), s.waiting()], [[["ended", "ok"]], "", 0], "a look at all leaves a deleted save where it is")
		t.eq(await _stands(), SaveStanding.THERE, "and the list says where that is")
		await _sends(M.one("two"))
		await _look()
		t.eq(_mark(), "", "also when it is played elsewhere")
		t.eq([await _begin(), _is_here("two")], [true, true], "it comes when that game starts")
		_play("three")
		await _ended()
		t.eq(told, [["sent", ""], ["ended", "ok"]], "and goes on as before")
	# The place on the card that says it was deleted is taken by another game.
	await _has_sent("one")
	_delete()
	await s.before(second, "pcsx2")
	SafeFile.write(_card(), M.card({M.B: M.other("new")}))
	await _look()
	t.eq(_mark(), "", "it was noted before another game could save there")
	# Deleted inside another game, which saved in its place.
	await _has_sent("one")
	KeptState.begin("pcsx2", second, true)
	SafeFile.write(_card(), M.card({M.B: M.other("new")}))
	KeptState.finish("pcsx2", second, int(Time.get_unix_time_from_system()) - 60, true, true)
	told.clear()
	s.closed(second)
	await _until(func() -> bool: return s.notes.of(SaveNotes.id_of(g)).gone, "what went during a game is noted")
	await _until(func() -> bool: return not s._busy, "it is still")
	await _look()
	t.eq(_mark(), "", "and stays away as well")


## Another game gets its save into the place on the card that says so.
func deleted_and_taken() -> void:
	# In the same look.
	await _anew()
	SafeFile.write(_card(), M.card({M.B: M.other()}))
	await _look()
	_delete(M.B)
	await _sends(M.one("new on the other device"))
	for i in 2:
		await _look()
		t.eq([_mark() != "", _mark(second)], [true, ""], "a deleted save stays away when another one comes in its place")
	# When the player goes back to an earlier one.
	await _has_sent("one")
	await _sends(M.one("two"))
	await _look()
	SafeFile.write(_card(), M.card({M.B: M.other()}))
	_delete(M.B)
	told.clear()
	s.bring_back(g, s.earlier(g)[0], func(how: String) -> void: told.append([how]))
	await _until(func() -> bool: return told.has(["ok"]) and not s._busy, "an earlier one is back")
	await _look()
	t.eq([_mark() != "", _mark(second)], [true, ""], "also when that is an earlier one")
	# While saves are not kept there, the game is begun anew.
	await _has_sent("fifty hours")
	var id: int = (await _current()).id
	_delete()
	Prefs.write(RommSaves.KEEP, false)
	await _begin()
	_play("first minute")
	s.closed(g)
	await _until(func() -> bool: return not s._busy, "it has ended")
	Prefs.write(RommSaves.KEEP, true)
	await _look()
	t.eq([int((await _current()).id) == id, s.choices().size()], [true, 1], "a game begun anew while saves were not kept there is a question too")
	# PCSX2, started alone, deletes it and makes it again.
	await _has_sent("one")
	_delete()
	emulator_runs = true
	await _look()
	_play("two")
	emulator_runs = false
	await _look()
	t.eq([s.choices().size(), (await _current()).id == s.notes.of(SaveNotes.id_of(g)).id, _mark() == Ps2Pack.mark(M.one("two"))], [0, true, true], "what PCSX2 does while it runs is not taken for the player")


## A save can go in other ways, and then it comes back.
func not_deleted() -> void:
	for how: String in ["new card", "empty card", "older copy", "other card", "card made during a game"]:
		await _has_sent("one")
		KeptState.gone = {}
		match how:
			"new card": DirAccess.remove_absolute(_card())
			"empty card": SafeFile.write(_card(), Ps2Image.fresh())
			"older copy": SafeFile.write(_card(), M.card({M.B: M.other()}))
			"other card":
				_delete()
				DirAccess.rename_absolute(_card(), Pcsx2State.cards() + "/Other.ps2")
				_use_card("Other.ps2")
			"card made during a game":
				KeptState.begin("pcsx2", second, true)
				SafeFile.write(_card(), Ps2Image.fresh())
				KeptState.finish("pcsx2", second, int(Time.get_unix_time_from_system()) - 60, true, true)
		await _look()
		t.eq(_mark() == Ps2Pack.mark(M.one("one")), true, "a save that went in another way comes back: " + how)
	if WindowsEmulators.is_here():
		return
	await _has_sent("one")
	_delete()
	FileAccess.set_unix_permissions(_card(), 0)
	await _look()
	FileAccess.set_unix_permissions(_card(), FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	t.eq([told, s.notes.of(SaveNotes.id_of(g)).gone], [[["refused", "unread"], ["refused", "unread"], ["ended", "ok"]], false], "a card that nobody can read says nothing")


## Deleted here, and begun from the start without the server.
func begun_anew_here() -> void:
	await _has_sent("fifty hours")
	_delete()
	await _look()
	var id: int = (await _current()).id
	_play("first minute")
	await _ended()
	t.eq([int((await _current()).id) == id, s.choices().size()], [true, 1], "a game begun anew does not take the place of the one there")


## What the player reads after Send and fetch now.
func up_to_date() -> void:
	await _anew()
	var a := Activity.new()
	t.root.add_child(a)
	var feed := SavesFeed.new(a, Trouble.new(a), s, SavesMenus.new(s, Callable(), Callable(), Callable()))
	var now := func() -> Array:
		a.see()
		await _look()
		return [a.earlier[0].how, a.earlier[0].title, a.earlier[0].detail]
	_play("one")
	emulator_runs = true
	t.eq(await now.call(), ["bad", "2 saves are not up to date", SavesFeed.IN_USE], "while PCSX2 is open nothing went, and the player hears what to do")
	t.eq([a.look().text, Activity.word(a.earlier[0])], ["2 saves are not up to date", "Try again"], "in the pill too")
	emulator_runs = false
	s.send_waiting()
	await _until(func() -> bool: return s.waiting() == 0 and not s._busy, "they are sent by themselves")
	t.eq(a.earlier.any(func(one: Activity.Past) -> bool: return one.how == "bad"), false, "then nothing says any more that they are not")
	t.eq(await now.call(), ["good", "Your saves are up to date", ""], "and they are")
	# A newer one there is not fetched by itself.
	await _sends(M.one("two"))
	emulator_runs = true
	await now.call()
	emulator_runs = false
	s.send_waiting()
	await _until(func() -> bool: return s.waiting() == 0 and not s._busy, "nothing waits to be sent")
	t.eq([a.earlier.any(func(one: Activity.Past) -> bool: return one.how == "bad"), _mark() == Ps2Pack.mark(M.one("one"))], [true, true], "so the player can still try again")
	t.eq([(await now.call())[0], _mark() == Ps2Pack.mark(M.one("two"))], ["good", true], "and that fetches it")
	_delete()
	t.eq(await now.call(), ["good", "Your saves are up to date", "1 that you deleted here stays on your server"], "a deleted one is named")
	# Cards of its own, and no save of it anywhere.
	s.free()
	Cards.clean(t)
	await _demo("wipe=1&forget=1")
	s = _new_saves()
	feed = SavesFeed.new(a, Trouble.new(a), s, SavesMenus.new(s, Callable(), Callable(), Callable()))
	var ini := Pcsx2State._data() + "/gamesettings/SLES-00001_0123ABCD.ini"
	t.put(ini, "[MemoryCards]\nSlot1_Filename = Own.ps2\n")
	await _begin()
	t.eq([s.notes.of(SaveNotes.id_of(g)).why, (await now.call())[0], told], ["own_card", "good", [["ended", "ok"]]], "a game without any save is not behind")
	await _sends(M.one("from another device"))
	t.eq((await now.call())[0], "bad", "but when the server has one it is")
	SafeFile.write(Pcsx2State.cards() + "/Own.ps2", M.card({M.A: M.one("one")}))
	t.eq((await now.call())[0], "bad", "and with one on a card of its own")
	DirAccess.remove_absolute(ini)
	# A full card, also from the second time on.
	s.free()
	Cards.clean(t)
	await _demo("wipe=1&forget=1")
	s = _new_saves()
	feed = SavesFeed.new(a, Trouble.new(a), s, SavesMenus.new(s, Callable(), Callable(), Callable()))
	SafeFile.write(_card(), M.card({M.B: M.pack({M.FOLDER_B: {"data": "x".repeat(7800 * 1024)}})}))
	await _sends(M.one("y".repeat(500000)))
	for i in 3:
		t.eq(await now.call(), ["bad", "Save of %s is not up to date" % SavesFeed._short(g.plain_title()), SavesMenus.WHY.card_full], "a full card is told each time")
	t.eq(SavesFeed._why([[g, "inuse"], [second, "inuse"], [g, "card_full"]]), "%s and 1 more: %s" % [g.plain_title(), SavesFeed.IN_USE], "of several reasons the first, with its games")
	t.eq(feed != null, true, "the feed lives as long")
	a.free()


func _is_here_alone(save: String) -> bool:
	return _mark() == Ps2Pack.mark(M.one(save))


## As `_close`, when other games are noted too: those are looked at first.
func _ended() -> void:
	told.clear()
	s.closed(g)
	await _until(func() -> bool: return told.has(["ended", "ok"]) and not s._busy, "a round ends")


func _use_card(name_: String) -> void:
	t.put(Pcsx2State._data() + "/inis/PCSX2.ini", "[MemoryCards]\nSlot1_Filename = %s\n" % name_)


## The player takes an old card out of a drawer, with a save from years ago.
func another_card() -> void:
	for pick: String in ["here", "there"]:
		await _anew()
		_play("newest")
		await _close()
		t.eq(s.notes.of(SaveNotes.id_of(g)).card, "Mcd001.ps2", "the card is noted")
		var id: int = (await _current()).id
		SafeFile.write(Pcsx2State.cards() + "/Old.ps2", M.card({M.A: M.one("years ago"), M.B: M.other("old too")}))
		_use_card("Old.ps2")
		told.clear()
		s.closed(second)
		await _until(func() -> bool: return told.has(["ended", "ok"]) and not s._busy, "another game was played with the old card")
		t.eq([int((await _current()).id) == id, s.choices().size()], [true, 0], "its old save of this game goes nowhere")
		await _look()
		t.eq([told, int((await _current()).id) == id, s.choices().size(), s.choices()[0][2].why if s.choices() else ""], [[["ended", "ok"]], true, 1, "card"], "and not on top of the newest when all are looked at: the player is asked")
		t.eq(SavesMenus.two(s.choices()[0][2]).contains("another memory card"), true, "and hears why")
		s.answer_with(SaveNotes.id_of(g), pick)
		t.eq([await _begin(), _mark() == Ps2Pack.mark(M.one("years ago" if pick == "here" else "newest")), s.notes.of(SaveNotes.id_of(g)).card], [true, true, "Old.ps2"], "the choice is made: " + pick)
		_play_on("Old.ps2", "gone on", "old too")
		await _ended()
		t.eq([told, s.choices().size()], [[["sent", ""], ["ended", "ok"]], 0], "from then on that card is the usual one")
	# A note of 0.8.0 does not say which card it was. Any other game tells.
	await _anew()
	_play("one")
	await _close()
	s.notes.keep(SaveNotes.id_of(g), s.notes.of(SaveNotes.id_of(g)).merged({"card": ""}, true))
	told.clear()
	s.closed(second)
	await _until(func() -> bool: return told.has(["ended", "ok"]) and not s._busy, "another game was played with the usual card")
	t.eq(s.notes.of(SaveNotes.id_of(g)).card, "Mcd001.ps2", "the card of an old note is known after that")
	# The same save on a card with another name is no question.
	await _anew()
	_play("one")
	await _close()
	DirAccess.rename_absolute(_card(), Pcsx2State.cards() + "/New name.ps2")
	_use_card("New name.ps2")
	t.eq([await _begin(), s.choices().size()], [true, 0], "a card with a new name")
	_play_on("New name.ps2", "two")
	await _close()
	t.eq(told, [["sent", ""], ["ended", "ok"]], "goes on as before")
	# Notes of 0.8.0 have no name of a card.
	await _anew()
	_play("one")
	await _close()
	var note := s.notes.of(SaveNotes.id_of(g))
	note.erase("card")
	s.notes.keep(SaveNotes.id_of(g), note)
	await _until(func() -> bool: return not s._busy, "it is still")
	s.free()
	s = _new_saves()
	_play("two")
	await _close()
	t.eq([told, s.choices().size(), s.notes.of(SaveNotes.id_of(g)).card], [[["sent", ""], ["ended", "ok"]], 0, "Mcd001.ps2"], "notes from before go on without a question")


func _play_on(card: String, save: String, others := "other game") -> void:
	SafeFile.write(Pcsx2State.cards() + "/" + card, M.card({M.B: M.other(others), M.A: M.one(save)}))


func card_of_its_own() -> void:
	await _anew()
	_play("one")
	await _close()
	var menus := SavesMenus.new(s, Callable(), Callable(), Callable())
	t.eq(menus.note(g), "Your server has it.", "its save is there")
	t.put(Pcsx2State._data() + "/gamesettings/SLES-00001_0123ABCD.ini", "[MemoryCards]\nSlot1_Filename = Moon.ps2\n")
	_play_on("Moon.ps2", "five")
	await _close()
	t.eq([told, s.waiting()], [[["refused", "own_card"], ["ended", "ok"]], 0], "a game that got a card of its own: the player hears that it stays here")
	t.eq([menus.note(g), menus.row(g)[3]], [SavesMenus.WHY.own_card, ""], "and its menu does not say that the server has it")
	await _sends(M.one("two"))
	t.eq([await _begin(), _on_card("one")], [true, true], "nothing is put on a card it does not use")
	told.clear()
	SaveShelf.keep("ps2", SaveUnit.stem(g.path), {"psu": M.one("earlier")}, {}, "", 5)
	s.bring_back(g, s.earlier(g)[0], func(how: String) -> void: told.append(how))
	await _until(func() -> bool: return not told.is_empty(), "an earlier one is asked for")
	t.eq(told, ["own_card"], "and the reason is the right one")
	DirAccess.remove_absolute(Pcsx2State._data() + "/gamesettings/SLES-00001_0123ABCD.ini")
	t.eq([await _begin(), _is_here("two"), menus.note(g)], [true, true, "Your server has it."], "without that card it goes on as before")


func _on_card(save: String) -> bool:
	return Ps2Image.read(FileAccess.get_file_as_bytes(_card())).take(M.A) == M.one(save)


# ---- what must never get lost, see the checks this builds on


func _choice() -> String:
	return "pcsx2"


func _leaves(save: String, place: String) -> void:
	if place == "":
		_play(save)
	else:
		_plays_to(save, place)


func _is_all_here(save: String, place: String) -> bool:
	return _is_here(save) and _starts_at() == _state(place)


func _made(save: String, place: String) -> Array:
	var file := OS.get_user_data_dir() + "/test-saves/made.state"
	SafeFile.write(file, _state(place))
	return [{SaveUnit.PACK: M.one(save)}, {"file": file, "slot": InGame.CLOSED, "choice": "pcsx2", "md5": FileAccess.get_md5(file), "disc": DISC}]


func _other_plays(save: String, state := "", _core := "", _more := {}) -> void:
	_says()
	await _sends(M.one(save), "", _state(state) if state != "" else PackedByteArray(), ABOUT if state != "" else "")


## The card has no room for the oldest earlier save.
func card_full() -> void:
	await _anew()
	var stem := SaveUnit.stem(g.path)
	for i in SaveShelf.MOST:
		SaveShelf.keep("ps2", stem, {SaveUnit.PACK: M.one("earlier %d" % i if i > 0 else "y".repeat(500000))}, {}, "", i)
	SafeFile.write(_card(), M.card({M.B: M.pack({M.FOLDER_B: {"data": "x".repeat(7700 * 1024)}}), M.A: M.one("now")}))
	var oldest: Dictionary = s.earlier(g)[-1]
	t.eq([await _bring(oldest), _mark() == Ps2Pack.mark(M.one("now")), SaveShelf.files_of(oldest).is_empty()], [["card_full"], true, false], "no room on the card for the oldest earlier save: it is not lost over that")


## Windows took the old card away, and then the new one could not be moved.
func card_gone() -> void:
	await _anew()
	_leaves("one", "place one")
	var here := SaveUnit.read("ps2", g.path, g.key(), "pcsx2", true)
	var m := _made("two", "place two")
	var p: Dictionary = SavePlace.prepare({"system": "ps2", "path": g.path, "key": g.key(), "choice": "pcsx2", "states": true, "here": [here.save, here.state], "files": m[0], "state": m[1]})[1]
	DirAccess.remove_absolute(_card())
	emulator_runs = true
	t.eq([SavePlace.finish(p), p.has("then"), FileAccess.file_exists(_card() + SavePlace.PART)], [[], true, true], "the new card is the only one, so it waits")
	emulator_runs = false
	p = JSON.parse_string(JSON.stringify(p))
	t.eq([SavePlace.finish(p).size(), _is_all_here("two", "place two")], [2, true], "and gets its place later, with the other game on it")


## Windows takes the card away, and then refuses the new name. `all`: nothing
## gets the name of the card, else only the changed copy does not.
func _refuse(all: bool) -> void:
	SafeFile.in_two_steps = true
	SafeFile.stand_in = func(from: String, to: String) -> Error:
		if to != _card() or not (all or from.ends_with(SavePlace.PART)):
			return DirAccess.rename_absolute(from, to)
		DirAccess.remove_absolute(to)
		return FAILED


func _allow() -> void:
	SafeFile.stand_in = Callable()
	SafeFile.in_two_steps = two_steps


func _cards_there() -> Array:
	return [FileAccess.file_exists(_card()), FileAccess.file_exists(_card() + SavePlace.PART)]


func card_away() -> void:
	Prefs.write(RommSaves.STATES, false)
	await _anew()
	_play("one")
	await _close()
	await _sends(M.one("two"))
	_refuse(false)
	t.eq([await _begin(), _is_here("two"), _cards_there()], [true, true, [true, false]], "the copy is held, but can be read: the whole card is back at once")
	_allow()
	for ends: String in ["tries again", "starts again", "PCSX2 runs"]:
		await _anew()
		_play("one")
		await _close()
		await _sends(M.one("two"))
		_refuse(true)
		t.eq([await _begin(), s.is_held, _cards_there()], [false, true, [false, true]], "the card is away: no game starts without it")
		var copy := FileAccess.get_md5(_card() + SavePlace.PART)
		told.clear()
		t.eq([await s.before(second, "pcsx2"), s.is_held], [false, true], "nor another one that was on it")
		s.go_without(second)
		t.eq([await s.before(second, "pcsx2"), _cards_there()], [true, [false, true]], "unless the player wants that, and then the copy stays")
		t.eq((await s.before(second, "pcsx2")), false, "which counts once")
		await _look()
		t.eq([told, FileAccess.get_md5(_card() + SavePlace.PART) == copy, _cards_there()], [[["refused", "card_away"], ["ended", "ok"]], true, [false, true]], "a look at all of them leaves the copy alone, and says it once")
		_allow()
		if ends != "tries again":
			emulator_runs = ends == "PCSX2 runs"
			s.free()
			s = _new_saves()
			await _until(func() -> bool: return not s._busy, "Uchii starts again")
			t.eq(_cards_there(), [false, true] if emulator_runs else [true, false], "the next start of Uchii puts it back, if nobody is at the cards")
			emulator_runs = false
		t.eq([await s.before(second, "pcsx2"), _is_here("two"), _cards_there(), s.notes.of(SaveNotes.id_of(g)).placing], [true, true, [true, false], {}], "the whole card is back before any game starts: " + ends)


## The card is in its place, but somebody holds it, for good or only against
## writing. PCSX2 would start without it.
func card_held() -> void:
	if WindowsEmulators.is_here():
		return
	Prefs.write(RommSaves.STATES, false)
	await _anew()
	_play("one")
	await _close()
	var md5 := FileAccess.get_md5(_card())
	for mode: int in [0, FileAccess.UNIX_READ_OWNER]:
		FileAccess.set_unix_permissions(_card(), mode)
		t.eq([await _begin(), s.is_held], [false, true], "no game starts while its card is held")
		s.go_without(g)
		t.eq(await _begin(), true, "unless the player wants that")
		FileAccess.set_unix_permissions(_card(), FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
		t.eq([await _begin(), s.is_held, FileAccess.get_md5(_card()) == md5], [true, false, true], "and it does once that is over, with the same card")


## As version 0.8.0 could leave it, and with no server at all.
func card_away_unnoted() -> void:
	await _anew()
	Prefs.write(RommSaves.KEEP, false)
	var whole := M.card({M.B: M.other(), M.A: M.one("two")})
	var unused := PackedByteArray()
	unused.resize(Ps2Image.NEW_SIZE)
	unused.fill(0xFF)
	for card: PackedByteArray in [PackedByteArray(), unused]:
		Cards.clean(t)
		SafeFile.write(_card() + SavePlace.PART, whole)
		if not card.is_empty():
			SafeFile.write(_card(), card)
		t.eq([await s.before(second, "pcsx2"), _is_here("two"), _cards_there()], [true, true, [true, false]], "a card that was forgotten comes back")
	# The copy is damaged.
	Cards.clean(t)
	Ps2Saves._keep(_card(), whole)
	SafeFile.write(_card() + SavePlace.PART, whole.slice(0, 99999))
	t.eq([await s.before(g, "pcsx2"), _is_here("two")], [true, true], "else the last whole one from before")
	Cards.clean(t)
	SafeFile.write(_card() + SavePlace.PART, whole.slice(0, 99999))
	t.eq([await s.before(g, "pcsx2"), _cards_there()], [true, [false, false]], "and if none is whole, a new one is not held up for ever")
	# PCSX2 made another card, and a game was saved on that.
	Cards.clean(t)
	SafeFile.write(_card() + SavePlace.PART, whole)
	SafeFile.write(_card(), M.card({M.A: M.one("new")}))
	Ps2Saves.prepare(g.path, M.one("three"), _mark())
	t.eq(Array(DirAccess.get_files_at(Ps2Saves.BEFORE + "/Mcd001.ps2")).any(func(f: String) -> bool: return FileAccess.get_file_as_bytes(Ps2Saves.BEFORE + "/Mcd001.ps2/" + f) == whole), true, "the copy from before is kept, not written over")
	Prefs.write(RommSaves.KEEP, true)


## Only a place came, Uchii was ended, and the player went on without it.
func place_finished_late() -> void:
	await _anew()
	Prefs.write(RommSaves.STATES, true)
	_plays_to("two", "here")
	await _close()
	var file := OS.get_user_data_dir() + "/test-saves/their.p2s"
	SafeFile.write(file, _state("their place"))
	var h := SaveUnit.read("ps2", g.path, g.key(), "pcsx2", true)
	var got := SavePlace.prepare({"system": "ps2", "path": g.path, "key": g.key(), "choice": "pcsx2", "states": true, "here": [h.save, h.state], "files": h.files, "state": {"file": file, "md5": FileAccess.get_md5(file), "disc": DISC}})
	var id := SaveNotes.id_of(g)
	var note := s.notes.of(id)
	note.placing = got[1].merged({"channel": note.channel, "id": note.id + 1})
	s.notes.keep(id, note)
	s.free()
	_play("three")
	s = _new_saves()
	await _until(func() -> bool: return not s._busy, "Uchii starts again")
	t.eq([got[0], _starts_at().is_empty(), s.notes.of(id).was[0] == Ps2Pack.mark(M.one("two")), s.waiting()], ["ok", true, true, 1], "a place that is finished late does not hide a newer save")
	await _close()
	t.eq(told.has(["sent", ""]), true, "which is sent")
	Prefs.write(RommSaves.STATES, false)
