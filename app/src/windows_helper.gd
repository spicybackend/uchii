class_name WindowsHelper
## Asks Windows for what Godot cannot: volume, brightness, power mode, battery
## and sleep. A small program beside uchii.exe does it, see helper/windows.c.

## Seconds a battery's charge is good for.
const FRESH := 20

static var _battery := [-1, false, -1]
static var _asked := -FRESH * 1000
static var _path := ""


static func is_here() -> bool:
	return OS.get_name() == "Windows" and FileAccess.file_exists(path())


static func path() -> String:
	if _path == "":
		_path = OS.get_executable_path().get_base_dir() + "/uchii-helper.exe"
	return _path


## Takes a moment: for a worker.
static func run(arguments: PackedStringArray) -> String:
	var out := []
	return out[0] if is_here() and OS.execute(path(), arguments, out) == 0 and not out.is_empty() else ""


## What `status` prints: `{ volume, muted, brightness, power, powers, sleeps,
## battery }`, with -1 or empty for what this computer has not.
static func read(said: String) -> Dictionary:
	var got := {"volume": -1.0, "muted": false, "brightness": -1.0, "power": "", "powers": [] as Array[String], "sleeps": false, "battery": [-1, false, -1]}
	for line in said.split("\n"):
		var p := line.strip_edges().split(" ")
		match p[0]:
			"volume" when p.size() == 3:
				got.volume = clampf(p[1].to_float(), 0.0, 1.0)
				got.muted = p[2] == "muted"
			"brightness" when p.size() == 2: got.brightness = clampf(p[1].to_int() / 100.0, 0.0, 1.0)
			"power" when p.size() == 2:
				got.power = p[1]
				got.powers.assign(SystemControl.POWER.keys())
			"sleep": got.sleeps = true
			"battery" when p.size() == 4:
				var plugged := p[2] == "plugged"
				got.battery = [clampi(p[1].to_int(), 0, 100), plugged, -1 if plugged else mini(p[3].to_int(), 99 * 60)]
	return got


## `[percent, charging, minutes left]` as it was a moment ago. Asking takes too
## long for the picture, so a worker does, and the next look has the answer.
static func battery() -> Array:
	if Time.get_ticks_msec() - _asked > FRESH * 1000 and is_here():
		_asked = Time.get_ticks_msec()
		WorkerThreadPool.add_task(func() -> void:
			_keep.call_deferred(read(run(["status"])).battery))
	return _battery


static func _keep(now: Array) -> void:
	_battery = now
