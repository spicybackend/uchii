class_name SteamGrid
extends Node
## Artwork from SteamGridDB, with the player's own key.

## What can be chosen: the address part, what to ask for, and the name.
const PARTS := {
	"square": ["grids", "dimensions=512x512,1024x1024", "Cover"],
	"hero": ["heroes", "", "Banner"],
	"logo": ["logos", "", "Logo"],
}

## For `cover_all`: which game it is at, and how far. Over when both numbers
## are the same.
signal busy(game: Game, on: bool)
signal going(done: int, of: int)

var web: Web
## SteamGridDB's own numbers for games that are not on Steam.
var _ids := {}
var _round := 0
var _of := 0


static func _base() -> String:
	var custom := OS.get_environment("UCHII_SGDB")
	return custom if custom != "" else "https://www.steamgriddb.com/api/v2"


func _headers() -> PackedStringArray:
	return PackedStringArray(["Authorization: Bearer " + Accounts.read("steamgriddb", "key")])


## `done` gets "ok", "refused" or "offline".
func check(done: Callable) -> void:
	web.ask(_base() + "/search/autocomplete/hades", _headers(), func(code: int, _json: Variant) -> void:
		Web.tell(done, "ok" if code == 200 else "refused" if code in [400, 401, 403] else "offline"))


## `done` gets `{ url, thumb, by }` each, the best liked first, or null when
## the service could not be asked.
func options(g: Game, part: String, done: Callable) -> void:
	_where(g, func(where: String) -> void:
		if where == "":
			Web.tell(done, [])
			return
		web.ask("%s/%s/%s?%s" % [_base(), PARTS[part][0], where, PARTS[part][1]], _headers(), func(code: int, json: Variant) -> void:
			Web.tell(done, read(json) if code == 200 else [] if code == 404 else null)))


static func read(json: Variant) -> Array:
	var out := []
	if not json is Dictionary or not json.get("data") is Array:
		return out
	for one: Variant in json.data:
		if not one is Dictionary or not (is_theirs(one.get("url")) and is_theirs(one.get("thumb"))):
			continue
		var by: Variant = one.get("author")
		out.append({"url": one.url, "thumb": one.thumb, "by": str(by.get("name", "")) if by is Dictionary else ""})
	return out


static func is_theirs(url: Variant) -> bool:
	if not url is String or not (url.begins_with("https://") or OS.get_environment("UCHII_SGDB") != ""):
		return false
	var host: String = url.get_slice("/", 2)
	return host == "steamgriddb.com" or host.ends_with(".steamgriddb.com") or (OS.get_environment("UCHII_SGDB") != "" and host.begins_with("127.0.0.1"))


## `done` gets rows `[number, name, year]` for games with a name like `text`,
## or null when the service could not be asked.
func search(text: String, done: Callable) -> void:
	web.ask(_base() + "/search/autocomplete/" + text.uri_encode(), _headers(), func(code: int, json: Variant) -> void:
		Web.tell(done, read_games(json) if code == 200 else [] if code == 404 else null))


static func read_games(json: Variant) -> Array:
	var out := []
	if not json is Dictionary or not json.get("data") is Array:
		return out
	for one: Variant in json.data:
		if one is Dictionary and one.get("id") is float and one.id >= 1 and one.get("name") is String:
			var at: Variant = one.get("release_date")
			out.append([int(one.id), one.name, str(Time.get_datetime_dict_from_unix_time(int(at)).year) if at is float and at > 0 else ""])
	return out


## The page the player chose for `g`: `[number, name]`, or empty.
static func match_of(g: Game) -> Array:
	var all: Dictionary = Prefs.read("art/matches")
	return all.get(g.key(), [])


## `id` 0 goes back to what is found by itself.
static func set_match(g: Game, id: int, name_: String) -> void:
	var all: Dictionary = Prefs.read("art/matches").duplicate()
	if id > 0:
		all[g.key()] = [id, name_]
	else:
		all.erase(g.key())
	Prefs.write("art/matches", all)


