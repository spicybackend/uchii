class_name RommSaves
extends Node
## Keeps the saves of emulated games on the player's RomM server. After a game
## it sends what changed, and before one it looks for something newer. What is
## done in which case is in docs/romm-plan.md; SaveJudge decides it.
##
## One thing at a time, and nothing while a game runs.

## Something the settings or Activity show is another now.
signal changed
## For the starting screen.
signal says(text: String)
## `what` happened to the save of a game: "sent" or "fetched". `by`: the device
## it is from.
signal went(what: String, title: String, by: String)
## It is busy with this game, the `n`th of `of`, or no longer when `of` is 0.
## `asked`: the player wants to see it.
signal going(title: String, n: int, of: int, asked: bool)
## A round is over. `how` is "ok" or what stopped it, see RommAsk. `count` has
## how many were sent and fetched, and as `left` `[game, why]` of each that is not
## the same on both now.
signal ended(how: String, count: Dictionary, asked: bool)
## The save of one game cannot be kept there, and why.
signal refused(title: String, why: String)

const KEEP := "romm/saves"
const STATES := "romm/states"
const LEFT_OUT := "romm/saves_left_out"
## Seconds the start of a game waits for the server, and when it did not answer
## a moment ago.
const PATIENCE := 4.0
const LITTLE_PATIENCE := 1.5
const MOMENT := 10 * 60 * 1000
## Seconds between two looks whether the server is back, while a save waits.
const AGAIN := 60.0
## What is wrong with the server or the way there. The rest can only be about
## one game.
const TROUBLE: Array[String] = ["offline", "unsafe", "moved", "gate", "busy", "refused", "rights", "old", "other", "broken"]
## What stops one game only, see SavesMenus.WHY.
const ONE: Array[String] = ["large", "card", "hardcore", "damaged", "denied", "full", "disc", "twice", "two_cards", "odd_card", "own_card", "card_full", "other_card", "unread", "card_away"]
## Of those, what stays so until the player does something about it.
const LASTS: Array[String] = ["large", "card", "hardcore", "disc", "twice", "two_cards", "odd_card", "own_card"]
## Nothing is left to do about a game then, but for what `count` has.
const SETTLED: Array[String] = ["same", "sent", "fetched", "ask", "newer", SaveTrip.ONLY_THERE]
## So many games are asked about at once.
const MANY := 50

var api := RommSavesApi.new()
var library: RomLibrary
var notes: SaveNotes
## How the last round went, see RommWords, or "".
var state := ""
## Set while a game runs. What is on its way then waits for the end of it.
var paused := false:
	set(on):
		paused = on
		if on:
			_stop()
		else:
			send_waiting.call_deferred()
## A game has ended since the last round, so the player wants to know how it went
## with its save.
var just_played := false
## Whether an emulator runs, also behind Uchii: then its save is not ours to
## touch.
var is_playing := func() -> bool: return false
## The last start was held back as the save of the game waits for its place, not
## for a question.
var is_held := false

var _romm: RommLibrary
var _index: SaveIndex
var _trip: SaveTrip
var _busy := false
var _is_starting := false
var _failed_at := -MOMENT
var _answers := {}
## `{ id: true }` of a game that the player wants to start without it.
var _without := {}
## The game that got its state from the server for this start.
var _fresh := ""
var _knows_version := false
var _again := false
## The server could not be reached the last time.
var _is_away := false
var _is_looking := false


func _init(romm: RommLibrary, notes_ := SaveNotes.new()) -> void:
	_romm = romm
	notes = notes_
	_index = SaveIndex.new(romm)
	_trip = SaveTrip.new(api, notes)
	_trip.says.connect(func(text: String) -> void: says.emit(text))
	add_child(api)
	romm.ended.connect(func(how: String) -> void:
		if how == "ok":
			send_waiting()
		elif how in TROUBLE:
			_is_away = true
			# Uchii has just started, for example, and nothing else says that a
			# save still waits.
			if is_ready() and not paused and waiting() > 0:
				ended.emit(how, {}, false))
	var clock := Timer.new()
	clock.wait_time = AGAIN
	clock.autostart = true
	clock.timeout.connect(look_for_server)
	add_child(clock)


