class_name GameLibrary
## Every installed game Uchii can find, from every store.


## `{ stores, games }`: the names of the stores found on this computer, and
## their games with the last played first.
## `covers`: use the square covers fetched from SteamGridDB.
static func scan(covers := false) -> Dictionary:
	var stores: Array[String] = []
	var games: Array[Game] = []
	var steam := SteamLibrary.scan()
	if steam.found:
		stores.append("Steam")
	games.append_array(steam.games)
	var heroic := HeroicLibrary.scan()
	if heroic.found:
		stores.append("Heroic")
	var epic := EpicLibrary.scan()
	if epic.found:
		stores.append("Epic Games")
	games.append_array(joined(heroic.games, epic.games))
	for g in games:
		SteamGrid.dress(g, covers)
	date(games)
	return {"stores": stores, "games": sorted(games), "photos": steam.photos}


## A game that is in both shows once. Heroic starts it then, as it did before
## Uchii knew Epic's own launcher, and it knows how long it was played.
static func joined(heroic: Array[Game], epic: Array[Game]) -> Array[Game]:
	var out: Array[Game] = heroic.duplicate()
	var ids := heroic.map(func(g: Game) -> String: return g.id)
	for g in epic:
		if g.id not in ids:
			out.append(g)
	return out


## No store notes when a game was installed, but its folder was made then.
## Updates change the folder, not when it was made.
static func date(games: Array[Game]) -> void:
	var by_folder := {}
	for g in games:
		if g.folder != "":
			g.installed = int(FileAccess.get_modified_time(g.folder))
			by_folder[g.folder] = g
	if OS.get_name() != "Linux" or by_folder.is_empty():
		return
	var out := []
	var folders := by_folder.keys().map(func(f: String) -> String: return ButtonMap.for_shell(f))
	OS.execute("stat", PackedStringArray(["-c", "%W %n", "--"] + folders), out)
	for line: String in "".join(out).split("\n"):
		var made := line.get_slice(" ", 0).to_int()
		var g: Game = by_folder.get(line.substr(line.find(" ") + 1))
		if g and made > 0:
			g.installed = made


static func sorted(games: Array[Game]) -> Array[Game]:
	games.sort_custom(func(a: Game, b: Game) -> bool:
		if a.last_played != b.last_played:
			return a.last_played > b.last_played
		return a.title.naturalnocasecmp_to(b.title) < 0)
	return games
