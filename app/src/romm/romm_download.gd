class_name RommDownload
extends Node
## Fetches games from the player's RomM server, one after the other. The parts
## of a game are in a hidden folder until all of them are here and right, and
## then get their place in one step. What waits is kept, so it goes on after
## Uchii was closed, the device slept or the connection was gone.

## The queue, or how far it is.
signal changed
## A game is in its place.
signal arrived(game: RommGame)
## This one did not work. `why` is for the player.
signal failed(game: RommGame, why: String)
## The player does not want it any more.
signal stopped(game: RommGame)
## Nothing can be fetched now, see RommApi, or "folder": the one the player chose
## is not here. All of them wait.
signal waits_for_server(how: String)

## Seconds until it tries again after the connection broke. It counts from the
## start again when more of the file came than ever before.
const TRIES: Array[float] = [1.0, 3.0, 10.0, 30.0]
const WEEK := 7 * 24 * 3600
## Some room is left, for the system and for saves.
const SPARE := 64 << 20
## By then, in milliseconds, a look for games has found what arrived, or it is
## gone again.
const FOUND := 60000
## Seconds between two looks whether the card is back.
const CARD := 3.0

const THERE := "Another file with its name is there. Uchii leaves that one alone."
const FOLDER := "Uchii cannot write there. Choose another folder in Settings, under Emulated games."
const NAME := "Windows does not allow its name. Rename it on your server, then scan your library in RomM."
const NO_FOLDER := "The folder for it is not here now. Is the card or drive plugged in?"
const ALL_WAIT := "The folder you chose for downloads is not here now. Is the card or drive plugged in?"
const FULL := "The drive is full. What had come of it was removed again."
const NO_ROOM := "There is not enough room"
const TOO_LARGE := "The drive does not take a file this large."
const OTHER := "The file on your server is not the one RomM knows. Scan your library in RomM, then try again."
const GONE := "It is no longer on your server."


class Job:
	var game: RommGame
	## The folder of its system, once it began.
	var dir := ""
	## All of it is here, and it is getting its place.
	var placing := false
	## `{ path: md5 }` of the files that are whole.
	var whole := {}
	## The most there ever was of the file that comes now.
	var best := 0
	## Bytes still missing of the files that come after this one.
	var after := 0
	## The server was asked once more what the game is, and answered.
	var asked := false
	## A file came whole but was not right.
	var wrong := false
	## The drive filled up meanwhile.
	var full := false

	func parts() -> String:
		return RommPlaces.part_folder(dir, game)

	func part(path: String) -> String:
		return parts() + "/files/" + path

	func write() -> Dictionary:
		return {"game": game.record(), "dir": dir, "placing": placing}


var paused := false:
	set(on):
		paused = on
		if on:
			_rest.stop()
			if _file:
				_file.stop()
		else:
			_next()
var free_in := RommPlaces.free_in
var tries := TRIES

var _romm: RommLibrary
var _queue: Array[Job] = []
## `{ system and name: Job }` of all in the queue, as a list asks for each row.
var _jobs := {}
static var _not_on_windows := RegEx.create_from_string("[<>:\"|?*]|[. ]$")
## `{ system and name: when }` of those that arrived and may not have been
## found yet by the look for games that follows.
var _came_at := {}
## The file that comes now, or that is just being stopped.
var _file: RommFile
## Why nothing moves: "start" until the server answered once, "folder", or see
## RommApi.
var _waits := "start"
var _try := 0
var _asking := false
var _rest := Timer.new()
var _beat := Timer.new()
var _card := Timer.new()


func _init(romm: RommLibrary) -> void:
	_romm = romm
	_rest.one_shot = true
	_rest.timeout.connect(_next)
	add_child(_rest)
	_beat.wait_time = 0.3
	_beat.timeout.connect(_on_beat)
	add_child(_beat)
	_card.wait_time = CARD
	_card.timeout.connect(_look_for_card)
	add_child(_card)
	romm.ended.connect(_looked)
	romm.settled.connect(_forget_found)


