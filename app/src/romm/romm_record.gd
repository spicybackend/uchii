class_name RommRecord
## What Uchii downloaded from the player's RomM server, what waits for that,
## and which parts lie around. Only a file that is in here may be removed again,
## so if this one is lost or broken, nothing can be.

const FILE := "user://romm/downloads.json"
const FORMAT := 1

## `games`: `{ system, name, folder, dir, files, cover }` each. `dir` is the
## folder of the system with every link followed, and `files` are `[path in
## there, bytes, time, md5]`.
## `queue`: see RommDownload.Job. `parts`: `{ folder: until when }`.
static var _data := {}
## Workers read it too.
static var _lock := Mutex.new()


static func _load() -> void:
	if not _data.is_empty():
		return
	_data = {"games": [], "queue": [], "parts": {}}
	var at := SafeFile.find(FILE)
	var j: Variant = StoreFiles.parse(FileAccess.get_file_as_string(at)) if FileAccess.file_exists(at) else null
	if not j is Dictionary or j.get("format") != float(FORMAT):
		return
	if j.get("games") is Array:
		_data.games = j.games.filter(_is_game)
	if j.get("queue") is Array:
		_data.queue = j.queue.filter(func(one: Variant) -> bool: return one is Dictionary and RommList.is_whole_record(one.get("game")) and one.get("dir") is String and one.get("placing") is bool)
	if j.get("parts") is Dictionary:
		for path: String in j.parts:
			if j.parts[path] is float:
				_data.parts[path] = int(j.parts[path])


static func _is_game(r: Variant) -> bool:
	return r is Dictionary and r.get("system") is String and RomSystems.ALL.has(r.system) and r.get("name") is String and RommList.is_safe(r.name) and r.get("folder") is bool \
		and r.get("dir") is String and r.dir.is_absolute_path() and r.get("cover") is String and r.get("files") is Array \
		and r.files.all(func(f: Variant) -> bool: return f is Array and f.size() == 4 and f[0] is String and Array(f[0].split("/")).all(RommList.is_safe) and (f[0] == r.name or (r.folder and f[0].begins_with(r.name + "/"))) and f[1] is float and f[2] is float and f[3] is String)


## In one step, so that it is never half written.
static func _save() -> void:
	SafeFile.write_text(FILE, JSON.stringify({"format": FORMAT, "games": _data.games, "queue": _data.queue, "parts": _data.parts}))


## Runs `what` with the data, alone, and gives back what it returns.
static func _with(what: Callable, save := false) -> Variant:
	_lock.lock()
	_load()
	var out: Variant = what.call(_data)
	if save:
		_save()
	_lock.unlock()
	return out


# ---- what is here


## `files` as above. It takes the place of an older one with the same name.
static func add(g: RommGame, dir: String, files: Array) -> void:
	_with(func(d: Dictionary) -> void:
		d.games = d.games.filter(func(r: Dictionary) -> bool: return r.dir != dir or r.name != g.name_there)
		d.games.append({"system": g.system, "name": g.name_there, "folder": g.in_folder, "dir": dir, "files": files, "cover": g.cover_there}), true)


static func forget(r: Dictionary) -> void:
	_with(func(d: Dictionary) -> void: d.games = d.games.filter(func(o: Dictionary) -> bool: return o.dir != r.dir or o.name != r.name), true)


## The entry for a game on this device, or empty when Uchii did not fetch it.
static func of(g: Game) -> Dictionary:
	if g.store != "rom" or g.path == "":
		return {}
	return _with(func(d: Dictionary) -> Dictionary: return _find(d.games, g))


static func _find(all: Array, g: Game) -> Dictionary:
	var real := ""
	for r: Dictionary in all:
		# Following the links takes a while, and most names say no already.
		if r.system != g.system or not g.path.contains("/" + r.name):
			continue
		if real == "":
			real = RomPlaces.real(g.path)
		var top: String = r.dir + "/" + r.name
		if real == top or (r.folder and real.begins_with(top + "/")):
			return r
	return {}


## Gives games without a cover the one they had while they were on the server.
## On a worker.
static func dress(games: Array[Game]) -> void:
	var all: Array = _with(func(d: Dictionary) -> Array: return d.games.duplicate())
	all = all.filter(func(r: Dictionary) -> bool: return r.cover != "" and SafeFile.is_there(RommCovers.file_of(r.cover)))
	for g in games if not all.is_empty() else ([] as Array[Game]):
		if g.cover != "" or g.square != "":
			continue
		var r := _find(all, g)
		if not r.is_empty() and RomCovers._save(RomCovers.file_of(g), FileAccess.get_file_as_bytes(RommCovers.file_of(r.cover))):
			g.cover = RomCovers.file_of(g)
			SafeFile.write(mark_of(g), PackedByteArray())


## Beside a cover that came along from the server, so that the player can be
## told where it is from. It goes when Uchii fetches another one.
static func mark_of(g: Game) -> String:
	return RomCovers.file_of(g).get_basename() + ".server"


# ---- what is on its way


static func queue() -> Array:
	return _with(func(d: Dictionary) -> Array: return d.queue.duplicate(true))


static func keep_queue(jobs: Array) -> void:
	_with(func(d: Dictionary) -> void: d.queue = jobs, true)


## The parts in this folder are wanted until then. 0: until Uchii ends.
static func keep_parts(path: String, until: int) -> void:
	_with(func(d: Dictionary) -> void: d.parts[path] = until, true)


static func forget_parts(path: String) -> void:
	_with(func(d: Dictionary) -> void: d.parts.erase(path), true)


## At the start: removes the parts nobody waits for any more. A card that is
## not here now keeps its own until it is back.
static func tidy_parts(now: int) -> void:
	var waits := {}
	for one: Dictionary in queue():
		if one.dir != "":
			waits[RommPlaces.part_folder(one.dir, RommGame.from(one.game))] = true
	var parts: Dictionary = _with(func(d: Dictionary) -> Dictionary: return d.parts.duplicate())
	for path: String in parts:
		if parts[path] < now and not waits.has(path) and DirAccess.dir_exists_absolute(path.get_base_dir().get_base_dir()):
			RommPlaces.drop_parts(path)
			forget_parts(path)
