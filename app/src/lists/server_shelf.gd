class_name ServerShelf
extends GameShelf
## Every game on the player's RomM server that Uchii can use, by system,
## whether it is on this device or not.

const AWAY := "away"
const HERE := "here"

var _romm: RommLibrary
var _roms: RomLibrary
var _download: RommDownload
var _all: Array[Game] = []
var _by := {}
var _is_ready := false
## What the list was made from, and what the one on its way is made from.
var _from := []
var _coming := []
## `{ number: the same game on this device }`
var _local := {}


func _init(romm: RommLibrary, roms: RomLibrary, download: RommDownload) -> void:
	id = "server"
	title = "Games on your server"
	_romm = romm
	_roms = roms
	_download = download


func is_ready() -> bool:
	return _is_ready


## Thousands of games are put in order on a worker. Until then the list from
## before stays.
func reload() -> void:
	var by_key := {}
	for g in _roms.roms:
		by_key[g.key()] = g
	_local = {}
	var here := _romm.all_here()
	for number: int in here:
		if by_key.has(here[number]):
			_local[number] = by_key[here[number]]
	var now := _romm.parts()
	if _is_made_of(_from, now) or _is_made_of(_coming, now):
		return
	_coming = now
	WorkerThreadPool.add_task(ServerShelf._sort.bind(get_instance_id(), now))


static func _is_made_of(a: Array, b: Array) -> bool:
	return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return is_same(a[i], b[i]))


static func _sort(shelf: int, parts: Array) -> void:
	var made := RommLibrary.whole(parts)
	for g: RommGame in made[0]:
		g.fits()
	_hand.call_deferred(shelf, parts, made)


static func _hand(shelf: int, parts: Array, made: Array) -> void:
	var s := instance_from_id(shelf) as ServerShelf
	if s and _is_made_of(s._coming, parts):
		s._from = parts
		s._coming = []
		s._all = made[0]
		s._by = made[1]
		s._is_ready = true
		s.changed.emit()


func groups() -> Array[Group]:
	var sizes := {}
	for system: String in _by:
		sizes[system] = _by[system].size()
	return by_system(_all.size(), sizes)


func games(group: String) -> Array[Game]:
	return _all if group == ALL else _by.get(group, [] as Array[Game])


func kinds() -> Array:
	return [[AWAY, "Not here"], [HERE, "Here"]]


func passes(g: Game, filter: String) -> bool:
	return filter == EVERY or _download.is_here(g) == (filter == HERE)


func has_sizes() -> bool:
	return true


func size_of(g: Game) -> int:
	return (g as RommGame).size


## The same game on this device, or null.
func local(g: Game) -> Game:
	return _local.get((g as RommGame).number)


func row(g: Game, group: String) -> ListRow:
	var there := g as RommGame
	var here := local(g)
	var r := ListRow.new()
	r.title = g.title
	r.game = here if here and GameFacts.has_cover(here) else g
	r.system = g.system
	r.progress = _download.progress_of(g)
	var state := "Here"
	if _download.is_here(there):
		r.marks = ["check-circle"]
	elif r.progress >= 0.0:
		var is_now := _download.current().name_there == there.name_there and _download.current().system == there.system
		state = "Waits for your server" if _download.is_stuck() else "On its way" if is_now else "Waits for its turn"
		r.value = "%d%%" % int(r.progress * 100) if is_now else ""
	else:
		state = "Not here"
		r.marks = ["cloud"]
	if not there.fits():
		r.note = "Cannot be played"
	r.below = GameFacts.commas([RomSystems.ALL[g.system].short if group == ALL else "", RommWords.size(there.size), state.to_lower()])
	r.says = GameFacts.sentences([there.name_there, "%d files" % there.files.size() if there.files.size() > 1 else "", _state_words(there, here, r)])
	return r


func _state_words(g: RommGame, here: Game, r: ListRow) -> String:
	if here:
		return "It is on this device too. " + GameFacts.played(here)
	if _download.is_here(g):
		return "It has just arrived"
	if not g.fits():
		return RommWords.NOT_FOR_US
	if r.progress >= 0.0:
		return "Open it to stop the download"
	return "Open it to download it"


func about(_group: String) -> String:
	return summary(_romm)


## How many there are, and what is left out and why.
static func summary(l: RommLibrary) -> String:
	var no: Dictionary = l.left_out()
	var out := ["%s, %s" % [count(l.count()), "%d of them on this device" % l.count_here() if l.count_here() > 0 else "none of them on this device yet"]]
	if no.systems > 0:
		out.append("Left out: %s from %s Uchii does not have" % [count(no.games) if no.games > 0 else "games", "a system" if no.systems == 1 else "%d systems" % no.systems])
	if no.names > 0:
		out.append("%s a name it cannot use" % ("1 game has" if no.names == 1 else "%d games have" % no.names))
	return GameFacts.sentences(out)


func nothing(group: String, filter: String, text: String) -> String:
	if not _is_ready:
		return "One moment"
	if text == "" and _all.is_empty():
		return RommWords.long(_romm.state) if _romm.state not in ["", "ok", "stopped"] else "No games on your server that Uchii can use yet"
	if text == "" and filter == AWAY:
		return "All of these are on this device"
	if text == "" and filter == HERE:
		return "None of these are on this device yet"
	return super(group, filter, text)
