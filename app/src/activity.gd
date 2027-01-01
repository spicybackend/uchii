class_name Activity
extends Node
## What Uchii is busy with, what came of it, and what it needs the player for.
## It also decides what the status pill says about that, and for how long.

## Something started, moved on or ended.
signal changed
## What the pill has to show now, see `look`.
signal shows(what: Dictionary)
## The player has looked at what is needed, by id: worth keeping.
signal saw(needs: Array)

## What is over sooner than this is not worth a word.
const WAIT := 500
## How long the pill says that it worked, or that it did not.
const SAY := 4000
const SAY_PROBLEM := 8000
## So many are remembered.
const MOST := 20


class Task:
	var id := ""
	var title := ""
	## Whose covers, for example.
	var about := ""
	## "42 of 150"
	var far := ""
	## 0 to 1, or below 0 when nobody knows.
	var value := 0.0
	var stop := Callable()
	## Starts it once more after it was stopped, if that is possible.
	var again := Callable()
	var since := 0
	## The player started it. What Uchii starts by itself is only a ring.
	var asked := true
	## It is many things one after the other, and this is about the one now.
	var many: Many = null


## What a Task that is about many games says once the player opens it.
class Many:
	## The game now, or "" while there is none.
	var title := ""
	var detail := ""
	var value := 0.0
	## "Pivot Pup, then 87 more", or "" when it is the last.
	var next := ""
	var stop_title := ""
	var stop_detail := ""
	## Shorter words for the pill, if the title is long.
	var pill := ""

	## The name of the one after the one now, and how many come in all. Not all
	## names: this is made several times a second, for thousands of games.
	func then(title_: String, count: int) -> void:
		next = "" if count <= 0 else title_ if count == 1 else "%s, then %d more" % [title_, count - 1]


class Past:
	var id := ""
	## "good", "bad", "wait" for what may still come, or "stopped".
	var how := "good"
	var title := ""
	var detail := ""
	## Only the pill says this, beside the title.
	var more := ""
	## Unix time.
	var at := 0
	var again := Callable()
	## Opens what it is about.
	var show := Callable()
	## Says whether `again` or `show` would do something now.
	var can := Callable()
	## No dot stays for this one.
	var is_mild := false
	## Only the player can solve it, so it is said whatever they chose.
	var is_yours := false
	## The player has not looked at it, and a dot says so.
	var is_new := false


## Something only the player can do. It is worked out from how things are, so
## it goes when it is done, not when it was seen.
class Need:
	var id := ""
	## "question" or "bad".
	var how := "bad"
	var title := ""
	var detail := ""
	var does := ""
	var act := Callable()


var running: Array[Task] = []
var earlier: Array[Past] = []
var needs: Array[Need] = []
## Something went wrong that the player has not looked at.
var unseen := false
## The ids of the needs the player has looked at.
var seen_needs := []
## The list is open: what comes is seen there.
var is_open := false
## What there is to say waits: a game is in front, the pill is not in sight, or
## another window is in front.
var quiet := false:
	set(on):
		quiet = on
		_hold()
var hidden := false:
	set(on):
		hidden = on
		_hold()
var away := false:
	set(on):
		away = on
		_hold()
var clock := func() -> int: return Time.get_ticks_msec()
var unix := func() -> int: return int(Time.get_unix_time_from_system())

var _news: Array[Past] = []
var _until := 0
var _last := {}
var _beat := Timer.new()


func _ready() -> void:
	_beat.wait_time = 0.1
	_beat.timeout.connect(_tick)
	add_child(_beat)


# ---- what goes on


func find(id: String) -> Task:
	for t in running:
		if t.id == id:
			return t
	return null


## `id` started, or got further.
func go(id: String, title: String, about: String, far: String, value: float, stop := Callable(), again := Callable(), asked := true, many: Many = null) -> void:
	var t := find(id)
	if t == null:
		t = Task.new()
		t.id = id
		t.since = clock.call()
		running.append(t)
	t.title = title
	t.about = about
	t.far = far
	t.value = minf(value, 1.0)
	t.stop = stop
	t.again = again
	t.asked = asked
	t.many = many
	_moved()