func _ready() -> void:
	_trip.library = library
	# A save that was getting its place when Uchii ended.
	_busy = true
	if Accounts.has("romm") and notes.server != Accounts.read("romm", "address"):
		notes.start_over(Accounts.read("romm", "address"))
	for id: String in notes.all().keys():
		if not notes.of(id).placing.is_empty():
			await _trip.finish(id)
	await _trip.finish_cards()
	_busy = false
	if _again:
		_again = false
		send_waiting()


# ---- what the rest of Uchii asks


func is_on() -> bool:
	return Accounts.has("romm") and bool(Prefs.read(KEEP))


## The key may read and write saves.
func has_right() -> bool:
	return Accounts.read("romm", "saves") == "yes"


func is_ready() -> bool:
	return is_on() and has_right() and not Accounts.is_refused("romm") and state != "old" and notes.server == Accounts.read("romm", "address")


## `[id, title, what the note says]` of the games whose save the player has to
## choose.
func choices() -> Array:
	var out := []
	for id: String in notes.all() if is_on() else {}:
		var ask: Dictionary = notes.all()[id].ask
		var g := _find(id)
		if not ask.is_empty() and g:
			out.append([id, g, ask])
	return out


func waiting() -> int:
	return notes.all().keys().filter(func(id: String) -> bool: return notes.all()[id].waits and _find(id) != null).size()


## Why the save of `g` is not kept there, or "": "system", "emulator", "own",
## "server", "name", "discs" or "left".
func why_not(g: Game) -> String:
	var why := why_not_there(g)
	if why in ["system", "emulator", "own"]:
		return why
	var there := _index.twin(g)
	if there == null:
		return "server"
	if g.system == "ps2" and not _is_main_file(g, there):
		return "second_disc"
	if not RommDiscs.list_for(there).is_empty() and g.path.get_extension().to_lower() != "m3u":
		return "discs"
	return why


## The discs of a game have numbers of their own, and all of them save under
## that of the first.
static func _is_main_file(g: Game, there: RommGame) -> bool:
	var main := SaveTrip.main_file(there)
	return there.files.size() == 1 or there.files.any(func(f: Array) -> bool: return f[0] == main and String(f[1]).get_file() == g.path.get_file())


## The same as if the server had the game already.
func why_not_there(g: Game) -> String:
	if not SaveUnit.ENDS.has(g.system) or g.path.get_extension().to_lower() == "fds":
		return "system"
	var choice := RomPlayer.choice_for(g, library)
	if choice != Pcsx2State.ID if g.system == "ps2" else not choice.begins_with("ra:"):
		return "emulator"
	if not Emulators.uses_ours(Emulators.program_of(choice)):
		return "own"
	if _index.shares_name(g):
		return "name"
	return "left" if SaveNotes.id_of(g) in Prefs.read(LEFT_OUT) else ""


func leave_out(g: Game, on: bool) -> void:
	var all: Array = Prefs.read(LEFT_OUT).filter(func(k: Variant) -> bool: return k != SaveNotes.id_of(g))
	if on:
		all.append(SaveNotes.id_of(g))
	Prefs.write(LEFT_OUT, all)
	changed.emit()


func _find(id: String) -> Game:
	for g in library.of(id.get_slice("/", 0)):
		if SaveNotes.id_of(g) == id:
			return g
	return null


## Another server, or none, or the same with another key.
func server_changed() -> void:
	_stop()
	state = ""
	_knows_version = false
	_failed_at = -MOMENT
	_follow_server()
	changed.emit()


## Without a server the notes stay, for when the same one is connected again.
## Only another one starts them over, and not while a save gets its place: that
## still writes down what it is.
func _follow_server() -> void:
	while _busy and is_inside_tree():
		await get_tree().process_frame
	if Accounts.has("romm") and notes.server != Accounts.read("romm", "address"):
		notes.start_over(Accounts.read("romm", "address"))
		changed.emit()


