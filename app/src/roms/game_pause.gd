class_name GamePause
extends RefCounted
## Stops an emulated game while the quick settings are over it, if the player
## wants that. Uchii presses the emulator's own key for it, and only when it
## knows how the game stands, see PauseSigns: one the player stopped stays so.
##
## A worker goes from how it is to how it should be, however fast the panel
## opens and closes. What the player picks waits for it, see `wait`.
##
## On Windows a key only reaches what is in front, which is our panel. There
## each emulator stops and goes on by itself, see PauseKeys, and this only waits
## until the game is in front again.
##
## Should Uchii die meanwhile, a small watcher outside its process tree sets the
## game going again. Without that watcher nothing is stopped.

const PREF := "roms/pause"
## What we stopped, `{ id, dir, pid, since }`. There as long as it is.
const NOTE := "user://paused.json"
const UNIT := "uchii-go-on"
const WORD := "--go-on"
## How the panel says that its page about the picture was left.
const LEFT := "left"
## In milliseconds. Some only say it after half a second.
const PATIENCE := 2500
const LONGEST := 15000
const TRIES := 4
## Places on a keyboard, see InGame: Space, Insert, F8 and F4.
const KEYS := {"pcsx2": 65, "melonds": 118, "ppsspp": 74, "azahar": 70}
const PIPE_BUTTON := "Y"

var _r := {}
var _signs: PauseSigns
var _is_open := false
var _is_on_page := false
## How it is after the last step, and whether we stopped it.
var _done := false
var _ours := false
var _works := false
var _lock := Mutex.new()
## The page about the picture still sends keys.
var _is_busy := func() -> bool: return false
## On Windows: when the panel closed, until somebody waited for that.
var _closed := false
## For checks: instead of the emulator and the watcher.
var hands := Callable()
var watcher := Callable()


## null when this emulator cannot. `s` is what the game was started with.
static func of(s: EmulatorSetup.Start, pid: int, busy := func() -> bool: return false) -> GamePause:
	if not s.pauses or pid <= 0:
		return null
	var p := GamePause.new()
	p._r = {"id": Emulators.program_of(s.choice), "dir": s.dir, "pid": pid, "since": int(Time.get_unix_time_from_system())}
	p._signs = PauseSigns.of(p._r)
	p._is_busy = busy
	return p


## The panel opens, or it is gone.
func panel(is_open: bool) -> void:
	_lock.lock()
	_closed = _is_open and not is_open
	_is_open = is_open and Prefs.read(PREF)
	_is_on_page = false
	_lock.unlock()
	_go()


## On the page about the picture the player looks at what changes, so the game
## goes on there.
func page(is_open: bool) -> void:
	_lock.lock()
	_is_on_page = is_open
	_lock.unlock()
	_go()


## Whatever the panel does: the game is about to end.
func let_go() -> void:
	panel(false)


## For a worker: returns when the game goes on, so that what the player picked
## is done to a game that runs.
func wait() -> void:
	if WindowsEmulators.is_here():
		_wait_for_front()
		return
	var until := Time.get_ticks_msec() + LONGEST
	while _has_to_do() and Time.get_ticks_msec() < until:
		OS.delay_msec(10)


func _wait_for_front() -> void:
	_lock.lock()
	var due := _closed
	_closed = false
	_lock.unlock()
	var until := Time.get_ticks_msec() + PATIENCE
	while due and Time.get_ticks_msec() < until:
		if WindowsHelper.run(["front", str(_r.pid)]).begins_with("yes"):
			OS.delay_msec(200)
			return
		OS.delay_msec(50)


func _wants() -> bool:
	return _is_open and not _is_on_page


func _has_to_do() -> bool:
	_lock.lock()
	var yes := _works or _wants() != _done
	_lock.unlock()
	return yes


func _go() -> void:
	if WindowsEmulators.is_here():
		return
	_lock.lock()
	var due := not _works and _wants() != _done
	_works = _works or due
	_lock.unlock()
	if due:
		WorkerThreadPool.add_task(_work_for.bind([self]))


## The game can end and be forgotten while a worker is at it, and a method given
## to one does not keep its object alive. The list does, until it is empty: what
## a worker was given is never let go of.
static func _work_for(one: Array) -> void:
	one[0]._work()
	one.clear()


func _work() -> void:
	while true:
		_lock.lock()
		var want := _wants()
		if want == _done:
			_works = false
			_lock.unlock()
			return
		_lock.unlock()
		if want:
			_stop()
		else:
			_go_on()
		_lock.lock()
		_done = want
		_lock.unlock()


