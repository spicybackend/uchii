class_name RomFacts
extends RefCounted
## What only a look at the files says about ROM games: how large each is, and
## whether Uchii downloaded it. That can take long on a card, so it happens on
## a worker, and what was found is kept while Uchii runs.

## More is known now. `last`: that was all.
signal told(last: bool)

## Told on the way after so many milliseconds.
const BEAT := 200
## A game that is a folder can have a great many files.
const MOST_FILES := 20000

## `{ path: [bytes, downloaded, its cover came from the server] }`
static var _known := {}

## Set for the worker when nobody waits for it any more.
var _stop := [false]


func look(games: Array[Game]) -> void:
	stop()
	_stop = [false]
	WorkerThreadPool.add_task(RomFacts._look.bind(get_instance_id(), games.map(func(g: Game) -> Game: return g), _stop))


func stop() -> void:
	_stop[0] = true


static func size_of(g: Game) -> int:
	return _known[g.path][0] if _known.has(g.path) else 0


static func is_downloaded(g: Game) -> bool:
	return _known.has(g.path) and _known[g.path][1]


static func has_server_cover(g: Game) -> bool:
	return _known.has(g.path) and _known[g.path][2]


static func _look(id: int, games: Array, stopped: Array) -> void:
	var out := {}
	var since := Time.get_ticks_msec()
	for g: Game in games:
		if stopped[0]:
			return
		out[g.path] = [bytes_of(g), not RommRecord.of(g).is_empty(), FileAccess.file_exists(RommRecord.mark_of(g))]
		if Time.get_ticks_msec() - since > BEAT:
			_hand.call_deferred(id, out, false)
			out = {}
			since = Time.get_ticks_msec()
	_hand.call_deferred(id, out, true)


static func _hand(id: int, found: Dictionary, last: bool) -> void:
	_known.merge(found, true)
	var f := instance_from_id(id) as RomFacts
	if f:
		f.told.emit(last)


## All files of a game together.
static func bytes_of(g: Game) -> int:
	if DirAccess.dir_exists_absolute(g.path):
		return _folder(g.path, [MOST_FILES])
	if g.system == "wiiu" and g.path.get_extension().to_lower() == "rpx" and g.path.get_base_dir().get_file() == "code":
		return _folder(g.path.get_base_dir().get_base_dir(), [MOST_FILES])
	return _file(g.path, 0)


static func _file(path: String, depth: int) -> int:
	var out := FileAccess.get_size(path) if FileAccess.file_exists(path) else 0
	# A list of discs names sheets, and those name the files.
	if depth < 2 and path.get_extension().to_lower() in RomFiles.SHEETS:
		for part in RomFiles.parts_of(path):
			if part != path:
				out += _file(part, depth + 1)
	return maxi(0, out)


static func _folder(path: String, left: Array) -> int:
	var out := 0
	var d := DirAccess.open(path)
	if d == null:
		return 0
	for f in d.get_files():
		left[0] -= 1
		if left[0] < 0:
			return out
		out += maxi(0, FileAccess.get_size(path + "/" + f))
	for sub in d.get_directories():
		if not d.is_link(sub):
			out += _folder(path + "/" + sub, left)
	return out
