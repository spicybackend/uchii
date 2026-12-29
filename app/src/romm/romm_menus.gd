class_name RommMenus
extends RefCounted
## The menu of a game that is only on the player's RomM server, and the one for
## the folder such games go to.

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
	if turn == _turn and how != "ok" and how != _how:
		_how = how
		_again.call()


func rows(g: RommGame) -> Array:
	if not g.fits() or _is_here(g):
		return [["close", "check-circle", "All right", ""]]
	if _download.has(g):
		var is_next := _download.current().name_there == g.name_there
		return [["keep", "check-circle", "All right", ""], ["stop", "x", "Stop the download" if is_next else "Take it off the list", ""]]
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
		return about + "It waits for your server."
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
		"stop":
			_close.call()
			_download.stop(g)
		"folder": folder()
		_: _close.call()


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
