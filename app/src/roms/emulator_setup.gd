class_name EmulatorSetup
## Uchii's own settings for each emulator, in user://emulators/<id>: full
## screen, the controller, the BIOS files, saves in user://saves/<system>, and
## no questions at the first start. Each function writes what is needed and
## returns the arguments for one game.
##
## How each emulator is told to use another folder was checked in its source
## and tried with its Flatpak, see NOTES.md.


## What a start needs to know.
class Start:
	var game: Game
	## The game's file with every link followed: a sandbox sees only that.
	var rom := ""
	## The RetroArch core to use.
	var core := ""
	## Full paths of user://emulators/<id> and user://saves.
	var dir := ""
	var saves := ""
	var is_flatpak := false
	## The first controller: its name and SDL's number for its kind.
	var pad := ""
	var pad_guid := ""
	var known: Array[Bios.Entry] = []
	var bios := {}
	## The settings file of a border around the game, see Borders, or "".
	var border := ""
	## The buttons for running fast, see SpeedUp.chosen.
	var fast := {}
	## The button all shortcuts are held with, "" when all are off.
	var hold := ""
	## And how fast, see FastSpeed.
	var speed := FastSpeed.FASTEST
	## The state to start with, see RomResume, or -1.
	var slot := -1
	## RetroArch saves the game when it ends, see KeptState.
	var keeps := false


const SYSTEMS := {"ppsspp": ["psp"], "pcsx2": ["ps2"], "dolphin": ["gc", "wii"], "azahar": ["n3ds"], "cemu": ["wiiu"], "melonds": ["nds"]}


static func arguments(id: String, s: Start) -> PackedStringArray:
	var out := _arguments(id, s)
	FastSpeed.set_up(id, s.dir, s.speed)
	return out


static func _arguments(id: String, s: Start) -> PackedStringArray:
	for folder: String in ["config", "data", "cache"]:
		DirAccess.make_dir_recursive_absolute(s.dir + "/" + folder)
	match id:
		"retroarch": return RetroArchSetup.arguments(s)
		"ppsspp": return _ppsspp(s)
		"pcsx2": return _pcsx2(s)
		"dolphin": return _dolphin(s)
		"azahar": return _azahar(s)
		"cemu": return _cemu(s)
		"melonds": return _melonds(s)
	return PackedStringArray([s.rom])


## What SDL calls a controller as a gamepad, which Dolphin goes by. Behind Steam
## Input Godot tells the name Steam has for the real one instead. The number has
## the maker (28de, Valve) and the product (11ff) with their bytes turned round.
static func pad_name(name: String, guid: String) -> String:
	return "Steam Virtual Gamepad" if guid.substr(8, 4) == "de28" and guid.substr(16, 4) == "ff11" else name


## The program inside a Flatpak. Some have a script around it that shows a
## message of its own when the emulator is ended from outside.
static func program_in_flatpak(id: String) -> PackedStringArray:
	return PackedStringArray({
		"retroarch": ["retroarch"], "ppsspp": ["PPSSPPSDL"], "pcsx2": ["pcsx2-qt"], "dolphin": ["dolphin-emu"],
		"azahar": ["prlimit", "--nofile=8192", "azahar"], "cemu": ["Cemu_relwithdebinfo"], "melonds": ["melonDS"],
	}[id])


## It knows the usual controllers by itself.
static func _ppsspp(s: Start) -> PackedStringArray:
	var stick := s.dir + "/memstick"
	EmulatorFiles.lead(stick + "/PSP/SAVEDATA", s.saves + "/psp/SAVEDATA")
	EmulatorFiles.lead(stick + "/PSP/PPSSPP_STATE", s.saves + "/psp/states")
	EmulatorFiles.ini(stick + "/PSP/SYSTEM/ppsspp.ini", {"General": {"FirstRun": "False", "CheckForNewVersion": "False"}}, {})
	var controls := stick + "/PSP/SYSTEM/controls.ini"
	var limited := s.speed != FastSpeed.FASTEST
	_mend_ppsspp(controls)
	if SpeedUp.is_due(s.dir, s.fast):
		EmulatorFiles.ini(controls, {"ControlMapping": SpeedUp.ppsspp_first()}, {"ControlMapping": SpeedUp.ppsspp(s.fast, limited)})
	FastSpeed.keep(s.dir + FastSpeed.NOTE_BUTTONS, controls, SpeedUp.ppsspp_limited(s.fast) if limited else {})
	return PackedStringArray(["--fullscreen", "--pause-menu-exit", "--memstick=" + stick, s.rom])


