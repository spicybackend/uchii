class_name SystemStatus
## The clock and the battery.

const PREF := "look/clock_24"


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


static func is_evening() -> bool:
	var h: int = Time.get_time_dict_from_system().hour
	return h >= 19 or h < 7


## `[percent, charging]`, percent -1 without a battery.
static func battery(from := sys() + "/class/power_supply") -> Array:
	if OS.get_name() == "Windows":
		return WindowsHelper.battery().slice(0, 2)
	if OS.get_name() != "Linux" or not DirAccess.dir_exists_absolute(from):
		return [-1, false]
	for d in DirAccess.get_directories_at(from):
		var dir := from + "/" + d
		# Controllers and mice report a battery too, with the scope "Device".
		if _line(dir + "/type") == "Battery" and _line(dir + "/scope") != "Device":
			var p := _line(dir + "/capacity")
			if p.is_valid_int():
				return [int(p), _line(dir + "/status") in ["Charging", "Full"]]
	return [-1, false]


## Until the battery is empty, -1 while charging or when nobody knows.
static func minutes_left(from := sys() + "/class/power_supply") -> int:
	if OS.get_name() == "Windows":
		return WindowsHelper.battery()[2]
	if OS.get_name() != "Linux" or not DirAccess.dir_exists_absolute(from):
		return -1
	for d in DirAccess.get_directories_at(from):
		var dir := from + "/" + d
		if _line(dir + "/type") != "Battery" or _line(dir + "/scope") == "Device" or _line(dir + "/status") != "Discharging":
			continue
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
