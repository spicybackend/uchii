class_name SavedShelf
extends GameShelf
## What the player's games have saved, by system: on this device, on their RomM
## server, or both, and how the two stand. Looking changes nothing. SavesHere
## reads what is here, SavesAsk asks the server, SaveStanding compares, and none
## of them can do more than that.

## Something else is known about this game.
signal seen_anew(g: Game)

## Seconds after which a system that is opened again is asked about once more,
## and one game.
const FRESH := 5 * 60
const FRESH_GAME := 10
## Seconds between two looks whether a game runs.
const BEAT := 1.0
## Seconds between two times that answers change the list.
const CALM := 0.15
## Milliseconds of one frame for comparing.
const SHARE := 5
const TOGETHER := "%s keeps the saves of these games together, so Uchii cannot tell which game has one."


## A game with something saved.
class Entry:
	var game: Game
	## Its file on the server, 0 when it is not there.
	var file := 0
	var here := SavesHere.One.new()
	## MD5 of the state that counts, once it is known.
	var state := ""
	var is_marked := false
	var choice := ""
	## Why its save is not kept on the server, see SavesMenus.WHY, or "".
	var why := ""
	var note := {}
	## One of SaveStanding, and how to say it.
	var how := ""
	var words := ""
	var snap: SaveSnap
	## Another kind of emulator made that one.
	var is_other := false
	var answer: SavesAsk.Answer


var ask := SavesAsk.new()

var _roms: RomLibrary
var _romm: RommLibrary
var _saves: RommSaves
var _look := SavesHere.new()
var _clock := Timer.new()
var _soon := Timer.new()
## What the look was made from, and what the one on its way is made from.
var _from := []
var _coming := []
var _is_ready := false
var _is_playing := false
var _found := {"here": {}, "ids": {}, "together": {}, "files": {}, "away": []}
## `{ key: MD5 }`, see Entry.state.
var _states := {}
## `{ key: Entry }`
var _entries := {}
## `{ key: game }` of all that could have a save, and `{ file: [game] }`.
var _games := {}
var _owners := {}
var _all: Array[Game] = []
var _by := {}
var _group := ALL
## What SaveNotes said about each game the last time, as a number.
var _noted := {}
## Keys of the games to compare, and what comes after that.
var _queue := []
var _then := Callable()
## The next look is needed, whatever `_from` says.
var _is_old := false


## `host` keeps what has to be in the tree, until `closed`.
func _init(roms: RomLibrary, romm: RommLibrary, saves: RommSaves, host: Node) -> void:
	id = "saves"
	title = "Your saves"
	_roms = roms
	_romm = romm
	_saves = saves
	_clock.wait_time = BEAT
	_clock.timeout.connect(_beat)
	_clock.autostart = true
	ask.add_child(_clock)
	_soon.wait_time = CALM
	_soon.one_shot = true
	_soon.timeout.connect(_arrange)
	ask.add_child(_soon)
	host.add_child(ask)
	ask.answered.connect(_answered)
	ask.ended.connect(changed.emit)
	_look.told.connect(_took)
	_look.marked.connect(_marked)
	_noted = _hashes()
	saves.changed.connect(_notes_changed)
	romm.changed.connect(reload)
	romm.settled.connect(reload)


func closed() -> void:
	_look.stop()
	ask.stop()
	if ask.get_tree().process_frame.is_connected(_weigh_some):
		ask.get_tree().process_frame.disconnect(_weigh_some)
	ask.queue_free()
	_saves.changed.disconnect(_notes_changed)
	_romm.changed.disconnect(reload)
	_romm.settled.disconnect(reload)


# ---- looking


## Uchii keeps saves on the server.
func with_server() -> bool:
	return _saves.is_on()


func is_ready() -> bool:
	return _is_ready


func reload() -> void:
	_is_playing = _saves.is_playing.call()
	if _is_playing:
		return
	var now: Array = [_roms.roms] + (_romm.parts() if with_server() else [])
	if not _is_old and (_is_made_of(_from, now) or _is_made_of(_coming, now)):
		return
	_is_old = false
	_coming = now
	_look.look(_roms.roms, now.slice(1))


static func _is_made_of(a: Array, b: Array) -> bool:
	return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return is_same(a[i], b[i]))


## Nothing is read or asked while a game runs, and all of it anew after that.
func _beat() -> void:
	var now: bool = _saves.is_playing.call()
	if now and not _is_playing:
		_is_playing = true
		_look.stop()
		ask.stop()
		_coming = []
		changed.emit()
	elif _is_playing and not now:
		_is_old = true
		reload()


