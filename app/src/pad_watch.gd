class_name PadWatch
extends Node
## On Linux: hears the buttons of controllers that open the quick settings while
## a game is in front, see UchiiButton, and every button while the player looks
## for one: what is heard then is heard in a game too. Steam hides the real
## controllers from the programs it starts and hands them one of its own,
## without the button in the middle. So this reads what the kernel has to say
## about the real ones. It is a copy: Steam and the game get every press as
## before.

const LIST := "/proc/bus/input/devices"
## What the kernel calls these buttons.
const SOUTH := 0x130
const VIEW := 0x13a
const MENU := 0x13b
const GUIDE := 0x13c
const KEY := 1
## One event: two numbers of 8 bytes for the time, then kind, button, value.
const SIZE := 24
const STEAM := 0x28de
const STEAM_MADE := 0x11ff
const BLUETOOTH := 5
## The makers of handhelds whose own controls are known, as in helper/windows.c.
const HANDHELDS := [0x17ef, 0x0b05, 0x1a86, STEAM]
## Steam's copy of a controller gets a press a little later, in milliseconds.
const LATER := 500
## One that is turned on during the game counts too. In seconds.
const LOOK := 3.0
## Ends with Uchii, and by itself when the controller goes: only `cat` holds
## the pipe then. See ButtonMap.LISTEN_SCRIPT.
const SCRIPT := """
trap 'kill -KILL $c $t $!; exit' TERM
cat "$1" & c=$!
exec > /dev/null
tail --pid=$0 -f /dev/null & t=$!
wait $t
kill $c
"""

## Where the kernel says what is connected. Tests have one of their own.
static var list := LIST
## Set by ButtonMap: a handheld with known controls.
var has_own := func() -> bool: return false
## Called with BOTH, GUIDE or a button of its own, as UchiiButton has them,
## whether it is the handheld's own, and the `id` of the controller. By a worker.
var held := func(_what: String, _is_own: bool, _id: String) -> void: pass
## Called with the controller, the number of a button, and whether it went down,
## while `tells`. By a worker.
var heard := func(_pad: Dictionary, _button: int, _down: bool) -> void: pass
var tells := false
## Which controllers to listen to.
var wants := func(_pad: Dictionary) -> bool: return true
## `node: { pid, thread, pad, since, down, both_at }`, those that are read now,
## or could not be. `both_at`: when View and Menu were last seen down together.
var _open := {}
## Readers that were told to end, until they have.
var _ending: Array[Thread] = []
var _timer := Timer.new()
var _lock := Mutex.new()


func _ready() -> void:
	_timer.wait_time = LOOK
	_timer.timeout.connect(_look)
	add_child(_timer)


func _exit_tree() -> void:
	_stop_all()
	for t in _ending:
		t.wait_to_finish()
	_ending.clear()


func listen(on: bool) -> void:
	if on:
		_look()
		_timer.start()
	else:
		_timer.stop()
		_stop_all()


## All that are there now, without those that are the handheld itself.
static func connected(with_own: bool) -> Array:
	return pads(text_of(list), with_own).filter(func(p: Dictionary) -> bool: return not p.own and not p.copy)


## The controllers in `text`, which is what LIST says: `[{ node, name, own,
## copy, id, keys }]`. `id`: maker and product. `keys`: see `has_bit`.
## On a Legion Go nobody may read the real controls, and InputPlumber passes
## them on in a way only Steam understands. So there Steam's copies count for
## the handheld, see `_wait`. Elsewhere they are left out.
static func pads(text: String, with_own: bool) -> Array:
	var out := []
	for block in text.split("\n\n", false):
		var pad := _pad(block)
		if not pad.is_empty():
			out.append(pad)
	if not with_own:
		out = out.filter(func(p: Dictionary) -> bool: return not p.copy)
	var made := out.filter(func(p: Dictionary) -> bool: return p.made and not p.copy)
	# InputPlumber's. The handheld's own is the first it makes; if it also takes
	# on others, theirs come later.
	made.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.number < b.number)
	for p: Dictionary in out:
		p.own = with_own and (p.copy or p == made[0] if p.made else p.vendor in HANDHELDS and p.bus != BLUETOOTH)
	return out


static func _pad(block: String) -> Dictionary:
	var p := {"node": "", "name": "", "bus": 0, "vendor": 0, "made": false, "number": 0, "own": false, "copy": false, "id": "", "keys": ""}
	var product := 0
	var is_pad := false
	for line in block.split("\n"):
		var rest := line.substr(3)
		match line.left(3):
			"I: ":
				for part in rest.split(" "):
					var v := part.get_slice("=", 1).hex_to_int()
					match part.get_slice("=", 0):
						"Bus": p.bus = v
						"Vendor": p.vendor = v
						"Product": product = v
			"N: ": p.name = rest.trim_prefix("Name=").trim_prefix("\"").trim_suffix("\"")
			"S: ":
				p.made = rest.contains("/devices/virtual/")
				p.number = rest.get_slice("/input", rest.get_slice_count("/input") - 1).to_int()
			"H: ":
				for part in rest.trim_prefix("Handlers=").split(" ", false):
					if part.begins_with("event"):
						p.node = "/dev/input/" + part
			"B: ":
				if rest.begins_with("KEY="):
					p.keys = rest.trim_prefix("KEY=")
					is_pad = has_bit(p.keys, SOUTH)
	# One on Bluetooth can look made up as well, but is real.
	p.made = p.made and p.bus != BLUETOOTH
	p.id = "%04x:%04x" % [p.vendor, product]
	p.copy = p.vendor == STEAM and product == STEAM_MADE
	return p if is_pad and p.node != "" else {}


