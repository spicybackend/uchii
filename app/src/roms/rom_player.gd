class_name RomPlayer
extends Node
## Starts one ROM game, watches it until it ends, and notes how long it was
## played.

## What to show while it gets ready.
signal says(text: String)
## It could not start. `text` is for the player.
signal failed(text: String)
## `before` said no.
signal held
## It still writes on a memory card and goes on running.
signal still_saves
## The emulator has ended.
signal ended
## Uchii ends it now, and it saves first.
signal closing(g: Game)
## An emulator has ended, in whatever way, and all is written. Comes before
## `ended` or `failed`. `choice` is what ran it, as in Emulators. `files`:
## `{ how, state, picture, saves }`, see KeptState.finish; `how` can be "hung"
## too. `state` is only there when it is new, `saves` whenever the game has some.
## With `late` in it that was an earlier time, which Uchii did not see end.
signal kept(g: Game, choice: String, files: Dictionary)
## It has ended to start again: at the player's place, or from the beginning.
signal again(g: Game)

## Shorter than this and it never got to the game.
const TOO_SHORT := 4000

var library: RomLibrary
## The game being started or played, or null.
var game: Game
var _choice := ""
var _pid := 0
## Since it started, without sleep.
var _played := PlayClock.new()
## How much of that something else was in front, in milliseconds, and since when it
## is now, or -1.
var _behind := 0
var _behind_since := -1
## When that was, by a clock that also counts sleep, see RetroSession.uptime.
var _up := 0.0
var _fetch: CoreDownload
var _stopping := false
## How it was ended, see EmulatorRun.end, or "" while that goes on.
var _how := ""
## It was told to save when it ends.
var _keeps := false
## The state PCSX2 was started with, or "".
var _with := ""
## Its files are looked at. That happens on a worker, and once.
var _settling := false
var _started := 0
var _caught_up := false
## It fetches or draws something first. There is no emulator yet.
var _preparing := false
## Counts, so that one that was called off starts nothing.
var _drawing := 0
var _border := ""
## Asked at each start, see Shortcuts.chosen.
var shortcuts := func() -> Dictionary: return Shortcuts.chosen(false)
## Asked before each start, and may take a moment: see RommSaves.before. False
## when the game must not start now.
var before := func(_g: Game, _how: String) -> bool: return true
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
## The picture of the game that runs, or null, see DisplayLive.
var _display: DisplayLive
## Stops it under the quick settings, or null, see GamePause.
var _pause: GamePause
## What comes after it has ended, see `again`: "again", "restart" or "".
var _then := ""
## The slot for states the player chose, and the one RetroArch is at.
var _slot := 0
var _ra_slot := 0
var _watch := Timer.new()


func _ready() -> void:
	_watch.wait_time = 0.5
	_watch.timeout.connect(_look)
	add_child(_watch)
	if not WindowsEmulators.is_here():
		WorkerThreadPool.add_task(GamePause.settle)


func _exit_tree() -> void:
	if _pause:
		# The game may go on without Uchii.
		_pause.let_go()
		_pause.wait()


## Whether an emulator that Uchii started is running.
func is_running() -> bool:
	return _pid > 0


## Its process, or 0.
func process_id() -> int:
	return _pid


## Whether it was told to end, and may still save.
func is_ending() -> bool:
	return _stopping


## Whether it still gets ready. That can take minutes the first time.
func is_preparing() -> bool:
	return _preparing


## Another game is in front of it, or not any more. That is no time it is played.
func behind(on: bool) -> void:
	if on == (_behind_since >= 0) or (on and not is_running()):
		return
	if not on:
		_behind += _played.look() - _behind_since
	_behind_since = _played.look() if on else -1


