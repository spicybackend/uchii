extends Control
## Uchii: ties the library, the controller and the Pocket theme together.

enum { LOADING, HOME, MOVING, STARTING, PLAYING }

## Pause between frames in microseconds: while in use, left alone, and
## behind another window (a game).
const BUSY := 6900
const RESTING := 33000
const AWAY := 250000

var state := LOADING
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
## The task that is closing a game.
var _closer := -1
var _system := SystemControl.new()
var _web := Web.new()
var _sgdb := SteamGrid.new()
var _retro := Retro.new()
var _photos := Photos.new()
var _trailers := Trailers.new()
## A smoothed guess, -1 when not known.
var _minutes_left := -1.0
var _ticks := 0
var _starting: Starting
var _dark := false
var _idle := 0.0
## The game in the banner.
var _index := 0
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
var _start_limit := Timer.new()
var _scanning := false
## Asked for while one was going on already.
var _scan_again := false
## The program that starts the game, while it runs.
var _process_id := 0
var _started_at := 0


func _ready() -> void:
	_rows = clampi(Prefs.read("home/rows"), 1, 3)
	_read_widgets()
	_places = HomePlaces.read(Prefs.read("home/places"))
	add_child(_art)
	add_child(_download)
	add_child(_pad)
	add_child(_buttons)
	_buttons.close_wanted.connect(_close_game)
	add_child(_system)
	add_child(_web)
	_art.web = _web
	for service: Node in [_sgdb, _retro, _photos, _trailers]:
		service.set("web", _web)
		add_child(service)
	_retro.changed.connect(_facts_changed)
	_photos.changed.connect(_facts_changed)
	_trailers.ready_to_play.connect(func(g: Game, file: String) -> void:
		if _can_show_trailer() and games[_index].key() == g.key():
			_banner.play_video(file))
	_download.got.connect(func(g: Game) -> void:
		_art.forget(g)
		_banner.refresh(g)
		_grid.refresh(g))
	_pad.moved.connect(_on_move)
	_pad.pressed.connect(_on_press)
	_pad.used.connect(_wake)
	_pad.wrote.connect(_on_text)
	_pad.can_hold = _can_pick_up
	_pad.held.connect(_pick_up)
	for s: String in ["move", "pick", "back"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://sounds/%s.wav" % s)
		p.volume_db = -14.0
		add_child(p)
		_sounds[s] = p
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
	_start_limit.one_shot = true
	_start_limit.wait_time = 60.0
	_start_limit.timeout.connect(func() -> void:
		if state != STARTING:
			return
		# Heroic stays until its game ends. While it is there it is still
		# working, on an update or the first start, so keep waiting.
		if _process_id > 0 and games[_index].store == "epic" and OS.is_process_running(_process_id):
			_start_limit.start()
		else:
			_go_home())
	add_child(_start_limit)
	Input.joy_connection_changed.connect(func(device: int, on: bool) -> void:
		print("controller %d %s: %s" % [device, "on" if on else "off", Input.get_joy_name(device)]))
	print("Uchii %s, %s, %s" % [ProjectSettings.get_setting("application/config/version"), RenderingServer.get_video_adapter_name(), DisplayServer.get_name()])
	_dark = Themes.wants_dark()
	_build()
	rescan()
	WorkerThreadPool.add_task(func() -> void: SteamShelf.dress())
	_buttons.want("front")


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_pad.release()
			if _grid:
				_grid.cancel_press()
			if _banner:
				_banner.stop_video()
			if state == STARTING:
				state = PLAYING
				print("handed over to the game")
				Prefs.write("home/last_started", {"key": games[_index].key(), "at": int(Time.get_unix_time_from_system())})
			_buttons.want("game" if state == PLAYING else "away")
			OS.low_processor_usage_mode_sleep_usec = AWAY
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_wake()
			_buttons.want("front")
			if state == PLAYING:
				print("back from the game")
				_go_home()
				rescan()
			elif _banner and _layers.is_empty():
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
	if _scanning:
		_scan_again = true
		return
	_scanning = true
	var covers := _use_covers()
	WorkerThreadPool.add_task(func() -> void:
		var t := Time.get_ticks_msec()
		var r := GameLibrary.scan(covers)
		print("%d games in %d ms, from %s" % [r.games.size(), Time.get_ticks_msec() - t, r.stores])
		_scanned.call_deferred(r))


func _scanned(r: Dictionary) -> void:
	_scanning = false
	var was := games[_index].key() if _index < games.size() else ""
	var now := int(Time.get_unix_time_from_system())
	_log.note(r.games, now, _utc_offset())
	games = GameLibrary.sorted(_note_last_started(r.games))
	stores = r.stores
	_index = 0
	for i in games.size():
		if games[i].key() == was:
			_index = i
	var is_first := state == LOADING
	if is_first:
		state = HOME
	_photos.use(r.photos, games)
	if _has_widget("photo") and _photos.now.is_empty():
		_photos.next()
	_build()
	_note_new_games()
	if is_first:
		_go_to_start()
	_download.fill(games)
	_retro.refresh()
	if _use_covers():
		_sgdb.cover_all(games, func(g: Game) -> void:
			SteamGrid.dress(g, true)
			_art.forget(g)
			_grid.refresh(g))
	if _scan_again:
		_scan_again = false
		rescan()


## Steam writes down late when a game was played; Uchii knows at once.
func _note_last_started(all: Array[Game]) -> Array[Game]:
	var s: Variant = Prefs.read("home/last_started")
	if s is Dictionary and s.get("key") is String and s.get("at") is int:
		for g in all:
			if g.key() == s.key:
				g.last_played = maxi(g.last_played, s.at)
	return all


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
	var f := WidgetFacts.from(games, _log, int(Time.get_unix_time_from_system()), _utc_offset())
	f.photo = _photos.now
	f.retro = _retro.facts
	return f


func _facts_changed() -> void:
	if _grid:
		_grid.facts = _facts()
		_tick_status()
		_grid.rebuild()


# ---- the home screen


func _build() -> void:
	Themes.apply(_dark)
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
	_grid.picked_up.connect(func() -> void:
		if _can_pick_up():
			_pick_up())
	_grid.put_down.connect(func() -> void:
		if state == MOVING:
			_end_move(true))
	_grid.clip_contents = false
	_grid.moved.connect(_on_grid_moved)
	_grid.chosen.connect(_accept)
	_grid.games = games
	_grid.widgets = _widgets
	_grid.facts = _facts()
	_view.add_child(_grid)
	_view.add_child(_footer())
	if games.is_empty():
		_banner.add_child(_note())
	_view.resized.connect(_place)
	_place()
	_grid.rebuild()
	_grid.focus(on)
	_grid.rebuild()
	if _game_here() >= 0:
		_index = _game_here()
	_banner.show_game(games[_index] if _index < games.size() else null)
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
	for h: Array in list:
		var one := HBoxContainer.new()
		one.add_theme_constant_override("separation", 8)
		one.add_child(Look.glyph(Pad.glyph(h[0])))
		one.add_child(Look.label(h[1], 17, 800, Look.c.muted))
		one.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
				_on_press(h[0]))
		row.add_child(one)
	return row


