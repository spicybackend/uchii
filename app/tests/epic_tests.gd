extends RefCounted
## Checks for games installed through Epic's own launcher. All made up.

const ITEM := "0123456789abcdef0123456789abcdef"
const MD5 := "00112233445566778899aabbccddeeff"

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-epic"
var root := base + "/com.epicgames.eglv2"


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	history()
	reading()
	links()
	older()
	both()
	places()
	closing()
	plays()
	t.wipe(base)


## A line of the history, for an installation called `key`.
func line(key: String, app: String, more := {}) -> String:
	var d := {
		"installationId": key, "complete": true, "dir": base + "/games/" + app, "platform": "Windows", "namespace": "ns" + app,
		"itemId": "item" + app, "artifactId": app, "version": "1.0", "tags": [""], "sidecar": {"revision": 0},
	}
	d.merge(more, true)
	return JSON.stringify(d)


func ids(lines: Array) -> Array:
	return EpicLibrary.installed(PackedStringArray(lines)).map(func(i: Dictionary) -> String: return i.id)


func history() -> void:
	const HEADER := '{"version":1,"writtenAt":"2026-12-08T01:08:04Z","entries":0}'
	var first := {"complete": false, "version": "", "pendingVersion": "1.0"}
	t.eq(ids([HEADER, line("A", "Quail", first)]), [], "a first download has no tile yet")
	t.eq(ids([HEADER, line("A", "Quail", first), line("A", "Quail")]), ["Quail"], "once it is there it has")
	var update := EpicLibrary.installed(PackedStringArray([line("A", "Quail"), line("A", "Quail", {"complete": false, "pendingVersion": "1.1"})]))
	t.eq([update.size(), update[0].updating], [1, true], "an update does not take the tile away")
	t.eq(ids([line("A", "Quail"), line("B", "Lark"), '{"installationId":"A","deleted":true,"writtenAt":"x"}']), ["Lark"], "a removed one is gone")
	t.eq(ids([line("A", "Quail"), '{"installationId":"A","deleted":true}', line("A", "Quail", first)]), [], "and does not come back while it is downloaded again")
	var moved := EpicLibrary.installed(PackedStringArray([line("A", "Quail", {"dir": "/old"}), line("A", "Quail", {"dir": "/new/"})]))
	t.eq(moved.map(func(i: Dictionary) -> String: return i.folder), ["/new"], "the last line counts")
	t.eq(ids([line("A", "Quail"), line("B", "Lark").left(60)]), ["Quail"], "a line cut short is not read")
	t.eq(ids([line("A", "Quail"), line("A", "Quail", {"complete": false}).left(60)]), ["Quail"], "and what was known before it stays")
	t.eq(ids(["{nonsense", "7", "[]", "null", '{"installationId":7}', line("A", "Quail", {"tags": null, "isFab": "", "parentInstallationId": null})]), ["Quail"], "nonsense in between does no harm")
	t.eq(ids([line("B", "Hats", {"parentInstallationId": "A"}), line("C", "Asset", {"isFab": true}), line("D", "Soon", {"preload": true})]), [], "add-ons, assets and games not out yet")


