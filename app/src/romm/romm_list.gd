class_name RommList
extends RefCounted
## The games of a RomM server as Uchii keeps them, and which of them are on
## this device. Everything here runs on a worker and changes nothing on the
## server or among the player's own files.

const FILE := "user://romm/games.json"
const FORMAT := 1

## `{ number: { id, title, system, name, folder, files, cover } }`, see RommGame.
var games := {}
## The others the server has, and why they are left out: "system", "name",
## "gone" when their file is lost, or "empty".
var left := {}
## The server's time of its last change we know of.
var newest := ""
## When every game was asked for, not only what changed. 0: do so next time.
var whole_at := 0
## Systems that are not in Uchii, and their games.
var systems_left := 0
var games_left := 0


# ---- what the server says


## One page of games: `{ games, left, count, total, newest }`. `systems` is
## that of RommSystems.read.
static func read_page(json: Variant, systems: Dictionary) -> Variant:
	if not json is Dictionary or not json.get("items") is Array:
		return null
	var out := {"games": {}, "left": {}, "count": json["items"].size(), "total": RommApi.whole(json.get("total")), "newest": ""}
	for r: Variant in json["items"]:
		var id := RommApi.whole(r.get("id")) if r is Dictionary else 0
		if id <= 0:
			continue
		if _is_time(StoreFiles.text(r, "updated_at")):
			out.newest = _later(out.newest, r.updated_at)
		var game: Variant = _read_game(r, id, systems.get(RommApi.whole(r.get("platform_id")), ""))
		if game is Dictionary:
			out.games[id] = game
		else:
			out.left[id] = game
	return out


static func read_numbers(json: Variant) -> Variant:
	if not json is Array:
		return null
	var out := {}
	for id: Variant in json:
		if RommApi.whole(id) > 0:
			out[RommApi.whole(id)] = true
	return out


## The game, or why it is left out.
static func _read_game(r: Dictionary, id: int, system: String) -> Variant:
	if system == "":
		return "system"
	if StoreFiles.yes(r, "missing_from_fs"):
		return "gone"
	var name_ := StoreFiles.text(r, "fs_name")
	var whole := StoreFiles.text(r, "full_path")
	if not is_safe(name_) or not whole.ends_with("/" + name_):
		return "name"
	var files := []
	var in_folder := false
	for f: Variant in r.get("files") if r.get("files") is Array else []:
		# Manuals, updates and the like are not for playing.
		if not f is Dictionary or StoreFiles.text(f, "category") not in ["", "game"]:
			continue
		if StoreFiles.yes(f, "missing_from_fs"):
			return "gone"
		var path := StoreFiles.text(f, "file_path") + "/" + StoreFiles.text(f, "file_name")
		if path == whole:
			path = name_
		elif path.begins_with(whole + "/"):
			path = path.trim_prefix(whole + "/")
			in_folder = true
		else:
			return "name"
		# A Mac leaves a .DS_Store in every folder. That is no part of the game.
		if is_hidden(path):
			continue
		if RommApi.whole(f.get("id")) <= 0 or not Array(path.split("/")).all(is_safe):
			return "name"
		files.append([RommApi.whole(f.id), path, maxi(0, RommApi.whole(f.get("file_size_bytes"))), StoreFiles.text(f, "md5_hash")])
	if files.is_empty():
		return "empty"
	var title := StoreFiles.text(r, "name").strip_escapes().strip_edges().left(200)
	# The small one is only about 200 pixels wide.
	var cover := StoreFiles.text(r, "path_cover_large")
	if cover == "":
		cover = StoreFiles.text(r, "path_cover_small")
	var out := {"id": id, "title": title if title != "" else RomNames.clean(name_.get_basename()), "system": system, "name": name_, "folder": in_folder, "files": files, "cover": cover if RommApi.is_picture(cover) else ""}
	# RomM reads packed discs too, which we cannot.
	if system == "ps2" and Ps2Disc.clean(StoreFiles.text(r, "title_id")) != "":
		out.disc = Ps2Disc.clean(r.title_id)
	return out


