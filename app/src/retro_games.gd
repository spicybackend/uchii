class_name RetroGames
extends Node
## Which ROM games have achievements on RetroAchievements, and how many of them
## the player has. A game is found by its name: which version the file is was
## not checked, and the page says so.
##
## The list of a system is asked for when the player opens it, and kept for a
## month, as RetroAchievements asks for. One question at a time, and a refusal
## or no internet ends it.

signal changed
## How the service took the key: "ok", "refused" or "offline".
signal answered(how: String)

## Their numbers for the systems:
## https://github.com/RetroAchievements/rcheevos/blob/master/include/rc_consoles.h
## Left out are those their site has no achievements for (config/systems.php in
## RetroAchievements/RAWeb: 3DS, Wii, Wii U), and Neo Geo, which has no number
## of its own.
const CONSOLES := {
	"megadrive": 1, "n64": 2, "snes": 3, "gb": 4, "gba": 5, "gbc": 6, "nes": 7, "segacd": 9, "sega32x": 10, "mastersystem": 11, "psx": 12,
	"gamegear": 15, "gc": 16, "nds": 18, "ps2": 21, "arcade": 27, "mame": 27, "saturn": 39, "dreamcast": 40, "psp": 41,
}
const FOLDER := "user://retro_games"
const MONTH := 30 * 24 * 3600
## The most the service gives in one answer, and more answers than anybody has.
const PAGE := 500
const MOST_PAGES := 40

var web: Web

## `{ console: { short name: [number, achievements] } }`
var _lists := {}
## `{ number of the game: [unlocked, all] }`
var _progress := {}
var _progress_at := 0
## What waits: consoles, and 0 for the progress.
var _queue: Array[int] = []
var _busy := false
## Not before then, after it could not be reached.
var _not_before := 0
var _coming := {}
var _pages := 0
## `{ key of a ROM: Vector2i }`
var _of := {}
## Goes up when the key changes: late answers do not count then.
var _turn := 0


static func can_ask() -> bool:
	return Accounts.has("retro") and not Accounts.is_refused("retro")


## `[unlocked, all]` of a ROM as x and y, or zeros when none are known.
func of(g: Game) -> Vector2i:
	var list: Variant = _lists.get(CONSOLES.get(g.system, 0))
	if list == null:
		return Vector2i.ZERO
	if not _of.has(g.key()):
		_of[g.key()] = _look_up(g, list)
	return _of[g.key()]


func _look_up(g: Game, list: Dictionary) -> Vector2i:
	var stem := RomCovers.short_name(g.path.get_file().get_basename())
	var found: Variant = list.get(stem, list.get(RomCovers.short_name(g.title)))
	if found == null:
		return Vector2i.ZERO
	var mine: Array = _progress.get(found[0], [0, found[1]])
	return Vector2i(mine[0], maxi(found[1], mine[1]))


## For the bottom of the page.
func words(g: Game) -> String:
	if not Accounts.has("retro"):
		return "To see achievements, add your RetroAchievements key under Games and accounts" if CONSOLES.has(g.system) else ""
	var n := of(g)
	return "%d of %d achievements, found by name" % [n.x, n.y] if n.y > 0 else ""


func about(system: String) -> String:
	if not CONSOLES.has(system):
		return "RetroAchievements has nothing for this system"
	if not Accounts.has("retro"):
		return "To see achievements, add your RetroAchievements key under Games and accounts"
	if Accounts.is_refused("retro"):
		return "RetroAchievements did not accept your key"
	return "Achievements are found by name" if _lists.has(CONSOLES[system]) else ""


## The player looks at this system.
func want(system: String) -> void:
	if not can_ask() or not CONSOLES.has(system):
		return
	if not _lists.has(CONSOLES[system]):
		_add(CONSOLES[system])
	if Time.get_unix_time_from_system() - _progress_at > Retro.EVERY:
		_add(0)
	_next()


func _add(what: int) -> void:
	if what not in _queue:
		_queue.append(what)


## Another key, or none.
func forget() -> void:
	_turn += 1
	_lists.clear()
	_progress.clear()
	_of.clear()
	_queue.clear()
	_progress_at = 0
	_not_before = 0
	_busy = false
	DirAccess.remove_absolute(FOLDER + "/progress.json")
	changed.emit()


func _next() -> void:
	if _busy or _queue.is_empty():
		return
	_busy = true
	WorkerThreadPool.add_task(RetroGames._read.bind(get_instance_id(), _turn, _queue[0], Accounts.read("retro", "user")))


static func _file(what: int) -> String:
	return "%s/%s.json" % [FOLDER, "progress" if what == 0 else str(what)]


# ---- what was kept


static func _read(id: int, turn: int, what: int, user: String) -> void:
	var kept := StoreFiles.json(_file(what))
	var at := RommApi.whole(kept.get("at"))
	var is_mine := what != 0 or StoreFiles.text(kept, "user") == user
	var data := {}
	if at > 0 and is_mine:
		data = by_name(kept.get("games")) if what != 0 else _numbers(kept.get("games"))
	_have_read.call_deferred(id, turn, what, data, at if is_mine else 0)