func reading() -> void:
	for app: String in ["Quail", "Lark", "Engine", "Twice", "Again", "a b"]:
		t.put(base + "/games/%s/x" % app, "")
	var lines := [
		line("1", "Quail", {"itemId": ITEM, "complete": false}), line("2", "Lark"), line("3", "Engine"), line("4", "Gone"),
		line("5", "Twice"), line("6", "Twice", {"dir": base + "/games/Again"}), line("7", "a b"), line("8", "../Lark", {"dir": base + "/games/Lark"}),
		line("9", "Near", {"dir": "games/Lark"}),
	]
	t.put(root + "/installations.jsonl", "\n".join(lines) + "\n" + '{"installationId":"2","comp')
	t.put(root + "/cache/prod/catalog-cache.json", JSON.stringify({"items": {
		ITEM: {"item": {"title": " Quail Quest ", "categories": [{"path": "public"}, {"path": "games"}], "keyImages": [
			{"type": "DieselGameBoxTall", "url": "https://cdn1.epicgames.com/a/tall", "md5": MD5},
			{"type": "DieselGameBox", "url": "https://cdn1.epicgames.com/a/wide.jpg", "md5": "../../secret"},
			{"type": "DieselGameBoxLogo", "url": "https://cdn1.epicgames.com/a/logo.png"},
			{"type": "Sale", "url": "https://cdn1.epicgames.com/a/sale.png"}, {"type": 7}, "odd"]}},
		"itemEngine": {"item": {"title": "An engine", "categories": [{"path": "engines"}]}},
		"itemLark": {"item": {"title": "", "keyImages": [{"type": "DieselGameBoxTall", "url": "file:///etc/passwd", "md5": MD5.reverse()}]}},
		"itemTwice": 7,
	}}))
	t.put(root + "/images/%s.jpg" % MD5, "x")
	t.put(base + "/secret.jpg", "x")
	var none := {"data": base + "/none", "via": "native", "pictures": ""}
	var r := EpicLibrary.scan([none, {"data": root, "via": "flatpak", "pictures": root + "/images"}] as Array[Dictionary])
	var games: Array[Game] = r.games
	t.eq([r.found, games.map(func(g: Game) -> String: return g.title)], [true, ["Again", "Lark", "Quail Quest"]], "games that are there, once each, named by their folder if need be")
	var quail := games[2]
	t.eq([quail.key(), quail.by_epic, quail.via, quail.epic_space, quail.epic_item, quail.folder, quail.needs_update], ["epic:Quail", true, "flatpak", "nsQuail", ITEM, base + "/games/Quail", true], "what is known of a game")
	t.eq([quail.cover, quail.hero, quail.logo], [root + "/images/%s.jpg" % MD5, "", ""], "a picture the launcher has already, and none from elsewhere")
	t.eq(quail.art_urls, {"cover": "https://cdn1.epicgames.com/a/tall?w=900&h=1200&resize=1", "hero": "https://cdn1.epicgames.com/a/wide.jpg?w=1920&h=1080&resize=1", "logo": "https://cdn1.epicgames.com/a/logo.png"}, "where to fetch the others")
	t.eq([games[1].cover, games[1].art_urls], ["", {}], "only from the web")
	t.eq(EpicLibrary.scan([none] as Array[Dictionary]), {"found": false, "games": [] as Array[Game]}, "no launcher")
	t.eq(EpicLibrary.scan([{"data": base + "/games", "via": "native", "pictures": ""}] as Array[Dictionary]), {"found": true, "games": [] as Array[Game]}, "nothing installed yet")
	t.put(root + "/cache/prod/catalog-cache.json", "{ cut short")
	var bare: Array[Game] = EpicLibrary.scan([{"data": root, "via": "native", "pictures": ""}] as Array[Dictionary]).games
	t.eq(bare.map(func(g: Game) -> String: return g.title), ["Again", "Engine", "Lark", "Quail"], "without the names it still finds them")
	var file := base + "/long"
	t.put(file, "%s\n%s\n%s\n" % ["é".repeat(100), "b".repeat(50), "c".repeat(50)])
	t.eq([Array(StoreFiles.last_lines(file, 120)), StoreFiles.last_lines(file).size(), StoreFiles.last_lines(base + "/none").size()], [["b".repeat(50), "c".repeat(50)], 3, 0], "of a very long history only the end")


func mine(space: String, item: String, id := "Quail", via := "native") -> Game:
	var g: Game = t.game("epic", id, via)
	g.by_epic = true
	g.epic_space = space
	g.epic_item = item
	return g


