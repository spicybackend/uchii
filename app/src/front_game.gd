class_name FrontGame
extends Node
## Tells whether the emulated game that runs is what the player sees, or another
## game with that one behind it. Uchii is not told: Steam can go from one to the
## other without it. So this looks whose window is in front.
##
## As a node it goes on asking, for main.gd. That is only needed while two games
## may run.

## The answer, NO or YES. Not while nobody can tell.
signal told(answer: int)

enum { NO, YES, UNKNOWN }

## Seconds until the first look, as windows change places a moment after the
## focus does, and between all others.
const SOON := 1.0
const EVERY := 5.0

## The emulator's process, or 0.
var emulator := func() -> int: return 0
## Our own panel can be in front, and that says nothing.
var may := func() -> bool: return true
var _timer := Timer.new()
## Counts, so that an answer from before the last stop is not heard.
var _turn := 0


func _init() -> void:
	_timer.one_shot = true
	_timer.timeout.connect(_ask)
	add_child(_timer)


func begin() -> void:
	_turn += 1
	_timer.start(SOON)


func stop() -> void:
	_turn += 1
	_timer.stop()


func is_asking() -> bool:
	return not _timer.is_stopped()


func _ask() -> void:
	_timer.start(EVERY)
	if may.call():
		WorkerThreadPool.add_task(FrontGame._look.bind(get_instance_id(), _turn, emulator.call()))


## On a worker. Uchii may have been closed meanwhile.
static func _look(id: int, turn: int, pid: int) -> void:
	_hand.call_deferred(id, turn, now(pid))


static func _hand(id: int, turn: int, answer: int) -> void:
	var f := instance_from_id(id) as FrontGame
	if f and f._turn == turn and answer != UNKNOWN and f.may.call():
		f.told.emit(answer)


# ---- one look, for a worker


## Whether the emulator with this process is in front now. `its_window`: on Windows
## whether it has that one instead, as another can come to the front meanwhile.
static func now(pid: int, its_window := "") -> int:
	if pid <= 0:
		return NO
	if WindowsHelper.is_here():
		return from_helper(WindowsHelper.run(["front", str(pid)] + ([its_window] if its_window != "" else [])))
	return compare(window(), pid)


## What the program beside Uchii says on Windows.
static func from_helper(said: String) -> int:
	return YES if said.begins_with("yes") else NO if said.begins_with("no") else UNKNOWN


## `front` as `window` gives it.
static func compare(front: Dictionary, pid: int) -> int:
	if pid <= 0:
		return NO
	if front.is_empty():
		return UNKNOWN
	return YES if EmulatorRun.is_part_of(front.pid, pid) else NO


## The window in front on Linux, as GameCloser.in_front gives it, or nothing when
## that is not known. On a desktop one that is not X11's is not.
static func window() -> Dictionary:
	if ButtonMap.can_cover_games():
		var front := GameCloser.in_front(GameCloser._run("xprop", ["-display", ":0", "-root"]))
		# Not every system has xprop, and without an answer a game has no rows.
		return front if not front.is_empty() else GameCloser.in_front(XWindows.said(GameCloser.PROPS, ":0"))
	var pid := XWindows.active()
	if pid < 0:
		# A program in a Flatpak writes a number there that only counts inside,
		# so this is the second choice.
		var at := GameCloser._run("xprop", ["-root", "_NET_ACTIVE_WINDOW"]).get_slice("#", 1).strip_edges().get_slice(",", 0)
		pid = GameCloser._run("xprop", ["-id", at, "_NET_WM_PID"]).get_slice("=", 1).strip_edges().to_int() if at.begins_with("0x") and at != "0x0" else 0
	return {"app": 0, "pid": pid, "display": OS.get_environment("DISPLAY")} if pid > 1 else {}
