class_name SaveTrip
extends RefCounted
## What is done about the save of one game: looks at both sides, asks SaveJudge,
## and sends, fetches or puts the question down. RommSaves decides when.

## For the starting screen.
signal says(text: String)

const COMING := "user://romm/coming"
## The player deleted the save here, and the one on the server stays there.
const ONLY_THERE := "only_there"

var api: RommSavesApi
var notes: SaveNotes
var library: RomLibrary
## Goes up when what goes on is not wanted any more.
var turn := 0
## The turn in which what goes on now began, see `begin`.
var _from := 0
## Something is getting its place, which is done to the end.
var is_placing := false
## `{ [MD5 of a memory card on the server, game]: what that game has on it }` of
## those without a name of ours. A whole card can be there for many games.
var _cards := {}


class Later:
	signal done
	var got := []

	func tell(what: Variant) -> void:
		got = [what]
		done.emit()


class Job:
	var id := ""
	var game: Game
	var twin: RommGame
	var file := 0
	var choice := ""
	var core := ""
	var states := false
	var note := {}
	var here: SaveUnit.Here
	## Its state was too large and stays here.
	var is_cut := false
	## The state there is from another version of PCSX2, so at most the save came.
	## Only told once.
	var is_other_form := false


func _init(api_: RommSavesApi, notes_: SaveNotes) -> void:
	api = api_
	notes = notes_


## Whatever goes on ends soon.
func stop() -> void:
	turn += 1
	api.stop()


## What is done from here on is for the server there is now.
func begin() -> void:
	_from = turn


## It is not wanted any more, maybe as there is another server. Ask after every
## wait, before something is done that counts.
func is_over() -> bool:
	return turn != _from


func job_for(g: Game, twin: RommGame, choice: String) -> Job:
	var j := Job.new()
	j.id = SaveNotes.id_of(g)
	j.game = g
	j.twin = twin
	j.file = main_file(j.twin)
	j.choice = choice
	j.core = choice.trim_prefix("ra:")
	j.states = Prefs.read(RommSaves.STATES)
	j.note = notes.of(j.id)
	j.note.key = g.key()
	j.note.name = j.twin.name_there
	return j


## The one of its files that its saves belong to, as RomM chooses it too: what
## an emulator opens, else the first by name.
static func main_file(g: RommGame) -> int:
	var all := g.files.duplicate()
	all.sort_custom(func(a: Array, b: Array) -> bool: return String(a[1]).get_file().to_lower() < String(b[1]).get_file().to_lower())
	for f: Array in all:
		if String(f[1]).get_extension().to_lower() in ["m3u", "cue", "gdi", "ccd", "toc"]:
			return f[0]
	return all[0][0]


# ---- one game


