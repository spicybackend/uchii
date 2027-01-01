class_name RommMenus
extends RefCounted
## The menu of a game that is only on the player's RomM server, the one for the
## folder such games go to, and the question before one is removed.

## It is over: how it went, see RommRemove, and how many bytes are free again.
signal removed(game: Game, how: String, bytes: int)

var _romm: RommLibrary
var _download: RommDownload
## Opens a menu: title, rows, what to do with a pick, bright, note.
var _menu: Callable
## Opens any other layer.
var _open: Callable
## Closes the one on top.
var _close: Callable
## Shows the menu on top again, as something in it has changed.
var _again: Callable
## How the server answered when the menu opened, see RommApi.
var _how := ""
## Why it cannot be fetched, once the player tried.
var _why := ""
## Goes up with each menu, so that a late answer is not about another game.
var _turn := 0
## What a look at a download said before it is removed, or empty.
var _found := []
## The game whose menu is open, or was the last.
var _game: RommGame


func _init(romm: RommLibrary, download: RommDownload, menu: Callable, open: Callable, close: Callable, again: Callable) -> void:
	_romm = romm
	_download = download
	_menu = menu
	_open = open
	_close = close
	_again = again
	download.arrived.connect(func(g: RommGame) -> void:
		if _game and g.name_there == _game.name_there:
			_again.call())


func game(g: RommGame) -> void:
	_how = _romm.state if _romm.state == "refused" else ""
	_why = ""
	_game = g
	_turn += 1
	_menu.call(g.plain_title(), func() -> Array: return rows(g), _picked.bind(g), false, func() -> String: return note(g))
	if _how == "" and g.fits():
		_romm.api.hello(Accounts.read("romm", "address"), _answered.bind(_turn))


func _answered(how: String, _version: Variant, turn: int) -> void:
	if turn != _turn:
		return
	if how == "ok" and _download.is_stuck() and _download.why_stuck() != "folder" and not _download.is_empty():
		# It is back.
		_download.resume()
		_again.call()
	elif how != "ok" and how != _how:
		_how = how
		_again.call()


func rows(g: RommGame) -> Array:
	if not g.fits() or _is_here(g):
		return [["close", "check-circle", "All right", ""]]
	if _download.has(g):
		var is_next := _download.current().name_there == g.name_there
		return [["again", "arrows-clockwise", "Try again", ""] if _download.is_stuck() else ["keep", "check-circle", "All right", ""], ["stop", "x", "Stop the download" if is_next else "Take it off the list", ""]]
	return [["download", "download-simple", "Download", RommWords.size(g.size)], ["folder", "folder", "Where it goes", RomPlaces.short(RommPlaces.folder(), 24)]]


func note(g: RommGame) -> String:
	var about := "%s, %s. " % [g.store_name(), RommWords.size(g.size)]
	if not g.fits():
		return about + RommWords.NOT_FOR_US
	if _is_here(g):
		return about + "It is on this device now."
	if _why != "":
		return about + _why
	if _how != "":
		return about + RommWords.long(_how)
	if _download.has(g) and _download.is_stuck():
		return about + (RommDownload.NO_FOLDER if _download.why_stuck() == "folder" else "It waits for your server.")
	if _download.has(g):
		return about + ("It is on its way." if _download.current().name_there == g.name_there else "It waits for its turn.")
	return about + RommWords.AWAY


## Its menu is still open after it came.
func _is_here(g: RommGame) -> bool:
	return _romm.is_here(g)


func _picked(id: String, g: RommGame) -> void:
	match id:
		"download":
			_why = _download.problem_with(g)
			if _why == "":
				_close.call()
				_download.add(g)
		"again":
			_close.call()
			_download.resume()
		"stop":
			_close.call()
			_download.stop(g)
		"folder": folder()
		_: _close.call()


## Asks before a download is removed. First it looks whether it is still what
## came from the server.
func remove(g: Game) -> void:
	var r := RommRecord.of(g).duplicate(true)
	if r.is_empty():
		return
	_turn += 1
	_found = []
	_menu.call("Remove %s?" % g.plain_title(), func() -> Array:
		var keep := [["keep", "check-circle", "Keep it", ""]]
		return keep + [["remove", "trash", "Remove", RommWords.size(_found[1])]] if _found and _found[0] == "ok" else keep
	, _remove_picked.bind(g, r), false, func() -> String: return remove_note(g, r))
	WorkerThreadPool.add_task(RommMenus._look.bind(get_instance_id(), _turn, r))


func remove_note(g: Game, r: Dictionary) -> String:
	if _found.is_empty():
		return "Looking at %s." % g.plain_title()
	if _found[0] != "ok":
		return RommRemove.WHY[_found[0]]
	return "This frees %s. Your saves stay. %s" % [RommWords.size(_found[1]), "You can download it again." if _romm.find(r.system, r.name) else "It is not on your server now, so you could not download it again."]


static func _look(id: int, turn: int, r: Dictionary) -> void:
	_looked.call_deferred(id, turn, RommRemove.look(r))


static func _looked(id: int, turn: int, found: Array) -> void:
	var m := instance_from_id(id) as RommMenus
	if m and m._turn == turn:
		m._found = found
		m._again.call()


func _remove_picked(id: String, g: Game, r: Dictionary) -> void:
	_close.call()
	if id == "remove":
		# The menu of the game too.
		_close.call()
		WorkerThreadPool.add_task(RommMenus._remove.bind(get_instance_id(), g, r))


static func _remove(id: int, g: Game, r: Dictionary) -> void:
	_gone.call_deferred(id, g, RommRemove.remove(r))


static func _gone(id: int, g: Game, out: Array) -> void:
	var m := instance_from_id(id) as RommMenus
	if m:
		m.removed.emit(g, out[0], out[1])


## Where games from the server go.
func folder() -> void:
	_menu.call("Downloads go to", func() -> Array:
		var out := []
		for path in RommPlaces.choices():
			var is_there := DirAccess.dir_exists_absolute(path) or path == RommPlaces.usual()
			out.append([path, "check-circle" if path == RommPlaces.folder() else "circle", RomPlaces.short(path, 34), RommWords.size(RommPlaces.free_in(path)) + " free" if is_there else "Not here now"])
		return out + [["add", "folder-plus", "Another folder", ""]]
	, func(id: String) -> void:
		if id == "add":
			_add_folder()
		else:
			Prefs.write(RommPlaces.PREF, id)
			_why = ""
	, false, "Each system has a folder of its own in there. Uchii finds the games in all of these.")


func _add_folder() -> void:
	var p := FolderPicker.new("Where should downloads go?")
	p.picked.connect(func(path: String) -> void:
		RomPlaces.add("roms", path)
		Prefs.write(RommPlaces.PREF, path)
		_close.call()
		_again.call())
	_open.call(p)