## The player checked the key and it is good: a server that was too old before
## can be a newer one now.
func key_is_good() -> void:
	if state == "old":
		state = ""
		_knows_version = false
		changed.emit()


## `done` gets "ok", "again" when the server has to be connected once more for
## this, or what is wrong.
func turn_on(done: Callable) -> void:
	var turn := _trip.turn
	api.hello(Accounts.read("romm", "address"), func(how: String, version: Variant) -> void:
		if turn != _trip.turn:
			done.call("offline")
			return
		if how == "ok" and not RommSavesApi.is_enough(version):
			how = "old"
		state = how if how != "ok" else ""
		if how == "ok":
			_knows_version = true
			Prefs.write(KEEP, true)
			if has_right():
				look_at_all.call_deferred(false)
			else:
				how = "again"
		changed.emit()
		done.call(how))


func turn_off() -> void:
	_stop()
	state = ""
	Prefs.write(KEEP, false)
	changed.emit()


# ---- before and after a game


## Before `g` starts with `choice`. False when it must not start now, as the
## player has to choose first: `choices` has it then. Nor while its save could
## not get its place, or the memory card of a PlayStation 2: the game would begin
## without it, as PCSX2 does when somebody holds its card. Then `is_held` is set.
func before(g: Game, choice: String) -> bool:
	_fresh = ""
	is_held = false
	if _without.erase(SaveNotes.id_of(g)):
		return true
	if choice == Pcsx2State.ID and Emulators.uses_ours(choice):
		_stop()
		while _busy:
			await get_tree().process_frame
		_busy = true
		is_held = not await _trip.finish_cards() or not await SaveTrip.on_worker(Ps2Saves.can_play.bind(g.path))
		if not is_held:
			# Also when the server is not asked now: later nobody can tell.
			await _trip.note_deleted(library.of("ps2"))
		_busy = false
		if is_held:
			return false
	var id := SaveNotes.id_of(g)
	var answer: String = _answers.get(id, "")
	_answers.erase(id)
	if not is_on() and notes.of(id).placing.is_empty():
		return true
	_stop()
	var until := Time.get_ticks_msec() + int(PATIENCE * 1000)
	# Right after Uchii started nobody knows yet what the server has.
	while _busy or (is_ready() and not _romm.is_settled() and Time.get_ticks_msec() < until):
		await get_tree().process_frame
	if not notes.of(id).placing.is_empty():
		_busy = true
		await _trip.finish(id)
		_busy = false
		is_held = not notes.of(id).placing.is_empty()
		if is_held:
			changed.emit()
			return false
	if not is_ready() or why_not(g) != "":
		return true
	_busy = true
	_is_starting = true
	_trip.begin()
	says.emit("Looking for a newer save")
	var is_away := Time.get_ticks_msec() - _failed_at < MOMENT
	api.patience = LITTLE_PATIENCE if is_away and answer == "" else PATIENCE
	api.patience_all = 60.0
	var job := _trip.job_for(g, _index.twin(g), choice)
	# Whatever comes now: if Uchii ends before the game does, this one is still
	# known to need a look.
	job.note.waits = true
	notes.keep(id, job.note)
	await _learn_discs([g])
	var how := "same"
	if answer != "later":
		how = await _trip.settle(job, "start", answer)
	_heard(how)
	_is_starting = false
	_busy = false
	# The first start tells which disc it is.
	is_held = how == Ps2Saves.AWAY or not notes.of(id).placing.is_empty()
	if how in ONE and how != Ps2Saves.NO_DISC and not is_held:
		refused.emit(g.plain_title(), how)
	if how == "fetched":
		_fresh = id
		went.emit("fetched", g.plain_title(), job.note.get("by", ""))
	if job.is_other_form and how in ["fetched", "same"]:
		refused.emit(g.plain_title(), "other_form")
	changed.emit()
	return not is_held and (how != "ask" or _trip.is_over())


