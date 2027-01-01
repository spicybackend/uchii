class_name XWindows
## Asks windows to close, as their close button would, so a program quits its
## own way and saves first. And presses keys for the program in front. It speaks to the X server itself: xprop cannot send
## this, and other tools are not on every handheld.
##
## Whose a window is, is asked of the server. A program in a Flatpak only knows
## its number inside the sandbox and writes that on its window.

## Milliseconds to wait for the server, which is on this computer.
const PATIENCE := 1000
const ATOM := 4
const WINDOW := 33
const CARDINAL := 6
## How long `hand` keeps a key down. Some emulators look only once a picture.
const HELD := 100

var _peer := StreamPeerUDS.new()
var _root := 0
var _good := false


## How many windows of these processes were asked. 0 without an X server.
## Game Mode has one display for Steam and another for games.
static func close(pids: Array, display := OS.get_environment("DISPLAY")) -> int:
	var x := XWindows.new()
	return x._close(pids, display)


## How many windows of these processes are on screen.
static func count(pids: Array, display := OS.get_environment("DISPLAY")) -> int:
	var x := XWindows.new()
	return x._close(pids, display, false)


func _close(pids: Array, display: String, ask := true) -> int:
	if not _connect(display):
		return 0
	var protocols := _atom("WM_PROTOCOLS")
	var delete := _atom("WM_DELETE_WINDOW")
	var res := _ask(98, 0, _name("X-Resource"))
	if protocols == 0 or delete == 0 or res.size() < 32 or res[8] == 0:
		return 0
	var asked := 0
	for w in outer(_root, _below, func(w: int) -> bool: return _is_shown(w) and _pid(res[9], w) in pids and delete in _numbers(w, protocols, ATOM)):
		if ask:
			_send(25, 0, _u32([w, 0]) + message(w, protocols, delete))
		asked += 1
	if asked > 0:
		# An answer means the server has read all before it.
		_atom("WM_PROTOCOLS")
	_peer.disconnect_from_host()
	return asked


## Presses these keys together, as a keyboard would. Emulators look at the keys
## now and then, so they stay down for a moment: for a worker.
static func press(keys: Array, display := OS.get_environment("DISPLAY")) -> bool:
	var x := XWindows.new()
	if not x._connect(display):
		return false
	var test := x._ask(98, 0, _name("XTEST"))
	if test.size() < 32 or test[8] == 0:
		return false
	# One after the other, and back in the other order. Dolphin saves with Shift
	# and F1 but loads with F1: were it to see F1 first, it would go back to the
	# old state and save that over the new.
	var back := keys.duplicate()
	back.reverse()
	for step: Array in [[2, keys], [3, back]]:
		for k: int in step[1]:
			x._send(test[9], 2, key_event(step[0], k))
			# Asking for something makes sure that it has arrived.
			x._atom("WM_PROTOCOLS")
			OS.delay_msec(100)
	x._peer.disconnect_from_host()
	return true


## The same for one key and only for the window that `is_its` says yes to, by its
## process. The server hands it over itself, so it arrives while our panel has
## the keyboard, and never anywhere else. Qt takes such keys. Not all programs do.
static func hand(key: int, is_its: Callable, display := OS.get_environment("DISPLAY")) -> bool:
	var x := XWindows.new()
	if not x._connect(display):
		return false
	var res := x._ask(98, 0, _name("X-Resource"))
	var focus := x._ask(43, 0, PackedByteArray())
	var w := focus.decode_u32(8) if focus.size() >= 32 else 0
	var good: bool = res.size() >= 32 and res[8] != 0 and w > 1 and is_its.call(x._pid(res[9], w))
	for kind: int in [2, 3] if good else []:
		x._send(25, 0, _u32([w, 0]) + key_for(kind, key, x._root, w))
		good = x._atom("WM_PROTOCOLS") != 0 and good
		OS.delay_msec(HELD)
	x._peer.disconnect_from_host()
	return good


## The process whose window has the keyboard: 0 when none of this server's has
## it, -1 when nobody can say.
static func front(display := OS.get_environment("DISPLAY")) -> int:
	var x := XWindows.new()
	if not x._connect(display):
		return -1
	var res := x._ask(98, 0, _name("X-Resource"))
	var focus := x._ask(43, 0, PackedByteArray())
	var pid := -1
	if res.size() >= 32 and res[8] != 0 and focus.size() >= 32:
		# 1 stands for whatever is under the pointer.
		var w := focus.decode_u32(8)
		pid = x._pid(res[9], w) if w > 1 else 0
	x._peer.disconnect_from_host()
	return pid


