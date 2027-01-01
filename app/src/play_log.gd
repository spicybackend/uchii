class_name PlayLog
extends RefCounted
## Minutes played per day. All there is of each game is a total, so this notes
## how much each total grew, on the day the game was last played.

## Days that were played on, the newest. By number and not by age: a clock that
## jumps ahead for a moment would make all of them old.
const KEEP_DAYS := 400
## Uchii did not exist before. A clock that says so is not set yet.
const FIRST_DAY := "2026-12-01"

var path := ""
## The last known total of each game, and minutes by day and game.
var _seen := {}
var _days := {}
## The first day it kept count, "" when that was never noted.
var _since := ""


func _init(file := "user://play_log.json") -> void:
	path = file
	var at := SafeFile.find(path)
	if not FileAccess.file_exists(at):
		return
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(at)) == OK and j.data is Dictionary:
		_seen = j.data.seen if j.data.get("seen") is Dictionary else {}
		_days = j.data.days if j.data.get("days") is Dictionary else {}
		_since = j.data.since if j.data.get("since") is String and is_date(j.data.since) else ""


## `offset`: seconds the local time is ahead of UTC.
func note(games: Array[Game], now: int, offset: int) -> void:
	var changed := false
	var today := date(day_number(now, offset))
	if today >= FIRST_DAY and (_since == "" or today < _since):
		_since = _first_known(today)
		changed = true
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
		var day := date(day_number(g.last_played if g.last_played > 0 and g.last_played <= now else now, offset))
		if not _days.get(day) is Dictionary:
			_days[day] = {}
		_days[day][key] = int(_days[day].get(key, 0)) + g.minutes - int(before)
	if not changed:
		return
	var noted: Array = _days.keys()
	noted.sort()
	for day: String in noted.slice(0, maxi(0, noted.size() - KEEP_DAYS)):
		_days.erase(day)
	SafeFile.write_text(path, JSON.stringify({"seen": _seen, "days": _days, "since": _since}))


## Minutes on each of the last `count` days, today last.
func last_days(count: int, now: int, offset: int) -> Array[int]:
	var out: Array[int] = []
	var today := day_number(now, offset)
	for back in range(count - 1, -1, -1):
		var sum := 0
		var day: Variant = _days.get(date(today - back))
		if day is Dictionary:
			for m: Variant in day.values():
				sum += int(m) if m is float or m is int else 0
		out.append(sum)
	return out


## The number of the first day it can say something about. Before that nobody
## knows whether something was played.
func known_from(now: int, offset: int) -> int:
	return number_of(_first_known(date(day_number(now, offset))))


## The first day in the notes, which files from before `since` have too.
func _first_known(today: String) -> String:
	var first := today if _since == "" or _since > today else _since
	for day: Variant in _days:
		if day is String and is_date(day) and day >= FIRST_DAY and day < first:
			first = day
	return first


## Days are counted by the calendar, never in seconds back from now: with
## summer time some have 23 or 25 hours.
static func day_number(now: int, offset: int) -> int:
	return floori((now + offset) / 86400.0)


static func date(number: int) -> String:
	return Time.get_date_string_from_unix_time(number * 86400)


static func number_of(day: String) -> int:
	return floori(Time.get_unix_time_from_datetime_string(day) / 86400.0)


static func is_date(text: String) -> bool:
	return text.length() == 10 and text[4] == "-" and text[7] == "-" and text.replace("-", "").is_valid_int()
