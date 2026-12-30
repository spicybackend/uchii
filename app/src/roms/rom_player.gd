class_name RomPlayer
extends Node
## Starts one ROM game, watches it until it ends, and notes how long it was
## played.

## What to show while it gets ready.
signal says(text: String)
## It could not start. `text` is for the player.
signal failed(text: String)
## The emulator has ended.
signal ended

## Shorter than this and it never got to the game.
const TOO_SHORT := 4000

var library: RomLibrary
## The game being started or played, or null.
var game: Game
var _choice := ""
var _pid := 0
var _since := 0
var _fetch: CoreDownload
var _stopping := false
## It fetches or draws something first. There is no emulator yet.
var _preparing := false
## Counts, so that one that was called off starts nothing.
var _drawing := 0
var _border := ""
## Asked at each start, see Shortcuts.chosen.
var shortcuts := func() -> Dictionary: return Shortcuts.chosen(false)
## Where RetroArch hears us, see InGame, or "".
var _door := ""
## Those of the game that runs: the emulator knows only what it was then.
var keys := {}
## A state is being saved or loaded.
var _busy := false
## One was loaded, so there is something to undo.
var _loaded := false
## The game runs faster than it should.
var _fast := false
## The slot for states the player chose, and the one RetroArch is at.
var _slot := 0
var _ra_slot := 0
var _watch := Timer.new()


func _ready() -> void:
	_watch.wait_time = 0.5
	_watch.timeout.connect(_look)
	add_child(_watch)


## Whether an emulator that Uchii started is running.
func is_running() -> bool:
	return _pid > 0


## Whether it still gets ready. That can take minutes the first time.
func is_preparing() -> bool:
	return _preparing


func emulator() -> String:
	return Emulators.name_of(_choice)


## The usual way to start `g`, or "" when nothing here can.
static func choice_for(g: Game, lib: RomLibrary) -> String:
	var c := Emulators.choice_for(g, lib.installed)
	# Beetle Saturn needs a BIOS file, YabaSanshiro does without.
	if c == "ra:mednafen_saturn" and Emulators.uses_ours("retroarch") and Bios.status("saturn", lib.known, lib.bios)[1].begins_with("Some"):
		return "ra:yabasanshiro"
	return c


func start(g: Game) -> void:
	game = g
	_choice = choice_for(g, library)
	_stopping = false
	_preparing = true
	if not (FileAccess.file_exists(g.path) or DirAccess.dir_exists_absolute(g.path)):
		_fail("Its file is not here now. Is the card or drive plugged in?")
		return
	if _choice == "":
		_fail("There is no emulator for it yet.")
		return
	says.emit("Starting in " + emulator())
	if _choice.begins_with("ra:"):
		var core := _choice.trim_prefix("ra:")
		if RetroArchSetup.find_core(core, library.installed.retroarch.kind == "flatpak") == "":
			says.emit("Fetching %s, only this once" % Emulators.CORES[core])
			_fetch = CoreDownload.new(core)
			_fetch.done.connect(_fetched)
			add_child(_fetch)
			return
	_draw_border()


func _process(_delta: float) -> void:
	if _fetch and _fetch.progress() >= 0.0:
		says.emit("Fetching %s, only this once: %d%%" % [Emulators.CORES[_fetch.core], int(_fetch.progress() * 100)])


func _fetched(problem: String) -> void:
	_fetch.queue_free()
	_fetch = null
	if problem != "":
		_fail(problem)
	else:
		says.emit("Starting in " + emulator())
		_draw_border()


## The first time a border takes a moment: a big picture has to be made.
func _draw_border() -> void:
	_border = ""
	if not Borders.is_for(_choice) or Borders.chosen(game.system, game.key()) == Borders.NONE:
		_launch()
		return
	_drawing += 1
	var at := _drawing
	var dir := ProjectSettings.globalize_path("user://emulators/retroarch")
	var id := Borders.chosen(game.system, game.key())
	var system := game.system
	var size := DisplayServer.screen_get_size(get_window().current_screen)
	WorkerThreadPool.add_task(func() -> void: _have_border.call_deferred(at, Borders.ready(dir, id, system, size)))