## Uchii 0.4.0 wrote Linux's numbers on Windows, and no controller worked.
static func _mend_ppsspp(controls: String) -> void:
	if not WindowsEmulators.is_here() or not FileAccess.file_exists(controls):
		return
	var good := {}
	for key: String in SpeedUp.PPSSPP_FIRST:
		if EmulatorFiles.read(controls, "ControlMapping", key) == SpeedUp.PPSSPP_FIRST[key] and SpeedUp.PPSSPP_FIRST[key] != SpeedUp.ppsspp_here(SpeedUp.PPSSPP_FIRST[key]):
			good[key] = SpeedUp.ppsspp_here(SpeedUp.PPSSPP_FIRST[key])
	if not good.is_empty():
		EmulatorFiles.ini(controls, {}, {"ControlMapping": good})


static func _pcsx2(s: Start) -> PackedStringArray:
	var bios := s.dir + "/bios"
	Bios.link(["ps2"], s.known, s.bios, bios)
	var file := Bios.for_ps2(s.game.path.get_file(), s.known, s.bios)
	for f: String in ["memcards", "states"]:
		DirAccess.make_dir_recursive_absolute(s.saves + "/ps2/" + f)
	var pad := {"Type": "DualShock2"}
	for pair: Array in [["Up", "DPadUp"], ["Right", "DPadRight"], ["Down", "DPadDown"], ["Left", "DPadLeft"], ["Triangle", "FaceNorth"], ["Circle", "FaceEast"], ["Cross", "FaceSouth"], ["Square", "FaceWest"],
		["Select", "Back"], ["Start", "Start"], ["L1", "LeftShoulder"], ["L2", "+LeftTrigger"], ["R1", "RightShoulder"], ["R2", "+RightTrigger"], ["L3", "LeftStick"], ["R3", "RightStick"],
		["LUp", "-LeftY"], ["LRight", "+LeftX"], ["LDown", "+LeftY"], ["LLeft", "-LeftX"], ["RUp", "-RightY"], ["RRight", "+RightX"], ["RDown", "+RightY"], ["RLeft", "-RightX"],
		["LargeMotor", "LargeMotor"], ["SmallMotor", "SmallMotor"]]:
		pad[pair[0]] = "SDL-0/" + pair[1]
	var always := {"Folders": {"Bios": bios, "MemoryCards": s.saves + "/ps2/memcards", "Savestates": s.saves + "/ps2/states"}}
	if file != "":
		always["Filenames"] = {"BIOS": file}
	if SpeedUp.is_due(s.dir, s.fast):
		always["Hotkeys"] = SpeedUp.pcsx2(s.fast)
	# It makes a folder PCSX2 in the one it is given.
	EmulatorFiles.ini(s.dir + "/data/PCSX2/inis/PCSX2.ini", {
		"UI": {"SettingsVersion": 1, "SetupWizardIncomplete": "false", "ConfirmShutdown": "false"},
		"AutoUpdater": {"CheckAtStartup": "false"},
		"InputSources": {"SDL": "true", "SDLControllerEnhancedMode": "false"},
		"Pad1": pad, "Hotkeys": SpeedUp.PCSX2_FIRST,
	}, always)
	return PackedStringArray(["-datapath", s.dir + "/data", "-fullscreen", "-batch", "-nogui", "--", s.rom])


