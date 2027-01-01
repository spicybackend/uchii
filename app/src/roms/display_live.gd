class_name DisplayLive
extends RefCounted
## The picture of the game that runs: what it has now, and how it gets to what
## the player wants. Emulators only have keys that go one step on, and most say
## nothing about where they are. So a worker goes step by step from what we
## know to what is wanted last, however fast the player presses.
##
## PCSX2 writes each step in its log, also those the player makes with a
## keyboard or in its menu. There we read what it has instead of counting.

## How often a step is tried that did not arrive.
const TRIES := 3
## What PCSX2 writes for each.
const LOG := {"resolution": "OSD [UpscaleMultiplierChanged]", "effect": "OSD [CycleTVShader]", "shape": "OSD [CycleAspectRatio]", "flicker": "OSD [CycleInterlaceMode]"}
## It takes all from its settings then, but for the shape.
const ANEW := "Applying settings"
const PIPE := {"up": "A", "down": "B", "shape": "X"}

var choice := ""
var id := ""
var game: Game
var _dir := ""
var _pid := 0
var _since := int(Time.get_unix_time_from_system())
var _door := ""
## `{ option: value }`, null when nobody knows any more.
var _now := {}
var _want := {}
var _base := {}
var _live: Array = []
var _out: Array = []
var _why := ""
var _lock := Mutex.new()
var _works := false
var _ended := false
## The log of PCSX2 as far as it was read, what counts in it, and what was there
## at first.
var _read_to := 0
var _lines: Array[String] = []
var _first := {}
## On Windows keys only reach what is in front. So they wait for the panel to go.
var waits_for_panel := WindowsEmulators.is_here()
var _panel_is_open := false
## For checks: gets a step instead of the emulator, and says if it arrived.
var hands := Callable()


## `s` is what the game was started with.
static func of(s: EmulatorSetup.Start, pid: int, door: String) -> DisplayLive:
	var l := DisplayLive.new()
	l.choice = s.choice
	l.id = Emulators.program_of(s.choice)
	l.game = s.game
	l._dir = s.dir
	l._pid = pid
	l._door = door
	for o in DisplayOptions.of(s.choice):
		l._base[o.id] = DisplayFiles.base(s.choice, o, s.dir)
		l._now[o.id] = s.display.get(o.id, l._base[o.id])
	l._live = s.live.duplicate()
	if l.id == "retroarch":
		if door != "" and not door.begins_with(InGame.BY_KEYS):
			l._live = ["effect"]
		if s.border != "":
			l._out = ["shape", "pixels"]
			l._why = "The border around this game sets its shape and size. Without a border you can choose them here."
		elif s.game.system in ["nds", "n3ds"]:
			# Two screens in one picture: another shape would only squash them.
			l._out = ["shape"]
	if l.id == "melonds" and l._now.large == "0":
		# Its key only goes from one large screen to the other.
		l._live.erase("large")
	l._first = l._now.duplicate()
	l._want = l._now.duplicate()
	return l


## Some cores draw in another way than RetroArch does by itself, which is only
## known once they run, and then the other kind of effect is needed.
func start_effect() -> void:
	if id == "retroarch" and "effect" in _live and str(_now.get("effect", "")) != "" and choice.trim_prefix("ra:") in ["mupen64plus_next", "parallel_n64", "mednafen_psx_hw", "flycast", "yabasanshiro", "azahar", "melondsds"]:
		var door := _door
		var file := DisplayFiles.effect_file(_dir, _now.effect, not DisplayFiles.new_drivers(_dir))
		WorkerThreadPool.add_task(func() -> void: InGame.tell(door, "SET_SHADER " + file))


## Empty where there is no page.
func about() -> Dictionary:
	if DisplayOptions.of(choice).is_empty() or _own_settings():
		return {}
	var c := DisplayChoice.for_game(choice, game)
	_lock.lock()
	if not _works:
		_look()
	c.base = _base.duplicate()
	c.now = _now.duplicate()
	c.live = _live.filter(func(o: String) -> bool: return _now.get(o) != null)
	_lock.unlock()
	c.out = _out
	c.why = _why
	return c.to_words()


## What the player set for this one disc in PCSX2 counts for more than all of
## ours, and the page would show what is not there.
func _own_settings() -> bool:
	if id != "pcsx2":
		return false
	var disc := Pcsx2State.disc(0)
	if disc == "":
		return false
	var file := "%s/data/PCSX2/gamesettings/%s.ini" % [_dir, disc.replace(" (", "_").trim_suffix(")")]
	return DisplayOptions.of(id).any(func(o: Dictionary) -> bool: return EmulatorFiles.read(file, o.at[0], o.at[1]) != null)


## The page changed something. All it has is in `d`, see DisplayChoice.take.
func change(d: Dictionary) -> void:
	var c := DisplayChoice.for_game(choice, game)
	c.take(d)
	c.save(game)
	_lock.lock()
	c.base = _base
	for o in DisplayOptions.of(choice):
		if o.id in _live and _now.get(o.id) != null:
			_want[o.id] = c.value(o.id)
	_lock.unlock()
	_go()


func panel(is_open: bool) -> void:
	_panel_is_open = is_open
	_go()


func end() -> void:
	_lock.lock()
	_ended = true
	_lock.unlock()


func is_busy() -> bool:
	_lock.lock()
	var yes := _works
	_lock.unlock()
	return yes


func _go() -> void:
	_lock.lock()
	var due := not _works and not _ended and not (waits_for_panel and _panel_is_open) and _due() != ""
	_works = _works or due
	_lock.unlock()
	if due:
		WorkerThreadPool.add_task(_work_for.bind([self]))


