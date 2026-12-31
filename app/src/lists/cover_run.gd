class_name CoverRun
extends RefCounted
## Gets the pictures of a list of games the player chose from: the missing ones,
## or once more those Uchii fetched by itself. It never touches a picture the
## player chose, and what is here stays until the next one is written.
##
## It asks one place after the other: libretro for ROMs, the store for its own
## games, and then SteamGridDB for what is still missing, if there is a key.

## It began or ended.
signal changed

const ID := "covers/list"
const PLACES := {"libretro": "From libretro", "store": "From the store", "grid": "From SteamGridDB"}

## A game has another picture.
var dressed := func(_g: Game) -> void: pass

var _activity: Activity
var _covers: RomCovers
var _grid: SteamGrid
var _store: ArtDownload
var _games: Array[Game] = []
var _again := false
## The places still to ask.
var _next: Array[String] = []
var _now := ""
## Keys of the games it is about, and of those that got a picture.
var _wanted := {}
var _found := {}
var _problem := ""


## `store` is an ArtDownload of its own: the usual one starts anew with each
## look for games.
func _init(activity: Activity, covers: RomCovers, grid: SteamGrid, store: ArtDownload) -> void:
	_activity = activity
	_covers = covers
	_grid = grid
	_store = store
	covers.list_going.connect(_going.bind("libretro"))
	covers.list_ended.connect(func(_n: int, _of: int, problem: String) -> void: _over("libretro", problem))
	covers.got.connect(_got)
	grid.list_going.connect(_going.bind("grid"))
	grid.list_ended.connect(func(_n: int, _of: int, problem: String) -> void: _over("grid", problem))
	store.got.connect(_got)
	store.going.connect(func(done: int, of: int) -> void:
		if done < of:
			_going(done, of, "store")
		else:
			# What went wrong is told right after this.
			_over.call_deferred("store", ""))
	store.stopped.connect(func(how: String) -> void: _problem = how)


static func has_grid() -> bool:
	return Accounts.has("steamgriddb") and not Accounts.is_refused("steamgriddb") and bool(Prefs.read("art/covers"))


# ---- which games


## Those of `games` that something could be done for: `{ place: [game] }`.
static func plan(games: Array[Game], again: bool, with_grid := has_grid()) -> Dictionary:
	var out := {"libretro": [] as Array[Game], "store": [] as Array[Game], "grid": [] as Array[Game]}
	for g in games:
		if g.store == "rom" and RomCovers.can_have(g) and (_has_ours(g) if again else not GameFacts.has_cover(g)):
			out.libretro.append(g)
		if g.store != "rom" and ArtDownload.NAMES.keys().any(func(part: String) -> bool: return g.art_urls.has(part) and Game.safe_id(g.id) and (ArtDownload.is_ours(g, part) if again else g.get(part) == "")):
			out.store.append(g)
		if with_grid and (GameFacts.is_fetched(g) if again else not GameFacts.has_cover(g)):
			out.grid.append(g)
	return out


## libretro's cover shows, not one the player chose or SteamGridDB's.
static func _has_ours(g: Game) -> bool:
	return g.square == "" and g.cover != "" and g.cover == RomCovers.file_of(g)


## How many games a plan is about.
static func size_of(plan_: Dictionary) -> int:
	var keys := {}
	for place: String in plan_:
		for g: Game in plan_[place]:
			keys[g.key()] = true
	return keys.size()


# ---- one place after the other


func is_running() -> bool:
	return _now != ""


func start(games: Array[Game], again: bool) -> void:
	stop()
	_games = games
	_again = again
	_wanted.clear()
	_found.clear()
	_problem = ""
	var all := plan(games, again)
	for place: String in all:
		for g: Game in all[place]:
			_wanted[g.key()] = true
	_next.assign(["libretro", "store", "grid"])
	_go_on(all)
	changed.emit()


func _go_on(all := {}) -> void:
	_now = ""
	while _now == "" and not _next.is_empty():
		var place: String = _next.pop_front()
		# The last place is only for what the others did not have.
		var some: Array[Game] = (all if not all.is_empty() else plan(_games, _again))[place]
		some = some.filter(func(g: Game) -> bool: return _wanted.has(g.key()) and not _found.has(g.key()))
		if some.is_empty():
			continue
		_now = place
		match place:
			"libretro": _covers.want_list(some)
			"store": _store.fetch(some, _again)
			"grid": _grid.cover_list(some, func(g: Game) -> void:
				SteamGrid.dress(g, true)
				_got(g))
		return
	_end()


func _going(done: int, of: int, place: String) -> void:
	if place == _now:
		_activity.go(ID, _title(), PLACES[place], "%d of %d" % [done, of], float(done) / maxi(1, of), stop, start.bind(_games, _again))


func _title() -> String:
	return "Getting artwork" if _is_store() else "Getting covers"


func _is_store() -> bool:
	return not _games.is_empty() and _games[0].store != "rom"


func _got(g: Game) -> void:
	if _now != "" and _wanted.has(g.key()):
		_found[g.key()] = true
		dressed.call(g)


func _over(place: String, problem: String) -> void:
	if place != _now:
		return
	if problem != "":
		_problem = problem
	if _problem in ["offline", "full"]:
		_next.clear()
	_go_on()


## The player ends it, here or in Activity. That says it there.
func stop() -> void:
	if _now == "":
		return
	var was := _now
	_now = ""
	_next.clear()
	match was:
		"libretro": _covers.stop_list()
		"store": _store.stop()
		"grid": _grid.stop_list()
	_activity.drop(ID)
	changed.emit()


func _end() -> void:
	_now = ""
	var said := words(_found.size(), _wanted.size(), _again, _problem, "artwork" if _is_store() else "covers")
	var p := Activity.past(said[0], said[1], said[2])
	p.again = start.bind(_games, _again) if said[0] == "bad" else Callable()
	p.is_yours = _problem in ["full", "refused"]
	_activity.add(ID, p)
	changed.emit()


## `[how, title, detail]` for the end. `what`: "covers" or "artwork".
static func words(found: int, of: int, again: bool, problem: String, what: String) -> Array:
	var got := "%s got theirs. " % GameShelf.count(found) if found > 0 else ""
	match problem:
		"offline": return ["bad", "No internet", got + "What you have is still here. Try again when you are online."]
		"full": return ["bad", "This device is full", got + "Free some space, then try again."]
		"refused": return ["bad", "SteamGridDB key not accepted", got + "Put in a new key to get more."]
		"server": return ["bad", "No %s right now" % what if found == 0 else "Not all %s came" % what, got + "The server has trouble. Try again later."]
	if found == 0:
		return ["good", "No new %s found" % what, "Nothing for %s" % GameShelf.count(of) if of > 0 else ""]
	var rest := of - found
	if again:
		return ["good", "New %s for %s" % [what, GameShelf.count(found)], "%d kept what they had" % rest if rest > 0 else ""]
	return ["good", "Found %s for %s" % [what, GameShelf.count(found)], "%d still without" % rest if rest > 0 else ""]
