extends "res://tests/saves_tests.gd"
## Checks for sending games to the player's server, against the stand-in, with
## everything that can go wrong on the way. scripts/demo_sending.py is its part.

var d: RommSend
var home := ""
var news := []
var activity: Activity
var feed: SendFeed


func run() -> void:
	home = OS.get_user_data_dir() + "/test-sending"
	t.wipe(home)
	DirAccess.make_dir_recursive_absolute(home)
	packs()
	jobs()
	if not _start("60"):
		t.eq(false, true, "the stand-in starts")
		return
	Rules.clean()
	_forget_jobs()
	Prefs.write("emulators/settings", {"retroarch": "ours"})
	Prefs.write(RommSend.SEND, true)
	Prefs.write(RommSaves.KEEP, true)
	api = RommApi.new()
	t.root.add_child(api)
	await rights()
	await _connect()
	DirAccess.remove_absolute(LIST)
	l = _start_library()
	await _over(l)
	l.use_local([] as Array[Game])
	await _until(l.is_settled, "it knows what is here")
	roms = RomLibrary.new()
	roms.installed = {"retroarch": {"kind": "program", "at": "/bin/true"}}
	s = _new_saves()
	d = _new_send()
	await one_file()
	await many_pieces()
	await of_discs()
	await new_system()
	await broken_off()
	await answer_lost()
	await end_refused()
	await small_pieces()
	await slow_scan()
	await folder_of_that_name()
	await in_the_way()
	await changed_here()
	await while_playing()
	await after_a_restart()
	await taken_off_too()
	await stopped()
	await two_stopped()
	await switched_off()
	await another_user()
	await many_games()
	counted()
	await all_fail()
	await shown_at_once()
	await never_shown()
	keys_held()
	await nobody_may_scan()
	await key_refused()
	await with_its_save()
	await menus()
	await _until(func() -> bool: return not d._busy, "nothing goes on any more")
	d.free()
	activity.free()
	s.free()
	roms.free()
	l.forget()
	l.free()
	api.free()
	Accounts.forget("romm")
	for key: String in [RommSend.SEND, RommSaves.KEEP, "emulators/settings"]:
		Prefs.remove(key)
	Rules.clean()
	_forget_jobs()
	t.wipe(home)
	OS.kill(server.pid)


func _forget_jobs() -> void:
	if FileAccess.file_exists(SendJob.FILE):
		DirAccess.remove_absolute(SendJob.FILE)


func _new_send() -> RommSend:
	var out := RommSend.new(l)
	out.tries.assign([0.05, 0.05])
	out.looks.assign([0.05, 0.1])
	out.arrived.connect(func(j: SendJob, was_there: bool) -> void: news.append(["there", j.path.get_file(), was_there]))
	out.landed.connect(func(j: SendJob) -> void: news.append(["landed", j.path.get_file()]))
	out.failed.connect(func(j: SendJob, why: String) -> void: news.append([j.path.get_file(), why]))
	out.waits_for_server.connect(func(how: String) -> void: news.append(["waits", how]))
	t.root.add_child(out)
	return out


func _connect(more := "") -> void:
	await _demo("interval=1&" + more)
	var p: Array = await _wait_long(api.pair, [base, "this-device"], ["Uchii", RommApi.SCOPES + RommApi.SAVE_SCOPES + RommApi.SEND_SCOPES])
	await _demo("approve=last")
	var k: Dictionary = (await _wait(api.approved.bind(base, p[1].secret)))[1]
	Accounts.write("romm", {"address": base, "token": k.token, "token_id": k.id, "saves": "yes" if RommSavesApi.may(k.scopes) else "", "send": "yes" if RommSendApi.may(k.scopes) else "no", "device_id": k.device})


## A game of the player, of so many bytes that are not all the same.
func _own(path: String, size := 5000, system := "snes") -> Game:
	_write(path, size)
	var out := Game.new()
	out.store = "rom"
	out.system = system
	out.path = home + "/" + path
	out.id = out.path.md5_text().left(16)
	out.title = path.get_file().get_basename()
	return out


func _write(path: String, size: int) -> void:
	var c := RandomNumberGenerator.new()
	c.seed = hash(path)
	var bytes := PackedByteArray()
	bytes.resize(size)
	for i in range(0, size, 97):
		bytes[i] = c.randi() % 256
	SafeFile.write(home + "/" + path, bytes)


## Sends it, and gives back the first thing that came of it.
func _go(some: Array[Game]) -> Array:
	news.clear()
	d.add_all(some)
	await _until(func() -> bool: return not news.is_empty(), "%s ends" % some[0].title)
	return news[0] if not news.is_empty() else []


## What the server has of a file: `[size, md5 is right]`.
func _arrived(system: String, name_: String, below: String, path: String) -> Array:
	var g_ := l.find(system, name_)
	for f: Array in g_.files if g_ else []:
		if f[1] == below:
			return [f[2] == FileAccess.get_size(home + "/" + path), f[3] == FileAccess.get_md5(home + "/" + path)]
	return []


func _sent() -> Dictionary:
	return (await _demo("sent=1")).sent


func _asked(what: String) -> int:
	return (await _demo()).asked.filter(func(a: Dictionary) -> bool: return a.method != "GET" and a.path.contains(what)).size()


# ---- without a server


