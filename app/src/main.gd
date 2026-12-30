extends Control
## Uchii: ties the library, the controller and the Pocket theme together.

enum { LOADING, HOME, MOVING, STARTING, PLAYING }

## Pause between frames in microseconds: while in use, left alone, and
## behind another window (a game).
const BUSY := 6900
const RESTING := 33000
const AWAY := 250000
## The same while a game uses the right button together with others, which has
## to be noticed at once.
const AWAY_COMBO := 40000

var state := LOADING
## What has a tile: games from stores, systems, and pinned ROM games.
var games: Array[Game] = []
var stores: Array[String] = []

var _art := Art.new()
var _download := ArtDownload.new()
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
var _store_games: Array[Game] = []
var _roms := RomLibrary.new()
var _romm := RommLibrary.new()
var _romm_covers := RommCovers.new(_romm.api)
var _romm_download := RommDownload.new(_romm)
var _romm_menus: RommMenus
## What is here or on the server changed, and the screen does not show it yet.
var _is_stale := false
var _rom_menus: RomMenus
var _player := RomPlayer.new()
var _installer := FlatpakInstall.new()
var _covers := RomCovers.new()
var _activity := Activity.new()
var _feed := ActivityFeed.new(_activity, _roms)
var _looks := GameLooks.new(_activity)
var _watch := LibraryWatch.new()
var _start_watch := StartWatch.new()
var _pill := StatusPill.new()
## The player is on the status pill, not on a tile.
var _on_pill := false
## The banner and the hints wait until the mouse stays on something, as it
## passes over many tiles on its way.
var _calm := Timer.new()
const CALM := 0.07
var _widgets: Array[HomeWidget] = []
var _log := PlayLog.new()
var _hints_left: HBoxContainer
var _hints_right: HBoxContainer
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
## The page is made again even if the look finds nothing new.
var _scan_loudly := true
## What the last look at the stores found, see GameLibrary.scan.
var _store_mark := 0
## The program that starts the game, while it runs.
var _process_id := 0
var _started_at := 0
## The game took over then, by the same clock.
var _played_from := 0
## Uchii is in front again, but it may have been only the launcher that closed
## its window, with the game still to come. Until the player does something.
var _may_follow := false
var _epic_plays := RomPlays.new("user://epic_plays.json")


func _ready() -> void:
	_rows = clampi(Prefs.read("home/rows"), 1, 3)
	_read_widgets()
	_places = HomePlaces.read(Prefs.read("home/places"))
	add_child(_art)
	add_child(_download)
	add_child(_pad)
	add_child(_buttons)
	add_child(_pointer)
	_buttons.close_wanted.connect(_close_game)
	_buttons.game_wanted.connect(_player.do)
	_buttons.game = _game_under_panel
	_buttons.found.connect(_buttons_changed)
	_buttons.changed.connect(_buttons_changed)
	_player.fast_buttons = _fast_buttons
	add_child(_system)
	add_child(_web)
	_art.web = _web
	add_child(_reports)
	for service: Node in [_sgdb, _retro, _photos, _trailers]:
		service.set("web", _web)
		add_child(service)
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
	add_child(_covers)
	add_child(_romm_covers)
	add_child(_romm_download)
	_connect_activity()
	_romm_covers.is_seen = func(g: Game) -> bool: return _layers.any(func(l: Layer) -> bool: return l is RomPage and l.is_showing(g))
	_covers.is_seen = func(g: Game) -> bool: return games.any(func(one: Game) -> bool: return one.key() == g.key()) or _layers.any(func(l: Layer) -> bool: return l is RomPage and l.is_showing(g))
	_covers.got.connect(_got_cover)
	_romm_covers.got.connect(_got_cover)
	add_child(_installer)
	_installer.changed.connect(_refresh_menu)
	_installer.done.connect(func(_what: String, _problem: String) -> void: _roms.look())
	_player.library = _roms
	add_child(_player)
	_player.says.connect(func(text: String) -> void:
		if _starting:
			_starting.say(text))
	_player.failed.connect(_rom_failed)
	_player.ended.connect(func() -> void:
		if state in [STARTING, PLAYING]:
			_go_home()
		_use_library())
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
	Input.joy_connection_changed.connect(func(device: int, on: bool) -> void:
		print("controller %d %s: %s" % [device, "on" if on else "off", Input.get_joy_name(device)]))
	print("Uchii %s, %s, %s" % [ProjectSettings.get_setting("application/config/version"), RenderingServer.get_video_adapter_name(), DisplayServer.get_name()])
	_dark = Themes.wants_dark()
	_build()
	rescan()
	WorkerThreadPool.add_task(func() -> void: SteamShelf.dress())
	_look_back()
	_buttons.want("front")


