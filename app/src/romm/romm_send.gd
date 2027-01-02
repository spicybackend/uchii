class_name RommSend
extends Node
## Sends games from this device to the player's RomM server, one after the
## other. A game is there once RomM's own list has all of its files: RomM only
## finds a new file when it looks for one, so Uchii asks it to, and waits.
##
## Nothing here is changed or removed, and nothing on the server is replaced.

## The queue, or how far it is.
signal changed
## This one is there, and RomM shows it. `was_there`: it had been all along.
signal arrived(job: SendJob, was_there: bool)
## All of it was sent, but RomM has not looked yet and Uchii may not ask it to.
signal landed(job: SendJob)
## This one did not work. `why` is for the player.
signal failed(job: SendJob, why: String)
signal stopped(job: SendJob)
## Nothing can be sent now, see RommApi. All of them wait.
signal waits_for_server(how: String)
## Whether they wait for something the player can do may be different now.
signal needs_changed

const SEND := "romm/send"
## Seconds until it tries again after the connection broke.
const TRIES: Array[float] = [1.0, 3.0, 10.0, 30.0]
## Seconds between two looks whether RomM shows it, and for how long, in
## milliseconds. After that the usual looks for games find it.
const LOOKS: Array[float] = [2.0, 3.0, 5.0, 5.0, 10.0, 15.0, 30.0]
const LONG := 12 * 60 * 1000
## A game that is not whole on the server after so many rounds never will be.
const ROUNDS := 3
## Time between two looks that counts at most: a game or sleep can lie between.
const STEP := 60 * 1000
## So long the picture may stand still for a long queue, in milliseconds.
const FRAME := 6

const CLASH := "Your server has another file with this name, and Uchii leaves that one alone."
const WHY := {
	"changed": "Its file changed while it was sent. Try again.",
	"here": "Its file could not be read here.",
	"denied": "Your server does not take it. Its log in RomM says more.",
	"large": "Something in front of your server takes only small files. In nginx that is client_max_body_size.",
	"no_place": "Your server has no folder for %s yet, and Uchii may not make one. Add the system in RomM, then try again.",
	"unseen": "It was sent, but RomM does not show it. Run a scan there, and look at its log.",
	"half": "Not all of it arrived. Look at the game in RomM, then try again.",
	"clash": CLASH,
}

var paused := false:
	set(on):
		paused = on
		if on:
			_api.stop()
		else:
			_run.call_deferred()
var tries := TRIES
var looks := LOOKS
var long := LONG

var _api := RommSendApi.new()
var _romm: RommLibrary
var _queue: Array[SendJob] = []
## `{ key of the game: its job }`, as the queue can be long.
var _jobs := {}
## The queue as it was kept belongs to this server.
var _address := ""
## Why nothing moves: "start" until the server answered once, or see RommApi.
var _waits := "start":
	set(how):
		var is_other := how != _waits
		_waits = how
		if is_other:
			needs_changed.emit()
var _busy := false
var _knows_version := false
## The piece on its way.
var _piece: RommPiece
## Systems RomM was asked to look through since something landed there:
## `{ system: true }`, and false when it does not let us.
var _scanned := {}
## The numbers of the systems there.
var _places := {}
var _beat := Timer.new()
## Goes through the queue after a look. What changed is kept once, at the end.
var _is_judging := false
var _is_unkept := false


func _init(romm: RommLibrary) -> void:
	_romm = romm
	add_child(_api)
	_beat.wait_time = 0.3
	_beat.timeout.connect(changed.emit)
	add_child(_beat)
	romm.ended.connect(_looked)


func _ready() -> void:
	_address = Accounts.read("romm", "address")
	_read()


func _read() -> void:
	if Accounts.has("romm"):
		_take(SendJob.read_all(_address))


func _take(jobs: Array[SendJob]) -> void:
	_queue = jobs
	_jobs.clear()
	for j in _queue:
		_jobs[j.key] = j


