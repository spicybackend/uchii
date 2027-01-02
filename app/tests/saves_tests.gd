extends "res://tests/romm_tests.gd"
## Checks for keeping saves on the player's server, against the stand-in, with
## a second device and with everything that can go wrong on the way.

const Rules := preload("res://tests/save_rule_tests.gd")

var l: RommLibrary
var roms: RomLibrary
var s: RommSaves
var g: Game
var number := 0
## The second device has a key of its own.
var other := {}
var mine := {}
var told := []
var running := false


func run() -> void:
	if not _start("60"):
		t.eq(false, true, "the stand-in starts")
		return
	Rules.clean()
	Prefs.write("emulators/settings", {"retroarch": "ours"})
	Prefs.write(RommSaves.KEEP, true)
	Prefs.write(RommSaves.STATES, true)
	api = RommApi.new()
	t.root.add_child(api)
	other = await _with_rights("another-device", "Uchii on Legion Go")
	mine = await _with_rights("this-device", "Uchii")
	_use(mine)
	DirAccess.remove_absolute(LIST)
	l = _start_library()
	await _over(l)
	roms = RomLibrary.new()
	roms.installed = {"retroarch": {"kind": "program", "at": "/bin/true"}}
	await _put_game()
	s = _new_saves()
	await first_time()
	await there_and_back()
	await with_states()
	await both_changed()
	await nobody_there()
	await taken_off()
	await another_meanwhile()
	await lost_answer()
	await wrong_answers()
	await no_rights()
	await while_it_happens()
	await deleted()
	await clocks()
	await two_of_a_name()
	await earlier_again()
	await only_a_place()
	await question_stays()
	await all_at_once()
	await not_ours()
	await words()
	await forms()
	await never_lost()
	s.free()
	roms.free()
	l.forget()
	l.free()
	api.free()
	Accounts.forget("romm")
	for key: String in [RommSaves.KEEP, RommSaves.STATES, RommSaves.LEFT_OUT, "emulators/settings"]:
		Prefs.remove(key)
	Rules.clean()
	OS.kill(server.pid)


func _with_rights(device: String, name_: String) -> Dictionary:
	await _demo("interval=1")
	var p: Array = await _wait_long(api.pair, [base, device], [name_, RommApi.SCOPES + RommApi.SAVE_SCOPES])
	await _demo("approve=last")
	return (await _wait(api.approved.bind(base, p[1].secret)))[1]


func _wait_long(call_: Callable, first: Array, last: Array) -> Array:
	var got := []
	call_.callv(first + [func(how: String, what: Variant) -> void: got.append_array([how, what])] + last)
	await _until(func() -> bool: return not got.is_empty(), "an answer comes")
	return got


func _use(k: Dictionary) -> void:
	Accounts.write("romm", {"address": base, "token": k.token, "token_id": k.id, "saves": "yes" if RommSavesApi.may(k.scopes) else "", "device_id": k.device})


func _new_saves() -> RommSaves:
	return _new_saves_with(SaveNotes.new())


func _new_saves_with(notes: SaveNotes) -> RommSaves:
	var out := RommSaves.new(l, notes)
	out.library = roms
	out.is_playing = func() -> bool: return running
	out.went.connect(func(what: String, _title: String, by: String) -> void: told.append([what, by]))
	out.refused.connect(func(_title: String, why: String) -> void: told.append(["refused", why]))
	out.ended.connect(func(how: String, _count: Dictionary, _asked: bool) -> void: told.append(["ended", how]))
	t.root.add_child(out)
	return out


## One of the server's SNES games, here under the same name.
func _put_game() -> void:
	for r: Dictionary in l._list.games.values():
		if r.system == "snes" and not r.folder:
			number = r.id
			break
	var r: Dictionary = l._list.games[number]
	var path: String = OS.get_user_data_dir() + "/test-saves/snes/" + r.name
	var bytes := PackedByteArray()
	bytes.resize(r.files[0][2])
	SafeFile.write(path, bytes)
	g = Rules.game(path)
	roms._by_system = {"snes": [g] as Array[Game]}
	roms.roms = [g] as Array[Game]
	l.use_local(roms.roms)
	await _until(func() -> bool: return SaveIndex.new(l).twin(g) != null, "the server's game is found here")


func _save_file() -> String:
	return "user://saves/snes/saves/%s.srm" % SaveUnit.stem(g.path)


func _state_file(slot := 0) -> String:
	return InGame.state_file("retroarch", g, slot)


## What a game of the player leaves behind.
func _play(save: String, state := "", slot := 0) -> void:
	SafeFile.write(_save_file(), Rules.bytes(save))
	if state != "":
		SafeFile.write(_state_file(slot), Rules.bytes(state))
		SafeFile.write(_state_file(slot) + ".png", _png())
		RomResume.note("ra:snes9x", g, slot)


func _png() -> PackedByteArray:
	return Image.create(4, 4, false, Image.FORMAT_RGB8).save_png_to_buffer()


func _is_here(save: String, state := "") -> bool:
	var h := Rules.read(g)
	return h.save == SaveUnit.md5(Rules.bytes(save)) and h.state == (SaveUnit.md5(Rules.bytes(state)) if state != "" else "")


## The end of a game, until everything about it is done.
func _close() -> void:
	told.clear()
	s.closed(g)
	await _until(func() -> bool: return not s._busy, "a round ends")


func _begin() -> bool:
	told.clear()
	return await s.before(g, "ra:snes9x")


func _saves() -> Dictionary:
	return (await _demo("saves=1")).saves


func _current() -> Dictionary:
	var all: Array = (await _saves()).channels
	return all[0].current if not all.is_empty() and all[0].current != null else {}


func _hashes() -> Array:
	return (await _saves()).snapshots.map(func(one: Dictionary) -> String: return one.save.content_hash if one.save != null else "")


## The other device goes on from what the server has, and sends that.
func _other_plays(save: String, state := "", core := "snes9x", more := {}) -> void:
	_use(other)
	var a := RommSavesApi.new()
	t.root.add_child(a)
	var file := SaveIndex.new(l).twin(g).files[0][0] as int
	var c: Array = await _wait(a.channels.bind([file]))
	if c[1].is_empty():
		await _wait(a.new_channel.bind(file, "default"))
		c = await _wait(a.channels.bind([file]))
	var last: SaveChannel = c[1][0]
	var bytes := Rules.bytes(save)
	var manifest := {"rom_file_id": file, "channel_id": last.id, "expected_current_id": last.now.id if last.now else null, "save": {"hash": SaveUnit.md5(bytes), "shape": "SINGLE", "format": "native"}.merged(more), "emulator": "retroarch", "core": core}
	var parts := [["save", "x.srm", bytes]]
	if state != "":
		manifest.states = {core: {"uchii": SaveUnit.md5(Rules.bytes(state))}}
		parts.append(["state:%s:uchii" % core, "x%s.state" % SaveUnit.tag(SaveUnit.md5(bytes)), Rules.bytes(state)])
	t.eq((await _wait(a.push.bind(RommSavesApi.form(manifest, parts, "edge"), "edge")))[0], "ok", "the other device sends " + save)
	a.free()
	_use(mine)