func _fast_buttons() -> Dictionary:
	return SpeedUp.chosen(_has_quick_button())


## The button that opens our quick settings in games is there, on the
## controller that is used.
func _has_quick_button() -> bool:
	return _buttons.is_here() and ButtonIcons.is_own() and ButtonMap.can_cover_games() and Prefs.read("controls/own_in_games")


## The right button works together with others in the game that runs now.
func _is_combo() -> bool:
	return _started != null and _started.store == "rom" and _player.is_ours() and _player.fast_now.get("with") == "right"


## How to fast forward the game that runs, said in the quick settings over it.
func _fast_reminder() -> String:
	var c := _player.fast_now
	if c.is_empty() or not _player.can_fast_forward():
		return ""
	return SpeedUp.reminder(c, _hold_names(), _player.fast_alone())


## Steam's menus only have something to say about games of its own. In others
## its button still opens them.
func _game_under_panel() -> Dictionary:
	var store := _started.store if _started else ""
	var about := {"rows": []}
	if store == "rom":
		about = _player.about()
		about.hint = _fast_reminder()
	return {"steam": store == "steam", "about": about}


func _notification(what: int) -> void:
	match what:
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
			elif state == HOME:
				_start_watch.left()
			_pad.keys_only = state == PLAYING
			_buttons.goes_with = _player.fast_now.get("button", "rt")
			_buttons.want(("combo" if _is_combo() else "game") if state == PLAYING else "away")
			OS.low_processor_usage_mode_sleep_usec = AWAY_COMBO if state == PLAYING and _is_combo() else AWAY
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_wake()
			_activity.away = false
			_pad.keys_only = false
			_buttons.want("front")
			if state == PLAYING and _player.is_running():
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


func _use_stores(r: Dictionary) -> void:
	_store_games = r.games
	_epic_plays.dress(_store_games.filter(func(g: Game) -> bool: return g.by_epic))
	stores = r.stores
	var is_first := state == LOADING
	if is_first:
		state = HOME
	_photos.use(r.photos, _store_games)
	if _has_widget("photo") and _photos.now.is_empty():
		_photos.next()
	_use_library()
	if is_first:
		_go_to_start()
	_download.fill(_store_games)
	_retro.refresh()
	if _use_covers():
		_cover_store_games()


func _cover_store_games() -> void:
	_sgdb.cover_all(_store_games, func(g: Game) -> void:
		SteamGrid.dress(g, true)
		_art.forget(g)
		_grid.refresh(g))


## Every game there is, on the home screen or not.
func _all_games() -> Array[Game]:
	return _store_games + _roms.roms


## Puts what was found on the home screen.
func _use_library() -> void:
	var was := _game.key() if _game else ""
	_log.note(_all_games(), int(Time.get_unix_time_from_system()), _utc_offset())
	_note_last_started(_all_games())
	games = GameLibrary.sorted(_store_games + _roms.tiles())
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
	if g in games:
		_grid.refresh(g)
	for l in _layers:
		if l is RomPage:
			l.refresh_game(g)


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


