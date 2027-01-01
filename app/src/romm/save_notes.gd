class_name SaveNotes
extends RefCounted
## What Uchii remembers about each save it keeps on the server: what was here
## and there when they were last the same. If this is lost, every save counts as
## seen for the first time, so the player is asked rather than anything
## replaced.

const FILE := "user://romm/saves.json"
const FORMAT := 1
## Each game: `name` is the game's file on the server, and `key` that of the
## game here. `channel` and `id` are the snapshot we had last, `was` the save
## and state here then. `tried` is what we sent without knowing yet whether it
## arrived. `branch` is `[number, save, state]` of ours that stands beside
## another. `waits`: something may have to be sent. `ask` is what the player
## has to choose about, `{ id, by, ago, asked, here, why, states }`. `pins` are snapshots that
## have to be kept there. `placing`: see SavePlace. `states`: they were looked
## at too when `was` was noted. `card`: the file of the memory card `was` was on, for
## a PlayStation 2; "" before version 0.8.1. `gone`: the player has deleted the
## save from that card since.
## `why`: what kept it here the last time, see SaveUnit.Here.
const EMPTY := {"name": "", "key": "", "choice": "", "channel": "", "id": 0, "was": [], "tried": [], "branch": [], "waits": false, "ask": {}, "pins": [], "placing": {}, "states": false, "card": "", "gone": false, "why": ""}

## The server all this is about.
var server := ""
var last := 0

var _file: String
var _games := {}


func _init(file := FILE) -> void:
	_file = file
	var j := SafeFile.json(file)
	if j.get("format") != float(FORMAT) or not j.get("games") is Dictionary:
		return
	server = StoreFiles.text(j, "server")
	last = RommApi.whole(j.get("last"))
	for id: String in j.games:
		if j.games[id] is Dictionary:
			_games[id] = _read(j.games[id])


## Only what has the right kind; the rest is as if it was never noted.
static func _read(r: Dictionary) -> Dictionary:
	var out := EMPTY.duplicate(true)
	for k: String in EMPTY:
		var v: Variant = r.get(k)
		if EMPTY[k] is int:
			out[k] = RommApi.whole(v)
		elif typeof(v) == typeof(EMPTY[k]):
			out[k] = v
	for k: String in ["was", "tried"]:
		if out[k].size() != 2 or not out[k].all(func(s: Variant) -> bool: return s is String):
			out[k] = []
	if out.branch.size() != 3 or not (out.branch[1] is String and out.branch[2] is String):
		out.branch = []
	else:
		out.branch[0] = RommApi.whole(out.branch[0])
	out.pins = out.pins.map(RommApi.whole).filter(func(n: int) -> bool: return n > 0)
	return out


## A save is called after its game's file, so that decides.
static func id_of(g: Game) -> String:
	return g.system + "/" + SaveUnit.stem(g.path)


func has(id: String) -> bool:
	return _games.has(id)


## A copy. `keep` writes it.
func of(id: String) -> Dictionary:
	return _games.get(id, EMPTY).duplicate(true)


func all() -> Dictionary:
	return _games


## False when it could not be written. Then nothing must be done that counts on
## it.
func keep(id: String, note: Dictionary) -> bool:
	_games[id] = note.duplicate(true)
	return save()


func save() -> bool:
	return SafeFile.write_text(_file, JSON.stringify({"format": FORMAT, "server": server, "last": last, "games": _games}))


## Another server: what we had of the old one says nothing about it.
func start_over(server_: String) -> void:
	server = server_
	last = 0
	for id: String in _games:
		var placing: Dictionary = _games[id].placing
		_games[id] = EMPTY.duplicate(true)
		_games[id].placing = placing
		# What gets its place is good, only where it is from means nothing now.
		_games[id].placing.erase("channel")
	save()