# ---- what the rest of Uchii asks


func is_on() -> bool:
	return Accounts.has("romm") and bool(Prefs.read(SEND))


## The key may add games.
func has_right() -> bool:
	return Accounts.read("romm", "send") == "yes"


## The player let Uchii ask for it, and the server said no: their account there
## may only look.
func is_not_allowed() -> bool:
	return Accounts.read("romm", "send") == "no"


func is_ready() -> bool:
	return is_on() and has_right() and not Accounts.is_refused("romm")


func is_empty() -> bool:
	return _queue.is_empty()


func has(g: Game) -> bool:
	return _jobs.has(g.key())


func find(g: Game) -> SendJob:
	return _jobs.get(g.key())


func games() -> Array[SendJob]:
	return _queue


## The one that is sent now, or the next. Null when only RomM has to look.
func current() -> SendJob:
	for j in _queue:
		if not j.is_landed:
			return j
	return null


## Bytes of it that are there.
func got(j: SendJob) -> int:
	return mini(j.size(), j.done() + (_piece.poured if _piece and j == current() else 0))


## Nothing moves until the server answers again or the player wants it.
func is_stuck() -> bool:
	return _waits != ""


func why_stuck() -> String:
	return _waits


## It goes through the list of the server. What comes of it is told game by game,
## and `changed` once at the end.
func is_judging() -> bool:
	return _is_judging


## Something goes on now, for Activity.
func is_going() -> bool:
	return _busy and not is_stuck() and not paused


# ---- what the player does


## `packs`: `{ key: its files }` of those that were looked at, see SendPack, so
## that it is known from the start how large all of them are.
func add_all(some: Array[Game], packs := {}) -> void:
	for g in some:
		if not has(g):
			var j := SendJob.of(g)
			j.files = packs.get(j.key, j.files)
			_queue.append(j)
			_jobs[j.key] = j
	_keep()
	resume()


func stop_all(some: Array[SendJob]) -> void:
	var gone := some.filter(_has_job)
	if current() in gone:
		_api.stop()
	for j: SendJob in gone:
		_drop(j)
	# The server hears of it after that, or its word would be stopped too.
	for j: SendJob in gone:
		if j.upload != "":
			_api.cancel(j.upload)
	if not gone.is_empty():
		_keep()
	for j: SendJob in gone:
		stopped.emit(j)


## Tries again with all that wait.
func resume() -> void:
	_waits = ""
	_scanned.clear()
	for j in _queue:
		j.waited = 0
	changed.emit()
	_run()


## The player turned it on or off.
func switched() -> void:
	if is_ready():
		resume()
	else:
		_api.stop()
		changed.emit()
	needs_changed.emit()


## Another server, or none, or the same with another key.
func server_changed() -> void:
	_knows_version = false
	_places.clear()
	if not Accounts.has("romm"):
		# What waits is kept, as the same server can come back.
		_api.stop()
		changed.emit()
	elif _address != Accounts.read("romm", "address"):
		# What is there already stays: it is the player's other server.
		_api.stop()
		_address = Accounts.read("romm", "address")
		# Uchii can have been started without a server since, or its keys
		# could not be read then.
		_read()
		_keep()
		if not _queue.is_empty() and is_ready():
			resume()
	elif is_ready():
		resume()


func _keep() -> void:
	if _is_judging:
		_is_unkept = true
		return
	SendJob.keep_all(_address, _queue)
	changed.emit()


## Only how far this one is: that changes with each piece, and the queue does not.
func _note(j: SendJob) -> void:
	if _has_job(j):
		SendJob.keep_now(_address, j)
	changed.emit()


func _has_job(j: SendJob) -> bool:
	return _jobs.get(j.key) == j


func _drop(j: SendJob) -> void:
	_queue.erase(j)
	_jobs.erase(j.key)


# ---- one after the other


func _may_go() -> bool:
	return not paused and _waits == "" and not _queue.is_empty() and is_ready() and is_inside_tree()