## A new game gets the place after the last one and keeps it.
func _note_new_games() -> void:
	if games.is_empty() or state == MOVING or _is_sorted() or not (_places.is_empty() or _places.has(_rows)):
		return
	if _places.is_empty():
		_places.keep(_rows, _grid.places_now())
	elif not _places.add_new(_rows, _grid.places_now()):
		return
	_save_places()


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
	var f := WidgetFacts.from(_all_games(), _log, int(Time.get_unix_time_from_system()), _utc_offset())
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
	_grid.rows = _rows
	_grid.places = _places
	_grid.held = held
	_grid.sort_by = sort
	_grid.sort_flipped = Prefs.read("home/sort_flipped")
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
	_grid.games = games
	_grid.widgets = _widgets
	_grid.facts = _facts()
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
	# The stores are read long before a slow card with ROMs is.
	if state != LOADING and _roms.ready_once:
		lines = ["No games installed yet", "Install one in Steam, Epic Games or Heroic, or add a folder with ROMs in Settings."]
		if stores.is_empty():
			lines = ["No Steam, Epic Games or Heroic here yet", "Open one of them once and sign in, or add a folder with ROMs in Settings."]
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
		hints = _layers[-1].hints()
	if _is_pill_next():
		_count.text = "Activity"
		hints = [["back", "Back"], ["accept", "Open"]]
	_count.get_parent().get_parent().visible = _layers.is_empty()
	_hints_left.visible = _layers.is_empty() and state != MOVING
	for h in _hints_right.get_children():
		h.queue_free()
	var row := _hints(hints)
	_hints_right.add_child(row)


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
	if get_window().has_focus():
		_buttons.check()
		_ticks += 1
		if _ticks % 30 == 0:
			_retro.refresh()
			if _has_widget("photo"):
				_photos.next()
	if state == HOME and Themes.wants_dark() != _dark:
		_dark = not _dark
		_build()


func _tick_status() -> void:
	var b := SystemStatus.battery()
	var now := Time.get_datetime_dict_from_system()
	_pill.show_status(SystemStatus.clock(now), b[0], b[1])
	# The use of the moment jumps about, so only a part of each step counts.
	var left := SystemStatus.minutes_left()
	_minutes_left = float(left) if left < 0 or _minutes_left < 0 else lerpf(_minutes_left, left, 0.1)
	_grid.facts.battery = b
	_grid.facts.minutes_left = roundi(_minutes_left)
	_grid.tick(now)


# ---- the controller


func _on_move(way: Vector2i) -> void:
	if _is_pill_next():
		if way == Vector2i.DOWN:
			_choose_pill(false)
			_sound("move")
	elif state == HOME and not _layers.is_empty():
		if way == Vector2i.UP and _layers[-1] is RomPage and _layers[-1].is_at_top():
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


func _on_press(action: String) -> void:
	if _layers.any(func(l: Layer) -> bool: return l.keeps(action)):
		return
	match state:
		HOME:
			if action == "quick" and not (not _layers.is_empty() and _layers[-1] is QuickPanel):
				_open_quick()
			elif action == "menu" and not _layers.is_empty() and _layers[-1] is QuickPanel:
				_drop_all()
				_open_menu()
			elif _is_pill_next() and _on_pill_press(action):
				pass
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
	return _on_pill and state == HOME and (_layers.is_empty() or _layers[-1] is RomPage)


func _choose_pill(on: bool) -> void:
	if on == _on_pill:
		return
	_on_pill = on
	_pill.chosen = on
	_grid.resting = on
	for l in _layers:
		if l is RomPage:
			l.resting = on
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
	_played_from = Time.get_ticks_msec()
	_play_quietly(true)
	print("handed over to the game")
	Prefs.write("home/last_started", {"key": _started.key(), "at": int(Time.get_unix_time_from_system())})