## Seconds since the last one started.
func lasted() -> float:
	return RetroSession.uptime() - _up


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
	_then = ""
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
	_drawing += 1
	var turn := _drawing
	# First what is still here from the last time, so that it is compared with
	# what a server has and does not replace it afterwards.
	var last := KeptState.take_left(_choice, game, KeptState.is_possible(_choice))
	if not last.is_empty():
		kept.emit(game, last.with, last)
	var may: bool = await before.call(game, _choice)
	if turn != _drawing:
		return
	if not may:
		_preparing = false
		held.emit()
		return
	says.emit("Starting in " + emulator())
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


func _launch(with_state := true) -> void:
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
	s.choice = _choice
	if Emulators.uses_ours(id):
		s.display = DisplayChoice.for_game(_choice, game).applied()
	if _border != "":
		# It has a place for the game of its own.
		s.display.erase("shape")
		s.display.erase("pixels")
	keys = Shortcuts.here(shortcuts.call(), _choice)
	s.hold = keys.with
	s.states = Shortcuts.states(keys)
	s.fast = keys.fast
	_loaded = false
	s.speed = FastSpeed.chosen()
	s.pauses = Prefs.read(GamePause.PREF)
	if ButtonMap.can_cover_games():
		s.tall = DisplayServer.screen_get_size(get_window().current_screen).y
	if _choice.begins_with("ra:"):
		s.core = RetroArchSetup.find_core(_choice.trim_prefix("ra:"), library.installed.retroarch.kind == "flatpak")
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		s.pad_guid = Input.get_joy_guid(pads[0])
		s.pad = EmulatorSetup.pad_name(Input.get_joy_name(pads[0]), s.pad_guid)
	InGame.tidy(game)
	_keeps = KeptState.is_possible(_choice)
	_how = ""
	_started = int(Time.get_unix_time_from_system())
	s.keeps = _keeps
	var last := KeptState.begin(_choice, game, _keeps)
	if not last.is_empty():
		kept.emit(game, last.with, last)
	_with = KeptStart.to_start(_choice, game) if _choice == Pcsx2State.ID and with_state else ""
	s.state = _with
	if _with != "":
		says.emit("Going back to where you saved")
		print("starting at a state")
	s.slot = KeptStart.slot(_choice, game)
	if s.slot >= 0:
		says.emit("Going back to where you saved")
		print("starting at slot %d" % s.slot)
	RomResume.settle()
	var c := EmulatorRun.command(_choice, library.installed, s)
	if s.problem != "":
		KeptState.never_ran(game)
		_fail(s.problem)
		return
	_fast = false
	_slot = InGame.first_slot(_choice, game)
	_ra_slot = maxi(0, s.slot)
	_door = InGame.door(s.dir) if id == "retroarch" and Emulators.uses_ours(id) and OS.get_name() == "Linux" else ""
	c = InGame.through(_door, c, s.dir + InGame.ANSWERS if s.pauses else "")
	_pid = maxi(0, OS.create_process(c[0], c.slice(1)))
	if id == "retroarch" and Emulators.uses_ours(id) and WindowsHelper.is_here() and _pid > 0:
		_door = InGame.BY_KEYS + str(_pid)
	_played.start()
	_behind = 0
	_behind_since = -1
	_up = RetroSession.uptime()
	print("%s started, process %d" % [emulator(), _pid])
	if _pid == 0:
		KeptState.never_ran(game)
		_fail("%s could not be started." % emulator())
	else:
		KeptState.is_run_by(game, _pid)
		_watch.start()
		if Emulators.uses_ours(id):
			_display = DisplayLive.of(s, _pid, _door)
			_display.start_effect()
			_pause = GamePause.of(s, _pid, _display.is_busy)


## Only the files for this emulator's systems: it needs to see no others.
func needed_bios(id: String) -> Dictionary:
	var systems: Array = EmulatorSetup.SYSTEMS.get(id, [])
	var out := {}
	for e in library.known:
		if library.bios.has(e.md5) and (e.system in systems or (id == "retroarch" and e.system != "ps2")):
			out[e.md5] = library.bios[e.md5]
	return out


