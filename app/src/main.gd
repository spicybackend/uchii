extends Control
## Uchii: ties the library, the controller and the Pocket theme together.

enum { LOADING, HOME, MOVING, STARTING, PLAYING }

## Pause between frames in microseconds: while in use, left alone, and
## behind another window (a game).
const BUSY := 6900
const RESTING := 33000
const AWAY := 250000
## The same while Uchii listens for buttons behind a game, which has to be
## noticed at once.
const AWAY_COMBO := 40000

## A look for a newer version by itself waits so many seconds after the start,
## and until nobody has touched anything for a while.
const SETTLED := 60
const QUIET := 5.0

var state := LOADING
## What has a tile: games from stores, systems, and pinned ROM games.
var games: Array[Game] = []
var stores: Array[String] = []

var _art := Art.new()
var _download := ArtDownload.new()
var _xbox_art := XboxArt.new()
var _pad := Pad.new()
var _sounds := {}
var _view: Control
var _banner: PocketBanner
var _grid: PocketGrid
var _count: Label
## What is open over the home screen; the last one has the controller.
var _layers: Array[Layer] = []
var _buttons := ButtonMap.new()
var _pointer := Pointer.new()
## The task that is closing a game.
var _closer := -1
var _system := SystemControl.new()
var _web := Web.new()
var _sgdb := SteamGrid.new()
var _retro := Retro.new()
var _photos := Photos.new()
var _reports := Reports.new()
var _trailers := Trailers.new()
## A smoothed guess, -1 when not known.
var _minutes_left := -1.0
var _ticks := 0
var _starting: Starting
var _dark := false
var _idle := 0.0
## The one in the banner.
var _game: Game
## The one being started or played.
var _started: Game
## The emulated game is in front. It can also run behind another one: then nothing
## that is for the game in front may reach it. See _front_told.
var _over_rom := false
## The store game that was started over it, or null.
var _beside: Game
var _front := FrontGame.new()
## All games of the stores, and those of them that are not hidden.
var _store_games: Array[Game] = []
var _shown_games: Array[Game] = []
## See GameLibrary.scan.
var _by_source := {}
var _screenshots := []
var _roms := RomLibrary.new()
var _romm := RommLibrary.new()
var _romm_covers := RommCovers.new(_romm.api)
var _romm_download := RommDownload.new(_romm)
var _romm_menus: RommMenus
var _saves := RommSaves.new(_romm)
var _send := RommSend.new(_romm)
var _send_feed: SendFeed
var _saves_menus := SavesMenus.new(_saves, _open_menu_of, func() -> void: _drop(_layers[-1]), _refresh_menu)
var _send_menus := SendMenus.new(_send, _romm, _saves, _open_menu_of, func() -> void: _drop(_layers[-1]), _refresh_menu)
var _saves_feed: SavesFeed
## What is here or on the server changed, and the screen does not show it yet.
var _is_stale := false
var _rom_menus: RomMenus
var _player := RomPlayer.new()
var _state_buttons := StateButtons.new(_player, _buttons)
var _closing_news: ClosingNews
## Uchii ends as soon as the game has.
var _is_leaving := false
var _installer := FlatpakInstall.for_here()
var _covers := RomCovers.new()
var _activity := Activity.new()
var _feed := ActivityFeed.new(_activity, _roms)
var _looks := GameLooks.new(_activity)
var _unlocks := RetroSession.new(_activity, _retro)
var _watch := LibraryWatch.new()
var _start_watch := StartWatch.new()
var _pill := StatusPill.new()
var _lists := GameLists.new(_roms, _romm, _romm_covers, _romm_download, _art)
var _news := NewVersion.new()
var _settings: SettingsDesk
## The player is on the status pill, not on a tile.
var _on_pill := false
## The banner and the hints wait until the mouse stays on something, as it
## passes over many tiles on its way.
var _calm := Timer.new()
var _power := PowerWatch.new()
const CALM := 0.07
var _widgets: Array[HomeWidget] = []
var _log := PlayLog.new()
var _hints_left: HBoxContainer
var _hints_right: HBoxContainer
## The ones at the left of an open page.
var _hints_page: HBoxContainer
var _places := HomePlaces.new()
## Where each widget was before a move or a new size, to put it back.
var _cells_before: Array = []
## The same for the games, and the order they were kept in.
var _places_before := {}
var _sort_before := GameSort.OWN
## The one being moved was only just added.
var _is_new := false
var _rows := 2
var _scanning := false
## Asked for while one was going on already.
var _scan_again := false
var _was_looking := false
## The page is made again even if the look finds nothing new.
var _scan_loudly := true
## What the last look at the stores found, see GameLibrary.scan.
var _store_mark := 0
## The program that starts the game, while it runs.
var _process_id := 0
var _started_at := 0
## Runs from when the game took over.
var _played := PlayClock.new()
## Uchii is in front again, but it may have been only the launcher that closed
## its window, with the game still to come. Until the player does something.
var _may_follow := false
## The player looked at Uchii and went back to the game that still ran.
var _went_back := false
## Of the stores that tell nobody, the Xbox app too. It is named after the first.
var _epic_plays := RomPlays.new("user://epic_plays.json")
## Made before anything writes a setting: it tells a new player by that.
var _setup := SetupFlow.new(_open, func(l: Layer) -> void: _drop(l), _drop_all)
var _queue := InstallQueue.new(_installer)