## No game came, see StartCheck. The player is told, and can try again.
func _did_not_start(g: Game, how: String) -> void:
	print("no game came: %s" % how)
	_may_follow = g.by_epic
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
	for g in _all_games():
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
	state = STARTING
	_banner.stop_video()
	_starting = Starting.new(g, _art)
	_starting.cancelled.connect(_leave_start)
	add_child(_starting)
	_place_pill()
	_player.start(g)


## Another game still runs, and what was not saved in it would be lost.
func _ask_to_quit(next: Game) -> void:
	var same := next.key() == _player.game.key()
	_open_menu_of(_player.game.plain_title() + " is still running", func() -> Array: return [
		["keep", "check-circle", "Keep it running", ""],
		["quit", "x", "Quit it and start again" if same else "Quit it and start " + next.plain_title(), ""],
	], func(id: String) -> void:
		_drop(_layers[-1])
		if id == "quit":
			if _player.is_running():
				_player.ended.connect(_start_rom.bind(next), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
				_player.quit_game()
			else:
				_start_rom(next)
	, false, "Save in the game first if you want to go on from there.")


## Back to Uchii before the game showed: it ends too.
func _leave_start() -> void:
	if _started.store == "rom":
		_player.quit_game()
	_go_home()


## The player went back to Uchii while the game still runs.
func _back_to_front() -> void:
	if state == PLAYING and get_window().has_focus() and _player.is_running():
		print("Uchii is in front, the game still runs")
		_go_home()


func _rom_failed(text: String) -> void:
	if state in [STARTING, PLAYING]:
		_go_home()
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
	if state != PLAYING or _process_id <= 0 or not _started.by_heroic():
		return
	if OS.is_process_running(_process_id):
		return
	_process_id = 0
	if Time.get_ticks_msec() - _started_at > 15000:
		print("Heroic has ended")
		_go_home()
		rescan()


## Epic's launcher can show itself first, to sign in or update, and be gone
## again before the game is there. What comes after that by itself is the game.
func _is_late_start() -> bool:
	return state == HOME and _may_follow and Time.get_ticks_msec() - _started_at < 180000


func _note_epic_play() -> void:
	if _started.by_epic:
		@warning_ignore("integer_division")
		_epic_plays.add(_started, (Time.get_ticks_msec() - _played_from) / 1000, int(Time.get_unix_time_from_system()))
	_may_follow = _started.by_epic


func _close_game() -> void:
	if _player.is_running():
		# It knows its emulator, and how to end it so that saves are written.
		_player.quit_game()
		return
	if _closer >= 0 and not WorkerThreadPool.is_task_completed(_closer):
		return
	_closer = WorkerThreadPool.add_task(GameCloser.close)


func _go_home() -> void:
	_start_watch.stop()
	if _starting:
		_starting.queue_free()
		_starting = null
	state = HOME
	# Coming back can happen while the window is busy, and then nothing may move.
	_place_pill.call_deferred()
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
		if l is RomPage:
			_choose_pill(false)
		if Mouse.hovering:
			_calm.start()
			return
		_sound("move")
		_show_focus())
	add_child(l)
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
	if Themes.trying != null:
		# Left without keeping the colour that was tried.
		Themes.trying = null
		_build()
	_layers_changed()


func _layers_changed() -> void:
	Mouse.page_changed()
	# A menu leaves the page it was opened from in sight.
	var covered := false
	for i in range(_layers.size() - 1, -1, -1):
		var top := i == _layers.size() - 1
		_layers[i].visible = top or (_layers[i].covers and not covered)
		covered = covered or _layers[i].covers
	_banner.visible = not covered
	if _layers.is_empty():
		_banner.linger()
	else:
		_banner.stop_video()
	_grid.visible = not covered
	_place_pill()
	_pad.writing = not _layers.is_empty() and (_layers[-1] is SearchLayer or _layers[-1] is ArtSearch)
	_show_focus()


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


