class_name Activity
extends Node
## What Uchii is busy with, and what came of it. It also decides what the
## status pill says about that, and for how long.

## Something started, moved on or ended.
signal changed
## What the pill has to show now, see `look`.
signal shows(what: Dictionary)

## What is over sooner than this is not worth a word.
const WAIT := 500
## How long the pill says what started, that it worked, or that it did not.
const SAY := 4000
const SAY_PROBLEM := 8000
## So many are remembered.
const MOST := 8


class Task:
	var id := ""
	var title := ""
	## Whose covers, for example.
	var about := ""
	## "42 of 150"
	var far := ""
	## 0 to 1.
	var value := 0.0
	var stop := Callable()
	## Starts it once more after it was stopped, if that is possible.
	var again := Callable()
	var since := 0


class Past:
	## "good", "bad" or "stopped".
	var how := "good"
	var title := ""
	var detail := ""
	var again := Callable()


var running: Array[Task] = []
var earlier: Array[Past] = []
## Something went wrong that the player has not looked at.
var unseen := false
## A game is in front: what there is to say waits.
var quiet := false:
	set(on):
		quiet = on
		_tick()
var clock := func() -> int: return Time.get_ticks_msec()

var _news: Array[Past] = []
var _until := 0
var _last := {}
var _beat := Timer.new()


func _ready() -> void:
	_beat.wait_time = 0.1
	_beat.timeout.connect(_tick)
	add_child(_beat)


func find(id: String) -> Task:
	for t in running:
		if t.id == id:
			return t
	return null


## `id` started, or got further.
func go(id: String, title: String, about: String, far: String, value: float, stop := Callable(), again := Callable()) -> void:
	var t := find(id)
	if t == null:
		t = Task.new()
		t.id = id
		t.since = clock.call()
		running.append(t)
	t.title = title
	t.about = about
	t.far = far
	t.value = clampf(value, 0.0, 1.0)
	t.stop = stop
	t.again = again
	_moved()


## `id` is over, and there is nothing to say about it.
func drop(id: String) -> void:
	var t := find(id)
	if t:
		running.erase(t)
		_moved()


## `id` is over. `tell`: the pill says so.
func end(id: String, how: String, title: String, detail := "", again := Callable(), tell := true) -> void:
	running.erase(find(id))
	var p := Past.new()
	p.how = how
	p.title = title
	p.detail = detail
	p.again = again
	earlier.push_front(p)
	if earlier.size() > MOST:
		earlier.resize(MOST)
	if tell:
		_news.append(p)
		unseen = unseen or how == "bad"
	_moved()


## The player ends it.
func stop(t: Task) -> void:
	if t not in running:
		return
	var call_ := t.stop
	end(t.id, "stopped", t.title, "Stopped at " + t.far if t.about == "" else "%s, stopped at %s" % [t.about, t.far], t.again, false)
	if call_.is_valid():
		call_.call()


## The player starts it once more.
func again(p: Past) -> void:
	if p in earlier and p.again.is_valid():
		earlier.erase(p)
		_moved()
		p.again.call()


## The player looks at the list.
func see() -> void:
	unseen = false
	_news.clear()
	_until = 0
	_moved()


func is_empty() -> bool:
	return running.is_empty() and earlier.is_empty()


## A few words for the row in the quick settings.
func summary() -> String:
	if not running.is_empty():
		return "%d running" % running.size()
	return "Something went wrong" if unseen else ""


## `mark` is "", "ring", "good", "bad" or "dot"; `value` belongs to the ring;
## `text` and `more` are the words, if any.
func look() -> Dictionary:
	var now: int = clock.call()
	while not quiet and not _news.is_empty():
		var p := _news[0]
		if _until == 0:
			_until = now + (SAY_PROBLEM if p.how == "bad" else SAY)
		if now < _until:
			return {"mark": p.how, "value": 0.0, "text": p.title, "more": "See Activity" if p.how == "bad" else ""}
		_news.pop_front()
		_until = 0
	var seen := running.filter(func(t: Task) -> bool: return now >= t.since + WAIT)
	if seen.is_empty():
		return {"mark": "dot" if unseen else "", "value": 0.0, "text": "", "more": ""}
	var out := {"mark": "ring", "value": 0.0, "text": "", "more": ""}
	for t: Task in seen:
		out.value += t.value / seen.size()
	if seen.any(func(t: Task) -> bool: return now < t.since + WAIT + SAY):
		out.text = seen[0].title if seen.size() == 1 else "%d things going on" % seen.size()
		out.more = seen[0].far if seen.size() == 1 else ""
	return out


func _moved() -> void:
	changed.emit()
	_tick()


func _tick() -> void:
	var now := look()
	if now != _last:
		_last = now
		shows.emit(now)
	if is_inside_tree():
		if running.is_empty() and _news.is_empty():
			_beat.stop()
		elif _beat.is_stopped():
			_beat.start()
