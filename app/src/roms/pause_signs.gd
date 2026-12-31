class_name PauseSigns
extends RefCounted
## Whether an emulated game stands still. The emulators only have a key that
## goes from one to the other, so without knowing this a press could set a game
## going that the player had stopped, or stop it for good.
##
## RetroArch answers when it is asked, PCSX2 writes it in its log, and melonDS
## has the pictures in a second in its title only while the game goes. The others
## say nothing. There we look whether it works: the thread that runs or draws the
## game sleeps while it stands still, and nothing in the memory of a PSP changes.
##
## Everything here is only read, and takes a moment: for a worker.

enum { GOES, STANDS, UNKNOWN }

## As long as nothing moves for so many milliseconds, it stands still. A slow
## game draws ten pictures a second.
const LOOK := 400
## RetroArch answers with the next picture.
const ANSWER := 500
const THREADS := {"dolphin": ["CPU thread", "CPU-GPU thread"], "azahar": ["VulkanWorker"]}
const PSP_MEMORY := "/ppsspp_"
const PIECE := 1 << 20

var id := ""
var _dir := ""
var _pid := 0
var _since := 0
## The log of PCSX2 as far as it was read, and the last word in it.
var _read_to := 0
var _last := GOES
## The parts of the memory of a PSP that changed when it was seen to go.
var _lively := []


## `r`: `{ id, dir, pid, since }`, see GamePause.
static func of(r: Dictionary) -> PauseSigns:
	var s := PauseSigns.new()
	s.id = str(r.get("id", ""))
	s._dir = str(r.get("dir", ""))
	s._pid = int(r.get("pid", 0))
	s._since = int(r.get("since", 0))
	return s


func read() -> int:
	match id:
		"retroarch": return _retroarch()
		"pcsx2": return _pcsx2()
		"melonds": return title_says(XWindows.title(func(p: int) -> bool: return EmulatorRun.is_part_of(p, _pid)))
		"dolphin", "azahar": return _threads(THREADS[id])
		"ppsspp": return _memory()
	return UNKNOWN


## Until it is `want`, or the time is over.
func becomes(want: int, patience: int) -> bool:
	var until := Time.get_ticks_msec() + patience
	while read() != want:
		if Time.get_ticks_msec() > until:
			return false
		OS.delay_msec(20)
	return true


# ---- RetroArch


func _retroarch() -> int:
	var file := _dir + InGame.ANSWERS
	var from := FileAccess.get_size(file) if FileAccess.file_exists(file) else -1
	if from < 0 or not InGame.tell(_dir + InGame.DOOR, "GET_STATUS"):
		return UNKNOWN
	var until := Time.get_ticks_msec() + ANSWER
	while Time.get_ticks_msec() < until:
		OS.delay_msec(10)
		var f := FileAccess.open(file, FileAccess.READ)
		if f == null:
			return UNKNOWN
		f.seek(from)
		var said := answer(f.get_buffer(maxi(0, f.get_length() - from)).get_string_from_utf8())
		if said != UNKNOWN:
			return said
	return UNKNOWN


## The last one counts. A core can write into the same file.
static func answer(text: String) -> int:
	var at := text.rfind("GET_STATUS ")
	var word := text.substr(at + 11) if at >= 0 else ""
	return STANDS if word.begins_with("PAUSED ") else GOES if word.begins_with("PLAYING ") else UNKNOWN


# ---- PCSX2


func _pcsx2() -> int:
	var file := _dir + "/data/PCSX2/logs/emulog.txt"
	# One from the time before says nothing.
	if not FileAccess.file_exists(file) or FileAccess.get_modified_time(file) < _since:
		return UNKNOWN
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null:
		return UNKNOWN
	if f.get_length() < _read_to:
		_read_to = 0
		_last = GOES
	f.seek(_read_to)
	var bytes := f.get_buffer(f.get_length() - _read_to)
	# Only whole lines.
	var end := bytes.rfind(10) + 1
	_read_to += end
	_last = log_says(bytes.slice(0, end).get_string_from_utf8(), _last)
	return _last


static func log_says(text: String, before: int) -> int:
	var stops := text.rfind("(VMManager) Pausing...")
	var goes := text.rfind("(VMManager) Resuming...")
	return before if stops == goes else STANDS if stops > goes else GOES


# ---- melonDS


## "[60/60] melonDS 1.1", or only the name.
static func title_says(title: String) -> int:
	return GOES if title.begins_with("[") and title.contains("melonDS") else STANDS if title.begins_with("melonDS") else UNKNOWN


# ---- those that say nothing


func _threads(names: Array) -> int:
	var files: Array[String] = []
	for pid: int in EmulatorRun.inside(_pid):
		var all := "/proc/%d/task" % pid
		for task in DirAccess.get_directories_at(all) if DirAccess.dir_exists_absolute(all) else PackedStringArray():
			var file := "%s/%s/status" % [all, task]
			if _line(file, "Name:") in names:
				files.append(file)
	if files.is_empty():
		return UNKNOWN
	return _still(func() -> Array: return files.map(func(f: String) -> String: return _line(f, "voluntary_ctxt_switches:")))


## Such a file has no size, so it is read line by line.
static func _line(file: String, begin: String) -> String:
	var f := FileAccess.open(file, FileAccess.READ)
	while f and not f.eof_reached():
		var line := f.get_line()
		if line.begins_with(begin):
			return line.trim_prefix(begin).strip_edges()
	return ""


## PPSSPP keeps it in a file without a name, which only it and this user can open.
func _memory() -> int:
	for pid: int in EmulatorRun.inside(_pid):
		var d := DirAccess.open("/proc/%d/fd" % pid)
		for n in 256 if d else 0:
			var to := d.read_link("/proc/%d/fd/%d" % [pid, n])
			if to.contains(PSP_MEMORY) and to.contains(".ram"):
				return moves_in("/proc/%d/fd/%d" % [pid, n])
	return UNKNOWN


## The file has room for much more than a PSP has, so what is empty is left out.
## Once it is known which parts change all the time, those say enough.
func moves_in(file: String) -> int:
	var parts := _lively
	if parts.is_empty():
		var empty := PackedByteArray()
		empty.resize(PIECE)
		var nothing := hash(empty)
		var f := FileAccess.open(file, FileAccess.READ)
		@warning_ignore("integer_division")
		var all := range(f.get_length() / PIECE) if f else []
		var marks := _marks(file, all)
		parts = all.filter(func(n: int) -> bool: return marks[n] != nothing)
	var before := _marks(file, parts)
	var said := _still(_marks.bind(file, parts))
	if said == GOES and _lively.is_empty():
		var after := _marks(file, parts)
		_lively = range(parts.size()).filter(func(i: int) -> bool: return before[i] != after[i]).map(func(i: int) -> int: return parts[i])
	return said


static func _marks(file: String, parts: Array) -> Array:
	var f := FileAccess.open(file, FileAccess.READ)
	var out := []
	for n: int in parts if f else []:
		f.seek(n * PIECE)
		out.append(hash(f.get_buffer(PIECE)))
	return out


static func _still(look: Callable) -> int:
	var first: Array = look.call()
	if first.is_empty() or first.has(""):
		return UNKNOWN
	var until := Time.get_ticks_msec() + LOOK
	while Time.get_ticks_msec() < until:
		OS.delay_msec(30)
		var now: Array = look.call()
		if now.size() != first.size() or now.has(""):
			return UNKNOWN
		if now != first:
			return GOES
	return STANDS