func _ready() -> void:
	if not Accounts.has("romm") and not Accounts.is_unread() and not RommRecord.queue().is_empty():
		RommRecord.keep_queue([])
	RommRecord.tidy_parts(int(Time.get_unix_time_from_system()))
	for one: Dictionary in RommRecord.queue():
		var job := Job.new()
		job.game = RommGame.from(one.game)
		job.dir = one.dir
		job.placing = one.placing
		_put_in(job)


func _put_in(job: Job) -> void:
	_queue.append(job)
	_jobs[_id_of(job.game)] = job


static func _id_of(g: RommGame) -> String:
	return g.system + "/" + g.name_there


# ---- what the rest of Uchii asks


func is_empty() -> bool:
	return _queue.is_empty()


## How many wait behind the one that comes now.
func waiting() -> int:
	return maxi(0, _queue.size() - 1)


## The one that comes now, or the next.
func current() -> RommGame:
	return _queue[0].game if not _queue.is_empty() else null


## Bytes of it that are here.
func got() -> int:
	if _queue.is_empty():
		return 0
	var out := _file.got if _file else _queue[0].best
	for f: Array in _queue[0].game.files:
		out += f[2] if _queue[0].whole.has(f[1]) else 0
	return mini(out, _queue[0].game.size)


func progress_of(g: Game) -> float:
	var job := _find(g)
	if job == null:
		return CloudMark.NOT_COMING
	return got() / maxf(1.0, job.game.size) if job == _queue[0] else 0.0


func has(g: Game) -> bool:
	return _find(g) != null


## Whether it is on this device, also right after it arrived.
func is_here(g: RommGame) -> bool:
	return _romm.is_here(g) or _came_at.has(_id_of(g))


func _forget_found() -> void:
	var found := _romm.names_here() if not _came_at.is_empty() else {}
	for id: String in _came_at.keys():
		if Time.get_ticks_msec() - _came_at[id] > FOUND or found.has(id):
			_came_at.erase(id)


## The connection broke, and it will try again by itself soon.
func is_waiting() -> bool:
	return not _rest.is_stopped()


## Nothing moves until the server answers again or the player wants it.
func is_stuck() -> bool:
	return _waits != ""


func why_stuck() -> String:
	return _waits


func _find(g: Game) -> Job:
	return _jobs.get(_id_of(g)) if g is RommGame else null


## Why `g` could not be fetched now, for the player, or "".
func problem_with(g: RommGame) -> String:
	var dir := RommPlaces.folder()
	if not DirAccess.dir_exists_absolute(dir) and dir != RommPlaces.usual():
		return NO_FOLDER
	if OS.get_name() == "Windows" and not fits_windows(g):
		return NAME
	return _room_for(_left_of(g, RommPlaces.find_system(dir, g.system)), dir)


## The same for many at once, together with what is on its way already.
func problem_with_all(games: Array[Game]) -> String:
	var dir := RommPlaces.folder()
	if not DirAccess.dir_exists_absolute(dir) and dir != RommPlaces.usual():
		return NO_FOLDER
	var bytes := 0
	var folders := {}
	# Most have no parts here. One look for each folder tells, and not one for
	# each file: with thousands of games on a slow drive Uchii would stand still.
	var parts := {}
	for g: RommGame in waiting_games() + games:
		if not folders.has(g.system):
			folders[g.system] = RommPlaces.find_system(dir, g.system)
		var job := _find(g)
		var its: String = job.dir if job and job.dir != "" else folders[g.system]
		var at := RommPlaces.part_folder(its, g)
		if not parts.has(its):
			var d := DirAccess.open(at.get_base_dir()) if DirAccess.dir_exists_absolute(at.get_base_dir()) else null
			# Null: there, but it does not tell what is in it.
			parts[its] = d.get_directories() if d and d.list_dir_begin() == OK else null if DirAccess.dir_exists_absolute(at.get_base_dir()) else PackedStringArray()
		bytes += _left_of(g, its) if parts[its] == null or at.get_file() in parts[its] else g.size
	return _room_for(bytes, dir)


## Bytes of it that are not on the drive yet. Parts stay there for a while when
## the player stops it or its card is pulled out. `dir`: the folder of its
## system, or "".
static func _left_of(g: RommGame, dir: String) -> int:
	var parts := RommPlaces.part_folder(dir, g) + "/files/"
	var out := 0
	for f: Array in g.files:
		out += _missing(parts + f[1], f[2])
	return out