func packs() -> void:
	var look := func(system: String, path: String) -> Array:
		var p := SendPack.look(system, home + "/" + path)
		return [p[0], p[1].map(func(f: Array) -> String: return f[0])]
	_write("p/One (World).sfc", 100)
	t.eq(look.call("snes", "p/One (World).sfc"), ["", ["One (World).sfc"]], "a game of one file")
	_write("p/Disc (Track 1).bin", 100)
	_write("p/Disc (Track 2).bin", 100)
	t.put(home + "/p/Disc.cue", "FILE \"Disc (Track 1).bin\" BINARY\r\n  TRACK 01 MODE2/2352\r\nFILE \"Disc (Track 2).bin\" BINARY\r\n")
	t.eq(look.call("psx", "p/Disc.cue"), ["", ["Disc.cue", "Disc (Track 1).bin", "Disc (Track 2).bin"]], "a sheet and its tracks, the sheet first")
	_write("p/cds/B.chd", 100)
	t.put(home + "/p/All.m3u", "Disc.cue\ncds/B.chd\n")
	t.eq(look.call("psx", "p/All.m3u"), ["", ["All.m3u", "Disc.cue", "cds/B.chd", "Disc (Track 1).bin", "Disc (Track 2).bin"]], "a list of discs, with the tracks of each")
	t.put(home + "/p/Half.cue", "FILE \"Half.bin\" BINARY\n")
	t.eq(look.call("psx", "p/Half.cue"), ["parts", []], "a missing track")
	t.put(home + "/p/deep/Up.m3u", "../cds/B.chd\n")
	t.eq(look.call("psx", "p/deep/Up.m3u"), ["folder", []], "a disc outside its folder")
	t.put(home + "/p/Hidden.m3u", ".cds/B.chd\n")
	_write("p/.cds/B.chd", 100)
	t.eq(look.call("psx", "p/Hidden.m3u"), ["name", []], "a hidden one, which RomM would pass over")
	_write("p/Clone.img", 100)
	_write("p/Clone.ccd", 100)
	t.eq(look.call("psx", "p/Clone.ccd"), ["", ["Clone.ccd", "Clone.img"]], "only the .sub may be missing")
	DirAccess.make_dir_recursive_absolute(home + "/p/Game.ps3")
	_write("p/Portable/EBOOT.PBP", 100)
	t.eq([look.call("ps3", "p/Game.ps3")[0], look.call("psp", "p/Portable/EBOOT.PBP")[0], look.call("wiiu", "p/code/game.rpx")[0]], ["folder", "folder", "folder"], "games that are folders")
	t.eq(look.call("snes", "p/None.sfc")[0], "gone", "one that is gone")
	_write("p/Hop [0100ABCD12340000].nsp", 100)
	t.eq(look.call("switch", "p/Hop [0100ABCD12340000].nsp"), ["", ["Hop [0100ABCD12340000].nsp"]], "a Switch game, though Uchii has no emulator for it")
	t.eq([SendPack.folder_of("D:/a.sfc"), SendPack.folder_of("/a.sfc"), SendPack.folder_of("/b/a.sfc")], ["D:/", "/", "/b/"], "a game right on a drive")
	for how: String in ["gone", "folder", "parts", "name"]:
		t.eq(SendPack.WHY.has(how), true, "words for " + how)


func jobs() -> void:
	var j := SendJob.new()
	for one: Array in [[1, 1, 1], [SendJob.PIECE, 1, SendJob.PIECE], [SendJob.PIECE + 1, 2, 4194305], [SendJob.PIECE * 3 - 1, 3, SendJob.PIECE]]:
		t.eq([j.pieces_of(one[0]), j.length_of(one[0])], [one[1], one[2]], "pieces of %d bytes" % one[0])
	j.system = "snes"
	j.key = "rom:a"
	j.path = home + "/a.sfc"
	j.files = [["a.sfc", home + "/a.sfc", SendJob.PIECE * 2, 5]]
	j.upload = "0a1b2c3d-0000"
	j.next = 1
	t.eq([j.size(), j.done()], [SendJob.PIECE * 2, SendJob.PIECE], "how far it is")
	SendJob.keep_all("http://nas", [j] as Array[SendJob])
	var back := SendJob.read_all("http://nas")
	t.eq([back.size(), back[0].record() if not back.is_empty() else {}], [1, j.record()], "it is kept")
	t.eq(SendJob.read_all("http://other").size(), 0, "but not for another server")
	j.next = 2
	SendJob.keep_now("http://nas", j)
	t.eq([SendJob.read_all("http://nas")[0].next, SendJob.read_all("http://other").size()], [2, 0], "how far the one on its way is comes from its own note")
	j.next = 3
	SendJob.keep_all("http://nas", [j] as Array[SendJob])
	t.eq([SendJob.read_all("http://nas")[0].next, FileAccess.file_exists(SendJob.NOW)], [3, false], "until the queue is kept again")
	SendJob.keep_now("http://nas", j)
	SendJob.keep_all("http://nas", [] as Array[SendJob])
	t.eq([FileAccess.file_exists(SendJob.FILE), FileAccess.file_exists(SendJob.NOW)], [false, false], "nothing is left of either")
	for bad: Variant in [null, {}, j.record().merged({"path": "../a"}, true), j.record().merged({"files": []}, true), j.record().merged({"system": "toaster"}, true)]:
		t.eq(SendJob.from(JSON.parse_string(JSON.stringify(bad))), null, "a broken note")
	t.eq(SendJob.from(JSON.parse_string(JSON.stringify(j.record().merged({"upload": "../../x"}, true)))).upload, "", "an upload that would lead elsewhere")
	t.eq(RommSendApi.read_place([{"id": 4.0, "slug": "ngc", "fs_slug": "gc", "rom_count": 0.0}, {"id": 9.0, "slug": "ngc", "fs_slug": "ngc", "rom_count": 5.0}, {"id": 2.0, "slug": "wii", "fs_slug": "wii", "rom_count": 9.0}], "gc"), [9], "the folder of a system with games in it")
	t.eq([RommSendApi.read_place([], "gc"), RommSendApi.read_place({}, "gc")], [[], null], "none, and no sense")