## A name from the server that may become a file or folder: only a name, not a
## way to somewhere else, and nothing hidden.
static func is_safe(name_: String) -> bool:
	if name_ == "" or name_.begins_with(".") or name_.contains("/") or name_.contains("\\") or name_.strip_edges() == "" or name_.to_utf8_buffer().size() > 255:
		return false
	for i in name_.length():
		var c := name_.unicode_at(i)
		if c < 32 or c == 127:
			return false
	return true


## Something hidden inside a game's folder, and otherwise harmless.
static func is_hidden(path: String) -> bool:
	var parts := Array(path.split("/"))
	return parts.any(func(p: String) -> bool: return p.begins_with(".")) and parts.all(func(p: String) -> bool: return is_safe(p.lstrip(".")))


static func _is_time(text: String) -> bool:
	return RegEx.create_from_string("^\\d{4}-\\d\\d-\\d\\dT\\d\\d:\\d\\d:\\d\\d(?:\\.\\d+)?(?:\\+00:00|Z)\\z").search(text) != null


## The server writes all times in the same way, so letters tell.
static func _later(a: String, b: String) -> String:
	return b if b > a else a


## From when to ask for changes. A little before the last one we know: the
## server's times have no parts of a second, and more can fall into the same.
func since() -> String:
	if newest == "":
		return ""
	var at := int(Time.get_unix_time_from_datetime_string(newest.left(19))) - 5
	return Time.get_datetime_string_from_unix_time(at) + "+00:00"


# ---- putting it together


## A new list from this one and what the server said. With `whole` only that
## counts. `numbers` are all games there are now: a removed one is told in no
## other way.
func with(pages: Array, numbers: Dictionary, whole: bool, now: int) -> RommList:
	var out := RommList.new()
	if not whole:
		out.games = games.duplicate()
		out.left = left.duplicate()
		out.newest = newest
		out.whole_at = whole_at
	else:
		out.whole_at = now
	for p: Dictionary in pages:
		for id: int in p.games:
			out.games[id] = p.games[id]
			out.left.erase(id)
		for id: int in p.left:
			out.left[id] = p.left[id]
			out.games.erase(id)
		out.newest = _later(out.newest, p.newest)
	for from: Dictionary in [out.games, out.left]:
		for id: int in from.keys():
			if not numbers.has(id):
				from.erase(id)
	# Something came or went while we asked, and slipped through.
	if out.games.size() + out.left.size() < numbers.size():
		out.whole_at = 0
	return out


func is_same_as(other: RommList) -> bool:
	return [systems_left, games_left] == [other.systems_left, other.games_left] and left == other.left and games == other.games


func names_left() -> int:
	return left.values().count("name")


# ---- kept


static func version() -> String:
	return "%d %s" % [FORMAT, ProjectSettings.get_setting("application/config/version")]


## False when there was no room for it.
func save(file: String) -> bool:
	return SafeFile.write_text(file, JSON.stringify({"version": version(), "newest": newest, "whole_at": whole_at, "systems_left": systems_left, "games_left": games_left, "left": left, "games": games.values()}))


