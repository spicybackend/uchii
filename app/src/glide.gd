class_name Glide
extends RefCounted
## Lets a list roll on for a moment after a finger has let go of it, as fast as
## the finger was. Along one way only; times are in seconds.
## In Game Mode a finger arrives as a mouse, so dragging with one rolls on too.

## How soon it slows down. It rolls on for the speed divided by this.
const BRAKE := 3.5
const FASTEST := 5000.0
## Slower than this it does not start, and slower than that it ends.
const LEAST := 90.0
const STILL := 20.0
## Only the end of the way counts, and a finger that rested does not throw.
const LOOK_BACK := 0.1
const RESTED := 0.06

## How fast the list moves now, against the way of the finger.
var speed := 0.0
## `[time, place]` of the finger, the last ones.
var _way: Array[Vector2] = []


## A finger comes down. True when it catches a list that was rolling: then it
## means nothing else.
func catch_at(at: float, now := _now()) -> bool:
	var rolled := speed != 0.0
	speed = 0.0
	_way.assign([Vector2(now, at)])
	return rolled


func follow(at: float, now := _now()) -> void:
	_way.append(Vector2(now, at))
	while _way.size() > 2 and now - _way[0].x > LOOK_BACK:
		_way.pop_front()


## The finger is gone. True when the list rolls on.
func let_go(now := _now()) -> bool:
	speed = 0.0
	if _way.size() > 1 and now - _way[-1].x < RESTED:
		var way := _way[-1] - _way[0]
		speed = clampf(-way.y / maxf(way.x, 0.008), -FASTEST, FASTEST)
		if absf(speed) < LEAST:
			speed = 0.0
	_way.clear()
	return speed != 0.0


## How far to move for this frame.
func step(delta: float) -> float:
	var slower := exp(-BRAKE * delta)
	var by := speed * (1.0 - slower) / BRAKE
	speed *= slower
	if absf(speed) < STILL:
		speed = 0.0
	return by


static func _now() -> float:
	return Time.get_ticks_usec() / 1000000.0
