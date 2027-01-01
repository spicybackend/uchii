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
## The last known total of each game, for each Steam account, and minutes by day
## and game.
var _seen := {}
## When a game was first seen without any play time. It may only have been a bad
## look: what was played before that is not new.
var _none := {}
var _days := {}
## The first day it kept count, "" when that was never noted.
var _since := ""
## Something holds the file, so nobody knows what was counted already.
var _is_held := false


func _init(file := "user://play_log.json") -> void:
	path = file
	_read()


func _read() -> void:
	var all: Variant = SafeFile.json_or_null(path)
	_is_held = all == null
	var j: Dictionary = all if all != null else {}
	_seen = j.seen if j.get("seen") is Dictionary else {}
	_none = j.none if j.get("none") is Dictionary else {}
	_days = j.days if j.get("days") is Dictionary else {}
	_since = j.since if j.get("since") is String and is_date(j.since) else ""


## `offset`: seconds the local time is ahead of UTC.
func note(games: Array[Game], now: int, offset: int) -> void:
	if _is_held:
		_read()
	if _is_held:
		return
	var changed := false
	var today := date(day_number(now, offset))
	if today >= FIRST_DAY and (_since == "" or today < _since):
		_since = _first_known(today)
		changed = true
	for g in games:
		var key := g.key()
		# Each account has a total of its own.
		var mark := key if g.steam_user == "" else key + "@" + g.steam_user.get_file()
		# Uchii counts ROM games itself, from nothing. The many never played
		# are not worth a line each.
		var before: Variant = _seen.get(mark, 0 if g.store == "rom" else null)
		var is_known := before is float or before is int
		# No total goes back to nothing: a file could not be read just now.
		if is_known and (g.minutes == 0 or int(before) == g.minutes):
			continue
		changed = true
		_seen[mark] = g.minutes
		if mark != key:
			# From before the accounts were kept apart.
			_seen.erase(key)
		if not is_known and g.minutes == 0:
			_none[mark] = now
		var none_at: Variant = _none.get(mark) if g.minutes > 0 else null
		if g.minutes > 0:
			_none.erase(mark)
		# The first sight of a game says nothing about when it was played.
		if not is_known or g.minutes < int(before) or (none_at is float or none_at is int) and g.last_played < int(none_at):
			continue
		var grown := g.minutes - int(before)
		if none_at != null:
			grown = mini(grown, ceili((now - int(none_at)) / 60.0))
		var day := date(day_number(g.last_played if g.last_played > 0 and g.last_played <= now else now, offset))
		if not _days.get(day) is Dictionary:
			_days[day] = {}
		_days[day][key] = int(_days[day].get(key, 0)) + grown
	if not changed:
		return
	var noted: Array = _days.keys()
	noted.sort()
	for day: String in noted.slice(0, maxi(0, noted.size() - KEEP_DAYS)):
		_days.erase(day)
	SafeFile.write_text(path, JSON.stringify({"seen": _seen, "none": _none, "days": _days, "since": _since}))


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