## Everything as at first, here and there.
func _anew() -> void:
	await _until(func() -> bool: return not s._busy, "it is still")
	s.free()
	Rules.clean()
	await _demo("wipe=1&forget=1")
	s = _new_saves()


# ---- how it should go


func first_time() -> void:
	t.eq([s.why_not(g), await _begin(), told], ["", true, []], "nothing here and nothing there: the game just starts")
	_play("one")
	await _close()
	t.eq(told, [["sent", ""], ["ended", "ok"]], "after the game its save is sent")
	var c := await _current()
	t.eq([c.save.content_hash, c.save.core, c.kind, s.waiting()], [SaveUnit.md5(Rules.bytes("one")), "snes9x", "channel", 0], "and the server has it")
	await _demo("forget=1")
	await _close()
	t.eq([told, (await _demo()).asked.filter(func(a: Dictionary) -> bool: return a.method != "GET").size()], [[["ended", "ok"]], 0], "a game that saved nothing new sends nothing")
	t.eq((await _demo()).asked.all(func(a: Dictionary) -> bool: return a.token), true, "every question has the key")
	await _anew()
	# A new device: only opened once, so with an empty save.
	await _other_plays("theirs")
	var blank := PackedByteArray()
	blank.resize(64)
	SafeFile.write(_save_file(), blank)
	t.eq([await _begin(), _is_here("theirs"), told], [true, true, [["fetched", "Legion Go"]]], "a new device gets the save, and an empty one is no reason to ask")


func there_and_back() -> void:
	await _anew()
	for i in 3:
		_play("here %d" % i)
		await _close()
		await _other_plays("there %d" % i)
		t.eq([await _begin(), _is_here("there %d" % i)], [true, true], "round %d: the newer one is fetched before the start" % i)
	t.eq((await _hashes()).size(), 6, "and the server has all six")
	t.eq(s.earlier(g).map(func(e: Dictionary) -> bool: return not SaveShelf.files_of(e).is_empty()), [true, true, true], "three were put aside here")


func with_states() -> void:
	await _anew()
	_play("one", "state one", 2)
	await _close()
	var c := await _current()
	t.eq([c.states.snes9x.uchii.content_hash, c.states.snes9x.uchii.file_name.contains("(save %s)" % c.save.content_hash.left(12)), c.states.snes9x.uchii.screenshot != null], [SaveUnit.md5(Rules.bytes("state one")), true, true], "the state goes along, says which save it belongs to, and has its picture")
	# The same save, only a newer state.
	_play("one", "state two", 2)
	await _close()
	t.eq((await _current()).states.snes9x.uchii.content_hash, SaveUnit.md5(Rules.bytes("state two")), "a new state alone is sent too")
	await _other_plays("three", "state three")
	SafeFile.write(_state_file(5), Rules.bytes("my own"))
	t.eq([await _begin(), _is_here("three", "state three")], [true, true], "both come back together")
	var with := Rules.starts_with(g)
	t.eq(FileAccess.get_file_as_bytes(with) == Rules.bytes("state three"), true, "and the game starts there")
	t.eq([FileAccess.file_exists(with + ".png"), FileAccess.get_file_as_bytes(_state_file(5)) == Rules.bytes("my own")], [false, true], "without the picture of the state before, and with the player's own states")
	t.eq(SaveShelf.files_of(s.earlier(g)[0]).size() == 1 and FileAccess.get_md5(s.earlier(g)[0].dir + "/state") == SaveUnit.md5(Rules.bytes("state two")), true, "the state from before is among the earlier ones")
	# The game saved in between, so the state is of no use any more.
	_play("four")
	await _close()
	c = await _current()
	t.eq([c.save.content_hash, SaveSnap.from(c).state_for("snes9x")], [SaveUnit.md5(Rules.bytes("four")), []], "a newer save does not make the old state count")
	await _other_plays("five", "state five", "bsnes")
	t.eq([await _begin(), _is_here("five")], [true, true], "a state of another core stays there, the save comes")
	Prefs.write(RommSaves.STATES, false)
	_play("six", "state six")
	await _close()
	t.eq(SaveSnap.from(await _current()).state_for("snes9x"), [], "without states only the save is sent")
	Prefs.write(RommSaves.STATES, true)
	await _close()
	t.eq(SaveSnap.from(await _current()).state_for("snes9x").size(), 5, "and the state once that is on again")
	s._fresh = SaveNotes.id_of(g)
	s.did_not_start(g)
	t.eq(Rules.read(g).state, "", "a state the game did not start with is not tried again")


func both_changed() -> void:
	for pick: String in ["here", "there"]:
		await _anew()
		_play("base")
		await _close()
		await _other_plays("theirs", "their state")
		_play("mine", "my state")
		var channel: String = (await _saves()).channels[0].id
		t.eq([await _begin(), _is_here("mine", "my state"), s.choices().size()], [false, true, 1], "both changed: the game waits for the player")
		t.eq(s.choices()[0][2].by, "Legion Go", "who is told where the other one is from")
		s.answer_with(SaveNotes.id_of(g), "later")
		t.eq([await _begin(), _is_here("mine", "my state")], [true, true], "later: it starts with what is here")
		await _close()
		var all := await _saves()
		t.eq([all.snapshots.size(), all.snapshots[-1].kind, all.snapshots[-1].is_pinned, s.choices().size(), s.waiting()], [3, "branch", true, 1, 0], "after the game ours is safe there too, beside theirs")
		await _close()
		t.eq((await _saves()).snapshots.size(), 3, "but only once")
		s.answer_with(SaveNotes.id_of(g), pick)
		t.eq([await _begin(), s.choices().size()], [true, 0], "the choice is made: " + pick)
		if pick == "here":
			t.eq([_is_here("mine", "my state"), s.waiting()], [true, 0], "ours stays")
			t.eq([(await _current()).save.content_hash, s.earlier(g).map(func(e: Dictionary) -> String: return e.save), s.earlier(g)[0].from], [SaveUnit.md5(Rules.bytes("mine")), [SaveUnit.md5(Rules.bytes("theirs"))], "Legion Go"], "it is the one there now, and theirs is kept here")
		else:
			t.eq([_is_here("theirs", "their state"), s.earlier(g).map(func(e: Dictionary) -> String: return e.save)], [true, [SaveUnit.md5(Rules.bytes("mine"))]], "theirs is here, and ours is kept")
		var kept: Array = (await _saves()).snapshots.filter(func(one: Dictionary) -> bool: return one.is_pinned or one.kind == "channel").map(func(one: Dictionary) -> String: return one.save.content_hash)
		t.eq([SaveUnit.md5(Rules.bytes("mine")) in kept, SaveUnit.md5(Rules.bytes("theirs")) in kept, channel == (await _saves()).channels[0].id], [true, true, true], "and the server keeps both")
		t.eq([await _begin(), s.choices().size()], [true, 0], "nobody is asked twice")
	await _anew()
	_play("mine")
	await _other_plays("theirs")
	t.eq([await _begin(), s.choices().size()], [false, 1], "two saves at the first time are a question too")
	s.choose(SaveNotes.id_of(g), "there")
	await _until(func() -> bool: return not s._busy, "it is chosen from Activity")
	t.eq([_is_here("theirs"), (await _hashes()).has(SaveUnit.md5(Rules.bytes("mine")))], [true, true], "without a start as well")
	await _anew()
	_play("same")
	await _other_plays("same")
	t.eq([await _begin(), s.choices().size(), s.earlier(g).size()], [true, 0, 0], "the same save on both is no question")


