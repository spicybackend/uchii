extends "res://tests/romm_tests.gd"
## Checks for fetching games from the player's server, with everything that can
## go wrong on the way.

var home := ""
var l: RommLibrary
var d: RommDownload
## What the downloads told: `[what, title or reason]`.
var told := []
var free := 1 << 40


func run() -> void:
	discs()
	packed()
	if not _start("60"):
		t.eq(false, true, "the stand-in starts")
		return
	home = OS.get_user_data_dir() + "/test-downloads"
	t.wipe(home)
	DirAccess.make_dir_recursive_absolute(home)
	OS.set_environment("UCHII_ROM_BASES", home)
	RommRecord._data = {}
	api = RommApi.new()
	t.root.add_child(api)
	DirAccess.remove_absolute(LIST)
	l = await _library()
	await _over(l)
	places()
	d = _new_download()
	await one_file()
	await whole_folder()
	await in_a_row()
	await broken_off()
	await not_right()
	await no_answer()
	await in_the_way()
	await no_room()
	await while_playing()
	await little_room()
	await stopped()
	await closed()
	await watched_again()
	await pulled_out()
	await card_out()
	await never_chosen()
	await many_fail()
	await keys_held()
	await not_found()
	await each_file_again()
	await renamed()
	await half_placed()
	await gone()
	await odd_names()
	records()
	d.free()
	l.forget()
	l.free()
	Accounts.forget("romm")
	api.free()
	OS.set_environment("UCHII_ROM_BASES", "")
	t.wipe(home)
	OS.kill(server.pid)


func _new_download() -> RommDownload:
	var out := RommDownload.new(l)
	out.free_in = func(_dir: String) -> int: return free
	out.tries.assign([0.05, 0.05])
	out.arrived.connect(func(g: RommGame) -> void: told.append(["here", g.title]))
	out.failed.connect(func(g: RommGame, why: String) -> void: told.append([g.title, why]))
	out.waits_for_server.connect(func(how: String) -> void: told.append(["waits", how]))
	t.root.add_child(out)
	return out


## Fetches `g` and gives back what came of it.
func _fetch(g: RommGame) -> Array:
	told.clear()
	d.add(g)
	await _until(func() -> bool: return not told.is_empty(), "%s ends" % g.title)
	return told[0] if not told.is_empty() else []


## A new game on the server, of so many KB.
func _new(name_: String, kilo := 300) -> RommGame:
	await _demo("kilo=%d&add=%s" % [kilo, name_.uri_encode()])
	l.look()
	await _over(l)
	return l.find("snes", name_ if name_.ends_with(".zip") else name_ + " (World).sfc")


func _asked_files() -> Array:
	return (await _demo()).asked.filter(func(a: Dictionary) -> bool: return a.path.contains("/files/content/"))


## Everything below the test's home, hidden things too.
func _all_there() -> Array:
	var out := []
	if WindowsEmulators.is_here():
		_add_files(home, out)
		return out
	OS.execute("find", [home, "-mindepth", "1", "-not", "-type", "d", "-printf", "%P\\n"], out)
	return Array("".join(out).split("\n", false))


func _add_files(dir: String, out: Array) -> void:
	var at := DirAccess.open(dir)
	at.include_hidden = true
	for f in at.get_files():
		out.append((dir + "/" + f).trim_prefix(home + "/"))
	for f in at.get_directories():
		if not at.is_link(f):
			_add_files(dir + "/" + f, out)


func _hidden() -> Array:
	return _all_there().filter(func(p: String) -> bool: return p.contains("/."))


func _is_right(g: RommGame, dir := "") -> bool:
	dir = home + "/ROMs/" + g.system if dir == "" else dir
	return g.files.all(func(f: Array) -> bool: return FileAccess.get_md5(dir + "/" + (g.name_there + "/" if g.in_folder else "") + f[1]) == f[3])


# ---- without a server


func discs() -> void:
	var g := RommGame.new()
	g.system = "psx"
	g.in_folder = true
	g.name_there = "Two"
	var with := func(names: Array) -> Array:
		g.files = names.map(func(n: String) -> Array: return [1, n, 5, ""])
		return RommDiscs.list_for(g)
	t.eq(with.call(["Two (Disc 2).chd", "Two (Disc 1).chd"]), ["Two.m3u", "Two (Disc 1).chd\nTwo (Disc 2).chd\n"], "a list of its discs")
	t.eq(with.call(["Two (Disc 10).cue", "Two (Disc 2).cue", "Two (Disc 2).bin", "Two (Disc 10).bin"]), ["Two.m3u", "Two (Disc 2).cue\nTwo (Disc 10).cue\n"], "of the sheets, in order")
	for none: Array in [["Two.chd"], ["Two (Disc 1).chd"], ["Two (Disc 1).chd", "Two (Disc 2).chd", "Two.m3u"], ["Two (Track 1).bin", "Two (Track 2).bin"], ["a/Two (Disc 1).chd", "a/Two (Disc 2).chd"]]:
		t.eq(with.call(none), [], "none for " + ", ".join(none))
	g.system = "ps2"
	t.eq(with.call(["Two (Disc 2).chd", "Two (Disc 1).chd"]), [], "nor where the emulator cannot read one")


func packed() -> void:
	t.eq([RommFile.is_packed("A.zip", []), RommFile.is_packed("A.ZIP", []), RommFile.is_packed("A.sfc", "PK\u0003\u0004abc".to_utf8_buffer()), RommFile.is_packed("A.sfc", "PKabcdef".to_utf8_buffer()), RommFile.is_packed("A.iso", PackedByteArray())], [true, true, true, false, false], "whose MD5 is that of what is inside")


