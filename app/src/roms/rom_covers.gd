class_name RomCovers
extends Node
## Covers for ROM games from libretro's picture server, which needs no key. A
## cover is fetched when its game is on screen, one at a time, and kept.
##
## The server has a list of names for each system. It is fetched once a month,
## so a cover is found also when the file has another region or spelling.

signal got(game: Game)

const SERVER := "https://thumbnails.libretro.com/"
const FOLDER := "user://rom_covers"
const MONTH := 30 * 24 * 3600
## Pixels of the longer side that are kept: enough for the biggest tile.
const BIG := 512
## Which one to take when the file does not say its region.
const REGIONS: Array[String] = ["world", "usa", "europe", "japan"]

## Tells whether a game is still on screen. The others need no cover now.
var is_seen := func(_g: Game) -> bool: return true

var _web := Web.new()
var _queue: Array[Game] = []
var _now: Game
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
		if g.cover == "" and here[g.system].has(g.id + ".webp"):
			g.cover = file_of(g)


## `g` is on screen. The one asked for last goes first.
func want(g: Game) -> void:
	if g.cover != "" or g.square != "" or g.store != "rom" or not Prefs.read("roms/covers") or _given_up.has(g.key()) or _given_up.has(g.system) or RomSystems.ALL[g.system].covers == "":
		return
	_queue.erase(g)
	_queue.append(g)
	_next()


func _next() -> void:
	if _now:
		return
	while not _queue.is_empty() and _now == null:
		var g: Game = _queue.pop_back()
		if is_seen.call(g):
			_now = g
	if _now == null:
		return
	var system := _now.system
	if _given_up.has(system) or _is_known_without(_now):
		_skip()
	elif _names.has(system):
		_fetch()
	else:
		_load_names(system)


func _skip() -> void:
	_given_up[_now.key()] = true
	_now = null
	_next.call_deferred()


static func _is_known_without(g: Game) -> bool:
	var none := file_of(g).get_basename() + ".none"
	return FileAccess.file_exists(none) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(none) < MONTH


# ---- the list of a system


func _load_names(system: String) -> void:
	var file := "%s/%s/names.txt" % [FOLDER, system]
	if FileAccess.file_exists(file) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(file) < MONTH:
		WorkerThreadPool.add_task(func() -> void:
			_have_names.call_deferred(system, by_short_name(FileAccess.get_file_as_string(file).split("\n", false))))
		return
	_web.fetch(_folder_url(system), func(code: int, body: PackedByteArray) -> void:
		if code != 200:
			# Offline, or none for this system.
			_given_up[system] = true
			_now = null
			_next()
			return
		WorkerThreadPool.add_task(func() -> void:
			var names := names_in(body.get_string_from_utf8())
			_save(file, "\n".join(names).to_utf8_buffer())
			_have_names.call_deferred(system, by_short_name(names))))


func _have_names(system: String, names: Dictionary) -> void:
	_names[system] = names
	_fetch()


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


func _fetch() -> void:
	var g := _now
	var name_ := best(g, _names[g.system])
	if name_ == "":
		_none(g)
		return
	_web.fetch(_folder_url(g.system) + name_.uri_encode() + ".png", func(code: int, body: PackedByteArray) -> void:
		if code == 404:
			_none(g)
		elif code != 200:
			_skip()
		else:
			WorkerThreadPool.add_task(func() -> void:
				var good := _keep(body, file_of(g))
				_kept.call_deferred(g, good)))


static func _keep(body: PackedByteArray, file: String) -> bool:
	var i := Art.decode(body)
	if i == null:
		return false
	var fit := float(BIG) / maxi(i.get_width(), i.get_height())
	if fit < 1.0:
		i.resize(maxi(1, int(i.get_width() * fit)), maxi(1, int(i.get_height() * fit)), Image.INTERPOLATE_LANCZOS)
	return _save(file, i.save_webp_to_buffer(true, 0.86))


static func _save(file: String, bytes: PackedByteArray) -> bool:
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	var f := FileAccess.open(file, FileAccess.WRITE)
	return f != null and f.store_buffer(bytes)


func _kept(g: Game, good: bool) -> void:
	if not good:
		_none(g)
		return
	g.cover = file_of(g)
	_now = null
	got.emit(g)
	_next()


## Remembered for a month, so it is not asked for at every start.
func _none(g: Game) -> void:
	_save(file_of(g).get_basename() + ".none", PackedByteArray())
	_skip()
