class_name GameLooks
extends RefCounted
## Follows each look for games, and says what came of it: the games that are
## here now and were not before.

const ID := "look"
const PARTS := {"stores": "Steam and Epic", "roms": "Emulated games"}

## Opens the page or tile of a game, by its key and system.
var open := Callable()
## Whether a game with this key is still there.
var has := Callable()
## Whether the player hides where a game is from: then it is no news.
var is_hidden := func(_g: Game) -> bool: return false

var _activity: Activity
## `{ part: { key or path: true } }`, without a part that was never looked at:
## the first time everything would be new.
var _before := {}
var _waits: Array[String] = []
var _asked := false
## Gives `[title, detail]` instead of the number of new games, if anything.
var _words := Callable()
var _new: Array[Game] = []


func _init(activity: Activity) -> void:
	_activity = activity


## The player wants to know: these parts are looked at next.
func ask(parts: Array[String], words := Callable()) -> void:
	_asked = true
	_words = words
	for p in parts:
		begin(p)


func begin(part: String) -> void:
	if part not in _waits:
		_waits.append(part)
	_say()


## `last` is false when another look at the same follows at once.
func done(part: String, games: Array[Game], last := true) -> void:
	var now := {}
	for g in games:
		now[g.key()] = true
		if g.path != "":
			now[g.path] = true
	if _before.has(part):
		var was: Dictionary = _before[part]
		for g in games:
			# With another answer for its folder a file is another game by key, but
			# not a new one. A download from the player's server was told already.
			if not was.has(g.key()) and not was.has(g.path) and RommRecord.of(g).is_empty() and not is_hidden.call(g):
				_new.append(g)
	_before[part] = now
	if not last:
		return
	_waits.erase(part)
	if _waits.is_empty():
		_end()
	else:
		_say()


func _say() -> void:
	_activity.go(ID, "Looking for games", "", PARTS[_waits[0]], -1.0, Callable(), Callable(), _asked)


func _end() -> void:
	var asked := _asked
	var words: Array = _words.call() if _words.is_valid() else []
	var new := _new
	_asked = false
	_words = Callable()
	_new = []
	if not words.is_empty():
		_activity.end(ID, "good", words[0], words[1])
	elif not new.is_empty():
		_activity.drop(ID)
		_activity.add("new/%d" % Time.get_ticks_usec(), _found(new))
	elif asked:
		# An answer, but nothing to remember.
		_activity.drop(ID)
		_activity.say(ID, "good", "No new games")
	else:
		_activity.drop(ID)


func _found(new: Array[Game]) -> Activity.Past:
	var from: Array[String] = []
	for g in new:
		if g.store_name() not in from:
			from.append(g.store_name())
	var where := ", ".join(from.slice(0, 2)) + (" and more" if from.size() > 2 else "")
	var first := new[0]
	var p := Activity.past("good", "%d new games" % new.size(), where)
	if new.size() == 1:
		p = Activity.past("good", "One new game", "%s, %s" % [first.plain_title(), where], RommWords.title(first))
	p.show = func() -> void: open.call(first.key(), first.system)
	p.can = func() -> bool: return has.call(first.key())
	return p