func _note() -> Control:
	var lines := ["Looking for your games", ""]
	if state != LOADING:
		lines = ["No games installed yet", "Install one in Steam or Heroic, then choose Look for games again in the menu."]
		if stores.is_empty():
			lines = ["No Steam or Heroic here yet", "Open one of them once and sign in, then choose Look for games again in the menu."]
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
	var does := "Play"
	var here := _game_here()
	if games.is_empty():
		_count.text = "Uchii"
	else:
		_count.text = "%d of %d" % [_grid.layout.rank(_index) + 1, games.size()]
	var more := "More"
	if kind == HomeLayout.WIDGET:
		_count.text = _widgets[s.n].title()
		more = "Change" if _widgets[s.n].kind == "surprise" else ""
		does = "Pick a game" if more != "" else "Change"
		if here >= 0:
			more = "Change"
			does = "Continue"
	elif kind == HomeLayout.SLOT:
		_count.text = "Empty slot"
		does = "Add a widget"
		more = ""
	_banner.offer_play(here >= 0)
	var hints := [["menu", "Menu"], ["accept", does]]
	if more != "" and not games.is_empty():
		hints.insert(1, ["options", more])
	if state == MOVING:
		_count.text = "Moving"
		hints = [["back", "Put back"], ["accept", "Place here"]]
	elif not _layers.is_empty():
		hints = _layers[-1].hints()
	_count.get_parent().get_parent().visible = _layers.is_empty()
	_hints_left.visible = _layers.is_empty() and state != MOVING
	for h in _hints_right.get_children():
		h.queue_free()
	var row := _hints(hints)
	_hints_right.add_child(row)