# ---- what can go wrong


func nobody_there() -> void:
	await _anew()
	_play("one")
	await _close()
	await _demo("silent=1")
	_play("two")
	s.api.patience = 0.5
	var from := Time.get_ticks_msec()
	t.eq(await _begin(), true, "a silent server does not keep the game from starting")
	t.eq([Time.get_ticks_msec() - from < 4600, s.state], [true, "offline"], "after a few seconds")
	from = Time.get_ticks_msec()
	await _begin()
	t.eq(Time.get_ticks_msec() - from < 2000, true, "and sooner the next time")
	# The player presses B.
	s._failed_at = -RommSaves.MOMENT
	from = Time.get_ticks_msec()
	t.create_timer(0.3).timeout.connect(func() -> void: s.skip())
	t.eq([await _begin(), Time.get_ticks_msec() - from < 800], [true, true], "it can be skipped")
	t.eq([s.skip(), s.waiting()], [false, 1], "then nothing can be, and the save waits")
	OS.set_environment("UCHII_ROMM", "http://127.0.0.1:1")
	await _close()
	t.eq([told, s.waiting()], [[["ended", "offline"]], 1], "nobody there after the game")
	await t.create_timer(0.3).timeout
	t.eq(told.size(), 1, "it does not try again and again")
	s.free()
	OS.set_environment("UCHII_ROMM", "")
	await _demo("silent=0")
	s = _new_saves()
	t.eq(s.waiting(), 1, "it still waits after Uchii was closed")
	told.clear()
	l.ended.emit("ok")
	await _until(func() -> bool: return told.has(["ended", "ok"]), "the server is back")
	t.eq([told[0], s.waiting(), (await _current()).save.content_hash], [["sent", ""], 0, SaveUnit.md5(Rules.bytes("two"))], "and it goes by itself")
	# Uchii stays open meanwhile, and no other game is played.
	_play("three")
	OS.set_environment("UCHII_ROMM", "http://127.0.0.1:1")
	await _close()
	told.clear()
	await s.look_for_server()
	t.eq([told, s.waiting(), s._is_looking], [[], 1, false], "still away: nothing is said")
	OS.set_environment("UCHII_ROMM", "")
	running = true
	await _demo("forget=1")
	await s.look_for_server()
	t.eq((await _demo()).asked.size(), 0, "nothing is asked while a game runs")
	running = false
	await s.look_for_server()
	await _until(func() -> bool: return told.has(["ended", "ok"]), "it noticed that the server is back")
	t.eq([told[0], s.waiting(), (await _current()).save.content_hash], [["sent", ""], 0, SaveUnit.md5(Rules.bytes("three"))], "and sent what waited")
	await _demo("forget=1")
	await s.look_for_server()
	t.eq((await _demo()).asked.size(), 0, "with nothing left to send it asks no more")
	# Uchii started without a way to the server.
	var clocks_ := s.get_children().filter(func(n: Node) -> bool: return n is Timer)
	t.eq([clocks_.size(), clocks_[0].is_stopped(), clocks_[0].wait_time], [1, false, RommSaves.AGAIN], "it looks by the clock")
	l.ended.emit("offline")
	t.eq(s._is_away, true, "also when only the list of games found nobody")


func lost_answer() -> void:
	await _anew()
	_play("one")
	await _close()
	_play("two")
	await _demo("lost=1")
	await _close()
	t.eq([told, s.waiting(), (await _current()).save.content_hash], [[["ended", "offline"]], 1, SaveUnit.md5(Rules.bytes("two"))], "it arrived, but nobody said so")
	_play("three")
	t.eq([await _begin(), s.choices().size()], [true, 0], "our own save coming back is no question")
	await _close()
	var all := await _saves()
	t.eq([told[0], all.snapshots.size(), all.snapshots.all(func(one: Dictionary) -> bool: return one.kind == "channel")], [["sent", ""], 3, true], "and what came after goes on from there")
	_play("four")
	await _demo("lost=1")
	await _close()
	await _close()
	t.eq([s.waiting(), (await _saves()).snapshots.size()], [0, 4], "sent twice, it is there once")
	# The same with somebody else's in between.
	_play("five")
	await _demo("lost=1")
	await _close()
	await _other_plays("six")
	t.eq([await _begin(), s.choices().size(), _is_here("five")], [false, 1, true], "if another device went on from it, that is told by asking at worst")


func wrong_answers() -> void:
	await _anew()
	_play("one", "state")
	await _close()
	await _other_plays("two", "state two")
	for how: String in ["other=1", "short=1", "odd=1", "html=1", "broken=1", "busy=1", "redirect=http://localhost:1"]:
		await _demo(how)
		s._failed_at = -RommSaves.MOMENT
		t.eq([await _begin(), _is_here("one", "state"), s.earlier(g).size()], [true, true, 0], "a server with %s changes nothing here" % how)
		_play("one", "state")
		await _demo(how.get_slice("=", 0) + ("=" if how.begins_with("redirect") else "=0"))
	t.eq([await _begin(), _is_here("two", "state two")], [true, true], "and once it is well it goes on")
	_play("three", "large state".repeat(100))
	await _demo("small=1000")
	await _close()
	t.eq([told[0], told[1], (await _current()).save.content_hash], [["sent", ""], ["refused", "large_state"], SaveUnit.md5(Rules.bytes("three"))], "a state that is too large does not keep the save from being sent")
	_play("three and more")
	await _demo("small=10")
	await _close()
	t.eq([told[0], s.waiting()], [["refused", "large"], 0], "too large for the server: told, and not tried again")
	await _demo("small=1000000&hardcore=1")
	await _close()
	t.eq([told[0], s.waiting()], [["refused", "hardcore"], 0], "a hardcore save there is left alone")
	await _demo("hardcore=0")
	# What came is good, but there is no room to put it.
	await _other_plays("four")
	await _anew_here("three")
	SafeFile.failed = Callable()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_save_file() + ".coming.new"))
	s.answer_with(SaveNotes.id_of(g), "there")
	t.eq([await _begin(), _is_here("three")], [true, true], "if it cannot be written, ours stays")
	t.eq(told, [["refused", "full"]], "and that is told")
	t.wipe(ProjectSettings.globalize_path(_save_file() + ".coming.new"))


## This device forgets what it knew, but has a save.
func _anew_here(save: String) -> void:
	s.free()
	Rules.clean()
	s = _new_saves()
	_play(save)


