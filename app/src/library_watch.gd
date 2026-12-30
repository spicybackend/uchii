class_name LibraryWatch
extends Node
## Notices, when the player comes back to Uchii, that games were installed,
## added or removed meanwhile.
##
## Reading a slow card with thousands of ROMs each time would take seconds and
## power. So it only asks when a few things changed last: the lists the stores
## keep, and the folders with ROMs, not the files in them. A folder gets a new
## time when something is put in or taken out. Only what differs is read again.

## Something differs, and which part of it.
signal stale(stores: bool, roms: bool)

## Seconds between two looks, however often the player goes to and fro.
const GAP := 5.0
## Windows come and go while the player comes back.
const SOON := 0.5
## The most folders to ask about. The ones highest up go first: a game with a
## folder of its own changes the one above too.
const MOST := 400

## Whether this is a good moment. A game that runs needs the card more.
var may := func() -> bool: return true
## How the ROM folders were at the last look, see RomLibrary.seen.
var roms_seen := func() -> Array: return []
## The same for the stores, see `stores_now`.
var stores_seen := 0

var _wait := Timer.new()
var _last := -1000000
var _busy := false


func _init() -> void:
	_wait.one_shot = true
	_wait.timeout.connect(_look)
	add_child(_wait)


func came_back() -> void:
	if _wait.is_stopped():
		_wait.start(maxf(SOON, GAP - (Time.get_ticks_msec() - _last) / 1000.0))


func _look() -> void:
	var seen: Array = roms_seen.call()
	if _busy or stores_seen == 0 or not may.call():
		return
	_busy = true
	_last = Time.get_ticks_msec()
	WorkerThreadPool.add_task(LibraryWatch._compare.bind(get_instance_id(), stores_seen, seen))


## On a worker. Uchii may have been closed meanwhile.
static func _compare(id: int, stores_then: int, roms_then: Array) -> void:
	var stores := stores_now() != stores_then
	# Before the first look is over there is nothing to compare with.
	var roms := not roms_then.is_empty() and not fits(roms_then[0], roms_then[1], RomPlaces.games())
	_compared.call_deferred(id, stores, roms)


static func _compared(id: int, stores: bool, roms: bool) -> void:
	var w := instance_from_id(id) as LibraryWatch
	if w:
		w._busy = false
		if (stores or roms) and w.may.call():
			w.stale.emit(stores, roms)


## One number for the lists of all stores: the files' names, sizes and times.
static func stores_now() -> int:
	var files: Array[String] = []
	for root in SteamLibrary.roots():
		if DirAccess.dir_exists_absolute(root + "/steamapps"):
			for library in SteamLibrary._libraries(root):
				files.append_array(_in(library + "/steamapps", "acf"))
	for root: String in HeroicLibrary.roots():
		files.append(root + "/legendaryConfig/legendary/installed.json")
	for root in EpicLibrary.roots():
		files.append(root.data + "/installations.jsonl")
		files.append_array(_in(root.data, "item"))
	return hash([XboxLibrary.mark()] + files.map(func(f: String) -> Array: return [f, FileAccess.get_modified_time(f), FileAccess.get_size(f)] if FileAccess.file_exists(f) else [f]))


static func _in(dir: String, type: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		if f.get_extension() == type:
			out.append(dir + "/" + f)
	return out


## `places`: where ROMs were looked for then, and `now` where they would be. A
## card that was put in shows there.
static func fits(places: Array, folders: Dictionary, now: Array) -> bool:
	if places != now:
		return false
	var all := folders.keys()
	if all.size() > MOST:
		all.sort_custom(func(a: String, b: String) -> bool: return a.count("/") < b.count("/"))
	return all.slice(0, MOST).all(func(f: String) -> bool: return int(FileAccess.get_modified_time(f)) == folders[f])