## These numbers of the root window, in the words of `xprop -root`, for when there
## is no xprop. "" without an X server.
static func said(names: Array, display: String) -> String:
	var x := XWindows.new()
	if not x._connect(display):
		return ""
	var out := ""
	for n: String in names:
		var all := x._numbers(x._root, x._atom(n), CARDINAL)
		if not all.is_empty():
			out += "%s(CARDINAL) = %s\n" % [n, ", ".join(all.map(func(i: int) -> String: return str(i)))]
	x._peer.disconnect_from_host()
	return out


## The process of the window that the desktop calls the active one: 0 when that is
## none of this server's, -1 when nobody can say.
static func active(display := OS.get_environment("DISPLAY")) -> int:
	var x := XWindows.new()
	if not x._connect(display):
		return -1
	var res := x._ask(98, 0, _name("X-Resource"))
	var w := x._numbers(x._root, x._atom("_NET_ACTIVE_WINDOW"), WINDOW)
	var pid := -1
	if res.size() >= 32 and res[8] != 0 and not w.is_empty():
		# While a window that is not X11's is in front, Sway names one of its own
		# that nobody sees.
		var all := x._numbers(x._root, x._atom("_NET_CLIENT_LIST"), WINDOW)
		pid = x._pid(res[9], w[0]) if w[0] > 1 and (all.is_empty() or w[0] in all) else 0
	x._peer.disconnect_from_host()
	# Not every desktop names one.
	return front(display) if w.is_empty() else pid


## The title of the window with the keyboard, if `is_its` says yes to its
## process, or "".
static func title(is_its: Callable, display := OS.get_environment("DISPLAY")) -> String:
	var x := XWindows.new()
	if not x._connect(display):
		return ""
	var res := x._ask(98, 0, _name("X-Resource"))
	var focus := x._ask(43, 0, PackedByteArray())
	var w := focus.decode_u32(8) if focus.size() >= 32 else 0
	var out := ""
	if res.size() >= 32 and res[8] != 0 and w > 1 and is_its.call(x._pid(res[9], w)):
		for name_: String in ["_NET_WM_NAME", "WM_NAME"]:
			var a := x._ask(20, 0, _u32([w, x._atom(name_), 0, 0, 256])) if out == "" else PackedByteArray()
			if a.size() >= 32 and a[1] == 8:
				out = a.slice(32, 32 + a.decode_u32(16)).get_string_from_utf8()
	x._peer.disconnect_from_host()
	return out


## `kind`: 2 for down, 3 for up.
static func key_event(kind: int, key: int) -> PackedByteArray:
	var e := PackedByteArray([kind, key])
	e.resize(32)
	return e


## A key as the server tells it to one window.
static func key_for(kind: int, key: int, root: int, window: int) -> PackedByteArray:
	var e := PackedByteArray([kind, key, 0, 0])
	e.append_array(_u32([0, root, window, 0, 0, 0]))
	# Nothing else is held down, and it is on the same screen.
	e.append_array(PackedByteArray([0, 0, 1, 0]))
	return e


## The event that says "please close".
static func message(window: int, protocols: int, delete: int) -> PackedByteArray:
	var e := PackedByteArray([33, 32, 0, 0])
	e.append_array(_u32([window, protocols, delete, 0, 0, 0, 0]))
	return e


# ---- the connection


func _connect(display: String) -> bool:
	var number := display.get_slice(":", 1).get_slice(".", 0)
	if not display.contains(":") or not number.is_valid_int() or _peer.connect_to_host("/tmp/.X11-unix/X" + number) != OK:
		return false
	var key := key_from(FileAccess.get_file_as_bytes(_key_file()), number)
	var kind := "MIT-MAGIC-COOKIE-1".to_ascii_buffer() if not key.is_empty() else PackedByteArray()
	var hello := PackedByteArray([0x6c, 0, 11, 0, 0, 0, kind.size(), 0, key.size(), 0, 0, 0])
	_peer.put_data(hello + _padded(kind) + _padded(key))
	var head := _read(8)
	if head.size() < 8 or head[0] != 1:
		return false
	var about := _read(head.decode_u16(6) * 4)
	if about.size() < 32:
		return false
	var screen := 32 + ceili(about.decode_u16(16) / 4.0) * 4 + about[21] * 8
	if about.size() < screen + 4:
		return false
	_root = about.decode_u32(screen)
	_good = true
	return true