func no_rights() -> void:
	await _anew()
	_play("one")
	await _demo("nosaves=1")
	await _close()
	t.eq([told, s.has_right(), s.is_ready(), s.waiting()], [[["ended", "rights"]], false, false, 1], "a key without the right is noticed")
	t.eq((await _wait(api.platforms.bind(func(j: Variant) -> Variant: return j)))[0], "ok", "and still good for the games")
	await _demo("forget=1")
	await _close()
	await _begin()
	t.eq((await _demo()).asked.size(), 0, "nothing more is asked with it")
	await _demo("nosaves=0")
	_use(mine)
	s.server_changed()
	await _close()
	t.eq([told[0], s.waiting()], [["sent", ""], 0], "with a new key it goes on")
	await _demo("version=5.4.1")
	var how := []
	s._knows_version = false
	s.turn_on(func(h: String) -> void: how.append(h))
	await _until(func() -> bool: return not how.is_empty(), "it looks which version")
	t.eq([how, s.is_ready()], [["old"], false], "an older RomM is told apart")
	await _demo("version=5.5.2")
	how.clear()
	s.turn_on(func(h: String) -> void: how.append(h))
	await _until(func() -> bool: return not how.is_empty() and not s._busy, "it looks again")
	t.eq([how, s.is_ready()], [["ok"], true], "after the update it works")
	t.eq(["5.5.0", "v5.6.0-beta", "6.0", "5.4.9", "4.9", "dev"].map(RommSavesApi.is_enough), [true, true, true, false, false, true], "which versions are enough")


func while_it_happens() -> void:
	await _anew()
	_play("one")
	await _close()
	await _demo("slow=1")
	_play("two")
	told.clear()
	s.closed(g)
	await t.create_timer(0.3).timeout
	_play("three")
	await _until(func() -> bool: return not s._busy, "it was sent")
	await _demo("slow=0")
	t.eq((await _current()).save.content_hash, SaveUnit.md5(Rules.bytes("two")), "what is sent is what was looked at")
	await _close()
	t.eq((await _current()).save.content_hash, SaveUnit.md5(Rules.bytes("three")), "and what came meanwhile follows")
	await _demo("slow=1")
	_play("four")
	s.closed(g)
	await t.create_timer(0.2).timeout
	var from := Time.get_ticks_msec()
	await _demo("slow=0")
	t.eq([await _begin(), Time.get_ticks_msec() - from < 2500], [true, true], "the next start does not wait for a save on its way")
	await _close()
	t.eq((await _current()).save.content_hash, SaveUnit.md5(Rules.bytes("four")), "which is sent after it")
	s.paused = true
	_play("five")
	await _close()
	t.eq([told, s.waiting()], [[], 1], "nothing is sent while a game runs")
	s.paused = false
	running = true
	s.look_at_all()
	await t.process_frame
	t.eq(told, [["ended", "offline" if s.state == "offline" else "playing"]], "nor with one behind Uchii")
	running = false


func deleted() -> void:
	await _anew()
	_play("one")
	await _close()
	await _demo("wipe=1")
	t.eq([await _begin(), _is_here("one")], [true, true], "deleted there: the one here stays")
	await _close()
	t.eq((await _saves()).channels, [], "and is not sent again by itself")
	_play("two")
	await _close()
	t.eq((await _current()).save.content_hash, SaveUnit.md5(Rules.bytes("two")), "until something new was played")
	DirAccess.remove_absolute(_save_file())
	t.eq([await _begin(), _is_here("two")], [true, true], "a save that is lost here comes back")
	SafeFile.write_text(SaveNotes.FILE, "broken")
	s.free()
	s = _new_saves()
	t.eq([await _begin(), s.choices().size()], [true, 0], "without our notes the same save is no question")
	SafeFile.write_text(SaveNotes.FILE, "broken")
	s.free()
	s = _new_saves()
	_play("three")
	t.eq(await _begin(), false, "and another one is asked about, never replaced")


func clocks() -> void:
	await _anew()
	_play("one")
	await _close()
	# The other device is a year behind, and this one a year ahead.
	await _demo("at=2025-12-30T05:00:00.0%2B00:00")
	await _other_plays("two")
	t.touch(ProjectSettings.globalize_path(_save_file()), int(Time.get_unix_time_from_datetime_string("2028-01-01")))
	t.eq([await _begin(), _is_here("two")], [true, true], "whatever the clocks say, what changed there is fetched")
	_play("three")
	t.touch(ProjectSettings.globalize_path(_save_file()), int(Time.get_unix_time_from_datetime_string("2020-01-01")))
	await _close()
	t.eq((await _current()).save.content_hash, SaveUnit.md5(Rules.bytes("three")), "and what changed here is sent")
	SafeFile.write(_state_file(1), Rules.bytes("from the future"))
	t.touch(_state_file(1), int(Time.get_unix_time_from_datetime_string("2030-01-01")))
	await _other_plays("four", "state four")
	# On Windows it is beside uchii.exe, and these run in Godot.
	WindowsHelper._path = OS.get_environment("UCHII_HELPER")
	if WindowsEmulators.is_here() and not WindowsHelper.is_here():
		WindowsHelper._path = ""
		t.eq("missing", "there", "UCHII_HELPER has to say where uchii-helper.exe is")
		return
	await _begin()
	WindowsHelper._path = ""
	t.eq([FileAccess.get_file_as_bytes(Rules.starts_with(g)) == Rules.bytes("state four"), _is_here("four", "state four")], [true, true], "a state with a time in the future does not get in the way")
	var ago := SavesMenus.choices({"by": "Legion Go", "ago": 7200, "asked": int(Time.get_unix_time_from_system()), "here": 0})
	t.eq([ago[0][3], ago[1][2], ago[1][3]], ["", "Legion Go on RomM", "2 h ago"], "each age by the clock it was written with")


func two_of_a_name() -> void:
	await _anew()
	l._local = [["snes", g.path, g.key()], ["snes", g.path.get_basename() + ".smc", "rom:x"]]
	t.eq(s.why_not(g), "name", "two games with one save stay out")
	l._local = [["snes", g.path, g.key()], ["snes", "/card/" + g.path.get_file(), "rom:x"]]
	t.eq(s.why_not(g), "", "the same file twice does not")
	s.leave_out(g, true)
	_play("one")
	await _close()
	t.eq([s.why_not(g), told, (await _saves()).channels], ["left", [], []], "a game the player left out")
	s.leave_out(g, false)
	var some := Rules.game("/roms/x.chd")
	some.system = "dreamcast"
	t.eq([s.why_not(some), s.why_not(Rules.game("/roms/snes/unknown.sfc"))], ["system", "server"], "others that stay out")
	Prefs.write("emulators/settings", {"retroarch": "own"})
	t.eq(s.why_not(g), "own", "with the player's own settings nobody knows where saves are")
	Prefs.write("emulators/settings", {"retroarch": "ours"})
	t.eq([SavesMenus.WHY.has("system"), SaveTrip.main_file(RommGame.from({"id": 1, "title": "", "system": "psx", "name": "M", "folder": true, "files": [[1, "a.bin", 1, ""], [2, "b.cue", 1, ""]], "cover": ""}))], [true, 2], "a disc's sheet stands for it")