func _have_border(at: int, file: String) -> void:
	if at == _drawing:
		_border = file
		_launch()


func _launch() -> void:
	_preparing = false
	var id := Emulators.program_of(_choice)
	if Emulators.ALL.has(id) and not Prefs.read("emulators/settings").has(id):
		# Settled now: an emulator opened by hand later must not change where
		# the saves of a game are.
		Emulators.use_ours(id, Emulators.uses_ours(id))
	var s := EmulatorSetup.Start.new()
	s.game = game
	s.rom = RomPlaces.real(game.path)
	s.dir = ProjectSettings.globalize_path("user://emulators/" + id)
	s.saves = ProjectSettings.globalize_path("user://saves")
	DirAccess.make_dir_recursive_absolute(s.dir)
	DirAccess.make_dir_recursive_absolute(s.saves)
	s.known = library.known
	s.bios = needed_bios(id)
	s.border = _border
	keys = Shortcuts.here(shortcuts.call(), _choice)
	s.hold = keys.with
	s.fast = keys.fast
	_loaded = false
	s.speed = FastSpeed.chosen()
	if _choice.begins_with("ra:"):
		s.core = RetroArchSetup.find_core(_choice.trim_prefix("ra:"), library.installed.retroarch.kind == "flatpak")
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		s.pad_guid = Input.get_joy_guid(pads[0])
		s.pad = EmulatorSetup.pad_name(Input.get_joy_name(pads[0]), s.pad_guid)
	InGame.tidy(game)
	s.slot = RomResume.slot_for(_choice, game)
	if s.slot >= 0:
		says.emit("Going back to where you saved")
		print("starting at slot %d" % s.slot)
	var c := EmulatorRun.command(_choice, library.installed, s)
	_fast = false
	_slot = InGame.first_slot(_choice, game)
	_ra_slot = maxi(0, s.slot)
	_door = InGame.door(s.dir) if id == "retroarch" and Emulators.uses_ours(id) and OS.get_name() == "Linux" else ""
	c = InGame.through(_door, c)
	_pid = maxi(0, OS.create_process(c[0], c.slice(1)))
	_since = Time.get_ticks_msec()
	print("%s started, process %d" % [emulator(), _pid])
	if _pid == 0:
		_fail("%s could not be started." % emulator())
	else:
		_watch.start()


## Only the files for this emulator's systems: it needs to see no others.
func needed_bios(id: String) -> Dictionary:
	var systems: Array = EmulatorSetup.SYSTEMS.get(id, [])
	var out := {}
	for e in library.known:
		if library.bios.has(e.md5) and (e.system in systems or (id == "retroarch" and e.system != "ps2")):
			out[e.md5] = library.bios[e.md5]
	return out


func _fail(text: String) -> void:
	_preparing = false
	_pid = 0
	failed.emit(text)


func _look() -> void:
	if _pid <= 0 or OS.is_process_running(_pid):
		return
	_watch.stop()
	_pid = 0
	var took := Time.get_ticks_msec() - _since
	print("%s has ended after %d s" % [emulator(), took / 1000])
	@warning_ignore("integer_division")
	library.plays.add(game, took / 1000, int(Time.get_unix_time_from_system()))
	library.plays.dress([game] as Array[Game])
	if took < TOO_SHORT and not _stopping:
		var why := "It needs a BIOS file, and Uchii did not find one." if library.state_of(game.system)[0] == "bios" else "The file may be damaged, or the emulator has a problem with it."
		_fail("%s closed again right away. %s" % [emulator(), why])
	else:
		ended.emit()