func _ready() -> void:
	_rows = clampi(Prefs.read("home/rows"), 1, 3)
	_read_widgets()
	_places = HomePlaces.read(Prefs.read("home/places"))
	get_tree().auto_accept_quit = false
	add_child(_art)
	add_child(_download)
	add_child(_xbox_art)
	_xbox_art.known.connect(func(_g: Game) -> void: _download.fill(_shown_games))
	add_child(_pad)
	add_child(_buttons)
	add_child(_pointer)
	_buttons.close_wanted.connect(_close_game)
	_buttons.game_wanted.connect(_player.do)
	_buttons.display_wanted.connect(_player.change_display)
	# A game behind another one is not stopped, and hears nothing of the panel.
	_buttons.panel_shown.connect(func(on: bool) -> void: _player.panel_shown(on and GameCloser.emulator == FrontGame.YES))
	_buttons.emulator = _player.process_id
	_front.emulator = _player.process_id
	_front.may = func() -> bool: return not _buttons.is_panel_open()
	_front.told.connect(_front_told)
	add_child(_front)
	_player.again.connect(_start_rom, CONNECT_DEFERRED)
	_buttons.game = _game_under_panel
	_buttons.found.connect(_buttons_changed)
	_buttons.changed.connect(_buttons_changed)
	_buttons.quick_wanted.connect(func() -> void: _pad.pressed.emit("quick"))
	if _buttons.windows:
		_buttons.windows.pressed.connect(func(action: String) -> void: _pad.pressed.emit(action))
	add_child(_system)
	add_child(_web)
	_art.web = _web
	add_child(_reports)
	for service: Node in [_sgdb, _retro, _photos, _trailers, _unlocks]:
		service.set("web", _web)
		add_child(service)
	add_child(_news)
	add_child(_romm)
	add_child(_roms)
	_roms.romm = _romm
	# First it has to know which of its games are here, or a new one would show
	# twice for a moment.
	_roms.changed.connect(func() -> void: _romm.use_local(_roms.roms))
	_romm.settled.connect(_games_changed)
	_romm.changed.connect(_games_changed)
	_romm_menus = RommMenus.new(_romm, _romm_download, _open_menu_of, _open, func() -> void: _drop(_layers[-1]), _refresh_menu)
	_rom_menus = RomMenus.new(_roms, _installer, _open_menu_of, _open, func() -> void: _drop(_layers[-1]))
	_rom_menus.choose_folder = _romm_menus.folder
	_rom_menus.look_again = func(words: Callable) -> void:
		_looks.ask(["roms"], words)
		_roms.look()
	_settings = SettingsDesk.new(_settings_tools(), _buttons, _roms, _rom_menus, _romm, _news, _reports, _saves_menus, _send_menus)
	_settings.help.after_reset = _all_reset
	_settings.help.set_up_again = _setup.again
	_player.shortcuts = _settings.controls.in_games.shortcuts
	add_child(_covers)
	add_child(_romm_covers)
	add_child(_romm_download)
	_connect_activity()
	_set_up_lists()
	_romm_covers.is_seen = func(g: Game) -> bool: return _lists.is_showing(g) or _layers.any(func(l: Layer) -> bool: return l is RomPage and l.is_showing(g))
	_covers.is_seen = func(g: Game) -> bool: return games.any(func(one: Game) -> bool: return one.key() == g.key()) or _layers.any(func(l: Layer) -> bool: return l is RomPage and l.is_showing(g))
	_covers.got.connect(_got_cover)
	_romm_covers.got.connect(_got_cover)
	add_child(_installer)
	_installer.changed.connect(_refresh_menu)
	add_child(_queue)
	_queue.changed.connect(_refresh_menu)
	_installer.done.connect(func(_what: String, _problem: String) -> void: _roms.look())
	# The look that began before one got here does not know it.
	_roms.looked.connect(func(last: bool) -> void:
		if last:
			_queue.found(_roms.installed.keys())
			_refresh_menu()
			if _grid:
				_note_new_games())
	_player.library = _roms
	add_child(_player)
	add_child(_state_buttons)
	_follow_saves()
	_player.says.connect(func(text: String) -> void:
		if _starting:
			_starting.say(text))
	_closing_news = ClosingNews.new(_activity, _player)
	_roms.looked.connect(_player.catch_up.unbind(1))
	_player.failed.connect(_rom_failed)
	_player.still_saves.connect(_still_saves)
	_player.ended.connect(func() -> void:
		_rom_is_over()
		_use_library())
	_player.kept.connect(func(_g: Game, _choice: String, files: Dictionary) -> void:
		# Not for a time Uchii did not see end, nor when it starts once more.
		if not files.has("late") and files.how != "refused":
			_unlocks.ended(_player.lasted()))
	_retro.changed.connect(_facts_changed)
	_photos.changed.connect(_facts_changed)
	_trailers.ready_to_play.connect(func(g: Game, file: String) -> void:
		if _can_show_trailer() and _game.key() == g.key():
			_banner.play_video(file))
	_download.got.connect(func(g: Game) -> void:
		_art.forget(g)
		_banner.refresh(g)
		_grid.refresh(g))
	_pad.moved.connect(_on_move)
	_pad.pressed.connect(_on_press)
	_pad.used.connect(_wake)
	_pad.meant.connect(func() -> void: _may_follow = false)
	_pad.wrote.connect(_on_text)
	_pad.can_hold = _can_hold
	_pad.held.connect(_on_hold)
	_pad.icons_changed.connect(_show_buttons)
	for s: String in ["move", "pick", "back"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://sounds/%s.wav" % s)
		p.volume_db = -14.0
		add_child(p)
		_sounds[s] = p
	_calm.one_shot = true
	_calm.wait_time = CALM
	_calm.timeout.connect(func() -> void:
		_follow_focus()
		_show_focus())
	add_child(_calm)
	var minute := Timer.new()
	minute.wait_time = 10.0
	minute.autostart = true
	minute.timeout.connect(_tick)
	add_child(minute)
	# On Windows each look starts a program, so only while Uchii is in front.
	_power.may = func() -> bool: return state != PLAYING and (OS.get_name() != "Windows" or get_window().has_focus())
	_power.changed.connect(func() -> void:
		if _grid:
			_tick_status())
	add_child(_power)
	var watch := Timer.new()
	watch.wait_time = 1.0
	watch.autostart = true
	watch.timeout.connect(_watch_game)
	add_child(watch)
	_start_watch.over.connect(_did_not_start)
	_start_watch.came.connect(func(g: Game) -> void:
		if state == HOME and not get_window().has_focus():
			_started = g
			_hand_over())
	add_child(_start_watch)
	_watch.may = func() -> bool: return state == HOME and get_window().has_focus() and not _player.is_running()
	_watch.roms_seen = func() -> Array: return _roms.seen
	_watch.stale.connect(func(in_stores: bool, in_roms: bool) -> void:
		if in_stores:
			_look_in_stores(true)
		if in_roms:
			_roms.look(true))
	add_child(_watch)
	_set_up_setup()
	Input.joy_connection_changed.connect(func(device: int, on: bool) -> void:
		print("controller %d %s: %s" % [device, "on" if on else "off", Input.get_joy_name(device)])
		_show_buttons.call_deferred())
	print("Uchii %s, %s, %s" % [ProjectSettings.get_setting("application/config/version"), RenderingServer.get_video_adapter_name(), DisplayServer.get_name()])
	_dark = Themes.wants_dark()
	_build()
	rescan()
	WorkerThreadPool.add_task(func() -> void: SteamShelf.dress())
	_setup.begin()
	_settings.help.look_back(_setup.is_first)
	_buttons.want("front")


## Uchii goes on hearing the buttons for the emulated game behind a window that is
## no game: nobody tells when the player is back, and until the next look the
## first presses would be lost. Each one looks for itself whether the game is in
## front, see RomPlayer.by_button. Another game has them for its own.
func _hears_for_rom() -> bool:
	return _over_rom or (_beside == null and _started != null and _started.store == "rom")


## The Uchii button works together with others in the game that runs now.
func _is_combo() -> bool:
	return _hears_for_rom() and _player.is_ours() and _player.keys.get("with") == "right"


## Uchii itself listens for buttons in the game that runs.
func _has_state_buttons() -> bool:
	return _hears_for_rom() and _player.is_ours() and (_player.keys.save != "" or _player.keys.load != "")


## A window nobody sees may only draw once a second, and Uchii would wait for
## that each time. So it does not draw while it has to hear buttons at once.
func _listen_behind(on: bool) -> void:
	RenderingServer.render_loop_enabled = not on
	_state_buttons.listens = on and _has_state_buttons()


## Steam's menus only have something to say about games of its own. In others
## its button still opens them.
##
## What the panel offers and closes goes by the window in front, never by what
## Uchii started last.
func _game_under_panel() -> Dictionary:
	var over := GameCloser.emulator
	var other := _beside if _beside else _started
	var about := {"rows": []}
	var closes := {"pid": 0, "choice": ""}
	if over == FrontGame.YES:
		about = _player.about()
		about.hint = Shortcuts.reminder(_player.keys, ExtraButtons.names(), _player.fast_alone()) if _player.is_running() else ""
		closes = {"pid": _player.process_id(), "choice": KeptState.DROP if _player.promise() != "no" else ""}
	elif GameCloser.title != "":
		# See _close_game: then what is in front ends, whatever it is.
		about.closes = GameCloser.title
	elif _player.is_running() and (over == FrontGame.UNKNOWN or GameCloser.window == GameCloser.DESKTOP):
		# The emulated game is the only one Uchii can close now. It may not be the
		# one the player sees, so it is named, and its place is saved if that can be.
		about.closes = _player.game.plain_title()
		closes.pid = _player.process_id()
	GameCloser.closes = closes
	# This is a worker.
	_front_told.call_deferred(over)
	return {"steam": over != FrontGame.YES and other != null and other.store == "steam", "about": about}


## Which game is in front, while an emulated one runs. Steam can show the other
## one without a word to Uchii, and after a look at Uchii it was only a guess.
func _front_told(answer: int) -> void:
	if answer == FrontGame.UNKNOWN or not _player.is_running():
		return
	var is_rom := answer == FrontGame.YES
	if is_rom and _beside == null:
		_front.stop()
	elif not is_rom and not _front.is_asking() and state == PLAYING:
		_front.begin()
	if state == HOME and is_rom and not _player.is_ending() and _activity.away:
		# The other game has ended, and this one was behind it.
		_back_in_rom()
		_listen_in_game()
	if state != PLAYING or is_rom == _over_rom:
		return
	print("the emulated game is %s" % ("in front" if is_rom else "behind something else"))
	if is_rom:
		_count_play()
		_started = _player.game
	elif _beside:
		_started = _beside
	_over_rom = is_rom
	_went_back = true
	_played.start()
	_player.behind(not is_rom)
	_note_started()
	_listen_in_game()


func _back_in_rom() -> void:
	_started = _player.game
	_hand_over()
	_went_back = true


## The emulated game has ended. When another one is in front that one goes on.
func _rom_is_over() -> void:
	# Behind a window that is no game of ours there is nothing that goes on.
	var was_behind := state == PLAYING and not _over_rom and _started.store != "rom"
	if state == PLAYING and _over_rom and _beside and _activity.away:
		# It may be there again since the last look. If not, Uchii gets the focus.
		_started = _beside
		_over_rom = false
		_played.start()
		_listen_in_game()
		was_behind = true
	_front.stop()
	_beside = null
	if not was_behind and _started and _started.store == "rom" and state in [STARTING, PLAYING]:
		_go_home()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST: _leave()
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_pad.release()
			if _grid:
				_grid.cancel_press()
			if _banner:
				_banner.stop_video()
			_activity.away = true
			# While something is fetched for a game there is none to hand over to.
			if (state == STARTING and not _player.is_preparing()) or _is_late_start():
				_hand_over()
			elif state == HOME and _player.is_running() and not _player.is_ending():
				# A guess, until it is known.
				_back_in_rom()
				_front.begin()
			elif state == HOME:
				_start_watch.left()
			_listen_in_game()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_wake()
			_activity.away = false
			_pad.keys_only = false
			_listen_behind(false)
			_buttons.want("front")
			_front.stop()
			if state == PLAYING and _over_rom and _player.is_running() and _went_back:
				# It is long past its start, see below.
				_go_home()
			elif state == PLAYING and _over_rom and _player.is_running():
				# Emulators change windows while they start.
				get_tree().create_timer(1.5).timeout.connect(_back_to_front)
			elif state == PLAYING:
				print("back from the game")
				_note_epic_play()
				_go_home()
				rescan()
			else:
				_watch.came_back()
				if _banner and _layers.is_empty():
					_banner.linger()


## What Uchii hears of the controller while another window is in front.
func _listen_in_game() -> void:
	_pad.keys_only = state == PLAYING
	_buttons.hears = state == PLAYING and _has_state_buttons()
	_buttons.goes_with = Shortcuts.used(_player.keys) if _is_combo() else []
	_buttons.want(("combo" if _is_combo() else "game") if state == PLAYING else "away")
	var listens := state == PLAYING and (_is_combo() or _buttons.hears)
	_listen_behind(listens)
	OS.low_processor_usage_mode_sleep_usec = AWAY_COMBO if listens else AWAY


func _process(delta: float) -> void:
	_idle += delta
	if _idle > 3.0 and get_window().has_focus():
		OS.low_processor_usage_mode_sleep_usec = RESTING


func _wake() -> void:
	_idle = 0.0
	OS.low_processor_usage_mode_sleep_usec = BUSY


## Reads the library again on a worker, so the picture never stops.
func rescan() -> void:
	_roms.look()
	_romm.refresh()
	_look_in_stores()


## `quietly`: the page stays as it is when nothing is new.
func _look_in_stores(quietly := false) -> void:
	_looks.begin("stores")
	if _scanning:
		_scan_again = true
		return
	_scanning = true
	_scan_loudly = not quietly
	var covers := _use_covers()
	WorkerThreadPool.add_task(func() -> void:
		var t := Time.get_ticks_msec()
		var r := GameLibrary.scan(covers)
		print("%d games in %d ms, from %s" % [r.games.size(), Time.get_ticks_msec() - t, r.stores])
		_scanned.call_deferred(r))


func _scanned(r: Dictionary) -> void:
	_scanning = false
	_watch.stores_seen = r.seen
	var is_same: bool = r.mark == _store_mark and state != LOADING and not _scan_loudly
	_store_mark = r.mark
	if not is_same:
		_use_stores(r)
	_looks.done("stores", _store_games, not _scan_again)
	if _scan_again:
		_scan_again = false
		_look_in_stores()
	elif _grid:
		_note_new_games()


func _use_stores(r: Dictionary) -> void:
	_by_source = r.by_source
	# Before they are sorted by when they were played.
	_epic_plays.dress(GameLibrary.games_of(_by_source, "epic") + GameLibrary.games_of(_by_source, "xbox"))
	_screenshots = r.photos
	stores = r.stores
	var is_first := state == LOADING
	if is_first:
		state = HOME
	_use_sources()
	if is_first:
		_go_to_start()
		_refresh_settings()
	_retro.refresh()


## The games of the stores the player wants to see, and their pictures.
func _use_sources() -> void:
	_store_games = GameLibrary.shown(_by_source, [])
	_shown_games = GameLibrary.shown(_by_source, GameLibrary.hidden())
	_photos.use([] if GameLibrary.is_hidden("steam") else _screenshots, _shown_games)
	if _has_widget("photo") and _photos.now.is_empty():
		_photos.next()
	_use_library()
	_fill_store_art()
	if _use_covers():
		_cover_store_games()


func _hidden_keys() -> Array:
	var shown := {}
	for g in _shown_games:
		shown[g.key()] = true
	return _store_games.map(func(g: Game) -> String: return g.key()).filter(func(key: String) -> bool: return not shown.has(key))


func _fill_store_art() -> void:
	_download.fill(_shown_games)
	_xbox_art.fill(_shown_games)


func _cover_store_games() -> void:
	_sgdb.cover_all(_shown_games, func(g: Game) -> void:
		SteamGrid.dress(g, true)
		_art.forget(g)
		_grid.refresh(g))


## Every game there is, hidden or not: how long each was played has to be noted
## for all of them.
func _all_games() -> Array[Game]:
	return _store_games + _roms.roms


## Puts what was found on the home screen.
func _use_library() -> void:
	var was := _game.key() if _game else ""
	_log.note(_all_games(), int(Time.get_unix_time_from_system()), _utc_offset())
	_note_last_started(_all_games())
	games = GameLibrary.sorted(_shown_games + _roms.tiles())
	for g in games:
		if g.store == "rom":
			_covers.want(g)
	_game = games[0] if not games.is_empty() else null
	for g in games:
		if g.key() == was:
			_game = g
	_build()
	_note_new_games()


func _got_cover(g: Game) -> void:
	_art.forget(g)
	# After another look at the library these are other objects.
	var now := _find_game(g.key()) if g.store != "romm" else null
	if now and now != g:
		for part: String in ["cover", "square", "hero", "logo"]:
			if g.get(part) != "":
				now.set(part, g.get(part))
	if now and now in games:
		_grid.refresh(now)
	elif g in games:
		_grid.refresh(g)
	for l in _layers:
		if l is RomPage:
			l.refresh_game(g)
	_lists.refresh_game(g)


## The long lists of games, and what is done for many of them at once.
func _set_up_lists() -> void:
	add_child(_lists)
	_lists.open_layer = _open
	_lists.open_game = _open_game_menu.bind(false)
	_lists.show_hints = _show_focus
	_lists.store_games = func() -> Array[Game]: return _shown_games
	_lists.saves = _saves
	_lists.saves_menus = _saves_menus
	_lists.send_menus = _send_menus
	_saves_menus.open_list = _lists.open.bind("saves")
	_lists.set_up(_activity, _covers, _sgdb, _feed.batch, _open_menu_of, func() -> void: _drop(_layers[-1]), _open_accounts, _romm_menus.folder, _web)
	_lists.runs.dressed = _got_cover
	_lists.runs.changed.connect(_refresh_menu)
	_lists.retro.answered.connect(func(how: String) -> void: _feed.trouble.key("retro", how))


## The list of the server and the games here often change together: once is
## enough.
func _games_changed() -> void:
	if not _is_stale:
		_is_stale = true
		_roms_changed.call_deferred()


## ROMs are looked for apart from the stores: a slow card holds up nothing.
func _roms_changed() -> void:
	_is_stale = false
	if state == LOADING:
		return
	_use_library()
	for l in _layers:
		if l is RomPage:
			l.use_library()
	_refresh_menu()
	_show_focus()


## Steam writes down late when a game was played; Uchii knows at once.
func _note_last_started(all: Array[Game]) -> void:
	var s: Variant = Prefs.read("home/last_started")
	if s is Dictionary and s.get("key") is String and s.get("at") is int:
		for g in all:
			if g.key() == s.key:
				g.last_played = maxi(g.last_played, s.at)


## A new game gets the place after the last one and keeps it. Not before the
## first setup is over: a store that is turned off there would leave gaps. And the
## first ones only once all looks are through and on the screen, as what is not there after all
## would leave some too. If Uchii is closed before that, the next start does it.
func _note_new_games() -> void:
	if _places.is_empty() and (_is_looking() or _is_stale or not _romm.is_settled()):
		return
	if _setup.is_first or games.is_empty() or state == MOVING or _is_sorted() or not (_places.is_empty() or _places.has(_rows)):
		return
	if _places.is_empty():
		_places.keep(_rows, _grid.places_now())
	elif not _places.add_new(_rows, _grid.places_now()):
		return
	_save_places()


func _is_looking() -> bool:
	return state == LOADING or _scanning or _scan_again or _roms.is_looking()


func _save_places() -> void:
	Prefs.write("home/places", _places.write())


## Where the player begins: on Continue playing, else at the top left.
func _go_to_start() -> void:
	var s := _grid.spot()
	for n in _widgets.size():
		if _widgets[n].kind == "resume" and _grid.facts.last:
			s = _grid.layout.find(HomeLayout.WIDGET, n)
	if s and s.kind == HomeLayout.SLOT:
		s = _grid.layout.first_game()
	if s:
		_grid.focus(s.rect.position)
		_grid.rebuild()
		_follow_focus()
		_show_focus()


func _use_covers() -> bool:
	return Accounts.has("steamgriddb") and Prefs.read("art/covers")


func _has_widget(kind: String) -> bool:
	return _widgets.any(func(w: HomeWidget) -> bool: return w.kind == kind)


func _facts() -> WidgetFacts:
	var f := WidgetFacts.from(_shown_games + _roms.roms, _log, int(Time.get_unix_time_from_system()), _utc_offset())
	f.total_minutes = WidgetFacts.minutes_of(_all_games())
	f.photo = _photos.now
	f.retro = _retro.facts
	f.no_retro = Retro.missing()
	return f


func _facts_changed() -> void:
	if _grid:
		_grid.facts = _facts()
		_tick_status()
		_grid.rebuild()


# ---- the home screen


func _build() -> void:
	Themes.apply(_dark)
	_pointer.draw()
	RenderingServer.set_default_clear_color(Look.c.bg)
	var on: Variant = _grid.focus_key() if _grid else null
	var held: Variant = _grid.held if _grid else null
	var sort := _grid_sort()
	if _view:
		_view.queue_free()
	_view = Control.new()
	_view.set_anchors_preset(PRESET_FULL_RECT)
	_view.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_view)
	move_child(_view, 0)
	_banner = PocketBanner.new(_art)
	_banner.play.connect(_play)
	_banner.settled.connect(func(g: Game) -> void:
		if _can_show_trailer():
			_trailers.want(g))
	_view.add_child(_banner)
	_grid = PocketGrid.new(_art)
	_fill_grid(_grid)
	_grid.held = held
	_grid.sort_by = sort
	_grid.resting = _on_pill
	_grid.kept.connect(func() -> void:
		_choose_pill(false)
		if _can_hold("accept"):
			_on_hold("accept"))
	_grid.put_down.connect(func() -> void:
		if state == MOVING:
			_end_move(true))
	_grid.clip_contents = false
	_grid.moved.connect(_on_grid_moved)
	_grid.chosen.connect(func() -> void:
		_choose_pill(false)
		_accept())
	_view.add_child(_grid)
	_view.add_child(_footer())
	if games.is_empty():
		_banner.add_child(_note())
	_view.resized.connect(_place)
	_pill.recolour()
	_place()
	_grid.rebuild()
	_grid.focus(on)
	_grid.rebuild()
	if _game_here():
		_game = _game_here()
	_banner.show_game(_game)
	_tick_status()
	for l in _layers:
		l.refresh()
	_layers_changed()