func _open_menu() -> void:
	_open_menu_of("Uchii", func() -> Array: return ([["quit_game", "x", "Quit " + _player.game.plain_title(), "Still running"]] if _player.is_running() else []) + [
		["search", "magnifying-glass", "Search", ""],
		["add", "squares-four", "Add a widget", ""],
		["arrange", "sort-ascending", "Sort games", ""],
		["quick", "sliders-horizontal", "Quick settings", ""],
		["settings", "gear-six", "Settings", ""],
		["quit", "sign-out", "Close Uchii", ""],
	], _menu_picked)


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
		"quit": get_tree().quit()


func _open_settings() -> void:
	_open_menu_of("Settings", func() -> Array: return ([
		["theme", "palette", "Theme", Themes.ALL[Themes.current()].name],
		["sound", "speaker-high" if Prefs.read("sound/on") else "speaker-slash", "Sounds", _on_off("sound/on")],
		["controls", "game-controller", "Controls", ""],
		["roms", "disc", "Emulated games", RomMenus._count(_roms.roms.size(), "game") if _roms.unclear.is_empty() else "A question for you"],
		["artwork", "image", "Artwork", ""],
		["accounts", "key", "Accounts", ""],
	] + ([["start", "power", "Open Uchii when Game Mode starts", "On" if GameModeStart.is_on() else "Off"]] if GameModeStart.is_possible() else []) + [
		["scan", "arrows-clockwise", "Look for games again", ""],
		["problems", "warning-circle", "Problems and reports", ""],
	]), _setting_picked)


func _setting_picked(id: String) -> void:
	match id:
		"theme": _open_menu_of(Themes.ALL[Themes.current()].name, _theme_rows, _theme_picked)
		"sound": Prefs.flip("sound/on")
		"controls": _open_controls()
		"roms": _rom_menus.main()
		"artwork": _open_menu_of("Artwork", _artwork_rows, _artwork_picked)
		"accounts": _open_accounts()
		"start": GameModeStart.set_on(not GameModeStart.is_on())
		"problems": _open_menu_of("Problems and reports", _problem_rows, _problem_picked, false, "Reports help to fix Uchii. They say what broke and which device you have, without names of games, files or people.")
		"scan":
			_drop_all()
			_looks.ask(["stores", "roms"])
			rescan()


func _problem_rows() -> Array:
	var rows := [["report", "paper-plane-tilt", "Report a problem", ""]]
	if Reports.is_possible():
		rows.append(["auto", "pulse", "Send one when Uchii breaks", "On" if Reports.is_on() else "Off"])
	return rows


func _problem_picked(id: String) -> void:
	if id == "auto":
		Prefs.write(Reports.PREF, "off" if Reports.is_on() else "on")
	else:
		_open_menu_of("What is it about?", func() -> Array: return [
			["Uchii closed by itself", "x-circle", "Uchii closed by itself", ""],
			["A game does not start", "play", "A game does not start", ""],
			["Emulated games", "disc", "Emulated games", ""],
			["The controller", "game-controller", "The controller", ""],
			["Something looks wrong", "image", "Something looks wrong", ""],
			["Something else", "question", "Something else", ""],
		], func(kind: String) -> void:
			_drop(_layers[-1])
			_open(ReportLayer.new(kind, _reports)))


## After something broke in the last session, until the player has chosen.
func _look_back() -> void:
	Problems.begin()
	if Problems.before == "crash" and Reports.is_on():
		_reports.send_crash()
	if Problems.before == "" or Prefs.read(Reports.PREF) != "ask" or not Reports.is_possible():
		return
	var kind := "Uchii closed by itself" if Problems.before == "crash" else "Something went wrong in Uchii"
	_open_menu_of(kind + " last time", func() -> Array: return [
		["show", "magnifying-glass", "Show me the report", "Nothing is sent yet"],
		["on", "check-circle", "Always send one when Uchii breaks", ""],
		["later", "clock", "Not now", ""],
		["off", "x", "Never ask again", ""],
	], func(id: String) -> void:
		_drop(_layers[-1])
		match id:
			"show": _open(ReportLayer.new(kind, _reports))
			"on":
				Prefs.write(Reports.PREF, "on")
				_reports.send(kind, Problems.report(kind), Callable())
			"off": Prefs.write(Reports.PREF, "off")
	, false, "Sorry about that. A report helps to fix it. It has no names of games, files or people.")


