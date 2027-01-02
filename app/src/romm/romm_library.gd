class_name RommLibrary
extends Node
## The games on the player's RomM server. The list is kept, so it is there
## without the server too. Uchii asks at the start and now and then, first for
## what changed, and once a week for everything.

## Another list, or other games of it are on this device now.
signal changed
## The games that `use_local` told of were looked for in the list.
signal settled
## How far a look at everything is.
signal going(done: int, of: int)
## A look is over: "ok", or what went wrong, see RommApi.
signal ended(how: String)

const SHOW := "romm/show"
const EVERY := 30 * 60
const WEEK := 7 * 24 * 3600
## More than anybody has. A server that never ends its list ends here.
const MOST_PAGES := 2000

var api := RommApi.new()
## How the last look or check went, "" before the first.
var state := ""
## Set while a game is played: the next page waits until it is over.
var paused := false:
	set(on):
		paused = on
		if not on and _held:
			_held = false
			_ask_page()

var _file: String
var _list := RommList.new()
## `{ system and name: number }`, and the list it was made from.
var _index := {}
var _index_of: RommList
## `{ number: key of the same game on this device }`
var _here := {}
## `{ system: games that are only on the server }`
var _missing := {}
## `[system, path, key]` of the ROM games on this device.
var _local := []
## False until these were looked for in the list: before that nobody can say
## what is only on the server.
var _knows := false
## `use_local` was called, and nobody was told what came of it.
var _owes := false
## Another list than the one `_here` and `_missing` are about.
var _is_new := false
var _asked := 0
var _busy := false
var _held := false
var _whole := false
var _systems := {}
var _pages := []
var _offset := 0
## Goes up when the server is forgotten or a look is stopped: what is still on
## its way then is not used.
var _turn := 0


func _init(file := RommList.FILE) -> void:
	_file = file
	add_child(api)


func _ready() -> void:
	if not Accounts.has("romm"):
		if not Accounts.is_unread():
			_wipe()
		return
	_busy = true
	WorkerThreadPool.add_task(_load.bind(get_instance_id(), _turn, _file, _local))


# ---- what the rest of Uchii asks


## The systems with games that are only on the server, in the order of
## RomSystems.
func systems() -> Array[String]:
	var out: Array[String] = []
	if is_shown():
		out.assign(RomSystems.ALL.keys().filter(func(id: String) -> bool: return _missing.has(id)))
	return out


## The player can hide them.
func is_shown() -> bool:
	return _knows and bool(Prefs.read(SHOW))


## The games of a system that are not on this device, each a RommGame. Do not
## change the list: it is made again after every look.
func of(system: String) -> Array[Game]:
	return _missing.get(system, [] as Array[Game]) if is_shown() else ([] as Array[Game])


## Every game that is only there, for the search.
func all() -> Array[Game]:
	var out: Array[Game] = []
	for system in systems():
		out.append_array(of(system))
	return out


## The game with this file name on the server, here or not, or null.
func find(system: String, name_: String) -> RommGame:
	if _index_of != _list:
		_index_of = _list
		_index = {}
		for number: int in _list.games:
			var r: Dictionary = _list.games[number]
			var at := "%s/%s" % [r.system, r.name]
			if not _index.has(at):
				_index[at] = number
	return numbered(_index.get("%s/%s" % [system, name_], 0))


## `{ number: key of the same game on this device }`
func all_here() -> Dictionary:
	return _here


## What `whole` needs. Each is another object once it differs.
func parts() -> Array:
	return [_list, _here, _missing]


## Every game there is, here or not: `[all of them by title, { system: [game] }]`.
## Thousands take a moment, so on a worker.
static func whole(parts_: Array) -> Array:
	var list: RommList = parts_[0]
	var by := {}
	for system: String in parts_[2]:
		by[system] = (parts_[2][system] as Array[Game]).duplicate()
	for number: int in parts_[1]:
		if list.games.has(number):
			var g := RommGame.from(list.games[number])
			if not by.has(g.system):
				by[g.system] = [] as Array[Game]
			by[g.system].append(g)
	var all: Array[Game] = []
	for system: String in by:
		RomLibrary.sort(by[system])
		all.append_array(by[system])
	RomLibrary.sort(all)
	return [all, by]