## What shows on the home screen, for the real one and the small one in the
## setup.
func _fill_grid(grid: PocketGrid) -> void:
	grid.rows = _rows
	grid.hidden_keys = _hidden_keys()
	grid.places = _places
	grid.sort_by = _grid_sort()
	grid.sort_flipped = Prefs.read("home/sort_flipped")
	grid.games = games
	grid.widgets = _widgets
	grid.facts = _facts()


func _place() -> void:
	var s := _view.size
	if s.x <= 0:
		return
	var banner := clampf(s.y * 0.465, 260, 420)
	_banner.position = Vector2(24, 24)
	_banner.size = Vector2(s.x - 48, banner)
	_grid.position = Vector2(0, banner + 24 + 20)
	_grid.size = Vector2(s.x, s.y - _grid.position.y - 82)
	_place_pill()


func _footer() -> Control:
	var f := Control.new()
	f.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	f.offset_top = -72
	f.offset_left = 36
	f.offset_right = -36
	f.offset_bottom = -12
	f.mouse_filter = MOUSE_FILTER_IGNORE
	var left := _hints([["bigger", "Bigger"], ["smaller", "Smaller"], ["search", "Search"]])
	left.set_anchors_preset(PRESET_FULL_RECT)
	f.add_child(left)
	_hints_left = left
	_hints_page = null
	_hints_right = HBoxContainer.new()
	_hints_right.add_theme_constant_override("separation", 20)
	_hints_right.mouse_filter = MOUSE_FILTER_IGNORE
	_hints_right.alignment = BoxContainer.ALIGNMENT_END
	_hints_right.set_anchors_preset(PRESET_FULL_RECT)
	f.add_child(_hints_right)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	_count = Look.label("", 17)
	middle.add_child(Look.pill([_count], 44, Look.c.panel, 22, 22))
	f.add_child(middle)
	return f