## `map`: numbers of 64 bits in hex, the last one first.
static func has_bit(map: String, bit: int) -> bool:
	var words := map.strip_edges().split(" ", false)
	var at := words.size() - 1 - bit / 64
	if at < 0:
		return false
	var digit := words[at].length() - 1 - (bit % 64) / 4
	return digit >= 0 and words[at][digit].hex_to_int() & (1 << (bit % 4)) != 0


## The files in /proc say they are empty, so one asked for as a whole is.
static func text_of(path: String) -> String:
	var out := PackedStringArray()
	var f := FileAccess.open(path, FileAccess.READ)
	while f and not f.eof_reached():
		out.append(f.get_line())
	return "\n".join(out)


func _look() -> void:
	_ending = _ending.filter(func(t: Thread) -> bool:
		if t.is_alive():
			return true
		t.wait_to_finish()
		return false)
	var all := pads(text_of(list), has_own.call()).filter(wants)
	# One that may not be read ends at once. It is tried again only when it was
	# away, or a new one got its place.
	for node: String in _open.keys():
		if not all.any(func(p: Dictionary) -> bool: return p.node == node and p.number == _open[node].pad.number):
			_stop(node)
	for pad: Dictionary in all:
		if _open.has(pad.node):
			_open[pad.node].pad = pad
			continue
		_listen_to(pad)


func _listen_to(pad: Dictionary) -> void:
	var io := OS.execute_with_pipe("env", ["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "sh", "-c", SCRIPT, str(OS.get_process_id()), pad.node])
	if io.is_empty():
		return
	print("controller: %s%s" % [pad.name, ", for the handheld" if pad.own else ""])
	var one := {"pid": io.pid, "thread": Thread.new(), "pad": pad, "down": {}, "since": {}, "both_at": -LATER}
	_open[pad.node] = one
	one.thread.start(_read.bind(io, one))


func _stop_all() -> void:
	for node: String in _open.keys():
		_stop(node)


func _stop(node: String) -> void:
	var one: Dictionary = _open[node]
	_open.erase(node)
	_lock.lock()
	one.since.clear()
	_lock.unlock()
	ButtonMap.stop_listening(one.pid)
	_ending.append(one.thread)


## Keeps all of `io`: Steam's overlay makes every program complain when it
## starts, and one that finds nobody at the other end of that pipe is killed.
func _read(io: Dictionary, one: Dictionary) -> void:
	var pipe: FileAccess = io.stdio
	while true:
		var b := pipe.get_buffer(SIZE)
		if b.size() < SIZE:
			return
		if b.decode_u16(16) == KEY and b.decode_s32(20) != 2:
			hear(one, b.decode_u16(18), b.decode_s32(20) == 1)


## A button went down or up. What is held now is looked at again once it has
## been long enough, as nothing comes in meanwhile. One of the controller's own
## counts at once, as nothing else has use for it.
func hear(one: Dictionary, button: int, down: bool) -> void:
	if tells:
		heard.call(one.pad, button, down)
	elif down and not one.pad.own and UchiiButton.key_of(UchiiButton.of_pad(one.pad.id)) == button:
		held.call(UchiiButton.KEY + str(button), false, one.pad.id)
	_lock.lock()
	if down:
		one.down[button] = true
	else:
		one.down.erase(button)
	for what: String in [PanelHold.BOTH, PanelHold.GUIDE]:
		if what == PanelHold.BOTH and (one.since.has(what) or is_held(what, one.down)):
			one.both_at = Time.get_ticks_msec()
		if not is_held(what, one.down):
			one.since.erase(what)
		elif not one.since.has(what):
			var at := Time.get_ticks_usec()
			one.since[what] = at
			# Ahead of pictures and downloads, or the panel opens late.
			WorkerThreadPool.add_task(_wait.bind(one, what, at), true)
	_lock.unlock()


## Alone: the Xbox button with another one is a shortcut of Steam's.
static func is_held(what: String, down: Dictionary) -> bool:
	return down.size() == 2 and down.has(VIEW) and down.has(MENU) if what == PanelHold.BOTH else down.size() == 1 and down.has(GUIDE)


## What Steam's copy says now comes from a controller that we hear ourselves.
func _is_of_another() -> bool:
	return _open.values().any(func(o: Dictionary) -> bool: return not o.pad.own and (o.since.has(PanelHold.BOTH) or Time.get_ticks_msec() - o.both_at < LATER))


## It may have had to wait for a free worker, and that time counts.
func _wait(one: Dictionary, what: String, at: int) -> void:
	OS.delay_msec(maxi(PanelHold.LONG - (Time.get_ticks_usec() - at) / 1000, 0))
	_lock.lock()
	var still: bool = one.since.get(what, -1) == at
	if still and one.pad.copy and _is_of_another():
		still = false
	_lock.unlock()
	if still:
		held.call(what, one.pad.own, one.pad.id)