## Only what the theme in use has to choose.
func _theme_rows() -> Array:
	var rows := []
	if Themes.has_modes():
		rows.append(["mode", "moon" if _dark else "sun", "Light and dark", Themes.MODE_NAMES.get(Themes.read("mode"), "")])
	if Themes.ALL[Themes.current()].accent:
		rows.append(["accent", "palette", "Accent colour", Themes.accent_name()])
	return rows


func _theme_picked(id: String) -> void:
	match id:
		"mode":
			Themes.next_mode()
			_dark = Themes.wants_dark()
			_build()
		"accent":
			var a := AccentLayer.new()
			a.tried.connect(func() -> void:
				Themes.apply(_dark)
				_pointer.draw()
				_grid.recolour()
				_banner.recolour()
				_pill.recolour())
			a.closed.connect(_build)
			_open(a)


func _open_controls() -> void:
	_buttons.look()
	_open_menu_of("Controls", _control_rows, _control_picked)


## The extra buttons were found, or InputPlumber did or did not do what it was
## asked. The hints name the buttons that really work.
func _buttons_changed() -> void:
	var was := ExtraButtons.is_swapped()
	ExtraButtons.device = _buttons.device()
	ExtraButtons.looks_like = _buttons.looks_like
	ExtraButtons.failed = _buttons.how == "failed"
	ExtraButtons.sits_swapped = _buttons.sits_swapped
	if ExtraButtons.is_swapped() != was:
		_build()
	else:
		_refresh_menu()


## Without the extra buttons there is nothing to choose about them, so a PC
## has no row for them.
func _control_rows() -> Array:
	var rows := []
	if _buttons.is_here():
		rows.append(["own", "game-controller", Handheld.title(_buttons.device()), ButtonsPage.value(_buttons.how), {"opens": true}])
	rows.append(["swap_confirm", "swap", "Confirm in Uchii with", "%s button (%s)" % ["Right" if Prefs.read("controls/swap_confirm") else "Bottom", Pad.button_word("accept")]])
	rows.append(["icons", "circles-four", "Button icons", ButtonIcons.NAMES[ButtonIcons.chosen()], {"opens": true}])
	if OS.get_name() == "Linux":
		rows.append(["fast", "fast-forward", "Fast forward in emulated games", SpeedUp.words(_fast_buttons(), _hold_names()), {"opens": true}])
	rows.append(["reset", "arrow-counter-clockwise", "Reset controls", "", {"below": "Everything on this page, and the pages in it", "apart": true}])
	return rows


func _hold_names() -> Dictionary:
	return SpeedUp.names(ExtraButtons.names() if ButtonIcons.is_own() else [], ExtraButtons.is_swapped())


func _open_own_buttons() -> void:
	var p := ButtonsPage.new(_buttons)
	p.chose.connect(func() -> void:
		_sound("pick")
		_controls_changed())
	_open(p)


## What the buttons do, and so what the hints say.
func _controls_changed() -> void:
	_buttons.apply()
	_build()


func _ask_to_reset_controls() -> void:
	_open_menu_of("Reset controls?", func() -> Array: return [
		["keep", "check-circle", "Keep them as they are", ""],
		["reset", "arrow-counter-clockwise", "Reset controls", ""],
	], func(id: String) -> void:
		_drop(_layers[-1])
		if id == "reset":
			ControlsReset.run(ControlsReset.ALL)
			_controls_changed()
	, false, ControlsReset.words(_buttons.device(), OS.get_name() == "Linux"))