func earlier_again() -> void:
	await _anew()
	_play("one", "state one")
	await _close()
	await _other_plays("two", "state two")
	await _begin()
	var how := []
	running = true
	s.bring_back(g, s.earlier(g)[0], func(h: String) -> void: how.append(h))
	t.eq([how, _is_here("two", "state two")], [["busy"], true], "not while the game runs")
	running = false
	how.clear()
	s.bring_back(g, s.earlier(g)[0], func(h: String) -> void: how.append(h))
	await _until(func() -> bool: return not how.is_empty() and not s._busy, "an earlier one comes back")
	t.eq([how, _is_here("one", "state one"), s.earlier(g)[0].save], [["ok"], true, SaveUnit.md5(Rules.bytes("two"))], "with its state, and the one before is kept in turn")
	t.eq([(await _current()).save.content_hash, (await _hashes()).size()], [SaveUnit.md5(Rules.bytes("one")), 3], "it goes to the server as something new")


## An earlier entry of a game that had not saved yet, from another core.
func only_a_place() -> void:
	await _anew()
	var file := OS.get_user_data_dir() + "/test-saves/made.state"
	SafeFile.write(file, Rules.bytes("place"))
	for core: String in ["ra:bsnes", ID_RA]:
		SaveShelf.keep("snes", SaveUnit.stem(g.path), {}, {"file": file, "slot": 0, "choice": core, "md5": FileAccess.get_md5(file)}, "", 5)
		_play("now")
		var n := s.earlier(g).size()
		if core != ID_RA:
			t.eq([await _bring(s.earlier(g)[0]), _is_here("now"), s.earlier(g).size()], [["other_core"], true, n], "a place from another core is refused before anything goes")
			t.eq(SavesMenus.WHY.has("other_core"), true, "with a reason")
		else:
			t.eq([await _bring(s.earlier(g)[0]), _is_here("now")], [["ok"], false], "one from this core comes back")
		await _until(func() -> bool: return not s._busy, "it is still")
		s.free()
		Rules.clean()
		s = _new_saves()


## "Decide later", and then the player goes back to the save both were built on.
func question_stays() -> void:
	await _anew()
	_play("base")
	await _close()
	await _other_plays("theirs")
	_play("mine")
	t.eq([await _begin(), s.choices().size()], [false, 1], "both changed")
	s.answer_with(SaveNotes.id_of(g), "later")
	await _begin()
	SaveShelf.keep("snes", SaveUnit.stem(g.path), {"srm": Rules.bytes("base")}, {}, "", 5)
	t.eq(await _bring(s.earlier(g)[0]), ["ok"], "an earlier one comes back")
	t.eq([await _begin(), _is_here("base"), s.choices().size()], [false, true, 1], "the question is still open, and nothing takes the place of what was picked")
	s.answer_with(SaveNotes.id_of(g), "there")
	t.eq([await _begin(), _is_here("theirs"), s.choices().size()], [true, true, 0], "until it is answered")


## A whole library, of which nearly nothing has a save.
func all_at_once() -> void:
	await _anew()
	await _other_plays("theirs")
	var games: Array[Game] = [g]
	var local := [["snes", g.path, g.key()]]
	var is_here := {number: g.key()}
	for r: Dictionary in l._list.games.values():
		if r.system == "snes" and not r.folder and r.id != number:
			var o := Rules.game("/roms/snes/" + r.name)
			games.append(o)
			local.append(["snes", o.path, o.key()])
			is_here[r.id] = o.key()
	for i in 3000:
		var o := Rules.game("/roms/snes/Another %d.sfc" % i)
		games.append(o)
		local.append(["snes", o.path, o.key()])
	roms._by_system.snes = games
	l._local = local
	l._here = is_here
	await _demo("forget=1")
	told.clear()
	var from := Time.get_ticks_msec()
	s.look_at_all()
	t.eq(Time.get_ticks_msec() - from < 200, true, "3000 games do not stop the picture, %d ms" % (Time.get_ticks_msec() - from))
	slowest = 0
	await _until(func() -> bool: return not s._busy, "all were looked at")
	t.eq([told, _is_here("theirs"), slowest < 200], [[["fetched", "Legion Go"], ["ended", "ok"]], true, true], "the one with something newer is fetched, the longest frame %d ms" % slowest)
	t.eq((await _demo()).asked.filter(func(a: Dictionary) -> bool: return a.path.begins_with("/api/channels")).size() <= 3, true, "and the others are asked about together")
	l._knows = false
	t.create_timer(0.3).timeout.connect(func() -> void: l._knows = true)
	await _other_plays("newer")
	t.eq([await _begin(), _is_here("newer")], [true, true], "a start right after Uchii's own waits until the list is there")
	roms._by_system.snes = [g] as Array[Game]
	l.use_local(roms.roms)
	await _until(func() -> bool: return l.is_settled(), "as before")


func not_ours() -> void:
	await _anew()
	_play("one")
	await _other_plays("of another program", "", "mgba")
	await _close()
	var all: Array = (await _saves()).channels
	t.eq([all.map(func(c: Dictionary) -> String: return c.label), all[0].current.save.core, _is_here("one")], [["default", "Uchii"], "mgba", true], "a save of another program stays, and ours goes beside it")
	t.eq([await _begin(), s.choices().size()], [true, 0], "without a question")
	# Uchii was ended while a save was getting its place.
	await _anew()
	_play("old")
	SafeFile.write(_save_file() + SavePlace.PART, Rules.bytes("new"))
	var note := s.notes.of(SaveNotes.id_of(g))
	note.placing = {"moves": [[_save_file() + SavePlace.PART, _save_file()]], "slot": -1, "system": "snes", "path": g.path, "key": g.key(), "choice": "ra:snes9x", "states": true, "channel": "c", "id": 9}
	s.notes.keep(SaveNotes.id_of(g), note)
	s.free()
	s = _new_saves()
	await _until(func() -> bool: return not s._busy, "the start finishes it")
	t.eq([_is_here("new"), s.notes.of(SaveNotes.id_of(g)).id, s.notes.of(SaveNotes.id_of(g)).placing], [true, 9, {}], "what was getting its place has it now")
	s.server_changed()
	t.eq(s.notes.of(SaveNotes.id_of(g)).id, 9, "the same server again keeps the notes")
	Accounts.note("romm", "address", "http://other:1")
	s.server_changed()
	t.eq(s.notes.of(SaveNotes.id_of(g)).id, 0, "another one does not")
	_use(mine)


# ---- what must never get lost, also run by the checks for a PlayStation 2


const ID_RA := "ra:snes9x"


func never_lost() -> void:
	await oldest_again()
	await states_later()
	await no_room_for_a_note()
	await states_off()
	await held_files()
	await vanished()
	Prefs.write(RommSaves.STATES, true)


func _choice() -> String:
	return ID_RA


## A game is played up to this save and closed at this place.
func _leaves(save: String, place: String) -> void:
	_play(save, place)


func _is_all_here(save: String, place: String) -> bool:
	return _is_here(save, place)


## `[files, state]` as SaveShelf wants them.
func _made(save: String, place: String) -> Array:
	var file := OS.get_user_data_dir() + "/test-saves/made.state"
	SafeFile.write(file, Rules.bytes(place))
	return [{"srm": Rules.bytes(save)}, {"file": file, "slot": 0, "choice": _choice(), "md5": FileAccess.get_md5(file), "disc": ""}]


func _mark_of(save: String) -> String:
	return SaveUnit.mark(_made(save, "x")[0])