func _run() -> void:
	if _busy or not _may_go():
		return
	_busy = true
	_beat.start()
	var broke := 0
	var best := 0
	while _may_go():
		var j := current()
		if j == null:
			if not await _wait_for_scan():
				break
			continue
		var how := await _send(j)
		if not is_inside_tree():
			return
		if how == "stopped" or not _may_go() or not _has_job(j):
			continue
		if got(j) > best:
			broke = 0
		best = got(j)
		if how == "ok":
			broke = 0
			best = 0
			j.is_landed = true
			j.waited = 0
			_scanned.erase(j.system)
			_keep()
		elif how in ["offline", "busy"] and broke < tries.size():
			broke += 1
			await _pause(tries[broke - 1], func() -> bool: return not _may_go())
		elif how in RommSaves.TROUBLE:
			_wait_for_server(how)
		else:
			_fail(j, SendPack.WHY.get(how, WHY.get(how, WHY.denied)).replace("%s", RomSystems.name_of(j.system)))
	_busy = false
	_beat.stop()
	changed.emit()


## Waits, unless `ends` says so sooner.
func _pause(seconds: float, ends: Callable) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until and not ends.call():
		await get_tree().process_frame


func _wait_for_server(how: String) -> void:
	_waits = how
	if how == "rights":
		Accounts.note("romm", "send", "")
	waits_for_server.emit(how)
	changed.emit()


func _fail(j: SendJob, why: String) -> void:
	if j.upload != "":
		_api.cancel(j.upload)
	_drop(j)
	# First, so that whoever counts them has the last one too when none is left.
	failed.emit(j, why)
	_keep()


# ---- sending


## Sends what can be sent of one game now. "ok" when RomM has to look for it.
func _send(j: SendJob) -> String:
	var pack: Array = await SaveTrip.on_worker(SendPack.look.bind(j.system, j.path))
	if pack[0] != "":
		return pack[0]
	if pack[1] != j.files:
		# Another file than the one some of which is there.
		if j.upload != "":
			_api.cancel(j.upload)
		j.start_file_over()
		j.files = pack[1]
		j.sent = {}
		j.number = 0
	if not _knows_version:
		var said := await _hear(_api.hello, [Accounts.read("romm", "address")])
		if said[0] != "ok":
			return said[0]
		if not RommSavesApi.is_enough(said[1]):
			return "old"
		_knows_version = true
	if not _places.has(j.system):
		var where := await _find_place(j.system)
		if where[0] != "ok":
			return where[0]
		_places[j.system] = where[1]
	for f: Array in j.files:
		if j.sent.has(f[0]) or not _has_job(j):
			continue
		if f != j.files[0] and j.number == 0:
			# The rest goes into the folder of the game, so that has to be known.
			return "ok"
		var how := await _send_file(j, f)
		if how not in ["ok", "exists"]:
			return how
		# False: it was there before.
		j.sent[f[0]] = how == "ok"
		j.start_file_over()
		_note(j)
	return "ok"


## `[how, number]`
func _find_place(system: String) -> Array:
	var got_ := await _hear(_api.place, [system])
	if got_[0] != "ok":
		return [got_[0]]
	if not got_[1].is_empty():
		return ["ok", got_[1][0]]
	var made := await _hear(_api.add_system, [system])
	if made[0] == "rights":
		return ["no_place"]
	if made[0] != "ok":
		return [made[0]]
	got_ = await _hear(_api.place, [system])
	return [got_[0]] if got_[0] != "ok" else ["ok", got_[1][0]] if not got_[1].is_empty() else ["no_place"]


