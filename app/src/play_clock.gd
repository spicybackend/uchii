class_name PlayClock
extends RefCounted
## How long a game was played, without the time this device slept.
##
## On Linux Godot's clock stands still during sleep. On Windows it goes on, and
## nothing there says how long the sleep was. So this adds up the time between
## looks: nobody looked while the device slept, and of a gap that long only a
## part counts. Uchii looks every second, and less often behind a game, so the
## limit is far above that: time that was really played is never cut off.

## The most that one gap counts, in milliseconds.
const LONGEST := 30000

var clock := func() -> int: return Time.get_ticks_msec()
var counts_sleep := OS.get_name() == "Windows"
var _at := 0
var _sum := 0


func start() -> void:
	_at = clock.call()
	_sum = 0


## Milliseconds since the start. This is also the look, so call it often.
func look() -> int:
	var now: int = clock.call()
	_sum += mini(now - _at, LONGEST) if counts_sleep else now - _at
	_at = now
	return _sum