func _stop() -> void:
	var until := Time.get_ticks_msec() + PATIENCE
	while _is_busy.is_valid() and _is_busy.call() and Time.get_ticks_msec() < until:
		OS.delay_msec(50)
	if _ours:
		# It could not be set going last time.
		return
	if not (watcher.call() if watcher.is_valid() else is_watched()):
		print("pause: nobody could set it going again, so it goes on")
		return
	if _signs.read() != PauseSigns.GOES:
		return
	if not SafeFile.write_text(NOTE, JSON.stringify(_r)):
		return
	_ours = true
	_press()
	# If it does not stop, as in hardcore mode, that is all right. It may still
	# do so later, so how it is counts when the panel closes.
	print("pause: %s" % ("stopped" if _signs.becomes(PauseSigns.STANDS, PATIENCE) else "it goes on"))


func _go_on() -> void:
	if _ours and bring_back(_r, _signs, _press):
		_ours = false
		DirAccess.remove_absolute(NOTE)
		print("pause: goes on")


func _press() -> void:
	if hands.is_valid():
		hands.call()
	else:
		press(_r)


## RetroArch's file for its answers must not grow without end when a core writes
## there too.
func trim() -> void:
	var file := str(_r.dir) + InGame.ANSWERS
	if _r.id == "retroarch" and not _has_to_do() and FileAccess.file_exists(file) and FileAccess.get_size(file) > 1 << 20:
		FileAccess.open(file, FileAccess.WRITE)


# ---- also without a player


## Sets a game going that stands still. False when it still does.
static func bring_back(r: Dictionary, signs: PauseSigns, presses: Callable) -> bool:
	for i in TRIES:
		var now := signs.read()
		var until := Time.get_ticks_msec() + LONGEST
		# RetroArch hears nothing while the first button of a shortcut is held.
		while now == PauseSigns.UNKNOWN and _is_there(r) and Time.get_ticks_msec() < until:
			OS.delay_msec(100)
			now = signs.read()
		if now == PauseSigns.GOES or not _is_there(r):
			return true
		if now == PauseSigns.STANDS:
			presses.call()
			if signs.becomes(PauseSigns.GOES, PATIENCE):
				return true
	print("pause: it could not be set going")
	return false


static func _is_there(r: Dictionary) -> bool:
	return DirAccess.dir_exists_absolute("/proc/%d" % int(r.get("pid", 0)))


static func press(r: Dictionary) -> void:
	match str(r.id):
		"retroarch": InGame.tell(r.dir + InGame.DOOR, "PAUSE_TOGGLE")
		"dolphin":
			# Let go first: Uchii may have ended while it was down.
			for word: String in ["RELEASE ", "PRESS ", "RELEASE "]:
				InGame.tell("%s/user/Pipes/%s" % [r.dir, DisplayKeys.PIPE], word + PIPE_BUTTON)
				OS.delay_msec(80)
		_:
			var pid := int(r.pid)
			XWindows.hand(KEYS[r.id], func(p: int) -> bool: return EmulatorRun.is_part_of(p, pid))


## For what an Uchii that died has left behind. Two may look at once, the watcher
## and the next Uchii, and only the one that gets the note does it.
static func settle() -> void:
	var mine := "%s.%d" % [NOTE, OS.get_process_id()]
	if not FileAccess.file_exists(NOTE) or DirAccess.rename_absolute(NOTE, mine) != OK:
		return
	var r: Variant = StoreFiles.parse(StoreFiles.whole(mine))
	if r is Dictionary and r.has_all(["id", "dir", "pid"]) and r.id in PauseKeys.HERE:
		print("pause: %s was left standing" % r.id)
		bring_back(r, PauseSigns.of(r), press.bind(r))
	DirAccess.remove_absolute(mine)


## Waits for the end of the Uchii with the number in $0.
const SCRIPT := "tail --pid=$0 -f /dev/null; [ -e \"$1\" ] && exec \"$2\" --headless --log-file \"$3\" -- " + WORD


## True when the watcher is there. It is started when it is needed first, and
## ends with Uchii. Steam ends all that Uchii started, so it is not one of those.
static func is_watched() -> bool:
	var unit := "%s-%d" % [UNIT, OS.get_process_id()]
	if _is_active(unit):
		return true
	var c := PackedStringArray(["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "systemd-run", "--user", "--quiet", "--collect", "--unit=" + unit])
	for name_: String in ["HOME", "PATH", "XDG_DATA_HOME", "DISPLAY", "XAUTHORITY"]:
		if OS.has_environment(name_):
			c.append("--setenv=%s=%s" % [name_, OS.get_environment(name_)])
	c.append_array(["sh", "-c", SCRIPT, str(OS.get_process_id()), ProjectSettings.globalize_path(NOTE), OS.get_executable_path(), ProjectSettings.globalize_path("user://logs/go_on.log")])
	return OS.execute("env", PackedStringArray(Array(c).map(ButtonMap.for_shell))) == 0 and _is_active(unit)


static func _is_active(unit: String) -> bool:
	var out := []
	return OS.execute("env", ["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "systemctl", "--user", "is-active", unit], out) == 0 and out[0].strip_edges() == "active"