func _bring(e: Dictionary) -> Array:
	var how := []
	s.bring_back(g, e, func(h: String) -> void: how.append(h))
	await _until(func() -> bool: return not how.is_empty() and not s._busy, "going back is over")
	return how


## With as many earlier saves as are kept.
func oldest_again() -> void:
	await _anew()
	Prefs.write(RommSaves.STATES, true)
	var stem := SaveUnit.stem(g.path)
	for i in SaveShelf.MOST:
		var m := _made("earlier %d" % i, "place %d" % i)
		SaveShelf.keep(g.system, stem, m[0], m[1], "", 100 + i)
	_leaves("now", "place now")
	var oldest: Dictionary = s.earlier(g)[-1]
	t.eq([s.earlier(g).size(), oldest.save], [SaveShelf.MOST, _mark_of("earlier 0")], g.system + ": the list is full")
	t.eq([await _bring(oldest), _is_all_here("earlier 0", "place 0")], [["ok"], true], g.system + ": the oldest earlier save comes back, with its place")
	t.eq([s.earlier(g)[0].save, DirAccess.dir_exists_absolute(oldest.dir)], [_mark_of("now"), true], g.system + ": what was here is kept, and the one picked is not gone")
	t.eq([await _bring(s.earlier(g)[-1]), _is_all_here("earlier 0", "place 0")], [["ok"], true], g.system + ": the same one once more")
	_leaves("later", "place later")
	oldest = s.earlier(g)[-1]
	await _bring(s.earlier(g)[0])
	t.eq([s.earlier(g).size(), s.earlier(g).any(func(e: Dictionary) -> bool: return e.n == oldest.n)], [SaveShelf.MOST, false], g.system + ": after that there are as many as before")


## The server got a place from another device while nobody looked at those here.
func states_later() -> void:
	for pick: String in ["here", "there"]:
		await _anew()
		Prefs.write(RommSaves.STATES, false)
		await _other_plays("base", "their place")
		await _begin()
		t.eq(s.notes.of(SaveNotes.id_of(g)).id > 0, true, g.system + ": the save is known here, its place is not")
		_leaves("mine", "my place")
		Prefs.write(RommSaves.STATES, true)
		await _close()
		var all := await _saves()
		t.eq([all.snapshots.size(), all.snapshots[-1].kind, all.channels[0].current.id, s.choices().size()], [2, "branch", all.snapshots[0].id, 1], g.system + ": ours goes beside the one with a place we did not know, and the player is asked")
		await _anew()
		Prefs.write(RommSaves.STATES, false)
		await _other_plays("base", "their place")
		await _begin()
		_leaves("mine", "my place")
		Prefs.write(RommSaves.STATES, true)
		t.eq([await _begin(), s.choices().size()], [false, 1], g.system + ": asked before a start as well")
		s.answer_with(SaveNotes.id_of(g), pick)
		await _begin()
		t.eq([_is_all_here("mine", "my place") if pick == "here" else _is_all_here("base", "their place"), s.choices().size()], [true, 0], g.system + ": the answer gives that one: " + pick)


## The save would fit on the drive, the note about it does not.
func no_room_for_a_note() -> void:
	await _anew()
	Prefs.write(RommSaves.STATES, true)
	_leaves("one", "place one")
	await _close()
	await _other_plays("two", "place two")
	var was: int = s.notes.of(SaveNotes.id_of(g)).id
	var block := ProjectSettings.globalize_path(SaveNotes.FILE + SafeFile.PART)
	SafeFile.failed = Callable()
	DirAccess.make_dir_recursive_absolute(block)
	t.eq([await _begin(), told, _is_all_here("one", "place one")], [true, [["refused", "full"]], true], g.system + ": without room for the note nothing changes")
	t.eq(s.notes.of(SaveNotes.id_of(g)).placing, {}, g.system + ": and nothing is getting its place any more")
	t.wipe(block)
	s.notes.save()
	s.free()
	s = _new_saves()
	await _until(func() -> bool: return not s._busy, "Uchii starts again")
	t.eq([s.notes.of(SaveNotes.id_of(g)).id, s.choices().size()], [was, 0], g.system + ": the next start does not take it for done")
	t.eq([await _begin(), _is_all_here("two", "place two")], [true, true], g.system + ": so the newer one still comes")
	# The other way round: it is in its place, but the note still says it is not.
	await _anew()
	_leaves("one", "place one")
	await _close()
	await _other_plays("two", "place two")
	var noted := {}
	var job := s._trip.job_for(g, SaveIndex.new(l).twin(g), _choice())
	job.here = SaveUnit.read(g.system, g.path, g.key(), _choice(), true)
	var m := _made("two", "place two")
	var p := SavePlace.prepare({"system": g.system, "path": g.path, "key": g.key(), "choice": _choice(), "states": true, "here": [job.here.save, job.here.state], "files": m[0], "state": m[1]})
	t.eq(p[0], "ok", g.system + ": another save gets its place")
	noted = JSON.parse_string(JSON.stringify(p[1]))
	t.eq(SavePlace.finish(noted).size(), 2, g.system + ": once")
	_leaves("three", "")
	t.eq([SavePlace.finish(noted), SaveUnit.read(g.system, g.path, g.key(), _choice(), true).state], [[], ""], g.system + ": a save from after that is not taken for it, nor does its place belong to that")


## States do not go to the server, but what is here is copied with its place.
func states_off() -> void:
	await _anew()
	Prefs.write(RommSaves.STATES, false)
	_leaves("one", "place one")
	var state := SaveUnit.read(g.system, g.path, g.key(), _choice(), true).state_md5
	await _close()
	t.eq([state != "", s.notes.of(SaveNotes.id_of(g)).was[1]], [true, ""], g.system + ": the place stays here")
	await _other_plays("two")
	t.eq([await _begin(), _mark_here() == _mark_of("two")], [true, true], g.system + ": without states a newer save comes all the same")
	var e: Dictionary = s.earlier(g)[0]
	t.eq([e.save, e.state, FileAccess.get_md5(e.dir + "/state") if FileAccess.file_exists(e.dir + "/state") else ""], [_mark_of("one"), state, state], g.system + ": the save from before is kept with its place")
	t.eq([await _bring(e), _is_all_here("one", "place one")], [["ok"], true], g.system + ": and comes back with it")