## A controller of another kind than before has other names for its buttons, see
## SpeedUp.dolphin_names. What the player chose stays. SDL's names are there from
## Uchii 0.4.0, and from a first start without a controller, which names none.
static func _dolphin_moved(file: String, section: String, keys: Array, pad: String) -> Dictionary:
	var out := {}
	var device: Variant = EmulatorFiles.read(file, section, "Device")
	var before := "SDL/" if device == null else str(device)
	var now := SpeedUp.dolphin_pad(pad).begins_with("XInput/")
	if pad != "" and before.begins_with("SDL/" if now else "XInput/"):
		for key: String in keys:
			var had: Variant = EmulatorFiles.read(file, section, key)
			if had != null:
				out[key] = SpeedUp.dolphin_names(had, now)
	return out


static func _dolphin(s: Start) -> PackedStringArray:
	var user := s.dir + "/user"
	EmulatorFiles.lead(user + "/GC", s.saves + "/gc/memory-cards")
	EmulatorFiles.lead(user + "/Wii", s.saves + "/wii/nand")
	EmulatorFiles.lead(user + "/StateSaves", s.saves + "/gc/states")
	var main := user + "/Config/Dolphin.ini"
	# It tells Discord what is played unless it is told not to. Also in a file
	# from before Uchii knew that, but not where the player turned it on.
	var quiet := {} if FileAccess.file_exists(main) and FileAccess.get_file_as_string(main).contains("UseDiscordPresence") else {"General": {"UseDiscordPresence": "False"}}
	EmulatorFiles.ini(main, {
		"Analytics": {"PermissionAsked": "True", "Enabled": "False"},
		"Interface": {"ConfirmStop": "False", "UsePanicHandlers": "False"},
		"Display": {"Fullscreen": "True"},
		"AutoUpdate": {"UpdateTrack": ""},
	}, quiet)
	if WindowsEmulators.is_here():
		# Otherwise its picture goes black when our panel opens over it.
		EmulatorFiles.ini(user + "/Config/GFX.ini", {}, {"Settings": {"BorderlessFullscreen": "True"}})
	# It keeps the controller by name, so that has to be the one of now.
	var device := {"Device": SpeedUp.dolphin_pad(s.pad)}
	var gc := {"Buttons/A": "`Button S`", "Buttons/B": "`Button W`", "Buttons/X": "`Button E`", "Buttons/Y": "`Button N`", "Buttons/Z": "`Shoulder R`", "Buttons/Start": "Start",
		"Main Stick/Up": "`Left Y+`", "Main Stick/Down": "`Left Y-`", "Main Stick/Left": "`Left X-`", "Main Stick/Right": "`Left X+`",
		"C-Stick/Up": "`Right Y+`", "C-Stick/Down": "`Right Y-`", "C-Stick/Left": "`Right X-`", "C-Stick/Right": "`Right X+`",
		"Triggers/L": "`Trigger L`", "Triggers/R": "`Trigger R`", "Triggers/L-Analog": "`Trigger L`", "Triggers/R-Analog": "`Trigger R`",
		"D-Pad/Up": "`Pad N`", "D-Pad/Down": "`Pad S`", "D-Pad/Left": "`Pad W`", "D-Pad/Right": "`Pad E`", "Rumble/Motor": "Motor"}
	# A Wii Remote with a Nunchuk: the right stick points at the screen.
	var wii := {"Source": 1, "Extension": "Nunchuk", "Buttons/A": "`Button S`", "Buttons/B": "`Trigger R`", "Buttons/1": "`Button W`", "Buttons/2": "`Button N`", "Buttons/-": "Back", "Buttons/+": "Start", "Buttons/Home": "`Thumb R`",
		"D-Pad/Up": "`Pad N`", "D-Pad/Down": "`Pad S`", "D-Pad/Left": "`Pad W`", "D-Pad/Right": "`Pad E`",
		"IR/Up": "`Right Y+`", "IR/Down": "`Right Y-`", "IR/Left": "`Right X-`", "IR/Right": "`Right X+`", "Shake/X": "`Button E`", "Shake/Y": "`Button E`", "Shake/Z": "`Button E`",
		"Nunchuk/Buttons/C": "`Shoulder L`", "Nunchuk/Buttons/Z": "`Trigger L`",
		"Nunchuk/Stick/Up": "`Left Y+`", "Nunchuk/Stick/Down": "`Left Y-`", "Nunchuk/Stick/Left": "`Left X-`", "Nunchuk/Stick/Right": "`Left X+`", "Rumble/Motor": "Motor"}
	for one: Array in [["GCPad", gc], ["Wiimote", wii]]:
		var file := user + "/Config/%sNew.ini" % one[0]
		var section: String = one[0] + "1"
		var keys := {}
		for key: String in one[1]:
			keys[key] = SpeedUp.dolphin_here(str(one[1][key]), s.pad)
		var always := device.duplicate() if s.pad != "" else {}
		always.merge(_dolphin_moved(file, section, keys.keys(), s.pad))
		EmulatorFiles.ini(file, {section: keys}, {section: always})
	var hotkeys := user + "/Config/Hotkeys.ini"
	if FileAccess.file_exists(hotkeys) and EmulatorFiles.read(hotkeys, "Hotkeys", SpeedUp.DOLPHIN_UNDO) == null:
		# From before Uchii used it.
		EmulatorFiles.ini(hotkeys, {}, {"Hotkeys": {SpeedUp.DOLPHIN_UNDO: "F12"}})
	if WindowsEmulators.is_here() and FileAccess.file_exists(hotkeys) and EmulatorFiles.read(hotkeys, "Hotkeys", "Device") == SpeedUp.DOLPHIN_LINUX:
		# From Uchii 0.4.0: no key did anything.
		var all := SpeedUp.dolphin_first()
		all.merge(SpeedUp.dolphin({}, ""))
		var was := SpeedUp.dolphin_first(false)
		for key: String in was:
			# What the player chose stays.
			if EmulatorFiles.read(hotkeys, "Hotkeys", key) not in [null, was[key]]:
				all.erase(key)
		EmulatorFiles.ini(hotkeys, {}, {"Hotkeys": all})
	if SpeedUp.is_due(s.dir, s.fast):
		EmulatorFiles.ini(hotkeys, {"Hotkeys": SpeedUp.dolphin_first()}, {"Hotkeys": SpeedUp.dolphin(s.fast, s.pad)})
	return PackedStringArray(["-u", user, "-b", "-e", s.rom])


