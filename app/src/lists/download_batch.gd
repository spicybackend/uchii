class_name DownloadBatch
extends RefCounted
## Many downloads the player asked for at once. Activity has one line for them
## and one message at the end, not one for each.

## So many that wait when Uchii opens count as one batch too.
const MANY := 3

var of := 0
var came := 0
## Bytes of all of them, and of those that are here.
var bytes := 0
var bytes_here := 0
## Those that did not work, and why the first one did not.
var lost: Array[Game] = []
var why := ""
## One of them found no room.
var is_full := false

## `{ name of the download: its game }`
var _waits := {}


func begin(games: Array[Game]) -> void:
	if _waits.is_empty():
		of = 0
		came = 0
		bytes = 0
		bytes_here = 0
		lost = []
		why = ""
		is_full = false
	for g: RommGame in games:
		if not has(g):
			_waits[_id(g)] = g
			of += 1
			bytes += g.size


static func _id(g: RommGame) -> String:
	return g.system + "/" + g.name_there


func has(g: Game) -> bool:
	return g is RommGame and _waits.has(_id(g))


func waiting() -> int:
	return _waits.size()


## The first one that waits behind `g`, or null.
func after(g: RommGame) -> RommGame:
	for id: String in _waits:
		if id != _id(g):
			return _waits[id]
	return null


func is_over() -> bool:
	return _waits.is_empty()


## How far all of them are while `got` bytes of the one now are here. Those that
## did not work are not waited for.
func value(got: int) -> float:
	return (bytes_here + got) / maxf(1.0, bytes)


## "48 of 137 here, 1.9 GB of 5.2 GB"
func about(got: int) -> String:
	return "%d of %d here, %s%s of %s" % [came, of, "%d did not arrive, " % lost.size() if not lost.is_empty() else "", RommWords.size(bytes_here + got), RommWords.size(bytes)]


func games() -> Array[Game]:
	var out: Array[Game] = []
	out.assign(_waits.values())
	return out


## Each gives true when the game was one of these.
func arrived(g: RommGame) -> bool:
	came += 1 if has(g) else 0
	bytes_here += g.size if has(g) else 0
	return _waits.erase(_id(g))


func failed(g: RommGame, reason: String) -> bool:
	if not has(g):
		return false
	lost.append(g)
	bytes -= g.size
	why = reason if why == "" else why
	is_full = is_full or RommDownload.is_full(reason)
	return _waits.erase(_id(g))


func stopped(g: RommGame) -> bool:
	of -= 1 if has(g) else 0
	bytes -= g.size if has(g) else 0
	return _waits.erase(_id(g))


## `[how, title, detail]` once it is over, or empty when there is nothing to say.
func words() -> Array:
	var here := "%s %s here" % [GameShelf.count(came), "is" if came == 1 else "are"]
	if not lost.is_empty():
		return ["bad", "%s did not arrive" % GameShelf.count(lost.size()), (here + ". " if came > 0 else "") + why + " Not here: " + RommWords.names(lost.map(func(g: Game) -> String: return g.plain_title()))]
	return ["good", here, "From your server"] if came > 0 else []