# ---- the key


func rights() -> void:
	await _demo("interval=1")
	for one: Array in [["", "yes"], ["norole=1", "no"], ["norole=0", "yes"]]:
		if one[0] != "":
			await _demo(one[0])
		var p := RommPair.new(api)
		t.root.add_child(p)
		p.start(base.trim_prefix("http://"))
		await _until(func() -> bool: return p.state == "waiting", "it finds the server")
		await _demo("approve=last")
		await _until(func() -> bool: return p.state == "ok", "it is approved")
		t.eq(Accounts.read("romm", "send"), one[1], "what the account may do is kept: " + one[0])
		p.free()
	Prefs.write(RommSend.SEND, false)
	var asks := RommPair.new(api)
	t.root.add_child(asks)
	asks.start(base.trim_prefix("http://"))
	await _until(func() -> bool: return asks.state == "waiting", "once more")
	await _demo("approve=last")
	await _until(func() -> bool: return asks.state == "ok", "and approved")
	t.eq(Accounts.read("romm", "send"), "", "without the setting nobody asks for it")
	asks.free()
	Prefs.write(RommSend.SEND, true)


# ---- when all goes well


func one_file() -> void:
	var g_ := _own("snes/Émile & Söhne #1 (World).sfc")
	var before_ := FileAccess.get_md5(g_.path)
	t.eq(await _go([g_] as Array[Game]), ["there", g_.path.get_file(), false], "a game arrives, whatever its name")
	t.eq(_arrived("snes", g_.path.get_file(), g_.path.get_file(), "snes/" + g_.path.get_file()), [true, true], "just as it is here")
	t.eq([FileAccess.get_md5(g_.path) == before_, d.is_empty(), FileAccess.file_exists(SendJob.FILE)], [true, true, false], "the file here stays, and nothing waits any more")
	news.clear()
	d.add_all([g_] as Array[Game])
	await _until(func() -> bool: return not news.is_empty(), "again")
	t.eq(news, [["there", g_.path.get_file(), true]], "sent twice, it was there already")


func many_pieces() -> void:
	await _demo("forget=1")
	var g_ := _own("snes/Large (World).sfc", SendJob.PIECE * 2 + 12345)
	t.eq(await _go([g_] as Array[Game]), ["there", "Large (World).sfc", false], "a larger one arrives")
	t.eq(_arrived("snes", "Large (World).sfc", "Large (World).sfc", "snes/Large (World).sfc"), [true, true], "whole")
	t.eq(await _asked("/api/roms/upload/"), 5, "in three pieces, with a start and an end")


func of_discs() -> void:
	_write("psx/Moon (Track 1).bin", 9000)
	_write("psx/Moon (Track 2).bin", 7000)
	var g_ := _own("psx/Moon.cue", 10, "psx")
	t.put(g_.path, "FILE \"Moon (Track 1).bin\" BINARY\nFILE \"Moon (Track 2).bin\" BINARY\n")
	t.eq(await _go([g_] as Array[Game]), ["there", "Moon.cue", false], "a game with its tracks arrives")
	var there := l.find("psx", "Moon")
	t.eq([there != null and there.in_folder, there.files.size() if there else 0], [true, 3], "as one game, in a folder")
	for name_: String in ["Moon.cue", "Moon (Track 1).bin", "Moon (Track 2).bin"]:
		t.eq(_arrived("psx", "Moon", name_, "psx/" + name_), [true, true], name_)
	l.use_local([g_] as Array[Game])
	await _until(func() -> bool: return l.all_here().values().has(g_.key()), "and it is the one that is here")


func new_system() -> void:
	var g_ := _own("gamegear/Fresh (World).gg", 3000, "gamegear")
	t.eq(await _go([g_] as Array[Game]), ["there", "Fresh (World).gg", false], "a system the server did not have")
	t.eq(l.find("gamegear", "Fresh (World).gg") != null, true, "is made there")


# ---- when it does not


func broken_off() -> void:
	await _demo("forget=1&stopat=1")
	var g_ := _own("snes/Cut (World).sfc", SendJob.PIECE + 5000)
	t.eq(await _go([g_] as Array[Game]), ["there", "Cut (World).sfc", false], "a lost connection")
	t.eq(_arrived("snes", "Cut (World).sfc", "Cut (World).sfc", "snes/Cut (World).sfc"), [true, true], "does no harm")
	t.eq(await _asked("/upload/start"), 1, "and it went on where it was")


func answer_lost() -> void:
	await _demo("forget=1&lose=1")
	var g_ := _own("snes/Quiet End (World).sfc")
	t.eq(await _go([g_] as Array[Game]), ["there", "Quiet End (World).sfc", false], "the last answer gets lost")
	t.eq(await _asked("/upload/start"), 1, "and nothing is sent twice")