## The game that A starts here, or -1.
func _game_here() -> int:
	var s := _grid.spot()
	if s and s.kind == HomeLayout.GAME:
		return s.n
	if s and s.kind == HomeLayout.WIDGET and _widgets[s.n].kind == "resume" and _grid.facts.last:
		return games.find(_grid.facts.last)
	return -1


func _follow_focus() -> void:
	var here := _game_here()
	if here >= 0 and here != _index:
		_index = here
		_banner.show_game(games[_index])


func _on_grid_moved() -> void:
	_follow_focus()
	_show_focus()
	_sound("move")


func _accept() -> void:
	var s := _grid.spot()
	if state != HOME or not _layers.is_empty() or s == null:
		return
	if _game_here() >= 0:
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
	var to := randi() % games.size()
	if to == _index and games.size() > 1:
		to = (to + 1) % games.size()
	_grid.go(_grid.layout.find(HomeLayout.GAME, to).rect.position)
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
	_banner.show_status(SystemStatus.clock(now), b[0], b[1])
	# The use of the moment jumps about, so only a part of each step counts.
	var left := SystemStatus.minutes_left()
	_minutes_left = float(left) if left < 0 or _minutes_left < 0 else lerpf(_minutes_left, left, 0.1)
	_grid.facts.battery = b
	_grid.facts.minutes_left = roundi(_minutes_left)
	_grid.tick(now)


# ---- the controller


func _on_move(way: Vector2i) -> void:
	if state == HOME and not _layers.is_empty():
		_layers[-1].move(way)
	elif state == HOME:
		_grid.move(way)
	elif state == MOVING and _grid.shift(way):
		_show_focus()
		_sound("move")


func _on_press(action: String) -> void:
	match state:
		HOME:
			if action == "quick" and not (not _layers.is_empty() and _layers[-1] is QuickPanel):
				_open_quick()
			elif action == "menu" and not _layers.is_empty() and _layers[-1] is QuickPanel:
				_drop_all()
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
				_go_home()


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
	if state != HOME or games.is_empty():
		return
	var g := games[_index]
	_sound("pick")
	print("starting %s" % g.key())
	_process_id = Launcher.launch(g)
	_started_at = Time.get_ticks_msec()
	if _process_id == 0:
		push_error("could not start %s" % g.key())
		return
	state = STARTING
	_banner.stop_video()
	_starting = Starting.new(g, _art)
	_starting.cancelled.connect(_go_home)
	add_child(_starting)
	_start_limit.start()


## Heroic ends with its game, so its end means the game is over, even if the
## focus never moved. One that ends at once has only passed the request on to
## a Heroic that was open already, and says nothing.
func _watch_game() -> void:
	if state not in [STARTING, PLAYING] or _process_id <= 0 or games[_index].store != "epic":
		return
	if OS.is_process_running(_process_id):
		return
	_process_id = 0
	if Time.get_ticks_msec() - _started_at > 15000:
		print("Heroic has ended")
		_go_home()
		rescan()