func places() -> void:
	t.eq([RommPlaces.folder(), RommPlaces.choices()], [home + "/ROMs", [home + "/ROMs"]], "without a folder for ROMs it will be one at home")
	t.eq(DirAccess.dir_exists_absolute(home + "/ROMs"), false, "which is made when it is needed")
	for f: String in ["card/roms/Super Nintendo", "card/roms/sfc", "card/roms/gba", "elsewhere/snes files"]:
		DirAccess.make_dir_recursive_absolute(home + "/" + f)
	var card := home + "/card/roms"
	t.eq(RommPlaces.system_folder(card, "snes"), card + "/Super Nintendo", "the folder a system has already, whatever it is called")
	DirAccess.make_dir_absolute(card + "/snes")
	t.eq(RommPlaces.system_folder(card, "snes"), card + "/snes", "best the usual one")
	t.eq([RommPlaces.system_folder(card, "gc"), DirAccess.dir_exists_absolute(card + "/gc")], [card + "/gc", true], "else a new one")
	t.eq(RommPlaces.system_folder(card + "/gba", "gba"), card + "/gba", "a folder of one system holds its games itself")
	t.link(card + "/n64", home + "/elsewhere/snes files")
	t.eq(RommPlaces.system_folder(card, "n64"), home + "/elsewhere/snes files", "a link is followed at once")
	t.eq(RommPlaces.system_folder(home + "/not here", "snes"), "", "a folder of the player is not made again")
	t.eq([RommPlaces.free_in(home + "/not/here") > 0, RommPlaces.free_in("Q:/ROMs/psx")], [true, 0], "the room where a folder will be, and none on a drive that is out")
	RomPlaces.add("roms", card)
	t.eq(RommPlaces.folder(), card, "the first folder there is")
	RomPlaces.add("roms", home + "/elsewhere")
	Prefs.write(RommPlaces.PREF, home + "/elsewhere")
	t.eq([RommPlaces.folder(), RommPlaces.choices()], [home + "/elsewhere", [card, home + "/elsewhere"]], "or the one the player chose")
	RomPlaces.remove("roms", home + "/elsewhere")
	t.eq(RommPlaces.folder(), card, "as long as it is on the list")
	RomPlaces.remove("roms", card)
	Prefs.write(RommPlaces.PREF, "")
	t.wipe(home + "/card")
	t.wipe(home + "/elsewhere")


# ---- when all goes well


func one_file() -> void:
	await _demo("forget=1")
	var g: RommGame = l.of("gba")[0]
	t.eq([d.problem_with(g), d.progress_of(g), d.has(g)], ["", CloudMark.NOT_COMING, false], "nothing is on its way")
	t.eq(await _fetch(g), ["here", g.title], "a game comes")
	t.eq([_is_right(g), _all_there()], [true, ["ROMs/gba/" + g.name_there]], "it is right, in a folder of its system, and nothing else is left")
	var asked := await _asked_files()
	t.eq([asked.size(), asked[0].token, asked[0].range], [1, true, null], "asked for once, with the key")
	t.eq([d.is_empty(), RommRecord.queue(), d.progress_of(g)], [true, [], CloudMark.NOT_COMING], "the queue is empty again")
	var s := RomScan.scan(RomPlaces.games(), {}, home + "/../seen.json")
	t.eq([s.games.size(), g.is_same_as(s.games[0])], [1, true], "Uchii finds it like any other")
	l.use_local(s.games)
	await l.settled
	t.eq([l.is_here(g), l.of("gba").any(func(o: Game) -> bool: return o.id == g.id)], [true, false], "and it is no longer only on the server")
	t.eq(RommRecord.of(s.games[0]).files, [[g.name_there, g.size, FileAccess.get_modified_time(s.games[0].path), g.files[0][3]]], "Uchii remembers that it fetched it")
	l.use_local([] as Array[Game])
	await l.settled


func whole_folder() -> void:
	var g: RommGame = l.of("psx").filter(func(o: Game) -> bool: return o.in_folder)[0]
	# A save an emulator left there.
	var top := home + "/ROMs/psx/" + g.name_there
	await _demo("pace=3000000&forget=1")
	told.clear()
	d.add(g)
	var early := [false]
	await _until(func() -> bool:
		early[0] = early[0] or (told.is_empty() and DirAccess.dir_exists_absolute(top))
		return not told.is_empty(), "both discs come")
	t.eq([told, early[0], _is_right(g)], [[["here", g.title]], false, true], "a game of several files shows only when all are there")
	t.eq((await _asked_files()).map(func(a: Dictionary) -> String: return a.path.get_file()), g.files.map(func(f: Array) -> String: return f[1].get_file()), "one after the other, and no manual or hidden file")
	var games := RomScan.scan(RomPlaces.games(), {}, home + "/../seen.json").games.filter(func(o: Game) -> bool: return o.system == "psx")
	t.eq([games.size(), games[0].path.get_extension(), g.is_same_as(games[0])], [1, "m3u", true], "with its list of discs it is one game")
	l.use_local([games[0]] as Array[Game])
	await l.settled
	t.eq([l.is_here(g), RommRecord.of(games[0]).files.size()], [true, 3], "which is known to be here, and the list to be ours")
	l.use_local([] as Array[Game])
	await l.settled
	# What is left of it stays, and the rest comes back around it.
	for f: Array in g.files:
		DirAccess.remove_absolute(top + "/" + f[1])
	DirAccess.remove_absolute(games[0].path)
	t.put(top + "/mine.sav", "progress")
	await _demo("pace=0")
	t.eq([await _fetch(g), _is_right(g), FileAccess.get_file_as_string(top + "/mine.sav"), DirAccess.get_files_at(top).size(), _hidden()], [["here", g.title], true, "progress", 4, []], "into a folder with a save in it")
	t.eq((await _fetch(g)), [g.title, RommDownload.THERE], "but not over its own files")
	t.wipe(home + "/ROMs/psx")


