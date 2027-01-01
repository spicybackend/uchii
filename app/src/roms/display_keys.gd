class_name DisplayKeys
## How the Display page changes a game that runs. The emulators have keys for
## it, and each press goes one step on. Here is which step leads where, and
## which key it is.
##
## The keys are only set up once the player has been on that page: until then
## every emulator starts exactly as it did before there was one.

const OPENED := "display/opened"
## From a step to its key, as the X server counts them, see InGame.
const KEYS := {
	"pcsx2": {"up": 96, "down": 95, "effect": 73, "shape": 72, "flicker": 71},
	"dolphin": {"up": 35, "down": 34, "shape": 51},
	"melonds": {"first": 76, "large": 95},
	"azahar": {"layout": 76, "large": 75},
}
const PCSX2 := {
	"IncreaseUpscaleMultiplier": "Keyboard/F12", "DecreaseUpscaleMultiplier": "Keyboard/F11", "CycleTVShader": "Keyboard/F7",
	"CycleAspectRatio": "Keyboard/F6", "CycleInterlaceMode": "Keyboard/F5",
}
const PCSX2_FOR := {
	"resolution": ["IncreaseUpscaleMultiplier", "DecreaseUpscaleMultiplier"], "effect": ["CycleTVShader"], "shape": ["CycleAspectRatio"], "flicker": ["CycleInterlaceMode"],
}
## Dolphin looks at the keyboard itself, and hears nothing while our panel has
## it. It can also read a pipe, which acts like a controller of its own.
const PIPE := "uchii"
const DOLPHIN := {
	"Internal Resolution/Increase IR": ["up", "A", "RBRACKET"], "Internal Resolution/Decrease IR": ["down", "B", "LBRACKET"], "Graphics Toggles/Toggle Aspect Ratio": ["shape", "X", "BACKSLASH"],
}
const DOLPHIN_FOR := {"resolution": ["Internal Resolution/Increase IR", "Internal Resolution/Decrease IR"], "shape": ["Graphics Toggles/Toggle Aspect Ratio"]}
## Qt's numbers for F10 and F11.
const MELONDS := {"first": ["HK_SwapScreens", 0x01000039], "large": ["HK_SwapScreenEmphasis", 0x0100003a]}
const AZAHAR := {"layout": ["Toggle%20Screen%20Layout", "F10"], "large": ["Swap%20Screens", "F9"]}

## What each of these goes through, in its order.
const ROUND := {
	"pcsx2 shape": ["Stretch", "Auto 4:3/3:2", "4:3", "16:9", "10:7"],
	"pcsx2 effect": ["0", "1", "2", "3", "4", "5", "6", "7"],
	"pcsx2 flicker": ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"],
	"dolphin shape": ["0", "1", "2", "3"],
	"melonds first": ["false", "true"],
	"melonds large": ["1", "2"],
	"azahar layout": ["0", "1", "2", "3"],
	"azahar large": ["false", "true"],
}


# ---- the steps


## The next one on the way to `to`, or "" when it is there or no way leads there.
static func step(id: String, option: String, from: Variant, to: Variant) -> String:
	if from == null or to == null or from == to:
		return ""
	if option == "resolution":
		var a: float = str(from).to_float()
		var b: float = str(to).to_float()
		if a < 1.0 or b < 1.0 or a != roundf(a) or b != roundf(b):
			return ""
		return "up" if b > a else "down"
	var all: Array = ROUND.get("%s %s" % [id, option], [])
	return option if from in all and to in all else ""


## Where that step leads.
static func after(id: String, option: String, from: String, which: String) -> String:
	if option == "resolution":
		return str(maxi(1, int(from) + (1 if which == "up" else -1)))
	var all: Array = ROUND["%s %s" % [id, option]]
	return all[(all.find(from) + 1) % all.size()]


# ---- set up at a start