func _close_game() -> void:
	if _closer >= 0 and not WorkerThreadPool.is_task_completed(_closer):
		return
	_closer = WorkerThreadPool.add_task(GameCloser.close)


func _go_home() -> void:
	_start_limit.stop()
	if _starting:
		_starting.queue_free()
		_starting = null
	state = HOME
	_tick()
	_banner.linger()


# ---- layers


func _open(l: Layer) -> void:
	_layers.append(l)
	l.closed.connect(func() -> void:
		_sound("back")
		_drop(l))
	l.ticked.connect(func() -> void:
		_sound("move")
		_show_focus())
	add_child(l)
	_layers_changed()


func _drop(l: Layer) -> void:
	_layers.erase(l)
	l.queue_free()
	_layers_changed()


func _drop_all() -> void:
	for l in _layers:
		l.queue_free()
	_layers.clear()
	if Themes.trying != null:
		# Left without keeping the colour that was tried.
		Themes.trying = null
		_build()
	_layers_changed()


func _layers_changed() -> void:
	for l in _layers:
		l.visible = l == _layers[-1]
	var covered := not _layers.is_empty() and _layers[-1].covers
	_banner.visible = not covered
	if _layers.is_empty():
		_banner.linger()
	else:
		_banner.stop_video()
	_grid.visible = not covered
	_pad.writing = not _layers.is_empty() and _layers[-1] is SearchLayer
	_show_focus()


## `on_pick` gets the id of the row chosen; then the menu shows its rows again.
func _open_menu_of(title: String, fill: Callable, on_pick: Callable, show_tiles := false) -> void:
	var m := UchiiMenu.new(title, fill, show_tiles)
	m.picked.connect(func(id: String) -> void:
		on_pick.call(id)
		# After it, so that turning sounds on is heard and turning them off is not.
		_sound("pick")
		if m in _layers:
			m.refresh()
			_show_focus())
	_open(m)


func _open_menu() -> void:
	_open_menu_of("Uchii", func() -> Array: return [
		["search", "magnifying-glass", "Search", ""],
		["add", "squares-four", "Add a widget", ""],
		["arrange", "sort-ascending", "Sort games", ""],
		["quick", "sliders-horizontal", "Quick settings", ""],
		["settings", "gear-six", "Settings", ""],
		["quit", "sign-out", "Close Uchii", ""],
	], _menu_picked)


func _menu_picked(id: String) -> void:
	match id:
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
	_open_menu_of("Settings", func() -> Array: return [
		["theme", "palette", "Theme", Themes.ALL[Themes.current()].name],
		["sound", "speaker-high" if Prefs.read("sound/on") else "speaker-slash", "Sounds", _on_off("sound/on")],
		["controls", "game-controller", "Controls", ""],
		["artwork", "image", "Artwork", ""],
		["accounts", "key", "Accounts", ""],
		["scan", "arrows-clockwise", "Look for games again", ""],
	], _setting_picked)


func _setting_picked(id: String) -> void:
	match id:
		"theme": _open_menu_of(Themes.ALL[Themes.current()].name, _theme_rows, _theme_picked)
		"sound": Prefs.flip("sound/on")
		"controls": _open_controls()
		"artwork": _open_menu_of("Artwork", _artwork_rows, _artwork_picked)
		"accounts": _open_accounts()
		"scan":
			_drop_all()
			rescan()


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
				_grid.recolour()
				_banner.recolour())
			a.closed.connect(_build)
			_open(a)


func _open_controls() -> void:
	_open_menu_of("Controls", _control_rows, _control_picked)