func in_a_row() -> void:
	var some := l.of("snes").slice(0, 3)
	await _demo("forget=1&pace=30000")
	told.clear()
	for g: RommGame in some:
		d.add(g)
	d.add(some[0])
	t.eq([d.current().name_there, d.waiting(), d.has(some[2]), d.progress_of(some[2])], [some[0].name_there, 2, true, 0.0], "one comes, the others wait")
	await _until(func() -> bool: return told.size() == 3, "three games")
	t.eq(told, some.map(func(g: Game) -> Array: return ["here", g.title]), "in the order they were asked for")
	t.eq((await _asked_files()).size(), 3, "each once")
	await _demo("pace=0")


# ---- when it breaks off


func _ranges() -> Array:
	return (await _asked_files()).map(func(a: Dictionary) -> Variant: return a.range)


func broken_off() -> void:
	var g := await _new("Cut")
	await _demo("forget=1&cut=100000")
	t.eq([await _fetch(g), _is_right(g), await _ranges()], [["here", "Cut"], true, [null, "bytes=100000-"]], "a cut one goes on where it was")
	g = await _new("Hang")
	l.api.patience = 0.5
	await _demo("forget=1&hang=50000")
	slowest = 0
	t.eq([await _fetch(g), _is_right(g), await _ranges()], [["here", "Hang"], true, [null, "bytes=50000-"]], "so does one from a server that fell silent")
	t.eq(slowest < 250, true, "without stopping the picture")
	l.api.patience = 12.0
	g = await _new("No parts")
	await _demo("forget=1&norange=1&cut=100000")
	t.eq([await _fetch(g), _is_right(g), (await _ranges()).size()], [["here", "No parts"], true, 2], "a server that cannot send parts sends it again")
	await _demo("norange=0")
	g = await _new("Renewed")
	await _demo("pace=200000&cut=200000")
	told.clear()
	d.add(g)
	await _until(func() -> bool: return d.got() > 60000, "a part is here")
	d.paused = true
	await _until(func() -> bool: return d._file == null, "it stops")
	await _demo("pace=0&cut=0&forget=1&renew=%d" % g.files[0][0])
	d.paused = false
	await _until(func() -> bool: return not told.is_empty(), "it goes on")
	g = l.find("snes", g.name_there)
	t.eq([told, _is_right(g), g.size], [[["here", "Renewed"]], true, 300 * 1024 + 1], "a file that is another one by now starts again")
	g = await _new("Packed.zip")
	t.eq([await _fetch(g), FileAccess.get_size(home + "/ROMs/snes/Packed.zip"), g.files[0][3] != RommRecord._find(RommRecord._data.games, _as_local(g)).files[0][3]], [["here", "Packed"], 300 * 1024, true], "the MD5 of a zip is not that of the file")


func _as_local(g: RommGame) -> Game:
	var out := Game.new()
	out.store = "rom"
	out.system = g.system
	out.path = home + "/ROMs/" + g.system + "/" + g.name_there
	return out


func not_right() -> void:
	var g := await _new("Damaged")
	await _demo("forget=1&swap=%d" % g.files[0][0])
	t.eq([await _fetch(g), (await _ranges()).size(), FileAccess.file_exists(home + "/ROMs/snes/" + g.name_there), _hidden()], [["Damaged", RommDownload.OTHER], 2, false, []], "a file that is not what the server knows is tried twice, then nothing is left of it")
	g = await _new("Longer")
	await _demo("forget=1&grow=%d" % g.files[0][0])
	t.eq([await _fetch(g), (await _ranges()).size(), _hidden()], [["Longer", RommDownload.OTHER], 2, []], "nor is one of another size taken")
	g = await _new("Shorter")
	# Our list is older than the server's.
	l._list.games[g.number].files[0][2] += 5
	t.eq([await _fetch(g), _is_right(l.find("snes", g.name_there))], [["here", "Shorter"], true], "if the list was old, a new one helps")


func no_answer() -> void:
	var g := await _new("Waits")
	for one: Array in [["dead=1", "refused", "dead=0"], ["busy=1", "busy", "busy=0"], ["html=1", "gate", "html=0"], ["redirect=" + base.replace("127.0.0.1", "localhost"), "moved", "redirect="]]:
		await _demo("forget=1&" + one[0])
		t.eq(await _fetch(g), ["waits", one[1]], "the server is: " + one[1])
		t.eq([d.is_stuck(), d.has(g), RommRecord.queue().size(), (await _asked_files()).size()], [true, true, 1, 3 if one[1] == "busy" else 1], "it waits, and nobody was asked anywhere else")
		await _demo(one[2])
		d.stop(g)
	await _demo("cut=70000&forget=1")
	OS.set_environment("UCHII_ROMM", "http://127.0.0.1:1")
	t.eq(await _fetch(g), ["waits", "offline"], "nobody there")
	t.eq(d.is_stuck(), true, "it does not ask for ever")
	OS.set_environment("UCHII_ROMM", "")
	told.clear()
	l.look()
	await _until(func() -> bool: return not told.is_empty(), "the server is back")
	t.eq([told, _is_right(g)], [[["here", "Waits"]], true], "once the server answers it goes on by itself")


# ---- what is there already