func _hints(list: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	var pair: HBoxContainer
	for h: Array in list:
		var one := HBoxContainer.new()
		one.add_theme_constant_override("separation", 8)
		one.add_child(HintButton.new(h[0]))
		if h[1] != "":
			one.add_child(Look.label(h[1], 17, 800, Look.c.muted))
		one.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
				_on_press(h[0]))
		# One without words shares those of the next, so it stands close to it.
		if pair == null:
			pair = HBoxContainer.new()
			pair.add_theme_constant_override("separation", 6)
			pair.mouse_filter = MOUSE_FILTER_IGNORE
			row.add_child(pair)
		pair.add_child(one)
		if h[1] != "":
			pair = null
	return row


func _note() -> Control:
	var lines := ["Looking for your games", ""]
	var third := "Xbox" if OS.get_name() == "Windows" else "Heroic"
	# The stores are read long before a slow card with ROMs is.
	if state != LOADING and _roms.ready_once:
		lines = ["No games installed yet", "Install one in Steam, Epic Games or %s, or add a folder with ROMs in Settings, under Emulated games." % third]
		if stores.is_empty():
			lines = ["No Steam, Epic Games or %s here yet" % third, "Open one of them once and sign in, or add a folder with ROMs in Settings, under Emulated games."]
		elif not _store_games.is_empty():
			lines = ["Your games are hidden", "Show them again in Settings, under Games and accounts."]
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_child(Look.label(lines[0], 34, 900))
	column.add_child(Look.label(lines[1], 20, 700, Look.c.muted))
	for l: Label in column.get_children():
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(column)
	return middle


## The footer and the Play button, for what the player is on.
func _show_focus() -> void:
	var s := _grid.spot()
	var kind := s.kind if s else HomeLayout.SLOT
	var here := _game_here()
	var does := "Open" if here and here.is_system() else "Play"
	if games.is_empty():
		_count.text = "Uchii"
	else:
		_count.text = "%d of %d" % [_grid.layout.rank(games.find(_game)) + 1, games.size()]
	var more := "More"
	if kind == HomeLayout.WIDGET:
		_count.text = _widgets[s.n].title()
		more = "Change" if _widgets[s.n].kind == "surprise" else ""
		does = "Pick a game" if more != "" else "Change"
		if here:
			more = "Change"
			does = "Continue"
	elif kind == HomeLayout.SLOT:
		_count.text = "Empty slot"
		does = "Add a widget"
		more = ""
	_banner.offer_play(here != null and not _on_pill)
	var hints := [["menu", "Menu"], ["accept", does]]
	if more != "" and not games.is_empty():
		hints.insert(1, ["options", more])
	if state == MOVING:
		_count.text = "Moving"
		hints = [["back", "Put back"], ["accept", "Place here"]]
	elif not _layers.is_empty():
		# A panel at the side has them at its own foot.
		hints = [] if _layers[-1] is SidePanel else _layers[-1].hints()
	if _is_pill_next():
		_count.text = "Activity"
		hints = [["back", "Back"], ["accept", "Open"]]
	_count.get_parent().get_parent().visible = _layers.is_empty()
	_show_left_hints()
	for h in _hints_right.get_children():
		h.queue_free()
	var row := _hints(hints)
	_hints_right.add_child(row)


## Those of the home screen, or of the setup.
func _show_left_hints() -> void:
	var page := _layers[-1] as SetupWalk if not _layers.is_empty() else null
	_hints_left.visible = _layers.is_empty() and state != MOVING
	if _hints_page:
		_hints_page.queue_free()
		_hints_page = null
	if page:
		_hints_page = _hints(page.left_hints())
		_hints_page.set_anchors_preset(PRESET_FULL_RECT)
		_hints_left.get_parent().add_child(_hints_page)


## Another controller, or the keyboard: only what names a button changes. The
## page, the banner with its trailer and what is held stay.
func _show_buttons() -> void:
	get_tree().call_group(HintButton.GROUP, "show_button")
	_show_focus()


## The game that A starts here, or the system it opens, or null.
func _game_here() -> Game:
	var s := _grid.spot()
	if s and s.kind == HomeLayout.GAME:
		return games[s.n]
	if s and s.kind == HomeLayout.WIDGET and _widgets[s.n].kind == "resume":
		return _grid.facts.last
	return null


func _follow_focus() -> void:
	var here := _game_here()
	if here and here != _game:
		_game = here
		_banner.show_game(_game)


func _on_grid_moved() -> void:
	_choose_pill(false)
	if Mouse.hovering:
		_calm.start()
		return
	_follow_focus()
	_show_focus()
	_sound("move")


func _accept() -> void:
	var s := _grid.spot()
	if state != HOME or not _layers.is_empty() or s == null:
		return
	if _game_here():
		_follow_focus()
		_play()
		return
	match s.kind:
		HomeLayout.WIDGET:
			if _widgets[s.n].kind == "surprise" and not games.is_empty():
				_surprise()
			else:
				_open_widget_menu(_widgets[s.n])
		HomeLayout.SLOT: _open_add_menu()


func _surprise() -> void:
	var from := games.filter(func(g: Game) -> bool: return not g.is_system() and g != _game)
	if from.is_empty():
		return
	_grid.go(_grid.layout.find(HomeLayout.GAME, games.find(from.pick_random())).rect.position)
	_sound("pick")


func _can_show_trailer() -> bool:
	return state == HOME and _layers.is_empty() and not games.is_empty() and get_window().has_focus() and Prefs.read("art/trailers") and Trailers.can_play()


func _tick() -> void:
	if state == PLAYING:
		_buttons.check()
		return
	_tick_status()
	# Midnight, or the clock was set.
	if _grid.facts.today != PlayLog.day_number(int(Time.get_unix_time_from_system()), _utc_offset()):
		_facts_changed()
	if get_window().has_focus():
		_buttons.check()
		_ticks += 1
		if _ticks % 30 == 0:
			_retro.refresh()
			if _has_widget("photo"):
				_photos.next()
		if state == HOME and _idle > QUIET and Time.get_ticks_msec() > SETTLED * 1000 and not _player.is_running():
			_news.rest()
	if state == HOME and Themes.wants_dark() != _dark:
		_dark = not _dark
		_build()


func _tick_status() -> void:
	var b := _power.now
	var now := Time.get_datetime_dict_from_system()
	_pill.show_status(SystemStatus.clock(now), b[0], b[1], b[2])
	# The use of the moment jumps about, so only a part of each step counts.
	var left: int = b[3]
	_minutes_left = float(left) if left < 0 or _minutes_left < 0 else lerpf(_minutes_left, left, 0.1)
	_grid.facts.battery = b.slice(0, 3)
	_grid.facts.minutes_left = roundi(_minutes_left)
	_grid.tick(now)


# ---- the controller


func _on_move(way: Vector2i) -> void:
	if _is_pill_next():
		if way == Vector2i.DOWN:
			_choose_pill(false)
			_sound("move")
	elif _has_page():
		if way == Vector2i.UP and _layers[-1].has_pill and _layers[-1].is_at_top():
			_choose_pill(true)
			_sound("move")
		else:
			_layers[-1].move(way)
	elif state == HOME:
		if not _grid.move(way) and way == Vector2i.UP:
			_choose_pill(true)
			_sound("move")
	elif state == MOVING and _grid.shift(way):
		_show_focus()
		_sound("move")


## Something is open that the controller is for. The setup is there before the
## first look at the stores is over.
func _has_page() -> bool:
	return not _layers.is_empty() and state in [HOME, LOADING]


func _on_press(action: String) -> void:
	if _layers.any(func(l: Layer) -> bool: return l.keeps(action)):
		return
	match HOME if _has_page() else state:
		HOME:
			if action == "quick" and not (not _layers.is_empty() and _layers[-1] is QuickPanel):
				_open_quick()
			elif action == "menu" and not _layers.is_empty() and _layers[-1] is QuickPanel:
				_drop_all()
				_open_menu()
			elif _is_pill_next() and _on_pill_press(action):
				pass
			elif action == "menu" and not _layers.is_empty() and _layers[-1] is RomPage:
				_choose_pill(false)
				_open_menu()
			elif not _layers.is_empty():
				_layers[-1].press(action)
			else:
				_on_home(action)
		MOVING:
			match action:
				"accept": _end_move(true)
				"back": _end_move(false)
		STARTING:
			if action == "back":
				_leave_start()


## Whether the controller is for the status pill now: nothing is open over it.
func _is_pill_next() -> bool:
	return _on_pill and state == HOME and (_layers.is_empty() or _layers[-1].has_pill)


func _choose_pill(on: bool) -> void:
	if on == _on_pill:
		return
	_on_pill = on
	_pill.chosen = on
	_grid.resting = on
	for l in _layers:
		l.rest(on)
	_show_focus()


## True when that was all. Other buttons do what they do from the tiles.
func _on_pill_press(action: String) -> bool:
	match action:
		"accept":
			_sound("pick")
			_open_activity()
			return true
		"back":
			_choose_pill(false)
			_sound("back")
			return true
		# There is nothing more to a pill.
		"options": return true
		"page_left", "page_right", "bigger", "smaller": _choose_pill(false)
	return false


func _on_home(action: String) -> void:
	match action:
		"accept": _accept()
		"menu": _open_menu()
		"options": _open_more()
		"search": _open_search()
		"bigger": _zoom(-1)
		"smaller": _zoom(1)
		"page_left": _grid.page(-1)
		"page_right": _grid.page(1)


func _on_text(text: String) -> void:
	if state != HOME:
		return
	if _layers.is_empty():
		_open_search(text)
	else:
		_layers[-1].typed(text)


func _zoom(by: int) -> void:
	var to := clampi(_rows + by, 1, 3)
	if to == _rows:
		return
	_rows = to
	_grid.rows = to
	_grid.rebuild()
	_note_new_games()
	Prefs.write("home/rows", to)
	_sound("move")


# ---- games


