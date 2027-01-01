class_name EmulatorRun
## Starts and ends emulators. A command is always a list of
## arguments, never a line for a shell.

## Emulators without a handler of their own ignore the wish to end when SDL
## takes it for them.
const ENDS_WELL := {"SDL_NO_SIGNAL_HANDLERS": "1"}
const NEEDS_THAT: Array[String] = ["melonds", "azahar"]
## In milliseconds, for each of the two gentle steps.
const LONGEST := 30000
## What stands around an emulator and is not it.
const AROUND: Array[String] = ["bwrap", "flatpak", "env", "sh", "prlimit"]


## Cemu's menu has the same few pixels on every screen, too small to touch on a
## sharp one. This makes only the words larger, and not the game.
static func menu_size(id: String, tall: int) -> PackedStringArray:
	return PackedStringArray(["GDK_DPI_SCALE=%.2f" % minf(tall / 800.0, 3)]) if id == "cemu" and tall > 800 else PackedStringArray()


## The command for `choice`, which has to be in `installed`.
static func command(choice: String, installed: Dictionary, s: EmulatorSetup.Start) -> PackedStringArray:
	var id := Emulators.program_of(choice)
	var how: Dictionary = installed[id]
	if WindowsEmulators.is_here():
		return _on_windows(id, how.at, s)
	var c := PackedStringArray(Launcher.CLEAN)
	var is_box: bool = how.kind == "flatpak"
	if not Emulators.ALL.has(id):
		var own := OwnEmulators.arguments(OwnEmulators.of(id).command, s.rom)
		return c + (PackedStringArray(["flatpak", "run", "--filesystem=%s:ro" % s.rom.get_base_dir(), how.at]) if is_box else PackedStringArray([how.at])) + own
	if not Emulators.uses_ours(id):
		var plain := _plain(id, s)
		var larger := menu_size(id, s.tall)
		if is_box:
			return c + PackedStringArray(["flatpak", "run", "--filesystem=%s:ro" % s.rom.get_base_dir()]) + PackedStringArray(Array(larger).map(func(one: String) -> String: return "--env=" + one)) + PackedStringArray([how.at]) + plain
		return c + larger + PackedStringArray([how.at]) + plain
	s.is_flatpak = is_box
	var args := EmulatorSetup.arguments(id, s)
	var env := PackedStringArray()
	for pair: Array in [["XDG_CONFIG_HOME", "config"], ["XDG_DATA_HOME", "data"], ["XDG_CACHE_HOME", "cache"]]:
		env.append("%s=%s/%s" % [pair[0], s.dir, pair[1]])
	env.append_array(menu_size(id, s.tall))
	if id in NEEDS_THAT:
		for k: String in ENDS_WELL:
			env.append(k + "=" + ENDS_WELL[k])
	if not is_box:
		# Steam follows X11 windows only.
		return c + PackedStringArray(["-u", "WAYLAND_DISPLAY"]) + env + PackedStringArray([how.at]) + args
	c.append_array(["flatpak", "run", "--filesystem=" + s.dir, "--filesystem=" + s.saves])
	for dir in _seen(s):
		c.append("--filesystem=%s:ro" % dir)
	# Azahar would put a file for Discord in the player's own applications.
	c.append_array(["--nofilesystem=xdg-data/applications", "--nosocket=wayland", "--nosocket=fallback-x11", "--socket=x11", "--command=env", how.at])
	# Flatpak sets these folders itself, after everything on its own command
	# line, so they are set again inside.
	return c + env + EmulatorSetup.program_in_flatpak(id) + args


## Windows has no sandbox to pass and nothing of Steam to take out.
static func _on_windows(id: String, program: String, s: EmulatorSetup.Start) -> PackedStringArray:
	s.rom = s.rom.replace("/", "\\")
	var c := PackedStringArray([program.replace("/", "\\")])
	if not Emulators.ALL.has(id):
		return c + OwnEmulators.arguments(OwnEmulators.of(id).command, s.rom)
	return c + (EmulatorSetup.arguments(id, s) if Emulators.uses_ours(id) else _plain(id, s))


## The folders a sandboxed emulator has to read: the game's and those of the
## BIOS files, which our links lead to.
static func _seen(s: EmulatorSetup.Start) -> Array[String]:
	var out: Array[String] = [s.rom if DirAccess.dir_exists_absolute(s.rom) else s.rom.get_base_dir()]
	if s.rom.get_extension().to_lower() == "rpx" and out[0].get_file() == "code":
		# The rest of a loose Wii U game is beside that folder.
		out[0] = out[0].get_base_dir()
	for path: String in s.bios.values():
		var dir := path.get_base_dir()
		if dir not in out:
			out.append(dir)
	return out


