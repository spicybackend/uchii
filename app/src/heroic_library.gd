class_name HeroicLibrary
## Finds the Epic games installed through Heroic, by reading Heroic's own
## files. It never writes to them.

const FLATPAK := "com.heroicgameslauncher.hgl"


## Heroic's settings folders, each with how that Heroic was installed.
static func roots() -> Dictionary:
	var custom := OS.get_environment("UCHII_HEROIC_DIR")
	if custom != "":
		return {custom: "native"}
	if OS.get_name() == "Windows":
		return {OS.get_environment("APPDATA") + "/heroic": "native"}
	var home := OS.get_environment("HOME")
	var config := OS.get_environment("XDG_CONFIG_HOME")
	return {
		(config if config != "" else home + "/.config") + "/heroic": "native",
		home + "/.var/app/" + FLATPAK + "/config/heroic": "flatpak",
	}


static func scan(from: Dictionary = roots()) -> Dictionary:
	var games := {}
	var found := false
	for root: String in from:
		if not DirAccess.dir_exists_absolute(root):
			continue
		found = true
		for g in _epic(root):
			if not games.has(g.id):
				g.via = from[root]
				games[g.id] = g
	var list: Array[Game] = []
	list.assign(games.values())
	return {"found": found, "games": GameLibrary.sorted(list)}


static func _epic(root: String) -> Array[Game]:
	var out: Array[Game] = []
	# legendary, the program Heroic uses for Epic, lists what is installed.
	var installed := _json(root + "/legendaryConfig/legendary/installed.json")
	if installed.is_empty():
		return out
	var known := {}
	var library: Variant = _json(root + "/store_cache/legendary_library.json").get("library")
	for entry: Variant in library if library is Array else []:
		if entry is Dictionary:
			known[entry.get("app_name", "")] = entry
	var played := _json(root + "/store/timestamp.json")
	for id: String in installed:
		var i: Variant = installed[id]
		if not i is Dictionary or not Game.safe_id(id) or i.get("is_dlc") == true:
			continue
		# On a card or drive that is not plugged in.
		if not DirAccess.dir_exists_absolute(_text(i, "install_path")):
			continue
		var about: Dictionary = known.get(id, {})
		var own: Dictionary = about.overrides if about.get("overrides") is Dictionary else {}
		var g := Game.new()
		g.store = "epic"
		g.id = id
		g.folder = _text(i, "install_path")
		g.title = _pick([_text(own, "title"), _text(about, "title"), _text(i, "title"), id])
		var times: Dictionary = played[id] if played.get(id) is Dictionary else {}
		var minutes: Variant = times.get("totalPlayed", 0)
		g.minutes = int(minutes) if minutes is float or minutes is int else 0
		var last := _text(times, "lastPlayed").left(19)
		if last.length() == 19:
			g.last_played = maxi(0, int(Time.get_unix_time_from_datetime_string(last)))
		_art(g, "cover", _pick([_text(own, "art_square"), _text(about, "art_square")]), "w=900&h=1200")
		_art(g, "hero", _pick([_text(own, "art_cover"), _text(about, "art_background"), _text(about, "art_cover")]), "w=1920&h=1080")
		_art(g, "logo", _text(about, "art_logo"), "")
		out.append(g)
	return out


static func _art(g: Game, part: String, from: String, size: String) -> void:
	if from.begins_with("file://"):
		from = from.trim_prefix("file://").uri_decode()
	if from.begins_with("/"):
		if FileAccess.file_exists(from):
			g.set(part, from)
	elif from.begins_with("https://"):
		# Epic's server makes the size asked for; the originals are huge.
		var sized := size != "" and from.contains("epicgames.com") and not from.contains("?")
		g.art_urls[part] = from + ("?" + size + "&resize=1" if sized else "")


static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or not j.data is Dictionary:
		return {}
	return j.data


static func _text(d: Dictionary, key: String) -> String:
	return d[key] if d.get(key) is String else ""


static func _pick(from: Array) -> String:
	for s: String in from:
		if s != "":
			return s
	return ""