## `id` is over, and there is nothing to say about it.
func drop(id: String) -> void:
	var t := find(id)
	if t:
		running.erase(t)
		_moved()


## `id` is over. `tell`: the pill says so.
func end(id: String, how: String, title: String, detail := "", again := Callable(), tell := true) -> void:
	var p := past(how, title, detail)
	p.again = again
	add(id, p, tell)


static func past(how: String, title: String, detail := "", more := "") -> Past:
	var p := Past.new()
	p.how = how
	p.title = title
	p.detail = detail
	p.more = more
	return p


## The same with everything a Past can hold. It takes the place of the last one
## with this id: the same trouble twice is one line.
func add(id: String, p: Past, tell := true) -> void:
	running.erase(find(id))
	earlier = earlier.filter(func(o: Past) -> bool: return o.id != id)
	_check_dot()
	p.id = id
	p.at = unix.call()
	earlier.push_front(p)
	if earlier.size() > MOST:
		earlier.resize(MOST)
	if tell:
		_tell(p, id)
	_moved()


## Only the pill says it. The list has it already, as something it needs. `id`:
## what it is about, see MessageKinds.
func say(id: String, how: String, title: String) -> void:
	_tell(past(how, title), id)
	_moved()


## A message the player does not want leaves its dot all the same. Two parts of
## Uchii can run into the same trouble: that is said once.
func _tell(p: Past, id: String) -> void:
	if not is_open:
		var is_said := _news.any(func(o: Past) -> bool: return o.how == "bad" and o.how == p.how and o.title == p.title)
		if MessageKinds.wants(id, p) and not is_said:
			_news.append(p)
		p.is_new = p.how == "bad" and not p.is_mild and p.id != ""
		unseen = unseen or p.is_new


## The dot goes with the last thing it was about.
func _check_dot() -> void:
	unseen = earlier.any(func(p: Past) -> bool: return p.is_new)


## What came of `id` before is not true any more.
func forget(id: String) -> void:
	if not earlier.any(func(p: Past) -> bool: return p.id == id):
		return
	earlier = earlier.filter(func(p: Past) -> bool: return p.id != id)
	_check_dot()
	if not _news.is_empty() and _news[0].id == id:
		_until = 0
	_news = _news.filter(func(p: Past) -> bool: return p.id != id)
	_moved()


## All that needs the player now.
func need(all: Array[Need]) -> void:
	var text := func(n: Need) -> Array: return [n.id, n.title, n.detail, n.does]
	var same := all.map(text) == needs.map(text)
	needs = all
	if is_open:
		_see_needs()
	if not same:
		_moved()


# ---- what the player does


## The word for what can be done about `item`, or "".
static func word(item: Variant) -> String:
	if item is Need:
		return item.does
	if item is Task:
		return "Stop" if item.stop.is_valid() else ""
	if item.can.is_valid() and not item.can.call():
		return ""
	if item.again.is_valid():
		return "Go on" if item.how == "stopped" else "Try again"
	return "Show" if item.show.is_valid() else ""


func act(item: Variant) -> void:
	if word(item) == "":
		return
	if item is Need:
		item.act.call()
	elif item is Task:
		stop(item)
	elif item.again.is_valid():
		again(item)
	else:
		item.show.call()


## The player ends it.
func stop(t: Task) -> void:
	if t not in running:
		return
	var call_ := t.stop
	var where := "Stopped" if t.far == "" else "Stopped at " + t.far
	# The line of many has the count in its words already.
	end(t.id, "stopped", t.title, where if t.about == "" or t.many else "%s, %s" % [t.about, where.to_lower()], t.again, false)
	if call_.is_valid():
		call_.call()


## The player starts it once more.
func again(p: Past) -> void:
	if p in earlier and p.again.is_valid() and word(p) != "":
		earlier.erase(p)
		_moved()
		p.again.call()