func _took(found: Dictionary) -> void:
	_found = found
	_from = _coming
	_coming = []
	_games.clear()
	_owners.clear()
	for g: Game in _from[0]:
		_games[g.key()] = g
		if found.files.has(g.key()):
			_owners.get_or_add(found.files[g.key()], []).append(g)
	for one: Array in found.away:
		_games[one[0].key()] = one[0]
		_owners.get_or_add(one[1], []).append(one[0])
	_states.clear()
	var keys := {}
	for key: String in _entries.keys():
		# What was in the list stays until it is compared again.
		if _games.has(key):
			keys[key] = true
		else:
			_entries.erase(key)
	for key: String in found.here:
		keys[key] = true
	if with_server():
		var noted := _saves.notes.all()
		for id_: String in noted:
			if noted[id_].id > 0 and found.ids.has(id_):
				keys[found.ids[id_]] = true
		for file: int in ask.answers:
			for g: Game in _owners.get(file, []):
				keys[g.key()] = true
	_weigh_all(keys.keys(), func() -> void:
		_is_ready = true
		_arrange()
		_mark_states()
		_ask_group())


## The states take longest, as each is read whole. So they come after the rest.
func _mark_states() -> void:
	var some := []
	for key: String in _entries:
		var e: Entry = _entries[key]
		if with_server() and not e.is_marked and e.choice != "":
			some.append([e.game, e.choice])
	if not some.is_empty():
		_look.mark(some)


func _marked(states: Dictionary) -> void:
	_states.merge(states, true)
	_weigh_all(states.keys(), _arrange)


func _hashes() -> Dictionary:
	var all := _saves.notes.all()
	var out := {}
	for id_: String in all:
		out[id_] = all[id_].hash()
	return out


## A round is over, the player chose something, or a setting changed.
func _notes_changed() -> void:
	var was := _noted
	_noted = _hashes()
	var is_new := false
	for id_: String in _noted:
		if _noted[id_] != was.get(id_):
			# What the server said is from before that, and so may be what is on
			# its way.
			is_new = true
			ask.answers.erase(_found.files.get(_found.ids.get(id_, ""), 0))
	if is_new:
		ask.stop()
	if not with_server():
		ask.stop()
		ask.answers.clear()
	_is_old = true
	reload()


# ---- the server


func can_ask() -> bool:
	return _saves.is_ready() and not _is_playing


## What the player looks at is asked about before the rest.
func opened(group: String) -> void:
	_group = group
	_ask_group()


## The games that are known to have something come first.
func _ask_group() -> void:
	if not _is_ready or not can_ask():
		return
	var known := []
	var rest := []
	var now := Time.get_unix_time_from_system()
	for file: int in _owners:
		var g: Game = _owners[file][0]
		var a: SavesAsk.Answer = ask.answers.get(file)
		if (_group == ALL or g.system == _group) and (a == null or a.how != "ok" or now - a.at > FRESH):
			(known if _entries.has(g.key()) else rest).append(file)
	ask.want(known + rest)


## The player opened this one: it is asked about again, unless that has just
## been done.
func look_at(g: Game) -> void:
	var e := entry(g)
	if e and e.file > 0 and can_ask() and (e.answer == null or Time.get_unix_time_from_system() - e.answer.at > FRESH_GAME):
		ask.want([e.file])


func _answered(files: Array) -> void:
	for file: int in files:
		for g: Game in _owners.get(file, []):
			_weigh(g)
	if _soon.is_stopped():
		_soon.start()


# ---- comparing


## The list of the server is there, so it can be said what is not on it.
func _knows_games() -> bool:
	return _romm.is_settled() and (_romm.count() > 0 or _romm.state == "ok")


## Compares all of them, some in each frame, and calls `then` after the last.
func _weigh_all(keys: Array, then: Callable) -> void:
	_queue = keys
	_then = then
	_weigh_some()


func _weigh_some() -> void:
	var end := Time.get_ticks_msec() + SHARE
	while not _queue.is_empty() and Time.get_ticks_msec() < end:
		var key: String = _queue.pop_back()
		if _games.has(key):
			_weigh(_games[key])
	if _queue.is_empty():
		_then.call()
	elif not ask.get_tree().process_frame.is_connected(_weigh_some):
		ask.get_tree().process_frame.connect(_weigh_some, CONNECT_ONE_SHOT)


## Works out how `g` stands, and whether it belongs in the list.
func _weigh(g: Game) -> void:
	var key := g.key()
	var e := Entry.new()
	e.game = g
	e.here = _found.here.get(key, e.here)
	var has_here := e.here.is_any()
	if with_server():
		_compare(e)
		if e.how == SaveStanding.NONE and has_here:
			_say(e, SaveStanding.HERE)
	if has_here or e.how != SaveStanding.NONE:
		_entries[key] = e
	else:
		_entries.erase(key)
	seen_anew.emit(g)


static func _say(e: Entry, how: String) -> void:
	e.how = how
	e.words = SaveStanding.NAMES.get(how, "")