func _send_file(j: SendJob, f: Array) -> String:
	var was_refused := false
	for _turn in 4:
		# The server was told that all of it is there, but did not say yes. Its
		# answer can be lost, or the question never came there: ask once more.
		var is_again := j.is_ending
		if j.upload == "":
			var begun := await _hear(_api.begin, [_places[j.system], j.number, f[0], f[2], j.pieces_of(f[2])])
			if begun[0] != "ok":
				# The system or the game may not be there any more.
				_places.erase(j.system)
				if begun[0] == "gone":
					j.number = 0
					j.sent = {}
					return "offline"
				return begun[0]
			var id: Variant = begun[1].get("upload_id") if begun[1] is Dictionary else null
			if not RommSendApi.is_id(id):
				return "broken"
			j.upload = id
			j.next = 0
			_note(j)
		var how := "ok" if is_again else await _send_pieces(j, f)
		if how == "ok":
			if not is_again and not _is_same(f):
				return "changed"
			j.is_ending = true
			_note(j)
			how = (await _hear(_api.finish, [j.upload]))[0]
			# It forgets the upload once the file has its place, so when asked again
			# "gone" is good news, and "exists" when it is still busy with it.
			if how in ["ok", "exists"] or (how == "gone" and is_again):
				return "ok"
		if how == "large" and j.piece > SendJob.SMALL_PIECE:
			_api.cancel(j.upload)
			j.piece = SendJob.SMALL_PIECE
		elif how == "rights" and not was_refused:
			# Begun by another user of that server. If this one may not send either,
			# the next begin says so.
			was_refused = true
		elif how not in ["gone", "denied"]:
			return how
		# The server forgets an upload after a day.
		j.start_file_over()
		_note(j)
	return "denied"


func _send_pieces(j: SendJob, f: Array) -> String:
	var length := j.length_of(f[2])
	while j.next < j.pieces_of(f[2]):
		if not _may_go() or not _has_job(j):
			return "stopped"
		var from := j.next * length
		var l := SaveTrip.Later.new()
		_piece = _api.piece(j.upload, j.next, f[1], from, mini(length, int(f[2]) - from), func(how: String, _what: Variant) -> void: l.tell(how))
		await l.done
		_piece = null
		if l.got[0] != "ok":
			return l.got[0]
		if not _is_same(f):
			return "changed"
		j.next += 1
		_note(j)
	return "ok"


static func _is_same(f: Array) -> bool:
	return FileAccess.file_exists(f[1]) and FileAccess.get_size(f[1]) == int(f[2]) and FileAccess.get_modified_time(f[1]) == int(f[3])


## Asks with one of the functions of the server: `[how, what]`. A game can have
## started since the last answer, and then nothing more is asked.
func _hear(ask: Callable, with: Array) -> Array:
	if not _may_go():
		return ["stopped", null]
	var l := SaveTrip.Later.new()
	ask.callv(with + [func(how: String, what: Variant) -> void: l.tell([how, what])])
	if l.got.is_empty():
		await l.done
	return l.got[0]


# ---- until RomM shows it


## Asks RomM to look, and waits for what comes of it. False when there is
## nothing more to do now.
func _wait_for_scan() -> bool:
	var n := 0
	var from := Time.get_ticks_msec()
	# So long nothing came of it: no answer, or RomM is busy with another scan.
	var idle := 0
	while _may_go() and current() == null:
		await _ask_for_scan()
		await _pause(looks[mini(n, looks.size() - 1)], func() -> bool: return not _may_go() or current() != null)
		n += 1
		if not _may_go() or current() != null:
			break
		_romm.look()
		while is_inside_tree() and (_romm.is_busy() or _is_judging):
			await get_tree().process_frame
		if not is_inside_tree():
			return false
		var went := mini(STEP, Time.get_ticks_msec() - from)
		from = Time.get_ticks_msec()
		idle = 0 if _romm.state == "ok" and _count(went) else idle + went
		if idle > long or not await _give_up():
			# The usual looks for games find them, and start this again.
			return false
	return true


