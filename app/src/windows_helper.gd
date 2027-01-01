class_name WindowsHelper
## Asks Windows for what Godot cannot: volume, brightness, power mode, battery
## and sleep. A small program beside uchii.exe does it, see helper/windows.c.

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


## What `status` prints, or one part of it: `{ volume, muted, brightness, power, powers, sleeps,
## battery }`, with -1 or empty for what this computer has not.
static func read(said: String) -> Dictionary:
	var got := {"volume": -1.0, "muted": false, "brightness": -1.0, "power": "", "powers": [] as Array[String], "sleeps": false, "battery": SystemStatus.NO_POWER}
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
				var plugged := p[2] != "used"
				got.battery = [clampi(p[1].to_int(), 0, 100), p[2] == "charging", plugged, -1 if plugged else mini(p[3].to_int(), 99 * 60)]
	return got