static func _key_file() -> String:
	var file := OS.get_environment("XAUTHORITY")
	return file if file != "" else OS.get_environment("HOME") + "/.Xauthority"


## The key for a display from an Xauthority file. Empty when there is none,
## which is usual in Gaming Mode.
static func key_from(file: PackedByteArray, display: String) -> PackedByteArray:
	var at := 0
	while at + 2 < file.size():
		at += 2
		var parts: Array[PackedByteArray] = []
		for i in 4:
			if at + 2 > file.size():
				return PackedByteArray()
			var n := file[at] * 256 + file[at + 1]
			parts.append(file.slice(at + 2, at + 2 + n))
			at += 2 + n
		if parts[1].get_string_from_ascii() in ["", display] and parts[2].get_string_from_ascii() == "MIT-MAGIC-COOKIE-1":
			return parts[3]
	return PackedByteArray()


func _read(size: int) -> PackedByteArray:
	var out := PackedByteArray()
	var until := Time.get_ticks_msec() + PATIENCE
	while out.size() < size:
		_peer.poll()
		var got: Array = _peer.get_partial_data(size - out.size())
		if got[0] != OK or Time.get_ticks_msec() > until:
			_good = false
			return PackedByteArray()
		out.append_array(got[1])
		if got[1].is_empty():
			OS.delay_msec(1)
	return out


func _send(what: int, detail: int, body: PackedByteArray) -> void:
	@warning_ignore("integer_division")
	var words := 1 + body.size() / 4
	_peer.put_data(PackedByteArray([what, detail, words & 255, words >> 8]) + body)


## The answer to a question, or nothing when the server says it was wrong.
func _ask(what: int, detail: int, body: PackedByteArray) -> PackedByteArray:
	if not _good:
		return PackedByteArray()
	_send(what, detail, body)
	while true:
		var a := _read(32)
		if a.size() < 32 or a[0] == 0:
			return PackedByteArray()
		if a[0] == 1:
			return a + _read(a.decode_u32(4) * 4)
	return PackedByteArray()


static func _u32(values: Array) -> PackedByteArray:
	return PackedInt32Array(values).to_byte_array()


static func _padded(b: PackedByteArray) -> PackedByteArray:
	var out := b.duplicate()
	while out.size() % 4 != 0:
		out.append(0)
	return out


static func _name(text: String) -> PackedByteArray:
	return PackedByteArray([text.length(), 0, 0, 0]) + _padded(text.to_ascii_buffer())


# ---- questions


func _atom(text: String) -> int:
	var a := _ask(16, 0, _name(text))
	return a.decode_u32(8) if a.size() >= 32 else 0


## The windows below `parent` that fit, and none inside of those: PCSX2's game
## is a window in a window, and asking both to close makes it crash. On a desktop
## each is inside a frame, which is not the program's own.
static func outer(parent: int, below: Callable, fits: Callable, depth := 0) -> Array[int]:
	var out: Array[int] = []
	for w: int in below.call(parent):
		if fits.call(w):
			out.append(w)
		elif depth < 2:
			out.append_array(outer(w, below, fits, depth + 1))
	return out


func _below(parent: int) -> Array[int]:
	var out: Array[int] = []
	var a := _ask(15, 0, _u32([parent]))
	for i in a.decode_u16(16) if a.size() >= 32 else 0:
		out.append(a.decode_u32(32 + i * 4))
	return out


func _is_shown(w: int) -> bool:
	var a := _ask(3, 0, _u32([w]))
	return a.size() > 26 and a[26] == 2


func _numbers(w: int, property: int, type: int) -> Array[int]:
	var out: Array[int] = []
	var a := _ask(20, 0, _u32([w, property, type, 0, 1024]))
	if a.size() >= 32 and a[1] == 32:
		for i in a.decode_u32(16):
			out.append(a.decode_u32(32 + i * 4))
	return out


## The process a window belongs to, as this computer counts them.
func _pid(extension: int, w: int) -> int:
	var a := _ask(extension, 4, _u32([1, w, 2]))
	return a.decode_u32(44) if a.size() >= 48 and a.decode_u32(8) > 0 else 0
