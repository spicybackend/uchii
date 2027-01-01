class_name ActivityFeed
extends RefCounted
## Tells Activity what each part of Uchii is busy with and what came of it, in
## words for the player. What Uchii starts by itself ends without a word, except
## for new games, see GameLooks.

const BATCH := "download/many"
## Milliseconds between two looks for games while many arrive.
const LOOKS := 5000

var trouble: Trouble
## Opens the page of a system.
var open_system := Callable()
## Downloads the player asked for all at once, see BulkActions.
var batch := DownloadBatch.new()

var _activity: Activity
var _roms: RomLibrary
var _covers: RomCovers
var _installer: FlatpakInstall
var _romm: RommLibrary
var _romm_covers: RommCovers
var _download: RommDownload
## Systems whose covers the player asked for once more.
var _asked := {}
var _installs := ""
## Something arrived that was not looked for yet, and when the last look was.
var _is_behind := false
var _looked := 0
## What the player stopped last, to go on with.
var _stopped: Array[Game] = []


func _init(activity: Activity, roms: RomLibrary) -> void:
	_activity = activity
	_roms = roms
	trouble = Trouble.new(activity)
	SafeFile.failed = trouble.unwritten
	activity.seen_needs = Prefs.read("activity/seen").duplicate()
	activity.saw.connect(func(ids: Array) -> void: Prefs.write("activity/seen", ids.duplicate()))


# ---- pictures


func follow_covers(covers: RomCovers) -> void:
	_covers = covers
	covers.going.connect(func(system: String, done: int, of: int) -> void:
		_activity.go("covers/" + system, "Getting covers", RomSystems.name_of(system), "%d of %d" % [done, of], float(done) / of, covers.stop.bind(system), covers_again.bind(system), _asked.has(system)))
	covers.ended.connect(_covers_ended)


func covers_again(system: String) -> void:
	_asked[system] = true
	_covers.forgive()
	_covers.want_all(system, _roms.of(system))


func _covers_ended(system: String, found: int, of: int, problem: String) -> void:
	var id := "covers/" + system
	var name_ := RomSystems.name_of(system)
	var asked := _asked.erase(system)
	match problem:
		"offline":
			_activity.drop(id)
			trouble.offline(id, covers_again.bind(system))
		"full":
			_activity.drop(id)
			trouble.wants(id, covers_again.bind(system))
		"":
			var p := Activity.past("good", "No new covers for " + name_)
			if found > 0:
				p = Activity.past("good", name_ + " has its covers", "%d found" % found + ("" if found == of else ", %d %s none" % [of - found, "has" if of - found == 1 else "have"]))
			p.show = func() -> void: open_system.call(system)
			p.can = func() -> bool: return not _roms.of(system).is_empty()
			_activity.add(id, p, asked)
		_:
			_activity.end(id, "bad", "No covers for %s now" % name_, "The server with the covers has trouble. Try again later.", covers_again.bind(system))


## Pictures for all store games, one after the other: `from` is ArtDownload or
## SteamGrid, which tell it the same way.
func follow_store_art(from: Node, title: String, stop: Callable, again: Callable) -> void:
	var id := "store/" + title
	from.connect("going", func(done: int, of: int) -> void:
		if done >= of:
			_activity.drop(id)
		else:
			_activity.go(id, title, "Your games", "%d of %d" % [done, of], float(done) / of, stop, again, false))
	from.connect("stopped", func(how: String) -> void:
		if how == "offline":
			trouble.offline(id, again)
		elif how == "full":
			trouble.wants(id, again))


# ---- emulators


func follow_installs(installer: FlatpakInstall) -> void:
	_installer = installer
	installer.changed.connect(func() -> void:
		if installer.id == "":
			_activity.drop(_installs)
			return
		_installs = "install/" + installer.id
		_activity.go(_installs, "Installing " + Emulators.of_package(installer.id), "", "%d%%" % int(installer.progress * 100), installer.progress, installer.cancel, installer.install.bind(installer.id)))
	installer.done.connect(func(what: String, problem: String) -> void:
		var name_ := Emulators.of_package(what)
		if problem == "":
			_activity.end("install/" + what, "good", name_ + " is ready")
			return
		var p := Activity.past("bad", name_ + " was not installed", problem)
		p.again = installer.install.bind(what)
		p.is_yours = problem == FlatpakInstall.NO_ROOM
		# One at a time: another one would be swallowed.
		p.can = func() -> bool: return installer.id == ""
		_activity.add("install/" + what, p))


# ---- the player's RomM server