## `{ system and name: true }` of those that are here.
func names_here() -> Dictionary:
	var out := {}
	for number: int in _here:
		if _list.games.has(number):
			out[_list.games[number].system + "/" + _list.games[number].name] = true
	return out


func numbered(number: int) -> RommGame:
	return RommGame.from(_list.games[number]) if _list.games.has(number) else null


## A look is on, or the list is being read.
func is_busy() -> bool:
	return _busy


## Games there that are called the same as `g`, whatever their files are.
func named_like(g: Game) -> Array[String]:
	var name_ := RomNames.clean(g.path.get_file().get_basename()).to_lower()
	var out: Array[String] = []
	for r: Dictionary in _list.games.values():
		if r.system == g.system and RomNames.clean(String(r.name).get_basename() if not r.folder else String(r.name)).to_lower() == name_:
			out.append(r.name)
	return out


## The games here were looked for in the list.
func is_settled() -> bool:
	return _knows and not _owes


## The ROM games here, `[system, path, key]` each.
func local() -> Array:
	return _local


## All games Uchii could show, here or not.
func count() -> int:
	return _list.games.size()


## Nothing was read from this server before: the player has just connected it.
func is_first() -> bool:
	return _list.newest == ""


func is_here(g: RommGame) -> bool:
	return _here.has(g.number)


func count_here() -> int:
	return _here.size()


## `{ systems, games, names }`: how many systems are not in Uchii, how many
## games those have, and how many more have names that must not become files.
func left_out() -> Dictionary:
	return {"systems": _list.systems_left, "games": _list.games_left, "names": _list.names_left()}


## The ROM games on this device now.
func use_local(roms: Array[Game]) -> void:
	_local = roms.map(func(g: Game) -> Array: return [g.system, g.path, g.key()])
	_owes = true
	if count() > 0:
		WorkerThreadPool.add_task(_compare.bind(get_instance_id(), _turn, _list, _local))
	else:
		_settle()


func _settle() -> void:
	if _owes:
		_knows = true
		_owes = false
		settled.emit()


## Another server, or the same with a new key: starts from nothing.
func start_over() -> void:
	forget()
	look()


func forget() -> void:
	stop()
	state = ""
	_asked = 0
	_list = RommList.new()
	_here = {}
	_missing = {}
	_is_new = false
	_wipe()
	changed.emit()
	_settle()