## Does what there is to do. `mode`: "start" before a game, "end" after one,
## "look" at all of them, "choose" with the player's `answer`. Gives "same",
## "sent", "fetched", "later" when it is sent after the game, "newer" when it is
## fetched before the next start, "ask", ONLY_THERE, or what went wrong.
func settle(job: Job, mode: String, answer: String) -> String:
	if job.game.system == "ps2":
		is_placing = true
		var is_there := await finish_cards()
		is_placing = false
		job.note = notes.of(job.id).merged({"key": job.note.key, "name": job.note.name}, true)
		if not is_there:
			return Ps2Saves.AWAY
	if not job.note.placing.is_empty():
		# The last one could not get its place. Until it has, nobody can say
		# what is here.
		is_placing = true
		await finish(job.id)
		is_placing = false
		job.note = notes.of(job.id).merged({"key": job.note.key, "name": job.note.name}, true)
		if not job.note.placing.is_empty():
			return "inuse"
	var note := job.note
	var cards: Ps2Saves = null
	if job.game.system == "ps2":
		await on_worker(Pcsx2State.look_for_form)
		cards = await on_worker(Ps2Saves.open)
		# The save that comes now, or the game that starts, can take the place
		# where the card still says what was deleted. So this is the time to look
		# at all of them.
		await note_deleted(library.of("ps2"), cards)
		note.gone = notes.of(job.id).gone
	job.here = await on_worker(SaveUnit.read.bind(job.game.system, job.game.path, job.game.key(), job.choice, job.states, cards))
	note.why = job.here.why
	if note.why != "":
		notes.keep(job.id, note)
		return note.why
	if job.game.system == "ps2" and await on_worker(Ps2Saves.is_running):
		# What is on the card can change any moment.
		note.waits = true
		notes.keep(job.id, note)
		return "inuse"
	var got := await hear(api.channels.bind([job.file]))
	if is_over():
		return "stopped"
	if got[0] != "ok":
		return got[0]
	var chosen := SaveChannel.pick(got[1], note.channel, job.game.system, job.core)
	var c: SaveChannel = chosen.channel
	var there := c.now if c else null
	if there and there.is_unread():
		know(there, note, c.id)
	if there and there.is_unread():
		# Otherwise the same save would look like another one.
		var key := [there.save_hash, job.id]
		if not _cards.has(key):
			var card := await _stage_save(job, there)
			if card[0] != "ok":
				return card[0]
			_cards[key] = SaveUnit.mark(card[1])
		there.word = _cards[key]
	var there_is := marks(there, job) if there else []
	if there and not note.tried.is_empty() and SaveJudge.are_same(note.tried, there_is):
		# Ours had arrived, only its answer had not.
		_agree(job, c.id, there.id, note.tried)
	var here := [job.here.save, job.here.state]
	match judge(note, here, job.here.card_file, c, there_is, job):
		SaveJudge.NOTHING:
			note.waits = false
			note.ask = {}
			_note_card(job)
			notes.keep(job.id, note)
			return "same"
		SaveJudge.SAME:
			_agree(job, c.id, there.id, here)
			return "same"
		SaveJudge.SEND:
			note.ask = {}
			if mode == "start":
				notes.keep(job.id, note)
				return "later"
			return await _send(job, c, chosen.is_beside, there, there.id if there else 0)
		SaveJudge.FETCH:
			note.ask = {}
			if mode == "end":
				note.waits = false
				notes.keep(job.id, note)
				return "newer"
			if mode == "look" and note.gone:
				# The card can be full. It still comes when that game starts.
				note.waits = false
				notes.keep(job.id, note)
				return ONLY_THERE
			return await _fetch(job, c, there)
	return await _both(job, c, there, mode, answer)


## What to do, by the rules of SaveJudge. `card`: the one `here` is on.
## `there_is`: see `marks`.
static func judge(note: Dictionary, here: Array, card: String, c: SaveChannel, there_is: Array, job: Job) -> int:
	var there := c.now if c else null
	# Another channel, or states that were not looked at before: as if it was
	# the first time.
	var was: Array = note.was if c == null or note.channel == c.id else []
	if job.states and not note.states and there and there_is[1] != "":
		was = []
	elif not was.is_empty() and not (job.states and note.states):
		was = [was[0], ""]
	if (is_other_card(note, card) or note.gone) and not was.is_empty() and was[0] != here[0]:
		# The player did not go on from there. It can be one from years ago, or
		# begun anew.
		was = []
	var has_moved: bool = there != null and there.id != note.id
	if there and has_odd_place(there, job) and SaveJudge.same(here[0], there_is[0]):
		# We never had that place, so one from here must not go on top of it
		# without a question, however often we look.
		has_moved = has_moved or was.is_empty() or was[1] != there_is[1]
	var how := SaveJudge.judge(here, was, there_is, has_moved)
	# An open question about what is there now waits for its answer, whatever
	# the player does here meanwhile. Only if both are the same it is none, and
	# without states nobody can say that of the places.
	var is_open: bool = there != null and not note.ask.is_empty() and RommApi.whole(note.ask.get("id")) == there.id
	if is_open and here != ["", ""] and (how != SaveJudge.SAME or (note.ask.get("states") == true and not job.states)):
		return SaveJudge.ASK
	return how


## The save is not on the memory card it was on when it was noted.
static func is_other_card(note: Dictionary, card: String) -> bool:
	return note.card != "" and card != "" and note.card != card