## The player looks at the list.
func see() -> void:
	for p in earlier:
		p.is_new = false
	unseen = false
	_news.clear()
	_until = 0
	_see_needs()
	_moved()


func _see_needs() -> void:
	var ids := needs.map(func(n: Need) -> String: return n.id)
	if ids != seen_needs:
		seen_needs = ids
		saw.emit(ids)


func is_empty() -> bool:
	return running.is_empty() and earlier.is_empty() and needs.is_empty()


## A few words for the row in the quick settings.
func summary() -> String:
	if not needs.is_empty():
		return "Needs you"
	if not running.is_empty():
		return "%d running" % running.size()
	return "Something went wrong" if unseen else ""


# ---- the pill


## `mark` is "", "ring", "good", "bad", "wait" or "dot"; `value` belongs to the
## ring; `text` and `more` are the words, if any.
func look() -> Dictionary:
	var now: int = clock.call()
	while not _is_held() and not _news.is_empty():
		var p := _news[0]
		if _until == 0:
			_until = now + _long(p)
		if now < _until:
			return {"mark": p.how, "value": 0.0, "text": p.title, "more": p.more}
		_news.pop_front()
		_until = 0
	var rings: bool = Prefs.read(MessageKinds.RING)
	var seen := running.filter(func(t: Task) -> bool: return now >= t.since + WAIT and (t.asked or rings))
	if seen.is_empty():
		var is_dot := unseen or needs.any(func(n: Need) -> bool: return n.id not in seen_needs)
		return {"mark": "dot" if is_dot else "", "value": 0.0, "text": "", "more": ""}
	# Words are for what the player started, and then the ring is about that.
	var asked := seen.filter(func(t: Task) -> bool: return t.asked)
	var of := asked if not asked.is_empty() else seen
	var out := {"mark": "ring", "value": 0.0, "text": "", "more": ""}
	for t: Task in of:
		out.value += t.value / of.size()
	if of.any(func(t: Task) -> bool: return t.value < 0.0):
		out.value = -1.0
	if not asked.is_empty():
		var one: Task = asked[0]
		out.text = "%d things going on" % asked.size() if asked.size() > 1 else one.many.pill if one.many and one.many.pill != "" else one.title
		out.more = asked[0].far if asked.size() == 1 else ""
	return out


static func _long(p: Past) -> int:
	return SAY_PROBLEM if p.how == "bad" else SAY


func _is_held() -> bool:
	return quiet or hidden or away


## News that was cut short is told once more, unless most of it was seen.
func _hold() -> void:
	if _is_held() and _until > 0:
		if _until - clock.call() < _long(_news[0]) / 2.0:
			_news.pop_front()
		_until = 0
	_tick()


func _moved() -> void:
	changed.emit()
	_tick()


func _tick() -> void:
	var now := look()
	if now != _last:
		_last = now
		shows.emit(now)
	if is_inside_tree():
		if running.is_empty() and (_news.is_empty() or _is_held()):
			_beat.stop()
		elif _beat.is_stopped():
			_beat.start()


# ---- when


## "11:36 am", "Yesterday" or "28 December". `offset`: seconds the local time is
## ahead of UTC.
static func when(at: int, now: int, offset: int) -> String:
	@warning_ignore("integer_division")
	var days := (now + offset) / 86400 - (at + offset) / 86400
	var t := Time.get_datetime_dict_from_unix_time(at + offset)
	if days <= 0:
		return SystemStatus.clock(t)
	return "Yesterday" if days == 1 else "%d %s" % [t.day, Game.MONTHS[t.month - 1]]


## The line below the title.
static func detail(item: Variant, now: int, offset: int) -> String:
	if item is Need:
		return item.detail
	if item is Task and item.many:
		return item.about
	if item is Task:
		return ", ".join([item.about, item.far].filter(func(s: String) -> bool: return s != ""))
	var time := when(item.at, now, offset)
	if item.detail == "":
		return time
	return item.detail + (" " if item.detail.right(1) in [".", "?"] else ", ") + time
