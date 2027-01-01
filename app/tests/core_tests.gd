extends RefCounted
## Checks for fetching a RetroArch core, from a server in here that can fall
## silent in the middle.

const SILENT := 3000
const KB := 1 << 10

var t: SceneTree
var folder := ProjectSettings.globalize_path("user://emulators/retroarch/cores")


## Runs on a thread of its own, so that it also answers while Uchii stands still.
class Server:
	var port := 0
	var list := ""
	var zip := PackedByteArray()
	## It says nothing more after so many bytes of the core, or -1.
	var until := -1
	## What it says the core has, or -1 for the truth.
	var says := -1
	var over := false
	var _tcp := TCPServer.new()
	var _thread := Thread.new()

	func start() -> void:
		_tcp.listen(0, "127.0.0.1")
		port = _tcp.get_local_port()
		_thread.start(_run)

	func stop() -> void:
		over = true
		_thread.wait_to_finish()

	func _run() -> void:
		while not over:
			if _tcp.is_connection_available():
				_answer(_tcp.take_connection())
			OS.delay_msec(2)

	func _answer(c: StreamPeerTCP) -> void:
		var asked := ""
		while not asked.ends_with("\r\n\r\n") and not over:
			c.poll()
			if c.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				return
			if c.get_available_bytes() > 0:
				asked += c.get_utf8_string(c.get_available_bytes())
			OS.delay_msec(1)
		var is_list := asked.contains(".index-extended")
		var body := list.to_utf8_buffer() if is_list else zip
		c.put_data(("HTTP/1.1 200 OK\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % (body.size() if is_list or says < 0 else says)).to_utf8_buffer())
		c.put_data(body if is_list or until < 0 else body.slice(0, until))
		var end := Time.get_ticks_msec() + SILENT
		while not is_list and until >= 0 and not over and Time.get_ticks_msec() < end and c.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			c.poll()
			OS.delay_msec(5)
		c.disconnect_from_host()


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	var s := Server.new()
	# Bytes that do not pack, so that the download has a size.
	var core := Crypto.new().generate_random_bytes(300 * KB)
	var at := OS.get_user_data_dir() + "/test-core.zip"
	var z := ZIPPacker.new()
	z.open(at)
	z.start_file(RetroArchSetup.core_file("x"))
	z.write_file(core)
	z.close_file()
	z.close()
	s.zip = FileAccess.get_file_as_bytes(at)
	DirAccess.remove_absolute(at)
	var good := "2026-12-01 %08x %s.zip\n" % [CoreDownload.crc32(core), RetroArchSetup.core_file("x")]
	s.list = good
	s.start()
	OS.set_environment("UCHII_CORES", "http://127.0.0.1:%d/" % s.port)
	var file := folder + "/" + RetroArchSetup.core_file("x")
	t.eq([await _fetch(), FileAccess.get_file_as_bytes(file) == core], ["", true], "a core comes")
	DirAccess.remove_absolute(file)
	s.list = good.replace(good.get_slice(" ", 1), "00000000")
	t.eq([await _fetch(), FileAccess.file_exists(file)], ["The download was damaged. Try again.", false], "a damaged one is not kept")
	s.list = "nothing"
	t.eq((await _fetch()).contains("is not on libretro's server now"), true, "one that is not there")
	s.list = good
	s.says = CoreDownload.LARGEST + 1
	t.eq((await _fetch()).contains("Is there internet?"), true, "one that is too large is not taken")
	s.says = -1
	s.until = 130 * KB
	t.eq([(await _fetch(0.3)).contains("Is there internet?"), FileAccess.file_exists(file)], [true, false], "a server that falls silent is given up")
	# The player goes back meanwhile.
	var c := CoreDownload.new("x")
	var said := []
	c.done.connect(func(problem: String) -> void: said.append(problem))
	t.root.add_child(c)
	await _until(func() -> bool: return c.progress() > 0.3)
	t.eq(c.progress() > 0.3 and c.progress() < 0.45, true, "how far it is")
	var from := Time.get_ticks_msec()
	c.queue_free()
	await t.process_frame
	await t.process_frame
	t.eq([Time.get_ticks_msec() - from < 500, is_instance_valid(c), said], [true, false, []], "going back does not wait for a silent server")
	await busy(s)
	s.stop()
	OS.set_environment("UCHII_CORES", "")


## Takes so little at once that there is always more to read.
class Slow:
	extends RommRequest

	func _work(client: HTTPClient) -> void:
		client.read_chunk_size = 256
		super(client)


## Going back while a server keeps sending.
func busy(s: Server) -> void:
	s.until = -1
	s.zip.resize(64 << 20)
	var r := Slow.new()
	r.address = CoreDownload.base()
	r.path = "x.zip"
	r.most = CoreDownload.LARGEST
	r.start(func(_r: RommRequest) -> void: pass)
	await _until(func() -> bool: return r.came > 0)
	r.finish(true)
	t.eq([r.how, r.came < s.zip.size()], ["offline", true], "going back does not wait for the rest of a file either")


func _until(done: Callable) -> void:
	var end := Time.get_ticks_msec() + 10000
	while not done.call() and Time.get_ticks_msec() < end:
		await t.process_frame


## What came of it.
func _fetch(patience := 5.0) -> String:
	var c := CoreDownload.new("x")
	c.patience = patience
	var said := []
	c.done.connect(func(problem: String) -> void: said.append(problem))
	t.root.add_child(c)
	await _until(func() -> bool: return not said.is_empty())
	c.queue_free()
	return said[0] if not said.is_empty() else "no end"
