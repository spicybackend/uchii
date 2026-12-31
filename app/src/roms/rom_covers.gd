class_name RomCovers
extends Node
## Covers for ROM games from libretro's picture server, which needs no key. A
## cover is fetched when its game is on screen or its system was opened, a few
## at a time, and kept.
##
## The server has a list of names for each system. It is fetched once a month,
## so a cover is found also when the file has another region or spelling.

signal got(game: Game)
## The cover of `game` is on its way, or no longer.
signal busy(game: Game, on: bool)
## How far fetching all covers of a system is.
signal going(system: String, done: int, of: int)
## `problem` is "" when all were asked for, else "offline", "server" or "full".
signal ended(system: String, found: int, of: int, problem: String)
## The same for the games of `want_list`.
signal list_going(done: int, of: int)
signal list_ended(found: int, of: int, problem: String)

const SERVER := "https://thumbnails.libretro.com/"
const FOLDER := "user://rom_covers"
const MONTH := 30 * 24 * 3600
## When the player asks, a list of names older than this is fetched again: it
## may have covers that were not there before.
const DAY := 24 * 3600
## Pixels of the longer side that are kept: enough for the biggest tile.
const BIG := 512
## Which one to take when the file does not say its region.
const REGIONS: Array[String] = ["world", "usa", "europe", "japan"]

## Tells whether a game is still on screen. The others need no cover now.
var is_seen := func(_g: Game) -> bool: return true

var _web := Web.new()
var _queue: Array[Game] = []
## `{ key: game }`
var _now := {}
## Games that wait for the list of their system.
var _waiting := {}
## `{ system: { waits: { key: true }, of, found } }`
var _all := {}
## `{ waits: { key: true }, of, found, problem }` of the games the player chose
## from a list, or empty. For them it does not matter what was found before.
var _list := {}
## Failures in a row. After a few it is the connection, not the picture.
var _fails := 0
## Set while a game is played: it needs the computer more.
var paused := false:
	set(on):
		paused = on
		_next()
## `{ system: { short name: [names] } }`
var _names := {}
## Systems whose list could not be fetched, or games without a cover, are not
## asked for again while Uchii runs.
var _given_up := {}


func _ready() -> void:
	add_child(_web)


static func server() -> String:
	var custom := OS.get_environment("UCHII_COVERS")
	return custom if custom != "" else SERVER


static func file_of(g: Game) -> String:
	return "%s/%s/%s.webp" % [FOLDER, g.system, g.id]


## Gives the games the covers that are here already.
static func dress(games: Array[Game]) -> void:
	var here := {}
	for g in games:
		if not here.has(g.system):
			var files := {}
			var dir := FOLDER + "/" + g.system
			for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
				files[f] = true
			here[g.system] = files
		if g.cover == "" and here[g.system].has(g.id + ".webp") and SafeFile.is_there(file_of(g)):
			g.cover = file_of(g)


func _is_wanted(g: Game) -> bool:
	if _is_listed(g):
		return true
	return g.cover == "" and g.square == "" and g.store == "rom" and Prefs.read("roms/covers") and not _given_up.has(g.key()) and not _given_up.has(g.system) and RomSystems.ALL[g.system].covers != ""


## `g` is on screen. The one asked for last goes first.
func want(g: Game) -> void:
	if not _is_wanted(g) or _now.has(g.key()):
		return
	_queue.erase(g)
	_queue.append(g)
	_next()


## The covers of a whole system, after the ones on screen.
func want_all(system: String, games: Array[Game]) -> void:
	if _all.has(system):
		return
	var missing := games.filter(func(g: Game) -> bool: return _is_wanted(g) and not _is_known_without(g))
	if missing.is_empty():
		return
	var waits := {}
	for g: Game in missing:
		waits[g.key()] = true
	_all[system] = {"waits": waits, "of": missing.size(), "found": 0}
	_fails = 0
	# The last one in the queue is the next, so the first game goes in last.
	var first: Array[Game] = []
	for g: Game in missing:
		if g not in _queue and not _now.has(g.key()):
			first.push_front(g)
	_queue = first + _queue
	going.emit(system, 0, missing.size())
	_next()