## The player does not want to wait for that. False when nothing can be skipped
## now.
func skip() -> bool:
	if not _is_starting:
		return false
	if not _trip.is_placing:
		_stop()
	return true


## What the player chose about two saves, for the next start: "here", "there"
## or "later".
func answer_with(id: String, answer: String) -> void:
	_answers[id] = answer


## The next start of it does not wait for its save. What waits stays.
func go_without(g: Game) -> void:
	_without[SaveNotes.id_of(g)] = true


## The same without a start.
func choose(id: String, answer: String) -> void:
	var g := _find(id)
	if g and answer != "later":
		_round([g], "choose", true, answer)


## `g` has ended, and everything it wrote is on the drive. What has a note, which
## each game gets that begins while saves are kept, is noted also while no server
## is connected or they are not kept there: that can be since the game started,
## and the same server can come back.
func closed(g: Game) -> void:
	if g.system == "ps2":
		await _look_at_others(g)
	if why_not(g) == "" if is_on() else notes.has(SaveNotes.id_of(g)) and why_not_there(g) == "":
		var note := notes.of(SaveNotes.id_of(g))
		note.waits = true
		note.key = g.key()
		notes.keep(SaveNotes.id_of(g), note)
		just_played = is_on()
		send_waiting()


## All discs of a PlayStation 2 share the cards, and the second disc of a game
## saves where the first does. So a save can change while another game ran. One
## that is on another card now did not change, the player only took that card.
func _look_at_others(g: Game) -> void:
	var some := []
	for id: String in notes.all():
		var other := _find(id) if id.begins_with("ps2/") and id != SaveNotes.id_of(g) and not notes.of(id).was.is_empty() else null
		if other:
			some.append([id, other.path, notes.of(id)])
	if some.is_empty():
		return
	var on := {}
	var cards: Ps2Saves = await SaveTrip.on_worker(Ps2Saves.open)
	await _trip.note_deleted(library.of("ps2"), cards)
	var changed_: Array = await SaveTrip.on_worker(func() -> Array:
		return some.filter(func(one: Array) -> bool:
			var now := SaveUnit.read("ps2", one[1], "", "", false, cards)
			if now.why == "" and now.card_file != "" and one[2].card == "" and now.save == one[2].was[0]:
				on[one[0]] = now.card_file
			return now.why == "" and now.save != "" and now.save != one[2].was[0] and not SaveTrip.is_other_card(one[2], now.card_file)))
	for id: String in on:
		notes.keep(id, notes.of(id).merged({"card": on[id]}, true))
	for one: Array in changed_:
		var note := notes.of(one[0])
		note.waits = true
		notes.keep(one[0], note)
	if not changed_.is_empty():
		send_waiting()


## Which disc each game of a PlayStation 2 is, read on a worker. All of them, as
## two that are the same disc must not use one save.
func _learn_discs(games: Array) -> void:
	if not games.any(func(g: Game) -> bool: return g.system == "ps2"):
		return
	var all := library.of("ps2").map(func(g: Game) -> Array:
		var there := _index.twin(g)
		return [g.path, there.disc if there and _is_main_file(g, there) else ""])
	await SaveTrip.on_worker(Ps2Disc.learn.bind(all))


## `g` has just been added to the server, so its save can go there too.
func came_there(g: Game) -> void:
	if is_ready() and why_not(g) == "":
		var note := notes.of(SaveNotes.id_of(g))
		note.waits = true
		note.key = g.key()
		notes.keep(SaveNotes.id_of(g), note)
		send_waiting()


## It closed again at once. If that was with a state from another device, the
## next start does without it.
func did_not_start(g: Game) -> void:
	if _fresh == SaveNotes.id_of(g):
		SaveState.forget(g)
	_fresh = ""