func _note_card(job: Job) -> void:
	if job.here.card_file != "" and not job.note.was.is_empty() and job.note.was[0] == job.here.save:
		job.note.card = job.here.card_file
		job.note.gone = false


## Notes which of these games have lost their save because the player deleted it.
## It has to come before anything is put on a card.
func note_deleted(games: Array, cards: Ps2Saves = null) -> void:
	var some := []
	for g: Game in games:
		if not notes.has(SaveNotes.id_of(g)):
			continue
		var note := notes.of(SaveNotes.id_of(g))
		if not note.gone and not note.was.is_empty() and note.was[0] != "":
			some.append([SaveNotes.id_of(g), g.path, note.card])
	if some.is_empty():
		return
	var found: Array = await on_worker(func() -> Array:
		var now := cards if cards else Ps2Saves.open()
		var out := some.filter(func(one: Array) -> bool: return now.is_deleted(one[1], one[2]))
		# Some games delete their save and make it again each time.
		return out if not out.is_empty() and not Ps2Saves.is_running() else [])
	for one: Array in found:
		notes.keep(one[0], notes.of(one[0]).merged({"gone": true}, true))


## Both went on. Without an answer the one here goes beside the other, so that
## it is safe there too, and the player is asked later.
func _both(job: Job, c: SaveChannel, there: SaveSnap, mode: String, answer: String) -> String:
	var note := job.note
	# The one there is what we had last, only its state is new to us. With its
	# number ours would take its place.
	var before: int = note.id if note.channel == c.id and note.id != there.id else 0
	var is_there: bool = not note.branch.is_empty() and [note.branch[1], note.branch[2]] == [job.here.save, job.here.state]
	if answer == "here":
		var got := await _stage(job, there)
		if got[0] != "ok":
			return got[0]
		if not await on_worker(SaveShelf.keep.bind(job.game.system, SaveUnit.stem(job.game.path), got[1], got[2], SaveStanding.by(there), there.at)):
			return "full"
		var pinned := await hear(api.pin.bind(there.id))
		if pinned[0] != "ok":
			return pinned[0]
		return await _send(job, c, false, there, there.id)
	_ask_about(note, there, job)
	if answer == "there":
		if not is_there:
			var how := await _send(job, c, false, null, before)
			if how != "ask":
				# Not safe there yet, so nothing here is touched.
				return how if how != "sent" else "ask"
		return await _fetch(job, c, there)
	notes.keep(job.id, note)
	if mode == "start" or is_there:
		note.waits = note.waits and not is_there
		notes.keep(job.id, note)
		# Who was asked already is not told again after every game.
		return "ask" if mode != "end" else "same"
	return await _send(job, c, false, null, before)


func _ask_about(note: Dictionary, there: SaveSnap, job: Job) -> void:
	note.ask = {"id": there.id, "by": SaveStanding.by(there), "ago": maxi(0, api.now_there - there.at) if api.now_there > 0 and there.at > 0 else -1, "asked": int(Time.get_unix_time_from_system()), "here": job.here.at, "why": "card" if is_other_card(note, job.here.card_file) else "form" if has_odd_place(there, job) else "", "states": job.states}


## Both sides are the same now.
func _agree(job: Job, channel: String, id: int, was: Array) -> void:
	job.note.merge({"channel": channel, "id": id, "was": was, "tried": [], "branch": [], "waits": false, "ask": {}, "gone": false, "states": job.states}, true)
	_note_card(job)
	notes.keep(job.id, job.note)


## A card we had last is the one that was noted then.
static func know(there: SaveSnap, note: Dictionary, channel: String) -> void:
	if note.channel == channel and note.id == there.id and not note.was.is_empty():
		there.word = note.was[0]


## `[save, state]` of what is there. A place that cannot be used here counts too,
## or it would look as if the server had none, and ours would go on top of it.
static func marks(s: SaveSnap, job: Job) -> Array:
	var state_ := s.state_for(job.core) if job.states else []
	if has_odd_place(s, job):
		state_ = s.states[Pcsx2State.ID][SaveSnap.SLOT]
	return [s.save() if s.save_id > 0 else "", state_[3] if not state_.is_empty() else ""]