## Whether Windows can have files with the names of this game.
static func fits_windows(g: RommGame) -> bool:
	return ([g.name_there] + g.files.map(func(f: Array) -> String: return f[1])).all(func(path: String) -> bool:
		return Array(path.split("/")).all(func(n: String) -> bool: return _not_on_windows.search(n) == null))


## Whether a reason that `failed` gave is about room on the drive.
static func is_full(why: String) -> bool:
	return why == FULL or why.begins_with(NO_ROOM)


func _room_for(bytes: int, dir: String) -> String:
	var needs := bytes + mini(bytes, SPARE)
	var free: int = free_in.call(dir)
	return "" if free >= needs else (NO_ROOM + ": it needs %s, and %s are free.") % [RommWords.size(needs), RommWords.size(free)]


# ---- what the player does


func add(g: RommGame) -> void:
	if has(g):
		return
	add_all([g] as Array[Game])


## They come in this order, after what waits already.
func add_all(games: Array[Game]) -> void:
	for g: RommGame in games:
		if not has(g):
			var job := Job.new()
			job.game = g
			_put_in(job)
	_keep()
	resume()


## Takes one off the queue. What is here of it stays until Uchii ends, should
## the player want it after all.
func stop(g: RommGame) -> void:
	stop_all([g] as Array[Game])


func stop_all(games: Array[Game]) -> void:
	var gone := games.map(_find).filter(func(job: Job) -> bool: return job != null)
	for job: Job in gone:
		_take_off(job, 0)
	if gone.is_empty():
		return
	_keep()
	for job: Job in gone:
		stopped.emit(job.game)
	_next()


## Tries again with all that wait.
func resume() -> void:
	_waits = ""
	_try = 0
	_rest.stop()
	_card.stop()
	_next()


## Another server, or none.
func clear() -> void:
	stop_all(waiting_games())


func waiting_games() -> Array[Game]:
	var out: Array[Game] = []
	for job in _queue:
		out.append(job.game)
	return out


## `until`: how long its parts are kept, or -1 to drop them now.
func _leave(job: Job, until: int) -> void:
	_take_off(job, until)
	_keep()


func _take_off(job: Job, until: int) -> void:
	if job == _queue[0] and _file:
		_file.stop()
	_queue.erase(job)
	_jobs.erase(_id_of(job.game))
	# Parts on a card that is out can only be dropped once it is back.
	if job.dir != "" and until < 0 and DirAccess.dir_exists_absolute(job.dir):
		RommPlaces.drop_parts(job.parts())
		RommRecord.forget_parts(job.parts())
	elif job.dir != "":
		RommRecord.keep_parts(job.parts(), maxi(0, until))


func _keep() -> void:
	RommRecord.keep_queue(_queue.map(func(job: Job) -> Dictionary: return job.write()))
	if _queue.is_empty():
		_beat.stop()
	changed.emit()


# ---- one after the other


func _next() -> void:
	if _file or _asking or paused or _waits != "" or not _rest.is_stopped() or _queue.is_empty() or not Accounts.has("romm") or not is_inside_tree():
		return
	var job := _queue[0]
	var why := _begin(job)
	if why != "":
		_fail(job, why)
		return
	for f: Array in job.game.files:
		if not job.whole.has(f[1]):
			job.after -= _missing(job.part(f[1]), f[2])
			if _beat.is_stopped():
				_beat.start()
			_file = _romm.api.file(f, job.part(f[1]), _note_of(job, f), _came.bind(job, f))
			return
	why = _place(job)
	if why != "":
		_fail(job, why)
		return
	_came_at[_id_of(job.game)] = Time.get_ticks_msec()
	_leave(job, -1)
	arrived.emit(job.game)
	_next()


static func _note_of(job: Job, f: Array) -> String:
	return "%s/%s.json" % [job.parts(), String(f[1]).md5_text().left(16)]


