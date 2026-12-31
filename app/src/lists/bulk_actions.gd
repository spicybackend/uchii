class_name BulkActions
extends RefCounted
## What can be done with all games that are in a long list now. The title of
## the menu says how many those are. Nothing in here deletes anything.

var _runs: CoverRun
var _download: RommDownload
var _batch: DownloadBatch
## Opens a menu: title, rows, what to do with a pick, bright, note.
var _menu: Callable
## Closes the one on top.
var _close: Callable
## Opens the account of a service.
var _account: Callable
## For sending them to the player's server, or null.
var send: SendMenus
## Opens the menu for where downloads go.
var _folder: Callable


func _init(runs: CoverRun, download: RommDownload, batch: DownloadBatch, menu: Callable, close: Callable, account: Callable, folder: Callable) -> void:
	_runs = runs
	_download = download
	_batch = batch
	_menu = menu
	_close = close
	_account = account
	_folder = folder


static func title(games: Array[Game]) -> String:
	return GameShelf.count(games.size()) + " shown"


func open(shelf: GameShelf, games: Array[Game]) -> void:
	var is_server := shelf.id == "server"
	_menu.call(title(games), func() -> Array: return server_rows(games) if is_server else rows_to_send(games) if shelf.id == RomShelf.TO_SEND else art_rows(games), _picked.bind(games), false,
		"What you pick here is done for every game in the list now. To choose others, search or filter first.")


# ---- pictures


func art_rows(games: Array[Game]) -> Array:
	if _runs.is_running():
		return [["stop_art", "x", "Stop getting pictures", ""]]
	var is_store := games[0].store != "rom"
	var what := "artwork" if is_store else "covers"
	var out := []
	var missing := CoverRun.size_of(CoverRun.plan(games, false))
	if missing > 0:
		out.append(["find", "magnifying-glass", "Find missing " + what, GameShelf.count(missing)])
	var ours := CoverRun.size_of(CoverRun.plan(games, true))
	if ours > 0:
		out.append(["again", "arrows-clockwise", "Fetch %s again" % what, GameShelf.count(ours), {"below": "What you chose yourself stays"}])
	if not Accounts.has("steamgriddb") and games.any(func(g: Game) -> bool: return not GameFacts.has_cover(g)):
		out.append(["key", "key", "Add a SteamGridDB key", "", {"below": "It has covers for many more games", "opens": true}])
	var away := to_send(games)
	if not away.is_empty():
		out.append(["send", "upload-simple", "Send to RomM", GameShelf.count(away.size()), {"below": "Those your server does not have"}])
	return out if not out.is_empty() else [["close", "check-circle", "Nothing to do for these", ""]]


## Only what the player came for.
func rows_to_send(games: Array[Game]) -> Array:
	var out := art_rows(games).filter(func(r: Array) -> bool: return r[0] == "send")
	return out if not out.is_empty() else [["close", "check-circle", "Nothing to send here", ""]]


## Those of the player's own that the server does not have.
func to_send(games: Array[Game]) -> Array[Game]:
	if send == null or games[0].store != "rom" or not send.is_possible():
		return [] as Array[Game]
	var there := send.all_there()
	return games.filter(func(g: Game) -> bool: return send.can_go(g, there))


# ---- downloads


## Those that are not here, not on their way, and of use here.
func to_fetch(games: Array[Game]) -> Array[Game]:
	return games.filter(func(g: RommGame) -> bool: return not _download.is_here(g) and not _download.has(g) and g.fits() and (OS.get_name() != "Windows" or RommDownload.fits_windows(g)))


func on_their_way(games: Array[Game]) -> Array[Game]:
	return games.filter(_download.has)


static func bytes_of(games: Array[Game]) -> int:
	return games.reduce(func(sum: int, g: RommGame) -> int: return sum + g.size, 0)


func server_rows(games: Array[Game]) -> Array:
	var out := []
	var some := to_fetch(games)
	if not some.is_empty():
		out.append(["download", "download-simple", "Download these", "%s, %s" % [GameShelf.count(some.size()), RommWords.size(bytes_of(some))], {"below": "Those that are not here yet"}])
	var coming := on_their_way(games)
	if not coming.is_empty():
		out.append(["stop", "x", "Stop these downloads", GameShelf.count(coming.size())])
	return out if not out.is_empty() else [["close", "check-circle", "Nothing to download here", ""]]


## Asks first, or says why it cannot be.
func ask(games: Array[Game]) -> void:
	_menu.call("Download %s?" % GameShelf.count(games.size()), func() -> Array:
		if _download.problem_with_all(games) != "":
			return [["close", "check-circle", "All right", ""], ["folder", "folder", "Where they go", RomPlaces.short(RommPlaces.folder(), 24)]]
		return [["close", "check-circle", "Not now", ""], ["do", "download-simple", "Download them", RommWords.size(bytes_of(games))], ["folder", "folder", "Where they go", RomPlaces.short(RommPlaces.folder(), 24)]]
	, func(id: String) -> void:
		if id == "folder":
			_folder.call()
			return
		_close.call()
		if id == "do":
			_batch.begin(games)
			_download.add_all(games)
	, false, func() -> String: return question(games))


func question(games: Array[Game]) -> String:
	var why := _download.problem_with_all(games)
	if why != "":
		return why
	var free: int = _download.free_in.call(RommPlaces.folder())
	return "Together they are %s, and %s are free in %s. They come one after the other, and wait while you play." % [RommWords.size(bytes_of(games)), RommWords.size(free), RomPlaces.short(RommPlaces.folder(), 40)]


func _picked(id: String, games: Array[Game]) -> void:
	if id == "key":
		_account.call("steamgriddb")
		return
	_close.call()
	match id:
		"find": _runs.start(games, false)
		"again": _runs.start(games, true)
		"stop_art": _runs.stop()
		"send": send.ask(to_send(games))
		"download": ask(to_fetch(games))
		"stop": _download.stop_all(on_their_way(games))