func _fail(text: String) -> void:
	RomResume.settle()
	_preparing = false
	_pid = 0
	failed.emit(text)


func _look() -> void:
	_played.look()
	# Until its files are in place it counts as running, or the same game could
	# start again without them.
	if _pause:
		_pause.trim()
	if _pid <= 0 or _settling or OS.is_process_running(_pid) or (_stopping and _how == ""):
		return
	_watch.stop()
	_settling = true
	var code := OS.get_process_exit_code(_pid)
	var well := code == 0 and _how != "stopped"
	if _with != "" and not _stopping and Pcsx2State.did_not_load(_played.look(), code):
		_without_state()
		return
	WorkerThreadPool.add_task(_settle.bind(get_instance_id(), game, _choice, _started, _keeps, well, _how == "stopped"))


## PCSX2 could not go on at that state, most likely as it is a newer version
## now. The player gets into the game all the same.
func _without_state() -> void:
	print("PCSX2 did not take the state")
	if _with == KeptState.again(game):
		# The last place is still there.
		KeptState.forget_again(game)
		_pid = 0
		_settling = false
		_launch()
		return
	KeptState.forget(game, true)
	_pid = 0
	_settling = false
	kept.emit(game, _choice, {"how": "refused", "state": "", "picture": "", "saves": PackedStringArray(), "dropped": false})
	_launch(false)


## Not with the player itself: Uchii may be gone when it is done.
static func _settle(id: int, g: Game, choice: String, started: int, keeps: bool, well: bool, hung: bool) -> void:
	var files := KeptState.finish(choice, g, started, keeps, well)
	if hung and keeps and files.how in ["", "broken"] and not files.dropped:
		files.how = "hung"
	_hand_over.call_deferred(id, files)


static func _hand_over(id: int, files: Dictionary) -> void:
	var p := instance_from_id(id) as RomPlayer
	if p:
		p._over(files)


func _over(files: Dictionary) -> void:
	_settling = false
	_pid = 0
	_forget_display()
	_forget_pause()
	behind(false)
	var took := _played.look()
	print("kept: %s" % (files.how if files.how != "" else "nothing new"))
	kept.emit(game, _choice, files)
	print("%s has ended after %d s" % [emulator(), took / 1000])
	@warning_ignore("integer_division")
	library.plays.add(game, (took - _behind) / 1000, int(Time.get_unix_time_from_system()))
	library.plays.dress([game] as Array[Game])
	if took < TOO_SHORT and not _stopping:
		var why := "It needs a BIOS file, and Uchii did not find one." if library.state_of(game.system)[0] == "bios" else "The file may be damaged, or the emulator has a problem with it."
		_fail("%s closed again right away. %s" % [emulator(), why])
	else:
		ended.emit()
		if _then == "restart":
			RomResume.anew = game.key()
			again.emit(game)
		elif _then == "again" and files.how == "kept":
			RomResume.once = game.key()
			again.emit(game)


## Whether the game can end and go on at the same place with other settings.
func can_come_back() -> bool:
	return promise() != "no" and (game.system not in RomResume.LEFT_OUT or not _choice.begins_with("ra:"))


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
	if "restart" not in out.rows:
		# Uchii can do that for any of them, see `do`.
		out.rows.insert(out.rows.find("menu") if "menu" in out.rows else out.rows.size(), "restart")
	out.closing = promise()
	out.again = can_come_back()
	var picture := _display.about() if _display else {}
	if not picture.is_empty():
		out.display = picture
	out.advice = InGame.advice([] if KeptState.is_possible(_choice) else out.rows, Emulators.program_of(_choice))
	return out


## Saving or loading goes on: another one now could get mixed up with it.
func is_busy() -> bool:
	return _busy


## RetroArch reads nothing we say as long as the first button is held.
func hears_later() -> bool:
	return Emulators.program_of(_choice) == "retroarch"


