class_name PlayDays
extends RefCounted
## The days of the widget Play calendar, as a table: a column for each week, a
## row for each day of the week, today in the last column. Only counting in
## here; DayPlan says where it goes and DayChart draws it.

## Whole weeks, so that the table does not change its shape from day to day, and
## at least as long as they say. The long ones can be cut into equal parts.
const TIMES := {
	"month": {"name": "Month", "weeks": 5, "words": "in a month"},
	"quarter": {"name": "3 months", "weeks": 14, "words": "in 3 months"},
	"half": {"name": "6 months", "weeks": 28, "words": "in 6 months"},
	"year": {"name": "Year", "weeks": 54, "words": "in a year"},
}
const MOST := 54 * 7
## What stays readable in each size, and what it shows until the player chooses.
const FITS := {"S": ["month"], "M": ["month", "quarter"], "L": ["month", "quarter", "half", "year"], "XL": ["half", "year"]}
const USUAL := {"S": "month", "M": "quarter", "L": "half", "XL": "year"}
## A square gets stronger above none, half an hour, one hour and two hours.
const STEPS: Array[int] = [0, 30, 60, 120]
const MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "June", "July", "Aug", "Sept", "Oct", "Nov", "Dec"]
## Instead of a strength: not here yet, and before Uchii kept count.
const LATER := -2
const UNKNOWN := -1

var weeks := 0
## Days are numbers, as in PlayLog. The first one is at the top left.
var first := 0
var today := 0
var known_from := 0
var _week_start := 1
var _minutes: Array[int] = []


func _init(facts: WidgetFacts, time: String, week_start: int) -> void:
	weeks = TIMES[time].weeks
	today = facts.today
	known_from = facts.known_from
	_week_start = week_start
	_minutes = facts.days
	first = today - posmod(weekday(today) - week_start, 7) - (weeks - 1) * 7


## The time that `size` can show and that is closest to the one chosen.
static func fitting(time: String, size: String) -> String:
	var all: Array = TIMES.keys()
	if not TIMES.has(time):
		return USUAL[size]
	var out: String = FITS[size][0]
	for one: String in FITS[size]:
		if absi(all.find(one) - all.find(time)) < absi(all.find(out) - all.find(time)):
			out = one
	return out


## From 0, nothing played, to 4.
static func strength(minutes: int) -> int:
	return STEPS.filter(func(above: int) -> bool: return minutes > above).size()


## 0 is Sunday. Day 0, the first of January 1970, was a Thursday.
static func weekday(day: int) -> int:
	return posmod(day + 4, 7)


func minutes_on(day: int) -> int:
	var at := _minutes.size() - 1 - (today - day)
	return _minutes[at] if day <= today and at >= 0 else 0


func level(week: int, row: int) -> int:
	var day := first + week * 7 + row
	if day > today:
		return LATER
	return UNKNOWN if day < known_from else strength(minutes_on(day))


func total() -> int:
	var sum := 0
	for day in range(first, today + 1):
		sum += minutes_on(day)
	return sum


## What the total is about. Not "in a year" while Uchii only knows some days.
func words(time: String) -> String:
	if known_from <= first:
		return TIMES[time].words
	return "today" if known_from >= today else "since %d %s" % [_date(known_from).day, month(known_from)]


## The row of a day of the week.
func row_of(day_of_week: int) -> int:
	return posmod(day_of_week - _week_start, 7)


## The names of the months that begin in the weeks from `from` to before `to`, by
## their week.
func months(from: int, to: int) -> Dictionary:
	var out := {}
	for week in range(from, to):
		var last := first + week * 7 + 6
		var date := _date(last)
		if date.day <= 7 and last - date.day + 1 <= today:
			out[week] = MONTHS[date.month - 1]
	return out


static func month(day: int) -> String:
	return MONTHS[_date(day).month - 1]


static func _date(day: int) -> Dictionary:
	return Time.get_date_dict_from_unix_time(day * 86400)
