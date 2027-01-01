class_name CoreDownload
extends Node
## Fetches a RetroArch core from libretro's own server, once. The server gives
## a CRC32 of the unpacked file. That finds a damaged download, not a changed
## one; the connection itself is encrypted.

## `text` is "" once the core is there.
signal done(problem: String)

const LARGEST := 400 * 1024 * 1024
## A large core on slow Wi-Fi may take its time, as long as something comes.
const LONGEST := 24 * 3600.0
const NO_ROOM := "There is no room for what this game needs"

var core := ""
## Seconds without a sign of life until it gives up.
var patience := 30.0
## Not Godot's HTTPRequest: going back would wait for a server that fell silent.
var _request: RommRequest
var _crc := ""


static func base() -> String:
	var custom := OS.get_environment("UCHII_CORES")
	return custom if custom != "" else RetroArchSetup.CORES % ("windows" if WindowsEmulators.is_here() else "linux")


func _init(which: String) -> void:
	core = which


func _ready() -> void:
	_ask(".index-extended", _got_list)


func _exit_tree() -> void:
	_request.finish(true)


func _ask(file: String, then: Callable) -> void:
	_request = RommRequest.new()
	_request.address = base()
	_request.path = file
	_request.most = LARGEST
	_request.patience = patience
	_request.patience_all = LONGEST
	_request.done = then
	_request.start(CoreDownload._answered.bind(get_instance_id()))


## Static, as the player may have gone back by now.
static func _answered(r: RommRequest, id: int) -> void:
	var c := instance_from_id(id) as CoreDownload
	if c and c.is_inside_tree() and not c.is_queued_for_deletion():
		r.finish()
		if r.how == "ok":
			r.done.call(r.what)
		else:
			c._fail("")


## How far it is, 0 to 1, or -1 when not known yet.
func progress() -> float:
	return float(_request.came) / _request.whole if _crc != "" and _request.whole > 0 else -1.0


func _fail(why: String) -> void:
	done.emit(why if why != "" else "Could not fetch what this game needs. Is there internet?")


func _got_list(list: PackedByteArray) -> void:
	_crc = crc_of(list.get_string_from_utf8(), core)
	if _crc == "":
		_fail("%s is not on libretro's server now" % Emulators.CORES.get(core, core))
		return
	_ask(RetroArchSetup.core_file(core) + ".zip", _got_core)


## A line of the list: date, CRC32, file name.
static func crc_of(list: String, which: String) -> String:
	for line in list.split("\n"):
		var p := line.strip_edges().split(" ", false)
		if p.size() == 3 and p[2] == RetroArchSetup.core_file(which) + ".zip":
			return p[1].to_lower()
	return ""


func _got_core(zip: PackedByteArray) -> void:
	WorkerThreadPool.add_task(CoreDownload._unpack.bind(get_instance_id(), zip, _crc, core, ProjectSettings.globalize_path("user://emulators/retroarch/cores")))


static func _unpack(id: int, zip: PackedByteArray, crc: String, which: String, to: String) -> void:
	CoreDownload._unpacked.call_deferred(id, unpack(zip, crc, which, to))


static func _unpacked(id: int, problem: String) -> void:
	var c := instance_from_id(id) as CoreDownload
	if c and not c.is_queued_for_deletion():
		c.done.emit(problem)


static func unpack(zip: PackedByteArray, crc: String, which: String, to: String) -> String:
	const BAD := "The download was damaged. Try again."
	DirAccess.make_dir_recursive_absolute(to)
	var file := to + "/" + RetroArchSetup.core_file(which)
	if not SafeFile.write(file + ".zip", zip):
		return NO_ROOM
	var z := ZIPReader.new()
	var data := PackedByteArray()
	if z.open(file + ".zip") == OK:
		data = z.read_file(RetroArchSetup.core_file(which))
		z.close()
	DirAccess.remove_absolute(file + ".zip")
	if data.is_empty() or "%08x" % crc32(data) != crc:
		return BAD
	return "" if SafeFile.write(file, data) else NO_ROOM


## Godot has no CRC32 of its own, but it writes one at the end of every gzip.
static func crc32(data: PackedByteArray) -> int:
	var packed := data.compress(FileAccess.COMPRESSION_GZIP)
	return packed.decode_u32(packed.size() - 8)