## Leaves this system alone until `forgive`.
func stop(system: String) -> void:
	_given_up[system] = true
	_all.erase(system)


## Whether there is a place to ask for this game at all.
static func can_have(g: Game) -> bool:
	return g.store == "rom" and RomSystems.ALL[g.system].covers != ""


## Asks for the covers of exactly these games, also where there was none before,
## and where there is one already. That one stays until another is written.
func want_list(games: Array[Game]) -> void:
	stop_list()
	var wanted := games.filter(can_have)
	var waits := {}
	for g: Game in wanted:
		waits[g.key()] = true
		_given_up.erase(g.key())
		_given_up.erase(g.system)
	_list = {"waits": waits, "of": waits.size(), "found": 0, "problem": ""}
	if waits.is_empty():
		_end_list("")
		return
	_fails = 0
	for system: String in _names.keys():
		if not _is_fresh(system, DAY):
			_names.erase(system)
	# As in `want_all`. One that is on its way already counts when it comes.
	var first: Array[Game] = []
	for g: Game in wanted:
		if not _now.has(g.key()):
			first.append(g)
	first.reverse()
	_queue = _queue.filter(func(g: Game) -> bool: return not waits.has(g.key())) + first
	list_going.emit(0, waits.size())
	_next()


func stop_list() -> void:
	_list = {}


func _is_listed(g: Game) -> bool:
	return not _list.is_empty() and _list.waits.has(g.key())


func _end_list(problem: String) -> void:
	var was := _list
	_list = {}
	if not was.is_empty():
		list_ended.emit(was.found, was.of, problem)


func _leave_list(g: Game, found: bool) -> void:
	if not _is_listed(g):
		return
	_list.waits.erase(g.key())
	_list.found += 1 if found else 0
	if _list.waits.is_empty():
		# Without a single one, what went wrong says more than that there is none.
		_end_list(_list.problem if _list.found == 0 else "")
	else:
		list_going.emit(_list.of - _list.waits.size(), _list.of)


## What failed before may be tried again.
func forgive() -> void:
	_given_up.clear()


func _next() -> void:
	while not paused and _now.size() < Web.AT_ONCE and not _queue.is_empty():
		var g: Game = _queue.pop_back()
		if not _is_wanted(g) or not (_is_listed(g) or _is_in_all(g) or is_seen.call(g)):
			_leave(g, false)
			continue
		if _is_known_without(g) and not _is_listed(g):
			_given_up[g.key()] = true
			_leave(g, false)
			continue
		_now[g.key()] = g
		busy.emit(g, true)
		if _names.has(g.system):
			_fetch(g)
		elif _waiting.has(g.system):
			_waiting[g.system].append(g)
		else:
			_waiting[g.system] = [g]
			_load_names(g.system)


func _is_in_all(g: Game) -> bool:
	return _all.has(g.system) and _all[g.system].waits.has(g.key())


## `g` is dealt with, one way or the other.
func _leave(g: Game, found: bool) -> void:
	if _now.erase(g.key()):
		busy.emit(g, false)
	_leave_list(g, found)
	if not _is_in_all(g):
		return
	var all: Dictionary = _all[g.system]
	all.waits.erase(g.key())
	all.found += 1 if found else 0
	if all.waits.is_empty():
		_all.erase(g.system)
		ended.emit(g.system, all.found, all.of, "")
	else:
		going.emit(g.system, all.of - all.waits.size(), all.of)


## Nothing more comes for this system.
func _give_up(system: String, why: String) -> void:
	_given_up[system] = true
	var all: Variant = _all.get(system)
	_all.erase(system)
	if all:
		ended.emit(system, all.found, all.of, why)
	if _list.is_empty():
		return
	if why in ["offline", "full"] or _fails >= 3:
		# The other systems would not fare better.
		_end_list(why)
		return
	_list.problem = why
	for g: Game in _queue.filter(func(one: Game) -> bool: return one.system == system and _is_listed(one)):
		_queue.erase(g)
		_leave_list(g, false)


