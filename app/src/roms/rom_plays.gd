class_name RomPlays
extends RefCounted
## When and how long each ROM game was played. No store keeps that for them,
## so Uchii does. Nor does Epic's launcher, so its games have such a file too.

var path := ""
var _plays := {}


func _init(file := "user://rom_plays.json") -> void:
	path = file
	if FileAccess.file_exists(path):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		_plays = j if j is Dictionary else {}


## Puts what is known on each game.
func dress(games: Array[Game]) -> void:
	for g in games:
		var p: Variant = _plays.get(g.key())
		if p is Dictionary:
			g.minutes = int(_number(p.get("seconds")) / 60)
			g.last_played = int(_number(p.get("last")))


## Adds one time of playing. A few seconds are no play: it did not start.
func add(g: Game, seconds: int, now: int) -> void:
	if seconds < 10:
		return
	var p: Variant = _plays.get(g.key())
	var before := _number(p.get("seconds")) if p is Dictionary else 0.0
	_plays[g.key()] = {"seconds": before + seconds, "last": now}
	# Beside it first, so a crash cannot leave half a file.
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_plays))
		f.close()
		DirAccess.rename_absolute(path + ".new", path)


static func _number(v: Variant) -> float:
	return float(v) if v is float or v is int else 0.0