## Whether the emulator runs with Uchii's settings.
func is_ours() -> bool:
	return is_running() and Emulators.uses_ours(Emulators.program_of(_choice))


## In this one RT does it without the other button.
func fast_alone() -> bool:
	return Emulators.program_of(_choice) == "melonds"


## What the quick settings can do to the game now, see InGame.about.
func about() -> Dictionary:
	if not is_running():
		return {"rows": []}
	var out := InGame.about(_choice, game, _fast, _slot)
	if not _loaded:
		out.rows.erase("undo")
	return out


## Saving or loading goes on: another one now could get mixed up with it.
func is_busy() -> bool:
	return _busy


## RetroArch reads nothing we say as long as the first button is held.
func hears_later() -> bool:
	return Emulators.program_of(_choice) == "retroarch"


## Saves or loads in the slot of the quick settings, without them.
func by_button(what: String) -> void:
	if is_ours() and not _busy:
		do(what, -1, true)


## In a window of its own the player may look at something else, and a key would
## go there. In Game Mode there is only the game.
func _is_in_front() -> bool:
	var front := XWindows.front()
	return front == -1 or EmulatorRun.is_part_of(front, _pid) or (front == 0 and ButtonMap.can_cover_games())


## One of those, in this slot.
func do(what: String, slot: int, by_buttons := false) -> void:
	var id := Emulators.program_of(_choice)
	if slot >= 0:
		_slot = slot
	var how: Variant = InGame.ALL.get(id, {}).get(what)
	if how == null or not is_running():
		if is_running() and _door != "" and _slot != _ra_slot:
			WorkerThreadPool.add_task(InGame.go_to.bind(_door, _ra_slot, _slot))
			_ra_slot = _slot
		return
	print("%s: %s %d" % [emulator(), what, _slot])
	if what == "fast":
		_fast = not _fast
	var door := _door
	var from := _ra_slot
	var to := _slot
	var of := game
	var choice := _choice
	var is_empty := id == "retroarch" and what == "load" and InGame.saved_at(id, game, to) == 0
	if id == "retroarch" and what in ["save", "load"] and not is_empty:
		_ra_slot = to
	_busy = _busy or what in ["save", "load"]
	var had := _loaded
	_loaded = (had or (what == "load" and InGame.saved_at(id, game, to) != 0)) and what != "undo"
	WorkerThreadPool.add_task(func() -> void:
		if by_buttons and not _is_in_front():
			print("the game is not in front")
			set_deferred("_ra_slot", from)
			set_deferred("_loaded", had)
			set_deferred("_busy", false)
			return
		if what == "save":
			StateBefore.keep(InGame.state_file(id, of, to))
		if how is Array:
			# The game is in front again only a moment after the panel has gone.
			OS.delay_msec(0 if by_buttons else 250)
			if not XWindows.press(InGame.keys(id, what, to)):
				print("no key could be pressed")
		elif door == "":
			pass
		elif is_empty:
			InGame.tell(door, "SHOW_MSG Slot %d is empty" % to)
		elif what == "save":
			var at := InGame.save_in(door, of, from, to)
			if at == -2:
				print("RetroArch did not save")
			else:
				RomResume.note(choice, of, to)
				set_deferred("_ra_slot", at)
		elif what == "load":
			InGame.load_from(door, from, to)
		elif not InGame.tell(door, how):
			print("RetroArch did not hear it")
		if what in ["save", "load"]:
			set_deferred("_busy", false))


## Ends the game that runs, gently, so that saves are written. Returns at
## once; `ended` follows when it is gone. Does nothing when nothing runs, and
## stops a download for a game that has not started.
func quit_game() -> void:
	_drawing += 1
	_preparing = false
	if _fetch:
		_fetch.queue_free()
		_fetch = null
	if is_running() and not _stopping:
		_stopping = true
		var pid := _pid
		WorkerThreadPool.add_task(func() -> void: print("the emulator was ", EmulatorRun.end(pid)))
