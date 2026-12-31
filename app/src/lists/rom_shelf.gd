class_name RomShelf
extends GameShelf
## The ROM games on this device, by system.

const NO_COVER := "cover"
const HAS_ACHIEVEMENTS := "achievements"
const NEVER := "never"
const NOT_THERE := "there"
## This list, opened to send games to the server.
const TO_SEND := "to_send"

var _roms: RomLibrary
var _romm: RommLibrary
var _retro: RetroGames
var _facts := RomFacts.new()
var _all: Array[Game] = []
var _by := {}
## `{ key: true }` of those that are on the player's server too.
var _there := {}


func _init(roms: RomLibrary, romm: RommLibrary, retro: RetroGames, to_send := false) -> void:
	id = TO_SEND if to_send else "roms"
	title = "Games to send" if to_send else "Your games"
	_roms = roms
	_romm = romm
	_retro = retro
	_facts.told.connect(func(last: bool) -> void:
		if last:
			changed.emit()
		else:
			told.emit())
	retro.changed.connect(changed.emit)


func reload() -> void:
	var is_new := not is_same(_all, _roms.roms)
	_all = _roms.roms
	_by = {}
	for system in _roms.systems():
		_by[system] = _roms.of(system)
	_there = {}
	for key: String in _romm.all_here().values():
		_there[key] = true
	if is_new:
		_facts.look(_all)


func groups() -> Array[Group]:
	var sizes := {}
	for system: String in _by:
		sizes[system] = _by[system].size() if id != TO_SEND else _left(_by[system])
	return by_system(_all.size() if id != TO_SEND else _left(_all), sizes)


## How many of these the server does not have.
func _left(some: Array[Game]) -> int:
	return some.filter(passes.bind(NOT_THERE)).size()


func games(group: String) -> Array[Game]:
	return _all if group == ALL else _by.get(group, [] as Array[Game])


func kinds() -> Array:
	return [[NO_COVER, "No cover"], [HAS_ACHIEVEMENTS, "Has achievements"], [NEVER, "Never played"]] + ([[NOT_THERE, "Not on your server"]] if Accounts.has("romm") and not _romm.is_first() else [])


func passes(g: Game, filter: String) -> bool:
	match filter:
		NO_COVER: return not GameFacts.has_cover(g)
		HAS_ACHIEVEMENTS: return _retro.of(g).y > 0
		NEVER: return GameFacts.never_played(g)
		NOT_THERE: return not _there.has(g.key())
	return true


func has_sizes() -> bool:
	return true


func size_of(g: Game) -> int:
	return RomFacts.size_of(g)


func row(g: Game, group: String) -> ListRow:
	var r := ListRow.new()
	r.title = g.title
	r.game = g
	r.system = g.system
	var size := size_of(g)
	r.below = GameFacts.commas([RomSystems.ALL[g.system].short if group == ALL else "", RommWords.size(size) if size > 0 else "", GameFacts.played(g)])
	if not GameFacts.has_cover(g):
		r.note = "No cover"
	var done := _retro.of(g)
	if done.y > 0:
		r.value = "%d of %d" % [done.x, done.y]
		r.value_icon = "medal"
	var starts := Emulators.name_of(RomPlayer.choice_for(g, _roms))
	r.says = GameFacts.sentences([g.path.get_file(), "Starts with " + starts if starts != "" else "Nothing here can start it yet",
		GameFacts.COVERS[GameFacts.cover_from(g, RomFacts.has_server_cover(g))], _server_words(g), _retro.words(g)])
	return r


func _server_words(g: Game) -> String:
	if RomFacts.is_downloaded(g):
		return "Downloaded from your server"
	return "On your server too" if _there.has(g.key()) else ""


func about(group: String) -> String:
	if id == TO_SEND:
		if _left(_all) == 0:
			return "Your own files stay on this device as well."
		return "Open a game and choose Send to RomM, or send all in this list with All of these."
	if group == ALL:
		return "Every ROM on this device. Uchii never changes your own files."
	var state := _roms.state_of(group)
	return GameFacts.sentences([RomSystems.name_of(group), state[1] if state[0] != "ready" else "", _retro.about(group)])


func nothing(group: String, filter: String, text: String) -> String:
	if text == "" and _all.is_empty():
		return "No emulated games here yet. Add a folder with ROMs in Settings, under Emulated games."
	if text == "" and filter == NO_COVER:
		return "Every game here has a cover"
	if text == "" and filter == HAS_ACHIEVEMENTS:
		return "No achievements known here"
	if text == "" and filter == NEVER:
		return "You have played all of these"
	if text == "" and filter == NOT_THERE:
		return "Your server has all of these"
	return super(group, filter, text)


func opened(group: String) -> void:
	if group != ALL:
		_retro.want(group)


func closed() -> void:
	_facts.stop()