## Saves or loads in the slot of the quick settings, without them.
func by_button(what: String) -> void:
	if is_ours() and not _busy and not _stopping:
		do(what, -1, true)


## The player may look at something else, or play another game. A key would go
## there, and a state would be loaded in a game nobody sees.
func is_in_front() -> bool:
	return FrontGame.now(_pid) == FrontGame.YES


## What closing the game now does for it, see KeptState.promise.
func promise() -> String:
	return KeptState.promise(_choice, game) if is_running() and _keeps else "no"


## Looks after games that ended while Uchii was gone, as when Steam ended both.
## Once, when it is known which games there are.
func catch_up() -> void:
	if _caught_up:
		return
	_caught_up = true
	var open := KeptState.all_left_open()
	for g in library.roms if not open.is_empty() else ([] as Array[Game]):
		if g.key() in open and not (is_running() and g.key() == game.key()) and not KeptState.still_runs(g):
			var last := KeptState.finish_late(g)
			kept.emit(g, last.with, last)


## One of those, in this slot.
func do(what: String, slot: int, by_buttons := false) -> void:
	if what in ["save_close", "again"]:
		var is_again := what == "again" and can_come_back()
		_then = "again" if is_again else ""
		quit_game(KeptState.AGAIN if is_again else KeptState.SAVE)
		return
	var id := Emulators.program_of(_choice)
	if what == "restart" and is_running() and not _stopping and not (id == "retroarch" and is_ours()):
		# Only RetroArch has a command for it. The others end and start again.
		quit_game(KeptState.DROP)
		_then = what
		return
	var is_closed := slot == InGame.CLOSED
	if slot >= 0 and not is_closed:
		_slot = slot
	var how: Variant = InGame.ALL.get(id, {}).get(what)
	if how == null or not is_running():
		if is_running() and _door != "" and _slot != _ra_slot:
			WorkerThreadPool.add_task(_go_to_slot.bind(_pause, _door, _ra_slot, _slot))
			_ra_slot = _slot
		return
	print("%s: %s %d" % [emulator(), what, _slot])
	if what == "fast":
		_fast = not _fast
	var door := _door
	var pid := _pid
	var from := _ra_slot
	var to := _slot
	var of := game
	var choice := _choice
	var is_empty := not is_closed and id == "retroarch" and what == "load" and InGame.saved_at(id, game, to) == 0
	var by_keys := door.begins_with(InGame.BY_KEYS)
	if id == "retroarch" and what in ["save", "load"] and (by_keys or not is_empty) and not is_closed:
		_ra_slot = to
	_busy = _busy or what in ["save", "load"]
	var since := _started
	var had := _loaded
	var pause := _pause
	_loaded = (had or (what == "load" and InGame.saved_at(id, game, to) != 0)) and what != "undo"
	WorkerThreadPool.add_task(func() -> void:
		if pause:
			pause.wait()
		if by_buttons and not is_in_front():
			print("the game is not in front")
			set_deferred("_ra_slot", from)
			set_deferred("_loaded", had)
			set_deferred("_busy", false)
			return
		if what == "save" and id != "retroarch":
			StateBefore.keep(InGame.state_file(id, of, to))
		if how is Array:
			# The game is in front again only a moment after the panel has gone.
			OS.delay_msec(0 if by_buttons else 250)
			var last := Pcsx2State.last_slot() if id == Pcsx2State.ID else []
			# Keeping the old state took a moment. On Windows the helper looks.
			if by_buttons and not WindowsHelper.is_here() and not is_in_front():
				print("the game is not in front any more")
				set_deferred("_loaded", had)
			elif not InGame.press(pid, InGame.keys(id, what, to)):
				print("no key could be pressed")
			elif id == Pcsx2State.ID and what == "save" and not Pcsx2State.note_slot(of, last, since):
				print("PCSX2 did not save")
		elif door == "":
			pass
		elif is_empty and not by_keys:
			InGame.tell(door, "SHOW_MSG Slot %d is empty" % to)
		elif what == "save":
			var had_saved := RomResume.save_of(of)
			var at := InGame.save_in(door, of, from, to)
			if at == -2:
				print("RetroArch did not save")
			else:
				var saved := RomResume.save_of(of)
				if by_keys and saved != had_saved:
					# The game saved around then, and nobody knows whether the
					# state has that. Going back to it could lose it.
					RomResume.forget(of)
				else:
					RomResume.note(choice, of, to, saved)
				set_deferred("_ra_slot", at)
		elif what == "load" and is_closed:
			InGame.load_closed(door, of, from)
		elif what == "load":
			InGame.load_from(door, of, from, to)
		elif not InGame.tell(door, how):
			print("RetroArch did not hear it")
		if what in ["save", "load"]:
			set_deferred("_busy", false))