func small_pieces() -> void:
	await _demo("forget=1&most=1000000")
	var g_ := _own("snes/Narrow (World).sfc", 2000000)
	t.eq(await _go([g_] as Array[Game]), ["there", "Narrow (World).sfc", false], "something in front takes only 1 MB")
	t.eq(_arrived("snes", "Narrow (World).sfc", "Narrow (World).sfc", "snes/Narrow (World).sfc"), [true, true], "so the pieces get smaller")
	t.eq((await _sent()).open, 0.0, "and the first try is not left behind")
	await _demo("most=1000")
	t.eq(await _go([_own("snes/Too Narrow (World).sfc", 2000000)] as Array[Game]), ["Too Narrow (World).sfc", RommSend.WHY.large], "too small even for those")
	await _demo("most=0")
	await _demo("early=1000000")
	t.eq(await _go([_own("snes/Early No (World).sfc", SendJob.PIECE)] as Array[Game]), ["there", "Early No (World).sfc", false], "also when it says so before it has the whole piece")
	await _demo("early=0")


## Something in front of the server answers when all pieces are there, and the
## server never hears that they are.
func end_refused() -> void:
	await _demo("forget=1&failend=1")
	t.eq(await _go([_own("snes/End (World).sfc")] as Array[Game]), ["there", "End (World).sfc", false], "the end does not come through")
	t.eq([await _asked("/upload/start"), await _asked("/complete")], [1, 2], "so it is said again, and nothing is sent twice")


func slow_scan() -> void:
	await _demo("slowscan=1&forget=1")
	d.long = 400
	news.clear()
	var g_ := _own("snes/Long Look (World).sfc")
	d.add_all([g_] as Array[Game])
	await _until(func() -> bool: return d.find(g_).is_landed, "all of it is there")
	await t.create_timer(1.5).timeout
	t.eq([news, d.has(g_)], [[], true], "a scan that takes long is not a failure")
	var second := _own("snes/Behind It (World).sfc")
	d.add_all([second] as Array[Game])
	await _until(func() -> bool: return d.find(second).is_landed, "another one lands while it goes on")
	await _until(func() -> bool: return not d._busy, "it stops asking after a while")
	t.eq([news, d.games().size(), d.find(second).waited], [[], 2, 0], "and for that one the time has not begun")
	await _demo("slowscan=0&scan=1")
	l.look()
	await _until(func() -> bool: return d.is_empty(), "the next look finds them")
	t.eq(news.map(func(n: Array) -> Variant: return n[0]), ["there", "there"], "both arrive")
	await _demo("blind=1")
	t.eq(await _go([_own("snes/Unseen (World).sfc")] as Array[Game]), ["Unseen (World).sfc", RommSend.WHY.unseen], "a scan that is over and did not find it")
	await _demo("blind=0&scan=1")
	d.long = RommSend.LONG


func folder_of_that_name() -> void:
	await _demo("slowscan=1")
	news.clear()
	var g_ := _own("psx/Moon.chd", 5555, "psx")
	d.add_all([g_] as Array[Game])
	await _until(func() -> bool: return d.find(g_) and d.find(g_).is_landed, "it is sent")
	await t.create_timer(0.5).timeout
	t.eq([news, l.find("psx", "Moon") != null], [[], true], "a folder with its name is another game")
	await _demo("slowscan=0&scan=1")
	await _until(func() -> bool: return not news.is_empty(), "RomM finds ours")
	t.eq(news, [["there", "Moon.chd", false]], "beside it")


func in_the_way() -> void:
	var g_ := _own("snes/Taken (World).sfc", 4000)
	await _go([g_] as Array[Game])
	_write("snes/Taken (World).sfc", 6000)
	t.eq(await _go([g_] as Array[Game]), ["Taken (World).sfc", RommSend.CLASH], "another file with its name is there")
	t.eq(l.find("snes", "Taken (World).sfc").files[0][2], 4000, "and stays")
	DirAccess.remove_absolute(g_.path)
	t.eq(await _go([g_] as Array[Game]), ["Taken (World).sfc", SendPack.WHY.gone], "a game that is gone by then")


func changed_here() -> void:
	var g_ := _own("snes/Moving (World).sfc", SendJob.PIECE + 10)
	var f := [g_.path.get_file(), g_.path, SendJob.PIECE + 10, FileAccess.get_modified_time(g_.path)]
	t.eq(RommSend._is_same(f), true, "a file as it was")
	_write("snes/Moving (World).sfc", 5000)
	t.eq([RommSend._is_same(f), RommSend.WHY.has("changed")], [false, true], "and one that changed meanwhile")


func while_playing() -> void:
	d.paused = true
	var g_ := _own("snes/Later (World).sfc")
	news.clear()
	await _demo("forget=1")
	d.add_all([g_] as Array[Game])
	await t.create_timer(0.3).timeout
	t.eq([news, await _asked("/upload/")], [[], 0], "nothing is sent while a game runs")
	d.paused = false
	await _until(func() -> bool: return not news.is_empty(), "it goes after that")
	t.eq(news[0], ["there", "Later (World).sfc", false], "and arrives")
	await _demo("forget=1")
	d.add_all([_own("snes/Just Then (World).sfc")] as Array[Game])
	# It looks at the files on a worker now.
	d.paused = true
	await _until(func() -> bool: return not d._busy, "a game starts right after")
	t.eq(await _asked("/upload/"), 0, "and nothing goes out any more")
	news.clear()
	d.paused = false
	await _until(func() -> bool: return not news.is_empty(), "it goes later")


