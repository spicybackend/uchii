class_name EpicLibrary
## Finds the games installed through Epic's own launcher, by reading its files.
## It never writes to them, and leaves accounts, settings and logs alone.
## What the files look like: NOTES.md.

const FLATPAK := "com.epicgames.launcher"
const DATA := "com.epicgames.eglv2"


## Where Epic's launcher keeps its list: `{ data, via, pictures }` each, the
## last being the folder with the pictures it has fetched already.
static func roots() -> Array[Dictionary]:
	var custom := OS.get_environment("UCHII_EPIC_DIR")
	if custom != "":
		return [_root(custom, "native", custom + "/images")]
	if OS.get_name() == "Windows":
		var data := OS.get_environment("LOCALAPPDATA").replace("\\", "/") + "/" + DATA
		var old := OS.get_environment("ProgramData").replace("\\", "/") + "/Epic/EpicGamesLauncher/Data/Manifests"
		return [_root(data, "native", data + "/images"), _root(old, "native", "")]
	var home := OS.get_environment("HOME")
	var share := StoreFiles.pick([OS.get_environment("XDG_DATA_HOME"), home + "/.local/share"])
	var cache := StoreFiles.pick([OS.get_environment("XDG_CACHE_HOME"), home + "/.cache"])
	var box := home + "/.var/app/" + FLATPAK
	return [
		_root(share + "/" + DATA, "native", cache + "/" + DATA + "/images"),
		_root(box + "/data/" + DATA, "flatpak", box + "/cache/" + DATA + "/images"),
	]


static func _root(data: String, via: String, pictures: String) -> Dictionary:
	return {"data": data, "via": via, "pictures": pictures}


static func scan(from: Array[Dictionary] = roots()) -> Dictionary:
	var games := {}
	var found := false
	for root in from:
		if not DirAccess.dir_exists_absolute(root.data):
			continue
		found = true
		var here := {}
		var about := _catalogue(root.data)
		for i in installed(StoreFiles.last_lines(root.data + "/installations.jsonl")) + _old(root.data):
			var item: Dictionary = about.get(i.item, {})
			if _is_there(i) and _is_game(item):
				# The same game twice: the one installed last counts.
				here[i.id] = _game(i, item, root)
		games.merge(here)
	var list: Array[Game] = []
	list.assign(games.values())
	return {"found": found, "games": GameLibrary.sorted(list)}


## What is installed, from the lines of installations.jsonl: `{ id, space,
## item, folder, title, updating }`. It is a history, so the last line about an
## installation counts. The first line is about the file itself, and the last
## one can be cut short while the launcher writes it.
static func installed(lines: PackedStringArray) -> Array[Dictionary]:
	var last := {}
	for line in lines:
		var d: Variant = StoreFiles.parse(line)
		var key := StoreFiles.text(d, "installationId") if d is Dictionary else ""
		if key == "":
			continue
		last.erase(key)
		if not StoreFiles.yes(d, "deleted"):
			last[key] = d
	var out: Array[Dictionary] = []
	for d: Dictionary in last.values():
		var complete := StoreFiles.yes(d, "complete")
		# An update makes it incomplete again, for hours maybe. The version that
		# is there tells it from a first download, and it keeps its tile.
		if not complete and StoreFiles.text(d, "version") == "":
			continue
		# Add-ons, things for Unreal Engine, and games that are not out yet.
		if StoreFiles.text(d, "parentInstallationId") != "" or StoreFiles.yes(d, "isFab") or StoreFiles.yes(d, "preload"):
			continue
		out.append(_install(d, ["artifactId", "namespace", "itemId", "dir", ""], not complete))
	return out


## The launcher for Windows before this one has a file for each game.
static func _old(dir: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() != "item":
			continue
		var d := StoreFiles.json(dir + "/" + file)
		var main := StoreFiles.text(d, "MainGameAppName")
		if StoreFiles.yes(d, "bIsIncompleteInstall") or (main != "" and main != StoreFiles.text(d, "AppName")):
			continue
		var kinds: Variant = d.get("AppCategories")
		if kinds is Array and not kinds.is_empty() and not kinds.has("games"):
			continue
		out.append(_install(d, ["AppName", "CatalogNamespace", "CatalogItemId", "InstallLocation", "DisplayName"], false))
	return out


static func _install(d: Dictionary, names: Array[String], updating: bool) -> Dictionary:
	return {
		"id": StoreFiles.text(d, names[0]), "space": StoreFiles.text(d, names[1]), "item": StoreFiles.text(d, names[2]),
		"folder": StoreFiles.text(d, names[3]).replace("\\", "/").rstrip("/"), "title": StoreFiles.text(d, names[4]), "updating": updating,
	}


## Not when it is on a card or drive that is not plugged in.
static func _is_there(i: Dictionary) -> bool:
	return Game.safe_id(i.id) and i.folder.is_absolute_path() and DirAccess.dir_exists_absolute(i.folder)


## Unreal Engine is in the same list. An item nothing is known about is a game.
static func _is_game(item: Dictionary) -> bool:
	var kinds: Variant = item.get("categories")
	return not kinds is Array or kinds.is_empty() or kinds.any(func(k: Variant) -> bool: return k is Dictionary and StoreFiles.text(k, "path") == "games")


static func _game(i: Dictionary, item: Dictionary, root: Dictionary) -> Game:
	var g := Game.new()
	g.store = "epic"
	g.by_epic = true
	g.id = i.id
	g.epic_space = i.space
	g.epic_item = i.item
	g.via = root.via
	g.folder = i.folder
	g.needs_update = i.updating
	# The id says nothing to a player, the folder mostly does.
	g.title = StoreFiles.pick([StoreFiles.text(item, "title").strip_edges(), i.title.strip_edges(), i.folder.get_file()])
	var pictures: Variant = item.get("keyImages")
	for p: Variant in pictures if pictures is Array else []:
		if p is Dictionary:
			_picture(g, p, root.pictures)
	return g


static func _picture(g: Game, p: Dictionary, dir: String) -> void:
	var use: Array = {
		"DieselGameBoxTall": ["cover", StoreFiles.COVER], "DieselGameBox": ["hero", StoreFiles.HERO], "DieselGameBoxLogo": ["logo", ""],
	}.get(StoreFiles.text(p, "type"), [])
	if use.is_empty():
		return
	StoreFiles.art_url(g, use[0], StoreFiles.text(p, "url"), use[1])
	# It becomes part of a path, so it has to look like the number it is.
	var file := "%s/%s.jpg" % [dir, StoreFiles.text(p, "md5")]
	if dir != "" and Game.safe_id(StoreFiles.text(p, "md5")) and FileAccess.file_exists(file):
		g.set(use[0], file)


## Names and pictures by item id. The older launcher packs the same into a
## file beside its list.
static func _catalogue(data: String) -> Dictionary:
	var out := {}
	var items: Variant = StoreFiles.json(data + "/cache/prod/catalog-cache.json").get("items")
	for id: String in items if items is Dictionary else {}:
		if items[id] is Dictionary and items[id].get("item") is Dictionary:
			out[id] = items[id].item
	var packed := StoreFiles.whole(data.get_base_dir() + "/Catalog/catcache.bin").strip_edges()
	var list: Variant = StoreFiles.parse(Marshalls.base64_to_utf8(packed)) if packed != "" else null
	for item: Variant in list if list is Array else []:
		if item is Dictionary:
			out[StoreFiles.text(item, "id")] = item
	return out
