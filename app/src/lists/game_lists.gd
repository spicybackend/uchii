class_name GameLists
extends Node
## The long lists of games: the ROMs on this device, the games on the player's
## RomM server, those of the stores, and what is saved. It opens their page,
## keeps it up to date and runs what is done for many games at once. main.gd
## opens its layers.

## Opens any other layer, and the menu of a game.
var open_layer := Callable()
var open_game := Callable()
## Shows what the buttons do now.
var show_hints := func() -> void: pass
## The games of the stores the player does not hide.
var store_games := func() -> Array[Game]: return []

## For the list of saves.
var saves: RommSaves
var saves_menus: SavesMenus
## For sending games to the server.
var send_menus: SendMenus

var retro := RetroGames.new()
var runs: CoverRun
var bulk: BulkActions

var _roms: RomLibrary
var _romm: RommLibrary
var _romm_covers: RommCovers
var _download: RommDownload
var _art: Art
var _page: GamesPage
var _store_art := ArtDownload.new()
## Opens a menu, see BulkActions.
var _menu: Callable
var _details: SaveDetails


func _init(roms: RomLibrary, romm: RommLibrary, romm_covers: RommCovers, download: RommDownload, art: Art) -> void:
	_roms = roms
	_romm = romm
	_romm_covers = romm_covers
	_download = download
	_art = art
	add_child(retro)
	add_child(_store_art)
	download.changed.connect(func() -> void:
		if page() and page().shelf is ServerShelf:
			page().show_progress())


## What it needs to do something for many games at once.
func set_up(activity: Activity, covers: RomCovers, grid: SteamGrid, batch: DownloadBatch, menu: Callable, close: Callable, account: Callable, folder: Callable, web: Web) -> void:
	retro.web = web
	_menu = menu
	# Nothing is fetched while a game runs.
	_store_art.is_paused = func() -> bool: return activity.quiet
	grid.is_paused = _store_art.is_paused
	_store_art.busy.connect(_art.mark)
	runs = CoverRun.new(activity, covers, grid, _store_art)
	bulk = BulkActions.new(runs, _download, batch, menu, close, account, folder)
	bulk.send = send_menus


## The page, while it is open.
func page() -> GamesPage:
	return _page if is_instance_valid(_page) and not _page.is_queued_for_deletion() else null


## `kind`: "roms", "server", "saves", "stores", or "to_send" for the ROMs that
## the server does not have.
func open(kind: String) -> void:
	var shelf: GameShelf
	match kind:
		"roms": shelf = RomShelf.new(_roms, _romm, retro)
		RomShelf.TO_SEND: shelf = RomShelf.new(_roms, _romm, retro, true)
		"server": shelf = ServerShelf.new(_romm, _roms, _download)
		"saves":
			shelf = SavedShelf.new(_roms, _romm, saves, self)
			_details = SaveDetails.new(shelf, saves_menus, _menu, open_game)
		_: shelf = StoreShelf.new(store_games)
	_page = GamesPage.new(shelf, _art)
	if kind == RomShelf.TO_SEND:
		_page.filter = RomShelf.NOT_THERE
	_page.chosen.connect(_chosen)
	_page.all_chosen.connect(func(games: Array[Game]) -> void:
		if shelf is SavedShelf:
			saves_menus.all()
		else:
			bulk.open(shelf, games))
	_page.opens.connect(open_layer)
	_page.moved_on.connect(show_hints)
	_page.seen.connect(func(games: Array) -> void:
		for g: Game in games:
			_romm_covers.want(g))
	open_layer.call(_page)


## A game of the server that is here has the menu of the one here.
func _chosen(g: Game) -> void:
	if _page.shelf is SavedShelf:
		_details.open(g)
		return
	var here: Game = (_page.shelf as ServerShelf).local(g) if _page.shelf is ServerShelf else null
	open_game.call(here if here else g)


func is_showing(g: Game) -> bool:
	return page() != null and page().is_showing(g)


func refresh_game(g: Game) -> void:
	if page():
		page().refresh_game(g)