## With the player's own settings: only the game and full screen.
static func _plain(id: String, s: EmulatorSetup.Start) -> PackedStringArray:
	match id:
		"retroarch": return PackedStringArray(["--fullscreen", "-L", s.core, s.rom])
		"ppsspp": return PackedStringArray(["--fullscreen", "--pause-menu-exit", s.rom])
		"pcsx2": return PackedStringArray(["-fullscreen", "-batch", "-nogui", "--", s.rom])
		"dolphin": return PackedStringArray(["-b", "-C", "Dolphin.Display.Fullscreen=True", "-e", s.rom])
		"cemu": return PackedStringArray(["-f", "-g", s.rom])
	return PackedStringArray(["-f", s.rom])


# ---- ending


## Ends an emulator so that it can save: first its window is closed, as the
## player would do it, then it is asked to end, and only when it still runs
## after that it is stopped for good. Takes a while: call it from a worker.
## Returns what it took: "closed", "asked" or "stopped". While `writes` says that
## it still saves something, it gets more time, but never more than LONGEST.
static func end(pid: int, seconds := 6.0, writes := Callable()) -> String:
	if WindowsEmulators.is_here():
		WindowsEmulators.close(pid)
		if ends_within(pid, seconds, writes):
			return "closed"
		WindowsEmulators.close(pid, true)
		return "stopped"
	if XWindows.close(inside(pid)) > 0 and ends_within(pid, seconds, writes):
		return "closed"
	ask(pid)
	if ends_within(pid, seconds, writes):
		return "asked"
	stop(pid)
	return "stopped"


## The process we started may be Flatpak's sandbox. Ending that would leave
## the emulator behind, so only what runs inside is asked.
static func inside(pid: int) -> Array:
	var all := family(pid)
	var out := all.keys().filter(func(p: int) -> bool: return all[p] not in AROUND)
	return out if not out.is_empty() else all.keys()


static func ask(pid: int) -> void:
	_signal("TERM", inside(pid))


## At once, whatever it does.
static func stop(pid: int) -> void:
	if WindowsEmulators.is_here():
		WindowsEmulators.close(pid, true)
	else:
		_signal("KILL", family(pid).keys())


static func ends_within(pid: int, seconds: float, writes: Callable) -> bool:
	var start := Time.get_ticks_msec()
	var until := start + int(seconds * 1000)
	while OS.is_process_running(pid):
		if Time.get_ticks_msec() > until:
			if not writes.is_valid() or until - start > LONGEST or not writes.call():
				return false
			until += 1000
		OS.delay_msec(100)
	return true


static func _signal(which: String, pids: Array) -> void:
	if not pids.is_empty():
		OS.execute("kill", PackedStringArray(["-" + which]) + PackedStringArray(pids.map(func(p: int) -> String: return str(p))))


## Whether `pid` is this process or one that it started.
static func is_part_of(pid: int, top: int, proc := "/proc") -> bool:
	while pid > 1 and pid != top:
		var f := FileAccess.open("%s/%d/stat" % [proc, pid], FileAccess.READ)
		if f == null:
			return false
		var line := f.get_line()
		pid = int(line.substr(line.rfind(")") + 2).get_slice(" ", 1))
	return pid == top and top > 1


## `{ pid: name }` of a process and all it started.
static func family(pid: int, proc := "/proc") -> Dictionary:
	var children := {}
	var names := {}
	for d in DirAccess.get_directories_at(proc):
		if not d.is_valid_int():
			continue
		var f := FileAccess.open(proc + "/" + d + "/stat", FileAccess.READ)
		if f == null:
			continue
		var line := f.get_line()
		# The name stands between brackets and can hold anything.
		var close := line.rfind(")")
		names[int(d)] = line.substr(line.find("(") + 1, close - line.find("(") - 1)
		var parent := int(line.substr(close + 2).get_slice(" ", 1))
		children[parent] = children.get(parent, []) + [int(d)]
	var out := {}
	var todo := [pid]
	while not todo.is_empty():
		var p: int = todo.pop_back()
		if names.has(p) and not out.has(p):
			out[p] = names[p]
			todo.append_array(children.get(p, []))
	return out