## Looks whether it can go on. Returns why not.
func _begin(job: Job) -> String:
	# The server may know it by other numbers now, or have another file.
	var now := _romm.find(job.game.system, job.game.name_there)
	if now and now.files != job.game.files:
		job.whole = {}
		# One with another name now would get its place beside the new one.
		var still := {}
		for f: Array in now.files:
			still[f[1]] = true
		for f: Array in job.game.files:
			if not still.has(f[1]) and job.dir != "":
				_drop(job, f)
	if now:
		job.game = now
	elif _romm.state == "ok":
		return GONE
	if job.dir == "":
		var root := RommPlaces.folder()
		if not DirAccess.dir_exists_absolute(root) and root != RommPlaces.usual():
			return NO_FOLDER
		job.dir = RommPlaces.system_folder(root, job.game.system)
		if job.dir == "":
			return FOLDER
		_keep()
	elif not DirAccess.dir_exists_absolute(job.dir):
		return NO_FOLDER
	if OS.get_name() == "Windows" and not fits_windows(job.game):
		return NAME
	if job.placing:
		_find_placed(job)
	elif _is_taken(job):
		return THERE
	job.after = 0
	for f: Array in job.game.files:
		if not job.whole.has(f[1]):
			job.after += _missing(job.part(f[1]), f[2])
	var why := _room_for(job.after, job.dir)
	if why != "":
		return why
	for f: Array in job.game.files:
		if DirAccess.make_dir_recursive_absolute(job.part(f[1]).get_base_dir()) != OK:
			return FOLDER
	# A link in there would lead the files to somewhere else.
	return "" if RomPlaces.real(job.parts() + "/files") == job.parts() + "/files" else FOLDER


## How much of a file of this size is not on the drive yet.
static func _missing(part: String, size: int) -> int:
	return size - mini(size, FileAccess.get_size(part)) if FileAccess.file_exists(part) else size


## Whether something with one of its names is there already. The folder of a
## game may be: saves can be left in it.
static func _is_taken(job: Job) -> bool:
	var top := job.dir + "/" + job.game.name_there
	if not job.game.in_folder:
		return RommPlaces.is_taken(top)
	if not RommPlaces.is_taken(top):
		return false
	return not DirAccess.dir_exists_absolute(top) or RomPlaces.real(top) != top or job.game.files.any(func(f: Array) -> bool: return RommPlaces.is_taken(top + "/" + f[1]))


func _came(how: String, _what: Variant, job: Job, f: Array) -> void:
	var file := _file
	_file = null
	if job not in _queue:
		_next()
		return
	if file.got > job.best:
		job.best = file.got
		_try = 0
	how = "full" if job.full else how
	if how in ["full", "unwritable"] and not DirAccess.dir_exists_absolute(job.dir):
		_fail(job, NO_FOLDER)
		return
	match how:
		"ok":
			job.whole[f[1]] = file.md5
			job.best = 0
			# The next file has its own chances.
			job.asked = false
			job.wrong = false
			_try = 0
			_next()
		"stopped": _next()
		"offline", "busy":
			if _try >= tries.size():
				_wait_for_server(how)
			else:
				_try += 1
				_rest.start(tries[_try - 1])
				changed.emit()
		"changed":
			_drop(job, f)
			_ask_again(job, OTHER)
		# Something in front of the server can say so too while that starts.
		"gone": _ask_again(job, GONE)
		"wrong":
			_drop(job, f)
			if job.wrong:
				_fail(job, OTHER)
			else:
				job.wrong = true
				_next()
		"full": _fail(job, FULL if free_in.call(job.dir) < SPARE else TOO_LARGE)
		"unwritable": _fail(job, FOLDER)
		_: _wait_for_server(how)


func _drop(job: Job, f: Array) -> void:
	for path: String in [job.part(f[1]), _note_of(job, f)]:
		DirAccess.remove_absolute(path)
	job.best = 0


## The list we have may be older than what is on the server.
func _ask_again(job: Job, why: String) -> void:
	if job.asked:
		_fail(job, why)
		return
	job.asked = true
	_asking = true
	_romm.look()