## Keeps us alive while a worker is at it, see GamePause._work_for.
static func _work_for(one: Array) -> void:
	one[0]._work()
	one.clear()


## The next option that is not as it should be.
func _due() -> String:
	for o: String in _live:
		if _want.get(o) == null or _now.get(o) == null or _want[o] == _now[o]:
			continue
		if id == "retroarch" or DisplayKeys.step(id, o, _now[o], _want[o]) != "":
			return o
	return ""


func _work() -> void:
	while true:
		_lock.lock()
		_look()
		var o := _due() if not _ended and not (waits_for_panel and _panel_is_open) else ""
		if o == "":
			_works = false
			_lock.unlock()
			return
		var from: String = _now[o]
		var to: String = _want[o]
		_lock.unlock()
		var got: Variant = _set_effect(to) if id == "retroarch" else _step(o, from, to)
		_lock.lock()
		_now[o] = got
		if got == null:
			print("display: lost count of ", o)
		_lock.unlock()
		if got != null and id in ["melonds", "azahar"]:
			DisplayFiles.also(choice, DisplayOptions.one(choice, o), got, _dir)


## What it has after that, or null when nobody can say.
func _step(o: String, from: String, to: String) -> Variant:
	var which := DisplayKeys.step(id, o, from, to)
	for i in TRIES:
		if not _press(which):
			OS.delay_msec(200)
			continue
		if id != "pcsx2":
			return DisplayKeys.after(id, o, from, which)
		# It is written a moment later, and only when it was heard.
		for n in 20:
			OS.delay_msec(50)
			_lock.lock()
			var had := _lines.size()
			_look()
			var is_new := _lines.slice(had).any(func(l: String) -> bool: return l.contains(LOG[o]))
			var value: Variant = _now[o]
			_lock.unlock()
			if is_new:
				return value
	# No step was heard, so it is where it was, but no key helps.
	_lock.lock()
	_live.erase(o)
	_lock.unlock()
	return from


func _press(which: String) -> bool:
	if hands.is_valid():
		return hands.call(which)
	if id == "dolphin" and not WindowsEmulators.is_here():
		var pipe := _dir + "/user/Pipes/" + DisplayKeys.PIPE
		var good := InGame.tell(pipe, "PRESS " + PIPE[which])
		OS.delay_msec(80)
		good = InGame.tell(pipe, "RELEASE " + PIPE[which]) and good
		OS.delay_msec(80)
		return good
	var key: int = DisplayKeys.KEYS[id][which]
	if WindowsHelper.is_here():
		return InGame.press(_pid, [key])
	var pid := _pid
	var good := XWindows.hand(key, func(p: int) -> bool: return EmulatorRun.is_part_of(p, pid))
	# So that two presses are two.
	OS.delay_msec(100)
	return good


func _set_effect(to: String) -> Variant:
	if hands.is_valid():
		return to if hands.call(to) else null
	if not DisplayFiles.bring_effects(_dir):
		return null
	# It takes the one that fits the way it draws, and leaves out the other.
	for new: bool in [false, true] if to != "" else [false]:
		if not InGame.tell(_door, "SET_SHADER " + (DisplayFiles.effect_file(_dir, to, new) if to != "" else "")):
			return null
	return to


# ---- what PCSX2 says


## Reads on in its log. With the lock.
func _look() -> void:
	if id != "pcsx2":
		return
	var file := _dir + "/data/PCSX2/logs/emulog.txt"
	var f := FileAccess.open(file, FileAccess.READ) if FileAccess.file_exists(file) else null
	# One from the time before says nothing.
	if f == null or FileAccess.get_modified_time(file) < _since:
		return
	if f.get_length() < _read_to:
		_read_to = 0
		_lines.clear()
	f.seek(_read_to)
	var bytes := f.get_buffer(f.get_length() - _read_to)
	# Only whole lines.
	var end_ := bytes.rfind(10) + 1
	_read_to += end_
	for line in bytes.slice(0, end_).get_string_from_utf8().split("\n", false):
		if line.contains(ANEW) or LOG.values().any(func(w: String) -> bool: return line.contains(w)):
			_lines.append(line)
	var in_file := {}
	for o in DisplayOptions.of(id):
		in_file[o.id] = DisplayFiles.read(id, o, _dir)
	var said := replay(_lines, _first, in_file)
	for o: String in said:
		_now[o] = said[o]


## What it has after these lines. `first`: at the start. `in_file`: in its
## settings, as they are by now.
static func replay(lines: Array[String], first: Dictionary, in_file: Dictionary) -> Dictionary:
	var out := first.duplicate()
	var number := RegEx.create_from_string("([0-9]+(?:\\.[0-9]+)?)x")
	for line in lines:
		if line.contains(ANEW):
			for o: String in ["resolution", "effect", "flicker"]:
				out[o] = in_file.get(o, out[o])
			if in_file.get("shape", first.shape) != first.shape:
				out.shape = in_file.shape
		for o: String in LOG:
			if not line.contains(LOG[o]):
				continue
			if o == "resolution":
				# Without a number it is back at what the console had, or it draws
				# in a way that has no resolution.
				var n := number.search(line.substr(line.find(LOG[o]) + LOG[o].length()))
				var was: float = str(out[o]).to_float() if out[o] != null else 0.0
				out[o] = n.get_string(1).trim_suffix(".0") if n else "1" if was > 0.0 and was <= 2.0 else null
			elif out[o] != null and out[o] in DisplayKeys.ROUND["pcsx2 " + o]:
				out[o] = DisplayKeys.after("pcsx2", o, out[o], o)
			else:
				out[o] = null
	return out