static func has_odd_place(s: SaveSnap, job: Job) -> bool:
	return job.states and job.core == Pcsx2State.ID and s.has_other_form()


## `expected`: the snapshot ours was built on, 0 for none. If the server has
## another by now it puts ours beside that. `on` is that snapshot itself when
## it is known: then its other states are taken along.
func _send(job: Job, c: SaveChannel, is_beside: bool, on: SaveSnap, expected: int) -> String:
	var note := job.note
	if c == null:
		var made := await hear(api.new_channel.bind(job.file, SaveChannel.OURS if is_beside else SaveChannel.USUAL))
		if made[0] != "ok":
			return made[0]
		# Another device may have made one in the same moment.
		var all := await hear(api.channels.bind([job.file]))
		if is_over() or all[0] != "ok":
			return all[0] if not is_over() else "stopped"
		c = SaveChannel.pick(all[1], made[1].id, job.game.system, job.core).channel
		if c == null or c.now != null:
			# It has something already. The next look decides about that.
			return "offline"
	var stem := SaveUnit.stem(job.game.path)
	var parts: Array = await on_worker(SaveTrip._pack.bind(job.here, SavePlace.state_of(job.here, job.choice), stem, job.core))
	if parts.is_empty():
		return "stopped"
	var is_ps2 := job.game.system == "ps2"
	var build: String = await on_worker(Pcsx2State.version if is_ps2 else SaveTrip._build_of.bind(RetroArchSetup.find_core(job.core, library.installed.retroarch.kind == "flatpak")))
	if is_over():
		return "stopped"
	var manifest := {"rom_file_id": job.file, "channel_id": c.id, "expected_current_id": expected if expected > 0 else null, "save": null, "emulator": "retroarch", "core": job.core, "core_version": build}
	if is_ps2:
		manifest.merge({"emulator": Pcsx2State.ID, "emulator_version": build, "core": null, "core_version": null}, true)
	if parts[0][0] == "save":
		manifest.save = {"hash": parts[0][3], "shape": parts[0][4], "format": "native"}
	if job.here.state != "":
		var slots := {}
		for slot: String in on.states.get(job.core, {}) if on else {}:
			slots[slot] = on.states[job.core][slot][3]
		slots[SaveSnap.SLOT] = job.here.state
		manifest.states = {job.core: slots}
	var what := [job.here.save, job.here.state]
	note.tried = what
	note.waits = true
	if not notes.keep(job.id, note):
		return "full"
	var edge := "uchii" + Crypto.new().generate_random_bytes(16).hex_encode()
	var form: PackedByteArray = await on_worker(RommSavesApi.form.bind(manifest, parts, edge))
	var got := await hear(api.push.bind(form, edge))
	if got[0] == "large" and job.here.state != "":
		# Often it is a server in front of RomM that takes only a little. Then
		# at least the save itself has to be safe.
		job.here.state = ""
		job.is_cut = true
		return await _send(job, c, false, on, expected)
	match got[0]:
		"ok":
			_agree(job, c.id, got[1][0].id, what)
			return "sent"
		"clash":
			if got[1][1] == null:
				return "hardcore"
			note.merge({"tried": [], "waits": false, "branch": [got[1][1].id] + what, "pins": note.pins + [got[1][1].id]}, true)
			if got[1][0]:
				_ask_about(note, got[1][0], job)
			notes.keep(job.id, note)
			await pin(job)
			return "ask"
		"missing", "other":
			# About this one, so the others still go.
			got[0] = "denied"
	return got[0] if not is_over() else "stopped"