func links() -> void:
	const START := "com.epicgames.launcher://apps/%s?action=launch&silent=true"
	var full := START % "ns%3Ait%3AQuail"
	t.eq(Launcher.link(mine("ns", "it")), full, "the link")
	for bad: Array in [["", ""], ["ns", ""], ["ns", "it?action=x"], ["n s", "it"], ["ns", "it\n"], ["..", "it"], ["ns%3A", "it"]]:
		t.eq(Launcher.link(mine(bad[0], bad[1])), START % "Quail", "only the name with %s" % [bad])
	for bad: String in ["", "a b", "a&silent=false", "a%3Ab", "$(x)", "a\n"]:
		t.eq(Launcher.launch(mine("ns", "it", bad)), 0, "refused id: " + bad)
	var command := func(g: Game, has: String) -> Array: return Array(Launcher.command(g, func(p: String) -> bool: return p == has)).slice(5)
	t.eq(command.call(mine("ns", "it"), "EpicGamesLauncher"), ["EpicGamesLauncher", full], "from a package")
	t.eq(command.call(mine("ns", "it", "Quail", "flatpak"), "EpicGamesLauncher"), ["flatpak", "run", "com.epicgames.launcher", full], "the Flatpak")
	t.eq(command.call(mine("ns", "it"), "heroic"), ["xdg-open", full], "not on the path, and never Heroic")
	t.eq(Array(Launcher.command(mine("ns", "it"), func(_p: String) -> bool: return true)).slice(0, 5), Launcher.CLEAN, "without what Steam put in")
	t.eq([mine("", "").starts_in(), t.game("epic", "Quail").starts_in(), t.game("steam", "1").starts_in()], ["Epic Games", "Heroic", "Steam"], "who starts it")
	t.eq([mine("", "").by_heroic(), t.game("epic", "Quail").by_heroic(), t.game("steam", "1").by_heroic()], [false, true, false], "only Heroic ends with its game")


func older() -> void:
	var dir := base + "/Data/Manifests"
	var put := func(file: String, d: Dictionary, start := "") -> void:
		var all := {"AppName": "Wren", "DisplayName": "Wren Song", "InstallLocation": base + "/games/Quail", "CatalogNamespace": "ns", "CatalogItemId": "it", "MainGameAppName": "Wren", "AppCategories": ["public", "games", "applications"], "bIsIncompleteInstall": false}
		all.merge(d, true)
		t.put(dir + "/" + file, start + JSON.stringify(all))
	put.call("1.item", {}, "\ufeff")
	put.call("2.item", {"AppName": "Hats", "DisplayName": "Hats"})
	put.call("3.item", {"AppName": "Half", "MainGameAppName": "Half", "bIsIncompleteInstall": true})
	put.call("4.item", {"AppName": "UE", "MainGameAppName": "", "AppCategories": ["engines"]})
	put.call("5.item", {"AppName": "Robin", "MainGameAppName": "", "DisplayName": "", "CatalogNamespace": null, "CatalogItemId": "other", "AppCategories": null, "InstallLocation": (base + "/games/Lark").replace("/", "\\")})
	put.call("6.txt", {"AppName": "Text", "MainGameAppName": "Text"})
	t.put(dir + "/7.item", "{ cut")
	t.put(base + "/Data/Catalog/catcache.bin", Marshalls.utf8_to_base64(JSON.stringify([{"id": "it", "title": "Wren Song", "keyImages": [{"type": "DieselGameBoxTall", "url": "https://cdn1.epicgames.com/w.jpg"}]}, 7])))
	var games: Array[Game] = EpicLibrary.scan([{"data": dir, "via": "native", "pictures": ""}] as Array[Dictionary]).games
	t.eq(games.map(func(g: Game) -> String: return g.title), ["Lark", "Wren Song"], "the older launcher: no add-ons, engines or halves")
	t.eq([Launcher.link(games[1]).get_slice("/", 3), Launcher.link(games[0]).get_slice("/", 3)], ["ns%3Ait%3AWren?action=launch&silent=true", "Robin?action=launch&silent=true"], "their links")
	t.eq(games[1].art_urls.keys(), ["cover"], "pictures from its own catalogue")


func both() -> void:
	var heroic: Array[Game] = [t.game("epic", "Quail", "flatpak")]
	var epic: Array[Game] = [mine("ns", "it"), mine("ns", "it", "Lark")]
	var all := GameLibrary.joined(heroic, epic)
	t.eq(all.map(func(g: Game) -> String: return "%s %s" % [g.key(), g.starts_in()]), ["epic:Quail Heroic", "epic:Lark Epic Games"], "a game in both shows once, and Heroic starts it")
	t.eq(GameLibrary.joined([] as Array[Game], epic)[0].key(), all[0].key(), "without Heroic it keeps its place")


