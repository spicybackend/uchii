class_name PlayLog
extends RefCounted
## Minutes played per day. Steam and Heroic only keep a total for each game,
## so this notes how much each total grew, on the day the game was last played.

const KEEP_DAYS := 400

var path := ""
## The last known total of each game, and minutes by day and game.
var _seen := {}
var _days := {}


func _init(file := "user://play_log.json") -> void:
	path = file
	if not FileAccess.file_exists(path):
		return
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) == OK and j.data is Dictionary:
		_seen = j.data.seen if j.data.get("seen") is Dictionary else {}
		_days = j.data.days if j.data.get("days") is Dictionary else {}


## `offset`: seconds the local time is ahead of UTC.
func note(games: Array[Game], now: int, offset: int) -> void:
	var changed := false
	for g in games:
		var key := g.key()
		# Uchii counts ROM games itself, from nothing. The many never played
		# are not worth a line each.
		var before: Variant = _seen.get(key, 0 if g.store == "rom" else null)
		if (before is float or before is int) and int(before) == g.minutes:
			continue
		changed = true
		_seen[key] = g.minutes
		# The first sight of a game says nothing about when it was played.
		if not (before is float or before is int) or g.minutes < int(before):
			continue
		var day := _date(g.last_played if g.last_played > 0 and g.last_played <= now else now, offset)
		if not _days.get(day) is Dictionary:
			_days[day] = {}
		_days[day][key] = int(_days[day].get(key, 0)) + g.minutes - int(before)
	if not changed:
		return
	var oldest := _date(now - KEEP_DAYS * 86400, offset)
	for day: String in _days.keys():
		if day < oldest:
			_days.erase(day)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"seen": _seen, "days": _days}))


## Minutes on each of the last `count` days, today last.
func last_days(count: int, now: int, offset: int) -> Array[int]:
	var out: Array[int] = []
	for back in range(count - 1, -1, -1):
		var sum := 0
		var day: Variant = _days.get(_date(now - back * 86400, offset))
		if day is Dictionary:
			for m: Variant in day.values():
				sum += int(m) if m is float or m is int else 0
		out.append(sum)
	return out


static func _date(unix: int, offset: int) -> String:
	return Time.get_date_string_from_unix_time(unix + offset)
