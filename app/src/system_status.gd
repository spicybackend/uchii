class_name SystemStatus
## The clock and the battery.

const PREF := "look/clock_24"
## What `power` says without a battery.
const NO_POWER := [-1, false, false, -1]


## The time as the player wants it: "7:05 pm" or "19:05".
static func clock(t: Dictionary) -> String:
	return digits(t) if Prefs.read(PREF) else "%s %s" % [digits(t), "am" if t.hour < 12 else "pm"]


## The same without am and pm, for a clock that has no room for it.
static func digits(t: Dictionary) -> String:
	return "%02d:%02d" % [t.hour, t.minute] if Prefs.read(PREF) else "%d:%02d" % [(t.hour + 11) % 12 + 1, t.minute]


## Where Linux describes the hardware; another folder in tests.
static func sys() -> String:
	var custom := OS.get_environment("UCHII_SYS_DIR")
	return custom if custom != "" else "/sys"


## `[percent, charging, plugged in, minutes left]`. Percent is -1 without a
## battery, the minutes while it is plugged in or when nobody knows. A full
## battery, or one that is held at 80%, is plugged in and not charging. Takes a
## moment on Windows.
static func power(from := sys() + "/class/power_supply") -> Array:
	if OS.get_name() == "Windows":
		return WindowsHelper.read(WindowsHelper.run(["battery"])).battery
	if OS.get_name() != "Linux" or not DirAccess.dir_exists_absolute(from):
		return NO_POWER
	var battery := ""
	var plugs := {}
	for d in DirAccess.get_directories_at(from):
		var dir := from + "/" + d
		# Controllers and mice report a battery too, with the scope "Device".
		if _line(dir + "/scope") == "Device":
			continue
		var type := _line(dir + "/type")
		if type == "Battery":
			if battery == "" and _line(dir + "/capacity").is_valid_int():
				battery = dir
		elif type in ["Mains", "USB"]:
			plugs[type] = plugs.get(type, false) or _line(dir + "/online").to_int() > 0
	if battery == "":
		return NO_POWER
	var status := _line(battery + "/status")
	# The charger knows first, and a battery can say "Full" a while after it is
	# gone. A USB port counts only where nothing else tells: some say they are
	# online with a mouse in them.
	var plugged: bool = status == "Charging" or plugs.get("Mains", plugs.get("USB", status in ["Full", "Not charging"]))
	return [int(_line(battery + "/capacity")), status == "Charging", plugged, _minutes_left(battery) if status == "Discharging" and not plugged else -1]


static func _minutes_left(dir: String) -> int:
	for pair: Array in [["energy_now", "power_now"], ["charge_now", "current_now"]]:
		var have := absf(_line(dir + "/" + pair[0]).to_float())
		var use := absf(_line(dir + "/" + pair[1]).to_float())
		if have > 0 and use > 0:
			return mini(int(have / use * 60), 99 * 60)
	return -1


static func _line(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_line().strip_edges() if f else ""