static func _azahar(s: Start) -> PackedStringArray:
	var data := s.dir + "/data/azahar-emu"
	for f: String in ["nand", "sdmc", "states"]:
		EmulatorFiles.lead(data + "/" + f, s.saves + "/n3ds/" + f)
	var pad := {"profile": 0, "profile\\default": "true", "profiles\\1\\name": "default", "profiles\\1\\name\\default": "true"}
	var at := "engine:sdl,guid:%s,port:0" % s.pad_guid
	# The numbers of an Xbox 360 controller, which Steam Input looks like. A
	# and B, and X and Y, are where they are on a 3DS.
	for pair: Array in [["a", 1], ["b", 0], ["x", 3], ["y", 2], ["l", 4], ["r", 5], ["start", 7], ["select", 6]]:
		pad["profiles\\1\\button_" + pair[0]] = "\"button:%d,%s\"" % [pair[1], at]
	for way: String in ["up", "down", "left", "right"]:
		pad["profiles\\1\\button_" + way] = "\"direction:%s,%s,hat:0\"" % [way, at]
	pad["profiles\\1\\button_zl"] = "\"axis:2,direction:+,%s,threshold:0.5\"" % at
	pad["profiles\\1\\button_zr"] = "\"axis:5,direction:+,%s,threshold:0.5\"" % at
	pad["profiles\\1\\circle_pad"] = "\"axis_x:0,axis_y:1,%s\"" % at
	pad["profiles\\1\\c_stick"] = "\"axis_x:3,axis_y:4,%s\"" % at
	for key: String in pad.keys():
		if (key.contains("button_") or key.ends_with("_pad") or key.ends_with("_stick")):
			pad[key + "\\default"] = "false"
	pad["profiles\\size"] = 1
	EmulatorFiles.ini(s.dir + "/config/azahar-emu/qt-config.ini", {
		"UI": {"firstStart": "false", "firstStart\\default": "false", "confirmClose": "false", "confirmClose\\default": "false", "fullscreen": "true", "fullscreen\\default": "false", "enable_discord_presence": "false", "enable_discord_presence\\default": "false"},
		"Miscellaneous": {"check_for_update_on_start": "false", "check_for_update_on_start\\default": "false"},
		"Renderer": {"graphics_api": 2, "graphics_api\\default": "false"},
	}, {"Controls": pad} if s.pad_guid != "" else {}, "=")
	return PackedStringArray(["-f", s.rom])