static func _go_to_slot(pause: GamePause, door: String, from: int, to: int) -> void:
	if pause:
		pause.wait()
	InGame.go_to(door, from, to)


func _forget_pause() -> void:
	if _pause:
		_pause.let_go()
	_pause = null


func _forget_display() -> void:
	if _display:
		_display.end()
	_display = null


## The page about the picture was opened, or something was changed there.
func change_display(d: Dictionary) -> void:
	if _pause and not _stopping:
		_pause.page(not d.has(GamePause.LEFT))
	if d.has(GamePause.LEFT):
		return
	if not Prefs.read(DisplayKeys.OPENED):
		# From now on emulators start with keys for it.
		Prefs.write(DisplayKeys.OPENED, true)
	if _display and not d.is_empty():
		_display.change(d)


func panel_shown(on: bool) -> void:
	if _display:
		_display.panel(on)
	# One that ends has to run for that.
	if _pause and not (on and _stopping):
		_pause.panel(on)


## Ends the game that runs, gently, so that saves are written. Returns at
## once; `ended` follows when it is gone. Does nothing when nothing runs, and
## stops a download for a game that has not started.
##
## `choice` is what the player wants done with their place: KeptState.SAVE, DROP,
## AGAIN or "" when there was nobody to ask. Then it is saved as well.
func quit_game(choice := "") -> void:
	RomResume.settle()
	_drawing += 1
	_preparing = false
	if _fetch:
		_fetch.queue_free()
		_fetch = null
	if is_running() and not _stopping:
		_stopping = true
		_forget_display()
		if _pause:
			_pause.let_go()
		var pid := _pid
		if choice != "" and _keeps:
			KeptState.choose(game, choice)
		if promise() != "no" and choice != KeptState.DROP:
			closing.emit(game)
		var writes := KeptState.is_written.bind(game) if _keeps else Callable()
		WorkerThreadPool.add_task(_end.bind(get_instance_id(), pid, writes, _keeps and _choice == Pcsx2State.ID, _pause))


static func _end(id: int, pid: int, writes: Callable, is_pcsx2 := false, pause: GamePause = null) -> void:
	if pause:
		pause.wait()
	# Saving or loading may hold the slots for a moment, see InGame. They have
	# to be back before the game ends, as Uchii may end right after it.
	for i in 60:
		var it := instance_from_id(id) as RomPlayer
		if it == null or not it._busy:
			break
		OS.delay_msec(100)
	var how := Pcsx2End.end(pid) if is_pcsx2 else EmulatorRun.end(pid, 6.0, writes)
	print("the emulator was ", how)
	_note_end.call_deferred(id, how)


static func _note_end(id: int, how: String) -> void:
	var p := instance_from_id(id) as RomPlayer
	if p and how == "busy":
		p._stopping = false
		p._then = ""
		KeptState.choose(p.game, "")
		p.still_saves.emit()
	elif p:
		p._how = how
		p._look()
