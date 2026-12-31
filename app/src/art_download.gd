class_name ArtDownload
extends HTTPRequest
## Fetches art that is not on this computer from the store's own image
## server, once, one file at a time.

signal got(game: Game)
signal busy(game: Game, on: bool)
## Over when both are the same.
signal going(done: int, of: int)
## It ended before all were here: "offline" or "full".
signal stopped(how: String)

const NAMES := {"hero": "library_hero.jpg", "cover": "library_600x900.jpg", "logo": "logo.png"}

var _queue: Array = []
var _now: Array = []
var _of := 0
## Keys of the games that got a picture from `fetch`.
var found := {}
## The next one waits as long as this says so.
var is_paused := func() -> bool: return false


func _ready() -> void:
	use_threads = true
	timeout = 15
	request_completed.connect(_finished)


func fill(games: Array[Game]) -> void:
	# What waits belongs to the scan before this one.
	_queue.clear()
	for g in games:
		for part: String in NAMES:
			if g.get(part) != "" or not g.art_urls.has(part) or not Game.safe_id(g.id):
				continue
			var file := file_of(g, part)
			if SafeFile.is_there(file):
				g.set(part, file)
				_tell.call_deferred(g)
			elif not FileAccess.file_exists(file + ".none"):
				_queue.append([g, part, file])
	_of = _queue.size()
	_tell_far()
	_next()


## The same for a list the player chose from, see CoverRun: what is missing,
## also where the store had none before, or with `again` what was fetched from
## there already. That stays until the next one is written.
func fetch(games: Array[Game], again: bool) -> void:
	_queue.clear()
	found = {}
	for g in games:
		for part: String in NAMES:
			if g.art_urls.has(part) and Game.safe_id(g.id) and (is_ours(g, part) if again else g.get(part) == ""):
				_queue.append([g, part, file_of(g, part)])
	_of = _queue.size()
	_tell_far()
	_next()


static func file_of(g: Game, part: String) -> String:
	return "user://art/%s/%s/%s" % [g.store, g.id, NAMES[part]]


## Uchii fetched this picture. Others belong to the store or the player.
static func is_ours(g: Game, part: String) -> bool:
	return g.get(part) == file_of(g, part)


func stop() -> void:
	_queue.clear()
	_tell_far()


func _tell_far() -> void:
	going.emit(_of - _queue.size(), _of)


func _tell(g: Game) -> void:
	got.emit(g)


func _next() -> void:
	if is_paused.call() and not _queue.is_empty():
		get_tree().create_timer(2.0).timeout.connect(_next)
		return
	while _now.is_empty() and not _queue.is_empty():
		_now = _queue.pop_front()
		if request(_now[0].art_urls[_now[1]]) != OK:
			_now = []
			# Or a last one that cannot be asked for would never be over.
			_tell_far()
		else:
			busy.emit(_now[0], true)


func _finished(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var g: Game = _now[0]
	var part: String = _now[1]
	var file: String = _now[2]
	_now = []
	busy.emit(g, false)
	if result != RESULT_SUCCESS:
		# Offline: leave the rest for next time.
		stop()
		stopped.emit("offline")
		return
	if code == 200 and Art.is_picture(body):
		if not SafeFile.write(file, body):
			# The next one would not fit either.
			stop()
			stopped.emit("full")
			return
		g.set(part, file)
		found[g.key()] = true
		got.emit(g)
	elif code == 404 and not SafeFile.is_there(file):
		# Remember that there is none, so it is not asked for at every start.
		SafeFile.write(file + ".none", PackedByteArray())
	_tell_far()
	_next()
