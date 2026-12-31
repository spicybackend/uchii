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
## `cover_all` ended before all were here: "refused", "offline", "server" or
## "full".
signal stopped(how: String)
## The same for `cover_list`. `problem` as in `stopped`, or "" at a real end.
signal list_going(done: int, of: int)
signal list_ended(found: int, of: int, problem: String)
## How the service took the key, each time it was asked, see `outcome`.
signal answered(how: String)

var web: Web
## SteamGridDB's own numbers for games that are not on Steam.
var _ids := {}
var _round := 0
var _of := 0
## How the last question went.
var _how := ""
## Goes up with each list, so that the one before ends.
var _list_round := 0
## The next cover of a list waits as long as this says so.
var is_paused := func() -> bool: return false


static func _base() -> String:
	var custom := OS.get_environment("UCHII_SGDB")
	return custom if custom != "" else "https://www.steamgriddb.com/api/v2"


func _headers() -> PackedStringArray:
	return PackedStringArray(["Authorization: Bearer " + Accounts.read("steamgriddb", "key")])


## A key that is refused, no internet and trouble at the other end are three
## things, and only the first is for the player to put right. A 403 without an
## answer in JSON comes from something in between.
static func outcome(code: int, json: Variant) -> String:
	if code in [200, 404]:
		return "ok"
	if code == 401 or (code == 403 and json is Dictionary):
		return "refused"
	return "offline" if code == 0 else "server"


func _ask(path: String, done: Callable) -> void:
	web.ask(_base() + path, _headers(), func(code: int, json: Variant) -> void:
		_how = outcome(code, json)
		answered.emit(_how)
		done.call(code, json))


## `done` gets "ok", "refused" or "offline".
func check(done: Callable) -> void:
	web.ask(_base() + "/search/autocomplete/hades", _headers(), func(code: int, _json: Variant) -> void:
		Web.tell(done, "ok" if code == 200 else "refused" if code in [400, 401, 403] else "offline"))


## `done` gets `{ url, thumb, by }` each, the best liked first, or null when
## the service could not be asked.
func options(g: Game, part: String, done: Callable) -> void:
	_where(g, func(where: Variant) -> void:
		if where == null:
			Web.tell(done, null)
			return
		if where == "":
			Web.tell(done, [])
			return
		_ask("/%s/%s?%s" % [PARTS[part][0], where, PARTS[part][1]], func(code: int, json: Variant) -> void:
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
	_ask("/search/autocomplete/" + text.uri_encode(), func(code: int, json: Variant) -> void:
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


## `done` gets null when the service could not be asked. That is not the same as
## a game it does not know, which is remembered.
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
		_ask("/search/autocomplete/" + g.plain_title().uri_encode(), func(code: int, json: Variant) -> void:
			if code not in [200, 404]:
				done.call(null)
				return
			var found := ""
			if code == 200 and json is Dictionary and json.get("data") is Array and not json.data.is_empty():
				found = "game/%d" % int(json.data[0].get("id", 0))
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
		if file.get_extension() in ["none", "own", "new"] or not SafeFile.is_there(dir + "/" + file):
			continue
		if part in ["square", "hero", "logo"]:
			g.set(part, dir + "/" + file)
	for file in files:
		if covers and g.square == "" and _is_auto(file) and "square.own" not in files and SafeFile.is_there(dir + "/" + file):
			g.square = dir + "/" + file


## A cover that was fetched for every game. A name with more behind it is one
## that is only just being written.
static func _is_auto(file: String) -> bool:
	return file.begins_with("auto.") and file.get_extension() not in ["none", "new"]


## `done` gets true once `url` is the picture for `part`.
func choose(g: Game, part: String, url: String, done: Callable) -> void:
	web.fetch(url, func(code: int, body: PackedByteArray) -> void:
		if code != 200 or not Art.is_picture(body):
			Web.tell(done, false)
			return
		var file := "%s.%s" % [part, url.get_extension().get_slice("?", 0).left(5)]
		var good := SafeFile.write(folder(g) + "/" + file, body)
		_how = "ok" if good else "full"
		if good:
			# The one before goes only now, or a full drive would take both.
			undo(g, part, file)
		Web.tell(done, good))


## `but`: the file that stays.
static func undo(g: Game, part: String, but := "") -> void:
	if DirAccess.dir_exists_absolute(folder(g)):
		for file in DirAccess.get_files_at(folder(g)):
			if file.get_basename() == part and file != but:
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
		if not files.any(func(f: String) -> bool: return f == "auto.none" or (_is_auto(f) and SafeFile.is_there(dir + "/" + f))):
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
			_end_early(round_)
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
			elif _how == "full":
				_end_early(round_)
				return
			_cover_next(missing, each, round_)))


## Fetches the best liked cover of exactly these games, also where there was
## none before, and where Uchii has fetched one already: that one stays until the
## next is written. A picture the player chose is another file.
func cover_list(games: Array[Game], each: Callable) -> void:
	stop_list()
	list_going.emit(0, games.size())
	_list_next(games.duplicate(), each, _list_round, [0, games.size()])


func stop_list() -> void:
	_list_round += 1


## `n`: `[found, of]`.
func _list_next(left: Array[Game], each: Callable, round_: int, n: Array) -> void:
	if round_ != _list_round:
		return
	if left.is_empty():
		list_ended.emit(n[0], n[1], "")
		return
	if is_paused.call():
		get_tree().create_timer(2.0).timeout.connect(_list_next.bind(left, each, round_, n))
		return
	var g: Game = left.pop_front()
	var go_on := func(found: bool) -> void:
		busy.emit(g, false)
		n[0] += 1 if found else 0
		if found:
			each.call(g)
		if round_ == _list_round:
			list_going.emit(n[1] - left.size(), n[1])
			_list_next(left, each, round_, n)
	var give_up := func() -> void:
		busy.emit(g, false)
		if round_ == _list_round:
			_list_round += 1
			list_ended.emit(n[0], n[1], _how)
	busy.emit(g, true)
	options(g, "square", func(found: Variant) -> void:
		if found == null:
			give_up.call()
		elif found.is_empty():
			if not has_fetched(g):
				SafeFile.write(folder(g) + "/auto.none", PackedByteArray())
			go_on.call(false)
		else:
			choose(g, "auto", found[0].url, func(ok: bool) -> void:
				if not ok and _how == "full":
					give_up.call()
				else:
					go_on.call(ok)))


## A cover that was fetched for it by itself is here, whether it shows or not.
static func has_fetched(g: Game) -> bool:
	var dir := folder(g)
	return DirAccess.dir_exists_absolute(dir) and Array(DirAccess.get_files_at(dir)).any(func(f: String) -> bool: return _is_auto(f) and SafeFile.is_there(dir + "/" + f))


func _end_early(round_: int) -> void:
	if round_ == _round:
		going.emit(_of, _of)
		stopped.emit(_how)