func _looked(how: String) -> void:
	_asking = false
	if how != "ok" and not _queue.is_empty():
		_queue[0].asked = false
	if how == "ok" and _waits == "folder":
		_look_for_card()
	elif how == "ok":
		resume()
	elif how == "stopped":
		_next()
	elif _waits == "" and not _queue.is_empty() and _file == null:
		_wait_for_server(how)


func _wait_for_server(how: String) -> void:
	_waits = how
	waits_for_server.emit(how)
	changed.emit()


## Neither the folder the player chose is here, nor one where it began.
func _is_out(job: Job) -> bool:
	return RommPlaces.is_out() and (job.dir == "" or not DirAccess.dir_exists_absolute(job.dir))


func _look_for_card() -> void:
	if _waits != "folder" or _queue.is_empty():
		_card.stop()
	elif not _is_out(_queue[0]):
		resume()


func _fail(job: Job, why: String) -> void:
	if why in [NO_FOLDER, FOLDER] and _is_out(job):
		job.full = false
		# It may come back with less on it, so all of it is looked at again.
		job.whole = {}
		_card.start()
		_wait_for_server("folder")
		return
	# What came of it is of use when only the place was the trouble.
	_leave(job, -1 if why in [FULL, TOO_LARGE, OTHER, GONE] else int(Time.get_unix_time_from_system()) + WEEK)
	failed.emit(job.game, why)
	# One in each frame: each keeps the queue, and a thousand can fail in a row.
	if is_inside_tree() and not get_tree().process_frame.is_connected(_next):
		get_tree().process_frame.connect(_next, CONNECT_ONE_SHOT)


func _on_beat() -> void:
	if _file == null:
		return
	var job := _queue[0]
	# Something else fills the drive. The system needs the rest of it more. What
	# is here counts by its size: `got` starts at 0 while that is read again.
	# A file that is just being stopped can belong to the one before.
	if _file.into.begins_with(job.parts()) and job.after + _missing(_file.into, _file.size) > free_in.call(job.dir):
		job.full = true
		_file.stop()
	changed.emit()


# ---- the last step


## After it was cut short in the middle of this: what has its place already.
static func _find_placed(job: Job) -> void:
	for f: Array in job.game.files:
		var at := job.dir + "/" + _path_of(job.game, f[1])
		if not FileAccess.file_exists(job.part(f[1])) and FileAccess.file_exists(at) and FileAccess.get_size(at) == f[2]:
			job.whole[f[1]] = ""


## Below the folder of the system.
static func _path_of(g: RommGame, path: String) -> String:
	return g.name_there + "/" + path if g.in_folder else path


func _place(job: Job) -> String:
	if not job.placing:
		if _is_taken(job):
			return THERE
		job.placing = true
		_keep()
	var g := job.game
	var all := {}
	for f: Array in g.files:
		all[f[1]] = job.whole[f[1]]
	var discs := RommDiscs.list_for(g)
	var top := job.dir + "/" + g.name_there
	if not discs.is_empty() and not RommPlaces.is_taken(top + "/" + discs[0]):
		var l := FileAccess.open(job.part(discs[0]), FileAccess.WRITE)
		if l:
			l.store_string(discs[1])
			l.close()
			all[discs[0]] = ""
	if g.in_folder and not RommPlaces.is_taken(top):
		# All of it at once.
		if DirAccess.rename_absolute(job.parts() + "/files", top) != OK:
			return FOLDER
	else:
		for path: String in all:
			var at := job.dir + "/" + _path_of(g, path)
			if not FileAccess.file_exists(job.part(path)):
				continue
			if RommPlaces.is_taken(at):
				return THERE
			DirAccess.make_dir_recursive_absolute(at.get_base_dir())
			if DirAccess.rename_absolute(job.part(path), at) != OK:
				return FOLDER
	if not discs.is_empty() and FileAccess.get_md5(top + "/" + discs[0]) == String(discs[1]).md5_text():
		all[discs[0]] = String(discs[1]).md5_text()
	var files := []
	for path: String in all:
		var at := job.dir + "/" + _path_of(g, path)
		if FileAccess.file_exists(at):
			files.append([_path_of(g, path), FileAccess.get_size(at), FileAccess.get_modified_time(at), all[path]])
	RommRecord.add(g, job.dir, files)
	return ""