func _compare(e: Entry) -> void:
	var g := e.game
	var is_away := g is RommGame
	e.file = _file_of(g)
	e.answer = ask.answers.get(e.file)
	e.note = _saves.notes.of(SaveNotes.id_of(g)) if not is_away else SaveNotes.EMPTY
	var is_told := e.answer != null and e.answer.how == "ok"
	if not is_away:
		e.choice = choice(g)
		e.why = _saves.why_not(g)
		if e.why == "server" and not _knows_games():
			_say(e, SaveStanding.LATER)
			return
		if e.why == "":
			e.why = e.here.why
	if is_away or e.why != "":
		# Nothing goes to and fro, so there is nothing to compare.
		e.is_marked = true
		e.snap = SaveStanding.newest(e.answer.channels) if is_told else null
		_say(e, SaveStanding.NOT_KEPT if e.here.is_any() else SaveStanding.THERE if e.snap else SaveStanding.NONE)
		return
	var states: bool = Prefs.read(RommSaves.STATES)
	if not states or (e.here.closed_at == 0 and e.here.slots.is_empty()):
		e.is_marked = true
	elif _states.has(g.key()):
		e.is_marked = true
		e.state = _states[g.key()]
	var here := [e.here.word, e.state]
	if is_told and e.is_marked:
		var got := SaveStanding.live(e.note, here, e.answer.channels, g.system, e.choice.trim_prefix("ra:"), states, e.here.card_file)
		e.snap = got[1]
		e.is_other = got[2]
		# No save of its own here, but a place or a slot.
		_say(e, SaveStanding.NEWER_THERE if got[0] == SaveStanding.THERE and e.here.is_any() and not e.is_other else got[0])
	elif e.here.is_any() or e.note.id > 0:
		var got := SaveStanding.remembered(e.note, here)
		e.how = got[0]
		e.words = got[1]


func _file_of(g: Game) -> int:
	return SaveTrip.main_file(g) if g is RommGame else _found.files.get(g.key(), 0)


func _arrange() -> void:
	var all: Array[Game] = []
	for key: String in _entries:
		all.append(_entries[key].game)
	RomLibrary.sort(all)
	if _all != all:
		_all = all
		_by = {}
		for g in all:
			if not _by.has(g.system):
				_by[g.system] = [] as Array[Game]
			_by[g.system].append(g)
	changed.emit()


## How `g` is started, see Emulators.
func choice(g: Game) -> String:
	return RomPlayer.choice_for(g, _roms)


## What is known about `g`, or null when it has nothing any more.
func entry(g: Game) -> Entry:
	return _entries.get(g.key())


# ---- for the page


## Also the systems with saves that nobody can tell apart, or they would seem to
## have none.
func groups() -> Array[Group]:
	var out: Array[Group] = [Group.new(ALL, "All", "circles-four", _all.size())]
	for system: String in RomSystems.ALL:
		if _by.has(system) or _found.together.has(system):
			out.append(Group.new(system, RomSystems.name_of(system), "", games(system).size() if _by.has(system) else Group.UNKNOWN, system))
	return out


func games(group: String) -> Array[Game]:
	return _all if group == ALL else _by.get(group, [] as Array[Game])


func kinds() -> Array:
	return SaveStanding.NAMES.keys().map(func(how: String) -> Array: return [how, SaveStanding.NAMES[how]]) if with_server() else []


func passes(g: Game, filter: String) -> bool:
	return filter == EVERY or (_entries.has(g.key()) and _entries[g.key()].how == filter)


func for_all(_shown: int) -> String:
	return "All saves" if with_server() else ""


func row(g: Game, group: String) -> ListRow:
	var r := ListRow.new()
	r.title = g.title
	r.game = g
	r.system = g.system
	var e := entry(g)
	if e == null:
		return r
	var when := saved(e)
	r.below = GameFacts.commas([RomSystems.ALL[g.system].short if group == ALL else "", when])
	r.note = e.words
	if SaveStanding.ICONS.get(e.how, "") != "":
		r.marks = [SaveStanding.ICONS[e.how]]
	r.says = GameFacts.sentences([e.words if with_server() else when, why(e), "Uchii kept your place when you closed it" if e.here.closed_at > 0 else ""])
	return r


## When a game was saved last, wherever that was.
static func saved(e: Entry) -> String:
	var there := SaveStanding.made(e.snap, e.answer) if e.snap else 0
	if there > e.here.at and e.how in [SaveStanding.NEWER_THERE, SaveStanding.ASK]:
		return "Saved %s on %s" % [ago(there), SaveStanding.by(e.snap)]
	if e.here.size > 0:
		# One that was fetched has the time of that here.
		var is_fetched := e.how == SaveStanding.SAME and there > 0 and SaveStanding.by(e.snap) != "this device"
		return "Saved " + ago(mini(e.here.at, there) if is_fetched else e.here.at)
	if e.snap:
		return "Saved %son %s" % [ago(there) + " " if there > 0 else "", SaveStanding.by(e.snap)]
	if e.here.closed_at > 0:
		return "Place kept " + ago(e.here.closed_at)
	if not e.here.slots.is_empty():
		return "State saved " + ago(e.here.newest_slot()[1])
	return "Only earlier saves" if e.here.earlier > 0 else ""