func after_a_restart() -> void:
	await _demo("forget=1&stopat=1")
	d.tries.assign([])
	var g_ := _own("snes/Overnight (World).sfc", SendJob.PIECE * 2 + 9)
	t.eq(await _go([g_] as Array[Game]), ["waits", "offline"], "it waits for the server")
	t.eq([d.is_stuck(), SendJob.read_all(base).size()], [true, 1], "and is kept")
	d.free()
	d = _new_send()
	news.clear()
	t.eq(d.games().size(), 1, "also when Uchii was closed")
	l.look()
	await _until(func() -> bool: return not news.is_empty(), "it goes on by itself")
	t.eq(news[0], ["there", "Overnight (World).sfc", false], "and arrives")
	t.eq([_arrived("snes", "Overnight (World).sfc", "Overnight (World).sfc", "snes/Overnight (World).sfc"), await _asked("/upload/start")], [[true, true], 1], "whole, without beginning again")


func stopped() -> void:
	await _demo("silent=1")
	var g_ := _own("snes/Never Mind (World).sfc")
	news.clear()
	d.add_all([g_] as Array[Game])
	await t.create_timer(0.1).timeout
	d.stop_all(d.games().duplicate())
	t.eq([d.is_empty(), FileAccess.file_exists(SendJob.FILE)], [true, false], "the player stops it")
	await _demo("silent=0")
	await _until(func() -> bool: return not d._busy, "it ends")
	t.eq(news, [], "without a word about trouble")


func two_stopped() -> void:
	await _demo("forget=1")
	var open_: float = (await _sent()).open
	d.add_all([_own("snes/First Of Two (World).sfc", SendJob.PIECE * 12), _own("snes/Second Of Two (World).sfc")] as Array[Game])
	await _until(func() -> bool: return d.current().next > 0, "the first is on its way")
	d.stop_all(d.games().duplicate())
	await _until(func() -> bool: return not d._busy and d._api.is_idle(), "both are stopped")
	t.eq([await _asked("/cancel"), (await _sent()).open], [1, open_], "and the server forgets its pieces")


func switched_off() -> void:
	var asked_ := [0]
	d.needs_changed.connect(func() -> void: asked_[0] += 1)
	news.clear()
	var g_ := _own("snes/Off And On (World).sfc", SendJob.PIECE * 12)
	d.add_all([g_] as Array[Game])
	await _until(func() -> bool: return d.current().next > 0, "it is on its way")
	Prefs.write(RommSend.SEND, false)
	d.switched()
	await _until(func() -> bool: return not d._busy, "turned off")
	t.eq([d.find(g_).next < 12, d.find(g_).is_landed, news, d.is_stuck()], [true, false, [], false], "it stops in the middle, without a word")
	Prefs.write(RommSend.SEND, true)
	d.switched()
	await _until(func() -> bool: return not news.is_empty(), "turned on")
	t.eq([news[0], asked_[0]], [["there", "Off And On (World).sfc", false], 2], "it goes on")
	d._waits = "offline"
	d.resume()
	t.eq(asked_[0], 4, "what the player has to do is looked at again after Try again")


## The same server, but the player connected it as somebody else.
func another_user() -> void:
	await _demo("forget=1&stopat=1")
	d.tries.assign([])
	t.eq(await _go([_own("snes/Handed Over (World).sfc", SendJob.PIECE * 2)] as Array[Game]), ["waits", "offline"], "it stops halfway")
	d.tries.assign([0.05, 0.05])
	await _demo("other=1")
	news.clear()
	d.resume()
	await _until(func() -> bool: return not news.is_empty(), "with the key of another user")
	t.eq([news[0], await _asked("/upload/start"), Accounts.read("romm", "send")], [["there", "Handed Over (World).sfc", false], 2, "yes"], "it begins again")


## The picture must not stand still for a long queue.
func many_games() -> void:
	d.paused = true
	var many: Array[Game] = []
	for i in 2000:
		var g_ := Game.new()
		g_.store = "rom"
		g_.system = "snes"
		g_.path = home + "/snes/One Of Many %d (World).sfc" % i
		g_.id = g_.path.md5_text().left(16)
		many.append(g_)
	d.add_all(many)
	var was: RommList = l._list
	l._list = RommList.new()
	for i in 5000:
		l._list.games[i + 1] = {"id": i + 1, "title": "x", "system": "snes", "name": "Other %d.sfc" % i, "folder": false, "files": [[i + 1, "Other %d.sfc" % i, 5, ""]], "cover": ""}
	for j in d.games():
		j.is_landed = true
	var from := Time.get_ticks_msec()
	d._looked("ok")
	t.eq(Time.get_ticks_msec() - from < 1000, true, "2000 games are looked for among 5000 without a stop")
	await _until(func() -> bool: return not d._is_judging, "all of them")
	t.eq(d.games().size(), 2000, "and still wait")
	l._list = was
	d.stop_all(d.games().duplicate())
	d.paused = false


func nobody_may_scan() -> void:
	await _connect("noscan=1")
	t.eq(Accounts.read("romm", "send"), "yes", "an Editor may send, but not start a scan")
	d.server_changed()
	var g_ := _own("snes/Patient (World).sfc")
	t.eq(await _go([g_] as Array[Game]), ["landed", "Patient (World).sfc"], "the player is told that RomM has to look")
	t.eq(d.has(g_), true, "it waits for that")
	news.clear()
	await _demo("scan=1")
	await _until(func() -> bool: return not news.is_empty(), "somebody runs a scan")
	t.eq(news[0], ["there", "Patient (World).sfc", false], "then it is there")
	await _connect("noscan=0")
	d.server_changed()


func key_refused() -> void:
	await _demo("dead=1")
	var g_ := _own("snes/Locked (World).sfc")
	t.eq(await _go([g_] as Array[Game]), ["waits", "refused"], "a key that is no good any more")
	t.eq(d.has(g_), true, "keeps the game waiting")
	await _demo("dead=0")
	news.clear()
	d.resume()
	await _until(func() -> bool: return not news.is_empty(), "with a good one")
	t.eq(news[0], ["there", "Locked (World).sfc", false], "it goes")


