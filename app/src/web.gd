class_name Web
extends Node
## Asks web services, three at a time. Addresses can hold a key, so they are
## never logged.

const AT_ONCE := 3

var _queue: Array = []
var _busy := 0


## `done` gets the status code (0 when offline) and the parsed JSON or null.
## Goes before pictures that wait.
func ask(url: String, headers: PackedStringArray, done: Callable) -> void:
	_add(url, headers, func(code: int, body: PackedByteArray) -> void:
		var j := JSON.new()
		var good := body.size() > 0 and j.parse(body.get_string_from_utf8()) == OK
		done.call(code, j.data if good else null), true)


## `done` gets the status code and the bytes.
func fetch(url: String, done: Callable) -> void:
	_add(url, PackedStringArray(), done)


## A picture, kept in `file` once fetched. `done` gets the path, or "".
func picture(url: String, file: String, done: Callable) -> void:
	if FileAccess.file_exists(file):
		done.call(file)
		return
	fetch(url, func(code: int, body: PackedByteArray) -> void:
		if code != 200 or body.is_empty():
			done.call("")
			return
		DirAccess.make_dir_recursive_absolute(file.get_base_dir())
		var f := FileAccess.open(file, FileAccess.WRITE)
		if f:
			f.store_buffer(body)
			f.close()
		done.call(file if f else ""))


## Tells `done`, unless the screen it belonged to has closed.
static func tell(done: Callable, value: Variant) -> void:
	if done.is_valid():
		done.call(value)


func _add(url: String, headers: PackedStringArray, done: Callable, first := false) -> void:
	if first:
		_queue.push_front([url, headers, done])
	else:
		_queue.append([url, headers, done])
	_next()


func _next() -> void:
	while _busy < AT_ONCE and not _queue.is_empty():
		var one: Array = _queue.pop_front()
		var h := HTTPRequest.new()
		h.use_threads = true
		h.timeout = 20
		h.body_size_limit = 40 * 1024 * 1024
		add_child(h)
		_busy += 1
		h.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
			_busy -= 1
			h.queue_free()
			if one[2].is_valid():
				one[2].call(code if result == HTTPRequest.RESULT_SUCCESS else 0, body)
			_next())
		if h.request(one[0], one[1]) != OK:
			_busy -= 1
			h.queue_free()
			if one[2].is_valid():
				one[2].call(0, PackedByteArray())
