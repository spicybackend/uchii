class_name FastSpeed
## How fast emulated games run while they fast forward. Each emulator has a
## setting of its own for that, which it reads when it starts. On "Fastest"
## Uchii leaves that alone, so what the player set in the emulator counts.
## Dolphin is not here: its button only takes the limit away.

const PREF := "controls/fast_speed"
const FASTEST := 0.0
const ALL: Array[float] = [FASTEST, 1.25, 1.5, 2.0, 2.5, 3.0]
## The settings file of each, in its folder.
const FILES := {
	"retroarch": "/config/retroarch/retroarch.cfg",
	"pcsx2": "/data/PCSX2/inis/PCSX2.ini",
	"ppsspp": "/memstick/PSP/SYSTEM/ppsspp.ini",
	"melonds": "/config/melonDS/melonDS.toml",
}
## What was there before ours, for when the player goes back to "Fastest".
const NOTE := "/fast_speed.json"
const NOTE_BUTTONS := "/fast_speed_buttons.json"


static func chosen() -> float:
	var speed: float = Prefs.read(PREF)
	return speed if speed in ALL else FASTEST


static func choose_next() -> void:
	Prefs.write(PREF, ALL[(ALL.find(chosen()) + 1) % ALL.size()])


static func words(speed: float) -> String:
	return "Fastest" if speed == FASTEST else str(speed).trim_suffix(".0") + "x"


## For the page about fast forward.
static func row() -> Array:
	var names := FILES.keys().map(func(id: String) -> String: return Emulators.ALL[id].name)
	return ["speed", "gauge", "Speed", words(chosen()), {"below": "Only in %s and %s" % [", ".join(names.slice(0, -1)), names[-1]]}]


## Once the emulator's settings file is there, at each start.
static func set_up(id: String, dir: String, speed: float) -> void:
	if FILES.has(id):
		keep(dir + NOTE, dir + FILES[id], settings(id, dir, speed))


## `{ section: { key: value } }`, empty on "Fastest".
static func settings(id: String, dir: String, speed: float) -> Dictionary:
	if speed == FASTEST:
		return {}
	match id:
		"retroarch": return {"": {"fastforward_ratio": "\"%s\"" % speed}}
		"pcsx2": return {"Framerate": {"TurboScalar": str(speed)}}
		"melonds":
			# It counts pictures in a second, and the player can change what is normal.
			var normal := str(EmulatorFiles.read(dir + FILES.melonds, "", "TargetFPS")).to_float()
			return {"": {"FastForwardFPS": str((normal if normal > 1.0 else 60.0) * speed)}}
		"ppsspp":
			# Older versions have the first names, in pictures a second. The
			# second speed is off, or the button would go round three. The one
			# with Analog is what RT does there by itself.
			var pictures := str(roundi(speed * 60))
			var percent := str(roundi(speed * 100))
			return {"Graphics": {"FrameRate": pictures, "FrameRate2": "-1", "AnalogFrameRate": pictures, "AltSpeedPercent": percent, "AltSpeedPercent2": "-1", "AnalogAltSpeedPercent": percent}}
	return {}


## Sets `values` in `file` and notes what was there. What is not among them any
## more gets that back, unless the player changed it in the emulator meanwhile.
##
## The note, `{ section: { key: [before, ours, ...] } }`, is all that knows what
## the player had. So it goes first, and only when the file really has the values.
## On a full drive, or while somebody holds the file, all stays for the next start.
static func keep(note: String, file: String, values: Dictionary) -> void:
	if values.is_empty() and not FileAccess.file_exists(note):
		return
	var was: Variant = SafeFile.json_or_null(note)
	var all: Variant = EmulatorFiles.text(file)
	if was == null or all == null:
		return
	var now := {}
	var put := {}
	# Until the file is written it can have either of ours.
	var both: Dictionary = was.duplicate(true)
	for section: String in was:
		put[section] = {}
		for key: String in was[section]:
			if not values.get(section, {}).has(key) and _is_ours(EmulatorFiles.read_in(all, section, key), was[section][key]):
				put[section][key] = was[section][key][0]
	for section: String in values:
		now[section] = {}
		put.get_or_add(section, {}).merge(values[section], true)
		for key: String in values[section]:
			var here: Variant = EmulatorFiles.read_in(all, section, key)
			var old: Variant = was.get(section, {}).get(key)
			var is_ours: bool = old != null and _is_ours(here, old)
			now[section][key] = [old[0] if is_ours else here, values[section][key]]
			both.get_or_add(section, {})[key] = now[section][key] + (old.slice(1) if is_ours else [])
	if not now.is_empty() and not EmulatorFiles.write(note, JSON.stringify(both)):
		return
	if (FileAccess.file_exists(file) or not values.is_empty()) and not EmulatorFiles.ini(file, {}, put):
		return
	if now.is_empty():
		DirAccess.remove_absolute(note)
	elif now != both:
		EmulatorFiles.write(note, JSON.stringify(now))


static func _is_ours(here: Variant, noted: Array) -> bool:
	return noted.slice(1).any(func(v: Variant) -> bool: return _same(here, v))


## Emulators write a number in their own way: 2, 2.0 or "2.000000".
static func _same(a: Variant, b: Variant) -> bool:
	if a == null or b == null:
		return a == b
	var x := str(a).trim_prefix("\"").trim_suffix("\"")
	var y := str(b).trim_prefix("\"").trim_suffix("\"")
	return is_equal_approx(x.to_float(), y.to_float()) if x.is_valid_float() and y.is_valid_float() else x == y
