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
			var file := "user://art/%s/%s/%s" % [g.store, g.id, NAMES[part]]
			if SafeFile.is_there(file):
				g.set(part, file)
				_tell.call_deferred(g)
			elif not FileAccess.file_exists(file + ".none"):
				_queue.append([g, part, file])
	_of = _queue.size()
	_tell_far()
	_next()


func stop() -> void:
	_queue.clear()
	_tell_far()


func _tell_far() -> void:
	going.emit(_of - _queue.size(), _of)


func _tell(g: Game) -> void:
	got.emit(g)


func _next() -> void:
	while _now.is_empty() and not _queue.is_empty():
		_now = _queue.pop_front()
		if request(_now[0].art_urls[_now[1]]) != OK:
			_now = []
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
	if code == 200 and not body.is_empty():
		if not SafeFile.write(file, body):
			# The next one would not fit either.
			stop()
			stopped.emit("full")
			return
		g.set(part, file)
		got.emit(g)
	elif code == 404:
		# Remember that there is none, so it is not asked for at every start.
		SafeFile.write(file + ".none", PackedByteArray())
	_tell_far()
	_next()