func _play() -> void:
	if state != HOME or _game == null:
		return
	if _game.is_system():
		_sound("pick")
		_open_system(_game.id)
	else:
		_start(_game)


func _start(g: Game) -> void:
	if g is RommGame:
		# There is nothing here to start.
		_sound("pick")
		_romm_menus.game(g)
		return
	_choose_pill(false)
	_started = g
	_may_follow = false
	_sound("pick")
	if g.store == "rom":
		_start_rom(g)
		return
	print("starting %s" % g.key())
	_process_id = Launcher.launch(g)
	_started_at = Time.get_ticks_msec()
	_activity.forget("start/" + g.key())
	if _process_id == 0:
		_did_not_start(g, "failed")
		return
	state = STARTING
	_banner.stop_video()
	_starting = Starting.new(g, _art)
	_starting.cancelled.connect(_go_home)
	add_child(_starting)
	_place_pill()
	_start_watch.begin(g, _process_id)


## The game is in front now.
func _hand_over() -> void:
	state = PLAYING
	_start_watch.stop()
	_activity.forget("start/" + _started.key())
	_played.start()
	_went_back = false
	_over_rom = _started.store == "rom"
	_player.behind(not _over_rom)
	if _player.is_running() and not _over_rom:
		_beside = _started
		_front.begin()
	_play_quietly(true)
	print("handed over to the game")
	_note_started()


func _note_started() -> void:
	Prefs.write("home/last_started", {"key": _started.key(), "at": int(Time.get_unix_time_from_system())})


## No game came, see StartCheck. The player is told, and can try again.
func _did_not_start(g: Game, how: String) -> void:
	print("no game came: %s" % how)
	_may_follow = g.is_counted()
	if state == STARTING:
		_go_home()
	var p := StartCheck.words(g, how)
	p.again = func() -> void:
		var now := _find_game(g.key())
		_drop_all()
		_start(now)
	p.can = func() -> bool: return state == HOME and _find_game(g.key()) != null
	_activity.add("start/" + g.key(), p)


func _find_game(key: String) -> Game:
	return _find_in(_all_games(), key)


## The same without the games of a store that is hidden.
func _find_shown(key: String) -> Game:
	return _find_in(_shown_games + _roms.roms, key)


static func _find_in(all: Array[Game], key: String) -> Game:
	for g in all:
		if g.key() == key:
			return g
	return null


## `anyway`: also without the BIOS file it needs.
func _start_rom(g: Game, anyway := false) -> void:
	if _player.is_running():
		_ask_to_quit(g)
		return
	print("starting %s" % g.key())
	if RomPlayer.choice_for(g, _roms) == "":
		_rom_menus.fix(g.system)
		return
	if _roms.state_of(g.system)[0] == "bios" and not anyway:
		_rom_menus.warn_bios(g, _start_rom.bind(g, true))
		return
	_process_id = 0
	_started = g
	_beside = null
	state = STARTING
	_banner.stop_video()
	_starting = Starting.new(g, _art)
	_starting.cancelled.connect(_leave_start)
	add_child(_starting)
	_place_pill()
	_player.start(g)