static func _cemu(s: Start) -> PackedStringArray:
	var mlc := s.saves + "/wiiu/mlc01"
	DirAccess.make_dir_recursive_absolute(mlc)
	var config := s.dir + "/config/Cemu"
	if not FileAccess.file_exists(config + "/settings.xml"):
		EmulatorFiles.write(config + "/settings.xml", "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<content>\n    <check_update>false</check_update>\n    <fullscreen>true</fullscreen>\n    <use_discord_presence>false</use_discord_presence>\n    <Graphic>\n        <api>1</api>\n    </Graphic>\n</content>\n")
	if s.pad_guid != "":
		# Cemu's own numbers: its buttons on the left, SDL's on the right.
		var map := {1: 1, 2: 0, 3: 3, 4: 2, 5: 9, 6: 10, 7: 42, 8: 43, 9: 6, 10: 4, 11: 11, 12: 12, 13: 13, 14: 14, 15: 7, 16: 8, 17: 45, 18: 39, 19: 44, 20: 38, 21: 47, 22: 41, 23: 46, 24: 40}
		var entries := ""
		for to: int in map:
			entries += "            <entry>\n                <mapping>%d</mapping>\n                <button>%d</button>\n            </entry>\n" % [to, map[to]]
		EmulatorFiles.write(config + "/controllerProfiles/controller0.xml", "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<emulated_controller>\n    <type>Wii U GamePad</type>\n    <controller>\n        <api>SDLController</api>\n        <uuid>0_%s</uuid>\n        <display_name>Controller</display_name>\n        <rumble>0</rumble>\n        <axis><deadzone>0.25</deadzone><range>1</range></axis>\n        <rotation><deadzone>0.25</deadzone><range>1</range></rotation>\n        <trigger><deadzone>0.25</deadzone><range>1</range></trigger>\n        <mappings>\n%s        </mappings>\n    </controller>\n</emulated_controller>\n" % [s.pad_guid, entries])
	return PackedStringArray(["-f", "-m", mlc, "-g", s.rom])


static func _melonds(s: Start) -> PackedStringArray:
	for f: String in ["saves", "states"]:
		DirAccess.make_dir_recursive_absolute(s.saves + "/nds/" + f)
	# Its numbers: a button, 0x100 and a direction for the D-pad, or none and
	# the direction and number of an axis from 0x10000 on.
	var pad := {"A": 1, "B": 0, "X": 3, "Y": 2, "L": 4, "R": 5, "Select": 6, "Start": 7}
	for pair: Array in [["Up", 0x1, 1, 1], ["Down", 0x4, 1, 0], ["Left", 0x8, 0, 1], ["Right", 0x2, 0, 0]]:
		# The left stick does the same as the D-pad.
		pad[pair[0]] = 0x100 | pair[1] | 0x10000 | (pair[2] << 24) | (pair[3] << 20)
	var always := {"Instance0": {"SaveFilePath": "\"%s/nds/saves\"" % s.saves, "SavestatePath": "\"%s/nds/states\"" % s.saves}}
	if SpeedUp.is_due(s.dir, s.fast):
		always["Instance0.Joystick"] = SpeedUp.melonds(s.fast)
	EmulatorFiles.ini(s.dir + "/config/melonDS/melonDS.toml", {"Instance0.Joystick": pad, "Instance0": {"JoystickID": 0}}, always)
	return PackedStringArray(["-f", s.rom])