func in_the_way() -> void:
	var g := await _new("Mine")
	var at := home + "/ROMs/snes/" + g.name_there
	t.put(at, "my own")
	await _demo("forget=1")
	t.eq([await _fetch(g), FileAccess.get_file_as_string(at), await _asked_files()], [["Mine", RommDownload.THERE], "my own", []], "a file that is there stays, and nothing is fetched")
	DirAccess.remove_absolute(at)
	if not WindowsEmulators.is_here():
		DirAccess.open(home).create_link("/nowhere/at all", at)
		t.eq([(await _fetch(g))[1], DirAccess.open(home).is_link(at)], [RommDownload.THERE, true], "nor is a link that leads nowhere touched")
	DirAccess.remove_absolute(at)
	# One turns up while the game is on its way.
	await _demo("pace=300000")
	told.clear()
	d.add(g)
	await _until(func() -> bool: return d.got() > 0, "it comes")
	t.put(at, "just now")
	await _until(func() -> bool: return not told.is_empty(), "it ends")
	t.eq([told[0][1], FileAccess.get_file_as_string(at)], [RommDownload.THERE, "just now"], "also when it came meanwhile")
	await _demo("pace=0")
	DirAccess.remove_absolute(at)
	# A folder of parts that leads to somewhere else.
	DirAccess.make_dir_recursive_absolute(home + "/other")
	t.wipe(home + "/ROMs/snes/.uchii")
	t.link(home + "/ROMs/snes/.uchii", home + "/other")
	t.eq([(await _fetch(g))[1], DirAccess.get_files_at(home + "/other")], [RommDownload.FOLDER, PackedStringArray()], "a link does not lead the parts elsewhere")
	DirAccess.remove_absolute(home + "/ROMs/snes/.uchii")
	t.wipe(home + "/other")
	# The folder of a system can be on another drive, though.
	DirAccess.make_dir_recursive_absolute(home + "/drive/gc")
	t.link(home + "/ROMs/gc", home + "/drive/gc")
	var far: RommGame = l.of("gc")[0]
	t.eq([await _fetch(far), _is_right(far, home + "/drive/gc"), RommRecord.of(_as_local(far)).dir], [["here", far.title], true, home + "/drive/gc"], "a system's folder may be a link of the player")
	if WindowsEmulators.is_here():
		return
	FileAccess.set_unix_permissions(home + "/drive/gc", 0b101101101)
	t.eq((await _fetch(l.of("gc")[1]))[1], RommDownload.FOLDER, "a folder that takes no files is said")
	FileAccess.set_unix_permissions(home + "/drive/gc", 0b111101101)


func no_room() -> void:
	var g := await _new("Large")
	await _demo("forget=1")
	free = 400 * 1024
	t.eq(d.problem_with(g), "There is not enough room: it needs 614 KB, and 410 KB are free.", "said before it starts")
	t.eq([(await _fetch(g))[1], await _asked_files(), _hidden()], [d.problem_with(g), [], []], "and nothing is fetched")
	free = 1 << 40
	await _demo("pace=200000")
	told.clear()
	d.add(g)
	await _until(func() -> bool: return d.got() > 0, "it comes")
	free = 1000
	await _until(func() -> bool: return not told.is_empty(), "the drive fills up")
	t.eq([told[0], _hidden()], [["Large", RommDownload.FULL], []], "it ends, and gives back what it took")
	free = 1 << 40
	await _demo("pace=0")
	# A drive that takes no more, in the middle and right at the end.
	for most: int in [100000, g.size - 1]:
		var how := [""]
		var f := Full.new()
		f.most = most
		f.address = base
		f.path = "/api/roms/%d/files/content/x" % g.files[0][0]
		f.headers = RommApi.headers(Accounts.read("romm", "token"))
		f.into = home + "/part"
		f.note = home + "/note.json"
		f.size = g.size
		f.start(func(_r: RommRequest) -> void: how[0] = f.how)
		await _until(func() -> bool: return how[0] != "", "it cannot be written")
		f.finish()
		t.eq(how[0], "full", "a full drive is noticed after %d bytes" % most)
		DirAccess.remove_absolute(f.into)
		DirAccess.remove_absolute(f.note)


class Full:
	extends RommFile

	func _store(f: FileAccess, piece: PackedByteArray) -> bool:
		if got + piece.size() > most and most < 200000:
			return false
		# Some drives only tell when the file is closed.
		return f.store_buffer(piece.slice(0, maxi(0, most - got)))


# ---- when it has to wait or stop


func _begun(name_: String) -> RommGame:
	var g := await _new(name_)
	await _demo("forget=1&pace=200000")
	told.clear()
	d.add(g)
	await _until(func() -> bool: return d.got() > 30000, "it began")
	return g


func while_playing() -> void:
	var g := await _begun("Paused")
	d.paused = true
	await t.create_timer(0.3).timeout
	var was := d.got()
	t.eq([told, d._file, d.has(g), was > 30000], [[], null, true, true], "during a game it waits")
	await t.create_timer(0.3).timeout
	t.eq(d.got(), was, "and nothing comes")
	await _demo("pace=0")
	d.paused = false
	await _until(func() -> bool: return not told.is_empty(), "it goes on")
	t.eq([told, _is_right(g), await _ranges()], [[["here", "Paused"]], true, [null, "bytes=%d-" % was]], "and goes on after it")


func _stop_for_now() -> void:
	d.paused = true
	await _until(func() -> bool: return d._file == null, "it stops")


## Bytes of the one part there is.
func _part() -> int:
	var parts := _all_there().filter(func(p: String) -> bool: return p.contains("/.uchii/") and not p.ends_with(".json"))
	return FileAccess.get_size(home + "/" + parts[0]) if parts.size() == 1 else -1


