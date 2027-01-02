class_name ActivityFeed
extends RefCounted
## Tells Activity what each part of Uchii is busy with and what came of it, in
## words for the player. What Uchii starts by itself ends without a word, except
## for new games, see GameLooks.

const BATCH := "download/many"
const MANY := "install/many"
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
var _queue: InstallQueue
## Emulators the queue could not install, until it is through.
var _lost: Array[String] = []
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


## They are installed again through the queue: one started by hand while it works
## would be swallowed.
func follow_installs(installer: FlatpakInstall, queue: InstallQueue) -> void:
	_installer = installer
	_queue = queue
	installer.changed.connect(_installing)
	installer.done.connect(_installed)
	queue.changed.connect(_installing)
	queue.finished.connect(_all_installed)


func _installing() -> void:
	var at := _queue.counts()
	var is_many: bool = at[1] > 1 or (at[1] == 1 and _queue.now() == "")
	if is_many:
		_install_many(at)
	else:
		_activity.drop(MANY)
	# One alone, or one that was started by hand while the others wait.
	var has_one := _installer.id != "" and not (is_many and _queue.now() != "")
	if not has_one or _installs != "install/" + _installer.id:
		_activity.drop(_installs)
	_installs = ""
	if has_one:
		_installs = "install/" + _installer.id
		_activity.go(_installs, "Installing " + Emulators.of_package(_installer.id), "", "%d%%" % int(_installer.progress * 100), _installer.progress, _installer.cancel, _queue.add.bind([Emulators.id_of_package(_installer.id)]))


## One line for all in the queue, and stopping it stops all. One alone can be
## stopped on its own page in the settings.
func _install_many(at: Array) -> void:
	var left := _queue.waiting()
	var id := _queue.now()
	if id == "":
		id = left.pop_front()
	# While the next one begins, the last one's number is still there.
	var value := _installer.progress if _installer.id == Emulators.package(id) else 0.0
	var many := Activity.Many.new()
	many.title = Emulators.name_of(id)
	many.detail = "Waits for " + Emulators.of_package(_installer.id) if _queue.now() == "" and _installer.id != "" else ""
	many.value = value
	many.pill = "Installing " + many.title
	many.then(Emulators.name_of(left[0]) if not left.is_empty() else "", left.size())
	many.stop_title = "Stop installing"
	many.stop_detail = "Emulators that are here already stay"
	_activity.go(MANY, "Installing %d emulators" % at[1] if at[1] > 1 else many.pill, "", "%d of %d" % at, (at[0] - 1 + value) / at[1], _queue.stop, _queue.add.bind([id] + left), true, many)


func _installed(what: String, problem: String) -> void:
	var id := Emulators.id_of_package(what)
	if problem == "":
		_activity.end("install/" + what, "good", Emulators.of_package(what) + " is ready")
	elif _queue.failed.has(id):
		# The queue goes on. Once it is through, all that failed is one message.
		_lost.append(id)
	else:
		_say_not_installed([id], problem)


func _all_installed() -> void:
	# One of them may be here by now, or waits again.
	var all := _lost.filter(func(id: String) -> bool: return _queue.failed.has(id))
	_lost.clear()
	if not all.is_empty():
		_say_not_installed(all, _queue.failed[all[-1]])


func _say_not_installed(ids: Array, problem: String) -> void:
	var names := ids.map(Emulators.name_of)
	var p := Activity.past("bad", names[0] + " was not installed" if ids.size() == 1 else "%d emulators were not installed" % ids.size(), problem)
	if ids.size() > 1:
		p.detail = "%s. %s" % [", ".join(names), problem]
	p.again = _queue.add.bind(ids)
	p.is_yours = problem == FlatpakInstall.NO_ROOM
	_activity.add("install/" + (Emulators.package(ids[0]) if ids.size() == 1 else "many"), p)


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