## On Windows a scanner can hold the new file while the old one is gone already.
func held_files() -> void:
	var was := SafeFile.in_two_steps
	for goes_on: bool in [false, true]:
		await _anew()
		Prefs.write(RommSaves.STATES, true)
		_leaves("one", "place one")
		await _close()
		await _other_plays("two", "place two")
		SafeFile.in_two_steps = true
		SafeFile.stand_in = func(from: String, to: String) -> Error:
			if not from.ends_with(SavePlace.PART):
				return DirAccess.rename_absolute(from, to)
			DirAccess.remove_absolute(to)
			return FAILED
		t.eq([await _begin(), s.is_held], [false, true], g.system + ": the game does not start without the save that waits")
		var p: Dictionary = s.notes.of(SaveNotes.id_of(g)).placing
		t.eq([p.has("then"), p.get("moves", []).any(func(m: Array) -> bool: return m[0] != "" and FileAccess.file_exists(m[0])), s.waiting()], [true, true, 1], g.system + ": what could not get its place is kept, and so is the note")
		await _begin()
		t.eq(s.notes.of(SaveNotes.id_of(g)).placing.is_empty(), false, g.system + ": also when it fails once more")
		Prefs.write(RommSaves.KEEP, false)
		t.eq([await _begin(), s.is_held], [false, true], g.system + ": nor when saves are not kept on a server any more")
		Prefs.write(RommSaves.KEEP, true)
		t.eq([await _bring(s.earlier(g)[0]), s.notes.of(SaveNotes.id_of(g)).placing.is_empty()], [["held"], false], g.system + ": an earlier save does not run over it")
		s.go_without(g)
		t.eq([await _begin(), s.is_held, s.notes.of(SaveNotes.id_of(g)).placing.is_empty()], [true, false, false], g.system + ": the player can start without it, and it stays")
		SafeFile.stand_in = Callable()
		SafeFile.in_two_steps = was
		if goes_on:
			_leaves("three", "place three")
			await _begin()
			t.eq([_is_all_here("three", "place three"), s.notes.of(SaveNotes.id_of(g)).placing], [true, {}], g.system + ": a player who went on meanwhile keeps that")
			continue
		s.free()
		s = _new_saves()
		await _until(func() -> bool: return not s._busy, "Uchii starts again")
		t.eq([_is_all_here("two", "place two"), s.notes.of(SaveNotes.id_of(g)).placing, s.waiting()], [true, {}, 0], g.system + ": the next start finishes it")


## What waited is gone. Nobody may be locked out over that.
func vanished() -> void:
	var was := SafeFile.in_two_steps
	await _anew()
	Prefs.write(RommSaves.STATES, true)
	_leaves("one", "place one")
	await _close()
	await _other_plays("two", "place two")
	SafeFile.in_two_steps = true
	SafeFile.stand_in = func(from: String, to: String) -> Error:
		if not from.ends_with(SavePlace.PART):
			return DirAccess.rename_absolute(from, to)
		DirAccess.remove_absolute(to)
		return FAILED
	await _begin()
	for m: Array in s.notes.of(SaveNotes.id_of(g)).placing.moves:
		if m[0] != "":
			DirAccess.remove_absolute(m[0])
	SafeFile.stand_in = Callable()
	SafeFile.in_two_steps = was
	t.eq([await _begin(), _is_all_here("two", "place two"), s.notes.of(SaveNotes.id_of(g)).placing], [true, true, {}], g.system + ": what vanished while it waited is fetched again")


func _mark_here() -> String:
	return SaveUnit.read(g.system, g.path, g.key(), _choice(), false).save


# ---- what the player reads


func words() -> void:
	await _anew()
	var a := Activity.new()
	t.root.add_child(a)
	var opened := []
	var held := []
	var m := SavesMenus.new(s, func(title: String, fill: Callable, pick: Callable, _bright := false, note: Variant = "") -> void: opened.append([title, fill, pick, note]), func() -> void: pass, func() -> void: pass)
	var feed := SavesFeed.new(a, Trouble.new(a), s, m)
	t.eq(m.rows().map(func(r: SettingRow) -> String: return r.id), ["", "saves", "states", "saves_now", "saves_list"], "the rows in the settings")
	_play("one")
	await _close()
	t.eq([a.running.size(), a.earlier[0].title, a.look().text], [0, "Save of Moon sent", "Save of Moon sent"], "what went is told, and stays in Activity")
	a.see()
	OS.set_environment("UCHII_ROMM", "http://127.0.0.1:1")
	_play("two")
	await _close()
	t.eq([a.earlier[0].title, Activity.word(a.earlier[0]), a.look().text, a.look().more], ["1 save waits for your server", "Try again", "1 save waits for your server", "Could not be reached"], "a server that is away is told")
	a.see()
	await _close()
	t.eq([a.earlier.filter(func(p: Activity.Past) -> bool: return p.id == "saves/waits").size(), a.look().text], [1, "1 save waits for your server"], "again after each game, in one line")
	a.see()
	s.send_waiting()
	await _until(func() -> bool: return not s._busy, "a round by itself")
	t.eq([a.look().text, a.unseen], ["", false], "but not when Uchii only tried by itself")
	a.forget("saves/waits")
	feed._told.clear()
	l.ended.emit("offline")
	t.eq([a.earlier[0].id, a.look().text], ["saves/waits", "1 save waits for your server"], "a start without the server tells what still waits")
	a.see()
	OS.set_environment("UCHII_ROMM", "")
	await s.look_for_server()
	await _until(func() -> bool: return not s._busy and s.waiting() == 0, "the server is back")
	t.eq([a.look().text, a.earlier.any(func(p: Activity.Past) -> bool: return p.id == "saves/waits")], ["Save of Moon sent", false], "and it is told that the save went")
	a.see()
	# A round about several games is one message, and two games are two lines.
	for one: Array in [["Moon", 1], ["Sun", 2]]:
		s.going.emit(one[0], one[1], 2, false)
		s.went.emit("sent", one[0], "")
	t.eq(a.look().text, "", "not one after the other")
	s.going.emit("", 0, 0, false)
	s.ended.emit("ok", {"sent": 2, "fetched": 0, "ask": 0}, false)
	t.eq([a.look().text, a.earlier[0].title], ["2 saves sent", "2 saves sent"], "but together")
	a.see()
	s.going.emit("Sun", 1, 1, false)
	s.went.emit("sent", "Sun", "")
	s.going.emit("", 0, 0, false)
	s.ended.emit("ok", {"sent": 1, "fetched": 0, "ask": 0}, false)
	t.eq(a.earlier.map(func(p: Activity.Past) -> String: return p.title).count("Save of Moon sent"), 1, "the line of another game stays")
	a.see()
	s.went.emit("fetched", "Sun", "Legion Go")
	t.eq([a.look().text, a.earlier[0].title, a.earlier[0].detail], ["", "Save of Sun fetched", "From Legion Go"], "before a game only Activity has it")
	t.eq([SavesFeed._short("Moon"), SavesFeed._short("The Legend of the Long Name - A Link to the Past & Four Swords")], ["Moon", "The Legend of the Long Name - A Link to t…"], "a long title leaves room for the rest")
	OS.set_environment("UCHII_ROMM", "http://127.0.0.1:1")
	_play("three")
	await _close()
	a.see()
	OS.set_environment("UCHII_ROMM", "")
	Activity.word(a.earlier[0])
	a.act(a.earlier[0])
	await _until(func() -> bool: return not s._busy and s.waiting() == 0, "Try again")
	t.eq(a.earlier.any(func(p: Activity.Past) -> bool: return p.id == "saves/waits"), false, "then that is gone")
	await _other_plays("theirs")
	_play("mine")
	await _begin()
	var need := m.needs()
	t.eq([need.size(), need[0].title, need[0].detail, need[0].does], [1, "Which save of Moon?", "You played on this device and on Legion Go", "Choose"], "two saves need the player")
	need[0].act.call()
	t.eq([opened[-1][0], opened[-1][1].call().map(func(r: Array) -> String: return r[2])], ["Which save of Moon?", ["This device", "Legion Go on RomM", "Decide later"]], "who gets to choose")
	m.ask_held(g, func(without: bool) -> void: held.append(without))
	t.eq(opened[-1][1].call().map(func(r: Array) -> String: return r[2]), ["Try again", "Start without the save", "Not now"], "a game that was held back")
	for one: String in ["again", "without", "later"]:
		opened[-1][2].call(one)
	t.eq(held, [false, true], "starts again, or without, or not")
	opened.pop_back()
	opened[-1][2].call("there")
	await _until(func() -> bool: return not s._busy and _is_here("theirs"), "and it is done")
	t.eq([m.needs().size(), m.row(g)[3]], [0, "On RomM"], "after that nothing is needed")
	m.of(g)
	t.eq([opened[-1][1].call().map(func(r: Array) -> String: return r[0]), opened[-1][3].call()], [["keep", "earlier"], "Your server has it."], "the menu of the game")
	Accounts.note("romm", "saves", "")
	t.eq([m.rows()[-1].id, m.needs()[0].does], ["saves_right", "Connect"], "a key without the right leads to connecting again")
	_use(mine)
	for how: String in SavesMenus.WHY:
		t.eq(SavesMenus.WHY[how].ends_with("."), true, "words for " + how)
	a.free()
	t.eq(feed != null, true, "the feed lives as long")