## Most of it is here, and the drive has room for the rest but not for all.
func little_room() -> void:
	var g := await _begun("Tight")
	await _until(func() -> bool: return d.got() > 200000, "most of it is here")
	await _stop_for_now()
	var was := _part()
	await _demo("pace=0")
	free = (g.size - was) * 2 + 1000
	# The same when the player stopped it, and wants it again from its menu.
	d.stop(g)
	t.eq([d.problem_with(g), d.problem_with_all([g] as Array[Game])], ["", ""], "its menu only asks for room for the rest")
	d.add(g)
	t.eq(d.problem_with_all([] as Array[Game]), "", "nor does what waits already count in full")
	d.paused = false
	# As it is while the part is read again.
	d._file.finish(true)
	d._file.got = 0
	d._on_beat()
	await _until(func() -> bool: return not told.is_empty(), "it goes on")
	t.eq([told, _is_right(g), (await _ranges())[-1]], [[["here", "Tight"]], true, "bytes=%d-" % was], "only what is missing needs room")
	free = 1 << 40


func stopped() -> void:
	var g := await _begun("Stopped")
	var next := l.of("snes")[5]
	d.add(next)
	var from := Time.get_ticks_msec()
	d.stop(g)
	t.eq([Time.get_ticks_msec() - from < 50, d.has(g), d.current().name_there], [true, false, next.name_there], "stopped at once, and the next one is up")
	# Changed their mind before it was even over.
	d.stop(next)
	d.add(g)
	await _demo("pace=0")
	await _until(func() -> bool: return not told.is_empty(), "it comes after all")
	t.eq([told, _is_right(g), (await _ranges())[-1] != null, d.is_empty()], [[["here", "Stopped"]], true, true, true], "wanted again it goes on where it was")
	g = await _begun("Dropped")
	d.stop(g)
	await _until(func() -> bool: return d._file == null, "it stops")
	t.eq(_hidden().size() > 0, true, "what came of it is there until Uchii ends")
	d.free()
	d = _new_download()
	t.eq([_hidden(), d.is_empty()], [[], true], "and gone at the next start")
	await _demo("pace=0")
	d.resume()


## Uchii is closed, or killed, in the middle.
func closed() -> void:
	var g := await _begun("Closed")
	var from := Time.get_ticks_msec()
	d.free()
	l.free()
	t.eq(Time.get_ticks_msec() - from < 300, true, "closing does not wait for the server")
	var part := FileAccess.get_size(home + "/ROMs/snes/" + _hidden().filter(func(p: String) -> bool: return p.ends_with(".sfc"))[0].trim_prefix("ROMs/snes/"))
	RommRecord._data = {}
	await _demo("pace=0&forget=1")
	told.clear()
	l = _start_library()
	d = _new_download()
	t.eq([d.has(g), d.current().title, d._file], [true, "Closed", null], "it is still wanted, but first the server has to answer")
	await _until(func() -> bool: return not told.is_empty(), "it goes on")
	t.eq([told, _is_right(g), await _ranges(), _hidden()], [[["here", "Closed"]], true, ["bytes=%d-" % part], []], "after a new start it goes on where it was")


## The download that goes on after a new start is looked after like any other.
func watched_again() -> void:
	await _begun("Watched")
	d.free()
	l.free()
	RommRecord._data = {}
	told.clear()
	l = _start_library()
	d = _new_download()
	var news := [0]
	d.changed.connect(func() -> void: news[0] += 1)
	await _until(func() -> bool: return d._file != null and news[0] > 0, "it tells how far it is")
	free = 1000
	await _until(func() -> bool: return not told.is_empty(), "the drive fills up")
	t.eq([told, _hidden()], [[["Watched", RommDownload.FULL]], []], "a full drive is noticed after a new start too")
	free = 1 << 40
	await _demo("pace=0")


## A card that is out is another folder name here. Windows renames none that is
## in use.
func pulled_out() -> void:
	if WindowsEmulators.is_here():
		return
	var card := home + "/card"
	DirAccess.make_dir_absolute(card)
	Prefs.write("roms/folders", [card])
	Prefs.write(RommPlaces.PREF, card)
	var g := await _begun("Pulled")
	DirAccess.rename_absolute(card, home + "/out")
	free = 0
	await _until(func() -> bool: return not told.is_empty(), "it ends")
	t.eq([told, d.has(g), d.why_stuck()], [[["waits", "folder"]], true, "folder"], "a card that was pulled out is not called full, and the game waits for it")
	free = 1 << 40
	# Uchii is closed meanwhile.
	d.free()
	RommRecord._data = {}
	d = _new_download()
	d._card.wait_time = 0.05
	told.clear()
	d.resume()
	t.eq([told, _needs()], [[["waits", "folder"]], ["1 download waits", RommDownload.ALL_WAIT]], "at the next start too, and it says so")
	DirAccess.rename_absolute(home + "/out", card)
	var was := _part()
	await _demo("pace=0&forget=1")
	told.clear()
	await _until(func() -> bool: return not told.is_empty(), "the card is back")
	t.eq([told, _is_right(g, card + "/snes"), await _ranges(), was > 30000, _needs()], [[["here", "Pulled"]], true, ["bytes=%d-" % was], true, []], "the game goes on where it was, by itself")
	Prefs.write("roms/folders", [])
	Prefs.write(RommPlaces.PREF, "")
	t.wipe(card)


func _needs() -> Array:
	var all := Needs.list(RomLibrary.new(), d, l.state, {"downloads": Callable()})
	return [all[0].title, all[0].detail] if not all.is_empty() else []


