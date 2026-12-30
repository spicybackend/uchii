class_name CoreDownload
extends Node
## Fetches a RetroArch core from libretro's own server, once. The server gives
## a CRC32 of the unpacked file. That finds a damaged download, not a changed
## one; the connection itself is encrypted.

## `text` is "" once the core is there.
signal done(problem: String)

var core := ""
var _http := HTTPRequest.new()
var _crc := ""


static func base() -> String:
	var custom := OS.get_environment("UCHII_CORES")
	return custom if custom != "" else RetroArchSetup.CORES % ("windows" if WindowsEmulators.is_here() else "linux")


func _init(which: String) -> void:
	core = which


func _ready() -> void:
	_http.use_threads = true
	_http.body_size_limit = 400 * 1024 * 1024
	add_child(_http)
	_http.request_completed.connect(_got_list, CONNECT_ONE_SHOT)
	if _http.request(base() + ".index-extended") != OK:
		_fail.call_deferred("")


## How far it is, 0 to 1, or -1 when not known yet.
func progress() -> float:
	return float(_http.get_downloaded_bytes()) / _http.get_body_size() if _crc != "" and _http.get_body_size() > 0 else -1.0


func _fail(why: String) -> void:
	done.emit(why if why != "" else "Could not fetch what this game needs. Is there internet?")


func _got_list(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail("")
		return
	_crc = crc_of(body.get_string_from_utf8(), core)
	if _crc == "":
		_fail("%s is not on libretro's server now" % Emulators.CORES.get(core, core))
		return
	_http.request_completed.connect(_got_core, CONNECT_ONE_SHOT)
	if _http.request(base() + RetroArchSetup.core_file(core) + ".zip") != OK:
		_fail("")


## A line of the list: date, CRC32, file name.
static func crc_of(list: String, which: String) -> String:
	for line in list.split("\n"):
		var p := line.strip_edges().split(" ", false)
		if p.size() == 3 and p[2] == RetroArchSetup.core_file(which) + ".zip":
			return p[1].to_lower()
	return ""


func _got_core(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail("")
		return
	var crc := _crc
	WorkerThreadPool.add_task(func() -> void:
		var problem := unpack(body, crc, core, ProjectSettings.globalize_path("user://emulators/retroarch/cores"))
		_unpacked.call_deferred(problem))


func _unpacked(problem: String) -> void:
	done.emit(problem)


static func unpack(zip: PackedByteArray, crc: String, which: String, to: String) -> String:
	const BAD := "The download was damaged. Try again."
	DirAccess.make_dir_recursive_absolute(to)
	var file := to + "/" + RetroArchSetup.core_file(which)
	var f := FileAccess.open(file + ".zip", FileAccess.WRITE)
	if f == null:
		return "There is no room for what this game needs"
	f.store_buffer(zip)
	f.close()
	var z := ZIPReader.new()
	var data := PackedByteArray()
	if z.open(file + ".zip") == OK:
		data = z.read_file(RetroArchSetup.core_file(which))
		z.close()
	DirAccess.remove_absolute(file + ".zip")
	if data.is_empty() or "%08x" % crc32(data) != crc:
		return BAD
	f = FileAccess.open(file + ".new", FileAccess.WRITE)
	if f == null or not f.store_buffer(data):
		return "There is no room for what this game needs"
	f.close()
	return "" if DirAccess.rename_absolute(file + ".new", file) == OK else BAD


## Godot has no CRC32 of its own, but it writes one at the end of every gzip.
static func crc32(data: PackedByteArray) -> int:
	var packed := data.compress(FileAccess.COMPRESSION_GZIP)
	return packed.decode_u32(packed.size() - 8)