func _fast_rows() -> Array:
	var c := _fast_buttons()
	var rows := [["how", "fast-forward", "Fast forward", SpeedUp.HOW[Prefs.read("controls/fast_how")]]]
	if not c.is_empty():
		rows.append(["buttons", "game-controller", "Buttons", SpeedUp.words(c, _hold_names())])
		var usual := SpeedUp.usual(_has_quick_button())
		if [c.with, c.button] != [usual.with, usual.button]:
			rows.append(["usual", "arrow-counter-clockwise", "Use the usual buttons", SpeedUp.words(usual, _hold_names())])
	return rows


func _fast_picked(id: String) -> void:
	match id:
		"how":
			var all := SpeedUp.HOW.keys()
			Prefs.write("controls/fast_how", all[(all.find(Prefs.read("controls/fast_how")) + 1) % all.size()])
		"usual": ControlsReset.run(ControlsReset.FAST_BUTTONS)
		"buttons":
			_buttons.learning = true
			var l := ShortcutLayer.new(_hold_names(), _has_quick_button(), _fast_buttons())
			l.chose.connect(func(with: String, button: String) -> void:
				Prefs.write("controls/fast_with", with)
				Prefs.write("controls/fast_button", button))
			l.tree_exited.connect(func() -> void: _buttons.learning = false)
			_open(l)


func _icon_rows() -> Array:
	var rows := ButtonIcons.NAMES.keys().map(func(kind: String) -> Array:
		var on := kind == ButtonIcons.chosen()
		var name_: String = ButtonIcons.NAMES[kind]
		if kind == ButtonIcons.AUTO:
			return [kind, "check-circle" if on else "circle", name_, "Follows the controller you use"]
		return [kind, "check-circle" if on else "circle", name_, "", {"buttons": kind}])
	return rows + [["colour", "check-square" if Prefs.read("controls/icons_colour") else "square", "In colour", ""]]


func _icons_picked(id: String) -> void:
	if id == "colour":
		Prefs.flip("controls/icons_colour")
	else:
		Prefs.write("controls/icons", id)
	_build()


func _control_picked(id: String) -> void:
	match id:
		"own": _open_own_buttons()
		"swap_confirm":
			Prefs.flip("controls/swap_confirm")
			_build()
		"icons": _open_menu_of("Button icons", _icon_rows, _icons_picked)
		"reset": _ask_to_reset_controls()
		"fast": _open_menu_of("Fast forward", _fast_rows, _fast_picked, false, func() -> String: return "Hold the first button and press the second. Changes apply the next time you start a game. In DS games, only %s is needed." % ButtonIcons.word("rt"))


func _artwork_rows() -> Array:
	var covers := "Uchii's own"
	if Prefs.read("art/covers"):
		covers = "SteamGridDB" if Accounts.has("steamgriddb") else "SteamGridDB, needs a key"
	var rows := [["covers", "image", "Covers", covers]]
	if Trailers.can_play():
		rows.append(["trailers", "film-strip", "Trailers on the home screen", _on_off("art/trailers")])
	return rows


func _artwork_picked(id: String) -> void:
	if id == "covers" and not Accounts.has("steamgriddb"):
		_open_accounts()
		return
	Prefs.flip("art/" + id)
	if id == "covers":
		for g in games:
			_art.forget(g)
		rescan()


## `on`: the service to begin at.
func _open_accounts(on := "") -> void:
	var a := AccountsLayer.new({"steamgriddb": _sgdb.check, "retro": _retro.check, "romm": _romm.check}, _romm, on)
	a.checked.connect(_feed.trouble.key.bind(true))
	a.account_changed.connect(_check_needs.unbind(1))
	a.account_changed.connect(func(service: String) -> void:
		if service == "steamgriddb":
			for g in games:
				_art.forget(g)
			rescan()
		elif service == "romm":
			if Accounts.has("romm"):
				_romm.start_over()
			else:
				_romm_download.clear()
				_romm.forget()
		elif not Accounts.has("retro"):
			_retro.forget())
	_open(a)