## A chosen folder that Uchii found by itself is not even on the list while its
## card is out. Nothing may land on another drive then.
func card_out() -> void:
	var card := home + "/stick"
	OS.set_environment("UCHII_ROM_BASES", home + (";" if WindowsEmulators.is_here() else ":") + card)
	DirAccess.make_dir_recursive_absolute(card + "/ROMs/snes")
	DirAccess.make_dir_recursive_absolute(home + "/ROMs/snes")
	Prefs.write(RommPlaces.PREF, card + "/ROMs")
	var games: Array[Game] = []
	for n: String in ["Out one", "Out two", "Out three"]:
		games.append(await _new(n, 2))
	d._card.wait_time = 0.05
	DirAccess.rename_absolute(card, home + "/out")
	t.eq([RommPlaces.folder(), RommPlaces.is_out(), d.problem_with(games[0])], [card + "/ROMs", true, RommDownload.NO_FOLDER], "the choice stays while the card is out")
	told.clear()
	d.add_all(games)
	l.look()
	await _over(l)
	await t.create_timer(0.3).timeout
	t.eq([told, d.waiting_games().size(), d._file], [[["waits", "folder"]], 3, null], "all of them wait, and that is said once")
	t.eq(_all_there().filter(func(f: String) -> bool: return f.contains("Out ")), [], "nothing went to another drive")
	DirAccess.rename_absolute(home + "/out", card)
	await _until(func() -> bool: return told.size() == 4, "the card is back")
	t.eq(told.slice(1), [["here", "Out one"], ["here", "Out two"], ["here", "Out three"]], "then they come")
	t.eq(games.all(func(g: RommGame) -> bool: return _is_right(g, card + "/ROMs/snes")), true, "to the card")
	# The player chooses another folder instead of waiting.
	var late := await _new("Out four", 2)
	DirAccess.rename_absolute(card, home + "/out")
	told.clear()
	d.add(late)
	Prefs.write(RommPlaces.PREF, home + "/ROMs")
	await _until(func() -> bool: return told.size() == 2, "another folder is chosen")
	t.eq([told, _is_right(late)], [[["waits", "folder"], ["here", "Out four"]], true], "or to the one that is chosen instead")
	# Taken off the list while it is out.
	Prefs.write("roms/folders", [card + "/ROMs"])
	Prefs.write(RommPlaces.PREF, card + "/ROMs")
	RomPlaces.remove("roms", card + "/ROMs")
	t.eq([RommPlaces.folder(), RommPlaces.is_out()], [home + "/ROMs", false], "a folder the player took off the list is not waited for")
	if not WindowsEmulators.is_here():
		# The usual folder can be a link to the card.
		DirAccess.rename_absolute(home + "/ROMs", home + "/ROMs.was")
		Prefs.write(RommPlaces.PREF, home + "/ROMs")
		t.eq(RommPlaces.is_out(), false, "the usual folder is made when it is missing")
		DirAccess.open(home).create_link(card + "/ROMs", home + "/ROMs")
		t.eq([RommPlaces.folder(), RommPlaces.is_out()], [home + "/ROMs", true], "but as a link to a card that is out it is waited for")
		DirAccess.remove_absolute(home + "/ROMs")
		DirAccess.rename_absolute(home + "/ROMs.was", home + "/ROMs")
	Prefs.write(RommPlaces.PREF, "")
	OS.set_environment("UCHII_ROM_BASES", home)
	t.wipe(home + "/out")


## Without a choice it goes to the first folder there is, as it always did.
func never_chosen() -> void:
	if WindowsEmulators.is_here():
		return
	var card := home + "/stick"
	DirAccess.make_dir_recursive_absolute(card)
	Prefs.write("roms/folders", [card])
	var g := await _begun("Unchosen")
	var next := await _new("Unchosen too", 2)
	d.add(next)
	DirAccess.rename_absolute(card, home + "/out")
	free = 0
	await _until(func() -> bool: return not told.is_empty(), "it ends")
	free = 1 << 40
	Prefs.write("roms/folders", [])
	await _demo("pace=0")
	await _until(func() -> bool: return told.size() == 2, "the next one comes")
	t.eq([told, _is_right(next)], [[["Unchosen", RommDownload.NO_FOLDER], ["here", "Unchosen too"]], true], "never chosen: the one on the card is told, the next goes elsewhere")
	t.eq(RommRecord._data.parts.get(RommPlaces.part_folder(card + "/snes", g), 0) > Time.get_unix_time_from_system(), true, "and its parts are remembered")
	t.wipe(home + "/out")


