class_name GameCloser
## Ends the game in front, whatever started it. gamescope tells which window
## that is and whose. The game is asked first, as if its window was closed, so
## that it can save. What is still there after that is made to end.
##
## Steam and Heroic themselves are left alone: they still have saves to sync.

const STEAM_APP := 769
## Seconds for the game to end by itself, and then after each firmer step.
const PATIENCE := 6.0
const GRACE := 4.0


## Tells a window that it was closed, like the cross in its corner does.
## xdotool and wmctrl ask the window manager for that, and gamescope is none.
const ASK := """
import ctypes, sys
x = ctypes.CDLL('libX11.so.6')
L = ctypes.c_long
class Message(ctypes.Structure):
    _fields_ = [('type', ctypes.c_int), ('serial', L), ('sent', ctypes.c_int), ('display', ctypes.c_void_p), ('window', L), ('kind', L), ('format', ctypes.c_int), ('data', L * 5), ('rest', L * 24)]
x.XOpenDisplay.restype = ctypes.c_void_p
x.XInternAtom.restype = L
x.XInternAtom.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int]
x.XSendEvent.argtypes = [ctypes.c_void_p, L, ctypes.c_int, L, ctypes.c_void_p]
x.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]
d = x.XOpenDisplay(None)
if not d:
    sys.exit(1)
w = int(sys.argv[1])
m = Message(type=33, window=w, kind=x.XInternAtom(d, b'WM_PROTOCOLS', 0), format=32)
m.data[0] = x.XInternAtom(d, b'WM_DELETE_WINDOW', 0)
x.XSendEvent(d, w, 0, 0, ctypes.byref(m))
x.XSync(d, 0)
"""


## The window gamescope shows: `{window, app, pid, display}`, or nothing.
## `props` is what `xprop -root` says.
static func in_front(props: String) -> Dictionary:
	var window := _numbers(props, "GAMESCOPE_FOCUSED_WINDOW")
	var all := _numbers(props, "GAMESCOPE_FOCUSABLE_WINDOWS")
	if window.is_empty():
		return {}
	for i in range(0, all.size() - 2, 3):
		if all[i] == window[0] and all[i + 2] > 1:
			return {"window": all[i], "app": all[i + 1], "pid": all[i + 2], "display": _text(_numbers(props, "GAMESCOPE_FOCUS_DISPLAY"))}
	return {}


static func _numbers(props: String, name_: String) -> Array[int]:
	var out: Array[int] = []
	for line in props.split("\n"):
		if line.begins_with(name_ + "("):
			for n in line.get_slice("=", 1).split(",", false):
				out.append(n.strip_edges().to_int())
	return out


## Text that is packed into numbers, four letters in each.
static func _text(numbers: Array[int]) -> String:
	var out := ""
	for n in numbers:
		for shift in [0, 8, 16, 24]:
			var letter: int = (n >> shift) & 0xFF
			if letter == 0:
				return out
			out += char(letter)
	return out


## Every process of the game that has `pid`. `all`: parent and command of each
## process by its id. `heroic_name` gives the game Heroic started a process for.
static func belonging(pid: int, all: Dictionary, me: int, heroic_name: Callable) -> Array[int]:
	var out: Array[int] = []
	var above_me := _above(me, all)
	if not all.has(pid) or pid == me or pid in above_me:
		return out
	var game: String = heroic_name.call(pid)
	if game != "":
		# Not by family: some of Wine's processes have no parent in the game.
		for p: int in all:
			if p != me and p not in above_me and heroic_name.call(p) == game:
				out.append(p)
		return out
	var top := pid
	for p in _above(pid, all):
		if p == me:
			break
		if all[p].command.contains("reaper SteamLaunch AppId="):
			# Steam's own helper round each game. It ends with the last of them.
			for q: int in all:
				if q != p and p in _above(q, all) and q != me and q not in above_me:
					out.append(q)
			return out
		if me in _above(p, all):
			top = p
	for q: int in all:
		if q == top or top in _above(q, all):
			out.append(q)
	return out


static func _above(pid: int, all: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var p: int = all[pid].parent if all.has(pid) else 0
	while p > 1 and all.has(p) and p not in out:
		out.append(p)
		p = all[p].parent
	return out


## Takes seconds: not for the main thread.
static func close() -> void:
	var front := in_front(_run("xprop", ["-display", ":0", "-root"]))
	var me := OS.get_process_id()
	if front.is_empty() or front.app == STEAM_APP or front.pid == me:
		print("close: no game in front")
		return
	var all := _processes()
	var game := belonging(front.pid, all, me, _heroic_name)
	if game.is_empty():
		print("close: process %d is not a game" % front.pid)
		return
	print("close: app %d, %d processes" % [front.app, game.size()])
	_run("python3", ["-c", ButtonMap.for_shell(ASK), str(front.window)], front.display)
	if not _gone([front.pid] as Array[int], PATIENCE):
		print("close: it did not end when asked")
	elif _gone(game, GRACE):
		print("close: ended by itself")
		return
	for signal_: String in ["TERM", "KILL"]:
		var left := _alive(game)
		_run("kill", ["-" + signal_] + left.map(func(p: int) -> String: return str(p)))
		if _gone(game, GRACE):
			print("close: ended with %s" % signal_)
			return
	print("close: still there: %s" % [_alive(game)])


static func _processes() -> Dictionary:
	var out := {}
	for line in _run("ps", ["-eww", "-o", "pid=,ppid=,args="]).split("\n"):
		var part := line.strip_edges().split(" ", false, 2)
		if part.size() == 3:
			out[part[0].to_int()] = {"parent": part[1].to_int(), "command": part[2]}
	return out


static func _heroic_name(pid: int) -> String:
	var f := FileAccess.open("/proc/%d/environ" % pid, FileAccess.READ)
	if f == null:
		return ""
	const KEY := "HEROIC_APP_NAME="
	for part in _split(f.get_buffer(1 << 18)):
		if part.begins_with(KEY):
			return part.trim_prefix(KEY)
	return ""


static func _split(b: PackedByteArray) -> PackedStringArray:
	for i in b.size():
		if b[i] == 0:
			b[i] = 10
	return b.get_string_from_utf8().split("\n", false)


static func _alive(pids: Array[int]) -> Array[int]:
	return pids.filter(func(p: int) -> bool:
		var f := FileAccess.open("/proc/%d/stat" % p, FileAccess.READ)
		return f != null and not is_over(f.get_buffer(4096).get_string_from_utf8()))


## A program that ended stays listed until the one that started it takes note.
static func is_over(stat: String) -> bool:
	return stat == "" or stat.substr(stat.rfind(")") + 2, 1) in ["Z", "X"]


static func _gone(pids: Array[int], seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while not _alive(pids).is_empty():
		if Time.get_ticks_msec() > end:
			return false
		OS.delay_msec(100)
	return true


## Without what Steam puts into the programs it starts.
static func _run(program: String, arguments: Array, display := "") -> String:
	var c: Array = ["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH"]
	if display != "":
		c.append("DISPLAY=" + display)
	var out := []
	if OS.execute("env", PackedStringArray(c + [program] + arguments), out) != 0:
		print("close: %s did not work" % program)
	return out[0] if not out.is_empty() else ""
