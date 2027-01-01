class_name WidgetFacts
extends RefCounted
## What the widgets say, worked out once per scan. No theme in here.

## The game played last, or null.
var last: Game
## Most played first, only games that were played.
var top: Array[Game] = []
var total_minutes := 0
## Minutes on each of the last seven days, today last, and their first letters.
var week: Array[int] = [0, 0, 0, 0, 0, 0, 0]
var week_letters: Array[String] = []
var week_minutes := 0
## Minutes on each day of the last year or so, today last, and the number of
## today and of the first day Uchii knows about, see PlayLog.
var days: Array[int] = []
var today := 0
var known_from := 0
## Games with some achievements unlocked but not all, the closest first.
var near: Array[Game] = []
## `[percent, charging, plugged in]` and the minutes left, -1 when not known.
var battery := [-1, false, false]
var minutes_left := -1
## As Photos and Retro give them.
var photo := {}
var retro := {}
## Why `retro` is empty, see Retro.missing.
var no_retro := "none"


static func from(games: Array[Game], log: PlayLog, now: int, offset: int) -> WidgetFacts:
	var f := WidgetFacts.new()
	f.total_minutes = minutes_of(games)
	for g in games:
		if g.last_played > (f.last.last_played if f.last else 0):
			f.last = g
		if g.minutes > 0:
			f.top.append(g)
		if g.unlocked > 0 and g.unlocked < g.achievements:
			f.near.append(g)
	f.near.sort_custom(func(a: Game, b: Game) -> bool: return float(a.unlocked) / a.achievements > float(b.unlocked) / b.achievements)
	f.top.sort_custom(func(a: Game, b: Game) -> bool: return a.minutes > b.minutes)
	f.today = PlayLog.day_number(now, offset)
	f.known_from = log.known_from(now, offset)
	f.days = log.last_days(PlayDays.MOST, now, offset)
	f.week = f.days.slice(-7)
	for m in f.week:
		f.week_minutes += m
	for back in range(6, -1, -1):
		f.week_letters.append("SMTWTFS"[Time.get_datetime_dict_from_unix_time(now + offset - back * 86400).weekday])
	return f


static func minutes_of(games: Array[Game]) -> int:
	return games.reduce(func(sum: int, g: Game) -> int: return sum + g.minutes, 0)


static func hours(minutes: int) -> String:
	if minutes <= 0:
		return "0 h"
	if minutes < 60:
		return "%d min" % minutes
	return ("%.1f h" % (minutes / 60.0) if minutes < 600 else "%d h" % (minutes / 60.0)).replace(".0 h", " h")