# ---- its save


func with_its_save() -> void:
	g = Rules.game(home + "/snes/Saved (World).sfc")
	_write("snes/Saved (World).sfc", 4321)
	roms._by_system = {"snes": [g] as Array[Game]}
	roms.roms = [g] as Array[Game]
	l.use_local(roms.roms)
	await _until(l.is_settled, "it knows the new one")
	_play("a save from before")
	t.eq([s.why_not(g), s.why_not_there(g)], ["server", ""], "its save could go there if the game was there")
	d.arrived.connect(func(_j: SendJob, _was: bool) -> void: s.came_there(g), CONNECT_ONE_SHOT)
	told.clear()
	await _go([g] as Array[Game])
	await _until(func() -> bool: return told.any(func(n: Array) -> bool: return n[0] == "ended"), "its save follows")
	t.eq([told[0][0], s.why_not(g)], ["sent", ""], "right after the game")
	t.eq([_is_here("a save from before"), s.notes.of(SaveNotes.id_of(g)).waits], [true, false], "and the one here stays")


# ---- words


func menus() -> void:
	var open := []
	var m := SendMenus.new(d, l, s, func(title: String, rows: Callable, picked: Callable, _bright: bool, note: Variant) -> void: open.assign([title, rows, picked, note]), func() -> void: open.append("closed"), func() -> void: pass)
	var asked_again := [0]
	m.connect_again = func() -> void: asked_again[0] += 1
	var ids := func() -> Array: return open[1].call().map(func(r: Array) -> String: return r[0])
	t.eq(m.row(g), [], "a game that is there has no row")
	var g_ := _own("snes/Homemade Hopper (Mine).sfc", 1500000)
	t.eq(m.row(g_).slice(0, 3), ["send", "upload-simple", "Send to RomM"], "another one has")
	m.of(g_)
	t.eq([open[0], ids.call(), open[3].call()], ["Send Homemade Hopper (Mine) to RomM?", ["close"], "Looking at the files."], "first it looks")
	await _until(func() -> bool: return not m._is_looking, "at the files")
	t.eq([ids.call(), open[1].call()[1][3]], [["close", "send"], "1.5 MB"], "then it asks, with the size")
	t.eq(open[3].call(), "Its save goes along, if it has one. Your own file stays here.", "and says what happens")
	Prefs.write(RommSaves.KEEP, false)
	t.eq([ids.call(), open[3].call()], [["close", "send", "saves"], "Its save stays here, as Keep saves on RomM is off. Your own file stays here."], "without saves there")
	Prefs.write(RommSaves.KEEP, true)
	var psp := _own("psp/Walk (World).iso", 2000, "psp")
	m.of(psp)
	await _until(func() -> bool: return not m._is_looking, "at the files")
	t.eq(open[3].call().begins_with("Its save stays on this device: "), true, "a system whose saves stay here")
	var like := l.named_like(_own("snes/%s (Other).sfc" % RomNames.clean(l.find("snes", "Taken (World).sfc").name_there.get_basename())))
	t.eq(like, ["Taken (World).sfc"], "a game of the same name is known")
	Accounts.note("romm", "send", "")
	t.eq([ids.call(), open[3].call()], [["close", "connect"], SendMenus.AGAIN], "a key from before")
	open[2].call("connect")
	t.eq(asked_again[0], 1, "leads to connecting again")
	Accounts.note("romm", "send", "no")
	t.eq([m.rows().map(func(r: SettingRow) -> String: return r.id), m.rows()[-1].needs], [["", "send", "send_right"], 0], "an account that may not: no mark, as the player cannot do it alone")
	Accounts.note("romm", "send", "yes")
	m.own = func() -> Array[Game]: return [g, g_] as Array[Game]
	t.eq(m.rows().map(func(r: SettingRow) -> Array: return [r.id, r.value]).slice(1), [["send", m.rows()[1].value], ["to_send", "1 game"]], "all set: the way to the list, with how many the server does not have")
	var shelf := RomShelf.new(roms, l, RetroGames.new(), true)
	roms.roms = [g, g_] as Array[Game]
	roms._by_system = {"snes": roms.roms}
	shelf.reload()
	t.eq([shelf.title, shelf.sift(GameShelf.ALL, RomShelf.NOT_THERE, "", GameShelf.BY_NAME)], ["Games to send", [g_] as Array[Game]], "that list has only those")
	t.eq(shelf.groups().map(func(o: GameShelf.Group) -> Array: return [o.id, o.count]), [["all", 1], ["snes", 1]], "and counts only those")
	roms.roms = [g] as Array[Game]
	roms._by_system = {"snes": roms.roms}
	shelf.reload()
	t.eq([shelf.groups().map(func(o: GameShelf.Group) -> Array: return [o.id, o.count]), shelf.about("all")], [[["all", 0]], "Your own files stay on this device as well."], "a system with none left is not in it")
	var bulk := BulkActions.new(CoverRun.new(Activity.new(), RomCovers.new(), SteamGrid.new(), ArtDownload.new()), null, null, Callable(), Callable(), Callable(), Callable())
	bulk.send = m
	t.eq([bulk.rows_to_send([g, g_] as Array[Game]).map(func(r: Array) -> Array: return r.slice(0, 4)), bulk.rows_to_send([g] as Array[Game])[0][0]], [[["send", "upload-simple", "Send to RomM", "1 game"]], "close"], "and sends all of them at once")
	var broken := _own("psx/Broken.cue", 10, "psx")
	t.put(broken.path, "FILE \"None.bin\" BINARY\n")
	m.ask([g_, broken] as Array[Game])
	await _until(func() -> bool: return not m._is_looking, "at both")
	t.eq([open[0], open[1].call()[1][2], open[3].call().begins_with("1 game cannot be sent. ")], ["Send 2 games to RomM?", "Send it", true], "one of two can go")
	activity = Activity.new()
	t.root.add_child(activity)
	feed = SendFeed.new(activity, Trouble.new(activity), d, roms)
	news.clear()
	open[2].call("send")
	await _until(func() -> bool: return not news.is_empty() and d.is_empty(), "it is sent")
	t.eq([activity.running.size(), activity.earlier.map(func(p: Activity.Past) -> String: return p.title)], [0, ["Homemade Hopper (Mine) is on your server"]], "Activity says so once")
	t.eq(MessageKinds.of(SendFeed.ID), "messages/downloads", "with the messages about downloads")