func follow_romm(romm: RommLibrary, covers: RommCovers, download: RommDownload, menus: RommMenus) -> void:
	_romm = romm
	_romm_covers = covers
	_download = download
	romm.going.connect(func(done: int, of: int) -> void:
		_activity.go("romm", "Reading your RomM games", "", "%d of %d" % [done, of], float(done) / maxi(1, of), romm.stop, romm.look, romm.is_first()))
	romm.ended.connect(_romm_ended)
	download.changed.connect(_downloading)
	if download.waiting_games().size() > DownloadBatch.MANY:
		batch.begin(download.waiting_games())
	download.stopped.connect(func(g: RommGame) -> void:
		if batch.stopped(g):
			_batch_moved())
	download.arrived.connect(func(g: RommGame) -> void:
		if batch.arrived(g):
			_is_behind = true
			_batch_moved()
			return
		var p := Activity.past("good", RommWords.title(g) + " is here", RomSystems.name_of(g.system))
		p.show = func() -> void: open_system.call(g.system)
		_activity.add(_id_of(g), p)
		_roms.look())
	download.failed.connect(func(g: RommGame, why: String) -> void:
		if batch.failed(g, why):
			_batch_moved()
			return
		_say_download(_id_of(g), ["bad", RommWords.title(g) + " did not arrive", why], RommDownload.is_full(why), download.add.bind(g)))
	# All of them wait, and the list has that under what it needs.
	download.waits_for_server.connect(func(how: String) -> void:
		trouble.key("romm", how)
		_catch_up()
		if how != "refused":
			_activity.say("download/", "bad", "Your downloads wait"))
	menus.removed.connect(func(g: Game, how: String, bytes: int) -> void:
		if how == "ok":
			_activity.end("removed/" + g.key(), "good", RommWords.title(g) + " is removed", RommWords.size(bytes) + " free again")
		else:
			_activity.end("removed/" + g.key(), "bad", RommWords.title(g) + " is still here", RommRemove.WHY[how])
		_roms.look())


## Without the server the list from last time is there, so only a key that is
## not good any more is worth a word.
func _romm_ended(how: String) -> void:
	_activity.drop("romm")
	if how == "ok":
		_romm_covers.forgive()
	trouble.key("romm", how)


func _downloading() -> void:
	var g := _download.current()
	var is_going := g != null and not _download.is_stuck()
	for t: Activity.Task in _activity.running.duplicate():
		if t.id.begins_with("download/") and not (is_going and t.id == (BATCH if batch.has(g) else _id_of(g))):
			_activity.drop(t.id)
	if not is_going:
		return
	var value := _download.progress_of(g)
	var about := "%s of %s" % [RommWords.size(_download.got()), RommWords.size(g.size)] if not _download.is_waiting() else "Waiting for your server"
	if batch.has(g) and batch.of > 1:
		var many := Activity.Many.new()
		many.title = RommWords.title(g)
		many.detail = "%s, %s" % [RomSystems.name_of(g.system), about if not _download.is_waiting() else "waiting for your server"]
		many.value = value
		var next := batch.after(g)
		many.then(RommWords.title(next) if next else "", batch.waiting() - 1)
		many.stop_title = "Stop downloading"
		many.stop_detail = "What arrived stays on this device"
		_activity.go(BATCH, "Downloading " + GameShelf.count(batch.of), batch.about(_download.got()), "%d of %d" % [batch.came, batch.of], batch.value(_download.got()), _stop_batch, _go_on, true, many)
		return
	if batch.has(g):
		_activity.go(BATCH, "Downloading " + RommWords.title(g), about, "%d%%" % int(value * 100), value, _stop_batch, _go_on)
		return
	if _download.waiting() > 0:
		about += ", %d more after it" % _download.waiting()
	_activity.go(_id_of(g), "Downloading " + RommWords.title(g), about, "%d%%" % int(value * 100), value, _download.stop.bind(g), _download.add.bind(g))


## One of many came, or did not. A look for games each time would keep the
## device busy with nothing else.
func _batch_moved() -> void:
	if batch.is_over():
		_catch_up()
		var said := batch.words()
		if not said.is_empty():
			_say_download(BATCH, said, batch.is_full, _start_batch.bind(batch.lost))
	elif Time.get_ticks_msec() - _looked > LOOKS:
		_catch_up()


## `said`: `[how, title, detail]`. That the drive is full is always said.
func _say_download(id: String, said: Array, is_full: bool, again: Callable) -> void:
	var p := Activity.past(said[0], said[1], said[2])
	p.again = again if said[0] == "bad" else Callable()
	p.is_yours = is_full
	_activity.add(id, p)


func _catch_up() -> void:
	if _is_behind:
		_is_behind = false
		_looked = Time.get_ticks_msec()
		_roms.look()


func _start_batch(games: Array[Game]) -> void:
	batch.begin(games)
	_download.add_all(games)


func _go_on() -> void:
	_start_batch(_stopped)


func _stop_batch() -> void:
	_stopped = batch.games()
	var said := batch.words()
	var lost := batch.lost
	# Activity says that it was stopped, so the batch only says what did not work
	# before that.
	batch.came = 0
	batch.lost = []
	_download.stop_all(_stopped)
	if not lost.is_empty():
		_say_download(BATCH + "/lost", said, batch.is_full, _start_batch.bind(lost))


static func _id_of(g: RommGame) -> String:
	return "download/%s/%s" % [g.system, g.name_there]
