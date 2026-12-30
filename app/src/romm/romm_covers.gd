class_name RommCovers
extends Node
## Covers of games that are only on the player's RomM server. One is fetched
## when its game is on screen, a few at a time, and kept until the server has
## another one or no longer has the game.

signal got(game: Game)
## The cover of `game` is on its way, or no longer.
signal busy(game: Game, on: bool)

const FOLDER := "user://romm/covers"
const AT_ONCE := 3

## Tells whether a game is still on screen. The others need no cover now.
var is_seen := func(_g: Game) -> bool: return true
## Set while a game is played: it needs the computer more.
var paused := false:
	set(on):
		paused = on
		_next()

var _api: RommApi
var _queue: Array[RommGame] = []
## `{ key: true }`
var _now := {}
## Covers that did not come. They are left alone until the next look at the
## server worked.
var _failed := {}
## Failures in a row. After a few it is the server, not the picture.
var _fails := 0


func _init(api: RommApi) -> void:
	_api = api


## Where the cover with this address on the server is kept. The address
## changes with the picture.
static func file_of(cover_there: String) -> String:
	return "%s/%s.webp" % [FOLDER, cover_there.md5_text()]


## `{ file name: true }`
static func all_kept() -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else PackedStringArray():
		out[f] = true
	return out


## Drops the covers whose address is not in `wanted`.
static func tidy(wanted: Array) -> void:
	var gone := all_kept()
	for cover_there: String in wanted:
		gone.erase(file_of(cover_there).get_file())
	for f: String in gone:
		DirAccess.remove_absolute(FOLDER + "/" + f)


## `g` is on screen. The one asked for last goes first.
func want(g: Game) -> void:
	if not _is_wanted(g):
		return
	_queue.erase(g)
	_queue.append(g)
	_next()


func _is_wanted(g: Game) -> bool:
	return g is RommGame and g.cover == "" and g.cover_there != "" and not _now.has(g.key()) and not _failed.has(g.cover_there)


## The server answers again.
func forgive() -> void:
	_failed.clear()
	_fails = 0


func _next() -> void:
	while not paused and _now.size() < AT_ONCE and not _queue.is_empty():
		var g: RommGame = _queue.pop_back()
		if not _is_wanted(g) or not is_seen.call(g):
			continue
		if _fails >= 3:
			_queue.clear()
			return
		_now[g.key()] = true
		busy.emit(g, true)
		_api.picture(g.cover_there, _came.bind(g))


func _came(how: String, bytes: Variant, g: RommGame) -> void:
	if how != "ok":
		_done(g, false)
		return
	WorkerThreadPool.add_task(RommCovers._keep.bind(get_instance_id(), g, bytes))


## On a worker. Uchii may have been closed meanwhile.
static func _keep(id: int, g: RommGame, bytes: PackedByteArray) -> void:
	_hand.call_deferred(id, g, RomCovers._keep(bytes, file_of(g.cover_there)))


static func _hand(id: int, g: RommGame, good: bool) -> void:
	var c := instance_from_id(id) as RommCovers
	if c:
		c._done(g, good)


func _done(g: RommGame, good: bool) -> void:
	_now.erase(g.key())
	if good:
		_fails = 0
		g.cover = file_of(g.cover_there)
		got.emit(g)
	else:
		_fails += 1
		_failed[g.cover_there] = true
	busy.emit(g, false)
	_next.call_deferred()