## How long ago, for the middle of a sentence.
static func ago(then: int) -> String:
	var out := InGame.ago(then, int(Time.get_unix_time_from_system()))
	return out.left(1).to_lower() + out.substr(1)


## What it means for the player that a save stands as it does.
func why(e: Entry) -> String:
	if not with_server():
		return ""
	match e.how:
		SaveStanding.NOT_KEPT:
			return SavesMenus.WHY.get(e.why, "")
		SaveStanding.ASK:
			return SavesMenus.two(e.note.ask) + " Nothing is replaced until you choose." if not e.note.ask.is_empty() else "You played on both. Uchii asks which one you want before the game starts."
		SaveStanding.WAITS:
			return "It goes to your server when that can be reached."
		SaveStanding.NEWER_THERE:
			if e.snap and Prefs.read(RommSaves.STATES) and e.snap.has_other_form() and SaveJudge.same(e.here.word, e.snap.save()):
				return SavesMenus.WHY.other_form
			return "Uchii fetches it before the game starts."
		SaveStanding.NEWER_HERE:
			return "It goes to your server after you play."
		SaveStanding.HERE:
			if e.is_other:
				return "The one on your server is from another kind of emulator, so Uchii leaves that alone."
			if e.answer and e.note.id > 0:
				return "Your server does not have it any more. The one here stays."
			return "It goes to your server after you play." if e.here.size > 0 else ""
		SaveStanding.THERE:
			if e.game is RommGame:
				return "The game itself is not on this device."
			if e.is_other:
				return "It is from another kind of emulator, so Uchii leaves it alone."
			return SavesMenus.WHY.get(e.why, "") if e.why != "" else "Uchii fetches it before the game starts."
	return ""


## The games of `system` keep their saves where nobody can tell them apart.
func together(system: String) -> String:
	var all := _roms.of(system)
	var with := Emulators.name_of(choice(all[0])) if not all.is_empty() else ""
	return TOGETHER % (with if with != "" else "The emulator")


func about(group: String) -> String:
	if _is_playing:
		return "Uchii looks at your saves again after the game."
	var is_together: bool = _found.together.has(group)
	if is_together and games(group).is_empty():
		# The place of the list says why it is empty.
		return "What is saved here stays on this device."
	var out := [together(group) if is_together else server_words() if with_server() else "What your games saved on this device. This list only shows it, and changes nothing."]
	if not is_together:
		out.append(_own_settings())
	if group == ALL and not _found.together.is_empty():
		out.append("Not in the list, as their games keep saves together: " + ", ".join(_found.together.keys().map(func(s: String) -> String: return RomSystems.ALL[s].short)))
	return GameFacts.sentences(out)


## What Uchii knows about the server now.
func server_words() -> String:
	if _saves.state == "old":
		return SavesMenus.NEEDS
	if Accounts.is_refused("romm"):
		return RommWords.LONG.refused
	if not _saves.has_right():
		return RommWords.SAVES_AGAIN
	if ask.problem != "":
		return RommWords.long(ask.problem) + " The list shows what Uchii knew before that."
	if ask.is_busy():
		return "Asking your server which saves it has."
	return "This list only shows how your saves stand, and changes nothing." if not ask.answers.is_empty() else "Your server was not asked yet."


func _own_settings() -> String:
	var with := ["retroarch", "pcsx2"].filter(func(id_: String) -> bool: return _roms.installed.has(id_) and not Emulators.uses_ours(id_) and (id_ != "pcsx2" or not _roms.of("ps2").is_empty()))
	return GameFacts.sentences(with.map(func(id_: String) -> String: return "%s uses your own settings, so Uchii does not know where its saves are" % Emulators.name_of(id_)))


func nothing(group: String, filter: String, text: String) -> String:
	if _is_playing and _all.is_empty():
		return "Not while a game runs"
	if not _is_ready:
		return "One moment"
	if text != "":
		return super(group, filter, text)
	if filter != EVERY:
		return "No game here is under “%s”" % name_of(filter)
	if _found.together.has(group):
		return together(group)
	if with_server() and (ask.is_busy() or ask.problem != "" or not _saves.is_ready()):
		return "Nothing on this device. " + server_words()
	return GameFacts.sentences(["No saves yet" if with_server() else "No saves on this device yet", _own_settings()])