static func _have_read(id: int, turn: int, what: int, data: Dictionary, at: int) -> void:
	var r := instance_from_id(id) as RetroGames
	if r == null or r._turn != turn:
		return
	var age := Time.get_unix_time_from_system() - at
	if at > 0:
		# What is old is better than nothing, until the new one is here.
		r._use(what, data)
	if at > 0 and age < (Retro.EVERY if what == 0 else MONTH):
		if what == 0:
			r._progress_at = at
		r._done()
	elif Time.get_ticks_msec() < r._not_before:
		r._busy = false
		r._queue.clear()
	else:
		r._coming = {}
		r._pages = 0
		r._ask(what)


func _use(what: int, data: Dictionary) -> void:
	if what == 0:
		_progress = data
	else:
		_lists[what] = data
	_of.clear()
	changed.emit()


func _done() -> void:
	_busy = false
	_queue.pop_front()
	_next()


# ---- asking


func _ask(what: int) -> void:
	var key := Accounts.read("retro", "key").uri_encode()
	var path := "API_GetGameList.php?i=%d&f=1&y=%s" % [what, key]
	if what == 0:
		path = "API_GetUserCompletionProgress.php?u=%s&c=%d&o=%d&y=%s" % [Accounts.read("retro", "user").uri_encode(), PAGE, _pages * PAGE, key]
	web.ask("%s/%s" % [Retro._base(), path], PackedStringArray(["User-Agent: Uchii"]), _answered.bind(what, _turn))


func _answered(code: int, json: Variant, what: int, turn: int) -> void:
	if turn != _turn:
		return
	var is_good: bool = code == 200 and (json is Array if what != 0 else json is Dictionary and json.get("Results") is Array)
	if not is_good:
		# One question that the service does not like says nothing about the key.
		var how := "refused" if code == 401 or (code == 403 and json != null) else "offline"
		_busy = false
		_queue.clear()
		_not_before = Time.get_ticks_msec() + Retro.SOON * 1000
		answered.emit(how)
		changed.emit()
		return
	answered.emit("ok")
	if what == 0:
		_coming.merge(read_progress(json.Results), true)
		_pages += 1
		if not json.Results.is_empty() and _pages * PAGE < Retro._int(json.get("Total")) and _pages < MOST_PAGES:
			_ask(0)
			return
		_progress_at = int(Time.get_unix_time_from_system())
	WorkerThreadPool.add_task(RetroGames._keep.bind(get_instance_id(), _turn, what, json, _coming, Accounts.read("retro", "user")))


static func _keep(id: int, turn: int, what: int, json: Variant, progress: Dictionary, user: String) -> void:
	var games: Variant = read_list(json) if what != 0 else progress
	var data := {"at": int(Time.get_unix_time_from_system()), "games": games}
	if what == 0:
		data.user = user
	SafeFile.write_text(_file(what), JSON.stringify(data))
	_have_kept.call_deferred(id, turn, what, by_name(games) if what != 0 else progress)


static func _have_kept(id: int, turn: int, what: int, data: Dictionary) -> void:
	var r := instance_from_id(id) as RetroGames
	if r and r._turn == turn:
		r._use(what, data)
		r._done()


# ---- what it says


## `[number, title, achievements]` of each game.
static func read_list(json: Variant) -> Array:
	var out := []
	for g: Variant in json if json is Array else []:
		if g is Dictionary and Retro._int(g.get("ID")) > 0 and Retro._int(g.get("NumAchievements")) > 0:
			out.append([Retro._int(g.ID), StoreFiles.text(g, "Title"), Retro._int(g.NumAchievements)])
	return out


static func read_progress(results: Array) -> Dictionary:
	var out := {}
	for g: Variant in results:
		if g is Dictionary and Retro._int(g.get("GameID")) > 0:
			out[Retro._int(g.GameID)] = [Retro._int(g.get("NumAwarded")), Retro._int(g.get("MaxPossible"))]
	return out


## JSON has only text for keys.
static func _numbers(kept: Variant) -> Dictionary:
	var out := {}
	for id: String in kept if kept is Dictionary else {}:
		if kept[id] is Array and kept[id].size() == 2:
			out[int(id)] = [Retro._int(kept[id][0]), Retro._int(kept[id][1])]
	return out


## `{ short name: [number, achievements] }`. Two versions of a game can share an
## entry, "Red | Blue". A "[Subset - ...]" is no game of its own, and one with a
## tag such as "~Hack~" only counts where no other has its name.
static func by_name(list: Variant) -> Dictionary:
	var out := {}
	var tagged := {}
	for g: Variant in list if list is Array else []:
		if not g is Array or g.size() != 3 or not g[1] is String or g[1].contains("[Subset"):
			continue
		var is_tagged: bool = g[1].begins_with("~")
		var title: String = g[1].substr(g[1].rfind("~") + 1) if is_tagged else g[1]
		for one in title.split("|", false):
			var short := RomCovers.short_name(one.strip_edges())
			var into := tagged if is_tagged else out
			if short != "" and not into.has(short):
				into[short] = [Retro._int(g[0]), Retro._int(g[2])]
	out.merge(tagged)
	return out