## For a worker: `[name in the form, file name, bytes, hash, shape]` each. Empty
## when something is not what it was when it was looked at.
static func _pack(here: SaveUnit.Here, state_: Dictionary, stem: String, core: String) -> Array:
	var out := []
	if not here.files.is_empty():
		var p := SaveUnit.pack(here.files, stem, COMING + "/pack.zip")
		if p.is_empty():
			return []
		out.append(["save"] + p)
	if not state_.is_empty():
		var bytes := FileAccess.get_file_as_bytes(state_.file)
		if SaveUnit.md5(bytes) != state_.md5:
			return []
		var name_ := "state:%s:%s" % [core, SaveSnap.SLOT]
		var is_ps2 := core == Pcsx2State.ID
		out.append([name_, SaveUnit.safe(stem) + SaveUnit.tag(here.save) + (Pcsx2State.tag(state_.file, here.disc) + ".p2s" if is_ps2 else ".state"), bytes])
		var shot := Pcsx2State.picture(state_.file) if is_ps2 else PackedByteArray()
		if not shot.is_empty():
			out.append([name_ + ":screenshot", "state.png", shot])
		if SafeFile.is_there(state_.file + ".png"):
			out.append([name_ + ":screenshot", "state.png", FileAccess.get_file_as_bytes(state_.file + ".png")])
	return out


## Cores have no number we could ask for, so this says which file it is.
static func _build_of(file: String) -> String:
	return "build " + FileAccess.get_md5(file).left(12) if file != "" else ""


## Only its save: `[how, files]`.
func _stage_save(job: Job, there: SaveSnap) -> Array:
	var files := {}
	var into := COMING + "/save"
	var got := await hear(api.content.bind("saves", there.save_id, there.save_size, there.save_hash if there.shape == "SINGLE" else "", into))
	if got[0] == "ok":
		var serial: String = await on_worker(Ps2Disc.of.bind(job.game.path)) if job.game.system == "ps2" else ""
		files = await on_worker(SaveUnit.unpack.bind(into, there.save_name, there.shape, there.save_hash, job.game.system, serial))
	if is_over() or got[0] != "ok":
		return [_how(got[0]) if not is_over() else "stopped"]
	if files.is_empty() or not (there.is_unread() or SaveJudge.same(SaveUnit.mark(files), there.save())):
		return ["damaged" if job.game.system != "ps2" else "other_card"]
	return ["ok", files]


## Fetches what `there` has into a folder of its own: `[how, files, state]`, as
## SavePlace wants them.
func _stage(job: Job, there: SaveSnap) -> Array:
	var files := {}
	var state_ := there.state_for(job.core) if job.states else []
	if there.save_id > 0:
		var got := await _stage_save(job, there)
		if got[0] != "ok":
			return got
		files = got[1]
	if state_.is_empty():
		return ["ok", files, {}]
	var at := COMING + "/state"
	var state_got := await hear(api.content.bind("states", state_[0], state_[2], state_[3] if job.choice != Pcsx2State.ID else "", at))
	if is_over() or state_got[0] != "ok":
		return [_how(state_got[0]) if not is_over() else "stopped"]
	DirAccess.remove_absolute(at + ".png")
	if state_[4] > 0:
		var shot := await hear(api.shot.bind(state_[4]))
		if shot[0] == "ok" and shot[1].slice(0, 8).hex_encode() == "89504e470d0a1a0a":
			SafeFile.write(at + ".png", shot[1])
	if is_over():
		return ["stopped"]
	var md5: String = await on_worker(func() -> String: return FileAccess.get_md5(at))
	if await on_worker(SaveState.word.bind(job.choice, at, md5)) != state_[3]:
		return ["damaged"]
	var disc := ""
	if job.choice == Pcsx2State.ID:
		disc = Pcsx2State.tagged(state_[1])[1]
		if not await on_worker(Pcsx2State.is_whole.bind(at)) or disc.get_slice(" ", 0) != await on_worker(Ps2Disc.of.bind(job.game.path)):
			# PCSX2 would load it without a word. Its save is good all the same.
			print("a state from the server does not fit this disc")
			return ["ok", files, {}]
	return ["ok", files, {"file": at, "md5": md5, "slot": -1, "choice": job.choice, "disc": disc}]


## RommFile has words of its own.
static func _how(how: String) -> String:
	return {"stopped": "offline", "changed": "damaged", "wrong": "damaged", "unwritable": "full"}.get(how, how)