func _where(g: Game, done: Callable) -> void:
	if not match_of(g).is_empty():
		done.call("game/%d" % int(match_of(g)[0]))
	elif g.store == "steam":
		done.call("steam/" + g.id)
	elif g.is_system():
		done.call("game/%d" % RomSystems.ART[g.id])
	elif _ids.has(g.key()):
		done.call(_ids[g.key()])
	else:
		web.ask(_base() + "/search/autocomplete/" + g.plain_title().uri_encode(), _headers(), func(code: int, json: Variant) -> void:
			var found := ""
			if code == 200 and json is Dictionary and json.get("data") is Array and not json.data.is_empty():
				found = "game/%d" % int(json.data[0].get("id", 0))
			if code != 0:
				_ids[g.key()] = found
			done.call(found))


# ---- what the player chose


static func folder(g: Game) -> String:
	return "user://art/custom/%s/%s" % [g.store, g.id]


## Puts the chosen pictures on `g`. `covers`: also use the covers that were
## fetched for every game.
static func dress(g: Game, covers: bool) -> void:
	g.square = ""
	var dir := folder(g)
	if not DirAccess.dir_exists_absolute(dir):
		return
	var files := DirAccess.get_files_at(dir)
	for file in files:
		var part := file.get_basename()
		if file.get_extension() in ["none", "own"]:
			continue
		if part in ["square", "hero", "logo"]:
			g.set(part, dir + "/" + file)
	for file in files:
		if covers and g.square == "" and file.begins_with("auto.") and file != "auto.none" and "square.own" not in files:
			g.square = dir + "/" + file


## `done` gets true once `url` is the picture for `part`.
func choose(g: Game, part: String, url: String, done: Callable) -> void:
	web.fetch(url, func(code: int, body: PackedByteArray) -> void:
		if code != 200 or body.size() < 12:
			Web.tell(done, false)
			return
		undo(g, part)
		DirAccess.make_dir_recursive_absolute(folder(g))
		var f := FileAccess.open("%s/%s.%s" % [folder(g), part, url.get_extension().get_slice("?", 0).left(5)], FileAccess.WRITE)
		if f:
			f.store_buffer(body)
			f.close()
		Web.tell(done, f != null))


static func undo(g: Game, part: String) -> void:
	if DirAccess.dir_exists_absolute(folder(g)):
		for file in DirAccess.get_files_at(folder(g)):
			if file.get_basename() == part:
				DirAccess.remove_absolute(folder(g) + "/" + file)


## Back to the picture Uchii would use by itself.
static func reset(g: Game, part: String) -> void:
	undo(g, part)
	if part == "square":
		DirAccess.make_dir_recursive_absolute(folder(g))
		FileAccess.open(folder(g) + "/square.own", FileAccess.WRITE)


## Fetches the best liked cover of each game that has none yet, one by one.
## `each` is called with every game that got one. A new call ends the one before.
func cover_all(games: Array[Game], each: Callable) -> void:
	_round += 1
	var missing: Array[Game] = []
	for g in games:
		var dir := folder(g)
		var files := Array(DirAccess.get_files_at(dir)) if DirAccess.dir_exists_absolute(dir) else []
		if not files.any(func(f: String) -> bool: return f.begins_with("auto.")):
			missing.append(g)
	_of = missing.size()
	_cover_next(missing, each, _round)


func stop_covers() -> void:
	_round += 1
	going.emit(_of, _of)


func _cover_next(missing: Array[Game], each: Callable, round_: int) -> void:
	if round_ != _round:
		return
	going.emit(_of - missing.size(), _of)
	if missing.is_empty():
		return
	var g: Game = missing.pop_front()
	busy.emit(g, true)
	options(g, "square", func(found: Variant) -> void:
		if found == null:
			# Offline, or the key was refused: the rest would fail as well.
			busy.emit(g, false)
			if round_ == _round:
				going.emit(_of, _of)
			return
		if found.is_empty():
			DirAccess.make_dir_recursive_absolute(folder(g))
			FileAccess.open(folder(g) + "/auto.none", FileAccess.WRITE)
			busy.emit(g, false)
			_cover_next(missing, each, round_)
			return
		choose(g, "auto", found[0].url, func(ok: bool) -> void:
			busy.emit(g, false)
			if ok:
				each.call(g)
			_cover_next(missing, each, round_)))