## Their card was pulled out, so none of them can be read.
func all_fail() -> void:
	var says := Activity.new()
	var tells := SendFeed.new(says, Trouble.new(says), d, roms)
	var was := roms.roms
	for many: int in [1, 5, 800]:
		var some: Array[Game] = []
		for i in many:
			some.append(_own("gamegear/Fail %d.gg" % i, 50, "gamegear"))
			DirAccess.remove_absolute(some[-1].path)
		roms.roms = some
		news.clear()
		d.add_all(some)
		await _until(func() -> bool: return news.size() >= many, "%d fail" % many)
		t.eq([news.size(), d.games().size(), says.earlier.size()], [many, 0, 1], "%d are told" % many)
		t.eq(says.earlier[0].title, "Fail 0 was not sent" if many == 1 else "%d games were not sent" % many, "and all are counted")
		if many > 1:
			t.eq(says.earlier[0].detail.ends_with(" Not sent: Fail 0, Fail 1 and %d more." % (many - 2)), true, "the first ones by name")
		d.paused = true
		says.again(says.earlier[0])
		t.eq(d.games().map(func(j: SendJob) -> String: return j.key), some.map(func(g_: Game) -> String: return g_.key()), "and all can be tried again")
		d.stop_all(d.games().duplicate())
		d.paused = false
		says.see()
		says.earlier.clear()
	# One of them was deleted here.
	var two: Array[Game] = [_own("gamegear/Fail 0.gg", 50, "gamegear"), _own("gamegear/Fail 1.gg", 50, "gamegear")]
	d.paused = true
	d.add_all(two)
	roms.roms = [two[1]] as Array[Game]
	for j: SendJob in d.games().duplicate():
		d._fail(j, "Why.")
	t.eq([says.earlier[0].title, says.earlier[0].detail], ["2 games were not sent", "Why. Not sent: Fail 0, Fail 1."], "one that is gone is counted and named too")
	says.again(says.earlier[0])
	t.eq(d.games().map(func(j: SendJob) -> String: return j.title), ["Fail 1"], "only the one that is here can go again")
	d.stop_all(d.games().duplicate())
	d.paused = false
	roms.roms = was
	_no_longer(tells, [d.changed, d.arrived, d.landed, d.failed, d.stopped, d.waits_for_server])
	says.free()


## RomM shows many at once: the line for Activity is made once, not for each.
func shown_at_once() -> void:
	var q := RommSend.new(l)
	t.root.add_child(q)
	q.paused = true
	var says := Activity.new()
	var tells := SendFeed.new(says, Trouble.new(says), q, roms)
	var was: RommList = l._list
	l._list = RommList.new()
	for i in 40:
		var g_ := Game.new()
		g_.store = "rom"
		g_.system = "snes"
		g_.path = home + "/snes/Shown %d.sfc" % i
		g_.id = g_.path.md5_text().left(16)
		var j := SendJob.of(g_)
		# Every fourth is another file there.
		j.files = [["Shown %d.sfc" % i, g_.path, 5, 0]]
		j.sent = {"Shown %d.sfc" % i: true}
		j.is_landed = true
		q._queue.append(j)
		q._jobs[j.key] = j
		l._list.games[i + 1] = {"id": i + 1, "title": "x", "system": "snes", "name": "Shown %d.sfc" % i, "folder": false, "files": [[i + 1, "Shown %d.sfc" % i, 6 if i % 4 == 0 else 5, ""]], "cover": ""}
	var n := [0]
	says.changed.connect(func() -> void: n[0] += 1)
	q._looked("ok")
	await _until(func() -> bool: return not q._is_judging, "all of them")
	t.eq([says.earlier.map(func(p: Activity.Past) -> String: return p.title), n[0] < 5, q.is_empty()], [["10 games were not sent", "30 games are on your server"], true, true], "all are counted in one go")
	l._list = was
	q.free()
	says.free()
	tells = null
	_forget_jobs()


