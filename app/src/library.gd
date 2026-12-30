class_name GameLibrary
## Every installed game Uchii can find, from every store.

## The programs games come from, each with its name. The player can hide the
## games of one.
const SOURCES := {"steam": "Steam", "epic": "Epic Games", "heroic": "Heroic", "xbox": "Xbox"}
const HIDDEN := "games/hidden"


## `{ stores, by_source, games }`: the names of the stores found on this
## computer, the games of each one that is here, and all of them with the last
## played first.
## `covers`: use the square covers fetched from SteamGridDB.
## Two looks that found the same have the same `mark`, and `seen` is for
## LibraryWatch.
static func scan(covers := false) -> Dictionary:
	var stores: Array[String] = []
	var by_source := {}
	# Before the files are read, so that what changes meanwhile is not missed.
	var seen := LibraryWatch.stores_now()
	var steam := SteamLibrary.scan()
	var found := {"steam": steam, "heroic": HeroicLibrary.scan(), "epic": EpicLibrary.scan(), "xbox": XboxLibrary.scan()}
	var each: Array[Game] = []
	for source: String in found:
		if found[source].found:
			stores.append(SOURCES[source])
			by_source[source] = found[source].games
			each.append_array(found[source].games)
	for g in each:
		SteamGrid.dress(g, covers)
	date(each)
	var mark := hash([stores, each.map(func(g: Game) -> Array: return [g.key(), g.by_epic, g.title, g.minutes, g.last_played, g.installed, g.needs_update, g.unlocked, g.achievements])])
	return {"stores": stores, "by_source": by_source, "games": shown(by_source, []), "photos": steam.photos, "mark": mark, "seen": seen}


## All games but those of the sources in `without`. One that is in both Heroic
## and Epic's launcher is still there when only one of them is hidden.
static func shown(by_source: Dictionary, without: Array) -> Array[Game]:
	var of := {}
	for source: String in SOURCES:
		of[source] = games_of({} if source in without else by_source, source)
	var out: Array[Game] = of.steam
	out.append_array(joined(of.heroic, of.epic))
	out.append_array(of.xbox)
	return sorted(out)


## The games of one source, a list of their own. One that is not on this
## computer has none.
static func games_of(by_source: Dictionary, source: String) -> Array[Game]:
	var out: Array[Game] = []
	out.assign(by_source.get(source, []))
	return out


static func hidden() -> Array:
	return Prefs.read(HIDDEN)


static func is_hidden(source: String) -> bool:
	return source in hidden()


static func hide(source: String, on: bool) -> void:
	var all := hidden().filter(func(s: Variant) -> bool: return s is String and s != source)
	Prefs.write(HIDDEN, all + [source] if on else all)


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