## What was sent, in the form the server reads.
func forms() -> void:
	var f := RommSavesApi.form({"a": "é"}, [["save", "x\".srm", PackedByteArray([0, 13, 10, 255])]], "edge")
	t.eq(f.get_string_from_ascii().begins_with("--edge\r\nContent-Disposition: form-data; name=\"manifest\"\r\n\r\n{"), true, "a form")
	t.eq(RommAsk._date(PackedStringArray(["Server: x", "date: Wed, 30 Dec 2026 05:56:30 GMT"])), 1798610190, "the clock of the server")
	t.eq(RommAsk._date(PackedStringArray(["date: tomorrow"])), 0, "or none")


## The server is taken off while a save waits, and connected again.
func taken_off() -> void:
	await _anew()
	_play("one")
	await _close()
	await _demo("silent=1")
	s.api.patience = 0.5
	_play("two")
	await _close()
	t.eq(s.waiting(), 1, "a save waits")
	await _demo("silent=0")
	var kept := {}
	for id: String in s.notes.all():
		kept[id] = s.notes.of(id)
	Accounts.forget("romm")
	s.server_changed()
	await t.create_timer(0.2).timeout
	told.clear()
	s.send_waiting(true)
	await t.create_timer(0.3).timeout
	t.eq([s.notes.server, s.notes.of(SaveNotes.id_of(g)) == kept[SaveNotes.id_of(g)], s.waiting()], [base, true, 1], "the note stays, with its server")
	_play("three")
	# Also over a start without a server.
	s.free()
	s = _new_saves()
	t.eq(s.notes.server, base, "it is known after a start too")
	_use(mine)
	s._failed_at = -RommSaves.MOMENT
	s.server_changed()
	t.eq(s.waiting(), 1, "connected again it still waits")
	s.send_waiting(true)
	await _until(func() -> bool: return s.waiting() == 0 and not s._busy, "and it is sent")
	t.eq((await _current()).save.content_hash, SaveUnit.md5(Rules.bytes("three")), "as it was when the game ended")
	# A game runs, also one that was never sent, while all of it is turned off.
	for known: bool in [true, false]:
		if not known:
			await _anew()
			await _begin()
		Accounts.forget("romm")
		Prefs.write(RommSaves.KEEP, false)
		s.server_changed()
		_play("four" if known else "five")
		await s.closed(g)
		Prefs.write(RommSaves.KEEP, true)
		_use(mine)
		s.server_changed()
		t.eq(s.waiting(), 1, "its save waits when all is back, known there: %s" % known)
		s.send_waiting(true)
		await _until(func() -> bool: return s.waiting() == 0 and not s._busy, "and is sent")
		t.eq((await _current()).save.content_hash, SaveUnit.md5(Rules.bytes("four" if known else "five")), "the one from that game")
	# Another one starts over, but not while a save gets its place.
	s._busy = true
	var other_ := Accounts.read("romm", "token")
	Accounts.write("romm", {"address": "http://127.0.0.1:1", "token": other_, "saves": "yes"})
	s.server_changed()
	await t.process_frame
	t.eq([s.notes.server, s.is_ready()], [base, false], "not while it is at work, and nothing goes to the new one")
	s._busy = false
	await _until(func() -> bool: return s.notes.server == "http://127.0.0.1:1", "then it starts over")
	t.eq(s.waiting(), 0, "nothing waits for another server")
	_use(mine)
	s.server_changed()


## Calls `then` once, right when what is about to be sent was noted.
class Watched:
	extends SaveNotes
	var then := Callable()

	func keep(id: String, note: Dictionary) -> bool:
		if then.is_valid() and not note.tried.is_empty():
			then.call_deferred()
			then = Callable()
		return super(id, note)


## The player connects another server while a save is on its way to or from this
## one. The stand-in answers under both addresses.
func another_meanwhile() -> void:
	var switch := func() -> void:
		Accounts.write("romm", {"address": base.replace("127.0.0.1", "localhost"), "token": mine.token, "saves": "yes"})
		s.server_changed()
	await _anew()
	s.free()
	var notes := Watched.new()
	s = _new_saves_with(notes)
	_play("for the first")
	await _demo("forget=1")
	notes.then = switch
	await _close()
	await _until(func() -> bool: return s.notes.server.contains("localhost"), "the other one is followed")
	t.eq([(await _hashes()), (await _demo()).asked.filter(func(a: Dictionary) -> bool: return a.path.contains("snapshots")).size()], [[], 0], "a save for one server is not sent to another")
	t.eq([_is_here("for the first"), s.state], [true, ""], "it stays here, and says nothing about the other")
	_use(mine)
	s.server_changed()
	# The same server, connected again meanwhile.
	await _anew()
	s.free()
	notes = Watched.new()
	s = _new_saves_with(notes)
	_play("still wanted")
	await _demo("forget=1")
	notes.then = func() -> void:
		_use(mine)
		s.server_changed()
		s.send_waiting()
	await _close()
	await _until(func() -> bool: return not s._busy and s.waiting() == 0, "what was stopped is sent after that")
	t.eq((await _hashes()).size(), 1, "and only once")
	# The player stops it, while more was to come after it.
	await _anew()
	s.free()
	notes = Watched.new()
	s = _new_saves_with(notes)
	_play("stopped by hand")
	await _demo("forget=1")
	notes.then = func() -> void:
		s.send_waiting()
		s._stop()
	await _close()
	await _until(func() -> bool: return not s._busy, "a round that is stopped ends")
	t.eq([(await _hashes()).size(), s.waiting()], [0, 1], "stopped is stopped, and it waits for the next time")
	# A save that comes.
	await _anew()
	_play("one")
	await _close()
	await _other_plays("two")
	s.says.connect(func(text: String) -> void:
		if text.begins_with("Getting"):
			switch.call())
	t.eq([await _begin(), _is_here("one"), told], [true, true, []], "nothing of the first gets its place once there is another")
	_use(mine)
	s.server_changed()
	await _anew()
