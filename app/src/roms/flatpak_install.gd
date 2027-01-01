class_name FlatpakInstall
extends Node
## Installs an emulator from Flathub for this player only, which needs no
## password. One at a time; it goes on while the menus are closed.

## A size came in, or the installing moved on.
signal changed
## `problem` is "" when it worked. Not sent after cancel().
signal done(id: String, problem: String)

const NO_ROOM := "There is not enough free space for it."
const HOME_PAGE := "https://dl.flathub.org/repo/flathub.flatpakrepo"
## The words it prints are read, so they have to be English.
const FLATPAK: Array[String] = ["env", "-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "LC_ALL=C.UTF-8", "flatpak"]

const UNITS := {"bytes": 1.0, "kB": 1e3, "MB": 1e6, "GB": 1e9}

## The Flatpak being installed, or "".
var id := ""
## 0 to 1.
var progress := 0.0
## `{ id: true }` of what got here since the last look for emulators. Until that
## look is through they still seem to be missing.
var came := {}

## `{ id: text }`, "" when it could not be looked up.
var _sizes := {}
var _asking := {}
var _parts: Array[float] = []
var _pid := 0
var _out: FileAccess
var _err: FileAccess
var _said := ""
## 1 or 0 once it is known.
static var _possible := -1


func _init() -> void:
	# The first to hear of it, before anybody asks.
	done.connect(func(what: String, problem: String) -> void:
		if problem == "":
			came[what] = true)


func _ready() -> void:
	set_process(false)


static func is_possible() -> bool:
	if _possible < 0:
		_possible = int(WingetInstall._is_here() if WindowsEmulators.is_here() else OS.get_name() == "Linux" and Launcher._on_path("flatpak"))
	return _possible == 1


## The one for this computer.
static func for_here() -> FlatpakInstall:
	return WingetInstall.new() if WindowsEmulators.is_here() else FlatpakInstall.new()


## The size to download as text, asked for when it is not known yet.
func size_text(what: String) -> String:
	if not _sizes.has(what) and not _asking.has(what):
		_asking[what] = true
		WorkerThreadPool.add_task(func() -> void:
			_measured.call_deferred(what, _measure(what), has_flathub()))
	if _asking.has(what):
		return "Looking up the size"
	return _sizes[what]


## The app and the parts it stands on, when those are not here yet. Drivers and
## translations can come on top of that, which Flathub does not tell before.
static func _measure(what: String) -> String:
	if not has_flathub():
		return ""
	var out: Array = []
	_flatpak(["remote-info", "--user", "flathub", what], out)
	var about: String = out[0] if not out.is_empty() else ""
	var size := download_of(about)
	if size <= 0.0:
		return ""
	var runtime := field(about, "Runtime")
	var is_here := Emulators.flatpak_folders().any(func(dir: String) -> bool: return DirAccess.dir_exists_absolute(dir + "/runtime/" + runtime + "/active"))
	if is_here or runtime == "":
		return "About " + String.humanize_size(int(size))
	out = []
	_flatpak(["remote-info", "--user", "flathub", "runtime/" + runtime], out)
	return "At least " + String.humanize_size(int(size + download_of(out[0] if not out.is_empty() else "")))


static func field(text: String, name_: String) -> String:
	for line in text.split("\n"):
		if line.strip_edges().begins_with(name_ + ":"):
			return line.get_slice(":", 1).strip_edges()
	return ""


static func download_of(text: String) -> float:
	var p := field(text.replace("\u00a0", " "), "Download Size").split(" ", false)
	return p[0].to_float() * UNITS.get(p[1], 0.0) if p.size() == 2 else 0.0


## Whether this player has Flathub already. It is only read: adding it is for
## when something is installed.
static func has_flathub() -> bool:
	var file := Emulators.flatpak_folders()[0] + "/repo/config"
	return FileAccess.file_exists(file) and FileAccess.get_file_as_string(file).contains("[remote \"flathub\"]")


func _measured(what: String, size: String, could := true) -> void:
	_asking.erase(what)
	_sizes[what] = size
	changed.emit()
	if size == "" and could:
		# Asked again the next time, there may be internet then.
		(func() -> void: _sizes.erase(what)).call_deferred()


static func _add_flathub() -> void:
	_flatpak(["remote-add", "--user", "--if-not-exists", "flathub", HOME_PAGE], [])


static func _flatpak(args: Array, out: Array) -> int:
	var all := PackedStringArray(FLATPAK + args)
	return OS.execute(all[0], all.slice(1), out)


## The bytes of each part, from the list Flatpak shows before it asks.
static func parts_of(text: String) -> Array[float]:
	var out: Array[float] = []
	var line := RegEx.create_from_string("(?m)^\\s*\\d+\\.\\s.*?([\\d.]+)\\s(bytes|kB|MB|GB)")
	for m in line.search_all(text.replace("\u00a0", " ")):
		out.append(m.get_string(1).to_float() * UNITS[m.get_string(2)])
	return out


## How far it is, from the last "Installing 2/4… 31%". Bigger parts count for
## more.
static func progress_of(text: String, parts: Array[float]) -> float:
	var found := RegEx.create_from_string("(\\d+)/(\\d+)[^\\n\\r%]*?(\\d+)%").search_all(text)
	if found.is_empty():
		return 0.0
	var m := found[-1]
	var at := int(m.get_string(1)) - 1
	var of := int(m.get_string(2))
	var here := int(m.get_string(3)) / 100.0
	if parts.size() != of:
		return (at + here) / of
	var sum := 0.0
	var got := 0.0
	for i in of:
		sum += parts[i]
		got += parts[i] if i < at else parts[i] * here if i == at else 0.0
	return got / maxf(sum, 1.0)


func install(what: String) -> void:
	if id != "" or not Game.safe_id(what):
		return
	id = what
	progress = 0.0
	_said = ""
	_parts = []
	# With Flathub there, the sizes can be looked up.
	for other: String in _sizes.keys():
		if _sizes[other] == "":
			_sizes.erase(other)
	changed.emit()
	WorkerThreadPool.add_task(func() -> void:
		_add_flathub()
		_begin.call_deferred(what))


func _begin(what: String) -> void:
	# Stopped and chosen again at once, it comes here twice.
	if id != what or _pid > 0:
		return
	# --noninteractive would tell nothing about how far it is. Without a
	# terminal -y asks nothing either.
	var all := PackedStringArray(FLATPAK + ["install", "--user", "-y", "flathub", what])
	_run_in_pipe(all[0], all.slice(1))


func _run_in_pipe(program: String, arguments: PackedStringArray) -> void:
	var p := OS.execute_with_pipe(program, arguments, false)
	if p.is_empty():
		_end("%s could not be started." % ("winget" if WindowsEmulators.is_here() else "Flatpak"))
		return
	_pid = p.pid
	_out = p.stdio
	_err = p.stderr
	set_process(true)


func _process(_delta: float) -> void:
	var runs := OS.is_process_running(_pid)
	var news := _read(_out) + _read(_err)
	if news != "":
		_said = (_said + news).right(20000)
		var now := _how_far()
		if int(now * 100) > int(progress * 100):
			progress = now
			changed.emit()
	if not runs:
		var code := OS.get_process_exit_code(_pid)
		print("installing %s ended with %d" % [id, code])
		if code != 0:
			print(_said.right(400))
		_end("" if code == 0 else _why())


func _how_far() -> float:
	if _parts.is_empty():
		_parts = parts_of(_said)
	return progress_of(_said, _parts)


func _why() -> String:
	return reason(_said)


static func _read(f: FileAccess) -> String:
	return f.get_buffer(8192).get_string_from_utf8() if f else ""


static func reason(said: String) -> String:
	if said.containsn("space"):
		return NO_ROOM
	return "It could not be downloaded. Check the internet connection and try again."


func _end(problem: String) -> void:
	var what := id
	_stop()
	done.emit(what, problem)


func _stop() -> void:
	set_process(false)
	id = ""
	_pid = 0
	_out = null
	_err = null
	changed.emit()


## What is downloaded already is kept by Flatpak for the next time.
func cancel() -> void:
	if _pid > 0:
		OS.execute("kill", ["-INT", str(_pid)])
	if id != "":
		_stop()