static func _is_known_without(g: Game) -> bool:
	var none := file_of(g).get_basename() + ".none"
	return FileAccess.file_exists(none) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(none) < MONTH


# ---- the list of a system


func _load_names(system: String) -> void:
	if _is_fresh(system, DAY if _waiting[system].any(_is_listed) else MONTH):
		WorkerThreadPool.add_task(RomCovers._read_names.bind(get_instance_id(), system, PackedByteArray()))
		return
	_web.fetch(_folder_url(system), func(code: int, body: PackedByteArray) -> void:
		if code == 200:
			WorkerThreadPool.add_task(RomCovers._read_names.bind(get_instance_id(), system, body))
		else:
			# Offline, or none for this system.
			_no_names(system, "offline" if code == 0 else "server"))


## On a worker. `page` is what the server sent, or empty for the list we have.
static func _read_names(id: int, system: String, page: PackedByteArray) -> void:
	var file := "%s/%s/names.txt" % [FOLDER, system]
	var names := FileAccess.get_file_as_string(file).split("\n", false) if page.is_empty() else names_in(page.get_string_from_utf8())
	# A page without a single picture is not that list, but one of a hotel. The
	# one we have stays then.
	if not page.is_empty() and not names.is_empty():
		_save(file, "\n".join(names).to_utf8_buffer())
	_hand_names.call_deferred(id, system, by_short_name(names))


static func _hand_names(id: int, system: String, names: Dictionary) -> void:
	var c := instance_from_id(id) as RomCovers
	if c == null:
		return
	if names.is_empty():
		c._no_names(system, "server")
	else:
		c._have_names(system, names)


func _no_names(system: String, why: String) -> void:
	var all: Array = _waiting.get(system, [])
	_waiting.erase(system)
	for g: Game in all:
		_leave_quietly(g)
	# Before its games are off the list, which would end it with another word.
	if why == "server" and not _list.is_empty():
		_list.problem = why
	_give_up(system, why)
	for g: Game in all:
		_leave_list(g, false)
	_next()


func _have_names(system: String, names: Dictionary) -> void:
	_names[system] = names
	var all: Array = _waiting.get(system, [])
	_waiting.erase(system)
	for g: Game in all:
		_fetch(g)


static func _is_fresh(system: String, age: int) -> bool:
	var file := "%s/%s/names.txt" % [FOLDER, system]
	return SafeFile.is_there(file) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(file) < age


static func _folder_url(system: String) -> String:
	return server() + String(RomSystems.ALL[system].covers).uri_encode() + "/Named_Boxarts/"


## The names of the pictures, from the page that lists them.
static func names_in(page: String) -> PackedStringArray:
	var out := PackedStringArray()
	for part in page.split("href=\"").slice(1):
		var link := part.get_slice("\"", 0)
		if link.ends_with(".png") and not link.contains("/"):
			out.append(link.uri_decode().trim_suffix(".png"))
	return out


static func by_short_name(names: PackedStringArray) -> Dictionary:
	var out := {}
	for name_ in names:
		var short := short_name(name_)
		if short != "":
			if not out.has(short):
				out[short] = PackedStringArray()
			out[short].append(name_)
	return out


## What is left of a name when spelling does not count: "Legend of X, The -
## Part II (USA)" and "The Legend of X: Part 2" are the same.
static func short_name(name_: String) -> String:
	var text := RomNames.clean(name_).to_lower().replace("&", " and ").replace("_", " ").replace("'", "").replace(".", "")
	var words: Array[String] = []
	var word := ""
	for c in text + " ":
		if c.to_upper() != c.to_lower() or c.is_valid_int() or c.unicode_at(0) > 0x2E80:
			word += c
		elif word != "":
			words.append(word)
			word = ""
	const NUMBERS := {"ii": "2", "iii": "3", "iv": "4", "vi": "6", "vii": "7", "viii": "8", "ix": "9"}
	var out := ""
	for w in words:
		if w not in ["the", "a", "an", "and"]:
			out += NUMBERS.get(w, w)
	return out