## What could not be sent before. Asks the server once and no more when that
## fails.
func send_waiting(asked := false) -> void:
	var games := []
	for id: String in notes.all():
		var g := _find(id) if notes.all()[id].waits or not notes.all()[id].pins.is_empty() else null
		if g and why_not(g) == "":
			games.append(g)
	if not games.is_empty():
		# The player wants to hear that all is well after this, so what is newer
		# there comes too.
		_round(games, "look" if asked else "end", asked)


## Sends what waits once the server is back, so that nobody has to start or end
## a game for it. Shows nothing until then.
func look_for_server() -> void:
	if not _is_away or _is_looking or _busy or paused or not is_ready() or is_playing.call() or waiting() == 0:
		return
	_is_looking = true
	_trip.begin()
	var got := await _trip.hear(api.hello.bind(Accounts.read("romm", "address")))
	_is_looking = false
	if got[0] == "ok":
		send_waiting()


## Every game here: sends and fetches what is newer.
func look_at_all(asked := true) -> void:
	var games := []
	for system: String in SaveUnit.ENDS:
		games.append_array(library.of(system).filter(func(g: Game) -> bool: return why_not(g) == ""))
	_round(games, "look", asked)


## What was to come after this round is off too. What is asked for from now on is
## not.
func _stop() -> void:
	_again = false
	_trip.stop()


## Without the games that have nothing here and nothing there: most of a large
## library. What is not sure stays in.
func _worth_it(games: Array) -> Array:
	var out := []
	for i in range(0, games.size(), MANY):
		var some := games.slice(i, i + MANY)
		var files := some.map(func(g: Game) -> int: return SaveTrip.main_file(_index.twin(g)) if _index.twin(g) else 0)
		var got := await _trip.hear(api.channels.bind(files))
		if _trip.is_over():
			return []
		var has := {}
		for c: SaveChannel in got[1] if got[0] == "ok" else []:
			has[c.file] = true
		var here: Array = await SaveTrip.on_worker(func() -> Array:
			var cards := Ps2Saves.open() if some.any(func(g: Game) -> bool: return g.system == "ps2") else null
			return some.map(func(g: Game) -> bool: return SaveUnit.is_any(g.system, g.path, cards)))
		for k in some.size():
			if got[0] != "ok" or here[k] or has.has(files[k]) or _is_known(some[k]):
				out.append(some[k])
	return out


## Whether its note is a reason to look. One that only says why its cards are left
## alone is not: with no save here and none there, nothing is behind.
func _is_known(g: Game) -> bool:
	var id := SaveNotes.id_of(g)
	var note := notes.of(id)
	return notes.has(id) and not (note.why in [Ps2Saves.OWN, Ps2Saves.TWICE] and note.id == 0)


func _round(games: Array, mode: String, asked: bool, answer := "") -> void:
	if _busy and not asked:
		# What it was asked for now comes after that.
		_again = _again or mode == "end"
		return
	while _busy:
		await get_tree().process_frame
	if not is_ready() or paused or is_playing.call():
		if asked:
			ended.emit(state if state != "" else "rights" if not has_right() else "playing", {}, true)
		return
	_busy = true
	_trip.begin()
	api.patience = 12.0
	api.patience_all = 300.0
	var count := {"sent": 0, "fetched": 0, "ask": 0, "newer": 0, SaveTrip.ONLY_THERE: 0, "left": []}
	var how := await _check_version()
	await _learn_discs(games)
	if mode == "look" and how == "ok":
		games = await _worth_it(games)
	var n := 0
	var is_away := false
	for g: Game in games:
		if how in TROUBLE or _trip.is_over() or paused:
			break
		n += 1
		if why_not(g) != "":
			continue
		if is_away and g.system == "ps2":
			count.left.append([g, Ps2Saves.AWAY])
			continue
		going.emit(g.plain_title(), n, games.size(), asked)
		var job := _trip.job_for(g, _index.twin(g), RomPlayer.choice_for(g, library))
		how = await _trip.settle(job, mode, answer)
		is_away = is_away or how == Ps2Saves.AWAY
		if how in ["sent", "fetched"]:
			went.emit(how, g.plain_title(), job.note.get("by", ""))
		elif how in ONE:
			# Some of these may be over the next time.
			job.note.waits = how not in LASTS
			notes.keep(job.id, job.note)
			refused.emit(g.plain_title(), how)
		if job.is_cut and how in ["sent", "ask"]:
			refused.emit(g.plain_title(), "large_state")
		if job.is_other_form and how in ["fetched", "same"]:
			refused.emit(g.plain_title(), "other_form")
		if how not in SETTLED:
			count.left.append([g, how])
		elif count.has(how):
			count[how] += 1
		if how not in TROUBLE and not _trip.is_over():
			await _trip.pin(job)
	how = "stopped" if _trip.is_over() else how if how in TROUBLE else "ok"
	_heard(how)
	_busy = false
	going.emit("", 0, 0, asked)
	if how == "ok":
		notes.last = int(Time.get_unix_time_from_system())
		notes.save()
	ended.emit(how, count, asked)
	if how != "stopped":
		just_played = false
	changed.emit()
	# Also after one that stopped as the server was connected again.
	var again := _again and how in ["ok", "stopped"]
	_again = false
	if again:
		send_waiting()


