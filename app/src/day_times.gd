class_name DayTimes
## When it gets dark and light by itself, for "Follows the time". In minutes
## since midnight.

const DARK := "look/dark_from"
const LIGHT := "look/light_from"
const STEP := 30
const DAY := 24 * 60


## `[dark from, light from]`. Never the same: there would be no day or no night.
static func both() -> Array[int]:
	var out: Array[int] = [_whole(Prefs.read(DARK)), _whole(Prefs.read(LIGHT))]
	return out if out[0] != out[1] else [Prefs.DEFAULTS[DARK], Prefs.DEFAULTS[LIGHT]] as Array[int]


static func _whole(minutes: int) -> int:
	@warning_ignore("integer_division")
	return posmod(minutes, DAY) / STEP * STEP


static func is_dark(t := Time.get_time_dict_from_system()) -> bool:
	var at := both()
	# How long it has been dark, against how long a night is. This way it does
	# not matter which of the two comes after midnight.
	return posmod(t.hour * 60 + t.minute - at[0], DAY) < posmod(at[1] - at[0], DAY)


## What `key` can be: every half hour but the time of the other one.
static func choices(key: String) -> Array:
	var other := both()[1 if key == DARK else 0]
	return range(0, DAY, STEP).filter(func(m: int) -> bool: return m != other)


static func now(key: String) -> int:
	return both()[0 if key == DARK else 1]


static func set_to(key: String, minutes: int) -> void:
	Prefs.write(key, minutes)


## As the clock shows it: "7:00 pm" or "19:00".
static func text(minutes: int) -> String:
	@warning_ignore("integer_division")
	return SystemStatus.clock({"hour": minutes / 60, "minute": minutes % 60})
