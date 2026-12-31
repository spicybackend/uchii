class_name SavesAsk
extends Node
## Asks the player's RomM server which saves it has, for the list of saves. It
## asks and nothing else: nothing is sent, fetched, noted or changed. Many games
## go into one question, and one question goes out at a time.

## Something is known about these files now.
signal answered(files: Array)
## Nothing is on its way any more: all is answered, or `problem` says why not.
signal ended

const MANY := 50
## One game with an odd answer spoils the question it is in, so that is asked
## again in halves. After so many odd ones in a row it is the server.
const MOST_ODD := 14


class Answer:
	## "ok", "gone" when the server does not know the file, or "broken". Only
	## with "ok" does an empty list mean that there is no save.
	var how := "ok"
	## The player's own SaveChannels for it.
	var channels := []
	## When it came, by the clock here and by the one of the server.
	var at := 0
	var at_there := 0


var api := RommSavesApi.new()
## `{ number of the file: Answer }`
var answers := {}
## What went wrong the last time, see RommWords, or "".
var problem := ""

## `{ number: true while it waits, false once it is asked }`
var _open := {}
## Lists of numbers, the first to be asked at the end of each.
var _lists := []
var _halves := []
var _now := []
var _odd := 0
var _is_due := false
## Goes up when what is on its way is not wanted any more.
var _turn := 0


func _init() -> void:
	add_child(api)


func is_busy() -> bool:
	return not _open.is_empty()


func is_open(file: int) -> bool:
	return _open.has(file)


## Asks for these before all others that still wait.
func want(files: Array) -> void:
	var some := []
	for f: int in files:
		if _open.get(f, true):
			_open[f] = true
			some.append(f)
	if some.is_empty():
		return
	some.reverse()
	_lists.push_front(some)
	problem = ""
	_is_due = _is_due or _now.is_empty()


func stop() -> void:
	_turn += 1
	_is_due = false
	_open.clear()
	_lists.clear()
	_halves.clear()
	_now = []
	_odd = 0
	api.stop()


func _next() -> void:
	_now = _halves.pop_front() if not _halves.is_empty() else _take()
	if _now.is_empty():
		ended.emit()
		return
	api.channels(_now, _got.bind(_turn))


func _take() -> Array:
	var out := []
	while out.size() < MANY and not _lists.is_empty():
		if _lists[0].is_empty():
			_lists.pop_front()
			continue
		var f: int = _lists[0].pop_back()
		if _open.get(f, false):
			_open[f] = false
			out.append(f)
	return out


func _got(how: String, channels: Variant, turn: int) -> void:
	if turn != _turn:
		return
	# One that is about something else makes no sense either.
	if how == "ok" and channels.any(func(c: SaveChannel) -> bool: return c.file not in _now):
		how = "broken"
	var some := _now
	_now = []
	if how == "ok":
		_odd = 0
		for f: int in some:
			_keep(f, how, channels.filter(func(c: SaveChannel) -> bool: return c.file == f))
	elif how in RommSaves.TROUBLE and how != "broken" or _odd >= MOST_ODD:
		stop()
		problem = how if how in RommSaves.TROUBLE else "broken"
		ended.emit()
		return
	else:
		_odd += 1
		if some.size() > 1:
			@warning_ignore("integer_division")
			var half := some.size() / 2
			_halves.push_front(some.slice(half))
			_halves.push_front(some.slice(0, half))
			some = []
		else:
			_keep(some[0], "gone" if how == "gone" else "broken", [])
	if not some.is_empty():
		answered.emit(some)
	# Not at once: answers of a fast server would come in one after the other
	# without a picture in between.
	_is_due = true


func _process(_delta: float) -> void:
	if _is_due:
		_is_due = false
		if _now.is_empty():
			_next()


func _keep(file: int, how: String, channels: Array) -> void:
	var a := Answer.new()
	a.how = how
	a.channels = channels
	a.at = int(Time.get_unix_time_from_system())
	a.at_there = api.now_there
	answers[file] = a
	_open.erase(file)