func _fetch(job: Job, c: SaveChannel, there: SaveSnap) -> String:
	if has_odd_place(there, job) and SaveJudge.same(job.here.save, there.save()):
		# Only its place is new, and that is of no use here.
		job.is_other_form = job.note.channel != c.id or job.note.id != there.id
		_agree(job, c.id, there.id, [job.here.save, job.here.state])
		return "same"
	says.emit("Getting your save from %s" % SaveStanding.by(there))
	var got := await _stage(job, there)
	if got[0] != "ok":
		return got[0]
	if is_over():
		return "stopped"
	job.is_other_form = has_odd_place(there, job)
	return await put(job, got[1], got[2], {"channel": c.id, "id": there.id, "by": SaveStanding.by(there)})


## From here on it is done to the end. `from` says whose it is, or is empty for
## an earlier save, which counts as something new here. `spare`: see SaveShelf.
func put(job: Job, files: Dictionary, state_: Dictionary, from: Dictionary, spare := "") -> String:
	is_placing = true
	var how: Array = await on_worker(SavePlace.prepare.bind({"system": job.game.system, "path": job.game.path, "key": job.game.key(), "choice": job.choice, "states": job.states or from.is_empty(), "here": [job.here.save, job.here.state], "files": files, "state": state_, "spare": spare}))
	if how[0] == "ok":
		job.note.placing = how[1].merged(from)
		if notes.keep(job.id, job.note):
			how[0] = "ok" if await finish(job.id) else Ps2Saves.AWAY if job.game.system == "ps2" and not await finish_cards() else "full" if job.game.system != "ps2" and notes.of(job.id).placing.is_empty() else "inuse"
			job.note = notes.of(job.id)
			job.note.by = from.get("by", "")
		else:
			SavePlace.give_up(how[1])
			job.note.placing = {}
			# `keep` remembers it also when it cannot write. The next note that
			# fits would say that this one is still getting its place.
			notes.keep(job.id, job.note)
			how[0] = "full"
	is_placing = false
	return "fetched" if how[0] == "ok" else how[0]


## Also at the start of Uchii, when it was ended before that, and before a game
## when a file could not get its place. Then the note stays.
func finish(id: String) -> bool:
	var note := notes.of(id)
	var p: Dictionary = note.placing
	var now: Array = await on_worker(SavePlace.finish.bind(p))
	note.placing = p if now.is_empty() and p.has("then") else {}
	if p.get("channel") is String and now.size() == 2:
		note.merge({"channel": p.channel, "id": RommApi.whole(p.get("id")), "was": now, "tried": [], "branch": [], "waits": false, "ask": {}, "states": p.states}, true)
		if p.get("card") is Dictionary and p.card.get("card") is String:
			note.card = String(p.card.card).get_file()
	else:
		note.waits = true
	note.gone = note.gone and now.size() != 2
	notes.keep(id, note)
	return now.size() == 2


## All games of a PlayStation 2 share the cards. So whatever waits for its place
## on one goes first, whichever game it came with. False while a card is away.
func finish_cards() -> bool:
	for id: String in notes.all().keys():
		if id.begins_with("ps2/") and not notes.of(id).placing.is_empty():
			await finish(id)
	return await on_worker(Ps2Saves.mend)


## Asks the server to keep what must not be cleared away.
func pin(job: Job) -> void:
	for id: int in job.note.pins.duplicate():
		var got := await hear(api.pin.bind(id))
		if got[0] in ["ok", "gone"]:
			job.note.pins.erase(id)
			notes.keep(job.id, job.note)


# ---- waiting for something


static func on_worker(what: Callable) -> Variant:
	var l := Later.new()
	WorkerThreadPool.add_task(func() -> void: l.tell.call_deferred(what.call()))
	await l.done
	return l.got[0]


## Asks with `ask`, a function and its first arguments: `[how, what]`. Each goes
## to the server there is at that moment, so what is over asks nothing.
func hear(ask: Callable) -> Array:
	if is_over():
		return ["stopped", null]
	var l := Later.new()
	Callable(ask.get_object(), ask.get_method()).callv(ask.get_bound_arguments() + [func(how: String, what: Variant) -> void: l.tell([how, what])])
	if l.got.is_empty():
		await l.done
	return l.got[0]