## What was kept, or an empty list. A newer Uchii may know more systems, so it
## asks for everything once.
static func read(file: String) -> RommList:
	var out := RommList.new()
	var j: Variant = StoreFiles.parse(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	if not j is Dictionary or not StoreFiles.text(j, "version").begins_with("%d " % FORMAT) or not j.get("games") is Array:
		return out
	for r: Variant in j.games:
		if not is_record(r):
			return RommList.new()
		_mend(r)
		out.games[r.id] = r
	var others: Variant = j.get("left")
	for id: String in others if others is Dictionary else {}:
		out.left[int(id)] = str(others[id])
	out.newest = StoreFiles.text(j, "newest") if _is_time(StoreFiles.text(j, "newest")) else ""
	out.whole_at = RommApi.whole(j.get("whole_at")) if j.version == version() else 0
	out.systems_left = RommApi.whole(j.get("systems_left"))
	out.games_left = RommApi.whole(j.get("games_left"))
	return out


## JSON knows no whole numbers.
static func _mend(r: Dictionary) -> void:
	r.id = int(r.id)
	for f: Array in r.files:
		f[0] = int(f[0])
		f[2] = int(f[2])


## A game as `save` writes it. Whole numbers are whole again after this.
static func is_whole_record(r: Variant) -> bool:
	if not is_record(r):
		return false
	_mend(r)
	return true


static func is_record(r: Variant) -> bool:
	return r is Dictionary and r.get("id") is float and r.get("title") is String and r.get("system") is String and RomSystems.ALL.has(r.system) and r.get("name") is String and is_safe(r.name) \
		and r.get("folder") is bool and r.get("cover") is String and r.get("disc", "") is String and r.get("files") is Array \
		and r.files.all(func(f: Variant) -> bool: return f is Array and f.size() == 4 and f[0] is float and f[1] is String and Array(f[1].split("/")).all(is_safe) and f[2] is float and f[3] is String)


# ---- what is on this device


## `{ number: key of the game here }`: the same system, the same names and the
## same sizes. `local` is `[system, path, key]` of each ROM game.
func here(local: Array) -> Dictionary:
	var by_name := {}
	var by_folder := {}
	for one: Array in local:
		_note(by_name, one[0] + "/" + String(one[1]).get_file(), one)
		_note(by_folder, one[0] + "/" + String(one[1]).get_base_dir().get_file(), one)
	var out := {}
	for id: int in games:
		var r: Dictionary = games[id]
		for place: Array in _places(r, by_name, by_folder):
			if r.files.all(func(f: Array) -> bool: return FileAccess.file_exists(place[0] + f[1]) and FileAccess.get_size(place[0] + f[1]) == f[2]):
				out[id] = place[1]
				break
	return out


static func _note(where: Dictionary, name_: String, one: Array) -> void:
	if not where.has(name_):
		where[name_] = []
	where[name_].append(one)


## `[folder, key]` where all files of `r` could be. A list of discs, which the
## server does not have, can stand for them, so its folder's name counts too.
static func _places(r: Dictionary, by_name: Dictionary, by_folder: Dictionary) -> Array:
	var out := []
	for f: Array in r.files:
		for one: Array in by_name.get(r.system + "/" + String(f[1]).get_file(), []):
			if String(one[1]).ends_with("/" + f[1]):
				out.append([String(one[1]).trim_suffix(f[1]), one[2]])
	if r.folder:
		for one: Array in by_folder.get(r.system + "/" + r.name, []):
			out.append([String(one[1]).get_base_dir() + "/", one[2]])
		# A PS3 game is its folder.
		for one: Array in by_name.get(r.system + "/" + r.name, []):
			out.append([one[1] + "/", one[2]])
	return out


## `{ system: [RommGame] }` of those that are not here, by title.
func missing(is_here: Dictionary) -> Dictionary:
	var out := {}
	var covers := RommCovers.all_kept()
	for id: int in games:
		if is_here.has(id):
			continue
		var g := RommGame.from(games[id])
		if covers.has(RommCovers.file_of(g.cover_there).get_file()) and SafeFile.is_there(RommCovers.file_of(g.cover_there)):
			g.cover = RommCovers.file_of(g.cover_there)
		if not out.has(g.system):
			out[g.system] = [] as Array[Game]
		out[g.system].append(g)
	for system: String in out:
		RomNames.tell_apart(out[system])
		out[system].sort_custom(func(a: Game, b: Game) -> bool: return a.title.naturalnocasecmp_to(b.title) < 0)
	return out
