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
	games.append_array(heroic.games)
	for g in games:
		SteamGrid.dress(g, covers)
	return {"stores": stores, "games": sorted(games), "photos": steam.photos}


static func sorted(games: Array[Game]) -> Array[Game]:
	games.sort_custom(func(a: Game, b: Game) -> bool:
		if a.last_played != b.last_played:
			return a.last_played > b.last_played
		return a.title.naturalnocasecmp_to(b.title) < 0)
	return games