## RomM did not find them in all that time. They are told together, also when
## another system waits for a scan that Uchii may not start.
func never_shown() -> void:
	var q := RommSend.new(l)
	q._waits = ""
	t.root.add_child(q)
	var says := Activity.new()
	var tells := SendFeed.new(says, Trouble.new(says), q, roms)
	for name_: String in ["snes/Lost 1.sfc", "snes/Lost 2.sfc", "snes/Lost 3.sfc", "gba/Waits.gba"]:
		var j := SendJob.of(_own(name_, 50, name_.get_base_dir()))
		j.is_landed = true
		j.waited = q.long + 1
		q._queue.append(j)
		q._jobs[j.key] = j
	q._scanned = {"snes": true, "gba": false}
	t.eq([await q._give_up(), q.games().map(func(j: SendJob) -> String: return j.title), q.is_judging()], [false, ["Waits"], false], "only those RomM looked for are given up")
	t.eq(says.earlier.map(func(p: Activity.Past) -> String: return p.title), ["3 games were not sent"], "and counted together")
	_no_longer(tells, [q.changed, q.failed])
	q.free()
	says.free()
	_forget_jobs()


## Another program holds the keys while Uchii starts.
func keys_held() -> void:
	if OS.get_name() != "Linux":
		return
	var address := Accounts.read("romm", "address")
	SendJob.keep_all(address, [SendJob.of(_own("snes/Kept.sfc"))] as Array[SendJob])
	Accounts._file = null
	FileAccess.set_unix_permissions(Accounts.FILE, 0)
	var q := RommSend.new(l)
	q._ready()
	t.eq([q.is_empty(), SendJob.read_all(address).size()], [true, 1], "what is to be sent stays")
	FileAccess.set_unix_permissions(Accounts.FILE, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	Accounts._file = null
	q.server_changed()
	t.eq([q.games().size(), SendJob.read_all(address).size()], [1, 1], "also when the same server is connected again")
	q.free()
	_forget_jobs()


## Which one of many it is at. RomM shows none of them before all were sent.
func counted() -> void:
	var q := RommSend.new(l)
	var says := Activity.new()
	var tells := SendFeed.new(says, Trouble.new(says), q, roms)
	for i in 4:
		var j := SendJob.of(_own("snes/Count %d.sfc" % i))
		q._queue.append(j)
		q._jobs[j.key] = j
	q._waits = ""
	q._busy = true
	var far := func() -> String:
		q.changed.emit()
		return says.running[0].far
	var goes := func(j: SendJob) -> void:
		j.is_landed = true
		for f: Array in j.files:
			j.sent[f[0]] = true
	t.eq([far.call(), says.running[0].title, says.running[0].many.next], ["0 of 4", "Sending 4 games", "Count 1, then 2 more"], "the first of four")
	goes.call(q._queue[0])
	t.eq([far.call(), says.running[0].many.title], ["1 of 4", "Count 1"], "the next one, though RomM does not show the first yet")
	q._queue[1].files.append(["Count 1.bin", "", 10, 0])
	goes.call(q._queue[1])
	q._queue[1].sent.erase("Count 1.bin")
	t.eq(far.call(), "1 of 4", "a game of discs counts once all of its files are there")
	q._queue[1].sent["Count 1.bin"] = true
	t.eq(far.call(), "2 of 4", "and then it does")
	var all := q._queue.reduce(func(sum: int, j: SendJob) -> int: return sum + j.size(), 0) as int
	t.eq(says.running[0].about, "2 of 4 sent, %s of %s" % [RommWords.size(q._queue[0].size() + q._queue[1].size()), RommWords.size(all)], "with the bytes of all of them")
	q.stop_all([q._queue[3]] as Array[SendJob])
	t.eq(far.call(), "2 of 3", "one that was stopped is not one that was sent")
	var first := q._queue[0]
	q._drop(first)
	q.arrived.emit(first, false)
	t.eq(far.call(), "2 of 3", "and RomM showing one changes nothing")
	goes.call(q._queue[1])
	q.changed.emit()
	t.eq([says.running[0].title, says.running[0].about, says.running[0].many.pill, says.running[0].value], ["Waiting for RomM to find them", "3 of 3 sent", "Waiting for RomM", -1.0], "then RomM looks for them")
	var set_ := _own("snes/Disc Set.sfc")
	q._waits = "offline"
	q.add_all([set_] as Array[Game], {set_.key(): [["Disc Set.sfc", set_.path, 10, 0], ["Disc Set.bin", "", 5000, 0]]})
	t.eq(q._queue[-1].size(), 5010, "a game of several files counts with all of them before its turn")
	q._busy = true
	q._queue.clear()
	q._jobs.clear()
	tells = null
	q.free()
	says.free()
	_forget_jobs()


## The server is taken off while a game waits to be sent, and connected again.
func taken_off_too() -> void:
	await _demo("forget=1&stopat=1")
	d.tries.assign([])
	t.eq(await _go([_own("snes/Put Away (World).sfc", SendJob.PIECE * 2 + 9)] as Array[Game]), ["waits", "offline"], "it waits for the server")
	var was := {}
	for key_: String in ["address", "token", "token_id", "saves", "send", "device_id"]:
		was[key_] = Accounts.read("romm", key_)
	Accounts.forget("romm")
	d.server_changed()
	await t.create_timer(0.2).timeout
	t.eq([d.games().size(), SendJob.read_all(base).size()], [1, 1], "without a server it is kept")
	# Once more with Uchii closed in between.
	for again: bool in [false, true]:
		if again:
			d.free()
			d = _new_send()
			t.eq(d.games().size(), 0, "nobody hears of it without a server")
		await t.process_frame
	news.clear()
	d.tries.assign([0.05, 0.05])
	Accounts.write("romm", was)
	d.server_changed()
	await _until(func() -> bool: return not news.is_empty(), "the same server again")
	t.eq(news[0], ["there", "Put Away (World).sfc", false], "it goes on where it was")
	t.eq(await _asked("/upload/start"), 1, "without beginning again")