## The options that can change while the game runs, after their keys are in the
## emulator's settings. A key the player gave to something stays theirs.
static func set_up(id: String, dir: String) -> Array:
	if not Prefs.read(OPENED):
		return []
	match id:
		"pcsx2": return _pcsx2(dir + DisplayFiles.FILES.pcsx2)
		"dolphin": return _dolphin(dir + "/user/Config/Hotkeys.ini", dir)
		"melonds": return _melonds(dir + DisplayFiles.FILES.melonds)
		"azahar": return _azahar(dir + DisplayFiles.FILES.azahar)
	return []


static func _pcsx2(file: String) -> Array:
	var taken := _section(file, "Hotkeys")
	var ours := {}
	for key: String in PCSX2:
		if _is_free(taken, key, PCSX2[key]):
			ours[key] = PCSX2[key]
	EmulatorFiles.ini(file, {}, {"Hotkeys": ours})
	return _all_of(PCSX2_FOR, ours)


static func _dolphin(file: String, dir: String) -> Array:
	var taken := _section(file, "Hotkeys")
	var is_here := WindowsEmulators.is_here()
	if not is_here and not _make_pipe(dir + "/user/Pipes/" + PIPE):
		return []
	var ours := {}
	for key: String in DOLPHIN:
		var to: String = DOLPHIN[key][2] if is_here else "`Pipe/0/%s:Button %s`" % [PIPE, DOLPHIN[key][1]]
		if _is_free(taken, key, to):
			ours[key] = to
	EmulatorFiles.ini(file, {"Hotkeys": SpeedUp.dolphin_first()}, {"Hotkeys": ours})
	return _all_of(DOLPHIN_FOR, ours)


static func _melonds(file: String) -> Array:
	const PART := "Instance0.Keyboard"
	var taken := _section(file, PART)
	var ours := {}
	var out := []
	for option: String in MELONDS:
		var key: String = MELONDS[option][0]
		var to := str(MELONDS[option][1])
		if (str(taken.get(key, "-1")) in ["-1", to]) and _is_free(taken.merged({key: ""}, true), key, to):
			ours[key] = to
			out.append(option)
	EmulatorFiles.ini(file, {}, {PART: ours})
	return out


## Those two are its own from the start. It only has to go through the layouts
## that we know, as one of the others opens a second window.
static func _azahar(file: String) -> Array:
	var out := []
	for option: String in AZAHAR:
		var key := "Shortcuts\\Main%%20Window\\%s\\KeySeq" % AZAHAR[option][0]
		if EmulatorFiles.read(file, "UI", key) in [null, AZAHAR[option][1]]:
			out.append(option)
	EmulatorFiles.ini(file, {}, {"Layout": {"layouts_to_cycle": "0, 1, 2, 3", "layouts_to_cycle\\default": "false"}}, "=")
	return out


## `needs`: `{ option: [names of its keys] }`.
static func _all_of(needs: Dictionary, ours: Dictionary) -> Array:
	return needs.keys().filter(func(option: String) -> bool: return needs[option].all(func(key: String) -> bool: return ours.has(key)))


static func _is_free(taken: Dictionary, name_: String, key: String) -> bool:
	for other: String in taken:
		if other != name_ and taken[other] == key:
			return false
	return str(taken.get(name_, "")) in ["", key]


static func _section(file: String, section: String) -> Dictionary:
	var out := {}
	var is_in := false
	for line in FileAccess.get_file_as_string(file).replace("\r", "").split("\n") if FileAccess.file_exists(file) else PackedStringArray():
		if line.begins_with("["):
			is_in = line.strip_edges() == "[%s]" % section
		elif is_in and line.contains("="):
			out[line.get_slice("=", 0).strip_edges()] = line.substr(line.find("=") + 1).strip_edges()
	return out


## Anew, so that nothing old is in it.
static func _make_pipe(at: String) -> bool:
	DirAccess.make_dir_recursive_absolute(at.get_base_dir())
	DirAccess.remove_absolute(at)
	return OS.execute("mkfifo", ["-m", "600", ButtonMap.for_shell(at)]) == 0
