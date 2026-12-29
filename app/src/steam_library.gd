class_name SteamLibrary
## Finds the games Steam has installed, by reading Steam's own files.
## It never writes to them and never contacts Steam.

const FULLY_INSTALLED := 4
const UPDATE_REQUIRED := 2
## Steamworks Common Redistributables, Proton Voice Files, and the Proton
## runtimes for EasyAntiCheat and BattlEye. They carry no tool manifest.
const NOT_GAMES: Array[String] = ["228980", "3086180", "1826330", "1161040"]
const ART_SERVER := "https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/"


## Folders Steam may live in on this computer.
static func roots() -> Array[String]:
	var out: Array[String] = []
	var custom := OS.get_environment("UCHII_STEAM_DIR")
	if custom != "":
		out.append(custom)
		return out
	if OS.get_name() == "Windows":
		var lines := []
		OS.execute("reg", ["query", "HKCU\\Software\\Valve\\Steam", "/v", "SteamPath"], lines)
		for line: String in "".join(lines).split("\n"):
			if line.contains("REG_SZ"):
				out.append(line.get_slice("REG_SZ", 1).strip_edges())
		out.append("C:/Program Files (x86)/Steam")
	else:
		var home := OS.get_environment("HOME")
		for p: String in ["/.local/share/Steam", "/.steam/steam", "/.steam/root", "/.var/app/com.valvesoftware.Steam/.local/share/Steam"]:
			out.append(home + p)
	return out


## `{ found, games, photos }`: whether Steam is here at all, and its games with the
## last played first, and the player's screenshots as `[file, app id]`.
static func scan(from: Array[String] = roots()) -> Dictionary:
	var games := {}
	var found := false
	var photos := []
	for root in from:
		if not DirAccess.dir_exists_absolute(root + "/steamapps"):
			continue
		found = true
		var user := _user(root)
		var played := _play_history(user)
		var progress := SteamAchievements.counts(user) if user != "" else {}
		if photos.is_empty() and user != "":
			photos = _screenshots(user)
		for library in _libraries(root):
			for game in _installed(library):
				if games.has(game.id):
					continue
				var p: Dictionary = played.get(game.id, {})
				game.minutes = int(p.get("playtime", "0"))
				game.last_played = maxi(game.last_played, int(p.get("lastplayed", "0")))
				_find_art(root, game)
				if user != "":
					_note_progress(user, game, progress)
				games[game.id] = game
	var list: Array[Game] = []
	list.assign(games.values())
	return {"found": found, "games": GameLibrary.sorted(list), "photos": photos}


static func _note_progress(user: String, g: Game, progress: Dictionary) -> void:
	g.steam_user = user
	var c: Vector2i = progress.get(g.id, Vector2i.ZERO)
	if c == Vector2i.ZERO:
		var a := SteamAchievements.of(user, g.id)
		c = Vector2i(a.done, a.total)
	g.unlocked = c.x
	g.achievements = c.y


## The newest ones, at most 200.
static func _screenshots(user: String) -> Array:
	var out := []
	var all := user + "/760/remote"
	for id in DirAccess.get_directories_at(all) if DirAccess.dir_exists_absolute(all) else PackedStringArray():
		var dir := "%s/%s/screenshots" % [all, id]
		for file in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
			if file.get_extension().to_lower() in ["jpg", "png"]:
				out.append([dir + "/" + file, id])
	# Their names start with the date.
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0].get_file() > b[0].get_file())
	return out.slice(0, 200)


static func _libraries(root: String) -> Array[String]:
	var out: Array[String] = [root]
	var file := Vdf.block(Vdf.read(root + "/steamapps/libraryfolders.vdf"), ["libraryfolders"])
	for k: String in file:
		var v: Variant = file[k]
		# Old files hold the path itself, newer ones a block with it.
		var path := ""
		if v is Dictionary:
			path = v.get("path", "")
		elif k.is_valid_int():
			path = v
		path = path.replace("\\", "/")
		if path != "" and path not in out:
			out.append(path)
	return out


static func _installed(library: String) -> Array[Game]:
	var out: Array[Game] = []
	var apps := library + "/steamapps"
	# A library on a card or drive that is not plugged in is skipped here.
	for file in DirAccess.get_files_at(apps) if DirAccess.dir_exists_absolute(apps) else PackedStringArray():
		if not (file.begins_with("appmanifest_") and file.ends_with(".acf")):
			continue
		var app := Vdf.block(Vdf.read(apps + "/" + file), ["appstate"])
		var id: String = app.get("appid", "")
		var title: String = app.get("name", "")
		var state := int(app.get("stateflags", "0"))
		if not id.is_valid_int() or title == "" or state & FULLY_INSTALLED == 0:
			continue
		if id in NOT_GAMES or _is_tool(apps + "/common/" + app.get("installdir", "")):
			continue
		var g := Game.new()
		g.store = "steam"
		g.id = id
		g.title = title
		for part: Array in [["hero", "library_hero.jpg"], ["cover", "library_600x900.jpg"], ["logo", "logo.png"]]:
			g.art_urls[part[0]] = ART_SERVER + id + "/" + part[1]
		g.needs_update = state & UPDATE_REQUIRED != 0
		g.last_played = int(app.get("lastplayed", "0"))
		g.folder = apps + "/common/" + app.get("installdir", "")
		out.append(g)
	return out


## Proton and the Steam Linux Runtimes carry this file, games do not.
static func _is_tool(folder: String) -> bool:
	return FileAccess.file_exists(folder + "/toolmanifest.vdf")


## The folder of the account used last, or "".
static func _user(root: String) -> String:
	var newest := ""
	var time := -1
	var users := root + "/userdata"
	if not DirAccess.dir_exists_absolute(users):
		return ""
	for user in DirAccess.get_directories_at(users):
		var file := "%s/%s/config/localconfig.vdf" % [users, user]
		if FileAccess.file_exists(file) and int(FileAccess.get_modified_time(file)) > time:
			newest = users + "/" + user
			time = int(FileAccess.get_modified_time(file))
	return newest


## Play time per app id.
static func _play_history(user: String) -> Dictionary:
	if user == "":
		return {}
	return Vdf.block(Vdf.read(user + "/config/localconfig.vdf"), ["UserLocalConfigStore", "Software", "Valve", "Steam", "apps"])


## Steam keeps the pictures either in the app's folder or, for newer games,
## one level down in folders named by a hash.
static func _find_art(root: String, g: Game) -> void:
	for user in DirAccess.get_directories_at(root + "/userdata") if DirAccess.dir_exists_absolute(root + "/userdata") else PackedStringArray():
		var grid := "%s/userdata/%s/config/grid/%s" % [root, user, g.id]
		for ext: String in [".png", ".jpg"]:
			g.cover = _first(g.cover, grid + "p" + ext)
			g.hero = _first(g.hero, grid + "_hero" + ext)
			g.logo = _first(g.logo, grid + "_logo" + ext)
	var cache := "%s/appcache/librarycache/%s" % [root, g.id]
	if not DirAccess.dir_exists_absolute(cache):
		return
	var folders: Array[String] = [cache]
	for d in DirAccess.get_directories_at(cache):
		folders.append(cache + "/" + d)
	for d in folders:
		g.hero = _first(g.hero, d + "/library_hero.jpg")
		g.cover = _first(g.cover, d + "/library_600x900.jpg")
		g.cover = _first(g.cover, d + "/library_capsule.jpg")
		g.logo = _first(g.logo, d + "/logo.png")


static func _first(have: String, path: String) -> String:
	return path if have == "" and FileAccess.file_exists(path) else have