func _wipe() -> void:
	for f: String in [_file, _file + ".new"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	RommCovers.tidy([])


# ---- looking


## Looks again when the last time is a while ago.
func refresh() -> void:
	if Time.get_unix_time_from_system() - _asked > EVERY:
		look()


## `done` gets how the server took the key. The games follow.
func check(done: Callable) -> void:
	var turn := _turn
	api.check(func(how: String) -> void:
		if turn == _turn:
			state = how
			if how == "ok":
				look()
		if done.is_valid():
			done.call(how))


func look() -> void:
	if _busy or not Accounts.has("romm"):
		return
	_busy = true
	_asked = int(Time.get_unix_time_from_system())
	_whole = _list.newest == "" or _asked - _list.whole_at > WEEK
	_pages = []
	_offset = 0
	api.platforms(RommSystems.read, _got_systems.bind(_turn))


func stop() -> void:
	var was := _busy
	_turn += 1
	_busy = false
	_held = false
	if was:
		ended.emit("stopped")


func _got_systems(how: String, systems_: Variant, turn: int) -> void:
	if turn != _turn or not _is_good(how):
		return
	_systems = systems_
	_ask_page()


func _ask_page() -> void:
	if paused:
		_held = true
		return
	api.games(_offset, "" if _whole else _list.since(), RommList.read_page.bind(_systems.of), _got_page.bind(_turn))


func _got_page(how: String, page: Variant, turn: int) -> void:
	if turn != _turn or not _is_good(how):
		return
	_pages.append(page)
	_offset += page.count
	if page.count > 0 and (_offset < page.total or (page.total == 0 and page.count == RommApi.PAGE)) and _pages.size() < MOST_PAGES:
		if _whole:
			going.emit(_offset, page.total)
		_ask_page()
	else:
		api.numbers(RommList.read_numbers, _got_numbers.bind(_turn))


func _got_numbers(how: String, numbers: Variant, turn: int) -> void:
	if turn == _turn and _is_good(how):
		WorkerThreadPool.add_task(_join.bind(get_instance_id(), _turn, _list, _systems, _pages, numbers, _whole, _file, _local))
		_pages = []


## False when it did not work: the list stays as it is.
func _is_good(how: String) -> bool:
	if how == "ok":
		return true
	_busy = false
	_pages = []
	state = how
	if how == "offline":
		# It may be back sooner than the next look is due.
		_asked = 0
	ended.emit(how)
	return false


# ---- on a worker. All static: Uchii may close before they are done.


static func _load(id: int, turn: int, file: String, local: Array) -> void:
	var list := RommList.read(file)
	var is_here := list.here(local)
	_hand.call_deferred(id, turn, list, is_here, list.missing(is_here), local, "loaded")


static func _join(id: int, turn: int, was: RommList, systems_: Dictionary, pages: Array, numbers: Dictionary, whole: bool, file: String, local: Array) -> void:
	var list := was.with(pages, numbers, whole, int(Time.get_unix_time_from_system()))
	list.systems_left = systems_.systems
	list.games_left = systems_.games
	# It takes the place of the old one only when it is still wanted then.
	if not list.save(file + ".new"):
		DirAccess.remove_absolute(file + ".new")
	RommCovers.tidy(list.games.values().map(func(r: Dictionary) -> String: return r.cover))
	var is_here := list.here(local)
	_hand.call_deferred(id, turn, list, is_here, list.missing(is_here), local, "looked")


static func _compare(id: int, turn: int, list: RommList, local: Array) -> void:
	var is_here := list.here(local)
	_hand.call_deferred(id, turn, list, is_here, list.missing(is_here), local, "compared")


static func _hand(id: int, turn: int, list: RommList, is_here: Dictionary, missing: Dictionary, local: Array, what: String) -> void:
	var l := instance_from_id(id) as RommLibrary
	if l == null:
		return
	# A comparison is about a list, and `_take` looks whether that is still it.
	if turn == l._turn or what == "compared":
		l._take(list, is_here, missing, local, what)
	elif what == "looked" and not l._busy:
		DirAccess.remove_absolute(l._file + ".new")


func _take(list: RommList, is_here: Dictionary, missing: Dictionary, local: Array, what: String) -> void:
	if what == "compared" and list != _list:
		# A newer list came meanwhile, and was compared too.
		return
	if what == "looked" and FileAccess.file_exists(_file + ".new"):
		DirAccess.rename_absolute(_file + ".new", _file)
	_is_new = _is_new or not list.is_same_as(_list)
	_list = list
	var news := false
	if is_same(local, _local):
		news = _is_new or is_here != _here
		if news:
			_is_new = false
			_here = is_here
			_missing = missing
	else:
		# The games on this device changed meanwhile.
		WorkerThreadPool.add_task(_compare.bind(get_instance_id(), _turn, _list, _local))
	if what != "compared":
		_busy = false
	if what == "looked":
		state = "ok"
		print("%d games on the RomM server, %d of them here, %d left out" % [count(), is_here.size(), list.left.size()])
	if news:
		changed.emit()
	if is_same(local, _local):
		_settle()
	if what == "looked":
		ended.emit("ok")
	elif what == "loaded":
		refresh()