## Remembers how the server is, unless it can have been another one.
func _heard(how: String) -> void:
	if _trip.is_over():
		return
	if how in TROUBLE:
		state = how
		_is_away = true
		if how == "offline":
			_failed_at = Time.get_ticks_msec()
		if how == "rights":
			Accounts.note("romm", "saves", "")
	else:
		state = ""
		_is_away = false
		_failed_at = -MOMENT


func _check_version() -> String:
	if _knows_version:
		return "ok"
	var got := await _trip.hear(api.hello.bind(Accounts.read("romm", "address")))
	if got[0] == "ok" and not _trip.is_over():
		_knows_version = RommSavesApi.is_enough(got[1])
		return "ok" if _knows_version else "old"
	return got[0]


# ---- earlier saves


func earlier(g: Game) -> Array:
	return SaveShelf.all(g.system, SaveUnit.stem(g.path)) if SaveUnit.ENDS.has(g.system) and g.path != "" else []


## Puts one of `earlier` back. `done` gets "ok" or what went wrong.
func bring_back(g: Game, e: Dictionary, done: Callable) -> void:
	if is_playing.call():
		done.call("busy")
		return
	_stop()
	while _busy:
		await get_tree().process_frame
	_busy = true
	if g.system == "ps2":
		await _trip.finish_cards()
		await _trip.note_deleted(library.of("ps2"))
	var j := SaveTrip.Job.new()
	j.id = SaveNotes.id_of(g)
	if not notes.of(j.id).placing.is_empty():
		await _trip.finish(j.id)
		if not notes.of(j.id).placing.is_empty():
			# Going back now would run over the one that waits.
			_busy = false
			done.call("held")
			return
	j.game = g
	j.choice = RomPlayer.choice_for(g, library)
	j.note = notes.of(j.id)
	j.note.key = g.key()
	j.here = await SaveTrip.on_worker(SaveUnit.read.bind(g.system, g.path, g.key(), j.choice, true))
	var files: Dictionary = await SaveTrip.on_worker(SaveShelf.files_of.bind(e))
	var how := j.here.why if j.here.why != "" else "broken"
	var state_ := {"file": e.dir + "/state", "md5": e.state, "disc": e.disc} if e.state != "" and e.choice == j.choice else {}
	if j.here.why == "" and e.save == "" and state_.is_empty():
		# Then there is nothing to put back, only the one here would go.
		how = "other_core"
	elif j.here.why == "" and not (files.is_empty() and e.save != ""):
		how = await _trip.put(j, files, state_, {}, e.dir)
	_busy = false
	changed.emit()
	done.call("ok" if how == "fetched" else how)
	if how == "fetched":
		send_waiting()