## Another game still runs, and what was not saved in it would be lost.
func _ask_to_quit(next: Game) -> void:
	var then := "start again" if next.key() == _player.game.key() else "start " + next.plain_title()
	var closing := ClosingRows.new(_player)
	_open_menu_of(_player.game.plain_title() + " is still running", func() -> Array:
		var two := closing.rows("Then " + then)
		return [["keep", "check-circle", "Keep it running", ""]] + (two if not two.is_empty() else [["quit", "x", "Quit it and " + then, ""]])
	, func(id: String) -> void:
		if not closing.pick(id) and id in [ClosingRows.SAVE, ClosingRows.DROP]:
			return
		_drop(_layers[-1])
		if id == "keep":
			return
		if _player.is_running():
			_player.ended.connect(_start_rom.bind(next), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
			_player.quit_game()
		else:
			_start_rom(next)
	, false, "Save in the game first if you want to go on from there." if _player.promise() == "no" else "")
	_ask_again_after_moving(closing)


## Going to another row takes the question back.
func _ask_again_after_moving(closing: ClosingRows) -> void:
	var m := _layers[-1] as UchiiMenu
	m.ticked.connect(func() -> void:
		if closing.leave():
			m.refresh.call_deferred())


## PCSX2 writes on a memory card for longer than anyone waits, and goes on. So
## what was to come after its end does not come either.
func _still_saves() -> void:
	_is_leaving = false
	for c: Dictionary in _player.ended.get_connections() + _player.failed.get_connections():
		if c.flags & CONNECT_ONE_SHOT:
			c.signal.disconnect(c.callable)
	_closing_news.still_saves(_player.game)


## Back to Uchii before the game showed: it ends too.
func _leave_start() -> void:
	if _saves.skip():
		return
	if _started.store == "rom":
		_player.quit_game()
	_go_home()


## The player went back to Uchii while the game still runs.
func _back_to_front() -> void:
	if state == PLAYING and _over_rom and get_window().has_focus() and _player.is_running():
		print("Uchii is in front, the game still runs")
		_go_home()


func _rom_failed(text: String) -> void:
	_saves.did_not_start(_player.game)
	_rom_is_over()
	_open_menu_of(_player.game.plain_title() + " did not start", func() -> Array: return [
		["close", "check-circle", "All right", ""],
		["system", "wrench", "Emulator for %s" % RomSystems.name_of(_player.game.system), ""],
	], func(id: String) -> void:
		_drop(_layers[-1])
		if id == "system":
			_rom_menus.system(_player.game.system)
	, false, text)


## Heroic ends with its game, so its end means the game is over, even if the
## focus never came back. One that ends at once has only passed the request on to
## a Heroic that was open already, and says nothing. Steam and Epic's launcher
## stay open or pass it on, so their end never says anything.
func _watch_game() -> void:
	_played.look()
	if state != PLAYING or _process_id <= 0 or not _started.by_heroic():
		return
	if OS.is_process_running(_process_id):
		return
	_process_id = 0
	if Time.get_ticks_msec() - _started_at > 15000:
		print("Heroic has ended")
		_beside = null
		_go_home()
		rescan()
		if _player.is_running() and _activity.away:
			# The emulated game behind it can be in front now.
			_front.begin()


## Epic's launcher can show itself first, to sign in or update, and be gone
## again before the game is there. What comes after that by itself is the game.
func _is_late_start() -> bool:
	return state == HOME and _may_follow and Time.get_ticks_msec() - _started_at < 180000


func _note_epic_play() -> void:
	_count_play()
	_may_follow = _started.is_counted()


func _count_play() -> void:
	if _started.is_counted():
		@warning_ignore("integer_division")
		_epic_plays.add(_started, _played.look() / 1000, int(Time.get_unix_time_from_system()))


func _close_game() -> void:
	var its: Dictionary = GameCloser._ends.get("emulator", {"pid": 0})
	if its.pid > 0:
		# It knows its emulator, and how to end it so that saves are written.
		# The other row, which saves the place too, comes through RomPlayer.do.
		# When it has ended meanwhile, nothing else ends in its place.
		if _player.process_id() == its.pid:
			_player.quit_game(its.choice)
		return
	if _closer >= 0 and not WorkerThreadPool.is_task_completed(_closer):
		return
	_closer = WorkerThreadPool.add_task(GameCloser.close)


## Closes Uchii. A game that would be saved is closed first. Any other goes on
## without Uchii, as ending it would cost the player something.
func _leave() -> void:
	if _is_leaving or not _player.is_running() or _player.promise() == "no":
		get_tree().quit()
		return
	_is_leaving = true
	_player.ended.connect(get_tree().quit, CONNECT_ONE_SHOT)
	_player.failed.connect(get_tree().quit.unbind(1), CONNECT_ONE_SHOT)
	_player.quit_game()


func _go_home() -> void:
	_start_watch.stop()
	_front.stop()
	_player.behind(false)
	if _starting:
		_starting.queue_free()
		_starting = null
	state = HOME
	# Coming back can happen while the window is busy, and then nothing may move.
	_place_pill.call_deferred()
	_listen_behind(false)
	_play_quietly(false)
	_tick()
	_banner.linger()


# ---- layers


func _open(l: Layer) -> void:
	if l.covers:
		_choose_pill(false)
	_layers.append(l)
	l.closed.connect(func() -> void:
		_sound("back")
		_drop(l)
		# What was changed there may be a value in the menu below.
		_refresh_menu())
	l.ticked.connect(func() -> void:
		if l.has_pill:
			_choose_pill(false)
		if Mouse.hovering:
			_calm.start()
			return
		_sound("move")
		_show_focus())
	if l is SetupLayer:
		l.picked.connect(func() -> void:
			_sound("pick")
			_show_focus())
	add_child(l)
	if l is SidePanel:
		l.slide_in()
	_layers_changed()


func _drop(l: Layer) -> void:
	if l.covers:
		_choose_pill(false)
	_layers.erase(l)
	l.queue_free()
	_layers_changed()


func _drop_all() -> void:
	_choose_pill(false)
	for l in _layers:
		l.queue_free()
	_layers.clear()
	_forget_try()
	_layers_changed()


## Left without keeping the colour that was tried.
func _forget_try() -> void:
	if Themes.trying != null:
		Themes.trying = null
		_build()


func _layers_changed() -> void:
	Mouse.page_changed()
	# A menu leaves the page it was opened from in sight.
	var covered := false
	for i in range(_layers.size() - 1, -1, -1):
		var top := i == _layers.size() - 1
		_layers[i].visible = top or (_layers[i].covers and not covered)
		if _is_home_shown():
			_layers[i].visible = top
			continue
		covered = covered or _layers[i].covers
	_banner.visible = not covered
	if _layers.is_empty():
		_banner.linger()
	else:
		_banner.stop_video()
	_grid.visible = not covered
	_place_pill()
	_pad.writing = not _layers.is_empty() and (_layers[-1] is SearchLayer or _layers[-1] is ArtSearch or _layers[-1] is ListSearch)
	_show_focus()


## What is open shows its work on the home screen, whatever it was opened from.
func _is_home_shown() -> bool:
	return not _layers.is_empty() and _layers[-1].shows_home


## `on_pick` gets the id of the row chosen; then the menu shows its rows again.
func _open_menu_of(title: String, fill: Callable, on_pick: Callable, show_tiles := false, note: Variant = "") -> void:
	var m := UchiiMenu.new(title, fill, show_tiles, note)
	m.picked.connect(func(id: String) -> void:
		on_pick.call(id)
		# After it, so that turning sounds on is heard and turning them off is not.
		_sound("pick")
		if m in _layers:
			m.refresh()
			_show_focus())
	_open(m)


## What an open menu shows has changed by itself.
func _refresh_menu() -> void:
	if not _layers.is_empty() and _layers[-1] is UchiiMenu:
		_layers[-1].refresh()
	_refresh_settings()


func _refresh_settings() -> void:
	var page := _settings_page()
	for l in _layers:
		if l is SetupLayer:
			l.update()
	if page:
		page.update()
		_show_focus()


func _open_menu() -> void:
	var closing := ClosingRows.new(_player)
	_open_menu_of("Uchii", func() -> Array: return (closing.rows(_player.game.plain_title()) if _player.promise() != "no" else [["quit_game", "x", "Quit " + _player.game.plain_title(), "Still running"]] if _player.is_running() else []) + [
		["search", "magnifying-glass", "Search", ""],
		["add", "squares-four", "Add a widget", ""],
		["arrange", "sort-ascending", "Sort games", ""],
		["quick", "sliders-horizontal", "Quick settings", ""],
		["settings", "gear-six", "Settings", ""],
		["quit", "sign-out", "Close Uchii", {"yes": "Saves your game first", "maybe": "Closes your game too"}.get(_player.promise(), "")],
	], func(id: String) -> void:
		if closing.pick(id):
			_drop_all()
		else:
			_menu_picked(id))
	_ask_again_after_moving(closing)


func _menu_picked(id: String) -> void:
	match id:
		"quit_game":
			_drop_all()
			_player.quit_game()
		"search":
			_drop_all()
			_open_search()
		"add":
			_drop_all()
			_open_add_menu()
		"arrange":
			_drop_all()
			_open_menu_of("Sort games", _sort_rows, _sort, true)
		"quick":
			_drop_all()
			_open_quick()
		"settings": _open_settings()
		"quit":
			_drop_all()
			_leave()


# ---- settings


## What they need from here.
func _settings_tools() -> SettingsTools:
	var t := SettingsTools.new()
	t.menu = _open_menu_of
	t.open = _open
	t.close = func() -> void: _drop(_layers[-1])
	t.sound = _sound
	t.redraw = _redraw
	t.try_accent = func() -> void:
		Themes.apply(_dark)
		_pointer.draw()
		_grid.recolour()
		_banner.recolour()
		_pill.recolour()
	t.use_covers = _change_covers
	t.look_for_games = func() -> void:
		_looks.ask(["stores", "roms"])
		rescan()
	t.is_looking = func() -> bool: return _activity.find(GameLooks.ID) != null
	t.sources = func() -> Dictionary:
		var out := {}
		for source: String in _by_source:
			out[source] = _by_source[source].size()
		return out
	t.sources_changed = func() -> void:
		# It may be of a game that is hidden now.
		_photos.now = {}
		_use_sources()
	t.accounts = _open_accounts
	t.lists = _lists.open
	t.store_games = func() -> int: return _shown_games.size()
	t.activity = _open_activity
	t.activity_words = _activity.summary
	t.refresh = _refresh_settings
	return t


## `group` and `row`: where to begin. `then` opens the page behind that row at
## once, so that what the player came for is there, and going back ends at its
## row.
func _open_settings(group := "", row := "", then := Callable()) -> void:
	var page := _settings_page()
	if page:
		while _layers[-1] != page:
			_layers.pop_back().queue_free()
		_forget_try()
		_layers_changed()
	else:
		# What the system can do may have changed since the last time.
		_buttons.look()
		page = SettingsPage.new(_settings.groups)
		page.picked.connect(func() -> void:
			_sound("pick")
			_show_focus())
		_open(page)
	if group != "":
		page.go_to(group, row)
		_show_focus()
	if then.is_valid():
		then.call()


func _settings_page() -> SettingsPage:
	for l in _layers:
		if l is SettingsPage:
			return l
	return null


## Colours, names of buttons or the clock are other ones now.
func _redraw() -> void:
	_dark = Themes.wants_dark()
	_build()


func _change_covers() -> void:
	for g in games:
		_art.forget(g)
	rescan()


## All settings are as they were at first. This puts them to use.
func _all_reset() -> void:
	if GameModeStart.is_on():
		GameModeStart.set_on(false)
	_buttons.apply()
	_change_covers()
	_use_sources()
	_roms.changed.emit()
	_redraw()


## The extra buttons were found, or InputPlumber did or did not do what it was
## asked. The hints name the buttons that really work.
func _buttons_changed() -> void:
	var was := ExtraButtons.choice()
	ExtraButtons.device = _buttons.device()
	ExtraButtons.looks_like = _buttons.looks_like
	ExtraButtons.failed = _buttons.how == "failed"
	ExtraButtons.sits = _buttons.sits
	if ExtraButtons.choice() != was:
		_build()
	else:
		_refresh_menu()


## `on`: the service to begin at.
func _open_accounts(on := "") -> void:
	var a := AccountsLayer.new(_key_checks(), _romm, on)
	a.checked.connect(_key_checked)
	a.account_changed.connect(_account_changed)
	_open(a)


func _key_checks() -> Dictionary:
	return {"steamgriddb": _sgdb.check, "retro": _retro.check, "romm": _romm.check}


## How a service took a key that was there. What goes on with it is left alone,
## and only what stood still for it begins again.
func _key_checked(service: String, how: String) -> void:
	var was_refused := Accounts.is_refused(service)
	_feed.trouble.key(service, how, true)
	if how != "ok":
		return
	if was_refused:
		_account_changed(service)
	elif service == "romm":
		_saves.key_is_good()
		if _send.is_stuck():
			_send.resume()


## A key was accepted or removed.
func _account_changed(service: String) -> void:
	_check_needs()
	if service == "steamgriddb":
		_change_covers()
	elif service == "romm":
		_saves.server_changed()
		_send.server_changed()
		if Accounts.has("romm"):
			_romm.start_over()
		else:
			_romm_download.clear()
			_romm.forget()
	else:
		_lists.retro.forget()
		if not Accounts.has("retro"):
			_retro.forget()
			RetroSession.forget()


## The same from elsewhere: going back ends at its row in the settings.
func _open_account(service: String) -> void:
	_open_settings("games", service, _open_accounts.bind(service))


## Holding confirm opens the menu of what the player is on, and holding the
## button for that menu moves it.
func _can_hold(action: String) -> bool:
	if state != HOME or _on_pill:
		return false
	if not _layers.is_empty():
		return action == "accept" and _layers[-1] is RomPage and _layers[-1].current() != null
	var s := _grid.spot() if _grid else null
	return s != null and s.kind != HomeLayout.SLOT


func _on_hold(action: String) -> void:
	_sound("pick")
	if action == "options":
		_start_move(_grid.focus_key())
	elif _layers.is_empty():
		_open_more()
	else:
		_layers[-1].press("options")


## What else there is for the thing the player is on.
func _open_more() -> void:
	var s := _grid.spot()
	if s and s.kind == HomeLayout.WIDGET:
		_open_widget_menu(_widgets[s.n])
	elif s and s.kind == HomeLayout.GAME:
		_open_game_menu(games[s.n], true)


## `at_home`: from its tile on the home screen, not from a system's page.
func _open_game_menu(g: Game, at_home: bool) -> void:
	if g is RommGame:
		_romm_menus.game(g)
		return
	var artwork := ["artwork", "image", "Change artwork", "" if Accounts.has("steamgriddb") or _has_borders(g) else "Needs a key"]
	_open_menu_of(g.plain_title(), func() -> Array:
		if g.is_system():
			return [["play", "game-controller", "Open", g.count_text()], ["move", "arrows-out-cardinal", "Move", "Or hold " + Pad.word("options")], artwork]
		var rows := [["play", "game-controller", "Play", ""]]
		if g.achievements > 0:
			rows.append(["achievements", "medal", "Achievements", "%d of %d" % [g.unlocked, g.achievements]])
		if at_home:
			rows.append(["move", "arrows-out-cardinal", "Move", "Or hold " + Pad.word("options")])
		if g.store == "rom":
			rows.append(["pin", "push-pin-slash", "Take off the home screen", ""] if _roms.is_pinned(g) else ["pin", "push-pin", "Put on the home screen", ""])
		if g.store == "rom":
			rows.append(["emulator", "stack", "Start with", Emulators.name_of(RomPlayer.choice_for(g, _roms))])
			if g.system == "wii" and RomPlayer.choice_for(g, _roms) == "dolphin":
				rows.append(["wii", "sliders-horizontal", "Wii controller", WiiPage.value(g.key())])
		rows.append(artwork)
		var saves := _saves_menus.row(g)
		if not saves.is_empty():
			rows.append(saves)
		var send := _send_menus.row(g)
		if not send.is_empty():
			rows.append(send)
		if not RommRecord.of(g).is_empty() and not _player.is_running():
			rows.append(["remove_download", "trash", "Remove download", ""])
		return rows
	, _game_picked.bind(g))


func _game_picked(id: String, g: Game) -> void:
	match id:
		"play":
			_drop(_layers[-1])
			if g.is_system():
				_open_system(g.id)
			else:
				_start(g)
		"move": _start_move(g.key())
		"emulator": _rom_menus.emulators.choose(g.system, g)
		"wii": ControlSettings.open_wii(_open, _buttons, _sound, g.key(), g.plain_title())
		"pin": _roms.pin(g, not _roms.is_pinned(g))
		"remove_download": _romm_menus.remove(g)
		"saves": _saves_menus.of(g)
		"send": _send_menus.of(g)
		"achievements": _open(AchievementsLayer.new(g, SteamAchievements.of(g.steam_user, g.id), _art))
		"artwork":
			if not Accounts.has("steamgriddb") and not _has_borders(g):
				_open_account("steamgriddb")
				return
			var l := ArtworkLayer.new(g, _sgdb, _art, _has_borders(g))
			l.key_wanted.connect(func() -> void:
				_drop(l)
				_open_account("steamgriddb"))
			l.search_wanted.connect(func() -> void:
				var was := SteamGrid.match_of(g)
				var s := ArtSearch.new(_sgdb, g.plain_title() if was.is_empty() else was[1], not was.is_empty())
				s.chosen.connect(func(id: int, name_: String) -> void:
					_sound("pick")
					l.use_match(id, name_)
					_drop(s))
				_open(s))
			l.dressed.connect(func(changed: Game) -> void:
				_art.forget(changed)
				rescan())
			_open(l)


## Whether a border can go around it: it starts in RetroArch.
func _has_borders(g: Game) -> bool:
	var one := g
	if g.is_system():
		one = Game.new()
		one.store = "rom"
		one.system = g.id
	return one.store == "rom" and Borders.takes(one.system) and Borders.is_for(RomPlayer.choice_for(one, _roms))


## The page with the games of one system. `on`: the game to begin at.
func _open_system(id: String, on := "") -> void:
	var p := RomPage.new(id, _roms, _art, on)
	p.chosen.connect(_start)
	p.more.connect(_open_game_menu.bind(false))
	p.fix.connect(_rom_menus.fix)
	p.shown.connect(_covers.want)
	p.shown.connect(_romm_covers.want)
	p.progress_of = _romm_download.progress_of
	p.show_progress()
	_open(p)
	_covers.want_all(id, _roms.of(id))


func _open_quick() -> void:
	var q := QuickPanel.new(_system, _power.now, _buttons.is_here(), false, _activity)
	q.picked.connect(func(id: String) -> void:
		_sound("pick")
		_drop(q)
		_quick_picked(id))
	_open(q)


func _quick_picked(id: String) -> void:
	match id:
		"activity": _open_activity()
		"settings": _open_settings()
		"steam": _buttons.steam_menu(false)
		"steam_quick": _buttons.steam_menu(true)
		"sleep": _system.sleep()


# ---- the setup


## What its pages need from here.
func _set_up_setup() -> void:
	var d := SetupDesk.new()
	d.tools = _settings.tools
	d.buttons = _buttons
	d.roms = _roms
	d.menus = _rom_menus
	d.romm = _romm
	d.installer = _installer
	d.queue = _queue
	d.art = _art
	d.store_games = func() -> Array[Game]: return _shown_games
	d.tiles = func() -> Array[Game]: return games
	d.is_looking = func() -> bool: return state == LOADING or _scanning or not _roms.ready_once or _settings.tools.is_looking.call()
	d.accounts = func() -> AccountsDesk:
		var a := AccountsDesk.new(_key_checks(), _romm)
		a.checked.connect(_key_checked)
		a.account_changed.connect(_account_changed)
		return a
	d.use_rows = func(to: int) -> void:
		_rows = to
		Prefs.write("home/rows", to)
		_build()
		_note_new_games()
	d.home = _small_home
	d.use_controls = func() -> void:
		_buttons.apply()
		_buttons_changed()
	_setup.desk = d
	_setup.over.connect(_after_setup)
	_setup.reset.connect(_start_fresh)


## The home screen as it is now, to look at.
func _small_home() -> Array:
	if games.is_empty():
		return []
	var banner := PocketBanner.new(_art)
	var grid := PocketGrid.new(_art)
	_fill_grid(grid)
	var status := StatusPill.new()
	status.show_status(SystemStatus.clock(Time.get_datetime_dict_from_system()), _power.now[0], _power.now[1], _power.now[2])
	banner.ready.connect(func() -> void: banner.show_game(games[0]))
	return [banner, grid, status, _hints([["menu", "Menu"], ["options", "More"], ["accept", "Open" if games[0].is_system() else "Play"]])]


## Now the home screen is laid out, once, and what waited may open.
func _after_setup() -> void:
	if state != LOADING:
		_use_library()
		_go_to_start()
	_settings.help.ask_back()


## SetupReset has changed what is kept. This is what was read from it before.
## First the home screen, before anything saves the old one again.
func _start_fresh(parts: Array) -> void:
	_rows = clampi(Prefs.read("home/rows"), 1, 3)
	_widgets.clear()
	_read_widgets()
	_places = HomePlaces.read(Prefs.read("home/places"))
	if "accounts" in parts:
		for service: String in Accounts.SERVICES:
			_account_changed(service)
	_all_reset()
	_check_needs()


# ---- what goes on


func _open_activity() -> void:
	_check_needs()
	var p := ActivityPanel.new(_activity)
	p.rebuilt.connect(_show_focus)
	_open(p)


func _connect_activity() -> void:
	add_child(_activity)
	add_child(_pill)
	_activity.shows.connect(_pill.show_news)
	_pill.moving.connect(_wake)
	_pill.resized.connect(_leave_room)
	_pill.hovered.connect(func() -> void:
		if state == HOME and not _on_pill:
			_choose_pill(true))
	_pill.tapped.connect(func() -> void:
		if state == HOME:
			_sound("pick")
			_open_activity())
	for from: Node in [_covers, _romm_covers, _download, _sgdb]:
		from.connect("busy", _art.mark)
	_feed.open_system = func(id: String) -> void:
		_drop_all()
		_open_system(id)
	_feed.follow_covers(_covers)
	_feed.follow_store_art(_download, "Getting artwork", _download.stop, _fill_store_art)
	_feed.follow_store_art(_sgdb, "Getting covers", _sgdb.stop_covers, _cover_store_games)
	_feed.follow_installs(_installer, _queue)
	_feed.follow_romm(_romm, _romm_covers, _romm_download, _romm_menus)
	_sgdb.answered.connect(func(how: String) -> void: _feed.trouble.key("steamgriddb", how))
	_retro.answered.connect(func(how: String) -> void: _feed.trouble.key("retro", how))
	_romm_download.changed.connect(func() -> void:
		for l in _layers:
			if l is RomPage:
				l.show_progress())
	_news.changed.connect(_refresh_settings)
	_news.found.connect(func(version: String) -> void:
		var p := Activity.past("good", "Version %s is out" % version, "Uchii never installs it by itself")
		p.show = func() -> void: _open_settings("help", "new", _settings.help.open_new)
		p.can = func() -> bool: return not _news.newer().is_empty()
		_activity.add("version", p))
	_activity.changed.connect(_follow_look)
	_looks.is_hidden = func(g: Game) -> bool: return g.store != "rom" and _find_shown(g.key()) == null
	_looks.has = func(key: String) -> bool: return _find_shown(key) != null
	_looks.open = func(key: String, _system: String) -> void:
		_drop_all()
		_go_to_game(_find_shown(key))
	_roms.looking.connect(func() -> void: _looks.begin("roms"))
	_roms.looked.connect(func(last: bool) -> void: _looks.done("roms", _roms.roms, last))
	# What the player is needed for follows from how things are.
	for from: Signal in [_feed.trouble.changed, _roms.changed, _romm_download.changed]:
		from.connect(_check_needs)
	_romm.ended.connect(_check_needs.unbind(1))


## The settings say while Uchii looks for games. Activity changes far more
## often than that.
func _follow_look() -> void:
	var now := _activity.find(GameLooks.ID) != null
	if now != _was_looking:
		_was_looking = now
		_refresh_settings()


func _check_needs() -> void:
	var needs := Needs.list(_roms, _romm_download, _romm.state, {
		"ask": func(path: String) -> void: _open_settings("emulated", "ask", _rom_menus.ask.bind(path)),
		"ask_all": _open_settings.bind("emulated", "ask", _rom_menus.unclear), "fix": _open_account, "downloads": _romm_download.resume,
	})
	needs.append_array(_saves_menus.needs())
	needs.append_array(_send_menus.needs())
	_activity.need(needs)
	_refresh_settings()


## Saves on the player's RomM server, see RommSaves.
func _follow_saves() -> void:
	_saves.library = _roms
	_saves.is_playing = func() -> bool: return _player.is_running() or _player.is_preparing()
	_saves_menus.connect_again = _open_account.bind("romm")
	_saves_feed = SavesFeed.new(_activity, _feed.trouble, _saves, _saves_menus)
	add_child(_saves)
	_player.before = func(g: Game, how: String) -> bool:
		if _starting:
			_starting.offer("Skip")
		var may: bool = await _saves.before(g, how)
		if _starting:
			_starting.offer()
		return may
	_player.held.connect(func() -> void:
		var g := _player.game
		_go_home()
		if _saves.is_held:
			_saves_menus.ask_held(g, func(without: bool) -> void:
				if without:
					_saves.go_without(g)
				_start_rom(g))
			return
		_saves_menus.ask(g, func(id: String, answer: String) -> void:
			_saves.answer_with(id, answer)
			_start_rom(g)
		, true))
	# Comes before the game counts as ended, and also for one that Uchii did not
	# see end.
	_player.kept.connect(func(g: Game, _choice: String, _files: Dictionary) -> void: _saves.closed(g))
	_saves.says.connect(func(text: String) -> void:
		if _starting:
			_starting.say(text))
	_saves.changed.connect(_check_needs)
	_follow_sending()


## Games on their way to the player's RomM server, see RommSend.
func _follow_sending() -> void:
	_send_menus.connect_again = _open_account.bind("romm")
	_send_menus.open_list = _lists.open.bind(RomShelf.TO_SEND)
	_send_menus.own = func() -> Array[Game]: return _roms.roms
	_send_menus.turn_on_saves = func() -> void: _saves_menus.turn_on(_refresh_menu)
	_send_feed = SendFeed.new(_activity, _feed.trouble, _send, _roms)
	add_child(_send)
	_send.arrived.connect(func(j: SendJob, _was_there: bool) -> void:
		for g in _roms.of(j.system):
			if g.key() == j.key:
				_saves.came_there(g))
	_send.failed.connect(_check_needs.unbind(2))
	_send.stopped.connect(_check_needs.unbind(1))
	_send.waits_for_server.connect(_check_needs.unbind(1))
	_send.needs_changed.connect(_check_needs)


## Nothing disturbs a game: what there is to say waits, and so do the covers.
func _play_quietly(on: bool) -> void:
	_activity.quiet = on
	_covers.paused = on
	_romm_covers.paused = on
	_romm_download.paused = on
	_romm.paused = on
	_saves.paused = on
	_send.paused = on
	if on:
		_news.stop()


## On the banner at home, and in the corner of a system's page.
func _place_pill() -> void:
	var page: Layer
	for l in _layers:
		if l.covers:
			page = l
	if _is_home_shown():
		page = null
	_pill.visible = page == null or page.has_pill
	# Good news waits until the player can see it.
	_activity.hidden = not _pill.visible or _starting != null
	_pill.corner = Vector2(size.x - 44, 44) if page == null else Vector2(size.x - RomPage.EDGE, 33)
	# Above what it is part of, below what is open over that.
	var under: Node = page if page else _view
	move_child(_pill, under.get_index() + (0 if _pill.get_index() < under.get_index() else 1))
	_leave_room()


func _leave_room() -> void:
	for l in _layers:
		l.leave_room(_pill.size.x + 18)


func _open_search(text := "") -> void:
	var s := SearchLayer.new(games + _roms.roms.filter(func(g: Game) -> bool: return g not in games) + _romm.all(), _art, text)
	s.chosen.connect(func(g: Game) -> void:
		_drop(s)
		_go_to_game(g)
		_sound("pick"))
	_open(s)


## To its tile, or to its place on the page of its system.
func _go_to_game(g: Game) -> void:
	if g in games:
		_grid.go(_grid.layout.find(HomeLayout.GAME, games.find(g)).rect.position)
	else:
		_open_system(g.system, g.key())


# ---- widgets


func _read_widgets() -> void:
	var saved: Variant = Prefs.read("home/widgets")
	if not saved is Array:
		_widgets = HomeWidget.first_ones()
		return
	for one: Variant in saved:
		var w := HomeWidget.read(one)
		if w:
			_widgets.append(w)


func _save_widgets() -> void:
	Prefs.write("home/widgets", _widgets.map(func(w: HomeWidget) -> Dictionary: return w.write()))


func _open_add_menu() -> void:
	_open_menu_of("Add a widget", func() -> Array: return HomeWidget.KINDS.keys().filter(func(kind: String) -> bool:
		return kind != "battery" or _power.now[0] >= 0).map(func(kind: String) -> Array:
		return [kind, HomeWidget.KINDS[kind].icon, HomeWidget.KINDS[kind].name, ""]), _add_widget)


## The new widget is in the player's hands at once, to put it where it belongs.
func _add_widget(kind: String) -> void:
	var s := _grid.spot()
	var w := HomeWidget.make(kind, {_rows: s.rect.position if s else Vector2i.ZERO})
	_own_places()
	_cells_before = _widgets.map(func(one: HomeWidget) -> Dictionary: return one.cells.duplicate())
	_widgets.append(w)
	if kind == "photo" and _photos.now.is_empty():
		_photos.next()
	_start_move(w, true)


func _open_widget_menu(w: HomeWidget) -> void:
	_cells_before = _widgets.map(func(one: HomeWidget) -> Dictionary: return one.cells.duplicate())
	_open_menu_of(w.title(), func() -> Array:
		var rows := [
			["tint", "palette", "Colour", w.tint.capitalize()],
			["move", "arrows-out-cardinal", "Move", "Or hold " + Pad.word("options")],
			["remove", "trash", "Remove", ""],
		]
		if w.can_resize():
			rows.push_front(["size", "arrows-out", "Size", HomeWidget.SIZE_NAMES[w.size]])
		if w.has_times() and PlayDays.FITS[w.size].size() > 1:
			rows.insert(1, ["time", "calendar-blank", "Time shown", PlayDays.TIMES[w.time_shown()].name])
		if w.kind == "retro" and Retro.missing() in ["none", "refused"]:
			rows.push_front(["key", "key", "Add your key" if Retro.missing() == "none" else "Put in a new key", ""])
		return rows
	, _widget_picked.bind(w), true)


func _widget_picked(id: String, w: HomeWidget) -> void:
	match id:
		"size", "tint", "time":
			if id == "size":
				_own_places()
				# From where all were when the menu opened: going round the
				# sizes ends as it began.
				_restore_widgets()
				w.next_size()
				_grid.held = w
				_grid.rebuild()
				_grid.settle_widgets()
				_grid.held = null
			elif id == "time":
				w.next_time()
			else:
				w.next_tint()
			_save_widgets()
			_grid.rebuild()
		"move": _start_move(w)
		"key": _open_account("retro")
		"remove":
			_own_places()
			var cell := _grid.spot().rect.position
			_widgets.erase(w)
			_save_widgets()
			_grid.rebuild()
			_grid.focus(cell)
			_grid.rebuild()
			_drop_all()
			_on_grid_moved()


## From here on what is on this number of rows stays put.
func _own_places() -> void:
	if not games.is_empty() and not _is_sorted() and not _places.has(_rows):
		_places.keep(_rows, _grid.places_now())
		_save_places()


func _restore_widgets() -> void:
	for n in _cells_before.size():
		_widgets[n].cells = _cells_before[n].duplicate()


## `what`: a widget or the key of a game.
func _start_move(what: Variant, is_new := false) -> void:
	_drop_all()
	_is_new = is_new
	if not is_new:
		_cells_before = _widgets.map(func(one: HomeWidget) -> Dictionary: return one.cells.duplicate())
	_places_before = _places.write()
	_sort_before = _grid.sort_by
	state = MOVING
	_grid.held = what
	_grid.focus(what)
	_grid.rebuild()
	# From here on everything is where it shows. A game that is moved ends the
	# sorting: the player goes on from the order there was.
	_grid.settle_widgets()
	if what is String:
		_grid.sort_by = GameSort.OWN
	if _grid.sort_by == GameSort.OWN and not games.is_empty():
		_places.keep(_rows, _grid.places_now())
	_grid.rebuild()
	_follow_focus()
	_show_focus()


func _end_move(keep: bool) -> void:
	var cell := _grid.spot().rect.position
	if keep:
		_grid.settle_widgets()
		_save_widgets()
		if _grid.sort_by != _sort_before:
			var now := _grid.places_now()
			_places = HomePlaces.read(_places_before)
			_places.start_over(_rows, now, _cells_before)
			Prefs.write("home/sort", GameSort.OWN)
		if _grid.sort_by == GameSort.OWN and not games.is_empty():
			_save_places()
	else:
		if _is_new:
			_widgets.erase(_grid.held)
		_restore_widgets()
		_places = HomePlaces.read(_places_before)
		_grid.sort_by = _sort_before
	_grid.places = _places
	_grid.held = null
	if not keep and _is_new:
		_grid.focus(cell)
	_grid.rebuild()
	state = HOME
	_follow_focus()
	_show_focus()
	_sound("pick" if keep else "back")


# ---- sorting


func _is_sorted() -> bool:
	return _grid_sort() != GameSort.OWN


func _grid_sort() -> String:
	# While something is moved the grid may be ahead of what is saved.
	var by: String = _grid.sort_by if _grid and state == MOVING else Prefs.read("home/sort")
	return by if GameSort.ALL.has(by) else GameSort.OWN


func _sort_rows() -> Array:
	var now := _grid_sort()
	var rows := [["own", "arrows-out-cardinal", "Your own order", "On" if now == GameSort.OWN else ""]]
	for by: String in GameSort.ALL:
		var a: Array = GameSort.ALL[by]
		rows.append([by, a[1], a[0], (a[3] if Prefs.read("home/sort_flipped") else a[2]) if by == now else ""])
	rows.append(["fill", "arrows-in", "Fill the empty spaces", ""])
	if _places.can_undo() and now == GameSort.OWN:
		rows.append(["undo", "arrow-counter-clockwise", "Put them back as they were", ""])
	return rows


## A sort stays on: games find their place again after each one played. Chosen
## once more it turns round. The player's own order is kept for when it is off.
func _sort(by: String) -> void:
	match by:
		"undo":
			var cells := _places.undo()
			if cells.size() == _widgets.size():
				_cells_before = cells
				_restore_widgets()
				_save_widgets()
			_save_places()
		"fill": _fill()
		_:
			Prefs.write("home/sort_flipped", by == _grid_sort() and not Prefs.read("home/sort_flipped"))
			Prefs.write("home/sort", by)
	_grid.sort_by = _grid_sort()
	_grid.sort_flipped = Prefs.read("home/sort_flipped")
	_grid.rebuild()
	_note_new_games()


## Everything moves up, in the order it is in, until no slot is empty but at
## the end.
func _fill() -> void:
	if games.is_empty():
		return
	var now := _grid.places_now()
	var order: Array[int] = []
	order.assign(range(games.size()))
	order.sort_custom(func(a: int, b: int) -> bool: return HomeLayout.before(now[games[a].key()], now[games[b].key()]))
	var cells := _widgets.map(func(one: HomeWidget) -> Dictionary: return one.cells.duplicate())
	_grid.settle_widgets()
	var to := HomeLayout.tightened(_widgets, _rows, games.size())
	for n in _widgets.size():
		_widgets[n].cells[_rows] = to[n]
	_save_widgets()
	if not _is_sorted():
		_places.start_over(_rows, _grid.places_for(order), cells)
		_save_places()


# ---- settings


## Seconds the local time is ahead of UTC.
func _utc_offset() -> int:
	return Time.get_time_zone_from_system().bias * 60


func _sound(name_: String) -> void:
	if Prefs.read("sound/on"):
		_sounds[name_].play()