## The best name for a game, or "".
static func best(g: Game, names: Dictionary) -> String:
	var stem := g.path.get_file().get_basename()
	if RomNames.says_nothing(RomNames.clean(stem)):
		stem = g.path.get_base_dir().get_file()
	var all: PackedStringArray = names.get(short_name(stem), PackedStringArray())
	if all.is_empty():
		# An arcade game has its name from a list, not from its file.
		all = names.get(short_name(g.title), PackedStringArray())
	var own := _words(stem)
	var out := ""
	var most := -1000
	for name_ in all:
		var theirs := _words(name_)
		var points := 0
		for w: String in theirs:
			points += 10 if own.has(w) else -1
		for i in REGIONS.size():
			if theirs.has(REGIONS[i]):
				points += REGIONS.size() - i
				break
		if name_.contains("Demo") or name_.contains("Beta") or name_.contains("Proto"):
			points -= 5
		if points > most:
			most = points
			out = name_
	return out


static func _words(name_: String) -> Dictionary:
	var out := {}
	for tag in RomNames.tags(name_):
		for w in tag.to_lower().split(",", false):
			out[w.strip_edges()] = true
	return out


# ---- one cover


func _fetch(g: Game) -> void:
	var name_ := best(g, _names[g.system])
	if name_ == "":
		_none(g)
		return
	_web.fetch(_folder_url(g.system) + name_.uri_encode() + ".png", func(code: int, body: PackedByteArray) -> void:
		if code == 404:
			_none(g)
		elif code != 200:
			_failed(g, "offline" if code == 0 else "server")
		else:
			WorkerThreadPool.add_task(func() -> void:
				var small := _small(body)
				_kept.call_deferred(g, "none" if small.is_empty() else "ok" if _save(file_of(g), small) else "full")))


static func _keep(body: PackedByteArray, file: String) -> bool:
	var small := _small(body)
	return not small.is_empty() and _save(file, small)


## The picture as it is kept, or nothing when it is none.
static func _small(body: PackedByteArray) -> PackedByteArray:
	var i := Art.decode(body)
	if i == null:
		return PackedByteArray()
	var fit := float(BIG) / maxi(i.get_width(), i.get_height())
	if fit < 1.0:
		i.resize(maxi(1, int(i.get_width() * fit)), maxi(1, int(i.get_height() * fit)), Image.INTERPOLATE_LANCZOS)
	return i.save_webp_to_buffer(true, 0.86)


static func _save(file: String, bytes: PackedByteArray) -> bool:
	return SafeFile.write(file, bytes)


func _kept(g: Game, how: String) -> void:
	if how == "none":
		# Something came, but it was no picture.
		_failed(g, "server")
		return
	if how == "full":
		# It is there, so it must not count as a game without one. The others
		# would not fit either.
		_given_up[g.key()] = true
		_leave_quietly(g)
		_give_up(g.system, how)
		_next.call_deferred()
		return
	_fails = 0
	g.cover = file_of(g)
	DirAccess.remove_absolute(RommRecord.mark_of(g))
	DirAccess.remove_absolute(file_of(g).get_basename() + ".none")
	got.emit(g)
	_leave(g, true)
	_next()


## Remembered for a month, so it is not asked for at every start.
func _none(g: Game) -> void:
	_fails = 0
	if not SafeFile.is_there(file_of(g)):
		_save(file_of(g).get_basename() + ".none", PackedByteArray())
	_given_up[g.key()] = true
	_leave(g, false)
	_next.call_deferred()


func _failed(g: Game, why: String) -> void:
	_fails += 1
	_given_up[g.key()] = true
	if _is_listed(g):
		_list.problem = why
	if _fails >= 3:
		_leave_quietly(g)
		_give_up(g.system, why)
	else:
		_leave(g, false)
	_next.call_deferred()


func _leave_quietly(g: Game) -> void:
	_now.erase(g.key())
	busy.emit(g, false)