func _control_rows() -> Array:
	var rows := [["swap_confirm", "swap", "Confirm with", "B, like Nintendo" if Prefs.read("controls/swap_confirm") else "A, like Xbox"]]
	if _buttons.is_here():
		rows.append(["own_menus", "squares-four", _buttons.buttons_name() + " in Uchii", "Uchii menus" if Prefs.read("controls/own_menus") else "Steam menus"])
		rows.append(["swap_legion", "arrows-left-right", "Swap them with View and Menu", _on_off("controls/swap_legion")])
		if ButtonMap.can_cover_games():
			rows.append(["own_in_games", "sliders-horizontal", "Quick settings button in games", "Uchii" if Prefs.read("controls/own_in_games") else "Steam"])
	return rows


func _control_picked(id: String) -> void:
	Prefs.flip("controls/" + id)
	if id == "swap_confirm":
		_build()
	else:
		_buttons.check()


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


func _open_accounts() -> void:
	var a := AccountsLayer.new({"steamgriddb": _sgdb.check, "retro": _retro.check})
	a.account_changed.connect(func(service: String) -> void:
		if service == "steamgriddb":
			for g in games:
				_art.forget(g)
			rescan()
		elif not Accounts.has("retro"):
			_retro.forget())
	_open(a)


## What else there is for the thing the player is on.
func _open_more() -> void:
	var s := _grid.spot()
	if s and s.kind == HomeLayout.WIDGET:
		_open_widget_menu(_widgets[s.n])
	elif s and s.kind == HomeLayout.GAME:
		var g := games[s.n]
		_open_menu_of(g.plain_title(), func() -> Array:
			var rows := [["play", "game-controller", "Play", ""]]
			if g.achievements > 0:
				rows.append(["achievements", "medal", "Achievements", "%d of %d" % [g.unlocked, g.achievements]])
			rows.append(["move", "arrows-out-cardinal", "Move", "Or hold " + Pad.glyph("accept")])
			rows.append(["artwork", "image", "Change artwork", "" if Accounts.has("steamgriddb") else "Needs a key"])
			return rows
		, _game_picked.bind(g))


func _game_picked(id: String, g: Game) -> void:
	match id:
		"play":
			_drop_all()
			_play()
		"move": _start_move(g.key())
		"achievements": _open(AchievementsLayer.new(g, SteamAchievements.of(g.steam_user, g.id), _art))
		"artwork":
			if not Accounts.has("steamgriddb"):
				_open_accounts()
				return
			var l := ArtworkLayer.new(g, _sgdb, _art)
			l.dressed.connect(func(changed: Game) -> void:
				_art.forget(changed)
				rescan())
			_open(l)


func _on_off(key: String) -> String:
	return "On" if Prefs.read(key) else "Off"


func _open_quick() -> void:
	var q := QuickPanel.new(_system, SystemStatus.battery(), _buttons.is_here())
	q.picked.connect(func(id: String) -> void:
		_sound("pick")
		_drop(q)
		_quick_picked(id))
	_open(q)


func _quick_picked(id: String) -> void:
	match id:
		"settings": _open_settings()
		"steam": _buttons.steam_menu(false)
		"steam_quick": _buttons.steam_menu(true)
		"sleep": _system.sleep()


func _open_search(text := "") -> void:
	var s := SearchLayer.new(games, _art, text)
	s.chosen.connect(func(g: Game) -> void:
		_drop(s)
		_grid.go(_grid.layout.find(HomeLayout.GAME, games.find(g)).rect.position)
		_sound("pick"))
	_open(s)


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
			["move", "arrows-out-cardinal", "Move", "Or hold " + Pad.glyph("accept")],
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


func _can_pick_up() -> bool:
	var s := _grid.spot() if _grid else null
	return state == HOME and _layers.is_empty() and s != null and s.kind != HomeLayout.SLOT


func _pick_up() -> void:
	_start_move(_grid.focus_key())
	_sound("pick")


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