## What else there is for the thing the player is on.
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
		rows.append(artwork)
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
		"pin": _roms.pin(g, not _roms.is_pinned(g))
		"remove_download": _romm_menus.remove(g)
		"achievements": _open(AchievementsLayer.new(g, SteamAchievements.of(g.steam_user, g.id), _art))
		"artwork":
			if not Accounts.has("steamgriddb") and not _has_borders(g):
				_open_accounts()
				return
			var l := ArtworkLayer.new(g, _sgdb, _art, _has_borders(g))
			l.key_wanted.connect(func() -> void:
				_drop(l)
				_open_accounts())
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


func _on_off(key: String) -> String:
	return "On" if Prefs.read(key) else "Off"


func _open_quick() -> void:
	var q := QuickPanel.new(_system, SystemStatus.battery(), _buttons.is_here(), false, _activity)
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
	_feed.follow_store_art(_download, "Getting artwork", _download.stop, func() -> void: _download.fill(_store_games))
	_feed.follow_store_art(_sgdb, "Getting covers", _sgdb.stop_covers, _cover_store_games)
	_feed.follow_installs(_installer)
	_feed.follow_romm(_romm, _romm_covers, _romm_download, _romm_menus)
	_sgdb.answered.connect(func(how: String) -> void: _feed.trouble.key("steamgriddb", how))
	_retro.answered.connect(func(how: String) -> void: _feed.trouble.key("retro", how))
	_romm_download.changed.connect(func() -> void:
		for l in _layers:
			if l is RomPage:
				l.show_progress())
	_looks.has = func(key: String) -> bool: return _find_game(key) != null
	_looks.open = func(key: String, _system: String) -> void:
		_drop_all()
		_go_to_game(_find_game(key))
	_roms.looking.connect(func() -> void: _looks.begin("roms"))
	_roms.looked.connect(func(last: bool) -> void: _looks.done("roms", _roms.roms, last))
	# What the player is needed for follows from how things are.
	for from: Signal in [_feed.trouble.changed, _roms.changed, _romm_download.changed]:
		from.connect(_check_needs)
	_romm.ended.connect(_check_needs.unbind(1))


func _check_needs() -> void:
	_activity.need(Needs.list(_roms, _romm_download, _romm.state, {
		"ask": _rom_menus.ask, "ask_all": _rom_menus.unclear, "fix": _open_accounts, "downloads": _romm_download.resume,
	}))


## Nothing disturbs a game: what there is to say waits, and so do the covers.
func _play_quietly(on: bool) -> void:
	_activity.quiet = on
	_covers.paused = on
	_romm_covers.paused = on
	_romm_download.paused = on
	_romm.paused = on


## On the banner at home, and in the corner of a system's page.
func _place_pill() -> void:
	var page: Layer
	for l in _layers:
		if l.covers:
			page = l
	_pill.visible = page == null or page is RomPage
	# Good news waits until the player can see it.
	_activity.hidden = not _pill.visible or _starting != null
	_pill.corner = Vector2(size.x - 44, 44) if page == null else Vector2(size.x - RomPage.EDGE, 33)
	# Above what it is part of, below what is open over that.
	var under: Node = page if page else _view
	move_child(_pill, under.get_index() + (0 if _pill.get_index() < under.get_index() else 1))
	_leave_room()


func _leave_room() -> void:
	for l in _layers:
		if l is RomPage:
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
		return kind != "battery" or SystemStatus.battery()[0] >= 0).map(func(kind: String) -> Array:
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
		return rows
	, _widget_picked.bind(w), true)


func _widget_picked(id: String, w: HomeWidget) -> void:
	match id:
		"size", "tint":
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
			else:
				w.next_tint()
			_save_widgets()
			_grid.rebuild()
		"move": _start_move(w)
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