## RomM had so much more time to find those it looks for. False when it looks
## for none of them.
func _count(went: int) -> bool:
	var is_any := false
	var is_told := false
	for j in _queue:
		if not j.is_landed or not _scanned.has(j.system):
			continue
		is_any = true
		j.waited += went
		if not _scanned[j.system] and not j.is_told:
			j.is_told = true
			is_told = true
			landed.emit(j)
	if is_told:
		_keep()
	return is_any


## Those RomM should have found by now do not work. False when only a scan that
## Uchii may not start would help.
func _give_up() -> bool:
	var asked := {}
	var late: Array[SendJob] = []
	var helps := true
	for j: SendJob in _queue.duplicate():
		if not j.is_landed or j.waited <= long or not _has_job(j):
			continue
		if not _scanned.get(j.system, true):
			helps = false
			break
		if not asked.has(j.system):
			# A look through a large library takes longer than we wait. While it is
			# on, RomM starts no other.
			asked[j.system] = (await _hear(_api.scan, [[_places[j.system]]]))[0] if _places.has(j.system) else "ok"
			if not _has_job(j) or not j.is_landed:
				continue
		if asked[j.system] == "exists":
			j.waited = 0
		elif asked[j.system] == "ok":
			late.append(j)
	# The queue is kept once for all of them.
	var is_first := not _is_judging
	_is_judging = true
	for j in late.filter(_has_job):
		_fail(j, WHY.unseen)
	if is_first:
		_judged()
	return helps


func _ask_for_scan() -> void:
	var places := []
	var systems := []
	for j in _queue:
		if j.is_landed and not _scanned.has(j.system) and j.system not in systems:
			if not _places.has(j.system):
				var where := await _find_place(j.system)
				if where[0] != "ok":
					continue
				_places[j.system] = where[1]
			systems.append(j.system)
			places.append(_places[j.system])
	if places.is_empty():
		return
	var how: String = (await _hear(_api.scan, [places]))[0]
	# When it is looking already, that look may be past this system: ask again.
	if how in ["ok", "rights"]:
		for s: String in systems:
			_scanned[s] = how == "ok"


## The list of the server is new: what is in it now?
func _looked(how: String) -> void:
	if how != "ok":
		return
	_waits = ""
	if _queue.any(func(j: SendJob) -> bool: return not j.is_landed or j.waited <= long):
		_run.call_deferred()
	if _is_judging:
		return
	_is_judging = true
	var from := Time.get_ticks_msec()
	for j: SendJob in _queue.duplicate():
		if j.is_landed and _has_job(j):
			_judge(j)
		if Time.get_ticks_msec() - from > FRAME:
			await get_tree().process_frame
			if not is_inside_tree():
				return
			from = Time.get_ticks_msec()
	_judged()


func _judged() -> void:
	_is_judging = false
	if _is_unkept:
		_is_unkept = false
		_keep()


func _judge(j: SendJob) -> void:
	var name_: String = j.files[0][0]
	var twin := _romm.numbered(j.number) if j.number > 0 else _romm.find(j.system, name_)
	if twin == null:
		twin = _romm.find(j.system, name_)
	if twin == null:
		twin = _romm.find(j.system, name_.get_basename())
	if twin == null:
		return
	if SendPack.clashes(j.files, twin):
		_fail(j, CLASH)
		return
	var there := SendPack.there(j.files, twin)
	if there.is_empty() and j.number == 0:
		# Another game in a folder of that name. Ours is still to be found.
		return
	if there.size() == j.files.size():
		var was_there := not j.sent.values().has(true)
		_drop(j)
		_keep()
		arrived.emit(j, was_there)
		return
	if there.is_empty() or j.rounds >= ROUNDS:
		_fail(j, WHY.half)
		return
	# Its first file made the game. The others come into its folder.
	j.number = twin.number
	j.sent.merge(there)
	for name__: String in j.sent.keys():
		if not there.has(name__):
			j.sent.erase(name__)
	j.rounds += 1
	j.is_landed = false
	j.start_file_over()
	_keep()
	_run.call_deferred()
