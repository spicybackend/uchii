class_name PauseKeys
## What the emulators need in their settings so that a game can stand still
## while the quick settings are open, see GamePause. Written at a start, only
## while the player wants that. What was there before is noted, and comes back
## for the first start without it, see FastSpeed.keep.

## Azahar's own way to stop without the focus never goes on again (2127.1.1),
## and Cemu has none.
const HERE := ["retroarch", "pcsx2", "dolphin", "ppsspp", "melonds", "azahar"]
const ON_WINDOWS := ["retroarch", "pcsx2", "dolphin", "ppsspp"]
const NOTE := "/pause.json"
const FILES := {
	"retroarch": "/config/retroarch/retroarch.cfg", "pcsx2": "/data/PCSX2/inis/PCSX2.ini", "dolphin": "/user/Config/Hotkeys.ini",
	"ppsspp": "/memstick/PSP/SYSTEM/controls.ini", "melonds": "/config/melonDS/melonDS.toml", "azahar": "/config/azahar-emu/qt-config.ini",
}
## On Windows each has a setting to stop as long as another window is in front.
## By the file, its section, the key and the value.
const FOCUS := {
	"retroarch": ["/config/retroarch/retroarch.cfg", "", "pause_nonactive", "\"true\""],
	"pcsx2": ["/data/PCSX2/inis/PCSX2.ini", "UI", "PauseOnFocusLoss", "true"],
	"dolphin": ["/user/Config/Dolphin.ini", "Interface", "PauseOnFocusLost", "True"],
	"ppsspp": ["/memstick/PSP/SYSTEM/ppsspp.ini", "General", "PauseOnLostFocus", "True"],
}
const DOLPHIN := "General/Toggle Pause"
const DOLPHIN_PIPE := "`Pipe/0/%s:Button %s`" % [DisplayKeys.PIPE, GamePause.PIPE_BUTTON]
const PCSX2 := ["TogglePause", "Keyboard/Space"]
## Qt's number for Insert. The keys from F1 to F12 all do something there.
const MELONDS := ["HK_Pause", "16777222"]
const MELONDS_PART := "Instance0.Keyboard"
## The keyboard's F8.
const PPSSPP := ["Pause (no menu)", "1-138"]
const AZAHAR := ["Shortcuts\\Main%20Window\\Continue\\Pause%20Emulation\\KeySeq", "F4"]


static func names(all := ON_WINDOWS if WindowsEmulators.is_here() else HERE) -> String:
	var out := all.map(func(id: String) -> String: return Emulators.ALL[id].name)
	return ", ".join(out.slice(0, -1)) + " and " + out[-1]


## Once the emulator's settings are there, at each start. Whether a game can
## stand still in it now.
static func set_up(id: String, dir: String, on: bool, windows := WindowsEmulators.is_here()) -> bool:
	if windows:
		return _by_focus(id, dir, on)
	if id not in HERE:
		return false
	var file: String = dir + FILES[id]
	var note := dir + NOTE
	if not on:
		FastSpeed.keep(note, file, {})
		return false
	match id:
		"dolphin":
			var pipe := "%s/user/Pipes/%s" % [dir, DisplayKeys.PIPE]
			if not DisplayKeys._make_pipe(pipe):
				return false
			EmulatorFiles.ini(file, {"Hotkeys": SpeedUp.dolphin_first()}, {})
			FastSpeed.keep(note, file, {"Hotkeys": {DOLPHIN: _also(EmulatorFiles.read(file, "Hotkeys", DOLPHIN), DOLPHIN_PIPE, " | ")}})
		"ppsspp":
			var taken := DisplayKeys._section(file, "ControlMapping")
			if taken.keys().any(func(key: String) -> bool: return key != PPSSPP[0] and PPSSPP[1] in Array(taken[key].split(","))):
				return _none(note, file)
			if not taken.is_empty() and PPSSPP[1] not in Array(str(taken.get(PPSSPP[0], "")).split(",")):
				FastSpeed.keep(note, file, {"ControlMapping": {PPSSPP[0]: _also(taken.get(PPSSPP[0]), PPSSPP[1], ",")}})
		"pcsx2":
			if not DisplayKeys._is_free(DisplayKeys._section(file, "Hotkeys"), PCSX2[0], PCSX2[1]):
				return _none(note, file)
			FastSpeed.keep(note, file, {"Hotkeys": {PCSX2[0]: PCSX2[1]}})
		"melonds":
			var taken := DisplayKeys._section(file, MELONDS_PART)
			if str(taken.get(MELONDS[0], "-1")) not in ["-1", MELONDS[1]] or not DisplayKeys._is_free(taken.merged({MELONDS[0]: ""}, true), MELONDS[0], MELONDS[1]):
				return _none(note, file)
			FastSpeed.keep(note, file, {MELONDS_PART: {MELONDS[0]: MELONDS[1]}})
		"azahar":
			# That one is its own from the start.
			return EmulatorFiles.read(file, "UI", AZAHAR[0]) in [null, AZAHAR[1]]
	return true


## The player has that key for something else.
static func _none(note: String, file: String) -> bool:
	FastSpeed.keep(note, file, {})
	return false


## `ours` beside what is there, once.
static func _also(here: Variant, ours: String, between: String) -> String:
	var was := str(here) if here != null else ""
	if was.ends_with(ours):
		return was
	return ours if was.strip_edges() == "" else was + between + ours


static func _by_focus(id: String, dir: String, on: bool) -> bool:
	if not FOCUS.has(id):
		return false
	var f: Array = FOCUS[id]
	FastSpeed.keep(dir + NOTE, dir + f[0], {f[1]: {f[2]: f[3]}} if on else {})
	return on
