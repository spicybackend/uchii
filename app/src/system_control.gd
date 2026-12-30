class_name SystemControl
extends Node
## Volume, brightness, power mode and sleep. On Windows a small program of ours
## does it, see WindowsHelper. SteamOS Manager takes no power changes
## from programs that Steam started, so there that row does not show.
## Reads and writes happen on a worker, so
## the picture never stops, and only the last of many quick changes is sent.

signal changed

const POWER := {"low-power": "Quiet", "balanced": "Balanced", "performance": "Performance"}

## 0 to 1, or -1 when this computer does not offer it.
var volume := -1.0
var muted := false
var brightness := -1.0
var power := ""
var powers: Array[String] = []
var can_sleep := OS.get_name() == "Linux"

var _light := ""
var _light_max := 1
var _todo := {}
var _busy := false


func read() -> void:
	if WindowsHelper.is_here():
		WorkerThreadPool.add_task(func() -> void:
			_got.call_deferred(WindowsHelper.read(WindowsHelper.run(["status"]))))
	if OS.get_name() != "Linux":
		return
	WorkerThreadPool.add_task(func() -> void:
		var got := {"volume": -1.0, "muted": false, "brightness": -1.0, "power": "", "powers": [] as Array[String], "light": "", "max": 1, "sleeps": true}
		var out := _run("wpctl", ["get-volume", "@DEFAULT_AUDIO_SINK@"])
		if out.begins_with("Volume: "):
			got.volume = clampf(out.get_slice(" ", 1).to_float(), 0.0, 1.0)
			got.muted = out.contains("MUTED")
		var root := SystemStatus.sys() + "/class/backlight"
		for d in DirAccess.get_directories_at(root) if DirAccess.dir_exists_absolute(root) else PackedStringArray():
			var top := brightest(root + "/" + d)
			var f := FileAccess.open(root + "/" + d + "/brightness", FileAccess.READ_WRITE)
			if f and top > 0:
				got.light = root + "/" + d + "/brightness"
				got.max = top
				got.brightness = to_eye(float(f.get_line()) / top)
				break
		for line in _run("steamosctl", ["get-available-performance-profiles"]).split("\n"):
			var p := line.trim_prefix("- ").strip_edges()
			if POWER.has(p):
				got.powers.append(p)
		got.powers.sort_custom(func(a: String, b: String) -> bool: return POWER.keys().find(a) < POWER.keys().find(b))
		if not got.powers.is_empty():
			got.power = _run("steamosctl", ["get-performance-profile"]).get_slice(":", 1).strip_edges()
		_got.call_deferred(got))


## Only the first line: Linux says such a file is longer than it is, and the
## rest is whatever was in memory, digits too.
static func brightest(light: String) -> int:
	return int(SystemStatus._line(light + "/max_brightness"))


## The eye sees half the light as much more than half as bright.
static func to_eye(light: float) -> float:
	return pow(clampf(light, 0.0, 1.0), 1 / 2.2)


static func to_light(eye: float) -> float:
	return pow(clampf(eye, 0.0, 1.0), 2.2)


func set_volume(to: float) -> void:
	volume = clampf(to, 0.0, 1.0)
	muted = false
	_send("volume", func() -> void:
		if WindowsHelper.is_here():
			WindowsHelper.run(["volume", "%.2f" % volume])
			return
		_run("wpctl", ["set-mute", "@DEFAULT_AUDIO_SINK@", "0"])
		_run("wpctl", ["set-volume", "@DEFAULT_AUDIO_SINK@", "%.2f" % volume]))


func set_brightness(to: float) -> void:
	# Never fully dark: there would be nothing left to see to turn it up again.
	brightness = clampf(to, 0.1, 1.0)
	_send("brightness", func() -> void:
		if WindowsHelper.is_here():
			WindowsHelper.run(["brightness", str(roundi(brightness * 100))])
			return
		var f := FileAccess.open(_light, FileAccess.READ_WRITE)
		if f:
			f.store_string(str(maxi(1, roundi(to_light(brightness) * _light_max)))))


func set_power(to: String) -> void:
	power = to
	_send("power", func() -> void:
		if WindowsHelper.is_here():
			WindowsHelper.run(["power", power])
		else:
			_run("steamosctl", ["set-performance-profile", power]))


func sleep() -> void:
	if WindowsHelper.is_here():
		WorkerThreadPool.add_task(func() -> void: WindowsHelper.run(["sleep"]))
		return
	OS.create_process("systemctl", ["suspend"])


func _got(g: Dictionary) -> void:
	volume = g.volume
	muted = g.muted
	brightness = g.brightness
	power = g.power
	powers = g.powers
	can_sleep = g.sleeps
	_light = g.get("light", "")
	_light_max = g.get("max", 1)
	changed.emit()


func _send(what: String, how: Callable) -> void:
	_todo[what] = how
	changed.emit()
	_next()


func is_busy() -> bool:
	return _busy or not _todo.is_empty()


func _next() -> void:
	if _busy or _todo.is_empty():
		return
	_busy = true
	var what: String = _todo.keys()[0]
	var how: Callable = _todo[what]
	_todo.erase(what)
	WorkerThreadPool.add_task(func() -> void:
		how.call()
		_sent.call_deferred())


func _sent() -> void:
	_busy = false
	_next()


static func _run(program: String, arguments: Array) -> String:
	var out := []
	var all := PackedStringArray(["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", program] + arguments)
	return out[0] if OS.execute("env", all, out) == 0 and not out.is_empty() else ""