## None of a long queue has room. Each is told, counted and can be tried again.
func many_fail() -> void:
	var was: RommList = l._list
	l._list = RommList.new()
	var many: Array[Game] = []
	for i in 200:
		l._list.games[i + 1] = {"id": i + 1, "title": "Heap %d" % i, "system": "snes", "name": "Heap %d.sfc" % i, "folder": false, "files": [[i + 1, "Heap %d.sfc" % i, 5000, ""]], "cover": ""}
		many.append(l.numbered(i + 1))
	var a := Activity.new()
	var says := ActivityFeed.new(a, RomLibrary.new())
	says.follow_romm(l, RommCovers.new(l.api), d, RommMenus.new(l, d, Callable(), Callable(), Callable(), func() -> void: pass))
	told.clear()
	free = 0
	# One that starts the next from within itself ends with a full stack.
	var deep := [0]
	var count := func(_g: RommGame, _why: String) -> void: deep[0] = maxi(deep[0], get_stack().size())
	d.failed.connect(count)
	says._start_batch(many)
	await _until(func() -> bool: return d.is_empty() and told.size() >= 200, "all of them end")
	d.failed.disconnect(count)
	t.eq([told.size(), RommRecord.queue().size(), deep[0] < 20], [200, 0, true], "each of 200 that fail in a row is told, one after the other")
	t.eq([a.earlier.size(), a.earlier[0].title, a.earlier[0].detail.ends_with(" Not here: Heap 0, Heap 1 and 198 more.")], [1, "200 games did not arrive", true], "and all are counted")
	d.paused = true
	a.again(a.earlier[0])
	t.eq([d.waiting_games().size(), says.batch.of], [200, 200], "and can be tried again")
	# Some had failed when the player stops the rest.
	for i in 2:
		var job := d._queue[0]
		d._fail(job, RommDownload.GONE)
	d._waits = ""
	d.changed.emit()
	t.eq([a.running[0].many.title, a.running[0].many.next], ["Heap 2", "Heap 3, then 196 more"], "the line names the next one")
	a.stop(a.running[0])
	t.eq(a.earlier.map(func(p: Activity.Past) -> String: return p.title), ["2 games did not arrive", "Downloading 200 games"], "stopping the rest does not hide them")
	a.again(a.earlier[1])
	t.eq(d.waiting_games().size(), 198, "the rest goes on")
	a.again(a.earlier[0])
	t.eq(d.waiting_games().size(), 200, "and so do those")
	d.clear()
	_no_longer(says, [d.changed, d.arrived, d.failed, d.stopped, d.waits_for_server, l.going, l.ended])
	d.paused = false
	free = 1 << 40
	l._list = was
	a.free()