func places() -> void:
	var before := {}
	for v: String in ["UCHII_EPIC_DIR", "HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME"]:
		before[v] = OS.get_environment(v)
		OS.unset_environment(v)
	OS.set_environment("HOME", "/h")
	if OS.get_name() == "Linux":
		var r := EpicLibrary.roots()
		t.eq([r[0].data, r[0].pictures], ["/h/.local/share/com.epicgames.eglv2", "/h/.cache/com.epicgames.eglv2/images"], "where a package keeps its files")
		t.eq([r[1].data, r[1].pictures, r[1].via], ["/h/.var/app/com.epicgames.launcher/data/com.epicgames.eglv2", "/h/.var/app/com.epicgames.launcher/cache/com.epicgames.eglv2/images", "flatpak"], "and the Flatpak")
	OS.set_environment("UCHII_EPIC_DIR", "/x")
	t.eq(EpicLibrary.roots().map(func(r: Dictionary) -> String: return r.data), ["/x"], "another folder for tests")
	for v: String in before:
		if before[v] == "":
			OS.unset_environment(v)
		else:
			OS.set_environment(v, before[v])


func closing() -> void:
	# Epic's launcher is ours (50), or was open already (70).
	var all := {1: [0, "init"], 31: [1, "uchii"], 50: [31, "/usr/lib/epic-games-launcher/EpicGamesLauncher com.epicgames.launcher://x"], 51: [50, "python3 proton"], 52: [51, "Z:\\quail.exe"], 53: [1, "wineserver"],
		54: [50, "own.x86_64"], 55: [54, "child"], 70: [1, "EpicGamesLauncher"], 71: [70, "lark.exe"]}
	for p: int in all:
		all[p] = {"parent": all[p][0], "command": all[p][1]}
	var of := func(p: int) -> Array:
		var out := GameCloser.belonging(p, all, 31, func(q: int) -> String: return {51: "Quail", 52: "Quail", 53: "Quail"}.get(q, ""))
		out.sort()
		return out
	t.eq([of.call(52), of.call(55), of.call(71)], [[51, 52, 53], [54, 55], [71]], "closing a game leaves Epic's launcher alone")
	t.eq([of.call(50), of.call(70)], [[], []], "it is no game itself")
	const FOLDER := "/h/.local/share/com.epicgames.eglv2/compat/compatdata/Quail"
	for pair: Array in [[["A=1", "WINEPREFIX=" + FOLDER + "/pfx/"], "Quail"], [["STEAM_COMPAT_DATA_PATH=" + FOLDER], "Quail"], [["HEROIC_APP_NAME=Lark", "WINEPREFIX=/x"], "Lark"], [["PWD=" + FOLDER, "WINEPREFIX=/h/other"], ""]]:
		t.eq(GameCloser.game_in(PackedStringArray(pair[0])), pair[1], "whose process: %s" % [pair[0]])


func plays() -> void:
	var g := mine("ns", "it")
	t.eq([g.playtime_text(), t.game("epic", "Quail").playtime_text()], ["Not played here yet", "Not played yet"], "Epic's launcher does not say how long")
	var file := base + "/plays.json"
	RomPlays.new(file).add(g, 1900, 5000)
	RomPlays.new(file).dress([g] as Array[Game])
	t.eq([g.minutes, g.last_played, g.playtime_text()], [31, 5000, "31 min played"], "so Uchii counts")
	var now := [0]
	for windows: bool in [true, false]:
		var c := PlayClock.new()
		c.clock = func() -> int: return now[0]
		c.counts_sleep = windows
		c.start()
		# Behind a game Uchii looks less often, and can be held up for long.
		for gap: int in [250, 1000, 4000, 25000]:
			now[0] += gap
			c.look()
		t.eq(c.look(), 30250, "no time that was played is lost, Windows %s" % windows)
		now[0] += 3600000
		t.eq(c.look(), 30250 + (PlayClock.LONGEST if windows else 3600000), "an hour without a look, Windows %s" % windows)
		c.start()
		t.eq(c.look(), 0, "and from nothing again")
