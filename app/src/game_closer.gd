class_name GameCloser
## Ends the game in front, whatever started it. gamescope tells which window
## that is and whose. The game is asked first, as if its window was closed, so
## that it can save. What is still there after that is made to end.
##
## Steam, Heroic and Epic's launcher themselves are left alone: they still have
## saves to sync.

const STEAM_APP := 769
## Seconds for the game to end by itself, and then after each firmer step.
const PATIENCE := 6.0
const GRACE := 4.0


## What `in_front` needs to know.
const PROPS := ["GAMESCOPE_FOCUSED_WINDOW", "GAMESCOPE_FOCUSABLE_WINDOWS", "GAMESCOPE_FOCUS_DISPLAY"]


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
## process by its id. `game_of` gives the game a process was started for, by
## Heroic or Epic's launcher.
static func belonging(pid: int, all: Dictionary, me: int, game_of: Callable) -> Array[int]:
	var out: Array[int] = []
	var above_me := _above(me, all)
	if not all.has(pid) or pid == me or pid in above_me or _is_epic(all[pid].command):
		return out
	var game: String = game_of.call(pid)
	if game != "":
		# Not by family: some of Wine's processes have no parent in the game.
		for p: int in all:
			if p != me and p not in above_me and game_of.call(p) == game:
				out.append(p)
		return out
	var top := pid
	for p in _above(pid, all):
		if p == me or _is_epic(all[p].command):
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


## Epic's launcher, which stays when its game ends.
static func _is_epic(command: String) -> bool:
	return command.get_slice(" ", 0).get_file() == "EpicGamesLauncher"


static func _above(pid: int, all: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var p: int = all[pid].parent if all.has(pid) else 0
	while p > 1 and all.has(p) and p not in out:
		out.append(p)
		p = all[p].parent
	return out


## On Windows: the window that was in front when our panel opened.
static var window := ""
## What it is then for the desktop, which nobody can close.
const DESKTOP := "0"
## What that window is called, for the question, or "". Nothing checks there that
## it is a game, so the player has to know what would end.
static var title := ""
## The same on Linux, as `in_front` gives it, or nothing when it is unknown.
static var _front := {}
## All of it as it was when the player confirmed. Another panel can open before
## the closing begins, and names something else.
static var _ends := {}


## Whether the emulator was what is in front then, see FrontGame.
static var emulator := FrontGame.NO
## What Close game does to the emulator, as the panel said: its process, or 0 when
## the window in front is meant, and what becomes of the player's place, see
## RomPlayer.quit_game.
static var closes := {"pid": 0, "choice": ""}


## Before our panel is there. `pid`: the emulator that runs, or 0.
static func note_front(pid := 0) -> void:
	if WindowsHelper.is_here():
		# The same window that Close game would end.
		emulator = FrontGame.now(pid, window)
		return
	_front = FrontGame.window()
	emulator = FrontGame.compare(_front, pid)


## The player wants it closed. Comes before another panel may open.
static func confirm() -> void:
	_ends = {"window": window, "front": _front, "emulator": closes}


## On a desktop anything can be in front, so only what is surely a game: one
## that Uchii, Steam, Heroic or Epic's launcher started.
static func is_game(pid: int, all: Dictionary, me: int, game_of: Callable) -> bool:
	var above := _above(pid, all)
	return game_of.call(pid) != "" or me in above or above.any(func(p: int) -> bool: return all[p].command.contains("reaper SteamLaunch AppId="))


## Ends what `confirm` was about, and nothing if that is gone.
## Takes seconds: not for the main thread.
static func close() -> void:
	if WindowsHelper.is_here():
		print("close: ", WindowsHelper.run(["close", _ends.get("window", "0")]).strip_edges())
		return
	var me := OS.get_process_id()
	var is_desktop := not ButtonMap.can_cover_games()
	var front: Dictionary = _ends.get("front", {})
	if front.is_empty() or front.app == STEAM_APP or front.pid == me:
		print("close: no game in front")
		return
	var all := _processes()
	var game: Array[int] = []
	if not is_desktop or is_game(front.pid, all, me, _game_of):
		game = belonging(front.pid, all, me, _game_of)
	if game.is_empty():
		print("close: process %d is gone, or not a game" % front.pid)
		return
	print("close: app %d, %d processes" % [front.app, game.size()])
	XWindows.close([front.pid], front.display)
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


static func _game_of(pid: int) -> String:
	var f := FileAccess.open("/proc/%d/environ" % pid, FileAccess.READ)
	if f == null:
		return ""
	return game_in(split(f.get_buffer(1 << 18)))


## Heroic names the game in what it passes on. Epic's launcher does not, but
## gives each game a Windows folder of its own.
static func game_in(environment: PackedStringArray) -> String:
	const KEY := "HEROIC_APP_NAME="
	const FOLDER := "/com.epicgames.eglv2/compat/compatdata/"
	for part in environment:
		if part.begins_with(KEY):
			return part.trim_prefix(KEY)
	for part in environment:
		if part.contains(FOLDER) and part.get_slice("=", 0) in ["WINEPREFIX", "STEAM_COMPAT_DATA_PATH"]:
			return part.get_slice(FOLDER, 1).get_slice("/", 0)
	return ""


## What stands in /proc has a zero after each part.
static func split(b: PackedByteArray) -> PackedStringArray:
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
static func _run(program: String, arguments: Array) -> String:
	var c: Array = ["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH"]
	var out := []
	if OS.execute("env", PackedStringArray(c + [program] + arguments), out) != 0:
		print("close: %s did not work" % program)
	return out[0] if not out.is_empty() else ""