## Another program holds the keys while Uchii starts.
func keys_held() -> void:
	if OS.get_name() != "Linux":
		return
	var g := await _begun("Locked")
	var more := await _new("Locked too", 2)
	d.add(more)
	await _until(func() -> bool: return d.got() > 30000, "it began")
	d.free()
	l.free()
	RommRecord._data = {}
	Accounts._file = null
	FileAccess.set_unix_permissions(Accounts.FILE, 0)
	l = _start_library()
	d = _new_download()
	t.eq([Accounts.has("romm"), Accounts.is_unread(), d.waiting_games().size(), FileAccess.file_exists(LIST)], [false, true, 2, true], "the queue and the list of the server stay")
	d.resume()
	t.eq([d._file, _part() > 30000], [null, true], "nothing is fetched, and the part stays")
	d.free()
	l.free()
	FileAccess.set_unix_permissions(Accounts.FILE, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	RommRecord._data = {}
	Accounts._file = null
	await _demo("pace=0&forget=1")
	told.clear()
	var was := _part()
	l = _start_library()
	d = _new_download()
	await _until(func() -> bool: return told.size() == 2, "the next start")
	t.eq([told, _is_right(g), (await _ranges())[0]], [[["here", "Locked"], ["here", "Locked too"]], true, "bytes=%d-" % was], "both come then, from where they were")
	# Without an account, and not only without its file, the queue goes.
	RommRecord.keep_queue([{"game": g.record(), "dir": "", "placing": false}])
	d.free()
	var kept := FileAccess.get_file_as_string(Accounts.FILE)
	Accounts.forget("romm")
	d = _new_download()
	t.eq([d.is_empty(), RommRecord.queue()], [true, []], "without an account nothing waits")
	t.put(ProjectSettings.globalize_path(Accounts.FILE), kept)
	Accounts._file = null


## Twice in one download, as a server can start again more than once.
func not_found() -> void:
	var g := await _begun("Proxy")
	for n in 2:
		await _stop_for_now()
		var was := _part()
		await _demo("nowhere=1")
		told.clear()
		d.paused = false
		await _until(func() -> bool: return not told.is_empty(), "nothing is found")
		t.eq([told, _part(), d.has(g)], [[["waits", "other"]], was, true], "a server that is starting costs nothing of what is here")
		await _demo("forget=1&nowhere=0")
		told.clear()
		l.look()
		await _until(func() -> bool: return d.got() > was + 10000, "it goes on")
		t.eq(await _ranges(), ["bytes=%d-" % was], "where it was")
	await _demo("pace=0")
	await _until(func() -> bool: return not told.is_empty(), "it comes")
	t.eq([told, _is_right(g)], [[["here", "Proxy"]], true], "and is right")


## Each disc of a game is missing once, as on a server that starts again.
func each_file_again() -> void:
	var g: RommGame = l.of("psx").filter(func(o: Game) -> bool: return o.in_folder)[0]
	await _demo("lost=1&forget=1")
	t.eq([await _fetch(g), _is_right(g), (await _asked_files()).size()], [["here", g.title], true, g.files.size() * 2], "one that was asked for twice leaves the next its own chance")
	await _demo("lost=0")
	t.wipe(home + "/ROMs/psx")
	# The same when a file was damaged once.
	var job := RommDownload.Job.new()
	job.game = g
	job.wrong = true
	d.paused = true
	d._put_in(job)
	d._file = RommFile.new()
	d._came("ok", null, job, g.files[0])
	t.eq(job.wrong, false, "and so does one that was damaged")
	d.stop(g)
	d.paused = false


## A file of a game got another name on the server while a part of it was here.
func renamed() -> void:
	var g: RommGame = l.of("psx").filter(func(o: Game) -> bool: return o.in_folder)[0]
	await _demo("pace=200000")
	told.clear()
	d.add(g)
	await _until(func() -> bool: return d.got() > 30000, "it began")
	await _stop_for_now()
	var job := d._queue[0]
	var old := RommGame.from(g.record())
	old.files = g.files.duplicate(true)
	old.files[0][1] = "Old name.chd"
	DirAccess.rename_absolute(job.part(g.files[0][1]), job.part("Old name.chd"))
	job.game = old
	await _demo("pace=0")
	d.paused = false
	await _until(func() -> bool: return not told.is_empty(), "it goes on")
	var top := home + "/ROMs/psx/" + g.name_there
	t.eq([told, _is_right(g), FileAccess.file_exists(top + "/Old name.chd")], [[["here", g.title]], true, false], "the part with the old name does not come along")
	t.wipe(home + "/ROMs/psx")


## The power went while the files got their place.
func half_placed() -> void:
	var g: RommGame = l.of("psx").filter(func(o: Game) -> bool: return o.in_folder)[0]
	var top := home + "/ROMs/psx/" + g.name_there
	t.eq(await _fetch(g), ["here", g.title], "it is here")
	d.free()
	var part := RommPlaces.part_folder(home + "/ROMs/psx", g)
	DirAccess.make_dir_recursive_absolute(part + "/files")
	DirAccess.rename_absolute(top + "/" + g.files[1][1], part + "/files/" + g.files[1][1])
	RommRecord.keep_queue([{"game": g.record(), "dir": home + "/ROMs/psx", "placing": true}])
	RommRecord._data = {}
	told.clear()
	d = _new_download()
	await _demo("forget=1")
	d.resume()
	await _until(func() -> bool: return not told.is_empty(), "it is put right")
	t.eq([told, _is_right(g), _hidden(), (await _asked_files()).size()], [[["here", g.title]], true, [], 1], "only what is missing is fetched")
	t.wipe(home + "/ROMs/psx")


func gone() -> void:
	var g := await _new("Vanishing")
	await _demo("delete=%d" % g.number)
	t.eq([await _fetch(g), _hidden()], [["Vanishing", RommDownload.GONE], []], "a game that was deleted on the server")
	g = await _begun("Half gone")
	d.paused = true
	await _demo("pace=0&delete=%d" % g.number)
	d.paused = false
	await _until(func() -> bool: return not told.is_empty(), "it ends")
	t.eq([told, _hidden()], [[["Half gone", RommDownload.GONE]], []], "and nothing is left of one that was on its way")
	g = await _new("Card")
	Prefs.write("roms/folders", [home + "/card"])
	Prefs.write(RommPlaces.PREF, home + "/card")
	t.eq([d.problem_with(g), (await _fetch(g))[1], DirAccess.dir_exists_absolute(home + "/card")], [RommDownload.NO_FOLDER, "folder", false], "a card that is not here is not made up")
	d.clear()
	Prefs.write("roms/folders", [])
	Prefs.write(RommPlaces.PREF, "")


func odd_names() -> void:
	var named := func(n: String) -> bool:
		var g := RommGame.new()
		g.name_there = n
		return RommDownload.fits_windows(g)
	t.eq(["100% (World).gba", "a.b & c's [!].sfc", "a: b.sfc", "why?", "dots.", "space "].map(named), [true, true, false, false, false, false], "names Windows allows")
	for name_: String in ["Émile's Garden", "50% & more #1; $(rm -rf x) `y`", "ゲーム \"quoted\" ?*|<>:", "-rf", "x".repeat(243), "a + b = c"]:
		var g := await _new(name_, 2)
		if WindowsEmulators.is_here() and not RommDownload.fits_windows(g):
			t.eq([d.problem_with(g), (await _fetch(g))[1], name_.contains("?")], [RommDownload.NAME, RommDownload.NAME, true], "a name Windows does not allow")
			continue
		t.eq([await _fetch(g), _is_right(g)], [["here", g.title], true], "a name with odd letters: " + name_.left(30))
	t.eq(_hidden(), [], "nothing is left over")


func records() -> void:
	var g := _as_local(l.find("snes", "Closed (World).sfc"))
	t.eq(RommRecord.of(g).name, "Closed (World).sfc", "a game Uchii fetched")
	var copy := _as_local(l.find("snes", "Closed (World).sfc"))
	copy.path = home + "/ROMs/snes/sub/Closed (World).sfc"
	t.eq(RommRecord.of(copy), {}, "one of the same name elsewhere is not it")
	RommRecord._data = {}
	t.eq(RommRecord.of(g).name, "Closed (World).sfc", "also after a new start")
	var text := FileAccess.get_file_as_string(RommRecord.FILE)
	for bad: String in ["", "{", "[]", text.left(300), text.replace("\"format\":1", "\"format\":2"), text.replace("Closed (World).sfc", "../Closed (World).sfc"), text.replace("\"dir\":\"" + home.get_slice("/", 0) + "/", "\"dir\":\"")]:
		t.put(RommRecord.FILE, bad)
		RommRecord._data = {}
		t.eq(RommRecord.of(g), {}, "from a broken record nothing is ours")
	t.put(RommRecord.FILE, text)
	RommRecord._data = {}
	# The cover it had on the server goes with it.
	var r := RommRecord.of(g)
	r.cover = "/assets/romm/resources/roms/1/2/cover/big.png?ts=1"
	RomCovers._save(RommCovers.file_of(r.cover), "a picture".to_utf8_buffer())
	g.id = "snes-closed"
	RommRecord.dress([g] as Array[Game])
	t.eq([g.cover, FileAccess.get_file_as_string(g.cover)], [RomCovers.file_of(g), "a picture"], "a game without a cover keeps the one from the server")
	g.cover = "mine"
	RommRecord.dress([g] as Array[Game])
	t.eq(g.cover, "mine", "and one with a cover its own")
	DirAccess.remove_absolute(RomCovers.file_of(g))
